# shellcheck shell=bash
# The session.slice drop-in (CPU weight and memory kept back for the shell and its services) reaches new users
# through skel and a git install through ./setup update, but koompi-migrate's sync skips systemd/user, so a
# packaged home never gets it. Written once where it is missing; a copy already there is the user's and stays.
# The user manager reads it at the next login. Its text is dots/.config/systemd/user/session.slice.d/10-koompi.conf,
# byte for byte (tests/test_shell_unit.sh holds them equal).
config="${XDG_CONFIG_HOME:-$HOME/.config}"
[[ -f "$config/hypr/hyprland/execs.lua" ]] || exit 0
dropin="$config/systemd/user/session.slice.d/10-koompi.conf"
[[ -e "$dropin" || -L "$dropin" ]] && exit 0

mkdir -p -- "$(dirname -- "$dropin")"
tmp="$(mktemp -- "$dropin.XXXXXX")"
trap 'rm -f -- "$tmp"' EXIT
cat > "$tmp" <<'CONF'
# The desktop's own processes: the shell in its koompi-shell-<n>.scope (start_shell.sh puts it there), PipeWire,
# the portals and the KOOMPI user services. Apps run in app.slice, the only slice systemd-oomd may kill in.
#
# No MemorySwapMax=0. Swap here is compressed RAM, where a page comes back in microseconds; pinning the session's
# ~700 MB in memory would leave a 4 GB machine less to reclaim and make the shell, one big process, what a
# system-wide OOM picks. MemoryLow keeps it resident instead, and still yields when nothing else can.
[Slice]
# twice app.slice's share of the CPU when both want it, so a build does not stall the bar, the audio or a frame
CPUWeight=200
# the shell's ~460 MB at start plus its services; the kernel grants it only as far as every ancestor
# (user@.service, user-<uid>.slice, user.slice) carries a MemoryLow of its own, which needs root
MemoryLow=768M
CONF
chmod 644 -- "$tmp"
mv -fT -- "$tmp" "$dropin"
echo "systemd/user/session.slice.d/10-koompi.conf: written; the session gets it at your next login"
