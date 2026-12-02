# shellcheck shell=bash
# Build output the repo no longer ships, left in the installed shell tree.
# ./setup's files step syncs ~/.config/quickshell/koompi with rsync --delete and
# excludes zig-out/, .zig-cache/ and __pycache__/, and rsync keeps any directory
# that still holds excluded files. So scripts/global-menu (the zig menu daemon,
# with a tests/__pycache__ the earlier migration did not expect) and
# scripts/searchd (the reverted native search index) stayed behind: about 360 MB
# on one machine. A directory goes only when every file in it is that build output.
#
# Runs as the user under `bash -euo pipefail`, once per user (the marker is this
# filename), and must be safe to run twice: check state before changing it.
# See docs/agents/migrations.md.
scripts="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/koompi/scripts"

for name in global-menu searchd; do
    dir="$scripts/$name"
    [[ -d "$dir" ]] || continue
    other="$(find "$dir" -mindepth 1 \( -name zig-out -o -name .zig-cache -o -name __pycache__ \) -prune \
        -o ! -type d -print -quit)"
    if [[ -z "$other" ]]; then
        rm -rf -- "$dir"
        echo "removed the stale build output in $dir"
    else
        echo "left $dir in place: it holds more than build output ($other)"
    fi
done
exit 0
