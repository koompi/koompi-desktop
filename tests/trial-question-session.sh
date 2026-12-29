#!/usr/bin/env bash
# trial-question-session.sh: the nested half of tests/test_trial_question.sh, run inside tests/with-nested-hyprland.sh. The
# files that koompi-session keeps are written by hand here; real keys, a real pointer, and one reading a line in $TQ_OUT/readings
set -uo pipefail
note() { printf '%s %s\n' "$1" "$2" >> "$TQ_OUT/readings"; }

mkdir -p "$HOME/.config/quickshell" "$HOME/.config/koompi" "$XDG_STATE_HOME/quickshell/user" "$HOME/stubs"
ln -s "$TQ_REPO/dots/.config/quickshell/koompi" "$HOME/.config/quickshell/koompi"
ln -s "$TQ_REPO/dots/.config/fontconfig" "$HOME/.config/fontconfig"
echo greeted > "$XDG_STATE_HOME/quickshell/user/first_run.txt"
printf '{"windows": {"workspaceHelp": false}, "policies": {"ai": 0}}\n' > "$HOME/.config/koompi/config.json"
printf '#!/usr/bin/env bash\nexit 0\n' > "$HOME/stubs/easyeffects"
for name in koompi-shelld curl wget; do printf '#!/usr/bin/env bash\nexit 1\n' > "$HOME/stubs/$name"; done
chmod +x "$HOME/stubs"/*
export PATH="$HOME/stubs:$PATH"

QS=""
trap '[[ -n $QS ]] && { kill "$QS" 2> /dev/null; wait "$QS" 2> /dev/null; }' EXIT
trial=$TQ_OUT/trial
read -r MW MH < <(hyprctl monitors -j | jq -r '.[0] | "\(.width) \(.height)"')

shell() { # starts the shell anew, with the environment it is given
    [[ -n $QS ]] && { kill "$QS"; wait "$QS"; } 2> /dev/null
    "$@" qs -c koompi >> "$TQ_OUT/qs.log" 2>&1 &
    QS=$!
    for _ in $(seq 1 120); do qs -c koompi ipc show > /dev/null 2>&1 && break; sleep 0.5; done
    for _ in $(seq 1 40); do hyprctl layers -j | grep -q '"quickshell:bar"' && break; sleep 0.25; done
}
answer() { [[ -e $trial.answer ]] && head -n 1 "$trial.answer" | tr -d '\n' || printf none; }
# a layer of the question, "x y w h", or nothing once it is gone
layer() { hyprctl layers -j | jq -r --arg n "$1" '[.[].levels[][] | select(.namespace == $n)] | first // empty | "\(.x) \(.y) \(.w) \(.h)"'; }
await() { # $1 namespace, $2 there or gone
    for _ in $(seq 1 40); do
        if [[ $2 == there ]]; then [[ -n $(layer "$1") ]] && break; else [[ -z $(layer "$1") ]] && break; fi
        sleep 0.1
    done
    sleep 0.6
}
state() { printf '%s' "$([[ -n $(layer quickshell:trial) ]] && printf question)$([[ -n $(layer quickshell:trialWayBack) ]] && printf pill)"; }
shot() { grim "$TQ_OUT/$1.png"; }
# clicks from the right and lower edge of a layer inwards
click() {
    local x y w h
    read -r x y w h < <(layer "$1")
    python3 "$TQ_REPO/tests/wl_virtual_click.py" "$MW" "$MH" $((x + w - $2)) $((y + h - $3)) 2>> "$TQ_OUT/click.err"
    sleep 0.6
}
# where the buttons are: the card's edge is 26 px in with its shadow and padding, the right one is some 80 px wide
right() { click quickshell:trial 65 45; }
left() { click quickshell:trial 160 45; }

shell env -u KOOMPI_TRIAL
note without "$([[ -n $(layer quickshell:bar) ]] && printf bar) $(state)"
rm -f "$trial".*

echo 90 > "$trial.left"
shell env KOOMPI_TRIAL="$trial"
await quickshell:trial there
for _ in $(seq 1 30); do [[ $(answer) == asked ]] && break; sleep 0.1; done
note asked "$(answer) $(state)"
shot asking
echo 41 > "$trial.left"
sleep 0.5
shot asking-later

# somebody who sees nothing: these must not be a yes, nor go back
for key in Return space Tab Return KP_Enter Escape y; do wtype -k Shift_R -k "$key"; sleep 0.2; done
note keys "$(answer) $(state)"

right
note keep "$(answer) $(state)"
# a yes that koompi-session never heard: it goes on counting
rm "$trial.answer"
echo 40 > "$trial.left"
sleep 0.6
note keep-again "$(answer) $(state)"
echo kept > "$trial.left"
await quickshell:trialWayBack there
shot kept

click quickshell:trialWayBack 45 28
await quickshell:trial there
shot leaving
note leaving "$(answer) $(state)"
right
note stay "$(answer) $(state)"
click quickshell:trialWayBack 45 28
await quickshell:trial there
left
note back "$(answer) $(state)"
rm "$trial.answer"
echo 39 > "$trial.left"
sleep 0.6
note back-again "$(answer) $(state)"
echo kept > "$trial.left"

# a shell that is started anew after the yes doesn't ask again
rm -f "$trial.answer"
shell env KOOMPI_TRIAL="$trial"
await quickshell:trialWayBack there
note anew "$(answer) $(state)"
