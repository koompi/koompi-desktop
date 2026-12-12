# E3. Resolution, rotation and Extend/Mirror (roadmap item 8, second half)

Rules: `jobs/CONTRACT.md`. Read `docs/navigation.md` for Settings > Displays, and use the `ui-design` skill's rules on top of the founder's five.

## Today

- `dots/.local/bin/koompi-displays` (363 lines, bash and jq) has `place`, `rate`, `scale`, `keep` and `revert`. A switched rate or scale waits for Keep; Revert, or 15 s of silence, undoes it. The pending record is single-slot (`refuse_if_pending`).
- Saved rules are keyed `desc:<description>` and already carry `transform` and `mirror`, but there is no command to set either, and no way to change resolution. A rate switch keeps the resolution.
- Settings: `modules/settings/DisplaysConfig.qml` (364 lines; the limit is 400), `DisplaysScaleRow.qml`, `DisplaysCommand.qml`, `display-scale.js`. The keep-or-revert bar sits at `DisplaysConfig.qml:263-295`.
- Tests: `tests/test_displays_*.sh`, with the stub `tests/displays-hyprctl` and `tests/displays-monitors.json`.

## What to build (decided by the lead with Fable, 2026-12-12)

1. **CLI:**
   - `koompi-displays mode <monitor> <WxH>`: the refresh rate follows on its own, using the highest rate at that size, or the current rate when it is offered.
   - `koompi-displays rotate <monitor> <0|90|180|270>`.
   - `koompi-displays mirror <monitor> <source>` and `koompi-displays extend`.
   - Each goes through the same pending, keep and revert as `rate` and `scale`, with one pending at a time. The displays beside a changed one move to stay touching, as `scale` does.
   - Saved rules keep the `desc:` key scheme exactly as `JQ_KEYS` makes it. Job E2's migration depends on it.
2. **Settings** (each row its own QML file, as `DisplaysScaleRow.qml` is):
   - **Extend or Mirror:** one two-way choice at the top of the page, shown only when two or more displays are on. Mirror shows the main display on the others. Pick which is main from the code (the focused display, or the internal panel) and say why.
   - **Resolution:** a short list in each display's card, with the native mode marked "Best for this display". No refresh rates in this list: the rate row already exists.
   - **Rotation:** external displays only, labelled Standard, 90°, 180° and 270°.
   - **One keep-or-revert bar** for every kind of change, reusing the existing one. Its text names what changed.
   - Plain words, no jargon ("Resolution", not "Mode"). No new setting beyond these.
3. Mirror and rotation must not break `display_scale.lua`, which skips a mirror (`m.is_mirror`).

## Owns

- `dots/.local/bin/koompi-displays`, `tests/displays-hyprctl`, `tests/displays-monitors.json`;
- new and changed `tests/test_displays_*.sh`;
- new row files under `modules/settings/`, the wiring in `DisplaysConfig.qml`, `display-scale.js` if needed;
- the Displays rows in `docs/navigation.md`;
- the Displays section of the manual, if one exists.

Not `sdata/migrations/` (job E2).

## Done means

- CLI tests that fail without the change:
  - `mode` switches and then reverts on silence;
  - Keep saves `mode`, `transform` and `mirror` under the `desc:` key;
  - `extend` clears a mirror;
  - a second change while one is pending is refused;
  - the existing `test_displays_*` cases still pass.
- The Displays page rendered headless or nested (`.work/tools/shellshot.sh` or `hyprshot.sh`), with one display and with two (the stub has fixtures). Read every PNG, and do a log check per the contract.
- The strings you add are listed for the lead.
- In the report: what Rithy should try with the WAM monitor plugged in (Mirror, then Revert; a resolution change, then Keep).
