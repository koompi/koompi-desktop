#!/usr/bin/env bash

XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
CACHE_DIR="$XDG_CACHE_HOME/quickshell"
STATE_DIR="$XDG_STATE_HOME/quickshell"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/icon_theme.sh"
SHELL_CONFIG_FILE="$XDG_CONFIG_HOME/koompi/config.json"
# The one palette, dark and light, and the terminal's ANSI colours. No colour
# comes from the wallpaper: an image only ever changes the wallpaper.
PALETTE="$SCRIPT_DIR/palette.json"
GENERATED_DIR="$STATE_DIR/user/generated"

handle_qt_app_colors() {
    local mode_flag="$1"
    if [[ "$mode_flag" != "dark" && "$mode_flag" != "light" ]]; then
        [[ "$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null)" == *dark* ]] \
            && mode_flag="dark" || mode_flag="light"
    fi
    local icon_theme; icon_theme="$(icon_theme_for "$mode_flag")"

    # KDE apps read kdeglobals directly and no KDE tool is in the path, so merge the
    # matugen scheme there ourselves. Plain Qt apps get the qt6ct one via
    # QT_QPA_PLATFORMTHEME.
    # ponytail: neither side hot-reloads running apps, colors land on next
    # launch. plasma-integration did live recolor; accepted trade of the unwind.
    python3 "$SCRIPT_DIR/apply_kdeglobals.py" \
        "$HOME/.local/share/color-schemes/KoompiMaterial.colors" \
        --icon-theme "$icon_theme" \
        || echo "switchwall: kdeglobals merge failed" >&2

    # qt6ct.conf is KOOMPI-owned: theming is set in KOOMPI Settings, not qt6ct.
    mkdir -p "$XDG_CONFIG_HOME/qt6ct"
    cat > "$XDG_CONFIG_HOME/qt6ct/qt6ct.conf" <<EOF
# Managed by KOOMPI (switchwall.sh). Edits here are overwritten on theme change.
[Appearance]
color_scheme_path=$XDG_CONFIG_HOME/qt6ct/colors/koompi-material.conf
custom_palette=true
icon_theme=$icon_theme
standard_dialogs=default
style=Darkly

[Fonts]
fixed="JetBrainsMono Nerd Font,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
general="Google Sans Flex,11,-1,5,500,0,0,0,0,0,0,0,0,0,0,1,Medium"

[Interface]
activate_item_on_single_click=1
buttonbox_layout=0
cursor_flash_time=1000
dialog_buttons_have_icons=1
double_click_interval=400
keyboard_scheme=2
menus_have_icons=true
show_shortcuts_in_context_menus=true
toolbutton_style=4
underline_shortcut=1
wheel_scroll_lines=3
EOF
}

pre_process() {
    local mode_flag="$1"
    # Set GNOME color-scheme if mode_flag is dark or light
    if [[ "$mode_flag" == "dark" ]]; then
        gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'
        gsettings set org.gnome.desktop.interface gtk-theme 'adw-gtk3-dark'
        gsettings set org.gnome.desktop.interface icon-theme "$(icon_theme_for dark)"
    elif [[ "$mode_flag" == "light" ]]; then
        gsettings set org.gnome.desktop.interface color-scheme 'prefer-light'
        gsettings set org.gnome.desktop.interface gtk-theme 'adw-gtk3'
        gsettings set org.gnome.desktop.interface icon-theme "$(icon_theme_for light)"
    fi

    mkdir -p "$CACHE_DIR"/user/generated "$STATE_DIR"/user/generated
}

post_process() {
    handle_qt_app_colors "$1" &
    "$SCRIPT_DIR/code/material-code-set-color.sh" &
    "$SCRIPT_DIR/zed/zed-set-theme.sh" &
    "$SCRIPT_DIR/agents/agent-theme-sync.sh" "$1" &
}

# The palette in one mode. matugen fills every template it has (the shell's
# colors.json, Hyprland, GTK, KDE and qt6ct, Konsole, Zed, fuzzel) from
# palette.json instead of from an image; material_colors.scss carries the
# terminal colours for applycolor.sh.
render_palette() {
    local mode="$1" config="$XDG_CONFIG_HOME/matugen/config.toml" image import status
    # the templates are what reach the apps; without them nothing would be themed but the terminals
    if [[ ! -f "$config" ]]; then
        echo "switchwall: no matugen config at $config; './setup install' puts it back" >&2
        return 1
    fi
    image="$(jq -r '.background.wallpaperPath // empty' "$SHELL_CONFIG_FILE" 2>/dev/null)"
    import="$(mktemp "$GENERATED_DIR/.palette-import.XXXXXX")" || return 1
    jq --arg mode "$mode" --arg image "$image" '. as $p | {
        image: $image, mode: $mode, is_dark_mode: ($mode == "dark"),
        colors: (reduce ($p.dark | keys[]) as $n ({}; .[$n] = {
            dark: {color: $p.dark[$n]}, light: {color: $p.light[$n]}, default: {color: $p[$mode][$n]}}))
    }' "$PALETTE" > "$import" && matugen -c "$config" json "$import"
    status=$?
    rm -f "$import"
    (( status == 0 )) || return "$status"
    # Terminals are black in both modes (terminal/kitty-theme.conf), so they take the dark set.
    jq -r --arg mode "$mode" '
        "$darkmode: \(if $mode == "dark" then "True" else "False" end);",
        "$transparent: False;",
        (.dark | to_entries[] | "$\(.key | gsub("_(?<c>[a-z])"; .c | ascii_upcase)): \(.value);"),
        (.terminal | to_entries[] | "$\(.key): \(.value);")
    ' "$PALETTE" > "$GENERATED_DIR/material_colors.scss.tmp" \
        && mv "$GENERATED_DIR/material_colors.scss.tmp" "$GENERATED_DIR/material_colors.scss"
}

# The mode the colours were last rendered in; nothing before the first render.
rendered_mode() {
    [[ -s "$GENERATED_DIR/colors.json" ]] || return 0
    case "$(sed -n 's/^\$darkmode: \(.*\);$/\1/p' "$GENERATED_DIR/material_colors.scss" 2>/dev/null)" in
        True) echo dark ;;
        False) echo light ;;
    esac
}

apply_palette() {
    local mode_flag="$1"
    if ! render_palette "$mode_flag"; then
        echo "switchwall: matugen could not render the palette; the colours are unchanged" >&2
        exit 1
    fi
    "$SCRIPT_DIR"/applycolor.sh
    post_process "$mode_flag"
}

check_and_prompt_upscale() {
    local img="$1"
    min_width_desired="$(hyprctl monitors -j | jq '([.[].width] | max)' | xargs)" # max monitor width
    min_height_desired="$(hyprctl monitors -j | jq '([.[].height] | max)' | xargs)" # max monitor height

    if command -v identify &>/dev/null && [ -f "$img" ]; then
        local img_width img_height
        if is_video "$img"; then # Not check resolution for videos, just let em pass
            img_width=$min_width_desired
            img_height=$min_height_desired
        else
            img_width=$(identify -format "%w" "$img" 2>/dev/null)
            img_height=$(identify -format "%h" "$img" 2>/dev/null)
        fi
        if [[ "$img_width" -lt "$min_width_desired" || "$img_height" -lt "$min_height_desired" ]]; then
            action=$(notify-send "Upscale?" \
                "Image resolution (${img_width}x${img_height}) is lower than screen resolution (${min_width_desired}x${min_height_desired})" \
                -A "open_upscayl=Open Upscayl"\
                -a "Wallpaper switcher")
            if [[ "$action" == "open_upscayl" ]]; then
                if command -v upscayl &>/dev/null; then
                    nohup upscayl > /dev/null 2>&1 &
                else
                    action2=$(notify-send \
                        -a "Wallpaper switcher" \
                        -c "im.error" \
                        -A "install_upscayl=Install Upscayl (Arch)" \
                        "Install Upscayl?" \
                        "paru -S upscayl-bin")
                    if [[ "$action2" == "install_upscayl" ]]; then
                        kitty -1 paru -S upscayl-bin
                        if command -v upscayl &>/dev/null; then
                            nohup upscayl > /dev/null 2>&1 &
                        fi
                    fi
                fi
            fi
        fi
    fi
}

CUSTOM_DIR="$XDG_CONFIG_HOME/hypr/custom"
RESTORE_SCRIPT_DIR="$CUSTOM_DIR/scripts"
RESTORE_SCRIPT="$RESTORE_SCRIPT_DIR/__restore_video_wallpaper.sh"
THUMBNAIL_DIR="$RESTORE_SCRIPT_DIR/mpvpaper_thumbnails"
VIDEO_OPTS="no-audio loop hwdec=auto scale=bilinear interpolation=no video-sync=display-resample panscan=1.0 video-scale-x=1.0 video-scale-y=1.0 video-align-x=0.5 video-align-y=0.5 load-scripts=no"

is_video() {
    local extension="${1##*.}"
    [[ "$extension" == "mp4" || "$extension" == "webm" || "$extension" == "mkv" || "$extension" == "avi" || "$extension" == "mov" ]] && return 0 || return 1
}

kill_existing_mpvpaper() {
    pkill -f -9 mpvpaper || true
}

create_restore_script() {
    local video_path=$1
    cat > "$RESTORE_SCRIPT.tmp" << EOF
#!/bin/bash
# Generated by switchwall.sh - Don't modify it by yourself.
# Time: $(date)

pkill -f -9 mpvpaper

for monitor in \$(hyprctl monitors -j | jq -r '.[] | .name'); do
    mpvpaper -o "$VIDEO_OPTS" "\$monitor" "$video_path" &
    sleep 0.1
done
EOF
    mv "$RESTORE_SCRIPT.tmp" "$RESTORE_SCRIPT"
    chmod +x "$RESTORE_SCRIPT"
}

remove_restore() {
    cat > "$RESTORE_SCRIPT.tmp" << EOF
#!/bin/bash
# The content of this script will be generated by switchwall.sh - Don't modify it by yourself.
EOF
    mv "$RESTORE_SCRIPT.tmp" "$RESTORE_SCRIPT"
    chmod +x "$RESTORE_SCRIPT"
}

set_wallpaper_path() {
    local path="$1"
    if [ -f "$SHELL_CONFIG_FILE" ]; then
        if jq --arg path "$path" '.background.wallpaperPath = $path' "$SHELL_CONFIG_FILE" > "$SHELL_CONFIG_FILE.tmp" && jq -e 'type == "object"' "$SHELL_CONFIG_FILE.tmp" >/dev/null; then
            mv "$SHELL_CONFIG_FILE.tmp" "$SHELL_CONFIG_FILE"
        else
            rm -f "$SHELL_CONFIG_FILE.tmp"
        fi
    fi
}

set_thumbnail_path() {
    local path="$1"
    if [ -f "$SHELL_CONFIG_FILE" ]; then
        if jq --arg path "$path" '.background.thumbnailPath = $path' "$SHELL_CONFIG_FILE" > "$SHELL_CONFIG_FILE.tmp" && jq -e 'type == "object"' "$SHELL_CONFIG_FILE.tmp" >/dev/null; then
            mv "$SHELL_CONFIG_FILE.tmp" "$SHELL_CONFIG_FILE"
        else
            rm -f "$SHELL_CONFIG_FILE.tmp"
        fi
    fi
}

switch() {
    imgpath="$1"
    mode_flag="$2"
    noswitch_flag="$3"

    if [[ -z "$imgpath" && -z "$noswitch_flag" ]]; then
        echo 'Aborted'
        exit 0
    fi

    # --noswitch re-applies the configured wallpaper, or its -dark/-light twin, when there is one
    if [[ -n "$imgpath" ]]; then
        check_and_prompt_upscale "$imgpath" &
        kill_existing_mpvpaper

        if is_video "$imgpath"; then
            mkdir -p "$THUMBNAIL_DIR"

            missing_deps=()
            if ! command -v mpvpaper &> /dev/null; then
                missing_deps+=("mpvpaper")
            fi
            if ! command -v ffmpeg &> /dev/null; then
                missing_deps+=("ffmpeg")
            fi
            if [ ${#missing_deps[@]} -gt 0 ]; then
                echo "Missing deps: ${missing_deps[*]}"
                echo "Arch: sudo pacman -S ${missing_deps[*]}"
                action=$(notify-send \
                    -a "Wallpaper switcher" \
                    -c "im.error" \
                    -A "install_arch=Install (Arch)" \
                    "Can't switch to video wallpaper" \
                    "Missing dependencies: ${missing_deps[*]}")
                if [[ "$action" == "install_arch" ]]; then
                    kitty -1 sudo pacman -S "${missing_deps[*]}"
                    if command -v mpvpaper &>/dev/null && command -v ffmpeg &>/dev/null; then
                        notify-send 'Wallpaper switcher' 'Alright, try again!' -a "Wallpaper switcher"
                    fi
                fi
                exit 0
            fi

            # Set wallpaper path
            set_wallpaper_path "$imgpath"

            # Set video wallpaper
            local video_path="$imgpath"
            monitors=$(hyprctl monitors -j | jq -r '.[] | .name')
            for monitor in $monitors; do
                mpvpaper -o "$VIDEO_OPTS" "$monitor" "$video_path" &
                sleep 0.1
            done

            # The first frame stands in for the video wherever a still is needed
            thumbnail="$THUMBNAIL_DIR/$(basename "$imgpath").jpg"
            ffmpeg -y -i "$imgpath" -vframes 1 "$thumbnail" 2>/dev/null

            # Set thumbnail path
            set_thumbnail_path "$thumbnail"

            if [ -f "$thumbnail" ]; then
                create_restore_script "$video_path"
            else
                echo "Cannot extract a still from the video"
                remove_restore
                exit 1
            fi
        else
            # Update wallpaper path in config
            set_wallpaper_path "$imgpath"
            remove_restore
        fi
    fi

    # Determine mode if not set
    if [[ -z "$mode_flag" ]]; then
        current_mode=$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null | tr -d "'")
        if [[ "$current_mode" == "prefer-dark" ]]; then
            mode_flag="dark"
        else
            mode_flag="light"
        fi
    fi

    pre_process "$mode_flag"

    # A new wallpaper leaves the colours as they are. They are rendered when
    # asked for (--noswitch, which koompi-theme runs), when the mode changes, and
    # when there are none yet (the first run).
    if [[ -z "$noswitch_flag" && "$(rendered_mode)" == "$mode_flag" ]]; then
        return
    fi
    apply_palette "$mode_flag"
}

main() {
    imgpath=""
    mode_flag=""
    noswitch_flag=""

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --mode)
                mode_flag="$2"
                shift 2
                ;;
            # The scheme and the accent were choices once; the palette is fixed.
            # An old custom bind that still passes them gets its wallpaper anyway.
            --type)
                echo "switchwall: the palette is fixed; ignoring --type" >&2
                shift 2
                ;;
            --color)
                echo "switchwall: the palette is fixed; ignoring --color" >&2
                if [[ "${2:-}" =~ ^#?[A-Fa-f0-9]{6}$ || "${2:-}" == "clear" ]]; then
                    shift 2
                else
                    shift
                fi
                ;;
            --image)
                imgpath="$2"
                shift 2
                ;;
            --noswitch)
                noswitch_flag="1"
                # jq prints `null` and exits 0 for a missing key
                imgpath=$(jq -r '.background.wallpaperPath // empty' "$SHELL_CONFIG_FILE" 2>/dev/null)
                shift
                ;;
            *)
                if [[ -z "$imgpath" ]]; then
                    imgpath="$1"
                fi
                shift
                ;;
        esac
    done

    # Prompt for a wallpaper only when none was named and this is not --noswitch
    if [[ -z "$imgpath" && -z "$noswitch_flag" ]]; then
        cd "$(xdg-user-dir PICTURES)/Wallpapers/showcase" 2>/dev/null || cd "$(xdg-user-dir PICTURES)/Wallpapers" 2>/dev/null || cd "$(xdg-user-dir PICTURES)" || return 1
        imgpath="$(kdialog --getopenfilename . --title 'Choose wallpaper')"
    fi

    # If mode_flag is dark or light, try to find a variant with that mode suffix
    if [[ "$mode_flag" == "dark" || "$mode_flag" == "light" ]]; then
        # Get directory, filename without extension, and extension
        local imgdir imgbase
        imgdir="$(dirname "$imgpath")"
        imgbase="$(basename "$imgpath")"
        local imgname="${imgbase%.*}"
        local imgext="${imgbase##*.}"

        # Strip existing -dark or -light suffix
        local stripped_name="${imgname%-dark}"
        stripped_name="${stripped_name%-light}"

        # Construct the new path with the requested mode suffix
        local new_imgpath="${imgdir}/${stripped_name}-${mode_flag}.${imgext}"
        local new_stripped_imgpath="${imgdir}/${stripped_name}.${imgext}"

        # If the variant exists, use it
        if [[ -f "$new_imgpath" ]]; then
            imgpath="$new_imgpath"
        elif [[ -f "$new_stripped_imgpath" ]]; then
            imgpath="$new_stripped_imgpath"
        fi
    fi

    switch "$imgpath" "$mode_flag" "$noswitch_flag"
}

main "$@"
