#!/usr/bin/env bash
# The island's tab and the island on two outputs: the tab hangs from the bar's lower edge and follows focus, the island
# grows out of it in its one layer and never into the bar's strip, neither meets the bar with a line, and the shell
# lives through focus moving past a fullscreen window. The session itself is tests/island-two-outputs-session.sh, which
# nests everything it starts in tests/with-nested-hyprland.sh (a headless KWin on a private bus, a HOME and runtime dir
# of its own).
exec bash "$(dirname -- "${BASH_SOURCE[0]}")/island-two-outputs-session.sh" "$@"
