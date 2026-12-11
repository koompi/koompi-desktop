# D5: the desktop survives a memory-hungry job, and video holds off idle

Contract: `.work/jobs/CONTRACT.md`. Handoff dir: `/home/userx/.tmp/D5-handoff/`.

## Part 1: protect the desktop's own processes

**Why (checked by the lead, live, read-only, 2026-12-09):**
- **The shell lives in the terminal's unit.** The live shell `qs -c koompi` (pid 645153) is in `app.slice/hc-hold-a385a8f7.service`: the unit of herdr's terminal holder, because the shell was last restarted from a terminal. When systemd-oomd kills the biggest unit in `app.slice` under memory pressure, it kills the terminal and the desktop shell with it. Stopping that unit kills the shell too.
- **The terminal OOM kills on record are this failure.** The noos test runs filled `app.slice` to 24 GB; see TODO's "Terminal OOM" line.
- **Where the rest lives:** Hyprland is in `session-3.scope` (logind) and PipeWire in `session.slice/pipewire.service`.
- **Omarchy** keeps `session.slice` out of swap, with more CPU weight and `MemoryLow` (#20048, #20426).

**The job:**
1. **The shell starts in its own unit, every time.** Make every path that starts or restarts `qs -c koompi` put it in its own transient unit under `session.slice` (for example `systemd-run --user --slice=session.slice --unit=koompi-shell ...`), never inside the caller's cgroup. The paths include:
   - the session start (`start_shell.sh` or its successor);
   - `koompi-reload`;
   - `./setup update`'s restart;
   - the restart bind;
   - crash recovery.
   Find them all (`git grep -n 'qs -c koompi\|"qs", "-c"'`). Keep the shell's environment and its stdin and stdout wiring to its child daemons working (`koompi-shelld` and the menu daemon are its children today).
2. **Protect `session.slice`:** ship a user drop-in (`dots/.config/systemd/user/session.slice.d/koompi.conf` or what the koompi skill names) with `MemoryLow` sized for the shell and its services, `ManagedOOMPreference=avoid`, and a higher `CPUWeight`.
   - Say whether `MemorySwapMax=0` is wise on 4 GB and 8 GB machines, and choose.
   - Check what `test_app_slice.sh` already asserts about `app.slice`, and keep it true.
3. **Existing users:** after `./setup update` on the founder's machine, the next restart lands the shell in its own unit. Say what is left of the old placement until then.

## Part 2: prove video holds off the screensaver, lock and screen-off (B6)

- **Today:** `dots/.config/hypr/hypridle.conf` has listeners at 120 s (screensaver), 300 s (lock), 600 s (screen off) and 900 s (suspend). It does not set `ignore_dbus_inhibit`, so hypridle should honour `org.freedesktop.ScreenSaver.Inhibit`, which browsers use for video, and the Wayland idle-inhibit protocol, which mpv and fullscreen Chrome use. Nothing tests it. Omarchy's top complaint was exactly this (#6475, fixed in 4.6 by owning `org.freedesktop.ScreenSaver`).
- **Write a nested test:**
  - run hypridle with this config, its timeouts shortened in a test copy;
  - hold an inhibit through D-Bus `org.freedesktop.ScreenSaver.Inhibit`, and separately through a Wayland idle inhibitor (a small client, or `wayland-idle-inhibitor` if it is installed);
  - show that no listener fires past its timeout, and that it fires once the inhibit is released.
- **If the test shows an inhibit is not honoured, fix it.** Also check `test_keep_awake_own_inhibitor.sh` and `services/Idle.qml`, so the shell's own Keep Awake toggle still works.

## Owns

The shell start and restart scripts, `koompi-reload`, the restart lines in `sdata/install/**`, the systemd user drop-ins under `dots/.config/systemd/user/`, `hypridle.conf` (only if a fix needs it), a migration if one is needed, and tests.

## Done when

- **Part 1:** a nested test starts the shell by each path you changed, and shows it in its own unit under `session.slice` (`/proc/<pid>/cgroup`). It also shows that stopping the starting terminal's unit leaves the shell running. Use a test user manager, `systemd --user` on a private bus, or the closest the harness allows, and say exactly what you could and could not prove. `test_app_slice.sh`, `test_hyprland_service.sh`, `test_lock_survives_restart.sh` and every `test_update_*` pass.
- **Part 2:** the idle-inhibit test passes, and fails when the inhibit is not held.
