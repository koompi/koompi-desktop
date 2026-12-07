# shellcheck shell=bash
# The bar's one button showed the distribution's logo (bar.topLeftIcon "distro"), the Arch logo on a plain Arch
# install. The default is "koompi" now, and no Settings row ever offered "distro", so a saved "distro" is the old
# default: it becomes "koompi". The three-way config merge does the same only when it has a defaults snapshot.
config="${XDG_CONFIG_HOME:-$HOME/.config}/koompi/config.json"
backups="${KOOMPI_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/koompi}/backups"
[[ -f "$config" ]] || exit 0
command -v jq > /dev/null 2>&1 || { echo "jq is not installed; the bar's button keeps the logo it had"; exit 0; }
jq -e '.bar.topLeftIcon == "distro"' "$config" > /dev/null 2>&1 || exit 0

tmp="$(mktemp -- "$config.XXXXXX")"
trap 'rm -f -- "$tmp"' EXIT
jq '.bar.topLeftIcon = "koompi"' "$config" > "$tmp"
mkdir -p -- "$backups"
cp -a -- "$config" "$backups/migrate-$(date +%Y%m%d-%H%M%S)-bar-button-config_koompi_config.json"
cat "$tmp" > "$config"
echo "bar: the button shows the KOOMPI logo"
