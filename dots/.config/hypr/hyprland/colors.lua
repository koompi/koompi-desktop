hl.config({
    general = {
        col = {
            active_border   = "rgba(45474977)",
            inactive_border = "rgba(1b1c1d33)",
        },
    },
    group = {
        col = {
            border_active          = "rgba(00a859CC)",
            border_inactive        = "rgba(45474977)",
            border_locked_active   = "rgba(c5c7c9CC)",
            border_locked_inactive = "rgba(45474977)",
        },
        groupbar = {
            col = {
                active          = "rgba(38393bFF)",
                inactive        = "rgba(292a2cFF)",
                locked_active   = "rgba(c5c7c9FF)",
                locked_inactive = "rgba(292a2cFF)",
            },
            text_color               = "rgba(e1e3e5FF)",
            text_color_inactive      = "rgba(e1e3e5FF)",
            text_color_locked_active = "rgba(2f3033FF)",
            text_color_locked_inactive = "rgba(e1e3e5FF)",
        },
    },
    misc = {
        background_color = "rgba(121318FF)",
    },
})

hl.window_rule({
    match        = { pin = 1 },
    border_color = "rgba(00a859AA) rgba(00a85977)",
})
