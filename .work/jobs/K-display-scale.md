# K. Scale, per monitor, in Displays

Added 2026-12-04. Base: `dev`. Independent of the other jobs.
Paths are under `dots/.config/quickshell/koompi/` unless they start with `dots/`, `tests/` or `docs/`.

## Why

The founder, 2026-12-04: "Make display scaling setting so the external monitors, per monitor." They move between a Samsung and a "WAM HDMI" 24-inch on the same HDMI port, beside the laptop's 1920x1200 panel. Settings > Displays shows each monitor's scale as text (`modules/settings/DisplaysConfig.qml:223-225`) and offers refresh rate and position, but no way to change the scale. `koompi-displays` (`dots/.local/bin/koompi-displays`) has `place`, `rate`, `keep`, `revert`; its writer already keys a rule by the display's description (`desc:`), so a setting follows a display across ports and two displays on one port keep their own.

## Goal

Each monitor in Settings > Displays has a Scale row. Picking a value applies it to that monitor only, asks "Keep this scale?" with the same countdown the refresh rate uses, and, kept, is written to `monitors.lua` under that display's own rule, so it comes back when that display is plugged in again and does not leak to another display on the same port.

## Owns

- `dots/.local/bin/koompi-displays`
- `modules/settings/DisplaysConfig.qml` and new files beside it for the row (it is 351 of 400 lines: the row is a new file, as the rate row is)
- `tests/test_displays_*.sh`, `tests/displays-hyprctl`, `tests/displays-monitors.json`; new `tests/test_displays_scale.sh`
- the manual page that describes Displays (`docs/manual/*`), and `docs/agents/*` if one describes the tool

Not yours: `modules/common/**`, `services/**` (say what is missing if a service lacks a reading), the right panel's Display page (`controlCenter/CcDisplayPage.qml`, job H), `translations/`, `docs/navigation.md`, the generic rule in `dots/.config/hypr/hyprland/general.lua` (`scale = "auto"` stays the default for a display with no rule).

## Steps

1. **The tool.** `koompi-displays scale <monitor> <value>`: apply with the monitor's current mode and position, wait until `hyprctl monitors -j` reports it, then arm the same pending record and deadline as `rate` so `keep` writes and `revert` (or the timeout, or a crash) puts the old scale back. Refuse a value Hyprland would reject and say why on stderr: Hyprland only takes a scale that divides the mode into whole logical pixels; find how 0.57 reports that (read `hyprctl` and the Lua stub, test in the nested compositor) rather than guessing. After a scale change, the positions of the other monitors must still touch without overlap or a gap: re-place the neighbours from their logical sizes, as `place` computes them.
2. **The choices.** Offer only values that are valid for that monitor's current mode, from 1 up to the largest that leaves at least 1024x640 logical: the usual steps (1, 1.25, 1.5, 1.75, 2, and 2.5, 3 on a 4K-class panel), snapped to what the mode accepts; mark the one Hyprland's `auto` would choose as "Recommended". Show what each means in plain terms: the logical size ("looks like 1536x864").
3. **The row.** In each monitor's block, above Refresh rate. A segmented choice if four or fewer fit the width, else a list. The confirm strip is the rate's, reworded ("Keep this scale?"); one pending change at a time across rate and scale.
4. **Persist.** Kept: the display's rule in `monitors.lua` carries the scale, keyed as the writer already keys (description when unique). Prove that a second display on the same port gets no rule from the first (extend `test_displays_desc.sh`).
5. **Existing users.** A `monitors.lua` written by an older tool keys by port (the founder's is from 2026-08-29: `HDMI-A-1` at scale 1, so today every HDMI display inherits the Samsung's rule). Say in the report what happens to such a file on the first change, and whether a migration is needed under `docs/agents/migrations.md`; if one is, write it in the files you own and test it, or put the exact edit in the report if it belongs elsewhere.

## Acceptance

- In a nested compositor with two outputs: the scale of one changes, the other's does not, and the layout has no gap or overlap; revert restores scale and positions; the timeout reverts; keep writes.
- The Settings row lists only accepted values, shows the logical size, and fits at 1366x768 and in Khmer and German.
- `monitors.lua` after keep parses, keeps unknown keys (vrr, bitdepth, cm, icc) and absent displays' rules, as today.
- No call touches the live compositor: tests use `tests/displays-hyprctl` or a nested one.

## Tests

`tests/test_displays_scale.sh` (new) for the tool with the fake `hyprctl`, plus the nested proof above; the Settings row in `shellshot.sh` at both sizes. Show the new test failing on the base.

## Hand-off

Report at `/home/userx/.tmp/K-handoff/K-report.md`: what Hyprland accepts as a scale and how you found out, the choices per mode you tested, the strings added, the migration answer, shots, and what you could not do. Do not run the full suite; the lead runs it.
