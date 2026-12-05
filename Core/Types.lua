-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: Core/Types.lua
-- Every kind of element you can put in a design: its default size and properties, how it's drawn
-- on screen while you design (build + apply), what it does in test mode, and the Lua it exports.
--
-- A type: { key, label, icon, container, simple (in the Simple palette), w, h, props = { {key,
-- label, kind, default, choices, tip, advanced} }, build(parent) -> frame, apply(f, node),
-- content(f, child) -> where children go, contentRect(node, l, r, t, b), emit(ctx, node, v, parentExpr) }.
-- Prop kinds: text, number, bool, choice, color, texture, font, list (comma separated).

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

TYPES, TYPE_ORDER = {}, {}
local function Define(t)
  TYPES[t.key] = t
  TYPE_ORDER[#TYPE_ORDER + 1] = t.key
end

FONTS = { "GameFontNormal", "GameFontNormalSmall", "GameFontNormalLarge", "GameFontNormalHuge", "GameFontHighlight",
  "GameFontHighlightSmall", "GameFontHighlightLarge", "GameFontDisable", "GameFontDisableSmall", "GameFontRed",
  "GameFontGreen", "NumberFontNormal", "ChatFontNormal", "QuestFont", "SystemFont_Shadow_Huge1" }
STRATA = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }
POINTS = { "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }
BAR_TEXTURES = { "Interface\\TargetingFrame\\UI-StatusBar", "Interface\\Buttons\\WHITE8X8",
  "Interface\\RaidFrame\\Raid-Bar-Hp-Fill", "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar" }
WHITE = "Interface\\Buttons\\WHITE8X8"

BACKDROPS = {
  none = nil,
  flat = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 },
  tooltip = { bgFile = WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 } },
  dialog = { bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } },
}
BACKDROP_CHOICES = { "none", "flat", "tooltip", "dialog" }

local function Color(c, r, g, b, a)
  c = type(c) == "table" and c or {}
  return c[1] or r, c[2] or g, c[3] or b, c[4] or a or 1
end
ColorOf = Color

-- A comma list ("General, Options") as a table of trimmed words
function SplitList(s)
  local out = {}
  for part in (tostring(s or "") .. ","):gmatch("([^,]*),") do
    part = part:gsub("^%s+", ""):gsub("%s+$", "")
    if part ~= "" then out[#out + 1] = part end
  end
  return out
end

local function P(node, key)
  local v = node.props and node.props[key]
  if v == nil then
    local t = TYPES[node.type]
    for _, p in ipairs(t and t.props or {}) do if p.key == key then return CopyDeep(p.default) end end
  end
  return v
end
Prop = P

local function N(v) return ("%s"):format(Round(v * 100) / 100):gsub("%.0+$", "") end
local function RGBA(c) local r, g, b, a = Color(c, 1, 1, 1, 1) return N(r) .. ", " .. N(g) .. ", " .. N(b) .. ", " .. N(a) end

function ApplyBackdrop(f, style, bg, edge)
  if not f.SetBackdrop then return end
  local b = BACKDROPS[style or "none"]
  f:SetBackdrop(b)
  if b then
    f:SetBackdropColor(Color(bg, 0.06, 0.06, 0.08, 0.92))
    f:SetBackdropBorderColor(Color(edge, 0.5, 0.5, 0.55, 1))
  end
end

local function EmitBackdrop(ctx, v, style, bg, edge)
  local b = BACKDROPS[style or "none"]
  if not b then return end
  ctx:Line(v .. ":SetBackdrop(" .. Serialize(b) .. ")")
  ctx:Line(v .. ":SetBackdropColor(" .. RGBA({ Color(bg, 0.06, 0.06, 0.08, 0.92) }) .. ")")
  ctx:Line(v .. ":SetBackdropBorderColor(" .. RGBA({ Color(edge, 0.5, 0.5, 0.55, 1) }) .. ")")
end

-- Test mode only: a click says what it hit (setting testPrint)
function TestSay(text)
  if Settings().testPrint then Print("|cff40ff40[Test]|r " .. text) end
end

local function Tip(f, node)
  f:SetScript("OnEnter", function(self)
    local t = self.fsNode and P(self.fsNode, "tooltip")
    if TestMode() and t and t ~= "" then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(t, 1, 1, 1, 1, true)
      GameTooltip:Show()
    end
  end)
  f:SetScript("OnLeave", GameTooltip_Hide)
end

local function MovableScripts(f)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self)
    if TestMode() and self.fsNode and P(self.fsNode, "movable") then self:SetMovable(true); self:StartMoving() end
  end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
end

local function EmitMovable(ctx, v)
  ctx:Line(v .. ":EnableMouse(true)")
  ctx:Line(v .. ":SetMovable(true)")
  ctx:Line(v .. ":RegisterForDrag(\"LeftButton\")")
  ctx:Line(v .. ":SetScript(\"OnDragStart\", " .. v .. ".StartMoving)")
  ctx:Line(v .. ":SetScript(\"OnDragStop\", " .. v .. ".StopMovingOrSizing)")
end

local function EmitTooltip(ctx, v, node)
  local t = P(node, "tooltip")
  if not t or t == "" then return end
  ctx:Line(v .. ":SetScript(\"OnEnter\", function(self)")
  ctx:Line("  GameTooltip:SetOwner(self, \"ANCHOR_RIGHT\")")
  ctx:Line("  GameTooltip:SetText(" .. Quote(t) .. ", 1, 1, 1, 1, true)")
  ctx:Line("  GameTooltip:Show()")
  ctx:Line("end)")
  ctx:Line(v .. ":SetScript(\"OnLeave\", GameTooltip_Hide)")
end

local TOOLTIP_PROP = { key = "tooltip", label = "Tooltip", kind = "text", default = "", tip = "Shown when the mouse is over it (test mode and the exported code).", advanced = true }

------------------------------------------------------------------------
-- Frame: a panel that holds other elements
------------------------------------------------------------------------
Define({
  key = "Frame", label = "Frame", icon = "Interface\\Icons\\INV_Misc_Bag_10", container = true, simple = true, w = 240, h = 160,
  tip = "A panel. Drop other elements on it to put them inside.",
  props = {
    { key = "backdrop", label = "Background", kind = "choice", choices = BACKDROP_CHOICES, default = "tooltip", tip = "None, flat (1 px edge), tooltip edge or dialog box." },
    { key = "bg", label = "Fill color", kind = "color", default = { 0.06, 0.06, 0.08, 0.92 } },
    { key = "edge", label = "Edge color", kind = "color", default = { 0.5, 0.5, 0.55, 1 } },
    { key = "movable", label = "Drag to move", kind = "bool", default = false, tip = "Players can drag it around." },
    { key = "clip", label = "Clip children", kind = "bool", default = false, tip = "Hide the parts of children that stick out.", advanced = true },
  },
  build = function(parent)
    local f = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    MovableScripts(f)
    return f
  end,
  apply = function(f, node)
    ApplyBackdrop(f, P(node, "backdrop"), P(node, "bg"), P(node, "edge"))
    if f.SetClipsChildren then f:SetClipsChildren(P(node, "clip") and true or false) end
  end,
  emit = function(ctx, node, v, parent)
    local tpl = BACKDROPS[P(node, "backdrop")] and ", \"BackdropTemplate\"" or ""
    ctx:Line(("local %s = CreateFrame(\"Frame\", %s, %s%s)"):format(v, ctx:GlobalName(node), parent, tpl))
    EmitBackdrop(ctx, v, P(node, "backdrop"), P(node, "bg"), P(node, "edge"))
    if P(node, "movable") then EmitMovable(ctx, v) end
    if P(node, "clip") then ctx:Line(v .. ":SetClipsChildren(true)") end
  end,
})

------------------------------------------------------------------------
-- Window: the game's window frame with a title and a close button
------------------------------------------------------------------------
local WINDOW_TEMPLATES = { "BasicFrameTemplateWithInset", "PortraitFrameTemplate", "ButtonFrameTemplate" }
Define({
  key = "Window", label = "Window", icon = "Interface\\Icons\\INV_Misc_Note_01", container = true, simple = true, w = 320, h = 240,
  tip = "A game window: title bar and close button built in. Drop elements on it.",
  props = {
    { key = "title", label = "Title", kind = "text", default = "My Window" },
    { key = "template", label = "Look", kind = "choice", choices = WINDOW_TEMPLATES, default = "BasicFrameTemplateWithInset", tip = "Which of the game's window frames it uses." },
    { key = "movable", label = "Drag to move", kind = "bool", default = true },
    { key = "escape", label = "Escape closes it", kind = "bool", default = true, tip = "Needs a global name (Advanced): one is made from the element's name when exporting." },
  },
  build = function(parent)
    local f = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    -- drawn our own way while designing (the game's templates can't change after they're made)
    f.titleBar = f:CreateTexture(nil, "BORDER")
    f.titleBar:SetPoint("TOPLEFT", 3, -3)
    f.titleBar:SetPoint("TOPRIGHT", -3, -3)
    f.titleBar:SetHeight(20)
    f.titleText = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.titleText:SetPoint("TOP", 0, -6)
    f.closeX = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.closeX:SetPoint("TOPRIGHT", 2, 1)
    f.closeX:SetScript("OnClick", function(self)
      if TestMode() then TestSay("closed " .. tostring(f.fsNode and f.fsNode.name)); f:Hide() end
    end)
    MovableScripts(f)
    return f
  end,
  apply = function(f, node)
    ApplyBackdrop(f, "dialog", { 1, 1, 1, 1 }, { 1, 1, 1, 1 })
    f.titleBar:SetColorTexture(0.12, 0.1, 0.06, 0.95)
    f.titleText:SetText(P(node, "title") or "")
  end,
  emit = function(ctx, node, v, parent)
    ctx:Line(("local %s = CreateFrame(\"Frame\", %s, %s, %s)"):format(v, ctx:GlobalName(node, P(node, "escape")), parent, Quote(P(node, "template"))))
    local t = P(node, "template")
    if t == "BasicFrameTemplateWithInset" then
      ctx:Line(v .. ".TitleText:SetText(" .. Quote(P(node, "title")) .. ")")
    else
      ctx:Line(v .. ":SetTitle(" .. Quote(P(node, "title")) .. ")")
    end
    if P(node, "movable") then EmitMovable(ctx, v) end
    if P(node, "escape") then ctx:Line("tinsert(UISpecialFrames, " .. ctx:GlobalName(node, true) .. ")") end
  end,
})

------------------------------------------------------------------------
-- Button
------------------------------------------------------------------------
local BUTTON_STYLES = { "panel", "close", "icon", "plain" }
local BUTTON_ACTIONS = { "none", "say", "close window", "toggle next" }
Define({
  key = "Button", label = "Button", icon = "Interface\\Icons\\INV_Misc_PunchCards_Yellow", simple = true, w = 112, h = 24,
  tip = "A clickable button: the game's red button, a close X, an icon button or plain text.",
  props = {
    { key = "text", label = "Text", kind = "text", default = "Button" },
    { key = "style", label = "Style", kind = "choice", choices = BUTTON_STYLES, default = "panel", tip = "panel: the game's red button. close: the X. icon: a square icon. plain: just text." },
    { key = "icon", label = "Icon", kind = "texture", default = "Interface\\Icons\\INV_Misc_QuestionMark", tip = "For the icon style." },
    { key = "action", label = "On click", kind = "choice", choices = BUTTON_ACTIONS, default = "say", tip = "say: prints its text. close window: hides the window it's in. toggle next: shows/hides the element after it. Works in test mode and the exported code." },
    { key = "live", label = "Live text", kind = "text", default = "", tip = "Text that keeps itself up to date (twice a second, here, in test mode and in the export): {player.health} / {player.healthmax}, {zone}, {time}, {gold}, {var.name}, {saved.name}, another element by name. Empty: off." },
    TOOLTIP_PROP,
  },
  build = function(parent)
    local f = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    f.iconTex = f:CreateTexture(nil, "ARTWORK")
    f.iconTex:SetAllPoints()
    f.closeArt = f:CreateTexture(nil, "ARTWORK")
    f.closeArt:SetAllPoints()
    f:SetScript("OnClick", function(self)
      if TestMode() and self.fsNode then RunAction(self.fsNode, self); LogicFire("click", self.fsNode.id) end
    end)
    Tip(f)
    return f
  end,
  apply = function(f, node)
    local style = P(node, "style")
    local fs = f:GetFontString()
    for _, getter in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
      local t = f[getter] and f[getter](f)
      if t and t.SetAlpha then t:SetAlpha(style == "panel" and 1 or 0) end
    end
    for _, key in ipairs({ "Left", "Middle", "Right" }) do
      local t = rawget(f, key)
      if type(t) == "table" and t.SetAlpha then t:SetAlpha(style == "panel" and 1 or 0) end
    end
    f.iconTex:SetShown(style == "icon")
    f.iconTex:SetTexture(P(node, "icon"))
    f.closeArt:SetShown(style == "close")
    f.closeArt:SetTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
    f:SetText((style == "panel" or style == "plain") and (P(node, "text") or "") or "")
    if fs and fs.SetTextColor then
      if style == "plain" then fs:SetTextColor(1, 0.82, 0) else fs:SetTextColor(1, 0.82, 0) end
    end
  end,
  emit = function(ctx, node, v, parent)
    local style = P(node, "style")
    local tpl = style == "panel" and ", \"UIPanelButtonTemplate\"" or style == "close" and ", \"UIPanelCloseButton\"" or ""
    ctx:Line(("local %s = CreateFrame(\"Button\", %s, %s%s)"):format(v, ctx:GlobalName(node), parent, tpl))
    if style == "panel" then
      ctx:Line(v .. ":SetText(" .. Quote(P(node, "text")) .. ")")
    elseif style == "plain" then
      ctx:Line(v .. ":SetNormalFontObject(GameFontNormal)")
      ctx:Line(v .. ":SetHighlightFontObject(GameFontHighlight)")
      ctx:Line(v .. ":SetText(" .. Quote(P(node, "text")) .. ")")
    elseif style == "icon" then
      ctx:Line(v .. ":SetNormalTexture(" .. Quote(P(node, "icon")) .. ")")
      ctx:Line(v .. ":SetHighlightTexture(\"Interface\\\\Buttons\\\\ButtonHilight-Square\", \"ADD\")")
      ctx:Line(v .. ":SetPushedTexture(\"Interface\\\\Buttons\\\\UI-Quickslot-Depress\")")
    end
    local action = P(node, "action")
    local win = ctx:WindowVar(node)
    if style == "close" and action == "close window" and win and node.parent and Node(node.parent) == WindowOf(node) then
      -- the close template already hides the frame it sits on
    elseif action == "say" then
      ctx:Line(v .. ":SetScript(\"OnClick\", function() print(" .. Quote((P(node, "text") or "") .. " clicked") .. ") end)")
    elseif action == "close window" then
      if win then ctx:Line(v .. ":SetScript(\"OnClick\", function() " .. win .. ":Hide() end)") end
    elseif action == "toggle next" then
      -- the next element is made after this one: hooked up once everything exists
      local nextNode = NextSibling(node)
      if nextNode then
        ctx:After(function()
          local nv = ctx:VarOf(nextNode)
          return v .. ":SetScript(\"OnClick\", function() " .. nv .. ":SetShown(not " .. nv .. ":IsShown()) end)"
        end)
      end
    end
    EmitTooltip(ctx, v, node)
  end,
})

------------------------------------------------------------------------
-- Label (a font string)
------------------------------------------------------------------------
local JUSTIFY_H, JUSTIFY_V = { "LEFT", "CENTER", "RIGHT" }, { "TOP", "MIDDLE", "BOTTOM" }
Define({
  key = "Label", label = "Label", icon = "Interface\\Icons\\INV_Misc_Book_09", simple = true, w = 140, h = 20, region = true,
  tip = "Text. Its box sets where it wraps and how it lines up.",
  props = {
    { key = "text", label = "Text", kind = "text", default = "Label" },
    { key = "font", label = "Font", kind = "font", default = "GameFontNormal" },
    { key = "justifyH", label = "Line up", kind = "choice", choices = JUSTIFY_H, default = "CENTER" },
    { key = "justifyV", label = "Up/down", kind = "choice", choices = JUSTIFY_V, default = "MIDDLE", advanced = true },
    { key = "color", label = "Color", kind = "color", default = { 1, 0.82, 0, 1 }, tip = "Clear it (right-click the swatch) to keep the font's own color." },
    { key = "wrap", label = "Wrap lines", kind = "bool", default = true, advanced = true },
    { key = "live", label = "Live text", kind = "text", default = "", tip = "Text that keeps itself up to date (twice a second, here, in test mode and in the export): {player.health} / {player.healthmax}, {zone}, {time}, {gold}, {var.name}, {saved.name}, another element by name. Empty: off." },
  },
  build = function(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.fs:SetAllPoints()
    return f
  end,
  apply = function(f, node)
    local font = _G[P(node, "font") or "GameFontNormal"]
    if font and f.fs.SetFontObject then f.fs:SetFontObject(font) end
    f.fs:SetText(P(node, "text") or "")
    f.fs:SetJustifyH(P(node, "justifyH") or "CENTER")
    if f.fs.SetJustifyV then f.fs:SetJustifyV(P(node, "justifyV") or "MIDDLE") end
    if f.fs.SetWordWrap then f.fs:SetWordWrap(P(node, "wrap") and true or false) end
    local c = P(node, "color")
    if type(c) == "table" and c[1] then f.fs:SetTextColor(Color(c)) end
  end,
  emit = function(ctx, node, v, parent)
    ctx:Line(("local %s = %s:CreateFontString(%s, \"OVERLAY\", %s)"):format(v, parent, ctx:GlobalName(node), Quote(P(node, "font"))))
    ctx:Line(v .. ":SetText(" .. Quote(P(node, "text")) .. ")")
    ctx:Line(v .. ":SetJustifyH(" .. Quote(P(node, "justifyH")) .. ")")
    if P(node, "justifyV") ~= "MIDDLE" then ctx:Line(v .. ":SetJustifyV(" .. Quote(P(node, "justifyV")) .. ")") end
    if not P(node, "wrap") then ctx:Line(v .. ":SetWordWrap(false)") end
    local c = P(node, "color")
    if type(c) == "table" and c[1] then ctx:Line(v .. ":SetTextColor(" .. RGBA(c) .. ")") end
  end,
})

------------------------------------------------------------------------
-- Checkbox
------------------------------------------------------------------------
Define({
  key = "Checkbox", label = "Checkbox", icon = "Interface\\Icons\\INV_Misc_Note_02", simple = true, w = 26, h = 26,
  tip = "An on/off box with its label to the right.",
  props = {
    { key = "text", label = "Label", kind = "text", default = "Option" },
    { key = "checked", label = "Ticked", kind = "bool", default = false },
    TOOLTIP_PROP,
  },
  build = function(parent)
    local f = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    f.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.label:SetPoint("LEFT", f, "RIGHT", 2, 0)
    f:SetScript("OnClick", function(self)
      if TestMode() then
        TestSay((self.fsNode and P(self.fsNode, "text") or "checkbox") .. ": " .. (self:GetChecked() and "on" or "off"))
        if self.fsNode then LogicFire("click", self.fsNode.id); LogicFire("changed", self.fsNode.id) end
      end
    end)
    Tip(f)
    return f
  end,
  apply = function(f, node)
    local t = rawget(f, "Text") or rawget(f, "text")
    if type(t) == "table" and t.SetText then t:SetText("") end
    f.label:SetText(P(node, "text") or "")
    f:SetChecked(P(node, "checked") and true or false)
  end,
  emit = function(ctx, node, v, parent)
    ctx:Line(("local %s = CreateFrame(\"CheckButton\", %s, %s, \"UICheckButtonTemplate\")"):format(v, ctx:GlobalName(node), parent))
    ctx:Line(v .. ".label = " .. v .. ":CreateFontString(nil, \"OVERLAY\", \"GameFontHighlight\")")
    ctx:Line(v .. ".label:SetPoint(\"LEFT\", " .. v .. ", \"RIGHT\", 2, 0)")
    ctx:Line(v .. ".label:SetText(" .. Quote(P(node, "text")) .. ")")
    if P(node, "checked") then ctx:Line(v .. ":SetChecked(true)") end
    ctx:Line(v .. ":SetScript(\"OnClick\", function(self) print(" .. Quote(P(node, "text") .. ": ") .. " .. (self:GetChecked() and \"on\" or \"off\")) end)")
    EmitTooltip(ctx, v, node)
  end,
})

------------------------------------------------------------------------
-- Text box
------------------------------------------------------------------------
Define({
  key = "EditBox", label = "Text box", icon = "Interface\\Icons\\INV_Misc_Note_05", simple = true, w = 140, h = 24,
  tip = "A box players type in.",
  props = {
    { key = "text", label = "Starting text", kind = "text", default = "" },
    { key = "numeric", label = "Numbers only", kind = "bool", default = false, advanced = true },
    { key = "maxLetters", label = "Max letters", kind = "number", default = 0, tip = "0 = no limit.", advanced = true },
  },
  build = function(parent)
    local f = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    f:SetAutoFocus(false)
    f:SetScript("OnEnterPressed", function(self)
      if TestMode() then TestSay("typed: " .. (self:GetText() or "")); if self.fsNode then LogicFire("changed", self.fsNode.id) end end
      self:ClearFocus()
    end)
    f:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return f
  end,
  apply = function(f, node)
    f:SetText(P(node, "text") or "")
    if f.SetNumeric then f:SetNumeric(P(node, "numeric") and true or false) end
    if f.SetMaxLetters then f:SetMaxLetters(P(node, "maxLetters") or 0) end
  end,
  emit = function(ctx, node, v, parent)
    ctx:Line(("local %s = CreateFrame(\"EditBox\", %s, %s, \"InputBoxTemplate\")"):format(v, ctx:GlobalName(node), parent))
    ctx:Line(v .. ":SetAutoFocus(false)")
    if (P(node, "text") or "") ~= "" then ctx:Line(v .. ":SetText(" .. Quote(P(node, "text")) .. ")") end
    if P(node, "numeric") then ctx:Line(v .. ":SetNumeric(true)") end
    if (P(node, "maxLetters") or 0) > 0 then ctx:Line(v .. ":SetMaxLetters(" .. Round(P(node, "maxLetters")) .. ")") end
    ctx:Line(v .. ":SetScript(\"OnEnterPressed\", function(self) self:ClearFocus() end)")
    ctx:Line(v .. ":SetScript(\"OnEscapePressed\", function(self) self:ClearFocus() end)")
  end,
})

------------------------------------------------------------------------
-- Status bar
------------------------------------------------------------------------
Define({
  key = "StatusBar", label = "Bar", icon = "Interface\\Icons\\INV_Misc_Gem_Ruby_02", simple = true, w = 180, h = 18,
  tip = "A progress, health or cast bar.",
  props = {
    { key = "min", label = "Min", kind = "number", default = 0 },
    { key = "max", label = "Max", kind = "number", default = 100 },
    { key = "value", label = "Value", kind = "number", default = 75 },
    { key = "color", label = "Color", kind = "color", default = { 0.2, 0.75, 0.25, 1 } },
    { key = "texture", label = "Bar art", kind = "choice", choices = BAR_TEXTURES, default = BAR_TEXTURES[1], advanced = true },
    { key = "showText", label = "Show numbers", kind = "bool", default = true },
    { key = "liveValue", label = "Live value", kind = "text", default = "", tip = "A number that keeps itself up to date: {player.health}, {var.name}... Empty: off." },
    { key = "liveMax", label = "Live max", kind = "text", default = "", tip = "Its top, kept up to date too: {player.healthmax}. Empty: Max." },
  },
  build = function(parent)
    local f = CreateFrame("StatusBar", nil, parent)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0, 0, 0, 0.5)
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.text:SetPoint("CENTER")
    return f
  end,
  apply = function(f, node)
    f:SetStatusBarTexture(P(node, "texture"))
    f:SetStatusBarColor(Color(P(node, "color"), 0.2, 0.75, 0.25, 1))
    f:SetMinMaxValues(P(node, "min") or 0, P(node, "max") or 100)
    f:SetValue(P(node, "value") or 0)
    f.text:SetShown(P(node, "showText") and true or false)
    f.text:SetText(Round(P(node, "value") or 0) .. " / " .. Round(P(node, "max") or 0))
  end,
  emit = function(ctx, node, v, parent)
    ctx:Line(("local %s = CreateFrame(\"StatusBar\", %s, %s)"):format(v, ctx:GlobalName(node), parent))
    ctx:Line(v .. ":SetStatusBarTexture(" .. Quote(P(node, "texture")) .. ")")
    ctx:Line(v .. ":SetStatusBarColor(" .. RGBA(P(node, "color")) .. ")")
    ctx:Line(v .. ":SetMinMaxValues(" .. N(P(node, "min") or 0) .. ", " .. N(P(node, "max") or 100) .. ")")
    ctx:Line(v .. ":SetValue(" .. N(P(node, "value") or 0) .. ")")
    ctx:Line(v .. ".bg = " .. v .. ":CreateTexture(nil, \"BACKGROUND\")")
    ctx:Line(v .. ".bg:SetAllPoints()")
    ctx:Line(v .. ".bg:SetColorTexture(0, 0, 0, 0.5)")
    if P(node, "showText") then
      ctx:Line(v .. ".text = " .. v .. ":CreateFontString(nil, \"OVERLAY\", \"GameFontHighlightSmall\")")
      ctx:Line(v .. ".text:SetPoint(\"CENTER\")")
      ctx:Line(v .. ".text:SetText(" .. Quote(Round(P(node, "value") or 0) .. " / " .. Round(P(node, "max") or 0)) .. ")")
    end
  end,
})

------------------------------------------------------------------------
-- Texture / icon
------------------------------------------------------------------------
Define({
  key = "Texture", label = "Picture", icon = "Interface\\Icons\\INV_Misc_QuestionMark", simple = true, w = 40, h = 40, region = true,
  tip = "An icon or any picture from the game. Pick one with the icon picker.",
  props = {
    { key = "texture", label = "Picture", kind = "texture", default = "Interface\\Icons\\INV_Misc_QuestionMark" },
    { key = "tint", label = "Tint", kind = "color", default = { 1, 1, 1, 1 } },
    { key = "crop", label = "Trim icon edge", kind = "bool", default = true, tip = "Cuts the thin border off icons." },
    { key = "round", label = "Round", kind = "bool", default = false, tip = "Cut to a circle (like a portrait)." },
    { key = "portrait", label = "Portrait of", kind = "choice", choices = { "", "player", "target", "focus", "pet", "party1" }, default = "",
      tip = "Shows that unit's face instead of the picture, kept up to date. Empty: the picture." },
    { key = "gray", label = "Gray", kind = "bool", default = false, advanced = true },
    { key = "layer", label = "Layer", kind = "choice", choices = { "BACKGROUND", "BORDER", "ARTWORK", "OVERLAY" }, default = "ARTWORK", advanced = true },
  },
  build = function(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetAllPoints()
    return f
  end,
  apply = function(f, node)
    local tex = P(node, "texture")
    local unit = P(node, "portrait")
    if unit and unit ~= "" and SetPortraitTexture and UnitExists and UnitExists(unit) then
      SetPortraitTexture(f.tex, unit)
    else
      f.tex:SetTexture(tonumber(tex) or tex)
    end
    f.tex:SetVertexColor(Color(P(node, "tint"), 1, 1, 1, 1))
    if P(node, "crop") and not (unit and unit ~= "") then f.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93) else f.tex:SetTexCoord(0, 1, 0, 1) end
    if f.tex.SetDesaturated then f.tex:SetDesaturated(P(node, "gray") and true or false) end
    -- round: the game's circle mask
    if P(node, "round") and f.CreateMaskTexture then
      if not f.mask then
        f.mask = f:CreateMaskTexture()
        f.mask:SetAllPoints(f.tex)
        f.mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
      end
      if not f.masked then f.tex:AddMaskTexture(f.mask); f.masked = true end
    elseif f.masked then
      f.tex:RemoveMaskTexture(f.mask); f.masked = nil
    end
  end,
  emit = function(ctx, node, v, parent)
    ctx:Line(("local %s = %s:CreateTexture(%s, %s)"):format(v, parent, ctx:GlobalName(node), Quote(P(node, "layer"))))
    local tex = P(node, "texture")
    local unit = P(node, "portrait")
    ctx:Line(v .. ":SetTexture(" .. (tonumber(tex) and tostring(tonumber(tex)) or Quote(tex)) .. ")")
    if P(node, "crop") and not (unit and unit ~= "") then ctx:Line(v .. ":SetTexCoord(0.07, 0.93, 0.07, 0.93)") end
    local r, g, b, a = Color(P(node, "tint"), 1, 1, 1, 1)
    if r ~= 1 or g ~= 1 or b ~= 1 or a ~= 1 then ctx:Line(v .. ":SetVertexColor(" .. RGBA(P(node, "tint")) .. ")") end
    if P(node, "gray") then ctx:Line(v .. ":SetDesaturated(true)") end
    if P(node, "round") then
      ctx:Comment("cut to a circle")
      ctx:Line("local " .. v .. "Mask = " .. parent .. ":CreateMaskTexture()")
      ctx:Line(v .. "Mask:SetAllPoints(" .. v .. ")")
      ctx:Line(v .. "Mask:SetTexture(\"Interface\\\\CharacterFrame\\\\TempPortraitAlphaMask\", \"CLAMPTOBLACKADDITIVE\", \"CLAMPTOBLACKADDITIVE\")")
      ctx:Line(v .. ":AddMaskTexture(" .. v .. "Mask)")
    end
    if unit and unit ~= "" then
      ctx:Comment("the " .. unit .. "'s face, kept up to date")
      ctx:Line("local " .. v .. "Face = CreateFrame(\"Frame\")")
      ctx:Line(v .. "Face:RegisterUnitEvent(\"UNIT_PORTRAIT_UPDATE\", " .. Quote(unit) .. ")")
      ctx:Line(v .. "Face:RegisterEvent(\"PLAYER_ENTERING_WORLD\")")
      if unit == "target" then ctx:Line(v .. "Face:RegisterEvent(\"PLAYER_TARGET_CHANGED\")") end
      ctx:Line(v .. "Face:SetScript(\"OnEvent\", function() if UnitExists(" .. Quote(unit) .. ") then SetPortraitTexture(" .. v .. ", " .. Quote(unit) .. ") end end)")
      ctx:Line("if SetPortraitTexture and UnitExists(" .. Quote(unit) .. ") then SetPortraitTexture(" .. v .. ", " .. Quote(unit) .. ") end")
    end
  end,
})

------------------------------------------------------------------------
-- Line (a thin colored texture: dividers)
------------------------------------------------------------------------
Define({
  key = "Line", label = "Divider", icon = "Interface\\Icons\\INV_Misc_Rune_01", w = 200, h = 2, region = true,
  tip = "A thin line or a colored block.",
  props = {
    { key = "color", label = "Color", kind = "color", default = { 1, 0.82, 0, 0.5 } },
  },
  build = function(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetAllPoints()
    return f
  end,
  apply = function(f, node) f.tex:SetColorTexture(Color(P(node, "color"), 1, 0.82, 0, 0.5)) end,
  emit = function(ctx, node, v, parent)
    ctx:Line(("local %s = %s:CreateTexture(nil, \"ARTWORK\")"):format(v, parent))
    ctx:Line(v .. ":SetColorTexture(" .. RGBA(P(node, "color")) .. ")")
  end,
})

------------------------------------------------------------------------
-- Slider (built from plain parts so it looks the same on every client)
------------------------------------------------------------------------
Define({
  key = "Slider", label = "Slider", icon = "Interface\\Icons\\INV_Misc_EngGizmos_17", w = 160, h = 17,
  tip = "Drag the knob to pick a number.",
  props = {
    { key = "label", label = "Label", kind = "text", default = "Volume" },
    { key = "min", label = "Min", kind = "number", default = 0 },
    { key = "max", label = "Max", kind = "number", default = 100 },
    { key = "value", label = "Value", kind = "number", default = 50 },
    { key = "step", label = "Step", kind = "number", default = 1, advanced = true },
    { key = "vertical", label = "Up and down", kind = "bool", default = false, advanced = true },
  },
  build = function(parent)
    local f = CreateFrame("Slider", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    if f.SetBackdrop then
      f:SetBackdrop({ bgFile = "Interface\\Buttons\\UI-SliderBar-Background", edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true, tileSize = 8, edgeSize = 8, insets = { left = 3, right = 3, top = 6, bottom = 6 } })
    end
    f:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    f.label = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.label:SetPoint("BOTTOM", f, "TOP", 0, 2)
    f.valueText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.valueText:SetPoint("TOP", f, "BOTTOM", 0, -1)
    f:SetScript("OnValueChanged", function(self, value)
      self.valueText:SetText(Round(value))
      if TestMode() then
        self.tested = value
        -- live, like the exported OnValueChanged hook (a label showing {value} follows the knob)
        if self.fsNode then LogicFire("changed", self.fsNode.id) end
      end
    end)
    f:SetScript("OnMouseUp", function(self)
      if TestMode() and self.tested then TestSay("slider: " .. Round(self.tested)) end
    end)
    return f
  end,
  apply = function(f, node)
    f:SetOrientation(P(node, "vertical") and "VERTICAL" or "HORIZONTAL")
    f:SetMinMaxValues(P(node, "min") or 0, P(node, "max") or 100)
    if f.SetValueStep then f:SetValueStep(math.max(0.01, P(node, "step") or 1)) end
    if f.SetObeyStepOnDrag then f:SetObeyStepOnDrag(true) end
    f:SetValue(P(node, "value") or 0)
    f.label:SetText(P(node, "label") or "")
    f.valueText:SetText(Round(P(node, "value") or 0))
  end,
  emit = function(ctx, node, v, parent)
    ctx:Line(("local %s = CreateFrame(\"Slider\", %s, %s, \"BackdropTemplate\")"):format(v, ctx:GlobalName(node), parent))
    ctx:Line(v .. ":SetBackdrop({ bgFile = \"Interface\\\\Buttons\\\\UI-SliderBar-Background\", edgeFile = \"Interface\\\\Buttons\\\\UI-SliderBar-Border\", tile = true, tileSize = 8, edgeSize = 8, insets = { left = 3, right = 3, top = 6, bottom = 6 } })")
    ctx:Line(v .. ":SetThumbTexture(\"Interface\\\\Buttons\\\\UI-SliderBar-Button-Horizontal\")")
    ctx:Line(v .. ":SetOrientation(" .. Quote(P(node, "vertical") and "VERTICAL" or "HORIZONTAL") .. ")")
    ctx:Line(v .. ":SetMinMaxValues(" .. N(P(node, "min") or 0) .. ", " .. N(P(node, "max") or 100) .. ")")
    ctx:Line(v .. ":SetValueStep(" .. N(P(node, "step") or 1) .. ")")
    ctx:Line(v .. ":SetObeyStepOnDrag(true)")
    ctx:Line(v .. ".label = " .. v .. ":CreateFontString(nil, \"OVERLAY\", \"GameFontNormalSmall\")")
    ctx:Line(v .. ".label:SetPoint(\"BOTTOM\", " .. v .. ", \"TOP\", 0, 2)")
    ctx:Line(v .. ".label:SetText(" .. Quote(P(node, "label")) .. ")")
    ctx:Line(v .. ".valueText = " .. v .. ":CreateFontString(nil, \"OVERLAY\", \"GameFontHighlightSmall\")")
    ctx:Line(v .. ".valueText:SetPoint(\"TOP\", " .. v .. ", \"BOTTOM\", 0, -1)")
    ctx:Line(v .. ":SetScript(\"OnValueChanged\", function(self, value) self.valueText:SetText(math.floor(value + 0.5)) end)")
    ctx:Line(v .. ":SetValue(" .. N(P(node, "value") or 0) .. ")")
  end,
})

------------------------------------------------------------------------
-- Dropdown (a button that opens a list; plain parts, works on every client)
------------------------------------------------------------------------
Define({
  key = "Dropdown", label = "Dropdown", icon = "Interface\\Icons\\INV_Misc_Note_03", w = 150, h = 24,
  tip = "Click to pick one of a list. Write the choices with commas between them.",
  props = {
    { key = "options", label = "Choices", kind = "list", default = "Small, Medium, Large" },
    { key = "selected", label = "Picked", kind = "number", default = 1, tip = "Which choice shows first (1 = the first)." },
    TOOLTIP_PROP,
  },
  build = function(parent)
    local f = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    if f.SetBackdrop then
      f:SetBackdrop({ bgFile = WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10,
        insets = { left = 2, right = 2, top = 2, bottom = 2 } })
      f:SetBackdropColor(0.05, 0.05, 0.06, 0.95)
      f:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    end
    f.value = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.value:SetPoint("LEFT", 8, 0)
    f.value:SetPoint("RIGHT", -22, 0)
    f.value:SetJustifyH("LEFT")
    f.arrow = f:CreateTexture(nil, "OVERLAY")
    f.arrow:SetSize(16, 16)
    f.arrow:SetPoint("RIGHT", -4, 0)
    f.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
    f:SetScript("OnClick", function(self)
      if not (TestMode() and self.fsNode) then return end
      local list = SplitList(P(self.fsNode, "options"))
      local i = ((self.picked or P(self.fsNode, "selected") or 1) % math.max(1, #list)) + 1
      self.picked = i
      self.value:SetText(list[i] or "")
      TestSay("picked " .. tostring(list[i]))
      LogicFire("changed", self.fsNode.id)
    end)
    Tip(f)
    return f
  end,
  apply = function(f, node)
    local list = SplitList(P(node, "options"))
    f.picked = nil
    f.value:SetText(list[P(node, "selected") or 1] or list[1] or "")
  end,
  emit = function(ctx, node, v, parent)
    ctx:NeedHelper("Dropdown")
    local list = SplitList(P(node, "options"))
    local q = {}
    for i, s in ipairs(list) do q[i] = Quote(s) end
    ctx:Line(("local %s = MakeDropdown(%s, { %s }, %d, function(choice) print(\"Picked \" .. choice) end)"):format(v, parent,
      table.concat(q, ", "), Round(P(node, "selected") or 1)))
    EmitTooltip(ctx, v, node)
  end,
})

------------------------------------------------------------------------
-- Scroll list: a scroll frame; elements put in it scroll
------------------------------------------------------------------------
Define({
  key = "ScrollFrame", label = "Scroll list", icon = "Interface\\Icons\\INV_Scroll_03", container = true, w = 220, h = 160,
  tip = "Elements inside it scroll. Make the inside taller than the box to scroll.",
  props = {
    { key = "inner", label = "Inside height", kind = "number", default = 400, tip = "How tall the scrolling part is." },
    { key = "backdrop", label = "Background", kind = "choice", choices = BACKDROP_CHOICES, default = "flat" },
    { key = "bg", label = "Fill color", kind = "color", default = { 0, 0, 0, 0.4 } },
    { key = "edge", label = "Edge color", kind = "color", default = { 0.35, 0.35, 0.4, 1 } },
  },
  build = function(parent)
    local f = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f.scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    f.scroll:SetPoint("TOPLEFT", 4, -4)
    f.scroll:SetPoint("BOTTOMRIGHT", -26, 4)
    f.content = CreateFrame("Frame", nil, f.scroll)
    f.content:SetSize(10, 10)
    f.scroll:SetScrollChild(f.content)
    -- test mode: click a row (anything in the list) to pick it: it lights up, its text is the
    -- list's value, and the list's On Click / On Change logic runs
    f.pickHl = f.content:CreateTexture(nil, "BACKGROUND")
    f.pickHl:SetColorTexture(1, 0.82, 0, 0.18)
    f.pickHl:Hide()
    f.content:SetScript("OnMouseDown", function(self)
      if not (TestMode() and f.fsNode) then return end
      local x, y = GetCursorPosition()
      for _, cid in ipairs(f.fsNode.children or {}) do
        local w = WidgetOf(cid)
        if w and w:IsShown() and w.GetLeft and w:GetLeft() then
          local s = w:GetEffectiveScale() or 1
          local cx, cy = x / s, y / s
          if cx >= w:GetLeft() and cx <= w:GetRight() and cy >= w:GetBottom() and cy <= w:GetTop() then
            f.pickHl:ClearAllPoints()
            f.pickHl:SetPoint("TOPLEFT", w, "TOPLEFT", -2, 1)
            f.pickHl:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", 2, -1)
            f.pickHl:Show()
            local fs = rawget(w, "fs") or w
            f.picked = fs.GetText and fs:GetText() or (Node(cid) and Node(cid).name) or ""
            TestSay("picked " .. tostring(f.picked))
            LogicFire("click", f.fsNode.id)
            LogicFire("changed", f.fsNode.id)
            return
          end
        end
      end
    end)
    return f
  end,
  apply = function(f, node)
    ApplyBackdrop(f, P(node, "backdrop"), P(node, "bg"), P(node, "edge"))
    f.content:SetSize(math.max(10, (node.w or 220) - 30), math.max(10, P(node, "inner") or 400))
    if not TestMode() then f.picked = nil; f.pickHl:Hide() end
  end,
  content = function(f) return f.content end,
  contentRect = function(node, l, r, t, b)
    return l + 4, l + 4 + math.max(10, (node.w or 220) - 30), t - 4, t - 4 - math.max(10, P(node, "inner") or 400)
  end,
  emit = function(ctx, node, v, parent)
    local tpl = BACKDROPS[P(node, "backdrop")] and ", \"BackdropTemplate\"" or ""
    ctx:Line(("local %s = CreateFrame(\"Frame\", %s, %s%s)"):format(v, ctx:GlobalName(node), parent, tpl))
    EmitBackdrop(ctx, v, P(node, "backdrop"), P(node, "bg"), P(node, "edge"))
    ctx:Line(v .. ".scroll = CreateFrame(\"ScrollFrame\", nil, " .. v .. ", \"UIPanelScrollFrameTemplate\")")
    ctx:Line(v .. ".scroll:SetPoint(\"TOPLEFT\", 4, -4)")
    ctx:Line(v .. ".scroll:SetPoint(\"BOTTOMRIGHT\", -26, 4)")
    ctx:Line(v .. ".content = CreateFrame(\"Frame\", nil, " .. v .. ".scroll)")
    ctx:Line(v .. ".content:SetSize(" .. math.max(10, (node.w or 220) - 30) .. ", " .. Round(P(node, "inner") or 400) .. ")")
    ctx:Line(v .. ".scroll:SetScrollChild(" .. v .. ".content)")
    ctx:SetContent(node, function() return v .. ".content" end)
    -- rows can be picked (clicked) once they're all made
    ctx.helpers.ListPick = true
    ctx:After(function() return "MakeListPick(" .. v .. ") -- click a row: " .. v .. ".picked, " .. v .. ".OnPick" end)
  end,
})

------------------------------------------------------------------------
-- Tabs: tab buttons on top, one page per tab. Elements belong to the page that was open when
-- you put them in (Inspector: Tab).
------------------------------------------------------------------------
local TAB_H = 26
Define({
  key = "Tabs", label = "Tabs", icon = "Interface\\Icons\\INV_Misc_Book_11", container = true, w = 300, h = 200,
  tip = "Pages with tab buttons on top. Click a tab while designing to work on that page.",
  props = {
    { key = "tabs", label = "Tab names", kind = "list", default = "General, Options, About" },
    { key = "page", label = "Showing page", kind = "number", default = 1, tip = "The page you're working on (clicking its tab does the same)." },
    { key = "backdrop", label = "Background", kind = "choice", choices = BACKDROP_CHOICES, default = "tooltip" },
    { key = "bg", label = "Fill color", kind = "color", default = { 0.06, 0.06, 0.08, 0.92 } },
    { key = "edge", label = "Edge color", kind = "color", default = { 0.5, 0.5, 0.55, 1 } },
  },
  build = function(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.body = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f.body:SetPoint("TOPLEFT", 0, -TAB_H)
    f.body:SetPoint("BOTTOMRIGHT")
    f.tabButtons, f.pages = {}, {}
    return f
  end,
  apply = function(f, node)
    ApplyBackdrop(f.body, P(node, "backdrop"), P(node, "bg"), P(node, "edge"))
    local names = SplitList(P(node, "tabs"))
    local page = math.max(1, math.min(#names, P(node, "page") or 1))
    if TestMode() and f.testPage then page = f.testPage end
    local x = 6
    for i = 1, math.max(#names, #f.tabButtons) do
      local b = f.tabButtons[i]
      if i <= #names then
        if not b then
          b = CreateFrame("Button", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
          b:SetHeight(TAB_H - 2)
          if b.SetBackdrop then
            b:SetBackdrop({ bgFile = WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10,
              insets = { left = 2, right = 2, top = 2, bottom = 2 } })
          end
          b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
          b.text:SetPoint("CENTER")
          b:SetScript("OnClick", function(self) Safely("tab", TabClicked, f, self.index) end)
          f.tabButtons[i] = b
        end
        b.index = i
        b.text:SetText(names[i])
        local w = math.max(60, #names[i] * 7 + 20)
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", f.body, "TOPLEFT", x, -2)
        x = x + w + 2
        if b.SetBackdropColor then
          if i == page then b:SetBackdropColor(0.2, 0.17, 0.08, 1); b:SetBackdropBorderColor(1, 0.82, 0, 1)
          else b:SetBackdropColor(0.06, 0.06, 0.07, 0.95); b:SetBackdropBorderColor(0.45, 0.45, 0.45, 1) end
        end
        b.text:SetTextColor(i == page and 1 or 0.75, i == page and 0.82 or 0.75, i == page and 0 or 0.75)
        b:Show()
      elseif b then b:Hide() end
      local pg = f.pages[i]
      if i <= #names then
        if not pg then
          pg = CreateFrame("Frame", nil, f.body)
          pg:SetAllPoints()
          f.pages[i] = pg
        end
        pg:SetShown(i == page)
      elseif pg then pg:Hide() end
    end
  end,
  content = function(f, child)
    local i = math.max(1, (child and child.tab) or 1)
    return f.pages[i] or f.body
  end,
  contentRect = function(node, l, r, t, b) return l, r, t - TAB_H, b end,
  emit = function(ctx, node, v, parent)
    ctx:NeedHelper("Tabs")
    local names = SplitList(P(node, "tabs"))
    local q = {}
    for i, s in ipairs(names) do q[i] = Quote(s) end
    ctx:Line(("local %s = MakeTabs(%s, { %s })"):format(v, parent, table.concat(q, ", ")))
    local style = P(node, "backdrop")
    if BACKDROPS[style] then
      EmitBackdrop(ctx, v .. ".body", style, P(node, "bg"), P(node, "edge"))
    end
    ctx:SetContent(node, function(child) return v .. ".pages[" .. math.max(1, child.tab or 1) .. "]" end)
  end,
})

-- Clicking a tab while designing: work on that page. In test mode: just switch.
function TabClicked(f, index)
  local node = f.fsNode
  if not node then return end
  if TestMode() then
    f.testPage = index
    TestSay("tab " .. index)
    TYPES.Tabs.apply(f, node)
    return
  end
  ChangeProp(node, "page", index, true)
end

------------------------------------------------------------------------
-- What a button does (test mode)
------------------------------------------------------------------------
function RunAction(node, f)
  local action = P(node, "action")
  if action == "say" then
    TestSay((P(node, "text") or "Button") .. " clicked")
  elseif action == "close window" then
    local win = WindowOf(node)
    local wf = win and WidgetOf(win.id)
    if wf then TestSay("closed " .. (win.name or "window")); wf:Hide(); LogicFire("hidden", win.id) end
  elseif action == "toggle next" then
    local nextNode = NextSibling(node)
    local nf = nextNode and WidgetOf(nextNode.id)
    if nf then
      nf:SetShown(not nf:IsShown())
      TestSay((nf:IsShown() and "showed " or "hid ") .. (nextNode.name or "it"))
      LogicFire(nf:IsShown() and "shown" or "hidden", nextNode.id)
    end
  end
end

------------------------------------------------------------------------
-- Helpers the exported code needs (only the ones a design uses)
------------------------------------------------------------------------
------------------------------------------------------------------------
-- Color swatch: a color box; click it for the game's color picker. Its value is the color as hex.
------------------------------------------------------------------------
local function Hex(c) return ("%02x%02x%02x"):format(math.floor((c[1] or 1) * 255 + 0.5), math.floor((c[2] or 1) * 255 + 0.5), math.floor((c[3] or 1) * 255 + 0.5)) end
Define({
  key = "ColorSwatch", label = "Color swatch", icon = "Interface\\Icons\\INV_Misc_Gem_Variety_01", w = 26, h = 26,
  tip = "A color box with a label: click it to pick a color (the game's color picker). Its value is the color as hex (ff8000).",
  props = {
    { key = "text", label = "Label", kind = "text", default = "Color" },
    { key = "color", label = "Color", kind = "color", default = { 1, 0.5, 0, 1 } },
    TOOLTIP_PROP,
  },
  build = function(parent)
    local f = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    if f.SetBackdrop then
      f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
      f:SetBackdropColor(0, 0, 0, 1)
      f:SetBackdropBorderColor(0.8, 0.8, 0.8, 1)
    end
    f.swatch = f:CreateTexture(nil, "ARTWORK")
    f.swatch:SetPoint("TOPLEFT", 3, -3)
    f.swatch:SetPoint("BOTTOMRIGHT", -3, 3)
    f.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.label:SetPoint("LEFT", f, "RIGHT", 6, 0)
    f:SetScript("OnClick", function(self)
      if not (TestMode() and self.fsNode) then return end
      local c = self.color or { 1, 1, 1 }
      ShowColorPicker({ title = P(self.fsNode, "text") or "Color", r = c[1], g = c[2], b = c[3], a = 1,
        onChange = function(r, g, b)
          self.color = { r, g, b }
          self.swatch:SetColorTexture(r, g, b)
          self.hex = Hex(self.color)
          TestSay("color " .. self.hex)
          LogicFire("changed", self.fsNode.id)
        end })
    end)
    Tip(f)
    return f
  end,
  apply = function(f, node)
    local c = P(node, "color") or { 1, 1, 1, 1 }
    f.color = { c[1], c[2], c[3] }
    f.hex = Hex(f.color)
    f.swatch:SetColorTexture(c[1], c[2], c[3], 1)
    f.label:SetText(P(node, "text") or "")
  end,
  emit = function(ctx, node, v, parent)
    local c = P(node, "color") or { 1, 1, 1, 1 }
    ctx:Line(("local %s = CreateFrame(\"Button\", %s, %s, \"BackdropTemplate\")"):format(v, ctx:GlobalName(node), parent))
    ctx:Line(v .. ":SetBackdrop({ bgFile = \"Interface\\\\Buttons\\\\WHITE8X8\", edgeFile = \"Interface\\\\Buttons\\\\WHITE8X8\", edgeSize = 1 })")
    ctx:Line(v .. ":SetBackdropColor(0, 0, 0, 1)")
    ctx:Line(v .. ".swatch = " .. v .. ":CreateTexture(nil, \"ARTWORK\")")
    ctx:Line(v .. ".swatch:SetPoint(\"TOPLEFT\", 3, -3)")
    ctx:Line(v .. ".swatch:SetPoint(\"BOTTOMRIGHT\", -3, 3)")
    ctx:Line(v .. ".label = " .. v .. ":CreateFontString(nil, \"OVERLAY\", \"GameFontHighlight\")")
    ctx:Line(v .. ".label:SetPoint(\"LEFT\", " .. v .. ", \"RIGHT\", 6, 0)")
    ctx:Line(v .. ".label:SetText(" .. Quote(P(node, "text")) .. ")")
    ctx:Line(("%s.color = { %s, %s, %s }"):format(v, N(c[1]), N(c[2]), N(c[3])))
    ctx:Line(("%s.hex = %s"):format(v, Quote(Hex(c))))
    ctx:Line(v .. ".swatch:SetColorTexture(" .. v .. ".color[1], " .. v .. ".color[2], " .. v .. ".color[3])")
    ctx:Line(v .. ":SetScript(\"OnClick\", function(self)")
    ctx:Line("  ColorPickerFrame:SetupColorPickerAndShow({ r = self.color[1], g = self.color[2], b = self.color[3],")
    ctx:Line("    swatchFunc = function()")
    ctx:Line("      local r, g, b = ColorPickerFrame:GetColorRGB()")
    ctx:Line("      self.color = { r, g, b }")
    ctx:Line("      self.swatch:SetColorTexture(r, g, b)")
    ctx:Line("      self.hex = (\"%02x%02x%02x\"):format(r * 255, g * 255, b * 255)")
    ctx:Line("      if self.OnPick then self.OnPick(self.hex) end")
    ctx:Line("    end,")
    ctx:Line("    cancelFunc = function() end })")
    ctx:Line("end)")
    EmitTooltip(ctx, v, node)
  end,
})

------------------------------------------------------------------------
-- Radio group: one of several options (round buttons, one under the other)
------------------------------------------------------------------------
Define({
  key = "RadioGroup", label = "Radio group", icon = "Interface\\Icons\\INV_Misc_Orb_01", w = 160, h = 64,
  tip = "One of several options, round buttons under each other. Write the options with commas between them.",
  props = {
    { key = "options", label = "Options", kind = "list", default = "Small, Medium, Large" },
    { key = "selected", label = "Picked", kind = "number", default = 1, tip = "Which one starts picked (1 = the first)." },
    TOOLTIP_PROP,
  },
  build = function(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.buttons = {}
    return f
  end,
  apply = function(f, node)
    local list = SplitList(P(node, "options"))
    local sel = math.max(1, math.min(#list, P(node, "selected") or 1))
    for i, text in ipairs(list) do
      local b = f.buttons[i]
      if not b then
        b = CreateFrame("CheckButton", nil, f, "UIRadioButtonTemplate")
        b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        b.label:SetPoint("LEFT", b, "RIGHT", 4, 0)
        b:SetScript("OnClick", function(self)
          for _, o in ipairs(f.buttons) do o:SetChecked(o == self) end
          f.picked = self.label:GetText()
          if TestMode() and f.fsNode then TestSay("picked " .. tostring(f.picked)); LogicFire("changed", f.fsNode.id) end
        end)
        f.buttons[i] = b
      end
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", 0, -(i - 1) * 20)
      b.label:SetText(text)
      b:SetChecked(i == sel)
      b:Show()
    end
    for i = #list + 1, #f.buttons do f.buttons[i]:Hide() end
    f.picked = list[sel] or ""
  end,
  emit = function(ctx, node, v, parent)
    local list = SplitList(P(node, "options"))
    local q = {}
    for _, s in ipairs(list) do q[#q + 1] = Quote(s) end
    local sel = math.max(1, math.min(#list, P(node, "selected") or 1))
    ctx:Line(("local %s = CreateFrame(\"Frame\", %s, %s)"):format(v, ctx:GlobalName(node), parent))
    ctx:Line(v .. ".options = { " .. table.concat(q, ", ") .. " }")
    ctx:Line(v .. ".buttons = {}")
    ctx:Line("for i, text in ipairs(" .. v .. ".options) do")
    ctx:Line("  local b = CreateFrame(\"CheckButton\", nil, " .. v .. ", \"UIRadioButtonTemplate\")")
    ctx:Line("  b:SetPoint(\"TOPLEFT\", 0, -(i - 1) * 20)")
    ctx:Line("  b.label = b:CreateFontString(nil, \"OVERLAY\", \"GameFontHighlight\")")
    ctx:Line("  b.label:SetPoint(\"LEFT\", b, \"RIGHT\", 4, 0)")
    ctx:Line("  b.label:SetText(text)")
    ctx:Line("  b:SetScript(\"OnClick\", function()")
    ctx:Line("    for j, other in ipairs(" .. v .. ".buttons) do other:SetChecked(j == i) end")
    ctx:Line("    " .. v .. ".picked = text")
    ctx:Line("    if " .. v .. ".OnPick then " .. v .. ".OnPick(text, i) end")
    ctx:Line("  end)")
    ctx:Line("  " .. v .. ".buttons[i] = b")
    ctx:Line("end")
    ctx:Line(v .. ".buttons[" .. sel .. "]:SetChecked(true)")
    ctx:Line(v .. ".picked = " .. v .. ".options[" .. sel .. "]")
    EmitTooltip(ctx, v, node)
  end,
})

------------------------------------------------------------------------
-- Text area: a text box for several lines, scrolling
------------------------------------------------------------------------
Define({
  key = "TextArea", label = "Text area", icon = "Interface\\Icons\\INV_Misc_Note_06", w = 220, h = 90,
  tip = "A text box for several lines (notes, a message, a list). It scrolls when the text gets long.",
  props = {
    { key = "text", label = "Starting text", kind = "text", default = "" },
    TOOLTIP_PROP,
  },
  build = function(parent)
    local f = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    ApplyBackdrop(f, "tooltip", { 0, 0, 0, 0.6 }, { 0.5, 0.5, 0.55, 1 })
    f.scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    f.scroll:SetPoint("TOPLEFT", 6, -6)
    f.scroll:SetPoint("BOTTOMRIGHT", -26, 6)
    f.edit = CreateFrame("EditBox", nil, f.scroll)
    f.edit:SetMultiLine(true)
    f.edit:SetAutoFocus(false)
    f.edit:SetFontObject("ChatFontNormal")
    f.edit:SetWidth(180)
    f.edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.edit:SetScript("OnEditFocusLost", function(self)
      if TestMode() and f.fsNode then TestSay("typed: " .. (self:GetText() or "")); LogicFire("changed", f.fsNode.id) end
    end)
    f.scroll:SetScrollChild(f.edit)
    Tip(f)
    return f
  end,
  apply = function(f, node)
    f.edit:SetWidth(math.max(20, (node.w or 220) - 34))
    f.edit:SetText(P(node, "text") or "")
  end,
  emit = function(ctx, node, v, parent)
    ctx:Line(("local %s = CreateFrame(\"Frame\", %s, %s, \"BackdropTemplate\")"):format(v, ctx:GlobalName(node), parent))
    ctx:Line(v .. ":SetBackdrop({ bgFile = \"Interface\\\\Buttons\\\\WHITE8X8\", edgeFile = \"Interface\\\\Tooltips\\\\UI-Tooltip-Border\", edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })")
    ctx:Line(v .. ":SetBackdropColor(0, 0, 0, 0.6)")
    ctx:Line(v .. ".scroll = CreateFrame(\"ScrollFrame\", nil, " .. v .. ", \"UIPanelScrollFrameTemplate\")")
    ctx:Line(v .. ".scroll:SetPoint(\"TOPLEFT\", 6, -6)")
    ctx:Line(v .. ".scroll:SetPoint(\"BOTTOMRIGHT\", -26, 6)")
    ctx:Line(v .. ".edit = CreateFrame(\"EditBox\", nil, " .. v .. ".scroll)")
    ctx:Line(v .. ".edit:SetMultiLine(true)")
    ctx:Line(v .. ".edit:SetAutoFocus(false)")
    ctx:Line(v .. ".edit:SetFontObject(\"ChatFontNormal\")")
    ctx:Line(v .. ".edit:SetWidth(" .. math.max(20, Round((node.w or 220) - 34)) .. ")")
    ctx:Line(v .. ".edit:SetScript(\"OnEscapePressed\", function(self) self:ClearFocus() end)")
    ctx:Line(v .. ".scroll:SetScrollChild(" .. v .. ".edit)")
    if (P(node, "text") or "") ~= "" then ctx:Line(v .. ".edit:SetText(" .. Quote(P(node, "text")) .. ")") end
    EmitTooltip(ctx, v, node)
  end,
})

------------------------------------------------------------------------
-- Item slot: an item's icon by its ID, with the item's tooltip
------------------------------------------------------------------------
local function ItemIcon(id)
  local tex = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id))
  return tex or "Interface\\Icons\\INV_Misc_QuestionMark"
end
Define({
  key = "ItemSlot", label = "Item slot", icon = "Interface\\Icons\\INV_Misc_Bag_08", w = 37, h = 37,
  tip = "An item's icon (by its item ID) with the item's own tooltip when you point at it. Its value is the item's name.",
  props = {
    { key = "item", label = "Item ID", kind = "number", default = 6948, tip = "The item's ID (on Wowhead in the address). 6948 is the Hearthstone." },
    { key = "count", label = "Show how many", kind = "bool", default = false, tip = "How many you have, in the corner." },
  },
  build = function(parent)
    local f = CreateFrame("Button", nil, parent)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints()
    f.border = f:CreateTexture(nil, "OVERLAY")
    f.border:SetPoint("TOPLEFT", -1, 1)
    f.border:SetPoint("BOTTOMRIGHT", 1, -1)
    f.border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
    f.border:SetTexCoord(0.2, 0.8, 0.2, 0.8)
    f.countText = f:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    f.countText:SetPoint("BOTTOMRIGHT", -2, 2)
    local hl = f:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.2)
    f:SetScript("OnEnter", function(self)
      if not (TestMode() and self.itemID) then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.itemID) end
      GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:SetScript("OnClick", function(self) if TestMode() and self.fsNode then LogicFire("click", self.fsNode.id) end end)
    return f
  end,
  apply = function(f, node)
    f.itemID = tonumber(P(node, "item")) or 6948
    f.icon:SetTexture(ItemIcon(f.itemID))
    f.countText:SetShown(P(node, "count") and true or false)
    f.countText:SetText(C_Item and C_Item.GetItemCount and C_Item.GetItemCount(f.itemID) or "")
  end,
  emit = function(ctx, node, v, parent)
    local id = tonumber(P(node, "item")) or 6948
    ctx:Line(("local %s = CreateFrame(\"Button\", %s, %s)"):format(v, ctx:GlobalName(node), parent))
    ctx:Line(v .. ".itemID = " .. id)
    ctx:Line(v .. ".icon = " .. v .. ":CreateTexture(nil, \"ARTWORK\")")
    ctx:Line(v .. ".icon:SetAllPoints()")
    ctx:Line(v .. ".icon:SetTexture(C_Item.GetItemIconByID(" .. id .. "))")
    ctx:Line(v .. ":SetHighlightTexture(\"Interface\\\\Buttons\\\\ButtonHilight-Square\", \"ADD\")")
    if P(node, "count") then
      ctx:Line(v .. ".countText = " .. v .. ":CreateFontString(nil, \"OVERLAY\", \"NumberFontNormal\")")
      ctx:Line(v .. ".countText:SetPoint(\"BOTTOMRIGHT\", -2, 2)")
      ctx:Line(v .. ".countText:SetText(C_Item.GetItemCount(" .. id .. "))")
    end
    ctx:Line(v .. ":SetScript(\"OnEnter\", function(self)")
    ctx:Line("  GameTooltip:SetOwner(self, \"ANCHOR_RIGHT\")")
    ctx:Line("  GameTooltip:SetItemByID(self.itemID)")
    ctx:Line("  GameTooltip:Show()")
    ctx:Line("end)")
    ctx:Line(v .. ":SetScript(\"OnLeave\", GameTooltip_Hide)")
  end,
})

------------------------------------------------------------------------
-- Model: a character in 3D (you, your target...)
------------------------------------------------------------------------
Define({
  key = "Model", label = "Model", icon = "Interface\\Icons\\Achievement_Character_Human_Male", w = 160, h = 200,
  tip = "A character in 3D: you, your target, your pet... (a unit name like player or target).",
  props = {
    { key = "unit", label = "Unit", kind = "text", default = "player", tip = "player, target, pet, focus, party1..." },
    { key = "facing", label = "Turned (degrees)", kind = "number", default = 0 },
  },
  build = function(parent)
    local ok, f = pcall(CreateFrame, "PlayerModel", nil, parent)
    if not ok or not f then f = CreateFrame("Frame", nil, parent) end
    return f
  end,
  apply = function(f, node)
    if f.SetUnit then pcall(f.SetUnit, f, P(node, "unit") or "player") end
    if f.SetFacing then pcall(f.SetFacing, f, math.rad(tonumber(P(node, "facing")) or 0)) end
  end,
  emit = function(ctx, node, v, parent)
    ctx:Line(("local %s = CreateFrame(\"PlayerModel\", %s, %s)"):format(v, ctx:GlobalName(node), parent))
    ctx:Line(v .. ":SetUnit(" .. Quote(P(node, "unit") or "player") .. ")")
    local face = tonumber(P(node, "facing")) or 0
    if face ~= 0 then ctx:Line(v .. ":SetFacing(math.rad(" .. N(face) .. "))") end
  end,
})

------------------------------------------------------------------------
-- Paperdoll: the gear slots around a 3D model, like the character sheet
------------------------------------------------------------------------
local DOLL_LEFT = { 1, 2, 3, 15, 5, 4, 19, 9 }     -- head, neck, shoulder, back, chest, shirt, tabard, wrist
local DOLL_RIGHT = { 10, 6, 7, 8, 11, 12, 13, 14 } -- hands, waist, legs, feet, rings, trinkets
local DOLL_BOTTOM = { 16, 17, 18 }                 -- main hand, off hand, ranged
local EMPTY_SLOT = "Interface\\PaperDoll\\UI-Backpack-EmptySlot"
local function DollSize(node) return math.max(16, math.min(40, tonumber(P(node, "slot")) or 30)) end
Define({
  key = "PaperDoll", label = "Paperdoll", icon = "Interface\\Icons\\INV_Chest_Plate06", w = 240, h = 300,
  tip = "The character sheet's gear slots around a 3D model: what's equipped, with each item's tooltip when you point at it.",
  props = {
    { key = "unit", label = "Unit", kind = "text", default = "player", tip = "player (or target / party1 when you can see their gear)." },
    { key = "slot", label = "Slot size", kind = "number", default = 30 },
    { key = "model", label = "Show the model", kind = "bool", default = true },
  },
  build = function(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.slots = {}
    local ok, m = pcall(CreateFrame, "PlayerModel", nil, f)
    f.model = ok and m or CreateFrame("Frame", nil, f)
    local all = {}
    for _, id in ipairs(DOLL_LEFT) do all[#all + 1] = id end
    for _, id in ipairs(DOLL_RIGHT) do all[#all + 1] = id end
    for _, id in ipairs(DOLL_BOTTOM) do all[#all + 1] = id end
    for _, id in ipairs(all) do
      local b = CreateFrame("Button", nil, f)
      b.icon = b:CreateTexture(nil, "ARTWORK")
      b.icon:SetAllPoints()
      b.slotID = id
      b:SetScript("OnEnter", function(self)
        if not TestMode() then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GameTooltip.SetInventoryItem then GameTooltip:SetInventoryItem(f.unit or "player", self.slotID) end
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      f.slots[id] = b
    end
    return f
  end,
  apply = function(f, node)
    local s = DollSize(node)
    local w, h = node.w or 240, node.h or 300
    f.unit = P(node, "unit") or "player"
    for i, id in ipairs(DOLL_LEFT) do local b = f.slots[id]; b:ClearAllPoints(); b:SetSize(s, s); b:SetPoint("TOPLEFT", 0, -(i - 1) * (s + 2)) end
    for i, id in ipairs(DOLL_RIGHT) do local b = f.slots[id]; b:ClearAllPoints(); b:SetSize(s, s); b:SetPoint("TOPRIGHT", 0, -(i - 1) * (s + 2)) end
    for i, id in ipairs(DOLL_BOTTOM) do
      local b = f.slots[id]
      b:ClearAllPoints()
      b:SetSize(s, s)
      b:SetPoint("BOTTOM", (i - 2) * (s + 4), 0)
    end
    for id, b in pairs(f.slots) do
      local tex = GetInventoryItemTexture and GetInventoryItemTexture(f.unit, id)
      b.icon:SetTexture(tex or EMPTY_SLOT)
    end
    f.model:ClearAllPoints()
    f.model:SetPoint("TOPLEFT", s + 6, 0)
    f.model:SetPoint("BOTTOMRIGHT", -(s + 6), s + 6)
    f.model:SetShown(P(node, "model") and true or false)
    if f.model.SetUnit then pcall(f.model.SetUnit, f.model, f.unit) end
  end,
  emit = function(ctx, node, v, parent)
    local s = DollSize(node)
    ctx:Line(("local %s = CreateFrame(\"Frame\", %s, %s)"):format(v, ctx:GlobalName(node), parent))
    ctx:Line(v .. ".unit = " .. Quote(P(node, "unit") or "player"))
    if P(node, "model") then
      ctx:Line(v .. ".model = CreateFrame(\"PlayerModel\", nil, " .. v .. ")")
      ctx:Line(v .. ".model:SetPoint(\"TOPLEFT\", " .. (s + 6) .. ", 0)")
      ctx:Line(v .. ".model:SetPoint(\"BOTTOMRIGHT\", -" .. (s + 6) .. ", " .. (s + 6) .. ")")
      ctx:Line(v .. ".model:SetUnit(" .. v .. ".unit)")
    end
    ctx:Line(v .. ".slots = {}")
    ctx:Line("-- the gear slots: left column, right column, weapons at the bottom")
    ctx:Line("local function MakeSlot(id, point, x, y)")
    ctx:Line("  local b = CreateFrame(\"Button\", nil, " .. v .. ")")
    ctx:Line("  b:SetSize(" .. s .. ", " .. s .. ")")
    ctx:Line("  b:SetPoint(point, x, y)")
    ctx:Line("  b.icon = b:CreateTexture(nil, \"ARTWORK\")")
    ctx:Line("  b.icon:SetAllPoints()")
    ctx:Line("  b.icon:SetTexture(GetInventoryItemTexture(" .. v .. ".unit, id) or \"Interface\\\\PaperDoll\\\\UI-Backpack-EmptySlot\")")
    ctx:Line("  b:SetScript(\"OnEnter\", function(self)")
    ctx:Line("    GameTooltip:SetOwner(self, \"ANCHOR_RIGHT\")")
    ctx:Line("    GameTooltip:SetInventoryItem(" .. v .. ".unit, id)")
    ctx:Line("    GameTooltip:Show()")
    ctx:Line("  end)")
    ctx:Line("  b:SetScript(\"OnLeave\", GameTooltip_Hide)")
    ctx:Line("  " .. v .. ".slots[id] = b")
    ctx:Line("end")
    ctx:Line("for i, id in ipairs({ 1, 2, 3, 15, 5, 4, 19, 9 }) do MakeSlot(id, \"TOPLEFT\", 0, -(i - 1) * " .. (s + 2) .. ") end")
    ctx:Line("for i, id in ipairs({ 10, 6, 7, 8, 11, 12, 13, 14 }) do MakeSlot(id, \"TOPRIGHT\", 0, -(i - 1) * " .. (s + 2) .. ") end")
    ctx:Line("for i, id in ipairs({ 16, 17, 18 }) do MakeSlot(id, \"BOTTOM\", (i - 2) * " .. (s + 4) .. ", 0) end")
  end,
})

EXPORT_HELPERS = {
  ListPick = table.concat({
    "-- A scroll list's rows can be clicked: the row lights up, list.picked is its text, list.OnPick(text, row) runs",
    "local function MakeListPick(list)",
    "  local hl = list.content:CreateTexture(nil, \"BACKGROUND\")",
    "  hl:SetColorTexture(1, 0.82, 0, 0.18)",
    "  hl:Hide()",
    "  list.content:EnableMouse(true)",
    "  list.content:SetScript(\"OnMouseDown\", function(self)",
    "    local rows = { self:GetChildren() }",
    "    for _, r in ipairs({ self:GetRegions() }) do if r ~= hl and r.GetText then rows[#rows + 1] = r end end",
    "    for _, row in ipairs(rows) do",
    "      if row:IsShown() and row:IsMouseOver() then",
    "        hl:ClearAllPoints()",
    "        hl:SetPoint(\"TOPLEFT\", row, \"TOPLEFT\", -2, 1)",
    "        hl:SetPoint(\"BOTTOMRIGHT\", row, \"BOTTOMRIGHT\", 2, -1)",
    "        hl:Show()",
    "        list.picked = row.GetText and row:GetText() or \"\"",
    "        if list.OnPick then list.OnPick(list.picked, row) end",
    "        return",
    "      end",
    "    end",
    "  end)",
    "end",
    "",
  }, "\n"),
  Dropdown = [[
-- A dropdown: a button showing the choice; clicking it opens the list.
local function MakeDropdown(parent, choices, picked, onPick)
  local box = CreateFrame("Button", nil, parent, "BackdropTemplate")
  box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
  box:SetBackdropColor(0.05, 0.05, 0.06, 0.95)
  box:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
  box.value = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  box.value:SetPoint("LEFT", 8, 0)
  box.value:SetPoint("RIGHT", -22, 0)
  box.value:SetJustifyH("LEFT")
  local arrow = box:CreateTexture(nil, "OVERLAY")
  arrow:SetSize(16, 16)
  arrow:SetPoint("RIGHT", -4, 0)
  arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
  local list = CreateFrame("Frame", nil, box, "BackdropTemplate")
  list:SetBackdrop(box:GetBackdrop())
  list:SetBackdropColor(0.05, 0.05, 0.06, 0.98)
  list:SetFrameStrata("DIALOG")
  list:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, 2)
  list:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", 0, 2)
  list:SetHeight(#choices * 18 + 8)
  list:Hide()
  function box:SetChoice(i)
    self.picked = i
    self.value:SetText(choices[i] or "")
  end
  for i, choice in ipairs(choices) do
    local row = CreateFrame("Button", nil, list)
    row:SetHeight(18)
    row:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 18)
    row:SetPoint("TOPRIGHT", -4, -4 - (i - 1) * 18)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("LEFT", 6, 0)
    text:SetText(choice)
    row:SetScript("OnClick", function()
      box:SetChoice(i)
      list:Hide()
      if onPick then onPick(choice, i) end
      if box.OnPick then box.OnPick(choice, i) end
    end)
  end
  box:SetScript("OnClick", function() list:SetShown(not list:IsShown()) end)
  box:SetChoice(picked or 1)
  return box
end
]],
  Tabs = [[
-- Tabs: buttons along the top, one page per tab (box.pages[i]).
local function MakeTabs(parent, names)
  local box = CreateFrame("Frame", nil, parent)
  box.body = CreateFrame("Frame", nil, box, "BackdropTemplate")
  box.body:SetPoint("TOPLEFT", 0, -26)
  box.body:SetPoint("BOTTOMRIGHT")
  box.pages, box.tabs = {}, {}
  function box:Select(index)
    for i, page in ipairs(self.pages) do
      page:SetShown(i == index)
      self.tabs[i].text:SetTextColor(i == index and 1 or 0.75, i == index and 0.82 or 0.75, i == index and 0 or 0.75)
      self.tabs[i]:SetBackdropBorderColor(i == index and 1 or 0.45, i == index and 0.82 or 0.45, i == index and 0 or 0.45, 1)
    end
  end
  local x = 6
  for i, name in ipairs(names) do
    local tab = CreateFrame("Button", nil, box, "BackdropTemplate")
    tab:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    tab:SetBackdropColor(0.06, 0.06, 0.07, 0.95)
    tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tab.text:SetPoint("CENTER")
    tab.text:SetText(name)
    tab:SetSize(math.max(60, #name * 7 + 20), 24)
    tab:SetPoint("BOTTOMLEFT", box.body, "TOPLEFT", x, -2)
    x = x + tab:GetWidth() + 2
    tab:SetScript("OnClick", function() box:Select(i) end)
    box.tabs[i] = tab
    local page = CreateFrame("Frame", nil, box.body)
    page:SetAllPoints()
    box.pages[i] = page
  end
  box:Select(1)
  return box
end
]],
}

ns.stamps = ns.stamps or {}
ns.stamps["Core/Types.lua"] = VERSION
