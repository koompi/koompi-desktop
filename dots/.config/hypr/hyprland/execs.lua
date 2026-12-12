-- Menus for Chrome and Electron apps in the bar: they look for the appmenu protocol once, at
-- their start, so the plugin loads with the config, before anything autostarts. Each build
-- notes the Hyprland it was made for; one made for another is skipped, and the next
-- ./setup update (or the package's pacman hook) builds it again.
for _, dir in ipairs({ HOME .. "/.local/lib/koompi/hyprland", "/usr/lib/koompi/hyprland" }) do
    local stamp = io.open(dir .. "/koompi-appmenu.hyprland", "r")
    local built_for = stamp and stamp:read("l")
    if stamp then stamp:close() end
    if built_for and hl.version and built_for == hl.version() and is_file_exists(dir .. "/koompi-appmenu.so") then
        hl.plugin.load(dir .. "/koompi-appmenu.so")
        break
    end
end

-- put former exec-once commands inside the func and former exec commands outside
hl.on("hyprland.start", function ()

    -- Bar, wallpaper; the script puts an alert on screen if the shell cannot start
    hl.exec_cmd("$HOME/.config/hypr/hyprland/scripts/start_shell.sh")
    hl.exec_cmd("$HOME/.config/hypr/custom/scripts/__restore_video_wallpaper.sh")
    -- Swipe progress for the shell's wallpaper. Hyprland version-locks plugins,
    -- so after a Hyprland update this simply does not load until it is rebuilt
    -- and the wallpaper goes back to sliding only once the swipe commits.
    hl.exec_cmd("sh -c 'test -f /usr/lib/koompi/hyprland/koompi-swipe-progress.so && hyprctl plugin load /usr/lib/koompi/hyprland/koompi-swipe-progress.so'")

    -- Core components (authentication, lock screen, notification daemon)
    -- gnome-keyring is started by PAM at login and by its systemd user socket,
    -- so starting it a third time here only duplicated work.
    -- hypridle is the packaged user unit (WantedBy=graphical-session.target),
    -- pulled in when hyprland-session.target starts below: its log lands in
    -- the journal, it restarts on crash, and a reload cannot start a second one.
    hl.exec_cmd("dbus-update-activation-environment --all")

    -- Clipboard: history
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")

    -- import the env first (portals, unit conditions); the target pulls in graphical-session and the login items
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE && systemctl --user start hyprland-session.target")

    -- Cursor
    hl.exec_cmd("hyprctl setcursor Adwaita 24")
end)
