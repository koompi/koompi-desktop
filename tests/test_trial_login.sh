#!/usr/bin/env bash
# A login that tries another compositor goes back by itself (dots/.local/bin/koompi-session, modules/koompi/trial), with
# real ones: the other one is a copy of Hyprland, both run nested with KOOMPI's config and shell.
#   silent  nobody answers            blind   Return and space pressed blind are no yes
#   yes     a click keeps it, and "Go back" in the corner leaves it
#   locked  it is stopped (SIGSTOP) under the lock: killed, and the default starts locked
#   time    the seconds stand while the screen is locked
#   crash   one SIGSEGV               next    the login after all of these starts the default
# After each way back a new terminal opens. The script's own cases are in tests/test_session_watchdog.sh.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

for tool in Hyprland hyprctl kwin_wayland dbus-run-session qs jq wtype kitty python3 setpriv; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed"; exit 0; }
done

[[ -f "$REPO_ROOT/dots/.config/quickshell/koompi/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }
OUT="$(mktemp -d)"
RUN="$(mktemp -d /tmp/tl.XXXXXX)"
trap 'rm -rf -- "$RUN"; (( failed )) && echo "kept $OUT" >&2 || rm -rf -- "$OUT"' EXIT
chmod 700 "$RUN"
home="$OUT/home"
mkdir -p "$home/.config/hypr" "$home/.config/quickshell" "$home/.config/koompi" "$home/.local/state/quickshell/user" "$home/.local/share" \
    "$home/.cache" "$home/other" "$home/stubs"
cp -- "$(readlink -f -- "$(command -v Hyprland)")" "$home/other/compositor"
cp -r -- "$REPO_ROOT/dots/.config/hypr/hyprland" "$home/.config/hypr/hyprland"
cat > "$home/.config/hypr/hyprland/execs.lua" <<LUA
hl.on("hyprland.start", function() hl.exec_cmd("qs -c koompi >> $OUT/qs.log 2>&1") end)
LUA
grep -v 'custom\.' "$REPO_ROOT/dots/.config/hypr/hyprland.lua" > "$home/.config/hypr/hyprland.lua"
cat >> "$home/.config/hypr/hyprland.lua" <<'LUA'
hl.monitor({ output = "", mode = "1920x1200", position = "auto", scale = 1 })
hl.monitor({ output = "WAYLAND-1", mode = "1920x1200", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
LUA
ln -s "$REPO_ROOT/dots/.config/quickshell/koompi" "$home/.config/quickshell/koompi"
ln -s "$REPO_ROOT/dots/.config/fontconfig" "$home/.config/fontconfig"
echo greeted > "$home/.local/state/quickshell/user/first_run.txt"
printf '{"windows": {"workspaceHelp": false}, "policies": {"ai": 0}}\n' > "$home/.config/koompi/config.json"
printf '#!/usr/bin/env bash\nexit 0\n' > "$home/stubs/easyeffects"
for name in koompi-shelld curl wget systemctl; do printf '#!/usr/bin/env bash\nexit 1\n' > "$home/stubs/$name"; done
chmod +x "$home/stubs"/*

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY -u KOOMPI_HYPRLAND_BIN TL_OUT="$OUT" TL_REPO="$REPO_ROOT" KWIN_DISPLAY=host \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$RUN/no-system-bus" PATH="$home/stubs:$PATH" \
    HOME="$home" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$home/.config" XDG_STATE_HOME="$home/.local/state" \
    XDG_CACHE_HOME="$home/.cache" XDG_DATA_HOME="$home/.local/share" QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 400 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- setpriv --no-new-privs kwin_wayland --virtual \
        --width 2120 --height 1400 --socket host --no-lockscreen --no-global-shortcuts --exit-with-session "$REPO_ROOT/tests/trial-login-session.sh" \
        > "$OUT/kwin.log" 2>&1

is() { # $1 case, $2 reading, $3 what it should be, $4 what is wrong otherwise
    local got
    got=$(awk -v c="$1" -v n="$2" '$1 == c && $2 == n { sub(/^[^ ]+ [^ ]+ /, ""); print }' "$OUT/readings")
    # shellcheck disable=SC2053 # a pattern
    [[ $got == $3 ]] || fail "$1: $4: '$got', not '$3'"
}
well="default, terminal true, locked 0, question none"
is silent first other "the mark does not start the other compositor"
is silent log "compositor got no yes in time, starting Hyprland instead" "the reason in the log"
is blind asked 0 "the question never came"
is blind after-keys "[0-9]*" "a key pressed blind is a yes"
is blind log "compositor got no yes in time, starting Hyprland instead" "the reason in the log"
is yes kept other "a yes does not keep it past the time"
is yes log 'compositor was left with "Go back", starting Hyprland instead' "the reason in the log"
is locked after "default, terminal *, locked 1, question none" "after a freeze under the lock"
is locked log "compositor froze, no answer for 6 s, starting Hyprland instead" "the reason in the log"
is time stood yes "the seconds ran under the lock"
is time still other "it was given up under the lock"
is crash log "compositor crashed, starting Hyprland instead" "the reason in the log"
is next first default "the next login tries it again"
for name in silent blind yes crash; do is "$name" after "$well" "after the way back"; done
for name in silent blind yes locked time crash next; do
    is "$name" rc 0 "the session's end"
    is "$name" mark gone "the mark"
done
(( failed )) && { echo "--- readings"; cat "$OUT/readings"; echo "--- kwin"; tail -5 "$OUT/kwin.log"; } >&2
(( failed )) || echo "ok   real compositors: no answer, blind keys, a yes and Go back, a freeze under the lock, a crash; the next login is the default"
exit $failed
