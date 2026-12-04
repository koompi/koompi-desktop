# shellcheck shell=bash
# Settings, Background had two switches that hid the desktop clock: Enable, and "Show only
# when locked", which hid it from the desktop and nothing else (the lock draws its own). The
# second is gone and the shell no longer reads it, so a clock someone hid with it is hidden
# with Enable instead. config.json is the user's, so a default change cannot reach it.
config="${XDG_CONFIG_HOME:-$HOME/.config}/koompi/config.json"
backups="${KOOMPI_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/koompi}/backups"
[[ -f "$config" ]] || exit 0
command -v jq > /dev/null 2>&1 || { echo "jq is not installed; a desktop clock hidden with \"Show only when locked\" may show again"; exit 0; }
jq -e . "$config" > /dev/null 2>&1 || exit 0
jq -e '.background.widgets.clock.showOnlyWhenLocked == true' "$config" > /dev/null 2>&1 || exit 0

tmp="$(mktemp -- "$config.XXXXXX")"
trap 'rm -f -- "$tmp"' EXIT
jq '.background.widgets.clock.enable = false | .background.widgets.clock.showOnlyWhenLocked = false' "$config" > "$tmp"
mkdir -p -- "$backups"
cp -a -- "$config" "$backups/migrate-$(date +%Y%m%d-%H%M%S)-config_koompi_config.json"
cat "$tmp" > "$config"
echo "Desktop clock: kept hidden, now with its one switch (Settings, Background, Clock, Enable)"
