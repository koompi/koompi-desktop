# G3. Spike: Chrome's real menus through the KDE appmenu protocol

Rules: `jobs/CONTRACT.md`, with one exception below. This is a spike: report, no merge expected unless it works cleanly.

## Facts the lead checked

- Chromium creates its dbusmenu on Wayland only when the compositor offers `org_kde_kwin_appmenu_manager`, and announces service name and object path per surface through that protocol (`ui/ozone/platform/wayland/ozone_platform_wayland.cc:461`, `chrome/browser/ui/views/frame/dbus_appmenu_registrar.cc:84`; copies in `/home/userx/.tmp/gm-review/src/`).
- Hyprland 0.57.2 has no such protocol; no plugins loaded. Headers are installed (`/usr/include/hyprland/`, `hyprland.pc`). google-chrome 158 is installed.
- A third-party plugin exists: https://github.com/memtable/hypr-appmenu (C++, 1 star, untested).

## Decided

1. Hyprland plugins are C++ against Hyprland's own C++ API; that is the one place the Rust rule cannot hold. Keep any C++ to the protocol shim; everything else (matching a surface to a window, handing the menu to the bar) stays in the Rust daemon.
2. First prove it in a nested Hyprland 0.57.2: build the plugin, load it **into the nested instance only** (`hyprctl -i`/the nested signature, never the live one), run google-chrome with `--ozone-platform=wayland` and a throwaway `--user-data-dir` under `/home/userx/.tmp/G3-handoff/`, and see whether Chrome exports a dbusmenu (busctl on its connections) with File, Edit, View, History, Bookmarks...
3. Then say how the daemon would learn the announcement (the plugin calling the registrar's RegisterWindow with the window, a hyprctl/IPC event, or a file), and which is smallest.

## Exception to the contract

Network: you may `git clone` https://github.com/memtable/hypr-appmenu into `/home/userx/.tmp/G3-handoff/` and fetch Hyprland or wayland-protocols sources for reference. Read every line of the plugin before you build or load it, and report anything it does beyond the protocol. Nothing else from the network.

## Owns

Nothing in the repo. Scratch under `/home/userx/.tmp/G3-handoff/`. If it works, you may add a plugin directory and a test on your branch, but say clearly that it is a proposal.

## Done means

A report: did Chrome show a real menu in the nested session (busctl output, a shot), what the plugin does (lines read, risks), how it would be built and kept in step with Hyprland updates (hyprpm, a package, ABI breaks per version), the smallest route into our daemon, and a size for the full job. Also try one Electron app if one is installed (`pacman -Qs electron`).
