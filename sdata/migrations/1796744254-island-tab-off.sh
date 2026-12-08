# shellcheck shell=bash
# The island's tab hung under the bar at rest by default (island.tab true). The default is off now: the island is called
# up with Super+M or a chip and nothing hangs under the bar at rest (the founder, 2026-12-08: "we don't need the island
# bump there all the time"). config.json is written in full at first run, so every existing user has the old default
# saved, and the three-way config merge moves it only on an update that has the old defaults to compare. A saved true
# is the old default: it becomes false, once, with a backup; the Settings row turns it back on.
config="${XDG_CONFIG_HOME:-$HOME/.config}/koompi/config.json"
backups="${KOOMPI_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/koompi}/backups"
[[ -f "$config" ]] || exit 0
command -v jq > /dev/null 2>&1 || { echo "jq is not installed; the island's tab stays as it was"; exit 0; }
jq -e '.island.tab == true' "$config" > /dev/null 2>&1 || exit 0

tmp="$(mktemp -- "$config.XXXXXX")"
trap 'rm -f -- "$tmp"' EXIT
jq '.island.tab = false' "$config" > "$tmp"
mkdir -p -- "$backups"
cp -a -- "$config" "$backups/migrate-$(date +%Y%m%d-%H%M%S)-island-tab-config_koompi_config.json"
cat "$tmp" > "$config"
echo "island: no tab under the bar at rest; Super+M opens it"
