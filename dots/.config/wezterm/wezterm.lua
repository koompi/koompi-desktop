local wezterm = require 'wezterm'
local config = wezterm.config_builder()

-- the fixed palette, green on black by default whatever the system appearance;
-- 'light' is dark green on the palette's light surface
local scheme = 'dark'

-- Touch is dropped here on purpose: wezterm's Wayland backend never calls
-- wl_seat.get_touch, and the X11 backend that did give pointer-emulated touch
-- put every keystroke through XWayland. Typing latency won over the touchscreen.

-- Kitty keyboard protocol is opt-in per application. zsh never asks for it, so
-- it kept getting the legacy ^[[3~ for Delete and behaved; TUIs that DO ask for
-- it (Claude Code) got the CSI-u encoding instead and fell through to backspace
-- handling, so Delete deleted leftwards. Off until a TUI actually needs it.
config.enable_kitty_keyboard = false
config.text_background_opacity = 1.0
config.window_decorations = 'NONE'

-- One text-size knob: `koompi-theme text-size` writes the point size to
-- ~/.config/koompi/text-size (16 px shell == 11.5 pt here). No file, an
-- unreadable one, or a non-number all mean the shipped 11.5.
local text_size_file = (os.getenv('XDG_CONFIG_HOME') or (os.getenv('HOME') .. '/.config')) .. '/koompi/text-size'
local function text_size()
  local ok, f = pcall(io.open, text_size_file, 'r')
  if not ok or not f then return 11.5 end
  local n = tonumber(f:read('*l'))
  f:close()
  return n or 11.5
end
config.font_size = text_size()
-- So a running wezterm reflows when the knob moves, not only on restart.
if wezterm.add_to_config_reload_watch_list then
  wezterm.add_to_config_reload_watch_list(text_size_file)
end

local schemes = {
  dark = {
    foreground = '#00ff66',
    background = '#0e0e0f',
    cursor_bg = '#00a859',
    cursor_fg = '#0e0e0f',
    cursor_border = '#00a859',
    selection_fg = '#d7ffd7',
    selection_bg = '#00733a',
    scrollbar_thumb = '#00733a',
    split = '#00733a',
    -- ansi black stays readable as text; some tools colour lockfiles black
    ansi = { '#5f8f6f', '#ff4d4d', '#00ff66', '#ffd75f', '#5fafff', '#ff5fff', '#5fffff', '#d7ffd7' },
    brights = { '#7fbf8f', '#ff6b6b', '#39ff88', '#ffe680', '#80c7ff', '#ff80ff', '#80ffff', '#e6ffea' },
    tab_bar = {
      background = '#0e0e0f',
      active_tab = { bg_color = '#00733a', fg_color = '#d7ffd7', intensity = 'Bold' },
      inactive_tab = { bg_color = '#0e0e0f', fg_color = '#00a859' },
      inactive_tab_hover = { bg_color = '#1b1c1d', fg_color = '#00ff66' },
      new_tab = { bg_color = '#0e0e0f', fg_color = '#00a859' },
      new_tab_hover = { bg_color = '#1b1c1d', fg_color = '#00ff66' },
    },
  },
  light = {
    foreground = '#00733a',
    background = '#f9f9fa',
    cursor_bg = '#00a859',
    cursor_fg = '#0e0e0f',
    cursor_border = '#00a859',
    selection_fg = '#d7ffd7',
    selection_bg = '#00733a',
    scrollbar_thumb = '#00a859',
    split = '#00a859',
    ansi = { '#1b2b20', '#ba1a1a', '#00733a', '#8a5a00', '#1a5fb4', '#a1309b', '#00727a', '#3f6b4f' },
    brights = { '#4a5c50', '#d12a2a', '#007d3d', '#946200', '#2766c8', '#b03aa9', '#007b85', '#1f4a2e' },
    tab_bar = {
      background = '#eceef1',
      active_tab = { bg_color = '#00733a', fg_color = '#d7ffd7', intensity = 'Bold' },
      inactive_tab = { bg_color = '#eceef1', fg_color = '#00733a' },
      inactive_tab_hover = { bg_color = '#e1e3e5', fg_color = '#00733a' },
      new_tab = { bg_color = '#eceef1', fg_color = '#00733a' },
      new_tab_hover = { bg_color = '#e1e3e5', fg_color = '#00733a' },
    },
  },
}
config.colors = schemes[scheme]
-- a see-through light surface over a dark wallpaper loses its contrast
config.window_background_opacity = scheme == 'light' and 1.0 or 0.80

return config
