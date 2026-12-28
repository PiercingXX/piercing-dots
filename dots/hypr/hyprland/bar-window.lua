-- Title of the focused window for the bar (Waybar's custom/window).
-- Written by Hyprland itself, like the workspace numbers in bar-workspaces.lua,
-- so the bar does not depend on Hyprland's control socket.
local dir = os.getenv("XDG_RUNTIME_DIR")
if not dir then return end
local file = dir .. "/pxx-window.json"
local last = nil

-- For Pango first, then for JSON. Control characters become spaces.
local function clean(title)
    return (title:gsub("%c", " ")
        :gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
        :gsub("\\", "\\\\"):gsub('"', '\\"'))
end

local function write(win)
    local title = win and (win.title ~= "" and win.title or win.class) or ""
    if title == last then return end

    -- A new file each time (rename), so the bar's "tail -F" always notices
    local out = io.open(file .. ".new", "w")
    if not out then return end
    out:write('{"text":"' .. clean(title) .. '"}\n')
    out:close()
    if os.rename(file .. ".new", file) then last = title end
end

local function update()
    pcall(function()
        -- No workspace: "Hyprland --verify-config", which must not blank the bar
        if hl.get_active_workspace() then write(hl.get_active_window()) end
    end)
end

for _, event in ipairs({
    "hyprland.start", "config.reloaded", "window.active", "window.title",
    "window.destroy", "workspace.active", "window.move_to_workspace",
}) do
    hl.on(event, update)
end
