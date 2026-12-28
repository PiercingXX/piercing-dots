local host = require("hyprland/host")

-- Monitors (machine-specific ones live in hyprland/hosts/)
hl.monitor({ output = "eDP-1", mode = "highres", position = "auto", scale = 1 })
host.run("monitors")


-- Devices
host.run("devices")

-- Core config. Look: PiercingXX AMOLED Night (white focus, 4 px corners, no shadows)
hl.config({
    input = {
        kb_layout = "us",
        kb_variant = "colemak",
        kb_options = "caps:backspace",
        numlock_by_default = true,
        kb_rules = "",
        special_fallthrough = true,
        follow_mouse = 1,
        sensitivity = 0,
        touchpad = {
            natural_scroll = true,
            disable_while_typing = true,
            clickfinger_behavior = true,
            scroll_factor = 0.5,
        },
    },

    general = {
        gaps_in = 8,
        gaps_out = 12,
        border_size = 2,
        col = {
            active_border = "rgba(ffffffff)",
            inactive_border = "rgba(ffffff66)",
        },
        resize_on_border = true,
        allow_tearing = true,
        layout = "dwindle",
    },

    decoration = {
        rounding = 4,
        dim_special = 0.0,
        active_opacity = 1.0,
        inactive_opacity = 0.8,
        blur = {
            enabled = true,
            size = 6,
            passes = 3,
            new_optimizations = true,
            xray = true,
            ignore_opacity = true,
        },
        shadow = {
            enabled = false,
        },
    },

    animations = {
        enabled = true,
    },

    master = {
        allow_small_split = true,
        new_on_top = true,
        orientation = "right",
    },

    dwindle = {
        preserve_split = true,
        smart_split = true,
        smart_resizing = false,
        force_split = 0,
    },

    misc = {
        vrr = 0,
        animate_manual_resizes = false,
        animate_mouse_windowdragging = false,
        enable_swallow = true,
        swallow_regex = "(foot|kitty|allacritty|Alacritty)",
        disable_hyprland_logo = true,
        force_default_wallpaper = 0,
        on_focus_under_fullscreen = 2,
        allow_session_lock_restore = true,
        initial_workspace_tracking = false,
    },
})

-- Motion (brand "Still"): windows and workspaces change at once; only overlays
-- (notifications, menus) fade, 100 ms, linear. speed is in tenths of a second.
hl.curve("linear", { type = "bezier", points = { { 0.0, 0.0 }, { 1.0, 1.0 } } })
hl.animation({ leaf = "global", enabled = false })
hl.animation({ leaf = "layers", enabled = true, speed = 1, bezier = "linear", style = "fade" })
hl.animation({ leaf = "fadeLayers", enabled = true, speed = 1, bezier = "linear" })
