# A. The bar's surface, shared and fading

Wave 1. Depends on nothing. B and C are built on what you publish; get the names in section "What others read" exactly right.
Design: `docs/design/bar-surfaces-2026-12.md`, sections 3 and 8 (M1, M5, M6).
Paths are under `dots/.config/quickshell/koompi/` unless they start with `hypr/`, `tests/` or `docs/`.

## Goal

The bar's colours become a set others can use: they gain an accent and an error pair, they fade as one when the bar changes, any window can read them for its screen, and Kiri can read them from a file.
On the bar itself nothing looks different at rest. What changes is the moment of switching: today the background fades and most text jumps.

## Owns

- `modules/koompi/bar/**`, except `SysTrayItem.qml` (job G), `Workspaces.qml` and `WindowActionsMenu.qml` (the founder's uncommitted work; never edit)
- new `services/BarSurface.qml`
- `hypr/hyprland/rules.lua` (two layer rules, nothing else)
- `docs/agents/theming.md`
- `tests/test_bar_contrast.sh`, `tests/test_bar_menu_glass.sh`
- new `tests/test_bar_surface.sh`, `tests/test_bar_tone_fade.sh`

## Steps

1. **Tokens.** `bar/BarScheme.qml` gains `accent`, `onAccent`, `accentHover`, `accentActive`, `error`, `onError` (design 3.1). The flipped accent is found the way `tintOver` finds a tint: step the mix toward `ink` until `contrast(accent, glass) >= 4.5`.
2. **One fade.** `BarScheme` keeps `flipped` as the target and gains an animated `tone`, 0 to 1, on `Appearance.animation.elementMoveFast`. Every token is the mix of its theme end and its flipped end at `tone`. `lightText`, `glass`, `ink` and `tintOver` stay on the discrete `flipped`: `BarContent`'s two probes and `glassChoice` must give the same answers as before. A `BarScheme` made with no animation wanted (the probes, a widget's own fallback scheme) does not animate.
3. **One surface value.** `BarContent.surfaceColor` stays the target. Add the animated colour that is drawn, on the same role, and use it for the background rectangle (replacing the `Behavior` at line 106), the hug corners (`Bar.qml:219,241`) and `barSurface`. Keep a target too (`barSurfaceTarget` or the like) for readers that need where it is going.
4. **No second ease.** Grep `modules/koompi/bar` for `Behavior on color` (six files at base: `Pomodoro`, `GlobalMenuEntry`, `BarContent`, `ActiveWindow`, `GlobalMenu`, `Bar`). Where the colour comes from the scheme or the surface, remove the `Behavior`. Where it animates a state of the widget's own (hover, pressed, active), keep it. List each and which it was.
5. **The founder's two files.** Read `Workspaces.qml` and `WindowActionsMenu.qml` at your base. If either has a `Behavior` on a scheme colour, or reads a theme colour where it should read the scheme, do not edit: write the exact edit in your report.
6. **Registry.** `services/BarSurface.qml`, a singleton: `register(screenName, barWindow)`, `unregister(screenName)`, and `bars`, a map replaced on every change. Each bar window registers when built and unregisters on destruction. `GlobalMenuPopup.qml` keeps reading its own bar window; do not reroute it.
7. **Runtime file.** `BarSurface` writes `$XDG_RUNTIME_DIR/koompi-bar-surface.json` for the focused screen's bar, in the shape of design 3.4, whole and renamed into place, only when a value changes (targets, never animation frames), and removes it on a clean exit and when there is no bar surface to describe. Never write it outside `XDG_RUNTIME_DIR`. `fade_ms` is `Appearance.animation.elementMoveFast.duration` at the time.
8. **Layer rules.** In `hypr/hyprland/rules.lua`, beside the `quickshell:barMenu` lines (191): `quickshell:island` with `ignore_alpha = 0.2`; `kiri-voice` with `blur = true` and `ignore_alpha = 0.2`. One comment line each saying whose glass it is. Nothing else in that file.
9. **Docs.** `docs/agents/theming.md`: the new tokens, that a surface touching the bar reads `BarSurface.bars[screen]`, that readers add no `Behavior` on scheme colours, the runtime file's shape and who reads it.

## What others read (do not rename after you report)

- `BarSurface.bars[screenName]`: the bar window or undefined.
- On the bar window: `barScheme` (the animated scheme: `fg`, `subtext`, `inactive`, `element`, `elementActive`, `hover`, `pressed`, `group`, `separator`, `accent`, `onAccent`, `accentHover`, `accentActive`, `error`, `onError`, plus `flipped`, `lightText`, `glass`, `ink`, `tintOver`), `barGlass` (`{flipped, tint}` or null), `barSurface` (animated), `barWallpaper`.
- `$XDG_RUNTIME_DIR/koompi-bar-surface.json`, version 1, keys as in design 3.4.

If you must differ, say so at the top of your report: B and C are written against these.

## Acceptance

- At rest, the bar is pixel-for-pixel what it was in solid, glass and flipped glass (before and after screenshots, compared with `magick compare -metric AE`; say the count and where any difference is).
- Glass to solid, solid to glass, and a tone flip: background, text, icons, the hug corners and the controls change over the same frames. No bar file you own has a `Behavior` on a scheme or surface colour.
- The drawn surface's alpha is 0.2 or more on every frame of every fade except `bar.showBackground` going off.
- With Reduce Motion on the fade takes 100 ms or less.
- `tintOver`, `glassChoice` and the menus' tint give the same numbers as at base (`test_bar_contrast.sh`, `test_bar_menu_glass.sh` pass with their assertions intact).
- Flipped and unflipped, `accent` on `glass` and `onAccent` on `accent` hold 4.5:1, and `error`/`onError` the same, for the shipped dark and light schemes.
- Two screens with two bars: `bars` has both; removing a screen removes its entry.
- The runtime file appears, parses, carries the shell's pid, changes when the bar goes solid, and is gone after the shell exits cleanly.
- `hyprctl configerrors` is empty in the nested session.
- None of the founder's nine files is in your diff.

## Tests

- `tests/test_bar_tone_fade.sh` (new): the real `BarContent`, or the real `BarScheme` and surface driven the way `BarContent` drives them. Flip the tone; sample `fg`, `subtext`, `element`, `accent` and the surface every frame. Assert one shared progress, landing within 200 ms, both Reduce Motion cases, and the alpha floor. Fails on base (text lands on the first frame, the background later).
- `tests/test_bar_surface.sh` (new): the registry with two bars; the runtime file's keys, types, pid and atomic replacement, in a private `XDG_RUNTIME_DIR`; the two layer rules present in `rules.lua`. Fails on base.
- `tests/test_bar_contrast.sh`: add the accent and error pairs, both tones.

## Hand-off

- The exact names of everything in "What others read", copied from your code.
- The six `Behavior on color` files, each kept or removed and why; the edit the founder's two files need, if any.
- Frame sequences from `hyprshot.sh`: glass to solid with a bright wallpaper in dark mode (the flip), and solid to glass; what each frame showed and the real spacing.
- The runtime file's contents in glass, flipped glass and solid.
- The before and after rest-state comparison.
