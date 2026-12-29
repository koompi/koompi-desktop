#!/usr/bin/env bash
# Clipboard history pastes (the December wave, D3): in the apps column's clipboard scope Enter puts the entry on the
# clipboard, closes the column and pastes it into the window that had the keys: Ctrl+Shift+V into a terminal, because
# WezTerm's Shift+Insert reads the primary selection, Shift+Insert anywhere else. Shift+Enter only copies; with no
# window to go back to nothing is typed. The nested half is tests/clipboard-paste-session.sh, with real keys, the repo's
# Hyprland config and execs.lua's own watches; it reads back:
#   - WezTerm on the repo's config, a GTK entry, a Qt Quick field and Chromium (when installed) each get the chosen
#     entry, not what the clipboard held before; Chromium gets a chosen picture as an image. The nested pointer rests
#     in the screen's middle, which Hyprland counts as the GTK entry's, and it hands the keys to the window under the
#     pointer when the column opens, so the others prove the paste goes back to the window from before the column, and that window has the keys after
#   - Shift+Enter leaves the entry on the clipboard and types nothing
#   - on an empty desk the entry is copied and no app changes
#   - under the Khmer layout the keys still paste, into WezTerm and the GTK entry
#   - the next letter after a paste is Khmer again, and a capital with Caps Lock on: a note where the compositor can't
#   - the foot of the clipboard scope says Enter pastes and Shift+Enter copies, and a plain query has no such line
# CP_SHOTS=<dir> keeps the clipboard scope, dark and light; CP_KEEP=1 keeps the session's files.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

for tool in Hyprland hyprctl kwin_wayland dbus-run-session qs jq python3 wl-copy wl-paste cliphist wezterm qml6 unshare; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, nested Hyprland not run"; exit 0; }
done
[[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }
python3 -I -c 'import gi; gi.require_version("Gtk", "3.0"); from gi.repository import Gtk' 2> /dev/null || { echo "skip: python3 gi with GTK 3 not installed"; exit 0; }
unshare --user --map-current-user --net true 2> /dev/null || { echo "skip: no unprivileged network namespace to keep the apps offline"; exit 0; }

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=$((failed + 1)); }
OUT="$(mktemp -d)"
finish() { if (( failed )) || [[ -n ${CP_KEEP:-} ]]; then echo "kept $OUT" >&2; else rm -rf "$OUT"; fi; }
trap finish EXIT

CP_OUT="$OUT" CP_SHOTS="${CP_SHOTS:-}" bash "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "$REPO_ROOT/tests/clipboard-paste-session.sh"
rc=$?
(( rc == 77 )) && { echo "skip: Hyprland or KWin missing"; exit 0; }
(( rc == 0 )) || fail "the nested session ended with $rc"

reading() { awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); print }' "$OUT/readings" 2> /dev/null | tail -n 1; }
expect() { [[ "$(reading "$1")" =~ $2 ]] || fail "$3: $1 read '$(reading "$1")'"; }
want() { jq -e "$2" <<< "$(reading "$1")" > /dev/null 2>&1 || fail "$3: $1 read '$(reading "$1")'"; }

expect watches '^[1-9]' "setup: execs.lua has no wl-paste watch to run"
expect apps '^term=0x[0-9a-f]+ gtk=0x[0-9a-f]+ qt=0x[0-9a-f]+ ' "setup: WezTerm, the GTK entry and the Qt field all mapped"
expect history 'alphagtk.*alphaterm' "setup: the watches stored the copies in cliphist"
(( failed )) && { cat "$OUT/readings" >&2; exit 1; }

addr() { sed -nE "s/.*$1=(0x[0-9a-f]+).*/\1/p" <<< "$(reading apps)"; }
for app in term gtk qt; do
    want "${app}_row" ".current == \"alpha$app\"" "the clipboard scope's current row is the entry typed for $app"
    expect "${app}_closed" '^false$' "Enter closes the column ($app)"
    expect "${app}_back" "^$(addr "$app")\$" "after the paste the window that had the keys has them again ($app)"
done
expect term_got '^alphaterm$' "Enter pastes the entry into WezTerm, the window that had the keys"
expect gtk_got '^cp-gtk:alphagtk$' "Enter pastes the entry into the GTK entry"
expect qt_got '^cp-qt:alphaqt$' "Enter pastes the entry into the Qt field"
if [[ "$(reading apps)" == *"chrome=none"* ]]; then
    echo "     note: Chromium not installed or never mapped a window; its paste was not tried"
else
    expect chrome_back "^$(addr chrome)\$" "after the paste Chromium has the keys again"
    expect chrome_got '^cp-cr:alphachrome$' "Enter pastes the entry into an editable page in Chromium"
    expect image_got '^cp-cr-image:image/png$' "Enter on a picture pastes it into Chromium as an image"
fi
(( failed )) || echo "ok   Enter pastes into the window that had the keys: WezTerm ($(reading term_got)), GTK ($(reading gtk_got)), Qt ($(reading qt_got)), Chromium ($(reading chrome_got); $(reading image_got))"

before=$failed
want copy_row '.current == "alphaqt"' "Shift+Enter: the current row is the entry typed"
expect copy_closed '^false$' "Shift+Enter closes the column"
expect copy_clip '^alphaqt$' "Shift+Enter puts the entry on the clipboard"
expect copy_got '^cp-gtk:alphagtk -> cp-gtk:alphagtk$' "Shift+Enter types nothing into the window that had the keys"
(( failed == before )) && echo "ok   Shift+Enter copies the entry ($(reading copy_clip)) and types nothing"

before=$failed
expect none_active '^none$' "setup: the empty desk has no active window"
expect none_clip '^alphagtk$' "with no window to go back to, Enter still copies the entry"
expect none_got '^unchanged$' "with no window to go back to, Enter types nothing anywhere"
(( failed == before )) && echo "ok   on an empty desk Enter copies the entry and types nothing anywhere"

before=$failed
expect kh_term_layout 'Khmer' "setup: Super+Space switched the layout to Khmer before the Enter (WezTerm)"
expect kh_gtk_layout 'Khmer' "setup: Super+Space switched the layout to Khmer before the Enter (GTK)"
expect kh_term_got '^pasted ' "under the Khmer layout Enter still pastes into WezTerm"
expect kh_gtk_got '^pasted ' "under the Khmer layout Enter still pastes into the GTK entry"
(( failed == before )) && echo "ok   under the Khmer layout ($(reading kh_term_layout)) Enter pastes into WezTerm and the GTK entry"
# send_shortcut sends its modifiers with layout group 0, and Hyprland does not send the real ones again until a modifier
# moves: only a compositor that is said to (KOOMPI_TEST_NATIVE=1) is held to it
typed="$(reading kh_term_typed)|$(reading kh_gtk_typed)|$(reading caps_typed)"
if [[ $typed == "ា|ា|A" ]]; then
    echo "ok   the A key right after a paste is Khmer under Khmer, and A under Caps Lock"
elif [[ ${KOOMPI_TEST_NATIVE:-} == 1 ]]; then
    fail "the A key right after a paste typed $typed (WezTerm and the GTK entry under Khmer, the GTK entry under Caps Lock), not ា|ា|A"
else
    echo "     note: the A key right after a paste typed $typed (WezTerm and the GTK entry under Khmer, the GTK entry under Caps Lock), not ា|ា|A"
fi

before=$failed
want gtk_row '.hint =="Enter Paste, Shift+Enter Copy"' "the clipboard scope's foot says Enter pastes and Shift+Enter copies"
want plain_hint '. == ""' "a plain query has no paste line at its foot"
(( failed == before )) && echo "ok   the clipboard scope's foot reads \"$(reading gtk_row | jq -r .hint)\", a plain query's nothing"

errors="$(sed 's/\x1b\[[0-9;]*m//g' "$OUT/qs.log" 2> /dev/null | grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign|Unable to assign|is not a type|is not defined' | grep -E 'launchpad/|Cliphist|ClipboardRows' | head -5)"
[[ -z $errors ]] || fail "the column or the clipboard service logged a script error: $errors"
if [[ -s "$OUT/net.log" ]]; then
    fail "something asked the network: $(tr '\n' ' ' < "$OUT/net.log")"
fi
if (( failed )); then
    echo "--- readings ---" >&2
    cat "$OUT/readings" >&2
    echo "--- qs.log ---" >&2
    sed 's/\x1b\[[0-9;]*m//g' "$OUT/qs.log" 2> /dev/null | grep -vE 'qmlscanner|^\s*$' | tail -25 >&2
fi
exit $(( failed > 0 ))
