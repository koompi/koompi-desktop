#!/usr/bin/env bash
# The island's tab is off by default (the founder, 2026-12-08: "we don't need the island bump there all the time. users
# know when and how they pull the island when they do super+m"): at rest nothing hangs under the bar, Super+M still
# toggles the island, and the Settings row still turns the tab on. Every existing config.json has the old default, true,
# saved, so a migration rewrites a saved true once, with a backup, and leaves a false or a missing key alone.
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$ROOT/dots/.config/quickshell/koompi"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

grep -qE '^\s*property bool tab: false$' "$SHELL_ROOT/modules/common/IslandOptions.qml" \
    || fail "island.tab does not default to off"
grep -qF 'Config.options.island.tab' "$SHELL_ROOT/modules/settings/interface/IslandSection.qml" \
    || fail "Settings no longer offers the island's tab"
grep -qE '^hl\.bind\("SUPER \+ M", hl\.dsp\.global\("quickshell:islandToggle"\)' "$ROOT/dots/.config/hypr/hyprland/keybinds.lua" \
    || fail "Super+M no longer toggles the island"
echo "ok   static: the island's tab is off by default, Settings turns it on, Super+M toggles the island"

command -v jq > /dev/null || { echo "skip: jq not installed, static checks only"; exit 0; }
shopt -s nullglob
found=("$ROOT"/sdata/migrations/*-island-tab-off.sh)
[[ ${#found[@]} -eq 1 ]] || fail "expected one island-tab-off migration, found ${#found[@]}"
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
# `//` would read a saved false as missing
tab() { jq -r '.island.tab | if . == null then "unset" else tostring end' "$1"; }

cfg="$(run old '{"island":{"enable":true,"hoverOpen":true,"tab":true,"widgets":["weather"]},"configVersion":1}')"
[[ "$(tab "$cfg")" == false ]] || fail "a saved true was not rewritten: $(tab "$cfg")"
[[ "$(jq -c '[.island.enable, .island.hoverOpen, .island.widgets, .configVersion]' "$cfg")" == '[true,true,["weather"],1]' ]] \
    || fail "an unrelated key was lost: $(jq -c . "$cfg")"
compgen -G "$TEST_ROOT/old/.local/state/koompi/backups/*island-tab*" > /dev/null || fail "no backup of config.json was written"

before="$(cat "$cfg")"
cfg="$(run old "$before")"
[[ "$(cat "$cfg")" == "$before" ]] || fail "a second run changed the config"

cfg="$(run off '{"island":{"tab":false}}')"
[[ "$(tab "$cfg")" == false ]] || fail "a saved false changed: $(tab "$cfg")"
cfg="$(run unset '{"island":{"enable":true}}')"
[[ "$(tab "$cfg")" == unset ]] || fail "a config without the key gained it"

run nofile "" > /dev/null
[[ ! -e "$TEST_ROOT/nofile/.config/koompi/config.json" ]] || fail "a config was created out of nothing"
cfg="$(run broken 'not json')"
[[ "$(cat "$cfg")" == "not json" ]] || fail "invalid JSON was not left alone"
echo "ok   migration: a saved island.tab true becomes false once, with a backup; false and a missing key stay"
