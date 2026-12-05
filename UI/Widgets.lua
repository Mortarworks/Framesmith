-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/Widgets.lua
-- Our own controls: buttons, toggle rows, text fields, color swatches, the right-click menu, and
-- the tool panels (title bar to drag, close X, spot remembered).

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

ROW_H = 18
local BD = BackdropTemplateMixin and "BackdropTemplate" or nil
local menu

-- Pop-ups over our panels: Escape closes the top one first. Other keys pass through to the game.
function CloseOnEscape(frame)
  if not (frame and frame.EnableKeyboard and frame.SetPropagateKeyboardInput) then return end
  frame:EnableKeyboard(true)
  if not InCombatLockdown() then frame:SetPropagateKeyboardInput(true) end
  frame:HookScript("OnShow", function(self)
    if not InCombatLockdown() then self:SetPropagateKeyboardInput(true) end
  end)
  frame:SetScript("OnKeyDown", function(self, key)
    if InCombatLockdown() then return end
    if key == "ESCAPE" then
      self:SetPropagateKeyboardInput(false)
      self:Hide()
    else
      self:SetPropagateKeyboardInput(true)
    end
  end)
end

-- One of our windows: on the dialog layer, as its own block, raised when shown
function TopWindow(w, strata)
  w:SetFrameStrata(strata or "DIALOG")
  if w.SetToplevel then w:SetToplevel(true) end
  w:HookScript("OnShow", function(self) if self.Raise then self:Raise() end end)
end

function TipOn(frame, title, text, extra, anchor)
  frame:HookScript("OnEnter", function(self)
    if menu and menu:IsShown() then return end -- a menu is open: its own rows say enough
    GameTooltip:SetOwner(self, anchor or "ANCHOR_TOP")
    GameTooltip:AddLine(type(title) == "function" and title() or title)
    local t = type(text) == "function" and text() or text
    if t and t ~= "" then GameTooltip:AddLine(t, 1, 1, 1, true) end
    if extra then GameTooltip:AddLine(type(extra) == "function" and extra() or extra, 0.6, 0.6, 0.6, true) end
    GameTooltip:Show()
  end)
  frame:HookScript("OnLeave", GameTooltip_Hide)
end

function SmallButton(parent, text, width, onClick, tipTitle, tipText, height)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(width, height or 22)
  b:SetText(text)
  -- long text ends in "..." inside the button instead of running off its sides
  local fs = b.GetFontString and b:GetFontString()
  if fs then
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", 5, 0)
    fs:SetPoint("RIGHT", -5, 0)
    fs:SetWordWrap(false)
  end
  if onClick then b:SetScript("OnClick", function(...) Safely("button " .. text, onClick, ...) end) end
  if tipTitle then TipOn(b, tipTitle, tipText) end
  return b
end

-- A flat button (a colored edge, dark fill, lights up on hover): the newer windows use these
-- instead of the game's red panel buttons
function FlatButton(parent, text, width, color, onClick, tipTitle, tipText, height)
  color = color or { 0.6, 0.65, 0.75 }
  local b = CreateFrame("Button", nil, parent, BD)
  b:SetSize(width, height or 22)
  if b.SetBackdrop then
    b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    b:SetBackdropColor(color[1] * 0.18, color[2] * 0.18, color[3] * 0.18, 0.95)
    b:SetBackdropBorderColor(color[1], color[2], color[3], 0.9)
  end
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.text:SetPoint("LEFT", 4, 0)
  b.text:SetPoint("RIGHT", -4, 0)
  b.text:SetWordWrap(false)
  b.text:SetText(text)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetPoint("TOPLEFT", 1, -1)
  hl:SetPoint("BOTTOMRIGHT", -1, 1)
  hl:SetColorTexture(color[1], color[2], color[3], 0.3)
  function b:SetText(t) self.text:SetText(t) end
  function b:GetText() return self.text:GetText() end
  b:HookScript("OnEnable", function(self) self.text:SetAlpha(1) end)
  b:HookScript("OnDisable", function(self) self.text:SetAlpha(0.35) end)
  if onClick then b:SetScript("OnClick", function(...) Safely("button " .. tostring(text), onClick, ...) end) end
  if tipTitle then TipOn(b, tipTitle, tipText) end
  return b
end

-- A small box asking for a name (save a style, a piece): AskText(title, text, default, onOk)
local askBox
function AskText(title, text, default, onOk)
  if not askBox then
    local f = CreateFrame("Frame", "FramesmithAsk", UIParent, BD)
    f:SetSize(320, 118)
    f:SetPoint("CENTER", 0, 120)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true)
    f:EnableMouse(true)
    f.solid = true
    themed.panels[f] = true
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 14, -12)
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.text:SetPoint("TOPLEFT", 14, -32)
    f.text:SetPoint("RIGHT", -14, 0)
    f.text:SetJustifyH("LEFT")
    f.field = TextField(f, 290, nil)
    f.field:SetPoint("TOPLEFT", 18, -52)
    f.field:SetPoint("RIGHT", -14, 0)
    local function Ok()
      local v = f.field:GetText() or ""
      f:Hide()
      if f.onOk and v:gsub("%s", "") ~= "" then Safely("ask", f.onOk, v) end
    end
    f.field:HookScript("OnEnterPressed", Ok)
    f.field:HookScript("OnEscapePressed", function() f:Hide() end)
    f.ok = FlatButton(f, "Save", 70, { 0.3, 0.9, 0.4 }, Ok, nil, nil, 22)
    f.ok:SetPoint("BOTTOMRIGHT", -12, 10)
    f.cancel = FlatButton(f, CANCEL or "Cancel", 70, nil, function() f:Hide() end, nil, nil, 22)
    f.cancel:SetPoint("RIGHT", f.ok, "LEFT", -4, 0)
    askBox = f
  end
  local f = askBox
  f.title:SetText(title or "")
  f.text:SetText(text or "")
  f.onOk = onOk
  f.field:SetText(default or "")
  if SkinPanel then SkinPanel(f) end
  f:Show()
  f:Raise()
  f.field:SetFocus()
  f.field:HighlightText()
  return f
end

function IconButton(parent, size, texture, onClick, tipTitle, tipText)
  local b = CreateFrame("Button", nil, parent, BD)
  b:SetSize(size, size)
  if b.SetBackdrop then
    b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
  end
  themed.tabs[b] = function() return b.active end
  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetPoint("TOPLEFT", 3, -3)
  icon:SetPoint("BOTTOMRIGHT", -3, 3)
  icon:SetTexture(texture)
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.icon = icon
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(icon)
  hl:SetColorTexture(1, 1, 1, 0.15)
  if onClick then b:SetScript("OnClick", function(...) Safely("icon button", onClick, ...) end) end
  if tipTitle then TipOn(b, tipTitle, tipText) end
  return b
end

-- A small gold heading with a line under it
function Heading(parent, text, width)
  local h = CreateFrame("Frame", nil, parent)
  h:SetSize(width or 200, 16)
  h.fs = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  h.fs:SetPoint("LEFT", 0, 0)
  h.fs:SetText(text)
  h.line = h:CreateTexture(nil, "ARTWORK")
  h.line:SetHeight(1)
  h.line:SetPoint("LEFT", h.fs, "RIGHT", 6, 0)
  h.line:SetPoint("RIGHT", 0, 0)
  themed.sections[#themed.sections + 1] = { fs = h.fs, line = h.line }
  return h
end

---A "Label ...... on" row; click to flip. get/set default to Settings()[key].
function ToggleRow(parent, key, label, tip, onChange, width)
  local row = CreateFrame("Button", nil, parent)
  row:SetSize(width or 200, ROW_H)
  local stripe = row:CreateTexture(nil, "BACKGROUND")
  stripe:SetAllPoints()
  themed.stripes[stripe] = true
  local hl = row:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 1, 1, 0.08)
  row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  row.label:SetPoint("LEFT", 6, 0)
  row.label:SetText(label)
  row.value = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.value:SetPoint("RIGHT", -6, 0)
  row.value:SetJustifyH("RIGHT")
  function row:Get() if self.get then return self.get() end return Settings()[key] end
  function row:Refresh() self.value:SetText(self:Get() and "|cff40ff40on|r" or "|cff808080off|r") end
  row:SetScript("OnClick", function(self)
    Safely("toggle " .. label, function()
      if self.set then self.set(not self:Get()) else Settings()[key] = not Settings()[key] end
      if onChange then onChange(self:Get()) end
      self:Refresh()
    end)
  end)
  if tip then TipOn(row, label, tip, function() return "Click to turn " .. (row:Get() and "off" or "on") end) end
  row:Refresh()
  return row
end

---A one-line text box; onCommit(text) on Enter or when you click away.
function TextField(parent, width, onCommit, numeric)
  local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  e:SetSize(width, 20)
  e:SetAutoFocus(false)
  e:SetFontObject("GameFontHighlightSmall")
  local function Commit(self)
    if self.fsSetting then return end
    if onCommit and self.fsDirty then
      self.fsDirty = nil
      Safely("field", onCommit, self:GetText() or "")
    end
  end
  e:SetScript("OnTextChanged", function(self, user) if user then self.fsDirty = true end end)
  e:SetScript("OnEnterPressed", function(self) Commit(self); self:ClearFocus() end)
  e:SetScript("OnEditFocusLost", Commit)
  e:SetScript("OnEscapePressed", function(self) self.fsDirty = nil; self:ClearFocus(); if self.fsRevert then self.fsRevert() end end)
  ---Show a value without it counting as typed
  function e:Set(text)
    self.fsSetting = true
    self:SetText(text == nil and "" or tostring(text))
    self.fsSetting = nil
    self.fsDirty = nil
  end
  return e
end

---A color square: click picks, right-click clears (when clearable).
function Swatch(parent, size, onClick, onClear)
  local s = CreateFrame("Button", nil, parent, BD)
  s:SetSize(size, size)
  if s.SetBackdrop then
    s:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    s:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
  end
  s.tex = s:CreateTexture(nil, "ARTWORK")
  s.tex:SetPoint("TOPLEFT", 2, -2)
  s.tex:SetPoint("BOTTOMRIGHT", -2, 2)
  local hl = s:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 1, 1, 0.25)
  s:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  s:SetScript("OnClick", function(self, mouse)
    if mouse == "RightButton" then if onClear then Safely("swatch", onClear) end
    elseif onClick then Safely("swatch", onClick) end
  end)
  function s:SetColor(c)
    if type(c) == "table" and c[1] then self.tex:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
    else self.tex:SetColorTexture(0, 0, 0, 0) end
  end
  return s
end

------------------------------------------------------------------------
-- The right-click menu (also used for dropdown choices)
-- items: { text, func, disabled, checked, title (a heading), tip }
------------------------------------------------------------------------
local function BuildMenu()
  local m = CreateFrame("Frame", "FramesmithMenu", UIParent, BD)
  -- the top layer (our panels are one below), so it never ends up behind a window
  m:SetFrameStrata("TOOLTIP")
  m:SetFrameLevel(200)
  if m.SetToplevel then m:SetToplevel(true) end
  -- a click anywhere else closes it
  pcall(m.RegisterEvent, m, "GLOBAL_MOUSE_DOWN")
  m:SetScript("OnEvent", function(self, event)
    if event == "GLOBAL_MOUSE_DOWN" and self:IsShown() and not self:IsMouseOver() then
      C_Timer.After(0, function() if not self:IsMouseOver() then self:Hide() end end)
    end
  end)
  m:SetClampedToScreen(true)
  m:EnableMouse(true)
  m.solid = true
  themed.panels[m] = true
  SkinPanel(m)
  CloseOnEscape(m)
  m.rows = {}
  m:Hide()
  menu = m
  return m
end

function MenuFrame() return menu end

function ShowMenu(owner, items, x, y)
  local m = menu or BuildMenu()
  local width = 140
  for i, it in ipairs(items) do
    local r = m.rows[i]
    if not r then
      r = CreateFrame("Button", nil, m)
      r:SetHeight(18)
      r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      r.text:SetPoint("LEFT", 18, 0)
      r.text:SetJustifyH("LEFT")
      r.check = r:CreateTexture(nil, "OVERLAY")
      r.check:SetSize(14, 14)
      r.check:SetPoint("LEFT", 2, 0)
      r.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
      local hl = r:CreateTexture(nil, "HIGHLIGHT")
      hl:SetAllPoints()
      hl:SetColorTexture(1, 0.82, 0, 0.18)
      r.hl = hl
      m.rows[i] = r
    end
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 18)
    r:SetPoint("TOPRIGHT", -6, -6 - (i - 1) * 18)
    r.text:SetText(it.text or "")
    r.check:SetShown(it.checked and true or false)
    if it.title then
      r.text:SetTextColor(1, 0.82, 0)
      r:SetEnabled(false)
    elseif it.disabled then
      r.text:SetTextColor(0.5, 0.5, 0.5)
      r:SetEnabled(false)
    else
      r.text:SetTextColor(1, 1, 1)
      r:SetEnabled(true)
    end
    r:SetScript("OnClick", function()
      m:Hide()
      if it.func then Safely("menu " .. tostring(it.text), it.func) end
    end)
    r:SetScript("OnEnter", it.tip and function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(it.text)
      GameTooltip:AddLine(it.tip, 1, 1, 1, true)
      GameTooltip:Show()
    end or nil)
    r:SetScript("OnLeave", GameTooltip_Hide)
    r:Show()
    width = math.max(width, (r.text:GetStringWidth() or 0) + 40)
  end
  for i = #items + 1, #m.rows do m.rows[i]:Hide() end
  m:SetSize(math.min(width, 320), #items * 18 + 12)
  GameTooltip:Hide() -- the button's tooltip would sit on top of the menu
  m:ClearAllPoints()
  if x then
    m:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
  elseif owner then
    m:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
  else
    local cx, cy = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale() or 1
    if not scale or scale <= 0 then scale = 1 end
    m:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", cx / scale + 2, cy / scale - 2)
  end
  m:Show()
  m:Raise()
  return m
end

function HideMenu() if menu then menu:Hide() end end

------------------------------------------------------------------------
-- Tool panels: toolbar, palette, tree, inspector, projects...
------------------------------------------------------------------------
-- where each one starts (and goes back to with Reset windows)
DEFAULT_SPOTS = {
  toolbar = { "TOP", "TOP", 0, -6 },
  palette = { "TOPLEFT", "TOPLEFT", 16, -56 },
  -- (the spots below were set in game on a 1920x1080 screen)
  history = { "BOTTOMRIGHT", "BOTTOMRIGHT", -18, 98 },
  tree = { "BOTTOMLEFT", "BOTTOMLEFT", 16, 100 },
  inspector = { "TOPRIGHT", "TOPRIGHT", -18, -282 }, -- under the minimap and its coordinates
  projects = { "CENTER", "CENTER", 0, 40 },
  export = { "CENTER", "CENTER", 0, 0 },
  icons = { "CENTER", "CENTER", 120, 0 },
  settings = { "CENTER", "CENTER", 0, 0 },
  code = { "CENTER", "CENTER", 0, 20 },
  toc = { "CENTER", "CENTER", 0, 30 },
  logic = { "CENTER", "CENTER", 0, 0 },
}
panels = {}

local function SavePanel(f)
  if not (db and f.fsKey) then return end
  local point, _, relPoint, x, y = f:GetPoint(1)
  if point then db.windows[f.fsKey] = { point, relPoint, Round(x), Round(y), w = f.fsResizable and Round(f:GetWidth()) or nil, h = f.fsResizable and Round(f:GetHeight()) or nil } end
end

-- The Toolbox (top left) and Elements (bottom left) share the left side of the screen: their
-- starting heights are split from the screen's height so they never overlap, with a gap between.
local LEFT_TOP, LEFT_BOTTOM, LEFT_GAP = 56, 100, 10
function LeftColumnHeight(key)
  local screenH = UIParent:GetHeight() or 768
  local room = screenH - LEFT_TOP - LEFT_BOTTOM - LEFT_GAP
  local pal, tree = panels.palette, panels.tree
  local palMin, treeMin = pal and pal.fsMinH or 260, tree and tree.fsMinH or 180
  local palDef, treeDef = pal and pal.fsDefaultH or 600, tree and tree.fsDefaultH or 360
  local treeH = math.min(treeDef, math.max(treeMin, math.floor(room * 0.38)))
  local palH = math.min(palDef, math.max(palMin, room - treeH))
  if palH + treeH > room then treeH = math.max(treeMin, room - palH) end
  return key == "palette" and palH or treeH
end

function PlacePanel(f)
  local s = db and db.windows[f.fsKey] or nil
  local d = DEFAULT_SPOTS[f.fsKey] or { "CENTER", "CENTER", 0, 0 }
  f:ClearAllPoints()
  if s and s[1] then
    f:SetPoint(s[1], UIParent, s[2], s[3], s[4])
    -- never smaller than the panel needs (a size saved by an older version could be)
    if f.fsResizable and s.w and s.h then f:SetSize(math.max(s.w, f.fsMinW or 0), math.max(s.h, f.fsMinH or 0)) end
  else
    f:SetPoint(d[1], UIParent, d[2], d[3], d[4])
    if f.fsKey == "palette" or f.fsKey == "tree" then f:SetHeight(LeftColumnHeight(f.fsKey)) end
  end
end

function ResetPanels()
  if db then db.windows = {}; db.statusBarPos = nil end
  for _, f in pairs(panels) do
    if f.fsDefaultW then f:SetSize(f.fsDefaultW, f.fsDefaultH) end
    PlacePanel(f)
  end
  if RefreshStatusBar then Safely("status bar", RefreshStatusBar) end
end

---A themed panel. opts = { title, w, h, key, resizable, minW, minH, maxW, maxH, noClose, strata }
function Panel(name, opts)
  local f = CreateFrame("Frame", name, UIParent, BD)
  f:SetSize(opts.w, opts.h)
  f.fsKey, f.fsDefaultW, f.fsDefaultH = opts.key, opts.w, opts.h
  TopWindow(f, opts.strata or "DIALOG")
  f:EnableMouse(true)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePanel(self) end)
  themed.panels[f] = true
  themed.roots[f] = true
  SkinPanel(f)
  if opts.title then
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 10, -8)
    f.title:SetPoint("TOPRIGHT", opts.noClose and -10 or -28, -8)
    f.title:SetJustifyH("LEFT")
    f.title:SetWordWrap(false)
    f.title:SetText(opts.title)
  end
  if not opts.noClose then
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", 2, 2)
    f.close:SetScale(0.85)
  end
  if opts.resizable then
    f.fsResizable = true
    f.fsMinW, f.fsMinH = opts.minW or opts.w, opts.minH or 120
    f:SetResizable(true)
    if f.SetResizeBounds then f:SetResizeBounds(opts.minW or opts.w, opts.minH or 120, opts.maxW or 900, opts.maxH or 1000) end
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function()
      f:StopMovingOrSizing()
      SavePanel(f)
      if f.OnResized then Safely("resize", f.OnResized) end
    end)
    f.grip = grip
  end
  if opts.key then panels[opts.key] = f end
  -- the look applies to everything in it each time it opens (parts made later too)
  f:HookScript("OnShow", function(self)
    SkinPanel(self)
    Safely("theme controls", SkinControls, self, ThemePalette().square)
  end)
  PlacePanel(f)
  f:Hide()
  return f
end

-- A scrolling list area inside a panel: returns scroll frame and its content
function ScrollArea(parent)
  local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(10, 10)
  scroll:SetScrollChild(content)
  scroll:HookScript("OnSizeChanged", function(self, w) if w and w > 0 then content:SetWidth(w) end end)
  return scroll, content
end

ns.stamps = ns.stamps or {}
ns.stamps["UI/Widgets.lua"] = VERSION
