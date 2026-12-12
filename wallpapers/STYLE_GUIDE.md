# KOOMPI Wallpaper Style Guide

## Direction

KOOMPI wallpapers should feel like desktop backgrounds first: calm, spacious, readable behind panels/widgets, and visually premium.

The inspiration is the design logic behind polished desktop wallpapers such as macOS abstract and space/universe wallpapers, but KOOMPI must not copy Apple assets, compositions, trademarks, or exact visual identity.

## What macOS-style abstract/universe wallpapers do well

### 1. They preserve icon/text readability

Good desktop wallpapers usually have:

- broad smooth gradients
- low-to-medium detail in the center
- no noisy text or tiny repeated patterns
- enough dark/light contrast for panels and widgets
- clean negative space

### 2. They feel dimensional but not busy

They often use:

- soft depth
- blurred organic shapes
- light bloom
- atmospheric haze
- large-scale forms instead of small details
- subtle texture instead of sharp clutter

### 3. They support system theming

A good wallpaper should produce useful theme colors:

- one clear dominant hue
- one or two accent hues
- not too many saturated competing colors
- dark and light variants when possible

### 4. Universe wallpapers use scale and atmosphere

Space images work well when they have:

- large dark regions for readability
- nebula/cloud structure as a soft focal point
- star fields that are present but not noisy
- high resolution
- cinematic color balance

### 5. They avoid literal UI conflict

Avoid wallpapers with:

- text/logos/watermarks
- faces as the main focal point
- hard high-contrast edges behind panels
- busy detail across the whole frame
- extremely saturated colors everywhere

## The shipped set

Ten wallpapers ship in this folder. The package installs them to `/usr/share/backgrounds/koompi/`, and `./setup` copies each one into `~/Pictures/Wallpapers` once, so one you delete stays deleted.

The two brand pieces were made for KOOMPI by hand. The other eight are drawn by our own generator, `dots/.config/quickshell/koompi/scripts/images/abstract_wallpaper.py`, from the style, palette and seed below. All ten are KOOMPI's own work, so no licence file sits beside them.

| File | Style | Palette | Seed | Size | JPEG quality |
| --- | --- | --- | --- | --- | --- |
| `koompi-antlers.jpg` | brand art | | | 3840x2160 | 63 |
| `koompi-synthwave.jpg` | brand art | | | 1920x1200 | |
| `koompi-folds-glacier.jpg` | folds | glacier | 42 | 3840x2160 | 88 |
| `koompi-waves-angkor.jpg` | waves | angkor | 23 | 3840x2160 | 88 |
| `koompi-aurora-ocean.jpg` | aurora | ocean | 23 | 3840x2160 | 88 |
| `koompi-dunes-dusk.jpg` | dunes | dusk | 42 | 3840x2160 | 88 |
| `koompi-rings-mekong.jpg` | rings | mekong | 42 | 3840x2160 | 88 |
| `koompi-contour-graphite.jpg` | contour | graphite | 108 | 3840x2160 | 84 |
| `koompi-lines-forest.jpg` | lines | forest | 23 | 3840x2160 | 70 |
| `koompi-orbs-dawn.jpg` | orbs | dawn | 11 | 3840x2160 | 88 |

To draw one again (rendered 2026-12-12 with rsvg-convert 2.63.4 and ImageMagick 7.1.2):

```sh
g=dots/.config/quickshell/koompi/scripts/images/abstract_wallpaper.py
python3 -I "$g" --width 3840 --height 2160 --style folds --palette glacier --seed 42 > /tmp/w.svg
rsvg-convert -o /tmp/w.png /tmp/w.svg
magick /tmp/w.png -strip -sampling-factor 4:2:0 -interlace JPEG -quality 88 wallpapers/koompi-folds-glacier.jpg
```

The quality starts at 88 and steps down until the file is under 600 KB; fine lines and the grain cost the most. A new one is named `koompi-<style>-<palette>.jpg` and gets a row here; `tests/test_wallpaper_pack.sh` holds the set to this table.

## Desktop abstract criteria

A desktop-grade abstract wallpaper should be:

- 1920px wide minimum, preferably 2560px or 3840px
- no text or obvious watermark
- smooth enough for widgets and panels
- not too painterly/noisy unless cropped well
- visually calm at the center/top where shell UI appears
- usable with both dark and translucent shell elements

## Universe criteria

A universe wallpaper should be:

- public domain or clearly permissive
- high resolution
- mostly dark or with large calm regions
- not overloaded with tiny stars across every pixel
- cinematic but not distracting
- suitable for random-hourly workspace use

## KOOMPI-specific rules

- Do not copy Apple wallpaper files.
- Do not clone exact Apple compositions.
- Use public-domain or permissively licensed sources such as NASA/JPL/ESA where license permits.
- Keep source metadata with downloaded images.
- Workspace wallpaper changes must not trigger global theme regeneration by default.
- Current UI/UX should stay as-is unless a change clearly improves desktop usability.
