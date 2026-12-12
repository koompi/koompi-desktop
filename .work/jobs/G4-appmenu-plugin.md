# G4. Our own Hyprland appmenu plugin, so Chrome and Electron show real menus

Rules: `jobs/CONTRACT.md`, with one exception below. C++ is forced here (Hyprland plugins are C++ against Hyprland's own API): keep the C++ to the protocol shim; everything else is in the Rust daemon.

## Clean room: read this first

A third-party plugin (hypr-appmenu) proved the route, but it has **no licence**, so we write our own. **Do not open, fetch or search for hypr-appmenu**, its repository, or anything under `/home/userx/.tmp/G3-handoff/` or `/home/userx/.tmp/gm-review/src/`. Work from the KDE protocol XML (`org_kde_kwin_appmenu`, plasma-wayland-protocols, LGPL-2.1), Hyprland's own headers (`/usr/include/hyprland/`) and its documented plugin API, and our `plugins/koompi-swipe-progress/` as the house pattern.

## Facts the lead checked (from the spike, as behaviour only)

- Chrome 158 and Electron 43 (Obsidian) create a dbusmenu on Wayland only if the compositor offers the global `org_kde_kwin_appmenu_manager`, and each window then calls `set_address(service_name, object_path)` on its `org_kde_kwin_appmenu`. They check for the global once at startup: an app started before the plugin loads never exports.
- Electron also calls the registrar's `RegisterWindow` itself once the global exists, so our daemon already shows it; Chrome does not.
- Our registrar gains `RegisterSurfaceMenu(u pid, s service, s path)` (G2 lands it in `globalmenu/`; one entry per process, newest wins) and `UnregisterWindow(u pid)` drops it.
- Hyprland 0.57.2, headers installed (`hyprland.pc`). No hyprpm on this machine. Hyprland refuses a plugin built for another version, so a stale build cannot break anything.
- Hazard seen in the spike: a plugin that destroys clients' appmenu resources when it is unloaded kills Chrome (`invalid object` on the next window close). Never destroy client resources on exit, and never unload in normal use.
- Loading from the config with `hl.plugin.load(...)` in hyprland.lua works and survives `hyprctl reload`; the swipe plugin's `exec hyprctl plugin load` (`dots/.config/hypr/hyprland/execs.lua:10`) runs async and races autostarted apps.

## Decided (the lead)

1. `plugins/koompi-appmenu/`: implements `org_kde_kwin_appmenu_manager` v2, takes `set_address` per surface, and calls the registrar's `RegisterSurfaceMenu(pid, service, path)` on the session bus (pid from the client's credentials), again when one of that client's windows takes focus, and for every known surface when `com.canonical.AppMenu.Registrar` changes owner. `UnregisterWindow(pid)` when a client's last appmenu goes. Bus calls must never block the compositor (no waiting on replies). On a version mismatch: no toast, just do nothing.
2. Built like the swipe plugin: Makefile, `rebuild` script, a PKGBUILD + pacman hook under `sdata/dist-arch/koompi-appmenu/` that rebuilds after each Hyprland upgrade. Plus a `./setup` build step into `~/.local/lib/koompi/hyprland/` (no sudo), so the founder's machine gets it from `./setup update`.
3. Loaded synchronously from the config, guarded by a file check, user path first then `/usr/lib/koompi/hyprland/`. Takes effect at the next login for apps already running; say so.
4. Tests: a nested Hyprland test with a small Wayland client (look at `tests/wl_virtual_pointer.py`'s `Wire`) that binds the global, calls `set_address`, and checks the registrar got `RegisterSurfaceMenu` (a mock registrar on the private bus is fine); plus an optional end-to-end with google-chrome that skips when Chrome is absent (`--ozone-platform=wayland`, throwaway `--user-data-dir`, no network: `unshare --user --map-current-user --net`).

## Exception to the contract

Network: you may fetch the KDE protocol XML (`appmenu.xml` from invent.kde.org/libraries/plasma-wayland-protocols) and Hyprland's plugin docs or v0.57.2 sources for reference. Nothing else, and nothing about hypr-appmenu.

## Owns

`plugins/koompi-appmenu/` (new), `sdata/dist-arch/koompi-appmenu/` (new), the setup build step (follow where the swipe plugin or globalmenu is built: `sdata/install/setups/`), the plugin load line in `dots/.config/hypr/hyprland/execs.lua` (or wherever the config loads plugins), new `tests/test_appmenu_plugin*.sh`. **Not** `globalmenu/` (G2) or the bar QML (G1).

## Done means

- The nested test fails without the plugin and passes with it; the Chrome end-to-end shows Chrome's `/com/canonical/menu/1` registered (busctl, GetMenus) in a nested session with the daemon from G2's branch or a mock.
- The plugin loads and survives `hyprctl reload` in the nested session; a window close in Chrome after reload keeps Chrome alive.
- No sudo for the founder's machine; say what the package route needs.
- Licence header on every new file in line with the repo's licence.
