#!/usr/bin/env bash
# Kiri's dictation in the island, nested: each state of a session in every look, the peek flush from the bar, and the
# real Kiri dictating into the shell with stand-ins for its microphone and its typing (tests/island-dictation-session.sh,
# which nests everything it starts in tests/with-nested-hyprland.sh). The Kiri half runs when KIRI_BIN names a built
# kiri, KIRI_MODELS the folder holding silero_vad_v4.onnx and parakeet-tdt-0.6b-v3-int8, and KIRI_WAV a WAV of English
# speech; else it says it skipped. DICTATION_SHOTS=<dir> keeps a crop of each state.
here="$(dirname -- "${BASH_SOURCE[0]}")"
rc=0
bash "$here/island-dictation-session.sh" looks || rc=1
bash "$here/island-dictation-session.sh" kiri || rc=1
exit "$rc"
