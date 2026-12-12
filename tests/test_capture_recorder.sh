#!/usr/bin/env bash
# scripts/videos/record.sh records with gpu-screen-recorder when it is on PATH and with wf-recorder otherwise, the
# whole monitor and a region alike, and a second run stops whichever one runs with SIGINT (the stop that has
# gpu-screen-recorder finish its file). Each case runs in a home of its own with a PATH of stubs and the few real tools
# the script needs, so the machine's own recorders are never found. A stub recorder writes down its arguments and stays
# up until a signal, which it writes down too; pidof is a stub that names only this test's recorders, never the host's.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$REPO_ROOT/dots/.config/quickshell/koompi/scripts/videos/record.sh"

for tool in jq python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed"; exit 0; }
done

failed=0
bad() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

WORK="$(mktemp -d)"
cleanup() {
    local pidfile
    for pidfile in "$WORK"/*/*.pid; do [[ -s $pidfile ]] && kill "$(cat "$pidfile")" 2> /dev/null; done
    rm -rf "$WORK"
}
trap cleanup EXIT

mkdir -p "$WORK/tools"
for tool in bash env jq date mkdir python3 cat rm sleep; do
    ln -s "$(command -v "$tool")" "$WORK/tools/$tool"
done

# $1 the case's directory, $2 the recorder's name
stub_recorder() {
    cat > "$1/bin/$2" << SH
#!/usr/bin/env bash
printf '%s %s\n' "$2" "\$*" >> "$1/asked"
exec python3 -I -c '
import os, signal, sys, time
log, pidfile, name = sys.argv[1:4]
open(pidfile, "w").write(str(os.getpid()))
def stop(signum, _):
    open(log, "a").write("%s %s\n" % (signal.Signals(signum).name, name))
    os.unlink(pidfile)
    sys.exit(0)
signal.signal(signal.SIGINT, stop)
signal.signal(signal.SIGTERM, stop)
time.sleep(30)
' "$1/asked" "$1/$2.pid" "$2"
SH
}

# $1 the case's name, then the recorders it has
make_case() {
    local dir="$WORK/$1" tool
    shift
    mkdir -p "$dir/bin" "$dir/home/.config/koompi"
    : > "$dir/asked"
    for tool in notify-send slurp; do
        printf '#!/usr/bin/env bash\nprintf "%%s %%s\\n" %q "$*" >> %q\n' "$tool" "$dir/asked" > "$dir/bin/$tool"
    done
    printf '#!/usr/bin/env bash\necho %q\n' '[{"name":"DP-7","focused":true},{"name":"HDMI-A-1","focused":false}]' > "$dir/bin/hyprctl"
    printf '#!/usr/bin/env bash\n[[ $* == get-default-sink ]] && echo alsa_output.test-sink\n' > "$dir/bin/pactl"
    cat > "$dir/bin/pidof" << SH
#!/usr/bin/env bash
found=()
for name in "\$@"; do
    [[ -s "$dir/\$name.pid" ]] && found+=("\$(cat "$dir/\$name.pid")")
done
(( \${#found[@]} )) || exit 1
echo "\${found[*]}"
SH
    for tool in "$@"; do stub_recorder "$dir" "$tool"; done
    chmod +x "$dir/bin"/*
}

# $1 the case's name, then record.sh's arguments; record.sh stays up while it records, so it runs in the background
record() {
    local dir="$WORK/$1"
    shift
    (cd "$dir/home" && env -i HOME="$dir/home" PATH="$dir/bin:$WORK/tools" "$WORK/tools/bash" "$SCRIPT" "$@" >> "$dir/out" 2>&1) &
}

# $1 the case's name, $2 a line asked must hold (an extended regex)
wait_for() {
    local _
    for _ in $(seq 1 50); do grep -qE "$2" "$WORK/$1/asked" && return 0; sleep 0.1; done
    return 1
}

# $1 the case's name, $2 the recorder that should run, $3 its argument line (regex), then record.sh's arguments
case_records() {
    local name=$1 want=$2 args=$3 dir="$WORK/$1"
    shift 3
    record "$name" "$@"
    if ! wait_for "$name" "^$want "; then
        bad "$name: $want was not started: $(tr '\n' '|' < "$dir/asked")"
        return
    fi
    grep -qE "^$want $args$" "$dir/asked" || bad "$name: $want was asked: $(grep "^$want " "$dir/asked")"
    [[ $(grep -cE '^(gpu-screen-recorder|wf-recorder) ' "$dir/asked") == 1 ]] || bad "$name: more than one recorder started"
    for _ in $(seq 1 50); do [[ -s "$dir/$want.pid" ]] && break; sleep 0.1; done
    record "$name"
    if ! wait_for "$name" "^(SIGINT|SIGTERM) "; then
        bad "$name: the second run did not stop $want: $(tr '\n' '|' < "$dir/asked")"
        return
    fi
    grep -qx "SIGINT $want" "$dir/asked" || bad "$name: $want was stopped with $(grep -E '^SIG' "$dir/asked")"
    wait_for "$name" '^notify-send Recording Stopped' || bad "$name: no notice that the recording stopped"
    [[ $(grep -cE '^(gpu-screen-recorder|wf-recorder) ' "$dir/asked") == 1 ]] || bad "$name: the second run started a recorder"
    wait
}

file='\./recording_[0-9_.-]+\.mp4'

make_case gsr-screen gpu-screen-recorder
case_records gsr-screen gpu-screen-recorder "-w DP-7 -f 60 -o $file" --fullscreen
make_case gsr-screen-sound gpu-screen-recorder wf-recorder
case_records gsr-screen-sound gpu-screen-recorder "-w DP-7 -f 60 -a default_output -o $file" --fullscreen --sound
make_case gsr-region gpu-screen-recorder wf-recorder
case_records gsr-region gpu-screen-recorder "-w region -region 640x360\+10\+20 -f 60 -o $file" --region '10,20 640x360'
make_case wf-screen-sound wf-recorder
case_records wf-screen-sound wf-recorder "-o DP-7 --pixel-format yuv420p -f $file -t --audio=alsa_output\.test-sink\.monitor" --fullscreen --sound
make_case wf-region wf-recorder
case_records wf-region wf-recorder "--geometry 10,20 640x360 --pixel-format yuv420p -f $file -t" --region '10,20 640x360'

(( failed )) && exit 1
echo "ok   record.sh: gpu-screen-recorder when it is installed (monitor, region, default_output for sound), else wf-recorder (the default sink's monitor); a second run stops either with SIGINT"
