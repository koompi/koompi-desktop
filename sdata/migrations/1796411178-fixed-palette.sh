# shellcheck shell=bash
# The colours are one fixed palette now (scripts/colors/palette.json), and a wallpaper no longer
# changes them. The files the old pipeline generated (the shell's colors.json, GTK, Qt, Hyprland,
# the terminals) still hold whatever the old scheme made of an old wallpaper, purple for
# scheme-fruit-salad, and the shell keeps showing them until something writes them again. This
# writes the palette out once, in the mode the user is in. No file is deleted.
config="${XDG_CONFIG_HOME:-$HOME/.config}"
generated="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/user/generated"
backups="${KOOMPI_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/koompi}/backups"

# The shell no longer declares the colour choices, the desktop clock and weather, the dock's options,
# the overlay and its crosshair, and Quickshell's JsonAdapter drops keys it does not declare the next
# time it writes config.json. Keep the file as it is now, once, so those settings are not lost.
user_config="$config/koompi/config.json"
if [[ -f "$user_config" ]] && ! compgen -G "$backups/migrate-*-fixed-palette-config_koompi_config.json" > /dev/null; then
    if ! command -v jq > /dev/null 2>&1 || jq -e '[paths | map(tostring) | join(".")] | any(.[];
            test("^(appearance\\.(palette|wallpaperTheming)|background\\.widgets|background\\.parallax\\.widgetsFactor|overlay|crosshair)(\\.|$)")
            or (test("^dock\\.") and (test("^dock\\.pinnedApps(\\.|$)") | not)))' "$user_config" > /dev/null 2>&1; then
        mkdir -p -- "$backups"
        saved="$backups/migrate-$(date +%Y%m%d-%H%M%S)-fixed-palette-config_koompi_config.json"
        cp -a -- "$user_config" "$saved"
        echo "settings of the dock, overlay, desktop clock and colour choices, as they were: ${saved/#$HOME/\~}"
    fi
fi

if ! command -v koompi-theme > /dev/null 2>&1; then
    echo "koompi-theme is not on PATH; the old colours stay until 'koompi theme regenerate' runs"
    exit 0
fi

# the mode the old files were made in, so a dark desktop stays dark whatever gsettings answers here
mode=""
case "$(sed -n 's/^\$darkmode: \(.*\);$/\1/p' "$generated/material_colors.scss" 2> /dev/null)" in
    True) mode=dark ;;
    False) mode=light ;;
esac

# already the palette in that mode: nothing to do
shell="$config/quickshell/koompi"
[[ -d "$shell" ]] || shell=/etc/xdg/quickshell/koompi
palette="$shell/scripts/colors/palette.json"
# a home with no shell installed has no colours to write and no engine to write them with
if [[ ! -x "${KOOMPI_SWITCHWALL:-$shell/scripts/colors/switchwall.sh}" ]]; then
    echo "no KOOMPI shell in this home; no colours to regenerate"
    exit 0
fi
if [[ -n "$mode" && -f "$palette" && -f "$generated/colors.json" ]] \
    && [[ "$(jq -r .primary "$generated/colors.json" 2> /dev/null)" == "$(jq -r ".$mode.primary" "$palette")" ]] \
    && [[ "$(jq -r .background "$generated/colors.json" 2> /dev/null)" == "$(jq -r ".$mode.background" "$palette")" ]]; then
    exit 0
fi

if [[ -n "$mode" ]]; then
    koompi-theme mode "$mode" > /dev/null
else
    koompi-theme regenerate > /dev/null
fi
echo "colours: the KOOMPI palette${mode:+, $mode}"
