-- Super+Alt+C: a window that is alone on an ultrawide sits in the middle, as wide
-- as a normal screen, instead of stretching across. A second window uses the
-- whole screen again. Other monitors stay as they are. Off again after a reload.
local shape = 4 / 3    -- width / height of the centered window
local ultrawide = 2    -- monitors at least this many times wider than high

local on = false
local rules = {}       -- monitor name -> its workspace rule

return function()
    on = not on
    for _, rule in pairs(rules) do rule:set_enabled(false) end
    rules = {}
    if not on then return end
    local gap = 12     -- gaps_out in general.lua
    for _, monitor in ipairs(hl.get_monitors()) do
        local width, height = monitor.width / monitor.scale, monitor.height / monitor.scale
        if monitor.transform % 2 == 1 then width, height = height, width end
        if width / height >= ultrawide then
            local side = math.floor((width - height * shape) / 2)
            rules[monitor.name] = hl.workspace_rule({
                workspace = "w[tv1]m[" .. monitor.name .. "]",
                gaps_out = { top = gap, bottom = gap, left = side, right = side },
            })
        end
    end
end
