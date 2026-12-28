-- Hyprland Lua entry point
require("hyprland/env")
require("hyprland/general")
require("hyprland/execs")
require("hyprland/keybinds")
require("hyprland/rules")
require("hyprland/hypr-dynamic-cursor")
require("hyprland/bar-workspaces")
require("hyprland/bar-window")

-- Per-machine overrides (not shipped; e.g. a tablet's panel and lighter effects
-- in ~/.config/hypr/local.lua). A missing file is fine, a broken one still errors.
local ok, err = pcall(require, "local")
if not ok and not tostring(err):find("module 'local' not found", 1, true) then
    error(err)
end
