-- This file sources other files in `hyprland` and `custom` folders
-- You wanna add your stuff in files in `custom`

-- Internal stuff --
require("hyprland.lib")
require("hyprland.services")

-- Environment variables --
require("hyprland.env")
if is_file_exists(HOME .. "/.config/hypr/custom/env.lua") then
    require("custom.env")
end

-- Default configurations --
-- before any monitor rule, so it sees which displays a rule names
local display_scale = require("hyprland.display_scale")
require("hyprland.execs")
require("hyprland.general")
require("hyprland.groups")
require("hyprland.rules")
require("hyprland.rules_telegram")
require("hyprland.colors")
require("hyprland.keybinds")
-- Separate file: keybinds.lua is at its file-length allow-list row and may not grow.
require("hyprland.keybinds_shell_extra")
require("hyprland.keybinds_island")
require("hyprland.keybinds_groups")
require("hyprland.keybinds_ai")
require("hyprland.keybinds_bar")

-- Custom configurations --
if is_file_exists(HOME .. "/.config/hypr/custom/execs.lua") then
    require("custom.execs")
end
if is_file_exists(HOME .. "/.config/hypr/custom/general.lua") then
    require("custom.general")
end
if is_file_exists(HOME .. "/.config/hypr/custom/rules.lua") then
    require("custom.rules")
end
if is_file_exists(HOME .. "/.config/hypr/custom/keybinds.lua") then
    require("custom.keybinds")
end

-- nwg-displays support --
if is_file_exists(HOME .. "/.config/hypr/workspaces.lua") then
    require("workspaces")
end
if is_file_exists(HOME .. "/.config/hypr/monitors.lua") then
    require("monitors")
end

-- Shell overrides --
require("hyprland.shellOverrides.main")

-- A display no rule above names gets a scale for its size (hyprland/display_scale.lua)
display_scale.apply_all()
