#!/usr/bin/env bash
# A fullscreen window over the bar: one check (services/FullscreenCover.qml) for the island, the apps column and the
# right panel. Over a fullscreen window in the workspace shown or in a special workspace shown over it (Telegram's,
# Super+T), Wayland or XWayland, there is no tab and nothing of the island takes input, and a peek, the apps column and
# the right panel float at the screen's edge; with a maximized or client-only window, a fullscreen one on the other
# output, the special workspace hidden or the window closed, the tab and the attached surfaces hang from the bar. The
# session is tests/fullscreen-cover-session.sh, which nests everything it starts in tests/with-nested-hyprland.sh (a
# headless KWin on a private bus, a HOME and runtime dir of its own).
exec bash "$(dirname -- "${BASH_SOURCE[0]}")/fullscreen-cover-session.sh" "$@"
