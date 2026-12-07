#!/usr/bin/env bash
# Run every test in this directory:  ./tests/run.sh
#
# Shell-level regression tests. Each shadows the commands that would touch the
# machine (pacman, makepkg, sudo, killall, hyprctl) and asserts on what the code
# tried to do, so nothing installs, removes, stops or reads a password.
#
# A test that cannot run here (no bun, no python-evdev, no live compositor) says
# so on a line containing "skipping" or starting with "skip:" and exits 0. It is
# counted as skipped, not passed, and its note is always printed, so a machine
# missing half the tools cannot report a green run that checked nothing. Only a
# non-zero exit fails the run.
set -uo pipefail

TESTS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# a test that pins only HOME writes into whatever these name when the caller exports them
unset XDG_CONFIG_HOME XDG_STATE_HOME XDG_DATA_HOME XDG_CACHE_HOME KOOMPI_STATE_DIR

# a stray GUI process finds no compositor and lands offscreen, not on the founder's screen
unset WAYLAND_DISPLAY DISPLAY HYPRLAND_INSTANCE_SIGNATURE
export QT_QPA_PLATFORM=offscreen
# run() retries a failed command under --yes after a pause; a test that expects the abort should not wait for it
export KOOMPI_RETRY_DELAY=0

# only the user manager and PipeWire checks (test_app_slice, test_shell_services) read the real runtime dir, through this
export KOOMPI_TEST_LIVE_RUNTIME_DIR="${XDG_RUNTIME_DIR:-}"

# the real easyeffects aborts in a nested test session and each abort toasts the live desktop; a test that wants one puts its own first on PATH
scratch="$(mktemp -d)" || { echo "run.sh: mktemp -d failed" >&2; exit 1; }
trap 'rm -rf "${scratch:?}"' EXIT
mkdir "$scratch/bin"
cat > "$scratch/bin/easyeffects" <<STUB
#!/usr/bin/env bash
printf '%s\t%s\n' "\${KOOMPI_RUNSH_TEST:-?}" "\$*" >> "$scratch/easyeffects.calls"
exit 0
STUB
chmod +x "$scratch/bin/easyeffects"
export PATH="$scratch/bin:$PATH"

if [[ -t 1 ]] && [[ -z "${NO_COLOR:-}" ]]; then
    C_RED=$'\e[31m'; C_GREEN=$'\e[32m'; C_YELLOW=$'\e[33m'; C_BOLD=$'\e[1m'; C_RST=$'\e[0m'
else
    C_RED=''; C_GREEN=''; C_YELLOW=''; C_BOLD=''; C_RST=''
fi

# Every process a test starts carries this run's marker for that test, so whatever is still
# running when the test returns (an orphaned nested Hyprland, a bus-activated at-spi2-registryd)
# is found by its environment, named, and stopped, instead of piling up across runs.
run_id="$(date +%s).$$"
sweep() {
    local marker="KOOMPI_RUNSH_RUN=$1" pids=() pid i
    for pid in $(grep -lzx -- "$marker" /proc/[0-9]*/environ 2> /dev/null | cut -d/ -f3); do
        [[ $pid != "$$" && $pid != "$BASHPID" ]] && pids+=("$pid")
    done
    ((${#pids[@]})) || return 0
    printf '      run.sh: %s left %d running, stopped: %s\n' "$2" "${#pids[@]}" \
        "$(for pid in "${pids[@]}"; do cat "/proc/$pid/comm" 2> /dev/null; done | sort | uniq -c | awk '{ printf "%s%s(%d)", sep, $2, $1; sep = " " }')"
    kill -TERM "${pids[@]}" 2> /dev/null
    for ((i = 0; i < 30; i++)); do
        kill -0 "${pids[@]}" 2> /dev/null || return 0
        sleep 0.1
    done
    kill -KILL "${pids[@]}" 2> /dev/null
}

# A suite that sleeps with the lid resumes mid-test against a machine that just woke (outputs
# reconnecting, the live GPU busy again), and what runs from there is not a result. Stop instead.
suspend_stats="${KOOMPI_RUNSH_SUSPEND_STATS:-/sys/power/suspend_stats/success}"
sleeps() { cat "$suspend_stats" 2> /dev/null || echo 0; }
slept_before="$(sleeps)"

passed=0
skipped=0
failed=0
skips=()
skip_reasons=()
failures=()

for test in "$TESTS_DIR"/test_*.sh; do
    [[ -f "$test" ]] || continue
    name="$(basename -- "$test")"
    printf '%s==> %s%s\n' "${C_BOLD}" "$name" "${C_RST}"

    # qs registers its instance and sockets in the runtime dir, so each test gets one of its own
    rt="$(mktemp -d "$scratch/rt.XXXXXX")" || { echo "run.sh: mktemp -d failed" >&2; exit 1; }
    chmod 700 "$rt"

    # Invoked through bash rather than executed, so a test that arrived without
    # its executable bit is still run instead of being reported as a failure.
    output="$(XDG_RUNTIME_DIR="$rt" KOOMPI_RUNSH_TEST="$name" KOOMPI_RUNSH_RUN="$run_id.$name" bash "$test" 2>&1 < /dev/null)"
    rc=$?
    sweep "$run_id.$name" "$name"
    rm -rf "${rt:?}"
    if (( rc != 0 )); then
        printf '%s\n' "$output"
        printf '%s  xx%s %s\n' "${C_RED}" "${C_RST}" "$name"
        failed=$((failed + 1))
        failures+=("$name")
    elif notes="$(grep -E 'skipping|^[[:space:]]*skip:' <<< "$output")"; then
        printf '%s\n' "$notes" | sed 's/^[[:space:]]*/      /'
        printf '%s  --%s %s (skipped)\n' "${C_YELLOW}" "${C_RST}" "$name"
        skipped=$((skipped + 1))
        skips+=("$name")
        reason="${notes%%$'\n'*}"
        skip_reasons+=("$name: ${reason#"${reason%%[![:space:]]*}"}")
    else
        printf '%s  ok%s %s\n' "${C_GREEN}" "${C_RST}" "$name"
        passed=$((passed + 1))
    fi
    if [[ "$(sleeps)" != "$slept_before" ]]; then
        printf '%srun.sh: the machine slept during or before %s; stopping, the rest would run on a machine waking up. Run again with the lid open.%s\n' "${C_RED}" "$name" "${C_RST}"
        failed=$((failed + 1))
        failures+=("(stopped: slept during $name)")
        break
    fi
done

if [[ -s "$scratch/easyeffects.calls" ]]; then
    printf '\neasyeffects was started by (count, test, arguments):\n'
    sort "$scratch/easyeffects.calls" | uniq -c | sed 's/^/  /'
fi

printf '\n%s%d passed, %d skipped, %d failed%s\n' "${C_BOLD}" "$passed" "$skipped" "$failed" "${C_RST}"
# each skip with the first reason its test gave; CI's summary is this block
(( skipped == 0 )) || {
    printf 'skipped: %s\n' "${skips[*]}" >&2
    printf '  %s\n' "${skip_reasons[@]}" >&2
}
(( failed == 0 )) || {
    printf 'failed: %s\n' "${failures[*]}" >&2
    exit 1
}
