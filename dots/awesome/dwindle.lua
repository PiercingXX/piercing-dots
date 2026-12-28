-- GitHub.com/PiercingXX
-- Hyprland's layout for awesome: every new window takes half of the last one.
-- Split i sits between window i and all windows after it.
local awful = require("awful")

local SHAPE = 4 / 3     -- width / height of a centered window
local ULTRAWIDE = 2     -- monitors at least this wide for their height

local dwindle = { name = "dwindle", centered = false }

-- Per workspace: how far each split is moved off the middle, which ones are
-- turned (Super+X), and what the last arrange made of them
local spaces = setmetatable({}, { __mode = "k" })
local function space(tag)
  spaces[tag] = spaces[tag] or { ratio = {}, turned = {}, across = {}, room = {} }
  return spaces[tag]
end

function dwindle.arrange(p)
  local n = #p.clients
  if n == 0 then return end
  local s = space(p.tag or awful.screen.focused().selected_tag)
  local x, y, w, h = p.workarea.x, p.workarea.y, p.workarea.width, p.workarea.height

  if n == 1 and dwindle.centered and p.geometry.width >= p.geometry.height * ULTRAWIDE then
    local width = math.min(w, math.floor(p.geometry.height * SHAPE))
    x, w = x + math.floor((w - width) / 2), width
  end
  for i = 1, n - 1 do
    local across = (w > h) ~= (s.turned[i] or false)
    local room = across and w or h
    local first = math.floor(room * (0.5 + (s.ratio[i] or 0)))
    s.across[i], s.room[i] = across, room
    if across then
      p.geometries[p.clients[i]] = { x = x, y = y, width = first, height = h }
      x, w = x + first, w - first
    else
      p.geometries[p.clients[i]] = { x = x, y = y, width = w, height = first }
      y, h = y + first, h - first
    end
  end
  p.geometries[p.clients[n]] = { x = x, y = y, width = w, height = h }
end

-- focused window, its place among the tiled ones, how many, and its workspace
local function current()
  local c = client.focus
  if not c or not c.screen.selected_tag then return end
  local clients = awful.client.tiled(c.screen)
  for i, other in ipairs(clients) do
    if other == c then return c, i, #clients, space(c.screen.selected_tag) end
  end
  return c
end

-- The edge moves the way the key points
function dwindle.resize(dir)
  local c, place, n, s = current()
  if not c or c.fullscreen then return end
  local across = dir == "left" or dir == "right"
  local px = (dir == "left" or dir == "up") and -100 or 100
  if not place then
    c:relative_move(0, 0, across and px or 0, across and 0 or px)
    return
  end
  for i = math.min(place, n - 1), 1, -1 do
    if s.across[i] == across then
      s.ratio[i] = math.max(-0.4, math.min(0.4, (s.ratio[i] or 0) + px / s.room[i]))
      awful.layout.arrange(c.screen)
      return
    end
  end
end

function dwindle.togglesplit()
  local c, place, n, s = current()
  if not place or n < 2 then return end
  local i = math.min(place, n - 1)
  s.turned[i] = not s.turned[i]
  awful.layout.arrange(c.screen)
end

function dwindle.togglecenter()
  dwindle.centered = not dwindle.centered
  for s in screen do awful.layout.arrange(s) end
end

return dwindle
