# C. Kiri's pill in the bar's tone

**Blocked.** Not dispatched until the founder has committed their work in `~/workspace/kiri` (`src/ui/styles.rs`, `src/ui/voice.rs` and nine other files were uncommitted on 2026-12-03). Depends on A, landed.
Design: `docs/design/bar-surfaces-2026-12.md`, sections 3.4, 3.5, 6 and 8 (M3, M5, M6).
This job is in the Kiri repository. Read the "Job C" section of `CONTRACT.md`.
Line numbers below are from the founder's uncommitted tree as read on 2026-12-03; find the code by its text.

## Goal

The dictation pill hangs from the top edge over the bar's centre. It should look cut from the bar: the bar's surface colour and the bar's text colour, changing with a fade when the bar changes. Today it takes matugen's background, so on a light glass bar it is a dark slab.

Two steps, two commits, verified apart. Step 1 must stand on its own if step 2 is dropped.

## Owns (in `~/workspace/kiri`)

- `src/ui/theme.rs`
- `src/ui/styles.rs`
- `src/ui/voice.rs`: the pill's colours, the layer namespace, the fade. Nothing in capture, transcription, paste or the daemon.
- Kiri's docs where the pill's colours are described

## Step 1: solid, in the bar's tone

1. `theme.rs`: a reader for `$XDG_RUNTIME_DIR/koompi-bar-surface.json` (shape in the design doc, 3.4). It is used only when the file parses, `version` is 1 and `/proc/<pid>` exists. Otherwise `Theme::load()` behaves exactly as today (matugen, then the built-in default).
2. Map: the pill's surface is `surface` at alpha 1 (the founder's `SURFACE_ALPHA = 1.0` stands); text is `ink`; secondary text is `subtext`; the dot and the waveform take `accent`; the error state takes `error`. The logo filter follows the ink's lightness, not `darkmode`.
3. `voice.rs`: read the file when the pill is built, and watch it while the pill is up (a `gio::FileMonitor` on the runtime dir, since the file is replaced by rename). On a change, move to the new colours over `fade_ms`.
4. The fade covers everything painted: the CSS surface and text (a CSS transition whose duration is `fade_ms`) and the Cairo-drawn ears (`draw_hug_ear`, around `voice.rs:152`) and waveform, which today capture their colour once (`voice.rs:532`). Give them one shared, interpolated colour state driven by a frame tick so the ears and the body are never two colours on one frame. `fade_ms` of 0 means no animation.

## Step 2: glass (separate commit; keep only if proved)

1. Set the layer namespace to `kiri-voice` (gtk4-layer-shell's namespace call, before the window is realised). This alone changes nothing visible.
2. When the file says `solid` is false, the surface takes the file's `alpha` instead of 1; when it says true, or there is no file, it stays opaque. `alpha` below 0.2 is treated as 0.2.
3. Prove, in a nested session with A's layer rule: over a glass bar with workspace icons under the pill, no icon shows through the pill's text. Crop the pill from the screenshot, enlarge it, and compare it with the same crop from step 1. If any ghosting shows, revert step 2's surface change (keep the namespace) and say so. The founder made the pill opaque for this exact reason.

## Acceptance

- With the nested shell's bar in flipped glass (bright wallpaper, dark mode): the pill's surface and text are the file's colours; before, the same shot shows the dark pill.
- With a window against the bar (solid): the pill follows within `fade_ms`.
- With no shell running, a stale pid, a truncated file or `version` 2: the pill is exactly what it is at your base.
- A change while the pill is up: ears and body share every frame's colour; no frame is the old or new colour out of step.
- `fade_ms` 0: the change lands on the next frame.
- Step 2 only: no ghosting, proved as above; the alpha never drops under 0.2.
- `cargo test` and `cargo clippy` are as clean as on your base.
- No change outside the owned files; dictation itself behaves as before (say how you checked without a microphone).

## Tests

- `theme.rs` unit tests: a good file; missing file; dead pid; bad JSON; unknown version; a colour that does not parse. Each falls back as specified.
- A unit test of the colour interpolation: start, middle, end; `fade_ms` 0.
- These fail on your base (the reader does not exist).

## Hand-off

- Screenshots of the pill in the nested session: flipped glass, solid bar, no shell, each cropped and enlarged; step 2's ghosting comparison.
- A frame sequence across a bar change with the pill up, with the real spacing.
- How you showed the pill without a microphone or a model, and any flag or override you added.
- `cargo test` and `cargo clippy` tails.
