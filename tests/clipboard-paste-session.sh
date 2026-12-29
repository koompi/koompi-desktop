#!/usr/bin/env bash
# clipboard-paste-session.sh: the nested half of tests/test_clipboard_paste.sh, which runs it through
# tests/with-nested-hyprland.sh (a headless KWin on a private bus, a HOME and runtime dir of its own) and reads what it
# writes to $CP_OUT/readings. The repo's Hyprland config, the whole shell and execs.lua's own clipboard watches run
# here, and the keys are real (tests/kwin_fake_keys.py), so Super+V and Super+Space are Hyprland's own binds. The apps:
# WezTerm on the repo's config running a raw reader, a GTK entry and a Qt Quick field whose titles carry what they hold,
# and Chromium when installed, each with no network (a network namespace of its own). With
# CP_SHOTS=<dir> it leaves the column's clipboard scope, dark and light.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
R="$CP_OUT/readings"
note() { printf '%s %s\n' "$1" "$2" >> "$R"; }

mkdir -p "$HOME/.config/quickshell" "$HOME/.config/koompi" "$XDG_STATE_HOME/quickshell/user/generated" "$HOME/stubs"
ln -s "$SHELL_ROOT" "$HOME/.config/quickshell/koompi"
ln -s "$REPO_ROOT/dots/.config/fontconfig" "$HOME/.config/fontconfig"
echo greeted > "$XDG_STATE_HOME/quickshell/user/first_run.txt"
printf '{"windows": {"workspaceHelp": false}}\n' > "$HOME/.config/koompi/config.json"
palette() { jq -c ".$1 | del(.source_color)" "$SHELL_ROOT/scripts/colors/palette.json" > "$XDG_STATE_HOME/quickshell/user/generated/colors.json"; }
palette dark
printf '#!/usr/bin/env bash\nexit 1\n' > "$HOME/stubs/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 0\n' > "$HOME/stubs/easyeffects"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> %q\n' "$CP_OUT/launched" > "$HOME/stubs/koompi-launch"
for net in curl wget; do
    printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> %q\nexit 7\n' "$CP_OUT/net.log" > "$HOME/stubs/$net"
done
chmod +x "$HOME/stubs"/*
export PATH="$HOME/stubs:$PATH" KOOMPI_SHELLD="$HOME/stubs/koompi-shelld"

QS=""
cleanup() {
    hyprctl -j clients 2> /dev/null | jq -r '.[] | select(.pid > 0) | .pid' | xargs -r kill -TERM 2> /dev/null
    [[ -n $QS ]] && kill "$QS" 2> /dev/null
    jobs -p | xargs -r kill 2> /dev/null
}
trap cleanup EXIT

hl() { hyprctl dispatch "$1" > /dev/null 2>&1; }
call() { qs -c koompi ipc call "$@" 2> /dev/null; }
kk() { local chord; for chord in "$@"; do python3 -I "$REPO_ROOT/tests/kwin_fake_keys.py" "$chord" 2>> "$CP_OUT/keys.err"; sleep 0.5; done; }
spell() { python3 -I "$REPO_ROOT/tests/kwin_fake_keys.py" $(sed 's/./& /g' <<< "$1") 2>> "$CP_OUT/keys.err"; }
offline() { unshare --user --map-current-user --net "$@"; }
title_of() { hyprctl clients -j | jq -r --arg a "$1" '.[] | select(.address == $a) | .title'; }
# the address of the first window $1 (a jq test) holds for, once it maps
await_window() {
    local i a
    for ((i = 0; i < ${2:-80}; i++)); do
        a="$(hyprctl clients -j | jq -r "[.[] | select($1)] | first | .address // empty")"
        [[ -n $a ]] && { printf '%s\n' "$a"; return 0; }
        sleep 0.25
    done
    return 1
}
term_text() { LC_ALL=C sed 's/\x1b\[[0-9;?]*[A-Za-z~]//g' "$CP_OUT/term.bytes" 2> /dev/null; }
opened() { qs -c koompi ipc prop get launchpad opened 2> /dev/null; }

# execs.lua's own watches, as Hyprland starts them at login
mapfile -t watches < <(grep -oE 'hl\.exec_cmd\("wl-paste [^"]+"\)' "$REPO_ROOT/dots/.config/hypr/hyprland/execs.lua" | sed -E 's/^hl\.exec_cmd\("(.*)"\)$/\1/')
for watch in "${watches[@]}"; do
    bash -c "$watch" >> "$CP_OUT/watch.log" 2>&1 &
done
note watches "${#watches[@]}"
sleep 1

cat > "$HOME/gtk_field.py" << 'PY'
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk
win = Gtk.Window(title="cp-gtk:")
entry = Gtk.Entry()
entry.connect("changed", lambda e: win.set_title("cp-gtk:" + e.get_text()))
win.add(entry)
win.connect("destroy", Gtk.main_quit)
win.show_all()
Gtk.main()
PY
cat > "$HOME/qt_field.qml" << 'QML'
import QtQuick
import QtQuick.Controls
ApplicationWindow {
    visible: true
    width: 400
    height: 120
    title: "cp-qt:" + field.text
    TextField { id: field; anchors.fill: parent; focus: true }
}
QML
cat > "$HOME/raw_tty.py" << 'PY'
import os, sys, tty
out = open(sys.argv[1], "ab", buffering=0)
tty.setraw(0)
os.write(1, b"cp-term\r\n")
while True:
    data = os.read(0, 4096)
    if not data:
        break
    out.write(data)
PY
cat > "$HOME/page.html" << 'HTML'
<title>cp-cr:</title>
<div id="ed" contenteditable style="min-height: 100vh; outline: none"></div>
<script>
const ed = document.getElementById("ed");
ed.focus();
new MutationObserver(() => {
    const img = ed.querySelector("img");
    document.title = img ? "cp-cr-image:" + (/^data:([^;,]+)/.exec(img.src)?.[1] ?? "other") : "cp-cr:" + ed.textContent;
}).observe(ed, { childList: true, subtree: true, characterData: true });
</script>
HTML
python3 -I - "$HOME/dot.png" << 'PY'
import struct, sys, zlib
w = h = 24
rows = b"".join(b"\0" + bytes([200, 120, 40]) * w for _ in range(h))
chunk = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b"")
open(sys.argv[1], "wb").write(png)
PY

offline wezterm --config-file "$REPO_ROOT/dots/.config/wezterm/wezterm.lua" start -- \
    python3 -I "$HOME/raw_tty.py" "$CP_OUT/term.bytes" >> "$CP_OUT/apps.log" 2>&1 &
term="$(await_window '.class == "org.wezfurlong.wezterm"')"
offline python3 -I "$HOME/gtk_field.py" >> "$CP_OUT/apps.log" 2>&1 &
gtk="$(await_window '.title | startswith("cp-gtk:")')"
offline qml6 "$HOME/qt_field.qml" >> "$CP_OUT/apps.log" 2>&1 &
qt="$(await_window '.title | startswith("cp-qt:")')"
chrome=""
if command -v chromium > /dev/null 2>&1; then
    offline chromium --user-data-dir="$HOME/chromium" --no-first-run --no-default-browser-check --password-store=basic \
        --ozone-platform=wayland --disable-background-networking --disable-component-update \
        --app="file://$HOME/page.html" >> "$CP_OUT/apps.log" 2>&1 &
    chrome="$(await_window '.title | startswith("cp-cr")' 120)"
fi
note apps "term=${term:-none} gtk=${gtk:-none} qt=${qt:-none} chrome=${chrome:-none}"

# the history, through the watches: one entry per app, the picture, then something else on the clipboard
for word in alphaterm alphagtk alphaqt alphachrome; do
    printf '%s' "$word" | wl-copy
    sleep 0.6
done
wl-copy --type image/png < "$HOME/dot.png"
sleep 0.6
printf 'omegadecoy' | wl-copy
sleep 0.6
note history "$(cliphist list | cut -f2 | tr '\n' '|')"

qs -c koompi >> "$CP_OUT/qs.log" 2>&1 &
QS=$!
for _ in $(seq 1 120); do qs -c koompi ipc show > /dev/null 2>&1 && break; sleep 0.5; done
sleep 3

# the window has the keys, Super+V, the entry's name typed into the clipboard scope, then $5 if given, then $3 (enter or
# shift+enter)
choose() {
    [[ -n $1 ]] && hl "hl.dsp.focus({ window = \"address:$1\" })"
    sleep 0.6
    kk super+v
    sleep 0.6
    [[ -n $2 ]] && spell "$2"
    sleep 1.2
    note "$4_row" "$(call launchpad keys | jq -c '{current: (.rows[.current].name // null), hint}')"
    [[ -n ${5:-} ]] && { kk "$5"; note "$4_layout" "$(layout)"; }
    kk "$3"
    sleep 1.5
    note "$4_closed" "$(opened)"
    note "$4_back" "$(hyprctl activewindow -j | jq -r '.address // "none"')"
}

[[ -n $term ]] && { choose "$term" alphaterm enter term; note term_got "$(term_text)"; }
[[ -n $gtk ]] && { choose "$gtk" alphagtk enter gtk; note gtk_got "$(title_of "$gtk")"; }
[[ -n $qt ]] && { choose "$qt" alphaqt enter qt; note qt_got "$(title_of "$qt")"; }
if [[ -n $chrome ]]; then
    choose "$chrome" alphachrome enter chrome
    note chrome_got "$(title_of "$chrome")"
    choose "$chrome" png enter image
    note image_got "$(title_of "$chrome")"
fi

# Shift+Enter copies and types nothing
before="$(title_of "$gtk")"
choose "$gtk" alphaqt shift+enter copy
note copy_clip "$(wl-paste -n 2> /dev/null)"
note copy_got "$before -> $(title_of "$gtk")"

# no window has the keys: the entry is copied and nothing is typed anywhere
everything() { printf '%s|%s|%s|%s' "$(term_text)" "$(title_of "$gtk")" "$(title_of "$qt")" "${chrome:+$(title_of "$chrome")}"; }
before="$(everything)"
hl 'hl.dsp.focus({ workspace = 4 })'
sleep 0.6
note none_active "$(hyprctl activewindow -j | jq -r '.address // "none"')"
choose "" alphagtk enter none
note none_clip "$(wl-paste -n 2> /dev/null)"
note none_got "$([[ "$(everything)" == "$before" ]] && echo unchanged || echo "changed: $before -> $(everything)")"

# under the Khmer layout the paste keys still land: the word is typed under US, then Super+Space before the Enter;
# the A key after a paste is read too, ា under Khmer
layout() { hyprctl devices -j | jq -r '[.keyboards[] | select(.main) | .active_keymap] | first'; }
before="$(term_text)"
choose "$term" alphagtk enter kh_term super+space
note kh_term_got "$([[ "$(term_text)" == "${before}alphagtk" ]] && echo "pasted alphagtk" || echo "got '$(term_text)' after '$before'")"
before="$(term_text)"
spell a
sleep 0.8
after="$(term_text)"
note kh_term_typed "${after#"$before"}"
kk super+space
before="$(title_of "$gtk")"
choose "$gtk" alphaterm enter kh_gtk super+space
note kh_gtk_got "$([[ "$(title_of "$gtk")" == "${before}alphaterm" ]] && echo "pasted alphaterm" || echo "got '$(title_of "$gtk")' after '$before'")"
before="$(title_of "$gtk")"
spell a
sleep 0.8
after="$(title_of "$gtk")"
note kh_gtk_typed "${after#"$before"}"
kk super+space
sleep 0.5
# and with Caps Lock on
choose "$gtk" alphaqt enter caps capslock
before="$(title_of "$gtk")"
spell a
sleep 0.8
after="$(title_of "$gtk")"
note caps_typed "${after#"$before"}"
kk capslock
sleep 0.5

# the foot line names the two keys in the clipboard scope only
kk super
sleep 0.6
spell alpha
sleep 1.2
note plain_hint "$(call launchpad keys | jq -c '.hint')"
kk escape escape
sleep 0.6
if [[ -n ${CP_SHOTS:-} ]] && command -v grim > /dev/null 2>&1; then
    mkdir -p "$CP_SHOTS"
    kk super+v
    sleep 1.2
    grim -g "0,0 600x760" "$CP_SHOTS/clipboard-dark.png" 2>> "$CP_OUT/grim.err"
    palette light
    sleep 3
    grim -g "0,0 600x760" "$CP_SHOTS/clipboard-light.png" 2>> "$CP_OUT/grim.err"
    kk super+v
fi
exit 0
