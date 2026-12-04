#!/usr/bin/env bash
# S01: the right panel keeps one of each (docs/design/sidebars-2026-12.md). Static. It checks:
#   - the old quick-toggle panels, sliders, dialogs, flat notification list and bar weather are gone, whole
#   - their config keys, Settings switches and install-time fix are gone
#   - every QML file left in sidebarRight/ and controlCenter/ is named by another file, a comment not counting
#   - the header shows no date; one Edit button (D3)
#   - the Wi-Fi and Bluetooth lists carry no second switch; the Display page has no Brightness slider (D4)
#   - no chord opens the notification history (D5)
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
SR="$SHELL_ROOT/modules/koompi/sidebarRight"
CC="$SHELL_ROOT/modules/koompi/controlCenter"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

for gone in quickToggles QuickSliders.qml ChargeLimitRow.qml nightLight volumeMixer wifiNetworks/WifiDialog.qml \
    bluetoothDevices/BluetoothDialog.qml notifications/NotificationList.qml notifications/NotificationStatusButton.qml; do
    [[ -e "$SR/$gone" ]] && fail "sidebarRight/$gone still exists"
done
[[ -e "$SHELL_ROOT/modules/koompi/bar/weather" ]] && fail "bar/weather still exists"
for kept in VolumeDialogContent.qml VolumeMixerEntry.qml; do
    [[ -f "$SHELL_ROOT/modules/koompi/overlay/volumeMixer/$kept" ]] || fail "overlay/volumeMixer/$kept is missing; the widget overlay's mixer draws it"
done
dead='AndroidQuickPanel|ClassicQuickPanel|AbstractQuickPanel|QuickSliders|quickSliders|androidStyle|classicStyle|WifiDialog|BluetoothDialog|NightLightDialog|VolumeDialog\b|ChargeLimitRow|NotificationStatusButton|NotificationList\b|WeatherBar|WeatherPopup|WeatherCard|WindowDialogSeparator|WindowDialogSectionHeader|migrate_quick_toggles|quick-toggles-v1'
hits="$(cd "$REPO_ROOT" && grep -rnE "$dead" dots sdata tests docs \
    | grep -vE 'modules[./]waffle[./]|docs/design/|docs/brainstorm/|tests/test_config_merge\.sh|tests/test_notification_center\.sh|tests/test_right_panel_one_of_each\.sh')"
[[ -z "$hits" ]] || fail "a removed name is still referenced:
$hits"
(( failed )) || echo "ok   the old panels, sliders, dialogs, flat list and bar weather are gone, and nothing names them"

grep -nE 'quickToggles|quickSliders' "$SHELL_ROOT/modules/common/Config.qml" "$SHELL_ROOT/modules/settings/interface/SidebarsSection.qml" \
    && fail "Config.qml or SidebarsSection.qml still names quickToggles or quickSliders"
grep -n 'migrate_quick_toggles' "$REPO_ROOT/sdata/install/files.sh" && fail "the installer still runs migrate_quick_toggles"
(( failed )) || echo "ok   no quickToggles or quickSliders config, no Sliders switches, no install-time toggle fix"

# every file's text with comments taken out, one "path<TAB>line" row per line
code="$(mktemp)"
trap 'rm -f "$code"' EXIT
find "$SHELL_ROOT" -path "$SHELL_ROOT/modules/common/widgets/shapes" -prune -o -type f \( -name '*.qml' -o -name '*.js' \) -print0 \
    | xargs -0 awk '
        /^[ \t]*(\/\/|\/\*|\*)/ { next }
        { line = $0; sub(/[ \t]\/\/.*/, "", line); print FILENAME "\t" line }' > "$code"
while IFS= read -r file; do
    type="$(basename -- "$file" .qml)"
    awk -F '\t' -v self="$file" -v word="(^|[^A-Za-z0-9_])$type([^A-Za-z0-9_]|\$)" \
        '$1 != self && $2 ~ word { found = 1; exit } END { exit !found }' "$code" \
        || fail "${file#"$SHELL_ROOT"/} is named by no other file; nothing loads it"
done < <(find "$SR" "$CC" -type f -name '*.qml' | sort)
(( failed )) || echo "ok   every QML file in sidebarRight/ and controlCenter/ is named by another file"

grep -n 'DateTime\.' "$SR/SidebarRightContent.qml" && fail "the panel's header still shows the date; the bar's clock has it (D3)"
edits="$(cat "$SR"/*.qml "$CC"/*.qml | grep -c 'objectName: "cc-edit"')"
(( edits == 1 )) || fail "expected one Edit button (cc-edit) in the panel, found $edits"
grep -q 'Translation.tr("Quick settings")' "$SR/SidebarRightContent.qml" || fail "the header has no Quick settings title"
(( failed )) || echo "ok   the header is the title, Edit and the three buttons, with no date (D3)"

grep -n 'CcSwitch' "$CC/CcWifiPage.qml" "$CC/CcBluetoothPage.qml" \
    && fail "a Wi-Fi or Bluetooth list has its own switch; the tile's disc is the switch (D4)"
# the page's sliders are CcScale, a slider in the panel's colours; WindowDialogSlider before it
sliders="$(grep -cE '(WindowDialogSlider|CcScale) \{' "$CC/CcDisplayPage.qml")"
(( sliders == 2 )) || fail "the Display page has $sliders sliders; warmth and gamma, without Brightness, make 2 (D4)"
for name in "Night Light warmth" "Gamma"; do
    grep -q "Translation.tr(\"$name\")" "$CC/CcDisplayPage.qml" || fail "the Display page has no $name slider (D4)"
done
grep -n 'Translation.tr("Brightness")' "$CC/CcDisplayPage.qml" && fail "the Display page still has a Brightness slider; the panel has one (D4)"
(( failed )) || echo "ok   no second Wi-Fi or Bluetooth switch, no second Brightness slider (D4)"

grep -rn 'showHistory' "$REPO_ROOT/dots/.config/hypr" "$SHELL_ROOT/services/Notifications.qml" \
    && fail "a chord or IPC function still opens the history; Super+N opens the panel (D5)"
(( failed )) || echo "ok   no notification-history chord or IPC function (D5)"

exit "$failed"
