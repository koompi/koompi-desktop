# Theming

Entry point for a user or agent: `koompi theme {regenerate,mode}`
(`dots/.local/bin/koompi-theme`). Don't call `matugen` or `switchwall.sh` directly —
`koompi-theme` is the stable interface; the pipeline underneath is not.

## One palette

The colours are fixed: `dots/.config/quickshell/koompi/scripts/colors/palette.json` holds
the dark and the light set, neutral greys with KOOMPI green (`#00A859`) as the one accent,
and the terminal's ANSI colours. No colour comes from the wallpaper, and there is no scheme
or accent to choose. A wallpaper change touches no colour file; only the mode does.

## Pipeline

`koompi-theme` → `switchwall.sh --noswitch [--mode m]` → `render_palette` (`palette.json`
in the chosen mode, imported into `matugen json`, which fills every template; then
`material_colors.scss` for the terminals) → `applycolor.sh` → `post_process()`
(`handle_qt_app_colors`, `code/material-code-set-color.sh`, Zed, the agent theme sync, run
in parallel).

- `koompi theme regenerate` — write the palette out again in the current mode.
- `koompi theme mode <dark|light>` — switch light/dark.

A plain wallpaper switch renders nothing unless no colours exist yet (a first run) or it
asks for the other mode. `matugen` is optional: `koompi-theme` checks for it and exits 0
with a warning if absent, leaving whatever colors are already applied.

## Templates

`dots/.config/matugen/config.toml` lists every fan-out target under `[templates.*]`.
Each entry maps a template under `dots/.config/matugen/templates/<app>/` to a
generated output path — currently: shell (`m3colors`), Hyprland (`hyprland`,
`hyprlock`), `fuzzel`, `gtk-3.0`, `gtk-4.0`, KDE (`kde_colors`, `kde_scheme` →
`~/.local/share/color-schemes/KoompiMaterial.colors`), `qt6ct_scheme`, and the raw
`wallpaper` path. Adding a new themed app means adding a `[templates.*]` entry plus
a template file — not a new script outside this pipeline.

## Fan-out beyond matugen templates

Some targets aren't matugen templates and are separate steps in
`switchwall.sh`'s `post_process()`:

- `handle_qt_app_colors` — merges the generated KDE scheme into `kdeglobals` (no KDE
  tool is on PATH to do it for us) and writes `qt6ct.conf`.
- `code/material-code-set-color.sh` — VSCode-family editors (not Zed — KOOMPI's
  chosen editor has no theme sync yet).

If you're adding a new fan-out target, follow this pattern: a template under
`matugen/templates/` if matugen can drive it directly, otherwise a `post_process()`
step in `switchwall.sh` if it needs scripting matugen can't do alone.

## The bar's colours, for surfaces that touch it

Anything drawn on the bar, or cut from its surface (its menus, the island, Kiri's dictation
pill), takes its colours from the bar's scheme (`modules/koompi/bar/BarScheme.qml`), not the
theme: over glass of the other tone (a bright wallpaper in dark mode) the bar's text is dark,
and a theme colour is unreadable there.

- **Tokens.** `fg`, `subtext`, `inactive`, `element`, `elementActive`, `hover`, `pressed`,
  `group`, `separator`, and the accent and error families: `accent`, `onAccent`,
  `accentHover`, `accentActive`, `error`, `onError`. Unflipped they are the theme's
  (`colPrimary`, `colOnPrimary`, `colPrimaryHover`, `colPrimaryActive`, `colError`,
  `colOnError`). Flipped, `accent` is the theme's primary stepped toward `ink` until it holds
  4.5:1 on `glass`, `onAccent` is whichever of `glass` and `ink` holds 4.5:1 on it, and the
  error pair is built the same way. `tests/test_bar_contrast.sh` checks both pairs in both
  tones for the shipped dark and light schemes.
- **Where they go and what is drawn.** `flipped`, `lightText`, `glass`, `ink`, `target` and
  `tintOver()` are where the bar is going, and switch at once. The tokens and `surface` are
  what is drawn: the bar's scheme fades every one of them on one progress
  (`Appearance.animation.elementMoveFast`, 100 ms or less with Reduce Motion), from glass to
  solid, back, and across a tone flip.
- **Readers add no `Behavior` on a scheme colour.** The scheme already fades; a second ease
  lags behind it. A widget that eases its own state (hover, open, running) eases a number and
  mixes the scheme's colours by it, as `GlobalMenu.qml`'s title veil does. A shared widget
  that already eases its own colour (`RippleButton`'s background) takes `target.<token>`
  instead, so its ease is the only one and runs on the same role from the same frame.
- **`onAccent` and `onError` are aliases.** QML reads a binding on a property named
  `on<Upper>` as a signal handler, so those two are aliases to an inner object; the target
  sets name them `textOnAccent` and `textOnError`.
- **Reaching it from another window.** `BarSurface.bars[screenName]` (`services/BarSurface.qml`)
  is that screen's bar window or undefined; the map is replaced on every change, so a binding
  follows a bar coming and going. From the window take `barScheme`, `barGlass` (`{flipped,
  tint}`, null when solid), `barSurface` (the drawn colour, fading), `barSurfaceTarget` (where it
  is going) and `barWallpaper`, as a child of the bar does.
- **Cut from the bar.** A surface that meets the bar's edge is the bar's own surface, so no line shows
  where the two meet: the attached island reads `barSurface`, and the bar's menus and the tray list take
  `BarCutFill` (`modules/koompi/bar/BarCutFill.qml`) with `flush: true`, whose `color` is the bar's drawn surface
  every frame. A surface that floats clear of the bar (a bar popup, the right panel) gives `BarCutFill` the screen
  and the band it covers: over glass its `color` is the glass at the tint the wallpaper under the band needs, never
  under the bar's own; solid, the bar's surface; it fades on the effects role from the same frame as the bar.
  Paint with its `scheme` either way.
- **Outside the shell.** `BarSurface` describes the focused screen's bar in
  `$XDG_RUNTIME_DIR/koompi-bar-surface.json`, for Kiri's dictation pill and the Files window. It is written whole
  and renamed into place when a target changes (never on an animation frame). It is removed
  with the last bar (so when the shell quits cleanly or reloads, too) and when the bar has no
  background:

  ```json
  {"version": 1, "pid": 1234, "solid": false, "flipped": true,
   "surface": "#f6f8fb", "alpha": 0.45,
   "ink": "#131314", "subtext": "#404142", "accent": "#058348", "on_accent": "#f6f8fb",
   "error": "#b3261e", "bar_height": 40, "fade_ms": 200, "ground": [0.31, 0.84]}
  ```

  `pid` is the shell's, so a reader tells a stale file from a live one. A reader fades to the
  new colours over `fade_ms`, which already honours Reduce Motion. `ground` is the darkest and
  the brightest part of the whole wallpaper, 0 to 1 in gray, or null when it cannot be measured:
  Files thickens its glass by it until its text reads.
