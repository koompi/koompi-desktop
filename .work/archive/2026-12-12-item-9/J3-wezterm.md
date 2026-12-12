# J3. WezTerm on the fixed palette, dark and light

Rules: `jobs/CONTRACT.md`. Reason: `docs/design/omarchy-4.6-2026-12.md:80`. Config only; no program.

## Facts the lead checked

- `dots/.config/wezterm/wezterm.lua:34-90` draws `#00ff66` on `#020403`, with green tabs.
- `./setup` keeps a user's own `wezterm.lua` (KEEP_PATHS in `sdata/install/files.sh`; the founder's deploy prints "keeping your .config/wezterm/wezterm.lua"), so this changes new installs only. Confirm.
- The palette: `dots/.config/quickshell/koompi/modules/common/Appearance.qml` (`m3primary #00a859`, `m3inversePrimary #00733a`, `m3surfaceContainerLowest #0e0e0f`, and a light set you must find).
- **The founder's word, 2026-12-10:** "i don't like terminal text to be white. make it green on black as before." His system is `prefer-light`.

## Decided

1. WezTerm stays dark by default whatever the system appearance. Following the system would turn a prefer-light machine's terminal light.
2. Dark: text stays `#00ff66` (the founder's "as before"), on the palette's `#0e0e0f`; cursor, selection, tabs and split on the palette greens (`#00a859`, `#00733a`). No white anywhere: `brights[8]` (`#ffffff` today) becomes a pale green like ANSI white.
3. Light: a second scheme in the same file, dark palette green (`#00733a` or darker for contrast) on the palette's light surface, chosen by changing one line at the top of the file. No Settings control.
4. Both schemes meet WCAG AA (4.5:1) for text and every ANSI colour used as text on their background; compute it in the test.

## Owns

`dots/.config/wezterm/wezterm.lua` and a new `tests/test_wezterm_palette.sh`.

## Done means

- The test: parses both schemes (lua is installed: `lua -e`), fails on any neutral white or grey foreground, any ANSI 7/15 that is not green-tinted, and any contrast under 4.5:1; and fails on the old file.
- The file still loads in `wezterm --config-file ... ls-fonts` or `wezterm show-keys` if that works headless; say what you could run.
