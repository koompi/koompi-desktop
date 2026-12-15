#!/usr/bin/env bash
# The Wi-Fi list holds still while it is read. It was sorted by signal on every reading,
# so two neighbours a few percent apart traded places under the pointer, and a network
# whose stronger radio changed lost its row and the password being typed into it. Checked
# against the real Network.qml, fed by a stand-in koompi-shelld that speaks PROTOCOL.md.
# Each scenario is one whole `state`; the probe plays the user between them.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

for tool in kwin_wayland qs dbus-run-session; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed"; exit 0; }
done

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

WORK="$(mktemp -d)" || { echo "FAIL: mktemp -d failed" >&2; exit 1; }
trap '(( failed )) && echo "kept $WORK" >&2 || rm -rf "$WORK"' EXIT
mkdir -p "$WORK/shell" "$WORK/bin" "$WORK/run" "$WORK/home" "$WORK/xdg/config/koompi" "$WORK/xdg/state/quickshell/user" "$WORK/xdg/cache" "$WORK/xdg/data"
chmod 700 "$WORK/run"
for entry in "$SHELL_ROOT"/*; do
    [[ "$(basename -- "$entry")" == shell.qml ]] || ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
echo greeted > "$WORK/xdg/state/quickshell/user/first_run.txt"
echo '{"windows": {"workspaceHelp": false}}' > "$WORK/xdg/config/koompi/config.json"

# name|rows, a row being ssid:strength:radio, and a trailing * the joined one
cat > "$WORK/scenarios" <<'EOF'
first|Alpha:40:1 Bravo:80:1 Charlie:60:1
drift|Alpha:90:1 Bravo:50:1 Charlie:60:1
roam|Alpha:90:1 Bravo:50:1 Charlie:70:2
fresh|Alpha:90:1 Bravo:50:1 Charlie:70:2 Delta:95:1
gone|Alpha:90:1 Charlie:70:2 Delta:95:1
after|Alpha:90:1 Charlie:70:2 Delta:95:1
joined|Alpha:90:1* Charlie:70:2 Delta:95:1
EOF

cat > "$WORK/bin/koompi-shelld" <<SH
#!/usr/bin/env bash
echo '{"type":"hello","protocol":1}'
read -r _ # the subscribe; the shell asks for network once something reads it
while IFS='|' read -r name rows; do
    list=""
    for row in \$rows; do
        active=false; [[ \$row == *'*' ]] && active=true
        IFS=: read -r ssid strength radio <<< "\${row%'*'}"
        hex="\$(printf '%s' "\$ssid" | od -An -tx1 | tr -d ' \n')"
        list+="\${list:+,}"'{"path":"/ap/'\$ssid\$radio'","active":'\$active',"strength":'\$strength',"frequency":'\$((radio == 1 ? 2437 : 5180))',"ssid":"'\$ssid'","ssid_hex":"'\$hex'","hw_address":"00:11:22:33:44:0'\$radio'","security":{"label":"WPA2","wants_psk":true,"enterprise":false},"band_ghz":'\$((radio == 1 ? 2 : 5))'}'
    done
    printf '{"type":"state","service":"network","state":{"scenario":"%s","available":true,"connectivity":"none","ethernet":false,"connected":false,"network_name":"","network_strength":0,"captive_portal":false,"wifi":{"present":true,"enabled":true,"status":"disconnected","device_state":"disconnected","scanning":false,"connecting":false,"networks":[%s],"networks_by_ssid":[%s]}}}\n' \
        "\$name" "\$list" "\$list"
    sleep 0.7
done < "$WORK/scenarios"
cat > /dev/null # until the shell closes the pipe, so nothing outlives the test
SH
chmod +x "$WORK/bin/koompi-shelld"
# the real easyeffects aborts in a test session, and each abort toasts the live desktop
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
chmod +x "$WORK/bin/easyeffects"

cat > "$WORK/shell/shell.qml" <<'QML'
import QtQuick
import Quickshell
import qs.services

ShellRoot {
    id: probe

    // the service is built, and asks for its state, when something first reads it
    readonly property bool wifiEnabled: Network.wifiEnabled

    function row(ssid: string): var {
        return Network.wifiNetworks.find(n => n.ssid === ssid) ?? null;
    }
    function say(name: string): void {
        console.log("LIST " + name + " " + Network.friendlyWifiNetworks.map(n => n.ssid).join(",")
            + " asking=" + Network.wifiNetworks.filter(n => n.askingPassword).map(n => n.ssid + "@" + n.path).join(","));
    }

    Timer {
        id: settle
        interval: 350
        onTriggered: {
            const name = ShellServices.network?.scenario;
            if (!name)
                return;
            probe.say(name);
            // the user clicks Charlie and starts typing, and later gives up
            if (name === "drift")
                probe.row("Charlie").askingPassword = true;
            else if (name === "gone")
                probe.row("Charlie").askingPassword = false;
            else if (name === "joined") {
                // the list is opened again
                Network.rescanWifi();
                probe.say("reopened");
            }
        }
    }
    Connections {
        target: ShellServices
        function onNetworkChanged() {
            settle.restart();
        }
    }
}
QML

cat > "$WORK/inner.sh" <<SH
#!/usr/bin/env bash
unset HYPRLAND_INSTANCE_SIGNATURE
cd "$WORK/shell"
qs -p "$WORK/shell/shell.qml" > "$WORK/qs.log" 2>&1 &
for _ in \$(seq 1 120); do grep -q 'LIST reopened' "$WORK/qs.log" && break; sleep 0.25; done
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY \
    PATH="$WORK/bin:$PATH" HOME="$WORK/home" QT_NO_XDG_DESKTOP_PORTAL=1 KOOMPI_SHELLD="$WORK/bin/koompi-shelld" QT_QPA_PLATFORM=wayland \
    XDG_RUNTIME_DIR="$WORK/run" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$WORK/no-system-bus" XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" \
    XDG_CACHE_HOME="$WORK/xdg/cache" XDG_DATA_HOME="$WORK/xdg/data" \
    timeout 120 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual \
        --width 1280 --height 800 --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
# scenario|order|asking|what it shows
while IFS='|' read -r name order asking why; do
    line="$(grep -m1 "LIST $name " <<< "$out")"
    [[ -n "$line" ]] || { fail "$name: the shell never read this state"; continue; }
    [[ "$line" == *" $order asking=$asking" ]] \
        || fail "$name ($why): wanted $order asking=$asking, read ${line#*LIST "$name" }"
done <<'EOF'
first|Bravo,Charlie,Alpha||the first sight of the list is strongest first
drift|Bravo,Charlie,Alpha||a signal that moved does not move its row
roam|Bravo,Charlie,Alpha|Charlie@/ap/Charlie2|another radio of the same network is the same row, still asking, with the new handle
fresh|Bravo,Charlie,Alpha,Delta|Charlie@/ap/Charlie2|a network that turns up goes to the end, however strong
gone|Bravo,Charlie,Alpha,Delta|Charlie@/ap/Charlie2|no row leaves while a password is being typed
after|Charlie,Alpha,Delta||the row that went leaves once the typing is over
joined|Alpha,Charlie,Delta||the joined network leads
reopened|Alpha,Delta,Charlie||opening the list again is when it is put in order
EOF
grep -q 'TypeError\|ReferenceError' <<< "$out" && fail "the probe logged: $(grep -m1 'TypeError\|ReferenceError' <<< "$out")"
(( failed )) && exit 1
echo "ok   wifi list: rows keep their place through signal drift, roaming and new arrivals, and a password row keeps its state"
