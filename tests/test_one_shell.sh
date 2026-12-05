#!/usr/bin/env bash
# One shell (the cut list, cut 10): the waffle family is gone, and with it the panelFamily switch, its IPC
# target, its global shortcut and Ctrl+Super+P. A config.json that still says "panelFamily": "waffle" gets the
# one shell, with its bar at the top, because nothing reads the key any more.
# Static checks first; then the shipped binds through the cheatsheet's recorder; then the repo's own Hyprland
# config, nested in a headless KWin on a private bus: `hyprctl binds` has nothing on Ctrl+Super+P, and the real
# shell, started on a config that asks for waffle, puts up its bar along the top and answers on the island's IPC.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
HYPR="$REPO_ROOT/dots/.config/hypr"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }
ok() { (( failed )) || echo "ok   $1"; }

# --- the waffle family's files ------------------------------------------------
left="$(find "$SHELL_ROOT/modules/waffle" -type f 2> /dev/null | wc -l)"
[[ -e "$SHELL_ROOT/modules/waffle" ]] && fail "modules/waffle still exists ($left files under it)"
for gone in panelFamilies/WaffleFamily.qml assets/icons/fluent; do
    [[ -e "$SHELL_ROOT/$gone" ]] && fail "$gone still exists"
done
# a comment may say what the key was; code may not read it
hits="$(grep -rnE 'qs\.modules\.waffle|WaffleFamily|panelFamily|modules/waffle' "$SHELL_ROOT" --include='*.qml' --include='*.js' --include='qmldir' \
    | grep -vE '^[^:]+:[0-9]+:\s*(//|\*)')"
[[ -z "$hits" ]] || fail "something in the shell still names the waffle family or the panelFamily switch:
$hits"
grep -nE 'property [a-zA-Z<>]+ (panelFamily|waffles)\b' "$SHELL_ROOT/modules/common/Config.qml" && fail "Config.qml still declares panelFamily or waffles"
grep -q 'component: KoompiFamily {}' "$SHELL_ROOT/shell.qml" || fail "shell.qml does not load KoompiFamily"
grep -nE 'identifier|families' "$SHELL_ROOT/shell.qml" && fail "shell.qml still picks a family"
grep -rnE 'quickshell:w(NotificationCenter|OnScreenDisplay|StartMenu|TaskView)' "$HYPR/hyprland" && fail "rules.lua still has the waffle layers' rules"
ok "static: no modules/waffle, no WaffleFamily, no fluent icons, no panelFamily key, and shell.qml loads one family"

# --- Ctrl+Super+P is bound to nothing -------------------------------------------
grep -rnE '"CTRL \+ SUPER \+ P"|panelFamilyCycle' "$HYPR" && fail "a Hyprland file still binds Ctrl+Super+P or the panel family shortcut"
if command -v lua > /dev/null 2>&1 && command -v jq > /dev/null 2>&1; then
    binds="$(lua "$SHELL_ROOT/services/hyprlandKeybinds/recorder.lua" "$HYPR" hyprland.keybinds hyprland.keybinds_shell_extra \
        hyprland.keybinds_island hyprland.keybinds_groups hyprland.keybinds_ai custom.keybinds 2>&1)" || { echo "$binds" | tail -5 >&2; fail "the recorder could not replay the shipped binds"; binds='[]'; }
    # Ctrl (4) + Super (64); the release interrupt every Super chord carries does not count
    jq -e 'any(.[]; .modmask == 68 and (.key | ascii_downcase) == "p"
        and ((.expr // "") | test("searchToggleReleaseInterrupt") | not))' <<< "$binds" > /dev/null \
        && fail "the shipped binds still put something on Ctrl+Super+P: $(jq -c '[.[] | select(.modmask == 68 and (.key | ascii_downcase) == "p")]' <<< "$binds")"
    jq -e 'any(.[]; (.description // "") | test("panel family"; "i"))' <<< "$binds" > /dev/null && fail "the cheatsheet still lists a panel family bind"
    ok "binds: the shipped binds, replayed, put nothing on Ctrl+Super+P"
else
    echo "skip: no lua or jq, the shipped binds are not replayed"
fi

# --- the repo's Hyprland and the real shell on a config that asks for waffle ----
for tool in qs Hyprland hyprctl kwin_wayland dbus-run-session jq; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, static checks only"; exit "$failed"; }
done
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
mkdir -p "$OUT/bin"
printf '#!/usr/bin/env bash\nexit 1\n' > "$OUT/bin/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 0\n' > "$OUT/bin/easyeffects"
REAL_PIDOF="$(command -v pidof)"
# no other notification daemon is ever seen, so the conflict killer has nothing to ask about
printf '#!/usr/bin/env bash\nfor name in "$@"; do case $name in kded6|mako|dunst|swaync) exit 1 ;; esac; done\nexec %q "$@"\n' "$REAL_PIDOF" > "$OUT/bin/pidof"
chmod +x "$OUT/bin/"*
# what an old config.json still says: the waffle family, and its bar at the bottom
cat > "$OUT/config.json" << 'JSON'
{"panelFamily": "waffle", "waffles": {"bar": {"bottom": true}}, "windows": {"workspaceHelp": false},
 "light": {"darkMode": {"automatic": false}, "night": {"automatic": false}}}
JSON
cat > "$OUT/inner.sh" << 'SH'
set -uo pipefail
hyprctl binds -j > "$OUT/binds.json"
mkdir -p "$HOME/.config/koompi" "$HOME/.local/state/quickshell/user"
echo greeted > "$HOME/.local/state/quickshell/user/first_run.txt"
cp "$OUT/config.json" "$HOME/.config/koompi/config.json"
qs -p "$SHELL_ROOT" > "$OUT/qs.log" 2>&1 & qs_pid=$!
for _ in $(seq 1 100); do qs -p "$SHELL_ROOT" ipc show > /dev/null 2>&1 && break; sleep 0.5; done
sleep 6
qs -p "$SHELL_ROOT" ipc show > "$OUT/ipc.txt" 2>&1
for _ in $(seq 1 5); do hyprctl -j layers | jq -c '[.[] | .levels[] | .[] | {namespace, x, y, w, h}]'; sleep 0.2; done > "$OUT/layers"
hyprctl -j monitors | jq -c '.[0] | {width, height}' > "$OUT/monitor.json"
kill "$qs_pid"; wait "$qs_pid" 2> /dev/null
echo DONE > "$OUT/done"
SH
OUT="$OUT" SHELL_ROOT="$SHELL_ROOT" PATH="$OUT/bin:$PATH" KOOMPI_SHELLD="$OUT/bin/koompi-shelld" \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$OUT/no-system-bus" \
    "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "$OUT/inner.sh" > "$OUT/nested.log" 2>&1
status=$?
if [[ $status == 77 ]]; then
    echo "skip: no Hyprland or kwin_wayland, nothing nested"
    exit "$failed"
fi
[[ -f "$OUT/done" ]] || { tail -20 "$OUT/nested.log" >&2; tail -20 "$OUT/qs.log" >&2 2> /dev/null; fail "the nested session did not finish (status $status)"; exit 1; }

if ! jq -e 'length > 50' "$OUT/binds.json" > /dev/null 2>&1; then
    fail "hyprctl binds from the nested config read nothing: $(head -c 300 "$OUT/binds.json")"
else
    jq -e 'any(.[]; .modmask == 68 and (.key | ascii_downcase) == "p")' "$OUT/binds.json" > /dev/null \
        && fail "nested Hyprland binds Ctrl+Super+P: $(jq -c '[.[] | select(.modmask == 68 and (.key | ascii_downcase) == "p") | .arg]' "$OUT/binds.json")"
    ok "hyprctl binds: the repo's own config, loaded, binds nothing to Ctrl+Super+P"
fi

height="$(jq -r '.height' "$OUT/monitor.json" 2> /dev/null)"
samples="$(grep -c . "$OUT/layers")"
bars="$(jq -r '[.[] | select(.namespace == "quickshell:bar")] | length' "$OUT/layers" | sort -n | tail -1)"
top="$(jq -r '[.[] | select(.namespace == "quickshell:bar" and .y == 0 and .h < 200)] | length' "$OUT/layers" | sort -n | head -1)"
where="$(jq -c '[.[] | select(.namespace == "quickshell:bar") | {y, h}]' "$OUT/layers" | tail -1)"
echo "INFO the real shell on a waffle config: $samples layer samples on a ${height:-?} px screen, bar layers $where"
(( ${bars:-0} >= 1 )) || fail "the shell put up no bar on a config that says panelFamily waffle (layers: $(tail -1 "$OUT/layers"))"
(( ${top:-0} >= 1 )) || fail "the bar is not the one shell's bar along the top of the screen in every sample: $where"
grep -qE '^target island' "$OUT/ipc.txt" || fail "the island's IPC target is missing, so the shell that loaded is not the one family: $(grep -E '^target' "$OUT/ipc.txt" | tr '\n' ' ')"
grep -qE '^target panelFamily' "$OUT/ipc.txt" && fail "the panelFamily IPC target is still registered"
errors="$(sed 's/\x1b\[[0-9;]*m//g' "$OUT/qs.log" | grep -E 'TypeError|ReferenceError|is not a type|is not installed|module ".*" is not')"
[[ -z "$errors" ]] || { printf '%s\n' "$errors" | head -20 >&2; fail "the real shell logged load errors"; }
ok "the real shell: a config that says panelFamily waffle gets the one shell, its bar at the top, the island on IPC, no panelFamily target"
exit "$failed"
