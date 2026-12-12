#!/usr/bin/env bash
# LocalSend (G4): koompi-apps installs localsend-bin, and the one search finds it
# by what people type for it ("send", "share", "phone", "airdrop"), each with
# one row: the app's own name answers "send", the share row the rest. The probe
# loads the real LauncherSearch in a headless KWin on a private bus, once with a
# stub LocalSend desktop file on XDG_DATA_DIRS and once without, and runs the
# share row against a koompi-launch stub.
set -uo pipefail
shopt -s extglob

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
PKGBUILD="$REPO_ROOT/sdata/dist-arch/koompi-apps/PKGBUILD"
MANUAL="$REPO_ROOT/docs/manual/06-files.md"
LABEL="Share files with a phone"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

depends="$(bash -c 'source "$1" && printf "%s\n" "${depends[@]}"' _ "$PKGBUILD")"
grep -Fxq localsend-bin <<< "$depends" || fail "koompi-apps does not depend on localsend-bin"
apps="$(awk '/^readonly APP_CMDS=\(/,/^\)/' "$REPO_ROOT/setup")"
grep -qw localsend <<< "$apps" || fail "setup's APP_CMDS does not list localsend"
grep -Fq "**$LABEL** opens LocalSend" "$MANUAL" || fail "the manual does not say where LocalSend is"
echo "ok   static: koompi-apps depends on localsend-bin, setup lists it, the manual names the row"

for tool in qs kwin_wayland dbus-run-session; do
    command -v "$tool" > /dev/null || { echo "skip: no $tool, static checks only"; exit 0; }
done

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/shell" "$WORK/bin" "$WORK/home" "$WORK/rt" "$WORK/with/applications" "$WORK/without/applications"
chmod 700 "$WORK/rt"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
# an app in both runs, so the probe knows the desktop files have been read
for dir in with without; do
    printf '[Desktop Entry]\nType=Application\nName=Alpha\nExec=alpha\n' > "$WORK/$dir/applications/alpha.desktop"
done
printf '[Desktop Entry]\nType=Application\nName=LocalSend\nExec=localsend %%U\nIcon=localsend\n' \
    > "$WORK/with/applications/localsend.desktop"
cat > "$WORK/bin/koompi-launch" <<SH
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$WORK/launched"
SH
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld"
chmod +x "$WORK/bin"/*

cat > "$WORK/shell/localsend_probe.qml" <<'QML'
import qs.services
import Quickshell
import QtQuick

ShellRoot {
    id: probe
    property int failures: 0
    readonly property bool present: Quickshell.env("PROBE_PRESENT") === "1"
    readonly property string label: "Share files with a phone"

    function check(what, got, want) {
        const ok = JSON.stringify(got) === JSON.stringify(want);
        console.log((ok ? "PASS " : "FAIL ") + what + "  got=" + JSON.stringify(got) + (ok ? "" : " want=" + JSON.stringify(want)));
        if (!ok)
            probe.failures++;
    }

    Timer {
        interval: 100
        repeat: true
        running: true
        property int waited: 0
        onTriggered: {
            waited += interval;
            if (!AppSearch.list.some(app => app.id === "alpha") && waited < 10000)
                return;
            running = false;
            probe.run();
        }
    }

    function localSendRows() {
        return LauncherSearch.results.filter(row => row.name === probe.label || row.name === "LocalSend");
    }

    function run() {
        for (const query of ["send", "share", "phone", "airdrop", "AirDrop"]) {
            LauncherSearch.query = query;
            const rows = probe.localSendRows();
            console.log("VIEW  '" + query + "': " + LauncherSearch.results.map(row => row.name).join(" | "));
            probe.check("'" + query + "': rows that open LocalSend", rows.length, probe.present ? 1 : 0);
        }
        LauncherSearch.query = "send";
        probe.check("'send' is answered by the app's own row, not a second door", probe.localSendRows().map(row => row.name), probe.present ? ["LocalSend"] : []);
        LauncherSearch.query = "airdrop";
        const row = LauncherSearch.results.find(candidate => candidate.name === probe.label);
        if (row) {
            probe.check("the row says what Enter does", row.verb, "Open");
            row.execute();
        }
        console.log(probe.failures === 0 ? "PROBE OK" : "PROBE FAILED " + probe.failures);
        Qt.callLater(Qt.quit);
    }
}
QML

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
cd "$WORK/shell" || exit 1
timeout 60 qs -p "$WORK/shell/localsend_probe.qml" > "$WORK/qs-$PROBE_PRESENT.log" 2>&1
SH
chmod +x "$WORK/inner.sh"

run_probe() { # $1: 1 with the LocalSend desktop file, 0 without
    local data="$WORK/without"
    (( $1 == 1 )) && data="$WORK/with"
    env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
        HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$WORK/no-system-bus" PATH="$WORK/bin:$PATH" WORK="$WORK" \
        XDG_CONFIG_HOME="$WORK/home/.config" XDG_STATE_HOME="$WORK/home/.state" XDG_CACHE_HOME="$WORK/home/.cache" \
        XDG_DATA_HOME="$data" XDG_DATA_DIRS="$data" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" PROBE_PRESENT="$1" \
        timeout 120 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 \
            --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin-$1.log" 2>&1
    local plain
    plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs-$1.log")"
    grep -E 'qml: (PASS|FAIL|VIEW|PROBE)' <<< "$plain" | sed 's/^.*qml: //'
    grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|is not installed|is not defined' <<< "$plain" \
        | grep -E 'commandTree/|LauncherSearch|AppSearch' >&2 && return 1
    grep -q 'PROBE OK' <<< "$plain" || {
        grep -vE 'qmlscanner|^\s*$' <<< "$plain" | tail -30 >&2
        tail -10 "$WORK/kwin-$1.log" >&2
        return 1
    }
}

echo "--- LocalSend installed ---"
run_probe 1 || fail "the search does not find LocalSend when it is installed"
for _ in {1..20}; do [[ -s "$WORK/launched" ]] && break; sleep 0.1; done
launched="$(cat "$WORK/launched" 2> /dev/null)"
[[ $launched == *"--id localsend "*"-- localsend"* ]] || fail "Enter on the row did not launch LocalSend (koompi-launch got: '$launched')"
echo "ok   the row launches LocalSend through koompi-launch: $launched"

echo "--- LocalSend not installed ---"
rm -f "$WORK/launched"
run_probe 0 || fail "the search shows LocalSend when it is not installed"

echo "ok   localsend: packaged as localsend-bin; send, share, phone and airdrop find it when installed and nothing when not"
