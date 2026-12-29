#!/usr/bin/env bash
# trial-login-session.sh: the nested half of tests/test_trial_login.sh, run by a headless KWin. Each case is a login: the
# mark, koompi-session with real compositors, and one reading a line in $TL_OUT/readings
set -uo pipefail
SESSION="$TL_REPO/dots/.local/bin/koompi-session"
once="$XDG_STATE_HOME/koompi/other-compositor-once"
other="$HOME/other/compositor"
name=""
session=""
note() { printf '%s %s %s\n' "$name" "$1" "$2" >> "$TL_OUT/readings"; }

# sets pid, HYPRLAND_INSTANCE_SIGNATURE and WAYLAND_DISPLAY to the compositor that runs
find_it() {
    local lock display
    for lock in "$XDG_RUNTIME_DIR"/hypr/*/hyprland.lock; do
        { read -r pid; read -r display; } < "$lock" 2> /dev/null || continue
        [[ $(readlink "/proc/$pid/exe") == *[Hc]* ]] && kill -0 "$pid" 2> /dev/null || continue
        lock=${lock%/*}
        export HYPRLAND_INSTANCE_SIGNATURE=${lock##*/} WAYLAND_DISPLAY=$display
        timeout 2 hyprctl monitors -j 2> /dev/null | jq -e 'length > 0' > /dev/null 2>&1 && return 0
    done
    return 1
}
who() { case "$(readlink "/proc/$pid/exe")" in "$other") echo other ;; */Hyprland) echo default ;; *) echo nobody ;; esac; }
# waits up to $2 s until $1 (other or default) runs
runs() { for _ in $(seq $(($2 * 5))); do find_it && [[ $(who) == "$1" ]] && return 0; sleep 0.2; done; return 1; }
layer() { hyprctl layers -j 2> /dev/null | jq -r --arg n "$1" '[.[].levels[][] | select(.namespace == $n)] | first // empty | "\(.x) \(.y) \(.w) \(.h)"'; }
layer_there() { for _ in $(seq 100); do [[ -n $(layer "$1") ]] && { sleep 0.8; return 0; }; sleep 0.2; done; return 1; }
click() { # from the right and lower edge of a layer inwards
    local x y w h
    read -r x y w h < <(layer "$1")
    python3 "$TL_REPO/tests/wl_virtual_click.py" 1920 1200 $((x + w - $2)) $((y + h - $3)) 2>> "$TL_OUT/click.err"
}
login() { # $1 = case, $2 = seconds for a yes, $3 = and until a freeze
    name=$1
    mkdir -p "${once%/*}"
    [[ -n ${NO_MARK:-} ]] || echo "$other" > "$once"
    unset HYPRLAND_INSTANCE_SIGNATURE
    WAYLAND_DISPLAY=$KWIN_DISPLAY KOOMPI_TEST_TRIAL_SECONDS=$2 KOOMPI_TEST_FREEZE_SECONDS=$3 bash "$SESSION" > /dev/null 2>&1 &
    session=$!
}
# the default runs, asks nothing, and a new terminal opens in it
came_back() {
    if ! runs default "$1"; then note after "nobody"; return; fi
    hyprctl dispatch "hl.dsp.exec_cmd(\"kitty -o confirm_os_window_close=0 --class after\")" > /dev/null
    for _ in $(seq 40); do hyprctl clients -j | jq -e 'any(.[]; .class == "after")' > /dev/null && break; sleep 0.2; done
    note after "default, terminal $(hyprctl clients -j | jq 'any(.[]; .class == "after")'), locked $(tr '\0' ' ' < "/proc/$pid/cmdline" | grep -c -- --locked), question $([[ -n $(layer quickshell:trial)$(layer quickshell:trialWayBack) ]] && echo there || echo none)"
}
logout() {
    kill -TERM "$session"
    wait "$session"
    note rc "$?"
    note mark "$([[ -e $once ]] && echo there || echo gone)"
    note log "$(cat "$(ls -t "$XDG_STATE_HOME"/koompi/sessions/*.log | head -1)" | grep -o 'compositor .*starting Hyprland instead\|is kept for this login' | tail -1)"
}

login silent 8 15
runs other 20; note first "$(who)"
came_back 40
logout

login blind 14 15
runs other 20 && layer_there quickshell:trial; note asked "$?"
for _ in 1 2 3; do wtype -k Shift_R -k Return -k space; sleep 0.5; done
note after-keys "$(cat "$XDG_RUNTIME_DIR"/koompi-trial-*.left)" # a number, not "kept"
came_back 40
logout

login yes 14 15
runs other 20 && layer_there quickshell:trial
click quickshell:trial 65 45
sleep 14
runs other 1; note kept "$(who)"
layer_there quickshell:trialWayBack
click quickshell:trialWayBack 45 28; layer_there quickshell:trial; click quickshell:trial 160 45
came_back 40
logout

login locked 10 6
runs other 20 && layer_there quickshell:trial
click quickshell:trial 65 45
sleep 1.5
qs -c koompi ipc call lock activate > /dev/null 2>&1 || hyprctl dispatch 'hl.dsp.global("quickshell:lock")' > /dev/null
sleep 3
kill -STOP "$pid"
came_back 40
logout

login time 8 15
runs other 20 && layer_there quickshell:trial
hyprctl dispatch 'hl.dsp.global("quickshell:lock")' > /dev/null
sleep 2
before=$(cat "$XDG_RUNTIME_DIR"/koompi-trial-*.left)
sleep 10
note stood "$([[ $(cat "$XDG_RUNTIME_DIR"/koompi-trial-*.left) == "$before" ]] && echo yes || echo "no, $before")"
runs other 1; note still "$(who)"
logout

login crash 60 15
runs other 20 && layer_there quickshell:trial
kill -SEGV "$pid"
came_back 40
logout

NO_MARK=1 login next 60 15
runs default 20; note first "$(who)"
logout
