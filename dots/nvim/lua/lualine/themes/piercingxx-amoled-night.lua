-- Lualine theme for colors/piercingxx-amoled-night.lua (picked up by theme = 'auto').
-- The mode is a white block with its name in it; only replace gets a color.
local function mode(color)
  return {
    a = { fg = "#000000", bg = color },
    b = { fg = "#E6E6E6", bg = "#18181B" },
    c = { fg = "#808080", bg = "#000000" },
  }
end

local idle = { fg = "#808080", bg = "#000000" }

return {
  normal = mode("#FFFFFF"),
  insert = mode("#FFFFFF"),
  visual = mode("#FFFFFF"),
  command = mode("#FFFFFF"),
  terminal = mode("#FFFFFF"),
  replace = mode("#FDBA74"),
  inactive = { a = idle, b = idle, c = idle },
}
