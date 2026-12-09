-- MONITOR CONFIG
hl.monitor({
    output = "",
    mode = "preferred", -- not highrr (refresh outranks size: 1024x768@75 over 1920x1080@74.97) or highres (largest mode, native or not)
    position = "auto",
    scale = "auto" -- for now: a display no rule names gets one for its size at the end of the config (display_scale.lua)
})

hl.gesture({
    fingers = 3,
    direction = "swipe",
    action = "move"
})
hl.gesture({
    fingers = 3,
    direction = "pinch",
    action = "fullscreen"
})
hl.gesture({
    fingers = 4,
    direction = "horizontal",
    action = "workspace"
})
-- Up opens the overview and down closes it, like Launchpad's spread and close: repeating a
-- motion never undoes it. Both were toggles, so a second swipe up shut what the first opened.
hl.gesture({
    fingers = 4,
    direction = "up",
    action = function()
        hl.dispatch(hl.dsp.global("quickshell:overviewWorkspacesOpen"))
    end
})
hl.gesture({
    fingers = 4,
    direction = "down",
    action = function()
        hl.dispatch(hl.dsp.global("quickshell:overviewWorkspacesClose"))
    end
})
-- Direction names are inverted. Measured on 0.55.4: "pinchin" fires when the fingers
-- move APART, "pinchout" when they come together.
hl.gesture({
    fingers = 4,
    direction = "pinchin",
    action = function()
        hl.dispatch(hl.dsp.global("quickshell:launchpadOpen"))
    end
})
hl.gesture({
    fingers = 4,
    direction = "pinchout",
    action = function()
        hl.dispatch(hl.dsp.global("quickshell:launchpadClose"))
    end
})

hl.config({
    -- The 4-finger swipe walks the desks that exist on this screen (m+1/m-1),
    -- then one empty desk past the last, and stops there and at the first. With
    -- r+1 it ran on through empty desks forever. Keys and the bar's wheel walk
    -- the same way through desk_walk in lib/init.lua.
    gestures = {
        workspace_swipe_use_r = false,
        workspace_swipe_create_new = true,
        -- Gearing: px of finger travel that equals one full workspace. The 300
        -- default throws the whole screen across on a small movement, which at
        -- 60Hz lands as a few huge per-frame jumps. 450 tracks the finger at
        -- roughly two thirds the speed for the same motion.
        workspace_swipe_distance = 450,
        -- Commit threshold, as a fraction of the above. Kept at an equivalent
        -- absolute travel to the old 0.5-of-300 rather than scaling with the
        -- longer distance, so a deliberate drag does not have to go further
        -- than it used to.
        workspace_swipe_cancel_ratio = 0.4,
        -- Speed that forces the switch regardless of the ratio. At the 30
        -- default a quick flick lands short and snaps back, which is the
        -- roughest thing the gesture does. 5 lets flicks commit.
        workspace_swipe_min_speed_to_force = 5,
        -- Keep swiping across several workspaces without lifting.
        workspace_swipe_forever = true
    },
    general = {
        -- Gaps and border
        gaps_in = 4,
        gaps_out = 5,
        gaps_workspaces = 50,

        border_size = 1,

        col = {
            active_border = "rgba(0DB7D455)",
            inactive_border = "rgba(31313600)"
        },
        resize_on_border = true,

        no_focus_fallback = true,
        allow_tearing = true, -- This just allows the `immediate` window rule to work
        snap = {
            enabled = true,
            window_gap = 4,
            monitor_gap = 5,
            respect_gaps = true
        }
    },
    decoration = {
        -- 2 = circle, higher = squircle, 4 = very obvious squircle
        -- Fuck clearly visible squircles. 100% Apple brainrot.
        rounding_power = 2.5,
        rounding = 18,

        blur = {
            enabled = true,
            xray = true,
            special = false,
            new_optimizations = true,
            size = 10,
            passes = 3,
            brightness = 1,
            noise = 0.05,
            contrast = 0.89,
            vibrancy = 0.5,
            vibrancy_darkness = 0.5,
            popups = false,
            popups_ignorealpha = 0.6,
            input_methods = true,
            input_methods_ignorealpha = 0.8
        },
        shadow = {
            enabled = true,
            range = 20,
            offset = {0, 2},
            render_power = 4,
            color = "rgba(00000020)"

        },
        -- Dim. Which window has the keyboard is told entirely by the unfocused
        -- side, so a single focused window gains nothing: it is never the one
        -- being dimmed. 0.05 was too slight to separate three tiled windows at
        -- a glance; this is the knob to turn if it still is.
        dim_inactive = true,
        dim_strength = 0.15,
        dim_special = 0.2
    },
    animations = {
        enabled = true
    },
    dwindle = {
        preserve_split = true,
        smart_split = false,
        smart_resizing = false
        -- precise_mouse_move = true,
    },
})
-- Curves
hl.curve("emphasizedDecel", {
    type = "bezier",
    points = {{0.05, 0.7}, {0.1, 1}}
})
hl.curve("emphasizedAccel", {
    type = "bezier",
    points = {{0.3, 0}, {0.8, 0.15}}
})
hl.curve("standardDecel", {
    type = "bezier",
    points = {{0, 0}, {0, 1}}
})
hl.curve("menu_decel", {
    type = "bezier",
    points = {{0.1, 1}, {0, 1}}
})
hl.curve("menu_accel", {
    type = "bezier",
    points = {{0.52, 0.03}, {0.72, 0.08}}
})
hl.curve("stall", {
    type = "bezier",
    points = {{1, -0.1}, {0.7, 0.85}}
})
-- peaks at 243px a frame at 60Hz on 1920 (easeOutExpo: 554px, strobes); mild start, a flat one stalls a swipe release
hl.curve("workspaceSlide", {
    type = "bezier",
    points = {{0.25, 0.1}, {0.25, 1}}
})

-- speed is in tenths of a second, and tests/test_motion_hypr.sh holds each leaf's budget.
-- global goes first: leaves not named here (fadeDim, fadeSwitch, popups) inherit it.
-- workspacesIn/Out stay inherited: overriding one desyncs a slide and opens a gap.
for _, leaf in ipairs({
    -- name, speed, curve, style
    { "global", 2, "default" },
    { "windowsIn", 2, "emphasizedDecel", "popin 80%" },
    { "windowsOut", 1.5, "emphasizedDecel", "popin 90%" },
    { "windowsMove", 2, "emphasizedDecel", "slide" },
    { "fadeIn", 2, "emphasizedDecel" },
    { "fadeOut", 1.5, "emphasizedDecel" },
    { "border", 2, "emphasizedDecel" },
    { "layersIn", 2, "emphasizedDecel", "popin 93%" },
    { "layersOut", 1.5, "menu_accel", "popin 94%" },
    { "fadeLayersIn", 0.5, "menu_decel" },
    { "fadeLayersOut", 1.5, "stall" },
    { "workspaces", 3, "workspaceSlide", "slide" },
    { "specialWorkspaceIn", 2, "emphasizedDecel", "slidevert" },
    { "specialWorkspaceOut", 1.2, "emphasizedAccel", "slidevert" },
    { "zoomFactor", 2, "standardDecel" },
}) do
    hl.animation({ leaf = leaf[1], enabled = true, speed = leaf[2], bezier = leaf[3], style = leaf[4] })
end

-- read from drm, not a hard "eDP-1": a desktop with a touchscreen has no eDP,
-- and a bound name that matches nothing logs an error at every reload
local function internal_panel()
    local drm = io.popen("ls /sys/class/drm 2>/dev/null")
    if not drm then return nil end
    local panel
    for entry in drm:lines() do
        panel = panel or entry:match("^card%d+%-(eDP%-%d+)$")
    end
    drm:close()
    return panel
end

hl.config({
    input = {
        kb_layout = "us,kh",
        numlock_by_default = true,
        repeat_delay = 250,
        repeat_rate = 35,

        follow_mouse = 1,
        off_window_axis_events = 2,

        touchpad = {
            natural_scroll = true,
            disable_while_typing = true,
            clickfinger_behavior = true,
            scroll_factor = 0.7
        },

        -- Bind the touchscreen digitizer to the internal panel. Without this the
        -- [[Auto]] mapping spreads the touch surface across the whole layout span,
        -- and with the panel at layout pos (1920,1080) every touch lands offset.
        touchdevice = {
            output = internal_panel()
        }
    },

    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        vrr = 0,
        mouse_move_enables_dpms = true,
        key_press_enables_dpms = true,
        animate_manual_resizes = false,
        animate_mouse_windowdragging = false,
        enable_swallow = false,
        -- Only the terminals KOOMPI ships: wezterm, konsole, and kitty for the
        -- scratchpads. Unanchored, so "wezterm" already covers the real class
        -- org.wezfurlong.wezterm.
        swallow_regex = "(wezterm|kitty|konsole)",
        on_focus_under_fullscreen = 2,
        allow_session_lock_restore = true,
        session_lock_xray = true,
        initial_workspace_tracking = false,
        focus_on_activate = true,
        disable_xdg_env_checks = true
    },

    binds = {
        scroll_event_delay = 0,
        hide_special_on_workspace_change = true
    },

    cursor = {
        zoom_factor = 1,
        zoom_rigid = false,
        zoom_disable_aa = true,
        hotspot_padding = 1
    },

    xwayland = {
        force_zero_scaling = true
    },

    -- KOOMPI speaks for the desktop: no Hyprland donation window (it came back
    -- each month, last on 2026-12-03) and no Hyprland release notes after an update
    ecosystem = {
        no_update_news = true,
        no_donation_nag = true
    }
})
