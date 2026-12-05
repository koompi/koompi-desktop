#!/usr/bin/env bash
# The half logo and the island on two outputs: the mark holds still at the top edge, the island hangs from
# the bar's lower edge and meets it with no line, and the shell lives through focus moving past a fullscreen
# window. The session itself is tests/island-two-outputs-session.sh, which nests everything it starts in
# tests/with-nested-hyprland.sh (a headless KWin on a private bus, a HOME and runtime dir of its own).
exec bash "$(dirname -- "${BASH_SOURCE[0]}")/island-two-outputs-session.sh" "$@"
