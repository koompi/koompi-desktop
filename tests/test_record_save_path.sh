#!/usr/bin/env bash
# scripts/videos/record.sh takes the folder for recordings from config.json's screenRecord.savePath. A config without
# the key, with it null or empty, or no config at all, falls back to the Videos folder the manual names
# (docs/manual/08-capturing-the-screen.md), found as the settings' default finds it (Qt's MoviesLocation: the XDG user
# dir, else ~/Videos); it never makes a directory named "null" where it was started. Each case runs record.sh in a home
# of its own from an empty working dir, with a recording already going, so the script only stops it: pgrep says
# wf-recorder runs, and pkill, notify-send and everything that could start a recording are stubs that write down what
# they were asked. Nothing reaches the session bus, the compositor or a real recorder.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$REPO_ROOT/dots/.config/quickshell/koompi/scripts/videos/record.sh"

command -v jq > /dev/null 2>&1 || { echo "skip: jq not installed"; exit 0; }
[[ -f "$SCRIPT" ]] || { echo "FAIL: missing $SCRIPT" >&2; exit 1; }

failed=0
bad() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# $1 the case's name, $2 the config.json body or "none", $3 the user-dirs.dirs body or "none"
run_case() {
    local name=$1 config=$2 dirs=$3 home="$WORK/$1/home" cwd="$WORK/$1/cwd" bin="$WORK/$1/bin" tool _
    mkdir -p "$home/.config/koompi" "$cwd" "$bin"
    [[ $config == none ]] || printf '%s\n' "${config//@HOME@/$home}" > "$home/.config/koompi/config.json"
    [[ $dirs == none ]] || printf '%s\n' "$dirs" > "$home/.config/user-dirs.dirs"
    printf '#!/usr/bin/env bash\n[[ $* == wf-recorder ]]\n' > "$bin/pgrep"
    for tool in pkill notify-send wf-recorder slurp hyprctl pactl; do
        printf '#!/usr/bin/env bash\nprintf "%%s %%s\\n" %q "$*" >> %q\n' "$tool" "$WORK/$name/asked" > "$bin/$tool"
    done
    chmod +x "$bin"/*
    (cd "$cwd" && env -i HOME="$home" XDG_CONFIG_HOME="$home/.config" PATH="$bin:/usr/bin:/bin" bash "$SCRIPT" > "$WORK/$name/out" 2>&1)
    # pkill and notify-send ran in the background
    for _ in $(seq 1 20); do grep -q '^pkill wf-recorder$' "$WORK/$name/asked" 2> /dev/null && break; sleep 0.1; done
}

# $1 the case's name, $2 the folder (under the case's home) recordings should go to
check() {
    local name=$1 want=$2 home="$WORK/$1/home" cwd="$WORK/$1/cwd" made
    made="$(cd "$WORK/$name" && find home cwd -mindepth 1 -type d ! -path 'home/.config*' | sort | tr '\n' ' ')"
    [[ -d "$home/$want" ]] || bad "$name: the recording folder ~/$want was not made; made: $made"
    [[ -z "$(find "$WORK/$name" -name null)" ]] || bad "$name: a directory named null was made: $made"
    [[ -z "$(ls -A "$cwd")" ]] || bad "$name: something was made in the working dir: $(ls -A "$cwd" | tr '\n' ' ')"
    [[ "$(grep -c '^pkill wf-recorder$' "$WORK/$name/asked" 2> /dev/null)" == 1 ]] \
        || bad "$name: record.sh did not stop the recording once: $(tr '\n' '|' < "$WORK/$name/asked" 2> /dev/null)"
    grep -qE '^(wf-recorder|slurp|hyprctl|pactl) ' "$WORK/$name/asked" 2> /dev/null \
        && bad "$name: record.sh started something: $(tr '\n' '|' < "$WORK/$name/asked")"
}

run_case no-key '{"windows": {"workspaceHelp": false}}' none
check no-key Videos
run_case null-key '{"screenRecord": {"savePath": null}}' none
check null-key Videos
run_case empty-key '{"screenRecord": {"savePath": ""}}' none
check empty-key Videos
run_case no-config none none
check no-config Videos
run_case set-key '{"screenRecord": {"savePath": "@HOME@/Clips"}}' none
check set-key Clips
# a home whose user dirs name the Videos folder otherwise (a translated name, say) records there, as Settings would
if command -v xdg-user-dir > /dev/null 2>&1; then
    run_case user-dirs '{"windows": {}}' 'XDG_VIDEOS_DIR="$HOME/Vidéos"'
    check user-dirs Vidéos
fi

(( failed )) && exit 1
echo "ok   record.sh: no savePath, a null or empty one, or no config record to the Videos folder (the XDG user dir when one is named), never to a directory named null; a set savePath is used"
