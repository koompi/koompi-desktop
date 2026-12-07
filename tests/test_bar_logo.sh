#!/usr/bin/env bash
# E23: the bar's one button is the KOOMPI logo, as About and the tour call it, not the distribution's (the Arch
# logo on a plain Arch install). The default is "koompi"; no Settings row ever offered "distro", so a saved
# "distro" is the old default, and a migration rewrites it once, with a backup, leaving any other choice alone.
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$ROOT/dots/.config/quickshell/koompi"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

grep -qE 'property string topLeftIcon: "koompi"' "$SHELL_ROOT/modules/common/Config.qml" \
    || fail "bar.topLeftIcon does not default to the KOOMPI logo"
[[ -f "$SHELL_ROOT/assets/icons/koompi-symbolic.svg" ]] || fail "assets/icons/koompi-symbolic.svg, the logo the default names, is missing"
grep -qF 'bar.topLeftIcon}-symbolic' "$SHELL_ROOT/modules/koompi/bar/LaunchpadButton.qml" \
    || fail "the button no longer draws <topLeftIcon>-symbolic from assets/icons"
echo "ok   static: the button's icon defaults to assets/icons/koompi-symbolic.svg"

command -v jq > /dev/null || { echo "skip: jq not installed, static checks only"; exit 0; }
shopt -s nullglob
found=("$ROOT"/sdata/migrations/*-bar-button-koompi-logo.sh)
[[ ${#found[@]} -eq 1 ]] || fail "expected one bar-button-koompi-logo migration, found ${#found[@]}"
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
icon() { jq -r '.bar.topLeftIcon // "unset"' "$1"; }

cfg="$(run old '{"bar":{"topLeftIcon":"distro","vertical":false},"configVersion":1}')"
[[ "$(icon "$cfg")" == koompi ]] || fail "a saved \"distro\" was not rewritten: $(icon "$cfg")"
[[ "$(jq -c '[.bar.vertical, .configVersion]' "$cfg")" == '[false,1]' ]] || fail "an unrelated key was lost"
compgen -G "$TEST_ROOT/old/.local/state/koompi/backups/*" > /dev/null || fail "no backup of config.json was written"

before="$(cat "$cfg")"
cfg="$(run old "$before")"
[[ "$(cat "$cfg")" == "$before" ]] || fail "a second run changed the config"

cfg="$(run chosen '{"bar":{"topLeftIcon":"spark"}}')"
[[ "$(icon "$cfg")" == spark ]] || fail "an icon the user chose was overwritten: $(icon "$cfg")"
cfg="$(run unset '{"bar":{}}')"
[[ "$(icon "$cfg")" == unset ]] || fail "a config without the key gained it"

run nofile "" > /dev/null
[[ ! -e "$TEST_ROOT/nofile/.config/koompi/config.json" ]] || fail "a config was created out of nothing"
cfg="$(run broken 'not json')"
[[ "$(cat "$cfg")" == "not json" ]] || fail "invalid JSON was not left alone"
echo "ok   migration: a saved \"distro\" becomes \"koompi\" once, with a backup; other choices stay"
