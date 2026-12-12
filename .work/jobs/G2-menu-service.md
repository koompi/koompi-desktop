# G2. The menu daemon outlives the shell and starts before login apps

Rules: `jobs/CONTRACT.md`. Rust for the daemon change; bash only as thin glue in setup.

## Facts the lead checked

- `services/GlobalMenuService.qml:57-63` starts the daemon as a qs child (`Process`, `stdinEnabled`, stdout `SplitParser`), from `KOOMPI_GLOBAL_MENU_DAEMON`, `~/.local/bin/koompi-global-menu-daemon` or `/usr/lib/koompi/koompi-global-menu-daemon`. A shell restart kills it; `./setup update` stops "this session's koompi-global-menu-daemon".
- Qt checks for the registrar once per process, so a Qt app started while the name is unowned never exports (the 2026-12-09 repro `~/.tmp/globalmenu-audit-2026-12-09/late.out`). Telegram autostarts at login and races the shell.
- The session: `dots/.config/hypr/hyprland/execs.lua:25` runs `dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE && systemctl --user start hyprland-session.target`; `dots/.config/systemd/user/hyprland-session.target` binds graphical-session.target and wants xdg-desktop-autostart.target.
- Built by `sdata/install/setups/globalmenu.sh` into `~/.local/bin`. The roadmap's N5 later moves the registrar into `koompi-shelld`; this job is the menu half of N5 pulled forward, so keep the protocol small enough to fold in.

## Decided (the lead with Fable)

1. A systemd user unit `koompi-global-menu.service` (in `dots/.config/systemd/user/`), part of the graphical session, ordered before `xdg-desktop-autostart.target`, restarting on failure. It owns the registrar name for the whole session.
2. The daemon serves the shell over a Unix socket under `$XDG_RUNTIME_DIR` (same JSON lines and commands as today, both ways), sends the current state to each new client, and keeps running when clients go. The shell (`GlobalMenuService.qml`) connects, reconnects on loss, and keeps today's child-process start only as the fallback when no unit/socket exists (nested tests, a machine without the unit), never two registrars at once.
3. `./setup update` restarts the unit when the binary changed instead of killing a qs child. An existing user gets the unit enabled by setup or a migration (`docs/agents/migrations.md`), with a test.
4. Hyprland's environment (`HYPRLAND_INSTANCE_SIGNATURE`) reaches the unit through the import above; check it, and that the daemon follows a Hyprland restart within the same login.

## Owns

`globalmenu/` (daemon and core), `services/GlobalMenuService.qml`, `sdata/install/setups/globalmenu.sh`, the new unit, setup's stop/restart of the daemon (find it: `grep -rn 'global-menu-daemon' setup sdata`), a migration if needed, `tests/test_globalmenu_routes.sh`, new `tests/test_globalmenu_service*.sh`. **Not** the bar QML (G1).

## Done means

- A test that fails today: a Qt app (designer6 or dolphin) started while the shell is down, then the shell started, shows File; and one already running keeps its menu across a shell restart, with one registrar owner throughout.
- The unit's ordering proven (systemd-analyze verify, and in the test or by reading the generated autostart units' After=).
- cargo tests and the Python conformance suite pass; `test_globalmenu.sh` passes on the socket and on the fallback.
- What an existing user is left with after `./setup update`, and that it must not run while the screen is locked (it restarts nothing visible, but say so if it does).
