-- Rotated DSI-1 panel with the goodix touchscreen.
return {
    monitors = function()
        hl.monitor({ output = "DSI-1", mode = "highres", position = "auto", scale = 1, transform = 3 })
    end,

    devices = function()
        hl.device({
            name = "goodix-capacitive-touchscreen-1",
            output = "DSI-1",
            transform = 3,
        })
    end,
}
