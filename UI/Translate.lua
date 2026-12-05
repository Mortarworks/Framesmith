-- Framesmith by generalwrex. Created 2026-12-03.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/Translate.lua
-- Translations (/fsm translate, File > Translations): every text in the design (labels, buttons,
-- checkboxes, window titles, slider labels) next to a box for the same text in the language you
-- pick. Kept per element (node.tr[locale][prop]); the export switches each one when the player's
-- game is in that language (GetLocale), and English stays when there's no translation.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

LOCALES = { "deDE", "frFR", "esES", "esMX", "itIT", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
LOCALE_NAMES = { deDE = "German", frFR = "French", esES = "Spanish (Spain)", esMX = "Spanish (Mexico)", itIT = "Italian",
  ptBR = "Portuguese", ruRU = "Russian", koKR = "Korean", zhCN = "Chinese (simplified)", zhTW = "Chinese (traditional)" }

-- the texts that can be translated, per element type
local TEXTS = { Label = { "text" }, Button = { "text" }, Checkbox = { "text" }, Window = { "title" }, Slider = { "label" } }

---Every translatable text in the project: { node, prop, english }
function TranslatableTexts(p)
  p = p or project
  local list = {}
  local ids = {}
  for id in pairs(p.nodes) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local n = p.nodes[id]
    for _, prop in ipairs(TEXTS[n.type] or {}) do
      local v = Prop(n, prop)
      if type(v) == "string" and v ~= "" then list[#list + 1] = { node = n, prop = prop, english = v } end
    end
  end
  return list
end

function SetTranslation(node, locale, prop, text)
  Edit("translate " .. node.name, function()
    node.tr = node.tr or {}
    node.tr[locale] = node.tr[locale] or {}
    node.tr[locale][prop] = (text ~= "" and text) or nil
    if not next(node.tr[locale]) then node.tr[locale] = nil end
    if not next(node.tr) then node.tr = nil end
  end)
end

---The export's translation lines: one block per language
function TranslationLines(ctx, p)
  local by = {}
  for _, item in ipairs(TranslatableTexts(p)) do
    for loc, t in pairs(item.node.tr or {}) do
      local text = t[item.prop]
      if text then
        by[loc] = by[loc] or {}
        local var = ctx:VarOf(item.node)
        local n = item.node
        local line
        if n.type == "Checkbox" then line = var .. ".label:SetText(" .. Quote(text) .. ")"
        elseif n.type == "Slider" then line = var .. ".label:SetText(" .. Quote(text) .. ")"
        elseif n.type == "Window" then
          line = (Prop(n, "template") == "BasicFrameTemplateWithInset" and (var .. ".TitleText:SetText(") or (var .. ":SetTitle(")) .. Quote(text) .. ")"
        else line = var .. ":SetText(" .. Quote(text) .. ")" end
        by[loc][#by[loc] + 1] = line
      end
    end
  end
  local locs = {}
  for loc in pairs(by) do locs[#locs + 1] = loc end
  if #locs == 0 then return {} end
  table.sort(locs)
  local out = { "-- Translations (the game's language; English otherwise)", "local LOCALE = GetLocale()" }
  for i, loc in ipairs(locs) do
    out[#out + 1] = (i == 1 and "if" or "elseif") .. " LOCALE == " .. Quote(loc) .. " then"
    for _, l in ipairs(by[loc]) do out[#out + 1] = "  " .. l end
  end
  out[#out + 1] = "end"
  return out
end

local win
local ROW_H = 26

function RefreshTranslate()
  if not (win and win:IsShown() and project) then return end
  local loc = db.translateLocale or "deDE"
  win.locale:SetText((LOCALE_NAMES[loc] or loc) .. " (" .. loc .. ")")
  local list = TranslatableTexts()
  local done = 0
  for i, item in ipairs(list) do
    local r = win.rows[i]
    if not r then
      r = CreateFrame("Frame", nil, win.list)
      r:SetHeight(ROW_H)
      r.bg = r:CreateTexture(nil, "BACKGROUND")
      r.bg:SetAllPoints()
      r.name = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
      r.name:SetPoint("LEFT", 4, 0)
      r.name:SetWidth(90)
      r.name:SetJustifyH("LEFT")
      r.name:SetWordWrap(false)
      r.en = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      r.en:SetPoint("LEFT", r.name, "RIGHT", 6, 0)
      r.en:SetWidth(170)
      r.en:SetJustifyH("LEFT")
      r.en:SetWordWrap(false)
      r.field = TextField(r, 200, function(text) if r.item then SetTranslation(r.item.node, db.translateLocale or "deDE", r.item.prop, text) end end)
      r.field:SetPoint("LEFT", r.en, "RIGHT", 10, 0)
      r.field:SetPoint("RIGHT", -6, 0)
      win.rows[i] = r
    end
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    r:SetPoint("RIGHT", win.list, "RIGHT", 0, 0)
    r.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.03 or 0)
    r.item = item
    r.name:SetText(item.node.name)
    r.en:SetText(item.english)
    local t = item.node.tr and item.node.tr[loc] and item.node.tr[loc][item.prop]
    if t then done = done + 1 end
    r.field:Set(t or "")
    r:Show()
  end
  for i = #list + 1, #win.rows do win.rows[i]:Hide() end
  win.list:SetHeight(math.max(1, #list * ROW_H))
  win.count:SetText(done .. " of " .. #list .. " translated")
  win.empty:SetShown(#list == 0)
end

local function Build()
  local p = Panel("FramesmithTranslate", { title = "Translations", w = 520, h = 400, key = "translate", resizable = true, minW = 460, minH = 220, maxW = 1000, maxH = 1000, strata = TOOL_STRATA })
  p.solid = true
  SkinPanel(p)
  CloseOnEscape(p)
  local lab = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  lab:SetPoint("TOPLEFT", 16, -34)
  lab:SetText("Language")
  p.locale = FlatButton(p, "German", 170, { 1, 0.82, 0 }, function(self)
    local items = { { title = true, text = "Translate into" } }
    for _, loc in ipairs(LOCALES) do
      items[#items + 1] = { text = (LOCALE_NAMES[loc] or loc) .. " (" .. loc .. ")", checked = (db.translateLocale or "deDE") == loc,
        func = function() db.translateLocale = loc; RefreshTranslate() end }
    end
    ShowMenu(self, items)
  end, "Language", "Which language you're typing in. Each one is kept on its own.", 22)
  p.locale:SetPoint("LEFT", lab, "RIGHT", 8, 0)
  p.count = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.count:SetPoint("LEFT", p.locale, "RIGHT", 12, 0)
  local head = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  head:SetPoint("TOPLEFT", 16, -62)
  head:SetText("Element               English                                         Translation (Enter to keep it)")
  local scroll, list = ScrollArea(p)
  scroll:SetPoint("TOPLEFT", 10, -78)
  scroll:SetPoint("BOTTOMRIGHT", -28, 24) -- (above the resize grip)
  list:SetWidth(480)
  scroll:HookScript("OnSizeChanged", function(_, sw) if sw and sw > 0 then list:SetWidth(sw) end end)
  p.list, p.rows = list, {}
  p.empty = list:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.empty:SetPoint("TOPLEFT", 6, -6)
  p.empty:SetText("No texts yet: add labels, buttons, checkboxes or windows.")
  p:HookScript("OnShow", RefreshTranslate)
  OnChanged(function(what) if what ~= "drag" and p:IsShown() then RefreshTranslate() end end)
  win = p
  return p
end

function ShowTranslate()
  EnsureProject()
  local p = win or Build()
  p:Show()
  p:Raise()
  RefreshTranslate()
  return p
end
function TranslateFrame() return win end

ns.stamps = ns.stamps or {}
ns.stamps["UI/Translate.lua"] = VERSION
