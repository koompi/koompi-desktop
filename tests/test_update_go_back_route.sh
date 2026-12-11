#!/usr/bin/env bash
# koompi update on the git route tells ./setup update not to reload, runs the
# migrations, then reloads itself, so the check after an update has to come
# from the engine: after its reload it runs ./setup update --post-check, and a
# failed check fails the update. --back hands the checkout's ./setup --back the
# whole job. test_update_go_back.sh covers what ./setup then does.
set -uo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
UPDATE="$ROOT/dots/.local/share/koompi/libexec/update"
failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/home/.local/state/koompi" "$T/rt" "$T/tmp" "$T/repo"
printf '%s\n' "$T/repo" > "$T/home/.local/state/koompi/repo-path"

cat > "$T/repo/setup" <<EOF
#!/bin/bash
printf 'setup %s [no-reload=%s]\n' "\$*" "\${KOOMPI_SETUP_NO_RELOAD:-}" >> "$T/order"
[[ "\$*" == "update --post-check" && -e "$T/check-fails" ]] && exit 1
exit 0
EOF
printf '#!/bin/bash\nprintf "koompi-migrate %%s\\n" "$*" >> "%s/order"\n' "$T" > "$T/bin/koompi-migrate"
printf '#!/bin/bash\nprintf "hyprctl %%s\\n" "$*" >> "%s/order"\n' "$T" > "$T/bin/hyprctl"
printf '#!/bin/bash\nexit 1\n' > "$T/bin/pacman"
printf '#!/bin/bash\nexit 1\n' > "$T/bin/pgrep"
# the shell restart lands here, never on a real shell; the stub stands in for a shell that came back
printf '#!/bin/bash\nexit 0\n' > "$T/bin/qs"
printf '#!/bin/bash\nexit 0\n' > "$T/bin/setsid"
printf '#!/bin/bash\nexit 0\n' > "$T/bin/koompi-hook"
printf '#!/bin/bash\nexit 0\n' > "$T/bin/systemd-inhibit"
cat > "$T/bin/loginctl" <<EOF
#!/bin/bash
[[ -e "$T/locked" ]] || exit 0
case "\$1" in
    list-sessions) printf '3 %s user seat0 tty1\n' "\$(id -u)" ;;
    show-session) echo yes ;;
esac
EOF
chmod +x "$T/repo/setup" "$T"/bin/*

engine() {   # status in $rc
    : > "$T/order"
    env -u XDG_CONFIG_HOME -u XDG_DATA_HOME -u XDG_STATE_HOME -u KOOMPI_SETUP_NO_RELOAD \
        -u WAYLAND_DISPLAY -u DISPLAY -u DBUS_SESSION_BUS_ADDRESS \
        HOME="$T/home" XDG_RUNTIME_DIR="$T/rt" TMPDIR="$T/tmp" PATH="$T/bin:$PATH" NO_COLOR=1 \
        HYPRLAND_INSTANCE_SIGNATURE=test KOOMPI_UPDATE_TRANSCRIPT=none KOOMPI_UPDATE_LOCKED=1 \
        bash "$UPDATE" "$@" < /dev/null > "$T/out" 2>&1
    rc=$?
}

engine --yes
(( rc == 0 )) || fail "a passing update failed ($rc): $(tail -n 8 "$T/out")"
expected='setup update --yes [no-reload=1]
koompi-migrate run
hyprctl reload
setup update --post-check [no-reload=]'
[[ "$(< "$T/order")" == "$expected" ]] \
    || fail "the check does not come once, after the engine's own reload: $(< "$T/order")"

touch "$T/check-fails"
engine --yes
(( rc != 0 )) || fail "an update whose check failed reported success"
grep -q 'did not start cleanly' "$T/out" || fail "a failed check was not reported: $(tail -n 8 "$T/out")"
rm "$T/check-fails"

engine --yes --no-reload
grep -q -- '--post-check' "$T/order" && fail "--no-reload still checked a session it did not reload"

engine --back --yes
(( rc == 0 )) || fail "--back failed ($rc): $(tail -n 8 "$T/out")"
[[ "$(< "$T/order")" == 'setup update --back --yes [no-reload=]' ]] \
    || fail "--back is not the checkout's ./setup update --back alone: $(< "$T/order")"

touch "$T/locked"
engine --back --yes
rm "$T/locked"
(( rc != 0 )) && [[ ! -s "$T/order" ]] || fail "--back ran under a locked session"

rm "$T/home/.local/state/koompi/repo-path"
engine --back --yes
(( rc != 0 )) || fail "--back with no recorded checkout did not refuse"

(( failed )) || echo "ok   update: koompi update checks after its reload, and --back hands the checkout the job"
exit "$failed"
