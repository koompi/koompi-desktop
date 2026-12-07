# shellcheck shell=bash
# the sync never deletes, and a stale copy would shadow kdeconnect's own service file; only KOOMPI's exact copy goes
file="${XDG_DATA_HOME:-$HOME/.local/share}/dbus-1/services/org.kde.kdeconnect.service"
shipped=1b8864d8bc76653d650836028a15d03a9a15600cf955e0811850aa1a95bd8106

[[ -f "$file" ]] || exit 0
if [[ "$(sha256sum < "$file" | cut -d' ' -f1)" == "$shipped" ]]; then
    rm -f -- "$file"
    echo "removed KOOMPI's old kdeconnectd override $file; the session already starts it on wayland"
else
    echo "left $file in place: it is not the copy KOOMPI shipped"
fi
exit 0
