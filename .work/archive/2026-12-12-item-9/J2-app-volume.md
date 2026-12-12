# J2. Per-app volume in the Sound list

Rules: `jobs/CONTRACT.md`. Reason: `docs/design/omarchy-4.6-2026-12.md:77` ("Per-app volume, listed only while an app plays", the Sound list in the right panel). Not a new program: QML only.

## Facts the lead checked

- No per-app volume exists. `dots/.config/quickshell/koompi/services/Audio.qml` (124 lines) filters stream nodes out (around line 32) and binds devices in a `PwObjectTracker` (around line 66).
- The right panel's Sound page is `dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcSoundPage.qml` (55 lines); Settings' is `dots/.config/quickshell/koompi/modules/settings/SoundConfig.qml` (198 lines).

## Decided

1. "An app plays" means a PipeWire output stream node (`isStream`, sink direction) linked to a sink. Corked or unlinked streams are not listed. Recording streams are out.
2. Bind the listed stream nodes in a `PwObjectTracker`, or their volumes read stale and writes do nothing.
3. Below the output devices, with no header and no space when nothing plays. One row per app: its icon, its name (`application.name`, not the stream title; fall back to the binary name), a slider, and mute on the icon. Several streams of one app collapse into one row that sets them all.
4. Settings > Sound shows the same component; no second implementation.
5. Motion: rows appear and leave with the shell's standard animation, no jump of the list above.

## Owns

`dots/.config/quickshell/koompi/services/Audio.qml`, `dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcSoundPage.qml`, `dots/.config/quickshell/koompi/modules/settings/SoundConfig.qml`, a new component beside them, and new `tests/test_app_volume*.sh`.

## Done means

- A test with a real or mocked PipeWire (look at how existing audio tests do it: `git grep -l -i pipewire tests`): a playing stream shows one row; two streams of one app, one row; the slider moves both; a stopped stream leaves.
- The panel rendered with and without a playing app (shots read in full), no binding loops, file limits held.
- Strings listed.
