-- The two LG monitors and the workspaces pinned to them.
return {
    monitors = function()
        hl.monitor({ output = "desc:LG Electronics LG ULTRAWIDE", mode = "3840x1600@144", position = "2560x1280", scale = 1 })
        hl.monitor({ output = "desc:LG Electronics LG SDQHD", mode = "2560x2880@60", position = "0x0", scale = 1 })
    end,

    workspaces = function()
        hl.workspace_rule({ workspace = "1", monitor = "desc:LG Electronics LG ULTRAWIDE" })
        hl.workspace_rule({ workspace = "2", monitor = "desc:LG Electronics LG ULTRAWIDE" })
        hl.workspace_rule({ workspace = "3", monitor = "desc:LG Electronics LG ULTRAWIDE" })
        hl.workspace_rule({ workspace = "4", monitor = "desc:LG Electronics LG SDQHD" })
        hl.workspace_rule({ workspace = "5", monitor = "desc:LG Electronics LG SDQHD" })
    end,
}
