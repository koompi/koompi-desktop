#!/usr/bin/env bash
# A test's private bus must not auto-start the host's services. With the stock
# session config it activates xdg-desktop-portal: the Hyprland backend segfaults
# off-session, so the live crash watcher toasts every run, and the document
# portal remounts $XDG_RUNTIME_DIR/doc out from under the live one.
set -uo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
CONF="$ROOT/tests/private-bus.conf"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

[[ -f "$CONF" ]] || fail "missing $CONF"

offenders="$(grep -nE --exclude="$(basename -- "${BASH_SOURCE[0]}")" '(^|[^-[:alnum:]])dbus-run-session[[:space:]]' "$ROOT"/tests/*.sh \
    | grep -vE '^[^:]+:[0-9]+:[[:space:]]*#|command -v|for tool in' \
    | grep -v -- '--config-file="$ROOT/tests/private-bus.conf"\|--config-file="$REPO_ROOT/tests/private-bus.conf"' || true)"
[[ -z "$offenders" ]] || fail "a private bus without tests/private-bus.conf:
$offenders"
echo "ok   static: every dbus-run-session in tests/ uses tests/private-bus.conf"

offenders=""
for file in "$ROOT"/tests/*.sh; do
    [[ "$(basename -- "$file")" == "$(basename -- "${BASH_SOURCE[0]}")" ]] && continue
    # one logical command per line, so env assignments on continued lines count
    while IFS= read -r launch; do
        missing=""
        [[ "$launch" == *'dbus-run-session --config-file='* ]] || missing+=" private bus,"
        [[ "$launch" == *'XDG_RUNTIME_DIR='* ]] || missing+=" XDG_RUNTIME_DIR,"
        [[ "$launch" =~ (^|[[:space:]])HOME= ]] || missing+=" HOME,"
        [[ "$launch" == *'-u WAYLAND_DISPLAY'* && "$launch" == *'-u DISPLAY'* ]] || missing+=" env -u WAYLAND_DISPLAY -u DISPLAY,"
        [[ -z "$missing" ]] || offenders+="$(basename -- "$file"):${missing%,}"$'\n'
    done < <(sed -e ':a' -e '/\\$/N; s/\\\n//; ta' "$file" | grep -E '(^|[^-[:alnum:]_/])kwin_wayland[[:space:]]+--')
done
[[ -z "$offenders" ]] || fail "a KWin that can reach the live session (no own bus, runtime dir or HOME, or the live displays let through):
$offenders"
echo "ok   static: every kwin_wayland in tests/ has a private bus, its own runtime dir and HOME, and no live display"

# A nested session left on the host's system bus reaches the host's services: a nested shell offered the host's polkit
# an authentication agent. The harness points DBUS_SYSTEM_BUS_ADDRESS at a socket in its own runtime dir that is never
# made, for every test it runs; nothing in tests/ hands the host's bus back; and every other KWin a test starts names an
# address of its own, but those tests/system-bus-allow.txt lists, a list that only shrinks.
joined() { sed -e ':a' -e '/\\$/N; s/\\\n//; ta' -- "$1" | grep -E '(^|[^-[:alnum:]_/])kwin_wayland[[:space:]]+--'; }
grep -qE 'DBUS_SYSTEM_BUS_ADDRESS="unix:path=\$RUN/[^"/]+"' <<< "$(joined "$ROOT/tests/with-nested-hyprland.sh")" \
    || fail "tests/with-nested-hyprland.sh does not point its KWin's DBUS_SYSTEM_BUS_ADDRESS into its own runtime dir: every session it runs can reach the host's system bus"
echo "ok   static: tests/with-nested-hyprland.sh runs every session on no system bus"

offenders="$(grep -nE --exclude="$(basename -- "${BASH_SOURCE[0]}")" -- \
    '-u[[:space:]]*DBUS_SYSTEM_BUS_ADDRESS|--unset[= ]DBUS_SYSTEM_BUS_ADDRESS|unset[[:space:]][^#]*DBUS_SYSTEM_BUS_ADDRESS|DBUS_SYSTEM_BUS_ADDRESS=[^[:space:]]*/run/dbus/|unix:path=(/var)?/run/dbus/' \
    "$ROOT"/tests/*.sh "$ROOT"/tests/*.py | grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' || true)"
[[ -z "$offenders" ]] || fail "a test hands a session the host's system bus back:
$offenders"
echo "ok   static: no test unsets DBUS_SYSTEM_BUS_ADDRESS or names the host's system bus"

ALLOW="$ROOT/tests/system-bus-allow.txt"
[[ -f "$ALLOW" ]] || fail "missing $ALLOW"
reach=""
for file in "$ROOT"/tests/*.sh; do
    [[ "$(basename -- "$file")" == "$(basename -- "${BASH_SOURCE[0]}")" ]] && continue
    while IFS= read -r launch; do
        [[ "$launch" == *'DBUS_SYSTEM_BUS_ADDRESS='* ]] || { reach+="$(basename -- "$file")"$'\n'; break; }
    done < <(joined "$file")
done
reach="$(grep -v '^$' <<< "$reach" | LC_ALL=C sort -u)"
listed="$(grep -vE '^[[:space:]]*(#|$)' "$ALLOW" | LC_ALL=C sort -u)"
new="$(LC_ALL=C comm -23 <(echo "$reach") <(echo "$listed") | grep -v '^$' || true)"
[[ -z "$new" ]] || fail "a nested session can reach the host's system bus (its kwin_wayland sets no DBUS_SYSTEM_BUS_ADDRESS):
$new"
gone="$(LC_ALL=C comm -13 <(echo "$reach") <(echo "$listed") | grep -v '^$' || true)"
[[ -z "$gone" ]] || fail "tests/system-bus-allow.txt lists a test whose sessions no longer reach the host's system bus; take it off:
$gone"
echo "ok   static: no other nested session reaches the host's system bus, but the $(grep -c . <<< "$listed") tests/system-bus-allow.txt still lists"

offenders="$(grep -nE --exclude="$(basename -- "${BASH_SOURCE[0]}")" '/run/user/' "$ROOT"/tests/*.sh \
    | grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' || true)"
[[ -z "$offenders" ]] || fail "a test reaches into the live session's runtime dir:
$offenders"
echo "ok   static: no test reaches into /run/user"

for tool in dbus-run-session dbus-send; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, activation not checked"; exit 0; }
done

# listing activatable names starts nothing, so this is safe on any machine
names="$(timeout 20 dbus-run-session --config-file="$CONF" -- \
    dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus \
    org.freedesktop.DBus.ListActivatableNames 2>&1)" || fail "the private bus did not answer: $names"
activatable="$(grep -oE 'string "[^"]+"' <<< "$names" | grep -v '"org.freedesktop.DBus"' || true)"
[[ -z "$activatable" ]] || fail "the private bus can auto-start host services:
$activatable"
echo "ok   bus: tests/private-bus.conf activates nothing but the bus itself"
