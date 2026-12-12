# J1. Capture: gpu-screen-recorder first, and QR decode

Rules: `jobs/CONTRACT.md`. Reason: `docs/design/omarchy-4.6-2026-12.md:78` ("Hardware encoding matters most on weak laptops. A decoded QR goes to the clipboard, not to its history.").

## Facts the lead checked

- `dots/.config/quickshell/koompi/scripts/videos/record.sh` runs `wf-recorder` (lines ~61-87), and stops one with `pkill wf-recorder`.
- `dots/.config/quickshell/koompi/services/ScreenRecording.qml:24` and `dots/.config/quickshell/koompi/modules/koompi/regionSelector/RegionSelection.qml:201` detect a recording with `pidof wf-recorder`.
- `sdata/dist-arch/koompi-screencapture/PKGBUILD:19` depends on `wf-recorder`.
- `gpu-screen-recorder` 6.2.1 and `zbar` 0.23.95 are in Arch `extra`; neither is installed on the founder's machine. `wf-recorder` 0.6.0 is.
- Search commands for capture live in `dots/.config/quickshell/koompi/services/commandTree/Captures.qml` (99 lines). The region selector has a `CharRecognition` mode beside screenshot and record.
- `wl-copy --sensitive` exists here; cliphist is 0.7.0, watched by `wl-paste --watch cliphist store` (`dots/.config/hypr/hyprland/execs.lua`).

## Decided

**Recording** (bash glue; no new program, so no Rust):
1. `record.sh` uses `gpu-screen-recorder` when it is on PATH, otherwise `wf-recorder`, for both whole-monitor and region. If gpu-screen-recorder cannot record a region or a monitor on Hyprland without a portal or polkit prompt, keep wf-recorder for that mode and say why in the report. Read its `--help` from the package page or source you can find offline; if you cannot verify a flag offline, say so rather than guess.
2. Stop with SIGINT to whichever is running (gpu-screen-recorder finalises the file on SIGINT); keep the save path and notices as they are (`tests/test_record_save_path.sh`).
3. Detection becomes "either recorder" in both QML files (`pidof gpu-screen-recorder wf-recorder` or equivalent).
4. Audio: the default output's monitor, chosen without the `pactl | grep monitor` guess when the recorder can name it (`default_output` for gpu-screen-recorder).
5. `koompi-screencapture` depends on `gpu-screen-recorder` and keeps `wf-recorder`.

**QR decode:**
1. One search command, "Read QR code", in `Captures.qml`, that opens the region selector in a new mode beside `CharRecognition`. A drag decodes that region; a click without a drag decodes the whole screen under it.
2. Decode with `grim` and `zbarimg -q --raw`. Add `zbar` to `koompi-screencapture`.
3. Found: copy the text with `wl-copy --sensitive` and show a notice with the text (a URL notice may carry an Open action). Nothing opens and no network is joined on its own.
4. None found: a notice "No QR code found", and the clipboard is untouched.
5. Not in history: prove with a test that cliphist 0.7.0 under the `wl-paste --watch` watcher skips a `--sensitive` copy (it should see `CLIPBOARD_STATE=sensitive`; the clipboard-paste work of 2026-12-10 may already filter on it: read `execs.lua`). If it does not skip it, delete the entry after the copy.

## Owns

- `dots/.config/quickshell/koompi/scripts/videos/record.sh`, `dots/.config/quickshell/koompi/services/ScreenRecording.qml`, `dots/.config/quickshell/koompi/services/commandTree/Captures.qml`;
- `dots/.config/quickshell/koompi/modules/koompi/regionSelector/**`, any new script under `dots/.config/quickshell/koompi/scripts/` for QR;
- `sdata/dist-arch/koompi-screencapture/PKGBUILD` and the setup package list that mirrors it (find it: `git grep -n wf-recorder sdata`);
- the wf-recorder stubs in `tests/keyboard-bar-session.sh`, `tests/test_bar_widgets_scheme.sh`, `tests/test_bar_wiring.sh`, `tests/test_record_save_path.sh`, and new `tests/test_capture_*.sh` / `tests/test_qr_*.sh`;
- the manual's capture lines (`git grep -n -i record docs/manual`).

## Done means

- A test: with only a stub `gpu-screen-recorder` on PATH it is used; with only `wf-recorder`, that; a second run stops whichever runs, with SIGINT.
- A test: QR found copies sensitive and notifies; none found notifies and leaves the clipboard; the history stays without the code.
- The QR mode renders in the region selector (a shot, read in full).
- Strings listed. The sudo line for the founder: `sudo pacman -S gpu-screen-recorder zbar`; say what happens until he runs it (wf-recorder; the QR command says zbar is missing).
