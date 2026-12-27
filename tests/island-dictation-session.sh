#!/usr/bin/env bash
# island-dictation-session.sh kiri|looks: tests/test_island_dictation_session.sh's sessions. Each runs the repo's
# Hyprland config and the whole shell nested in a headless KWin (tests/with-nested-hyprland.sh), with a HOME and runtime
# dir of its own, under prlimit --core=1.
#   kiri: the real Kiri ($KIRI_BIN, built from the Kiri repo; models from $KIRI_MODELS; speech from $KIRI_WAV) dictates
#     into the nested session. Nothing of it reaches the desktop: ydotool, wtype, xdotool, wl-copy, wl-paste and
#     swaymsg are stand-ins that write down what they are asked, pw-record is a stand-in that plays the WAV's samples at
#     their own pace, ALSA has an empty config and there is no PipeWire socket, so no fallback finds a real microphone
#     or speaker, and Kiri's daemon and pid file are in the session's runtime dir. Read back:
#       a session, through a relay that stamps every line: the shell answers draws:true; Kiri sends listening, a level
#         at 15 Hz or more that moves, the words so far, then transcribing, typing and done with the text; the island
#         peeks listening with a moving level and the words, then the rest; Kiri maps no layer of its own the whole
#         time; the stand-in ydotool is asked to type exactly the text done carries, and Kiri's separating space
#       `kiri cancel` mid-session: the peek goes within 2 s and nothing is typed; a Kiri killed with SIGKILL: the peek
#         goes within 2 s
#       two outputs: with focus on the second, the peek is there and the first has no island layer
#       Khmer: `kiri voice --lang km` says there is no Khmer model and no audio is sent anywhere; an English model
#         missing: what is wrong and the command that fixes it; nothing heard: "Didn't hear anything"
#       fallback: with no shell, a stale socket, a server that answers draws:false and one that never answers, Kiri
#         maps its own pill
#   looks: dark and light, glass and solid (glass needs the real koompi-shelld; without it those looks are skipped),
#     each state of a session from tests/kiri-standin.py: the peek hangs from the bar's lower edge with no line where
#     they meet (tests/island-two-outputs-session.sh's measure: the step at the join no more than 2 levels past the
#     rows either side), and a crop of each state is kept when DICTATION_SHOTS names a directory
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
part=${1:-}
[[ $part == kiri || $part == looks ]] || { echo "usage: island-dictation-session.sh kiri|looks" >&2; exit 2; }

if [[ ${2:-} != --inner ]]; then
    for tool in Hyprland hyprctl kwin_wayland dbus-run-session qs jq grim magick python3; do
        command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, the dictation session ($part) not run"; exit 0; }
    done
    [[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }
    if [[ $part == kiri ]]; then
        [[ -n ${KIRI_BIN:-} && -x ${KIRI_BIN:-} ]] || { echo "skip: KIRI_BIN does not name a built kiri, the dictation end to end not run"; exit 0; }
        [[ -f ${KIRI_MODELS:-}/silero_vad_v4.onnx && -d ${KIRI_MODELS:-}/parakeet-tdt-0.6b-v3-int8 ]] \
            || { echo "skip: KIRI_MODELS has no silero_vad_v4.onnx and parakeet-tdt-0.6b-v3-int8, the dictation end to end not run"; exit 0; }
        [[ -f ${KIRI_WAV:-} ]] || { echo "skip: KIRI_WAV names no WAV of English speech, the dictation end to end not run"; exit 0; }
        command -v ffmpeg > /dev/null 2>&1 || { echo "skip: ffmpeg not installed, the stand-in microphone cannot play the WAV"; exit 0; }
    fi
    # the real daemon for the bar's glass; without it the glass looks are skipped
    ISLAND_SHELLD="${KOOMPI_SHELLD_BIN:-}"
    for candidate in "$HOME/.local/bin/koompi-shelld" "$REPO_ROOT/shell-services/target/release/koompi-shelld"; do
        [[ -n $ISLAND_SHELLD && -x $ISLAND_SHELLD ]] && break
        ISLAND_SHELLD="$candidate"
    done
    [[ -x $ISLAND_SHELLD ]] || ISLAND_SHELLD=""
    export ISLAND_SHELLD
    core=()
    command -v prlimit > /dev/null 2>&1 && core=(prlimit --core=1 --)
    "${core[@]}" "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "${BASH_SOURCE[0]}" "$part" --inner
    rc=$?
    (( rc == 77 )) && { echo "skip: Hyprland or KWin not installed"; exit 0; }
    exit "$rc"
fi

failed=0
fail() { printf 'FAIL: %s\n' "$1"; failed=$(( failed + 1 )); }
pass() { printf 'PASS %s\n' "$1"; }
info() { printf 'INFO %s\n' "$1"; }
now() { date +%s%3N; }

# the shell as a session starts it, with nothing of the host
mkdir -p "$HOME/.config/quickshell" "$HOME/.config/koompi" "$HOME/.local/state/quickshell/user/generated" "$HOME/stubs"
ln -s "$SHELL_ROOT" "$HOME/.config/quickshell/koompi"
ln -s "$REPO_ROOT/dots/.config/fontconfig" "$HOME/.config/fontconfig"
echo greeted > "$HOME/.local/state/quickshell/user/first_run.txt"
# the tab is off by default; the peek's span is read across it, so it is on
echo '{"windows": {"workspaceHelp": false}, "light": {"night": {"automatic": false}}, "island": {"tab": true}}' > "$HOME/.config/koompi/config.json"
printf '#!/usr/bin/env bash\nexec cat > /dev/null\n' > "$HOME/stubs/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 0\n' > "$HOME/stubs/easyeffects"
printf '#!/usr/bin/env bash\ncase " $* " in *" kded6 "* | *" mako "* | *" dunst "*) exit 1 ;; esac\nexec %q "$@"\n' "$(command -v pidof)" > "$HOME/stubs/pidof"
shelld="$HOME/stubs/koompi-shelld"
if [[ -n ${ISLAND_SHELLD:-} ]]; then
    # the daemon asked for its hyprland service alone, on no system bus, so it reads the nested session and nothing else
    printf '#!/usr/bin/env bash\nexport DBUS_SYSTEM_BUS_ADDRESS=unix:path=%q\njq -c --unbuffered %q | %q\n' "$HOME/no-system-bus" \
        'if .cmd == "subscribe" then .services |= map(select(. == "hyprland")) else . end' "$ISLAND_SHELLD" > "$HOME/stubs/koompi-shelld-real"
    shelld="$HOME/stubs/koompi-shelld-real"
fi
chmod +x "$HOME/stubs"/*
export PATH="$HOME/stubs:$PATH" KOOMPI_SHELLD="$shelld"
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$HOME/no-system-bus"
crashes="$XDG_CACHE_HOME/quickshell/crashes"
gen="$HOME/.local/state/quickshell/user/generated"
jq ".dark | del(.source_color)" "$SHELL_ROOT/scripts/colors/palette.json" > "$gen/colors.json"

QS=""
declare -A FD PID
cleanup() {
    for name in "${!PID[@]}"; do kill "${PID[$name]}" 2> /dev/null; done
    for pid in $(session_kiri); do kill -9 "$pid" 2> /dev/null; done
    [[ -n $QS ]] && { kill "$QS" 2> /dev/null; wait "$QS" 2> /dev/null; }
    hyprctl output remove HEADLESS-2 > /dev/null 2>&1
}
# every kiri this session started, found by its HOME
session_kiri() {
    local p
    for p in /proc/[0-9]*; do
        [[ "$(cat "$p/comm" 2> /dev/null)" == kiri ]] || continue
        tr '\0' '\n' < "$p/environ" 2> /dev/null | grep -qxF "HOME=$HOME" && echo "${p#/proc/}"
    done
}
trap cleanup EXIT

a="$(hyprctl -j monitors | jq -r '.[0].name')"
focus() { hyprctl dispatch "hl.dsp.focus({ monitor = \"$1\" })" > /dev/null; }
mon() { hyprctl -j monitors | jq -r --arg m "$1" ".[] | select(.name == \$m) | $2"; }
bar_edge() { mon "$1" '.y + .reserved[1]'; }
# "x,y wxh" of layer quickshell:$2 on output $1, nothing when it has none
layer_on() {
    hyprctl -j layers | jq -r --arg m "$1" --arg ns "quickshell:$2" \
        '.[$m].levels // {} | [.[][] | select(.namespace == $ns)] | first // empty | "\(.x),\(.y) \(.w)x\(.h)"'
}
# the layers a process maps, on any output: "namespace@output ..."
layers_of() {
    hyprctl -j layers | jq -r --argjson p "$1" '[to_entries[] | .key as $m | .value.levels[][] | select(.pid == $p) | "\(.namespace)@\($m)"] | join(" ")'
}
call() { qs -c koompi ipc call -- "$@" 2> /dev/null < /dev/null; }
prop() { qs -c koompi ipc prop get "$1" "$2" 2> /dev/null < /dev/null; }
start_shell() {
    qs -c koompi >> "$HOME/qs.log" 2>&1 &
    QS=$!
    for _ in $(seq 1 120); do qs -c koompi ipc show > /dev/null 2>&1 && break; sleep 0.5; done
    sleep 2
}
alive() {
    local state=""
    [[ -r /proc/$QS/stat ]] && state="$(sed 's/^.*) //' "/proc/$QS/stat" | cut -d' ' -f1)"
    [[ -n $state && $state != Z ]] && ! compgen -G "$crashes/*" > /dev/null
}
# waits up to $2 ms for the island's state to be $1; prints the ms it took, or "never"
until_island() {
    local t0
    t0=$(now)
    while (( $(now) - t0 <= $2 )); do
        [[ "$(prop island state)" == "$1" ]] && { echo $(( $(now) - t0 )); return 0; }
        sleep 0.05
    done
    echo never
    return 1
}
# waits up to $2 ms for the session's state to be $1
until_dictation() {
    local t0
    t0=$(now)
    while (( $(now) - t0 <= $2 )); do
        [[ "$(prop dictation state)" == "$1" ]] && return 0
        sleep 0.1
    done
    return 1
}
shots="${DICTATION_SHOTS:-}"
[[ -n $shots ]] && mkdir -p "$shots"
# a crop of output $1 around the island, kept as $2.png when DICTATION_SHOTS is set; the full shot stays at $HOME/$2.png
shot() {
    grim -o "$1" "$HOME/$2.png" 2> /dev/null || return 1
    [[ -n $shots ]] || return 0
    local cx=$(( $(mon "$1" .width) / 2 ))
    magick "$HOME/$2.png" -crop "560x$(( $(bar_edge "$1") - $(mon "$1" .y) + 110 ))+$(( cx - 280 ))+0" +repage "$shots/$2.png"
}
# the worst step across the join at row $2 in shot $1, down columns $3...: the change from the bar's last row to the
# island's first, less the largest change between neighbouring rows in the 4 rows above and the 9 below (as
# tests/island-two-outputs-session.sh measures it); "worst x:step/above/below ..."
join_excess() {
    local img=$1 join=$2 worst=-255 details="" x got
    shift 2
    for x in "$@"; do
        got="$(magick "$img" -crop "1x20+$x+$(( join - 10 ))" +repage -depth 8 txt:- | awk -F'[()]' 'NR > 1 { split($2, c, ","); r[NR-2] = c[1]; g[NR-2] = c[2]; b[NR-2] = c[3] }
            function d(i,  m, v) { m = r[i] - r[i+1]; if (m < 0) m = -m; v = g[i] - g[i+1]; if (v < 0) v = -v; if (v > m) m = v; v = b[i] - b[i+1]; if (v < 0) v = -v; if (v > m) m = v; return m }
            END { a = 0; for (i = 6; i < 9; i++) if (d(i) > a) a = d(i); u = 0; for (i = 10; i < 19; i++) if (d(i) > u) u = d(i); print d(9) - (a > u ? a : u), d(9) "/" a "/" u }')"
        (( ${got%% *} > worst )) && worst=${got%% *}
        details+=" $x:${got#* }"
    done
    echo "$worst$details"
}
# the peek's columns in shot $1 against the shot at rest $2 on output $3: where they differ a row under the bar's edge,
# across the tab, which is in both, with no gap wider than 8 px; "left right" in the output's columns. A pixel differs by
# its most different channel: as one grey, the dark peek is within 2% of the busy wallpaper's dark stripes
peek_span() {
    local wide edge
    wide=$(mon "$3" .width) edge=$(( $(bar_edge "$3") - $(mon "$3" .y) ))
    magick "$1" "$2" -compose difference -composite -crop "${wide}x1+0+$(( edge + 2 ))" +repage -separate -evaluate-sequence max -threshold 2% txt:- \
        | awk -F'[,:]' -v c="$(( wide / 2 ))" -v g=8 'NR > 1 && /#FFFFFF/ { on[$1] = 1 } END {
            for (l = c; l > c - 60 && !on[l]; l--); for (r = c; r < c + 60 && !on[r]; r++);
            if (!on[l] || !on[r]) { print 0, 0; exit }
            for (i = l - 1; i >= l - g && i >= 0; i--) if (on[i]) l = i
            for (i = r + 1; i <= r + g; i++) if (on[i]) r = i
            print l, r }'
}
# session NAME ARGS...: a stand-in Kiri (tests/kiri-standin.py) saying hello; say NAME LINE... sends lines; hangup NAME
# closes its input and it hangs up as a Kiri that quits
session() {
    local name=$1 fd
    shift
    rm -f "$HOME/$name.in"
    mkfifo "$HOME/$name.in"
    python3 -I "$REPO_ROOT/tests/kiri-standin.py" --no-pidfile "$@" < "$HOME/$name.in" > "$HOME/$name.out" 2>&1 &
    PID[$name]=$!
    exec {fd}> "$HOME/$name.in"
    FD[$name]=$fd
    for _ in $(seq 1 60); do [[ -s "$HOME/$name.out" ]] && break; sleep 0.05; done
}
say() {
    local name=$1
    shift
    printf '%s\n' "$@" >&"${FD[$name]}"
}
hangup() {
    local fd=${FD[$1]}
    exec {fd}>&-
    wait "${PID[$1]}" 2> /dev/null
    unset "PID[$1]"
}
# palette $1 (dark or light), glass $2 (true or false), wallpaper $3
look() {
    jq ".$1 | del(.source_color)" "$SHELL_ROOT/scripts/colors/palette.json" > "$gen/colors.json"
    jq --arg w "$3" --argjson g "$2" '.background.wallpaperPath = $w | .bar.smartTransparency = $g' "$HOME/.config/koompi/config.json" > "$HOME/config.tmp" \
        && mv "$HOME/config.tmp" "$HOME/.config/koompi/config.json"
}

# ------------------------------------------------------------------------------------------------------------- looks
if [[ $part == looks ]]; then
    size="$(mon "$a" '"\(.width)x\(.height)"')"
    wide="${size%x*}"
    magick -size "$size" xc:'#6a7080' "$HOME/flat.png"
    magick -size "$size" xc:'#d0d4dc' -fill '#1a1d24' -draw "rectangle 0,0 $(( wide - 1 )),139" "$HOME/dark-top.png"
    magick -size "$size" xc:'#20232a' -fill '#e4e6ea' -draw "rectangle 0,0 $(( wide - 1 )),139" "$HOME/light-top.png"
    magick -size "$size" xc:'#d0d4dc' \( -size "${wide}x140" xc:'#1a1d24' xc:'#e4c070' -fx 'i%29<13 ? u : v' \) -geometry +0+0 -composite "$HOME/busy-top.png"
    look dark false "$HOME/flat.png"
    focus "$a"
    start_shell
    looks=("dark glass dark-top" "dark solid busy-top" "light glass light-top" "light solid flat")
    [[ -n ${ISLAND_SHELLD:-} ]] || { info "no koompi-shelld: the glass looks are skipped (glass needs its window list)"; looks=("dark solid busy-top" "light solid flat"); }
    for spec in "${looks[@]}"; do
        read -r mode bar wall <<< "$spec"
        tag="$mode-$bar"
        before=$failed
        alive || { fail "$tag: the shell died"; break; }
        look "$mode" "$([[ $bar == glass ]] && echo true || echo false)" "$HOME/$wall.png"
        sleep 4
        edge=$(( $(bar_edge "$a") - $(mon "$a" .y) ))
        grim -o "$a" "$HOME/rest-$tag.png"

        session L --state listening
        say L '{"partial":"Meet me at the station at five"}' "levels 2"
        sleep 1
        [[ "$(prop island state)" == peek ]] || fail "$tag: no peek for a listening session"
        shot "$a" "listening-$tag"
        sleep 1.4
        say L '{"state":"transcribing"}'
        sleep 0.8
        shot "$a" "transcribing-$tag"
        # the join, where the peek is plain: right of "Transcribing", in the width the words left it
        read -r l r <<< "$(peek_span "$HOME/transcribing-$tag.png" "$HOME/rest-$tag.png" "$a")"
        w=$(( r - l + 1 ))
        if (( w < 180 )); then
            fail "$tag: the peek not found in the shot (columns $l..$r)"
        else
            seam="$(join_excess "$HOME/transcribing-$tag.png" "$edge" $(( r - 30 )) $(( r - 56 )) $(( r - 90 )) $(( r - 120 )))"
            (( ${seam%% *} <= 2 )) || fail "$tag: a line where the peek meets the bar, a step ${seam%% *} levels past the rows either side (column:step/above/below${seam#* })"
            info "$tag, the join under a ${w} px peek: worst ${seam%% *} past the rows either side (column:step/above/below${seam#* })"
        fi
        say L '{"state":"done","text":"Meet me at the station at five."}'
        sleep 0.4
        shot "$a" "done-$tag"
        hangup L
        until_island rest 3000 > /dev/null || fail "$tag: the done peek did not go"

        session N --state listening
        say N '{"state":"no_speech"}'
        sleep 0.5
        shot "$a" "no-speech-$tag"
        hangup N
        until_island rest 3000 > /dev/null || fail "$tag: Didn't hear anything did not go"

        session E --state starting
        say E '{"state":"error","reason":"no_model","lang":"en","fix":"kiri model download parakeet","message":"Speech model not installed","hint":"Run: kiri model download parakeet"}'
        sleep 0.7
        shot "$a" "error-english-$tag"
        say E '{"state":"cancelled"}'
        hangup E
        session K --lang km --state starting
        say K '{"state":"error","reason":"no_model","lang":"km","fix":"","message":"No Khmer model loaded","hint":""}'
        sleep 0.7
        shot "$a" "error-khmer-$tag"
        say K '{"state":"cancelled"}'
        hangup K
        until_island rest 2000 > /dev/null || fail "$tag: a cancel did not take the peek down"
        (( failed == before )) && pass "$tag: each state shot, the peek flush from the bar's lower edge with no line at the join"
    done
fi

# -------------------------------------------------------------------------------------------------------------- kiri
if [[ $part == kiri ]]; then
    for tool in ydotool wtype xdotool wl-copy; do
        printf '#!/usr/bin/env bash\nprintf "%%s\\t%%s\\n" %q "$*" >> %q\n[[ %q == wl-copy ]] && cat > /dev/null\nexit 0\n' "$tool" "$HOME/typed.log" "$tool" > "$HOME/stubs/$tool"
    done
    printf '#!/usr/bin/env bash\nexit 1\n' > "$HOME/stubs/wl-paste"
    printf '#!/usr/bin/env bash\nexit 1\n' > "$HOME/stubs/swaymsg"
    printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> %q\n' "$HOME/notify.log" > "$HOME/stubs/notify-send"
    # Kiri asks for raw f32 mono at 48 kHz on stdout; this plays the WAV's samples at their own pace
    printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> %q\nexec ffmpeg -nostdin -loglevel error -re -i "${KIRI_TEST_WAV:-%s}" -f f32le -ar 48000 -ac 1 -\n' \
        "$HOME/pw-record.log" "$HOME/speech.wav" > "$HOME/stubs/pw-record"
    chmod +x "$HOME/stubs"/*
    : > "$HOME/typed.log"
    : > "$HOME/alsa.conf"
    # a breath, then eight seconds of the WAV's speech (its leading silence cut), then silence, paced as a microphone
    ffmpeg -nostdin -loglevel error -i "$KIRI_WAV" \
        -af silenceremove=start_periods=1:start_threshold=-50dB,atrim=0:8,adelay=500:all=1,apad=pad_dur=40 \
        -ar 48000 -ac 1 -c:a pcm_f32le "$HOME/speech.wav"
    ffmpeg -nostdin -loglevel error -f lavfi -i anullsrc=r=48000:cl=mono -t 40 -c:a pcm_f32le "$HOME/silence.wav"
    mkdir -p "$HOME/.config/kiri" "$XDG_DATA_HOME/kiri/models"
    ln -s "$KIRI_MODELS/parakeet-tdt-0.6b-v3-int8" "$XDG_DATA_HOME/kiri/models/parakeet-tdt-0.6b-v3-int8"
    ln -s "$KIRI_MODELS/silero_vad_v4.onnx" "$XDG_DATA_HOME/kiri/models/silero_vad_v4.onnx"
    settings() {
        printf 'stt_backend = "parakeet"\nparakeet_model_dir = "%s"\nlanguage = "en"\ngrammar_cleanup = false\naudio_cues = false\nkhmer_model = "khmer-small"\npaste_strategy = "auto"\n' \
            "$1" > "$HOME/.config/kiri/settings.toml"
    }
    settings "$XDG_DATA_HOME/kiri/models/parakeet-tdt-0.6b-v3-int8"
    # kiri in the foreground; kiri_bg [NAME=VALUE...] voice ARGS... starts one in the background, its own pid in KPID
    K() { env ALSA_CONFIG_PATH="$HOME/alsa.conf" GDK_BACKEND=wayland "$KIRI_BIN" "$@"; }
    kiri_bg() {
        local vars=()
        while [[ ${1:-} == *=* ]]; do vars+=("$1"); shift; done
        ( exec env ALSA_CONFIG_PATH="$HOME/alsa.conf" GDK_BACKEND=wayland "${vars[@]}" "$KIRI_BIN" "$@" ) > /dev/null 2>&1 &
        KPID=$!
    }
    out="$HOME/out"
    mkdir -p "$out"
    keep() { cp -f -- "$@" "$out/" 2> /dev/null; }

    hyprctl output create headless HEADLESS-2 > /dev/null
    for _ in $(seq 1 30); do (( $(hyprctl -j monitors | jq length) >= 2 )) && break; sleep 0.2; done
    b=HEADLESS-2
    focus "$a"
    magick -size "$(mon "$a" '"\(.width)x\(.height)"')" xc:'#6a7080' "$HOME/flat.png"
    look dark false "$HOME/flat.png"
    start_shell
    grim -o "$a" "$HOME/rest.png"

    # ---- one session through a relay that stamps every line: Kiri's own runtime dir holds the relay's socket
    relay_rt="$HOME/relay-rt"
    mkdir -p "$relay_rt" && chmod 700 "$relay_rt"
    cat > "$HOME/relay.py" << 'PY'
import os, socket, sys, threading, time
listen, target, log = sys.argv[1:4]
try:
    os.unlink(listen)
except OSError:
    pass
srv = socket.socket(socket.AF_UNIX)
srv.bind(listen)
srv.listen(4)
out = open(log, "a", buffering=1)
t0 = time.monotonic()
def pump(a, b, tag):
    buf = b""
    while True:
        try:
            data = a.recv(65536)
        except OSError:
            data = b""
        if not data:
            break
        buf += data
        while b"\n" in buf:
            line, buf = buf.split(b"\n", 1)
            out.write(f"{(time.monotonic() - t0) * 1000:.0f} {tag} {line.decode(errors='replace')}\n")
        try:
            b.sendall(data)
        except OSError:
            break
    out.write(f"{(time.monotonic() - t0) * 1000:.0f} {tag} closed\n")
    for s in (a, b):
        try:
            s.shutdown(socket.SHUT_RDWR)
        except OSError:
            pass
while True:
    c, _ = srv.accept()
    u = socket.socket(socket.AF_UNIX)
    try:
        u.connect(target)
    except OSError:
        c.close()
        continue
    threading.Thread(target=pump, args=(c, u, ">"), daemon=True).start()
    threading.Thread(target=pump, args=(u, c, "<"), daemon=True).start()
PY
    python3 -I "$HOME/relay.py" "$relay_rt/koompi-dictation.sock" "$XDG_RUNTIME_DIR/koompi-dictation.sock" "$HOME/relay.log" &
    PID[relay]=$!
    wl="$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY"
    KR() { env XDG_RUNTIME_DIR="$relay_rt" WAYLAND_DISPLAY="$wl" ALSA_CONFIG_PATH="$HOME/alsa.conf" GDK_BACKEND=wayland "$KIRI_BIN" "$@"; }
    for _ in $(seq 1 30); do [[ -S $relay_rt/koompi-dictation.sock ]] && break; sleep 0.1; done
    kiri_bg XDG_RUNTIME_DIR="$relay_rt" WAYLAND_DISPLAY="$wl" voice
    kpid=$KPID
    t0=$(now) stopped=0 listening_at=0 mapped="" shot_l=0 shot_t=0 shot_d=0
    : > "$HOME/timeline"
    while (( $(now) - t0 < 90000 )); do
        st="$(prop dictation state)" is="$(prop island state)" lv="$(prop dictation level)" words="$(prop dictation words)"
        printf '%s %s %s %s %s\n' "$(( $(now) - t0 ))" "$is" "${st:--}" "${lv:--}" "${#words}" >> "$HOME/timeline"
        got="$(layers_of "$kpid")"
        [[ -n $got ]] && mapped+=" $got"
        if [[ $st == listening ]]; then
            (( listening_at )) || listening_at=$(now)
            if (( ! shot_l && ${#words} > 12 )); then shot "$a" listening-kiri; shot_l=1; fi
            # stop as the hotkey does, once the words have come or after 9 s
            if (( ! stopped && ( ${#words} > 40 || $(now) - listening_at > 9000 ) )); then KR voice; stopped=1; fi
        fi
        if [[ $st == transcribing || $st == typing ]] && (( ! shot_t )); then shot "$a" transcribing-kiri; shot_t=1; fi
        if [[ $st == "done" ]] && (( ! shot_d )); then shot "$a" done-kiri; shot_d=1; fi
        kill -0 "$kpid" 2> /dev/null || break
        sleep 0.1
    done
    wait "$kpid" 2> /dev/null
    sleep 0.5
    kill "${PID[relay]}" 2> /dev/null
    unset "PID[relay]"
    for pid in $(session_kiri); do kill "$pid" 2> /dev/null; done
    cp -f "$XDG_DATA_HOME/kiri/voice.log" "$HOME/voice-run.log" 2> /dev/null
    keep "$HOME/relay.log" "$HOME/timeline" "$HOME/typed.log" "$HOME/voice-run.log"

    kiri_lines="$(grep ' > ' "$HOME/relay.log" | cut -d' ' -f3-)"
    hello="$(head -1 <<< "$kiri_lines")"
    answer="$(grep -m1 ' < ' "$HOME/relay.log" | cut -d' ' -f3-)"
    [[ $hello == '{"kiri":1,'* ]] && [[ $answer == '{"koompi":1,"draws":true}' ]] \
        && pass "the handshake: Kiri says $hello, the shell answers $answer" \
        || fail "the handshake: Kiri said '$hello', the shell answered '$answer'"
    states="$(grep -o '"state":"[a-z_]*"' <<< "$kiri_lines" | cut -d'"' -f4 | uniq | tr '\n' ' ')"
    [[ $states =~ listening.*transcribing.*typing.*done ]] && pass "Kiri's states, in order: $states" || fail "Kiri's states: '$states', wanted listening, transcribing, typing, done"
    # the level between listening and transcribing: its rate, and how much it moved
    read -r n span distinct top <<< "$(awk '$2 == ">" && /"state":"listening"/ { on = 1 } $2 == ">" && /"state":"transcribing"/ { on = 0 }
        on && /"level":/ { match($0, /"level":[0-9.]+/); v = substr($0, RSTART + 8, RLENGTH - 8); if (!n) first = $1; last = $1; n++; seen[v] = 1; if (v + 0 > top) top = v + 0 }
        END { d = 0; for (k in seen) d++; print n + 0, last - first, d, top + 0 }' "$HOME/relay.log")"
    hz="$(awk -v n="$n" -v s="$span" 'BEGIN { printf "%.1f", (s > 0 ? (n - 1) * 1000 / s : 0) }')"
    awk -v h="$hz" -v d="$distinct" -v t="$top" 'BEGIN { exit !(h >= 15 && d >= 5 && t > 0.05) }' \
        && pass "the level while listening: $n lines over $span ms, $hz Hz, $distinct values, up to $top" \
        || fail "the level while listening: $n lines over $span ms ($hz Hz), $distinct values, up to $top; wanted 15 Hz or more, moving"
    partials="$(grep -c '"partial":' <<< "$kiri_lines")"
    (( partials > 0 )) && pass "the words so far: $partials partial lines" || fail "Kiri sent no words while listening"
    text="$(grep -o '"state":"done","text":"[^"]*"' <<< "$kiri_lines" | head -1 | sed 's/.*"text":"//; s/"$//')"
    typed="$(grep -P '^ydotool\ttype ' "$HOME/typed.log" | head -1 | sed 's/^ydotool\ttype --key-delay 0 --key-hold 4 //')"
    # Kiri types a space after the text so the next dictation does not run into it; done carries the text alone
    [[ -n $text && $typed == "$text " ]] && pass "the stand-in ydotool was asked to type exactly what done carries, and a space (${#text} characters)" \
        || fail "typed '$typed', done carries '$text'"
    seen="$(awk '$2 == "peek" { print $3 }' "$HOME/timeline" | uniq | tr '\n' ' ')"
    [[ $seen =~ listening.*done ]] && pass "the island peeked the session: $seen" || fail "the island's peek went '$seen', wanted listening then done"
    moving="$(awk '$2 == "peek" && $3 == "listening" && $4 > 0 { v[$4] = 1 } END { n = 0; for (k in v) n++; print n }' "$HOME/timeline")"
    (( moving >= 3 )) && pass "the peek's level moved: $moving different values sampled" || fail "the peek's level: $moving different values sampled while listening"
    [[ -z $mapped ]] && pass "Kiri mapped no layer of its own through the session" || fail "Kiri mapped:$mapped"
    grep -q 'shell: draws dictation' "$HOME/voice-run.log" && pass "Kiri's log: shell: draws dictation" || fail "Kiri's log does not say the shell draws dictation"

    # ---- kiri cancel, then a Kiri killed outright: straight to the shell's socket
    typed_before=$(wc -l < "$HOME/typed.log")
    kiri_bg voice
    kpid=$KPID
    if until_dictation listening 30000; then
        sleep 1.5
        K cancel > /dev/null 2>&1
        took="$(until_island rest 2000)" && pass "kiri cancel mid-session: the peek gone in $took ms" || fail "kiri cancel: the peek still up 2 s on"
        for _ in $(seq 1 50); do kill -0 "$kpid" 2> /dev/null || break; sleep 0.1; done
        (( $(wc -l < "$HOME/typed.log") == typed_before )) && pass "  and nothing typed" || fail "kiri cancel typed: $(tail -1 "$HOME/typed.log")"
    else
        fail "kiri cancel: the session never reached listening"
    fi
    wait "$kpid" 2> /dev/null
    kiri_bg voice
    kpid=$KPID
    if until_dictation listening 30000; then
        sleep 1
        kill -9 "$kpid"
        took="$(until_island rest 2000)" && pass "Kiri killed with SIGKILL mid-session: the peek gone in $took ms" || fail "a killed Kiri: the peek still up 2 s on"
    else
        fail "the kill: the session never reached listening"
    fi
    wait "$kpid" 2> /dev/null
    rm -f "$XDG_RUNTIME_DIR/kiri-voice.pid"

    # ---- two outputs: the peek is on the focused one
    if hyprctl -j monitors | jq -e --arg b "$b" 'any(.[]; .name == $b)' > /dev/null; then
        focus "$b"
        sleep 1
        kiri_bg voice
        kpid=$KPID
        if until_dictation listening 30000; then
            sleep 1
            on_b="$(layer_on "$b" island)" on_a="$(layer_on "$a" island)"
            [[ "$(prop island state)" == peek && -n $on_b && -z $on_a ]] && pass "focus on $b: the peek is there ($on_b) and $a has no island layer" \
                || fail "focus on $b: island $(prop island state), on $b '$on_b', on $a '$on_a'"
            shot "$b" "listening-second-output"
            K cancel > /dev/null 2>&1
        else
            fail "two outputs: the session never reached listening"
        fi
        wait "$kpid" 2> /dev/null
        focus "$a"
        sleep 1
    else
        fail "the nested Hyprland gave no second output"
    fi

    # ---- Khmer, an English model missing, nothing heard
    typed_before=$(wc -l < "$HOME/typed.log")
    recorded_before=$(wc -l < "$HOME/pw-record.log")
    kiri_bg voice --lang km
    kpid=$KPID
    if until_dictation error 15000; then
        sleep 0.5
        got="$(prop dictation lang) $(prop island state)"
        [[ $got == "km peek" ]] && pass "kiri voice --lang km: the island says there is no Khmer model" || fail "Khmer: '$got'"
        shot "$a" error-khmer-kiri
    else
        fail "kiri voice --lang km: no error reached the shell ($(prop dictation state))"
    fi
    wait "$kpid" 2> /dev/null
    (( $(wc -l < "$HOME/pw-record.log") == recorded_before && $(wc -l < "$HOME/typed.log") == typed_before )) \
        && pass "  no audio taken, nothing typed" || fail "Khmer recorded or typed something"
    settings "$HOME/no-such-model"
    kiri_bg voice
    kpid=$KPID
    if until_dictation error 15000; then
        sleep 0.5
        [[ "$(prop island state)" == peek ]] && pass "no English model: the island says so" || fail "no English model: island $(prop island state)"
        shot "$a" error-english-kiri
    else
        fail "no English model: no error reached the shell ($(prop dictation state))"
    fi
    wait "$kpid" 2> /dev/null
    settings "$XDG_DATA_HOME/kiri/models/parakeet-tdt-0.6b-v3-int8"
    until_island rest 8000 > /dev/null
    kiri_bg KIRI_TEST_WAV="$HOME/silence.wav" voice
    kpid=$KPID
    if until_dictation listening 30000; then
        sleep 2
        K voice > /dev/null 2>&1
        if until_dictation no_speech 15000; then
            pass "silence, then the hotkey: Didn't hear anything"
            shot "$a" no-speech-kiri
        else
            fail "silence: the session ended '$(prop dictation state)', not no_speech"
        fi
    else
        fail "silence: the session never reached listening"
    fi
    wait "$kpid" 2> /dev/null
    cp -f "$XDG_DATA_HOME/kiri/voice.log" "$HOME/voice-all.log" 2> /dev/null
    keep "$HOME/voice-all.log" "$HOME/pw-record.log" "$HOME/typed.log"

    # ---- fallback: Kiri's own pill wherever the shell does not say it draws
    kill "$QS" 2> /dev/null
    wait "$QS" 2> /dev/null
    QS=""
    sock="$XDG_RUNTIME_DIR/koompi-dictation.sock"
    pill() { # $1: the case; Kiri started, its own layer looked for, then cancelled
        local kpid got=""
        kiri_bg voice
        kpid=$KPID
        for _ in $(seq 1 40); do got="$(layers_of "$kpid")"; [[ -n $got ]] && break; sleep 0.1; done
        [[ -n $got ]] && pass "$1: Kiri maps its own pill ($got)" || fail "$1: Kiri mapped nothing in 4 s"
        [[ -n $got ]] && grim -o "$a" "$HOME/pill-$2.png" 2> /dev/null && [[ -n $shots ]] && cp -f "$HOME/pill-$2.png" "$shots/" 2> /dev/null
        K cancel > /dev/null 2>&1
        for _ in $(seq 1 50); do kill -0 "$kpid" 2> /dev/null || break; sleep 0.1; done
        kill "$kpid" 2> /dev/null
        wait "$kpid" 2> /dev/null
        rm -f "$XDG_RUNTIME_DIR/kiri-voice.pid"
    }
    rm -f "$sock"
    pill "no shell" none
    python3 -I -c 'import socket, sys; socket.socket(socket.AF_UNIX).bind(sys.argv[1])' "$sock"
    [[ -S $sock ]] && pill "a stale socket" stale || fail "the stale socket was not made"
    rm -f "$sock"
    server() { # $1: what it answers a hello with, or nothing
        python3 -I -c '
import socket, sys, os
path, reply = sys.argv[1], sys.argv[2]
s = socket.socket(socket.AF_UNIX)
s.bind(path)
s.listen(4)
while True:
    c, _ = s.accept()
    c.recv(4096)
    if reply:
        c.sendall(reply.encode() + b"\n")
    while c.recv(4096):
        pass
' "$sock" "$1" &
        PID[server]=$!
        for _ in $(seq 1 30); do [[ -S $sock ]] && break; sleep 0.1; done
    }
    server '{"koompi":1,"draws":false}'
    pill "a shell that answers draws:false" declined
    kill "${PID[server]}" 2> /dev/null
    rm -f "$sock"
    server ""
    pill "a shell that never answers" silent
    kill "${PID[server]}" 2> /dev/null
    unset "PID[server]"
    cp -f "$XDG_DATA_HOME/kiri/voice.log" "$HOME/voice-all.log" 2> /dev/null
    keep "$HOME/voice-all.log"
    [[ -n $shots ]] && cp -rf "$out" "$shots/kiri-run" 2> /dev/null
fi

if [[ -n $QS ]] && ! alive; then
    fail "the shell died (pid $QS gone or a crash report in $crashes)"
fi
errors="$(sed 's/\x1b\[[0-9;]*m//g' "$HOME/qs.log" 2> /dev/null | grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type' | grep -E 'island/|services/Dictation|bar/ModeIndicators')"
[[ -z $errors ]] || { printf '%s\n' "$errors" | sort -u | head -10; fail "the shell logged errors in the dictation's files"; }
(( failed )) && { echo "shell log tail:"; tail -15 "$HOME/qs.log"; exit 1; }
case $part in
    looks) echo "ok   dictation looks: each state shot, dark and light, glass and solid, the peek flush from the bar with no line at the join" ;;
    kiri) echo "ok   dictation end to end: the real Kiri dictates into the island and maps nothing, the level at 15 Hz or more, the stand-in typed the text, cancel and a killed Kiri take the peek down within 2 s, the peek on the focused output, Khmer and a missing model said plainly, nothing heard said, and Kiri's own pill wherever the shell does not draw" ;;
esac
exit 0
