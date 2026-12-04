#!/usr/bin/env bash
# Settings, Background had two switches that hid the desktop clock; "Show only when locked" is gone
# and nothing reads it. A clock someone hid with it stays hidden, now with Enable; a second run and
# a config without it change nothing.
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
command -v jq > /dev/null || { echo "skip: jq not installed"; exit 0; }

shopt -s nullglob
found=("$ROOT"/sdata/migrations/*-desktop-clock-one-switch.sh)
[[ ${#found[@]} -eq 1 ]] || fail "expected one desktop-clock-one-switch migration, found ${#found[@]}"
MIG="${found[0]}"

TEST_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEST_ROOT"' EXIT

run() { # $1: home name, $2: config.json text ("" for none)
    local home="$TEST_ROOT/$1"
    mkdir -p "$home/.config/koompi"
    [[ -z "$2" ]] || printf '%s' "$2" > "$home/.config/koompi/config.json"
    HOME="$home" XDG_CONFIG_HOME="$home/.config" XDG_STATE_HOME="$home/.local/state" KOOMPI_STATE_DIR="" \
        bash -euo pipefail "$MIG" > "$home/out" 2>&1 || { cat "$home/out" >&2; fail "the migration exited non-zero for $1"; }
    printf '%s\n' "$home/.config/koompi/config.json"
}
clock() { jq -c '.background.widgets.clock | [.enable, .showOnlyWhenLocked]' "$1"; }
backups() { compgen -G "$TEST_ROOT/$1/.local/state/koompi/backups/*" | wc -l; }

hidden='{"configVersion":1,"background":{"widgets":{"clock":{"enable":true,"showOnlyWhenLocked":true,"placementStrategy":"free"}}}}'
cfg="$(run hidden "$hidden")"
[[ "$(clock "$cfg")" == '[false,false]' ]] || fail "a clock hidden with the second switch is not hidden with Enable: $(clock "$cfg")"
[[ "$(jq -r '.configVersion, .background.widgets.clock.placementStrategy' "$cfg" | tr '\n' ' ')" == "1 free " ]] || fail "an unrelated key was lost"
[[ "$(backups hidden)" == 1 ]] || fail "no backup of config.json was written"
grep -q 'Desktop clock: kept hidden' "$TEST_ROOT/hidden/out" || fail "the migration did not say what it did"

before="$(cat "$cfg")"
cfg="$(run hidden "$before")"
[[ "$(cat "$cfg")" == "$before" ]] || fail "a second run changed the config"
[[ "$(backups hidden)" == 1 ]] || fail "a second run wrote another backup"
[[ ! -s "$TEST_ROOT/hidden/out" ]] || fail "a second run printed: $(cat "$TEST_ROOT/hidden/out")"

shown='{"background":{"widgets":{"clock":{"enable":true,"showOnlyWhenLocked":false}}}}'
cfg="$(run shown "$shown")"
[[ "$(cat "$cfg")" == "$shown" ]] || fail "a clock that was shown was touched"
cfg="$(run unset '{"background":{}}')"
[[ "$(cat "$cfg")" == '{"background":{}}' ]] || fail "a config without the key was touched"

run nofile "" > /dev/null
[[ ! -e "$TEST_ROOT/nofile/.config/koompi/config.json" ]] || fail "a config was created out of nothing"
cfg="$(run broken 'not json')"
[[ "$(cat "$cfg")" == "not json" ]] || fail "invalid JSON was not left alone"

echo "ok   desktop clock: hidden with the second switch stays hidden with Enable; idempotent; nothing else touched"
