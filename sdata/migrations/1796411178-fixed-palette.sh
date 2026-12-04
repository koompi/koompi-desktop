# shellcheck shell=bash
# The colours are one fixed palette now (scripts/colors/palette.json), and a wallpaper no longer
# changes them. The files the old pipeline generated (the shell's colors.json, GTK, Qt, Hyprland,
# the terminals) still hold whatever the old scheme made of an old wallpaper, purple for
# scheme-fruit-salad, and the shell keeps showing them until something writes them again. This
# writes the palette out once, in the mode the user is in. appearance.palette and
# appearance.wallpaperTheming stay in config.json, read by nothing; no file is deleted.
config="${XDG_CONFIG_HOME:-$HOME/.config}"
generated="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/user/generated"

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
