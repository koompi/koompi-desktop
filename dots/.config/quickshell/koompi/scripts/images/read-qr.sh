#!/usr/bin/env bash
# read-qr.sh IMAGE CROP FOUND NONE: reads a QR code in IMAGE, the region selector's frozen shot (cropped to CROP,
# WxH+X+Y, unless CROP is empty), copies its text and says what it found. FOUND and NONE are the notices' titles, as
# the shell translated them. The copy is --sensitive, so the clipboard history watch skips it; nothing opens on its
# own, and only a link's notice opens it, on a click. IMAGE is removed after.
set -uo pipefail

[[ $# -eq 4 ]] || { echo "usage: read-qr.sh IMAGE CROP FOUND NONE" >&2; exit 2; }
image=$1 crop=$2 found_title=$3 none_title=$4
trap 'rm -f -- "$image"' EXIT

if [[ -n $crop ]]; then
    magick "$image" -crop "$crop" +repage "$image" || exit 1
fi

if ! text="$(zbarimg -q --raw "$image")" || [[ -z $text ]]; then
    koompi-notify-send -a Shell "$none_title" ""
    exit 0
fi

printf '%s' "$text" | wl-copy --sensitive

# the notice list draws a body as rich text: a tag in a code must show as text and load nothing
body=${text//'<'/'&lt;'}
if [[ $text =~ ^https?://[^[:space:]]+$ ]]; then
    koompi-notify-send -a Shell "$found_title" "$body" --exec xdg-open "$text"
else
    koompi-notify-send -a Shell "$found_title" "$body"
fi
