#!/usr/bin/env bash
# glass-edges-session.sh: the nested half of tests/test_glass_edges.sh, run inside tests/with-nested-hyprland.sh. The
# shell on the repo's dusk wallpaper, a dark kitty tiled under the bar; a shot of the desk, then of the island (Day) and
# of the right panel, each out over the window, into $GE_OUT
set -uo pipefail
SHELL_ROOT="$GE_REPO/dots/.config/quickshell/koompi"

mkdir -p "$HOME/.config/quickshell" "$HOME/.config/koompi" "$XDG_STATE_HOME/quickshell/user" "$HOME/stubs"
ln -s "$SHELL_ROOT" "$HOME/.config/quickshell/koompi"
ln -s "$GE_REPO/dots/.config/fontconfig" "$HOME/.config/fontconfig"
echo greeted > "$XDG_STATE_HOME/quickshell/user/first_run.txt"
touch "$HOME/.zshrc"
printf '{"windows": {"workspaceHelp": false}, "policies": {"ai": 0}, "background": {"wallpaperPath": "%s"}}\n' \
    "$GE_REPO/wallpapers/koompi-dunes-dusk.jpg" > "$HOME/.config/koompi/config.json"
printf '#!/usr/bin/env bash\nexit 0\n' > "$HOME/stubs/easyeffects"
printf '#!/usr/bin/env bash\nexit 1\n' > "$HOME/stubs/koompi-shelld"
printf '#!/usr/bin/env bash\ncase " $* " in *" kded6 "* | *" mako "* | *" dunst "*) exit 1 ;; esac\nexec %q "$@"\n' "$(command -v pidof)" > "$HOME/stubs/pidof"
for net in curl wget; do printf '#!/usr/bin/env bash\nexit 7\n' > "$HOME/stubs/$net"; done
chmod +x "$HOME/stubs"/*
export PATH="$HOME/stubs:$PATH" KOOMPI_SHELLD="$HOME/stubs/koompi-shelld"

QS=""
cleanup() {
    hyprctl -j clients 2> /dev/null | jq -r '.[] | select(.pid > 0) | .pid' | xargs -r kill -TERM 2> /dev/null
    [[ -n $QS ]] && { kill "$QS" 2> /dev/null; wait "$QS" 2> /dev/null; }
}
trap cleanup EXIT
call() { qs -c koompi ipc call "$@" > /dev/null 2>&1; }

qs -c koompi >> "$GE_OUT/qs.log" 2>&1 &
QS=$!
for _ in $(seq 1 120); do qs -c koompi ipc show > /dev/null 2>&1 && break; sleep 0.5; done
sleep 4
hyprctl dispatch 'hl.dsp.exec_cmd("kitty -o confirm_os_window_close=0 -o background=#000000 --class glass-probe")' > /dev/null 2>&1
for _ in $(seq 1 40); do hyprctl clients -j | jq -e 'any(.[]; .class == "glass-probe")' > /dev/null && break; sleep 0.25; done
sleep 2
grim "$GE_OUT/desk.png"
call island page day
sleep 2
grim "$GE_OUT/island.png"
call island close
sleep 1.5
call sidebarRight open
sleep 2
grim "$GE_OUT/panel.png"
call sidebarRight close
sleep 1
