# G. Tray icons you can tell apart; a low-battery notice that leaves

Wave 1. Depends on nothing. Two small fixes, two commits.
Design: `docs/design/bar-surfaces-2026-12.md`, section 10, items 1 and 5.
Paths are under `dots/.config/quickshell/koompi/` unless they start with `tests/`.

## Owns

- `modules/koompi/bar/SysTrayItem.qml` (the rest of `bar/` is job A's, running beside you; touch nothing else there)
- `services/Battery.qml`
- `services/Notifications.qml`, only if it has no way to withdraw a notification by a tag or an id
- new `tests/test_tray_icon_tint.sh`, `tests/test_battery_low_notice.sh`

## 1. Tray icons

On the founder's bar three of five tray icons are solid black rounded squares. `bar/SysTrayItem.qml:96-113`: with `tray.monochromeIcons` on (the default), the icon is desaturated and then a `ColorOverlay` paints the whole of it in the opaque ink. A symbolic glyph on a clear background comes out right. An app icon with a background plate becomes a filled shape.

Steps:

1. Tint only what is a glyph. An icon that is one flat colour on a clear background takes the bar's `fg`, as now. An icon with more than that (a plate, several colours) is drawn desaturated and keeps its own light and dark, so its shape inside the plate survives.
2. Decide which an icon is from its pixels, once per icon source, not from its name (most tray apps send pixmaps). Keep it cheap: no per-frame work, nothing that runs while the icon is unchanged.
3. The desaturated picture must read on both tones of the bar: say how you keep a dark plate visible on a dark bar and a light one on a light bar.
4. With `tray.monochromeIcons` off nothing changes. The missing-icon fallback (`extension` glyph) is unchanged.
5. Read the scheme, add no `Behavior` on its colours (job A makes the scheme itself fade).

Acceptance:

- Three fixture icons, generated in the test with `magick`: a white glyph on clear, a black glyph on clear, a two-colour mark on an opaque rounded plate. On a dark bar and a light bar: the two glyphs are the bar's `fg`; the plate icon shows its inner mark (inside the icon's bounds the picture has at least two luminance levels more than 0.25 apart, each covering 5% or more of it).
- On base the plate icon fails that check (one flat colour).
- No binding loop or warning in the log; the tray's menu and tooltip work as before.

## 2. The low-battery notice

`services/Battery.qml:55-64` sends "Low battery / Consider plugging in your device" with `notify-send` when the battery goes low off the charger. Nothing takes it back: on the founder's panel it sat for two days beside a battery at 80%.

Steps:

1. The notice is withdrawn when it stops being true: the charger is connected, or the level is above the low mark. It leaves the list and any popup.
2. Find it by something stable (an id kept from sending it, or a tag or hint), never by its translated text. The shell is the notification daemon: prefer closing it through `services/Notifications.qml`. Add a small withdraw function there only if none fits.
3. Going low again later sends a fresh one. The sound and the `battery-low` hook fire once per going-low, as today.
4. Look at the critical notice just below it in the same file: if it has the same fault, give it the same fix and say so.

Acceptance:

- With a stand-in battery (the existing battery tests show how one is faked): low and unplugged, the notice is in the list; plug in, it is gone; unplug while still low, it is back, once.
- The hook and the sound count one per going-low.
- A notification from another app with the same words is not withdrawn.
- On base the notice stays after plugging in.

## Tests

- `tests/test_tray_icon_tint.sh` (new): the three fixtures through the real `SysTrayItem` on both tones, pixel-checked. Fails on base.
- `tests/test_battery_low_notice.sh` (new): the sequence above against the real `Battery` and `Notifications` services on a private bus. Fails on base.

## Hand-off

- Enlarged crops of the three fixture icons on both tones, before and after, and what you saw.
- How an icon is classed, and what it costs.
- The notice's life in the test's log.
- `Translation.tr` strings: none expected; say if that changed.
