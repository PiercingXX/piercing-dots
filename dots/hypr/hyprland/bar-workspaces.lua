-- Workspace numbers for the bar (Waybar's custom/workspaces).
-- Only the workspace with the focus, the one the mouse is on, is highlighted,
-- also with several monitors. Hyprland writes the line itself, so the bar does
-- not depend on Hyprland's control socket.
local dir = os.getenv("XDG_RUNTIME_DIR")
if not dir then return end
local file = dir .. "/pxx-workspaces.json"

local function write(focused)
    focused = focused or hl.get_active_workspace()
    if not focused then return end
    local list = {}
    for _, ws in ipairs(hl.get_workspaces()) do
        -- Skip special workspaces and the empty one Hyprland is about to drop
        if ws.id and ws.id > 0 and (ws.id == focused.id or ws.active or not ws.is_empty) then
            list[#list + 1] = ws
        end
    end
    if #list == 0 then return end
    table.sort(list, function(a, b) return a.id < b.id end)

    local parts = {}
    for _, ws in ipairs(list) do
        local style = "color='#CCCCCC'"
        if ws.id == focused.id then
            style = "background='#FFFFFF' color='#000000'"
        elseif ws.has_urgent then
            style = "color='#FDBA74'"
        end
        parts[#parts + 1] = "<span " .. style .. ">\194\160" .. ws.id .. "\194\160</span>"
    end

    -- A new file each time (rename), so the bar's "tail -F" always notices
    local out = io.open(file .. ".new", "w")
    if not out then return end
    out:write('{"text":"' .. table.concat(parts, " ") .. '"}\n')
    out:close()
    os.rename(file .. ".new", file)
end

-- No hl.timer in here: it crashes Hyprland 0.57 when a config event fires before
-- the compositor is fully up.
for _, event in ipairs({
    "hyprland.start", "config.reloaded", "workspace.active", "workspace.created",
    "workspace.removed", "workspace.move_to_monitor", "monitor.added",
    "monitor.removed", "window.open", "window.destroy", "window.move_to_workspace",
    "window.urgent",
}) do
    hl.on(event, function() pcall(write) end)
end

-- Sent just before the focus changes, so take the workspace from the new monitor
hl.on("monitor.focused", function(monitor)
    pcall(function() write(monitor.active_workspace) end)
end)
