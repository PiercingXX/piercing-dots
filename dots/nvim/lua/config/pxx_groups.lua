-- What the brand kit's colorscheme leaves out: treesitter, LSP and the plugins
-- used in this config. Applied after any piercingxx-* colorscheme loads, with
-- links to the kit's own groups wherever one fits.
-- Hierarchy comes from brightness; hue only for diagnostics and diffs.
local M = {}

local c = {
  ground = "#000000", panel = "#131316", well = "#18181B", hover = "#0F0F0F",
  shade = "#404040", edge = "#666666", muted = "#808080", strong = "#CCCCCC",
  text = "#E6E6E6", signal = "#FFFFFF",
  success = "#61FFCA", info = "#7AA2FF", warn = "#FDBA74", error = "#FF6767",
}

local groups = {
  -- Editor
  NormalNC = { link = "Normal" },
  FloatTitle = { fg = c.text, bg = c.panel },
  EndOfBuffer = { fg = c.ground },
  FoldColumn = { fg = c.shade },
  ModeMsg = { fg = c.text },
  MoreMsg = { fg = c.strong },
  Question = { fg = c.text },
  SpecialKey = { fg = c.shade },
  CurSearch = { link = "IncSearch" },
  Substitute = { link = "IncSearch" },
  QuickFixLine = { bg = c.well },
  PmenuKind = { fg = c.muted, bg = c.panel },
  PmenuKindSel = { link = "PmenuSel" },
  PmenuExtra = { fg = c.muted, bg = c.panel },
  PmenuExtraSel = { link = "PmenuSel" },
  PmenuMatch = { fg = c.signal, bg = c.panel, underline = true },
  PmenuMatchSel = { fg = c.ground, bg = c.signal, underline = true },
  WinBar = { fg = c.strong, bg = c.ground },
  WinBarNC = { fg = c.muted, bg = c.ground },
  SpellBad = { undercurl = true, sp = c.error },
  SpellCap = { undercurl = true, sp = c.warn },
  SpellLocal = { undercurl = true, sp = c.info },
  SpellRare = { undercurl = true, sp = c.muted },

  -- Treesitter (the rest follows Neovim's own links to the syntax groups)
  ["@variable"] = { fg = c.text },
  ["@variable.builtin"] = { fg = c.strong, italic = true },
  ["@variable.parameter"] = { fg = c.text, italic = true },
  ["@variable.member"] = { fg = c.strong },
  ["@property"] = { fg = c.strong },
  ["@constructor"] = { link = "Type" },
  ["@module"] = { link = "Type" },
  ["@tag.attribute"] = { fg = c.strong, italic = true },
  ["@comment.error"] = { fg = c.ground, bg = c.error },
  ["@comment.warning"] = { fg = c.ground, bg = c.warn },
  ["@comment.note"] = { fg = c.ground, bg = c.info },
  ["@markup.heading"] = { fg = c.signal, bold = true },
  ["@markup.quote"] = { link = "Comment" },
  ["@markup.link"] = { fg = c.text, underline = true },
  ["@markup.link.url"] = { fg = c.muted, underline = true },
  ["@markup.raw"] = { fg = c.strong },
  ["@markup.list"] = { fg = c.muted },

  -- LSP
  LspReferenceText = { bg = c.well },
  LspReferenceRead = { bg = c.well },
  LspReferenceWrite = { bg = c.well, underline = true },
  LspInlayHint = { fg = c.edge, italic = true },
  LspSignatureActiveParameter = { fg = c.signal, underline = true },
  LspCodeLens = { fg = c.edge },
  DiagnosticUnderlineError = { undercurl = true, sp = c.error },
  DiagnosticUnderlineWarn = { undercurl = true, sp = c.warn },
  DiagnosticUnderlineInfo = { undercurl = true, sp = c.info },
  DiagnosticUnderlineHint = { undercurl = true, sp = c.muted },
  DiagnosticUnderlineOk = { undercurl = true, sp = c.success },
  DiagnosticUnnecessary = { fg = c.edge },

  -- Telescope, fzf-lua
  TelescopeNormal = { link = "NormalFloat" },
  TelescopeBorder = { link = "FloatBorder" },
  TelescopeTitle = { link = "FloatTitle" },
  TelescopePromptPrefix = { fg = c.muted },
  TelescopeSelection = { link = "PmenuSel" },
  TelescopeSelectionCaret = { link = "PmenuSel" },
  TelescopeMatching = { underline = true },
  TelescopeMultiSelection = { fg = c.signal, underline = true },
  FzfLuaNormal = { link = "NormalFloat" },
  FzfLuaBorder = { link = "FloatBorder" },
  FzfLuaTitle = { link = "FloatTitle" },
  FzfLuaCursorLine = { link = "Visual" },

  -- blink.cmp
  BlinkCmpMenu = { link = "Pmenu" },
  BlinkCmpMenuBorder = { link = "FloatBorder" },
  BlinkCmpMenuSelection = { link = "PmenuSel" },
  BlinkCmpLabelMatch = { underline = true },
  BlinkCmpLabelDeprecated = { fg = c.muted, strikethrough = true },
  BlinkCmpLabelDetail = { fg = c.muted },
  BlinkCmpLabelDescription = { fg = c.muted },
  BlinkCmpKind = { fg = c.muted },
  BlinkCmpSource = { fg = c.muted },
  BlinkCmpGhostText = { fg = c.shade, italic = true },
  BlinkCmpDoc = { link = "NormalFloat" },
  BlinkCmpDocBorder = { link = "FloatBorder" },
  BlinkCmpSignatureHelp = { link = "NormalFloat" },
  BlinkCmpSignatureHelpBorder = { link = "FloatBorder" },

  -- which-key
  WhichKey = { fg = c.signal },
  WhichKeyGroup = { fg = c.strong },
  WhichKeyDesc = { fg = c.text },
  WhichKeySeparator = { fg = c.shade },
  WhichKeyNormal = { link = "NormalFloat" },
  WhichKeyBorder = { link = "FloatBorder" },
  WhichKeyValue = { fg = c.muted },

  -- flash
  FlashBackdrop = { fg = c.shade },
  FlashLabel = { fg = c.ground, bg = c.signal },
  FlashMatch = { fg = c.signal, bg = c.well },
  FlashCurrent = { fg = c.signal, bg = c.well, underline = true },

  -- fidget, alpha, mini.surround, visual-multi
  FidgetTitle = { fg = c.text },
  FidgetTask = { fg = c.muted },
  AlphaHeader = { fg = c.signal },
  AlphaButtons = { fg = c.text },
  AlphaShortcut = { fg = c.muted },
  AlphaFooter = { fg = c.muted },
  MiniSurround = { link = "IncSearch" },
  VM_Mono = { fg = c.ground, bg = c.strong },
  VM_Extend = { bg = c.shade },
  VM_Cursor = { fg = c.ground, bg = c.signal },
  VM_Insert = { fg = c.ground, bg = c.signal },
}

-- nvim-notify: the border and icon carry the level
for level, color in pairs({ ERROR = c.error, WARN = c.warn, INFO = c.edge, DEBUG = c.edge, TRACE = c.edge }) do
  groups["Notify" .. level .. "Border"] = { fg = color }
  groups["Notify" .. level .. "Icon"] = { fg = level == "INFO" and c.info or color }
  groups["Notify" .. level .. "Title"] = { fg = c.text }
end

function M.apply()
  for name, spec in pairs(groups) do
    vim.api.nvim_set_hl(0, name, spec)
  end
end

function M.setup()
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("PxxGroups", { clear = true }),
    pattern = "piercingxx-*",
    callback = M.apply,
  })
end

return M
