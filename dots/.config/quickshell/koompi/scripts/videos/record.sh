#!/usr/bin/env bash

CONFIG_FILE="$HOME/.config/koompi/config.json"
JSON_PATH=".screenRecord.savePath"

# a missing or null key reads as nothing, not as the word "null"
CUSTOM_PATH=$(jq -r "$JSON_PATH // empty" "$CONFIG_FILE" 2>/dev/null)

# the Videos folder, found as the settings find it (Qt's MoviesLocation): the XDG user dir, else ~/Videos
videos_dir() {
    local dir=""
    command -v xdg-user-dir > /dev/null 2>&1 && dir="$(xdg-user-dir VIDEOS)"
    if [[ -n "$dir" && "$dir" != "$HOME" ]]; then
        printf '%s\n' "$dir"
    else
        printf '%s\n' "$HOME/Videos"
    fi
}

RECORDING_DIR=""

if [[ -n "$CUSTOM_PATH" ]]; then
    RECORDING_DIR="$CUSTOM_PATH"
else
    RECORDING_DIR="$(videos_dir)"
fi

getdate() {
    date '+%Y-%m-%d_%H.%M.%S'
}
# the default output's monitor, by name; listing every monitor source gave one line per sink
getaudiooutput() {
    printf '%s.monitor\n' "$(pactl get-default-sink)"
}
getactivemonitor() {
    hyprctl monitors -j | jq -r '.[] | select(.focused == true) | .name'
}

mkdir -p "$RECORDING_DIR"
cd "$RECORDING_DIR" || exit

# parse --region <value> without modifying $@ so other flags like --fullscreen still work
ARGS=("$@")
MANUAL_REGION=""
SOUND_FLAG=0
FULLSCREEN_FLAG=0
for ((i=0;i<${#ARGS[@]};i++)); do
    if [[ "${ARGS[i]}" == "--region" ]]; then
        if (( i+1 < ${#ARGS[@]} )); then
            MANUAL_REGION="${ARGS[i+1]}"
        else
            notify-send "Recording cancelled" "No region specified for --region" -a 'Recorder' & disown
            exit 1
        fi
    elif [[ "${ARGS[i]}" == "--sound" ]]; then
        SOUND_FLAG=1
    elif [[ "${ARGS[i]}" == "--fullscreen" ]]; then
        FULLSCREEN_FLAG=1
    fi
done

# gpu-screen-recorder encodes on the GPU, which matters most on a weak laptop; wf-recorder is the fallback
recorder() {
    if command -v gpu-screen-recorder > /dev/null 2>&1; then
        echo gpu-screen-recorder
    else
        echo wf-recorder
    fi
}

# $1 the file; the target is in gsr_target and wf_target, set below
record_with_gsr() {
    local audio=()
    [[ $SOUND_FLAG -eq 1 ]] && audio=(-a default_output)
    gpu-screen-recorder "${gsr_target[@]}" -f 60 "${audio[@]}" -o "$1"
}

record_with_wf() {
    local audio=()
    [[ $SOUND_FLAG -eq 1 ]] && audio=(--audio="$(getaudiooutput)")
    wf-recorder "${wf_target[@]}" --pixel-format yuv420p -f "$1" -t "${audio[@]}"
}

# pgrep cannot find gpu-screen-recorder: its name is longer than the 15 characters the kernel keeps
if running="$(pidof gpu-screen-recorder wf-recorder)"; then
    notify-send "Recording Stopped" "Stopped" -a 'Recorder' &
    read -r -a pids <<< "$running"
    # SIGINT is the stop that has gpu-screen-recorder finish the file; wf-recorder takes it the same
    kill -INT "${pids[@]}"
else
    if [[ $FULLSCREEN_FLAG -eq 1 ]]; then
        monitor="$(getactivemonitor)"
        gsr_target=(-w "$monitor")
        wf_target=(-o "$monitor")
    else
        # If a manual region was provided via --region, use it; otherwise run slurp as before.
        if [[ -n "$MANUAL_REGION" ]]; then
            region="$MANUAL_REGION"
        else
            if ! region="$(slurp 2>&1)"; then
                notify-send "Recording cancelled" "Selection was cancelled" -a 'Recorder' & disown
                exit 1
            fi
        fi
        # slurp's "x,y wxh" for wf-recorder, WxH+X+Y for gpu-screen-recorder
        if [[ ! $region =~ ^(-?[0-9]+),(-?[0-9]+)\ ([0-9]+)x([0-9]+)$ ]]; then
            notify-send "Recording cancelled" "Not a region: $region" -a 'Recorder' & disown
            exit 1
        fi
        gsr_target=(-w region -region "${BASH_REMATCH[3]}x${BASH_REMATCH[4]}+${BASH_REMATCH[1]}+${BASH_REMATCH[2]}")
        wf_target=(--geometry "$region")
    fi

    file="recording_$(getdate).mp4"
    notify-send "Starting recording" "$file" -a 'Recorder' & disown
    if [[ $(recorder) == gpu-screen-recorder ]]; then
        record_with_gsr "./$file"
    else
        record_with_wf "./$file"
    fi
fi
