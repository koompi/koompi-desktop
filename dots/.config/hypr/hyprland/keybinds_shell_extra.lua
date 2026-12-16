-- Shell chords that do not fit hyprland/keybinds.lua, which sits at its row in
-- tests/file-length-allow.txt (447 lines) and may not grow. hyprland.lua
-- requires this right after keybinds.lua, so hl.bind here is already the
-- wrapper that arms the Super-release interrupt.

-- Notifications (OMARCHY-AUDIT O12). Three of omarchy's five chords
-- (default/hypr/bindings/utilities.lua:24-28), unchanged: nothing in
-- keybinds.lua or custom/keybinds.lua binds Comma. Super+Ctrl+Comma for
-- silencing is `koompi toggle silent`, and Super+Shift+Alt+Comma for the
-- history would only open the right panel, which is Super+N. Everything runs
-- in the shell over IPC (services/Notifications.qml, target "notifications");
-- there is no fallback when the shell is down, because there is no notification
-- on screen to act on then either.
local notifications = "qs -c $qsConfig ipc --any-display call notifications"

hl.bind("SUPER + Comma", hl.dsp.exec_cmd(notifications .. " dismissOne"),
    { description = "Shell: Notifications - dismiss the one on screen" })
hl.bind("SUPER + SHIFT + Comma", hl.dsp.exec_cmd(notifications .. " dismissAll"),
    { description = "Shell: Notifications - dismiss it and any waiting" })
hl.bind("SUPER + ALT + Comma", hl.dsp.exec_cmd(notifications .. " invokeLast"),
    { description = "Shell: Notifications - open the one on screen (its default action)" })

-- One step of scale for the display in use, saved for that display at once
-- (koompi-displays-scale). Super+= and Super+- alone are the screen zoom.
hl.bind("CTRL + SUPER + Equal", hl.dsp.exec_cmd("koompi-displays scale up"),
    { description = "Screen: Display scale - larger" })
hl.bind("CTRL + SUPER + Minus", hl.dsp.exec_cmd("koompi-displays scale down"),
    { description = "Screen: Display scale - smaller" })
hl.bind("CTRL + SUPER + 0", hl.dsp.exec_cmd("koompi-displays scale reset"),
    { description = "Screen: Display scale - back to the recommended one" })

-- Wallpaper re-rolls from one source, without opening anything. A re-roll from
-- any source is Ctrl+Super+Alt+T in keybinds.lua.
hl.bind("SUPER + ALT + SHIFT + W", hl.dsp.global("quickshell:wallpaperRandomCambodia"),
    { description = "Shell: Random Cambodian art wallpaper (downloads)" })
hl.bind("CTRL + SUPER + ALT + W", hl.dsp.global("quickshell:wallpaperRandomAbstract"),
    { description = "Shell: New abstract wallpaper (drawn offline)" })

-- The dock along the bottom edge: the kept apps and the running ones in one row (modules/koompi/dock). Left and Right
-- walk it, Enter goes to the app, Escape puts it back.
hl.bind("SUPER + ALT + B", hl.dsp.global("quickshell:dockToggle"), { description = "Shell: Dock - your apps along the bottom" })
