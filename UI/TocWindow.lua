-- Framesmith by generalwrex. Created 2026-12-03.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/TocWindow.lua
-- The toc window (/fsm toc, or Export > Addon: .toc > Edit the .toc): every field of the exported
-- addon's .toc, filled in for you, with ready-made toc templates and the .toc it makes beside it.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local win
local LABEL_W = 110

local function Row(parent)
  local r = CreateFrame("Frame", nil, parent)
  r:SetHeight(24)
  r:EnableMouse(true)
  r.label = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  r.label:SetPoint("LEFT", 2, 0)
  r.label:SetWidth(LABEL_W)
  r.label:SetJustifyH("LEFT")
  r.label:SetWordWrap(false)
  r.field = TextField(r, 200, function(text) if r.commit then r.commit(text) end end)
  r.field:SetPoint("LEFT", LABEL_W + 8, 0)
  r.field:SetPoint("RIGHT", -4, 0)
  r.icon = IconButton(r, 22, nil, function() if r.pick then r.pick() end end, "Pick an icon", "Opens the icon picker.")
  r.icon:SetPoint("LEFT", LABEL_W + 2, 0)
  r.choice = SmallButton(r, "", 200, function(self) if r.click then r.click(self) end end, nil, nil, 20)
  r.choice:SetPoint("LEFT", LABEL_W + 2, 0)
  r.choice:SetPoint("RIGHT", -4, 0)
  r.toggle = CreateFrame("Button", nil, r)
  r.toggle:SetPoint("LEFT", LABEL_W + 2, 0)
  r.toggle:SetPoint("RIGHT", -4, 0)
  r.toggle:SetHeight(18)
  r.toggle.text = r.toggle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.toggle.text:SetPoint("LEFT", 4, 0)
  local hl = r.toggle:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 1, 1, 0.08)
  r.toggle:SetScript("OnClick", function() if r.click then r.click() end end)
  r:SetScript("OnEnter", function(self)
    if not self.tip then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(self.label:GetText())
    GameTooltip:AddLine(self.tip, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", GameTooltip_Hide)
  return r
end

local function Build()
  local w = Panel("FramesmithToc", { title = "Addon .toc", w = 760, h = 560, key = "toc", resizable = true, minW = 680, minH = 420, maxW = 1400, maxH = 1100, strata = TOOL_STRATA })
  w.solid = true
  SkinPanel(w)
  CloseOnEscape(w)
  w.templates = SmallButton(w, "Start from a template", 170, function(self)
    local items = { { title = true, text = "Fills in the usual fields for:" } }
    for _, t in ipairs(TOC_TEMPLATES) do
      items[#items + 1] = { text = t.label, tip = t.tip, func = function() ApplyTocTemplate(project, t.key); w.Refresh() end }
    end
    ShowMenu(self, items)
  end, "Toc templates", "Ready-made settings for a kind of addon: simple, account + character data, for CurseForge, a plugin, a library, a development tool.")
  w.templates:SetPoint("TOPLEFT", 14, -28)
  w.reset = SmallButton(w, "Fill in again", 110, function() ResetToc(project); w.Refresh() end,
    "Fill in again", "Every field back to what Framesmith fills in for you (Ctrl+Z undoes it).")
  w.reset:SetPoint("LEFT", w.templates, "RIGHT", 4, 0)
  w.exportB = SmallButton(w, "Export the addon", 130, function() ShowExport("toc") end, "Export the addon", "The Export window with this .toc and the addon's .lua.")
  w.exportB:SetPoint("LEFT", w.reset, "RIGHT", 4, 0)

  local scroll, content = ScrollArea(w)
  scroll:SetPoint("TOPLEFT", 12, -58)
  scroll:SetPoint("BOTTOMLEFT", 12, 14)
  scroll:SetWidth(370)
  content:SetWidth(360)
  w.content = content
  w.rows = {}

  local previewLabel = w:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  previewLabel:SetPoint("TOPLEFT", 410, -60)
  previewLabel:SetText("The .toc it makes")
  local pscroll = CreateFrame("ScrollFrame", nil, w, "UIPanelScrollFrameTemplate")
  pscroll:SetPoint("TOPLEFT", 410, -78)
  pscroll:SetPoint("BOTTOMRIGHT", -32, 14)
  local preview = CreateFrame("EditBox", nil, pscroll)
  preview:SetMultiLine(true)
  preview:SetAutoFocus(false)
  preview:SetFontObject("ChatFontNormal")
  preview:SetWidth(300)
  preview:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  -- read only: typing in it puts the .toc back (never while we set it ourselves)
  preview:SetScript("OnTextChanged", function(self, user)
    if user and not w.settingPreview then w.settingPreview = true; self:SetText(BuildToc(project)); w.settingPreview = nil end
  end)
  pscroll:SetScrollChild(preview)
  pscroll:HookScript("OnSizeChanged", function(_, sw) if sw and sw > 0 then preview:SetWidth(sw) end end)
  w.preview = preview

  function w.Refresh()
    if not (w:IsShown() and project) then return end
    w.title:SetText("Addon .toc: " .. project.name)
    local y, i = 0, 0
    for _, f in ipairs(TOC_FIELDS) do
      if not (f.advanced and IsSimple()) then
        i = i + 1
        local r = w.rows[i] or Row(content)
        w.rows[i] = r
        r.label:SetText(f.label)
        r.tip = f.tip
        local v = TocValue(project, f.key)
        r.field:SetShown(f.kind == "text" or f.kind == "texture")
        r.icon:SetShown(f.kind == "texture")
        r.choice:SetShown(f.kind == "choice")
        r.toggle:SetShown(f.kind == "bool")
        r.field:ClearAllPoints()
        r.field:SetPoint("LEFT", LABEL_W + (f.kind == "texture" and 32 or 8), 0)
        r.field:SetPoint("RIGHT", -4, 0)
        r.commit = function(text) SetTocValue(project, f.key, f.kind == "texture" and (tonumber(text) or text) or text); w.Refresh() end
        r.pick = function() ShowIconPicker(function(tex) SetTocValue(project, f.key, tex); w.Refresh() end, v ~= "" and v or nil) end
        r.click = function(owner)
          if f.kind == "bool" then SetTocValue(project, f.key, not v); w.Refresh() return end
          local items = {}
          for _, c in ipairs(f.choices) do
            items[#items + 1] = { text = c == "" and "(none)" or c, checked = c == v, func = function() SetTocValue(project, f.key, c); w.Refresh() end }
          end
          ShowMenu(owner, items)
        end
        if f.kind == "text" or f.kind == "texture" then r.field:Set(v or "") end
        if f.kind == "texture" then
          -- none picked: a faded question mark (an empty texture draws white)
          local empty = v == nil or v == ""
          r.icon.icon:SetTexture(empty and "Interface\\Icons\\INV_Misc_QuestionMark" or (tonumber(v) or v))
          r.icon.icon:SetAlpha(empty and 0.3 or 1)
        end
        if f.kind == "choice" then r.choice:SetText((v == nil or v == "") and "(none)" or v) end
        if f.kind == "bool" then r.toggle.text:SetText(v and "|cff40ff40on|r" or "|cff808080off|r") end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -y)
        r:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -y)
        r:Show()
        y = y + 26
      end
    end
    for k = i + 1, #w.rows do w.rows[k]:Hide() end
    content:SetHeight(y + 4)
    w.settingPreview = true
    preview:SetText(BuildToc(project))
    w.settingPreview = nil
  end
  w:HookScript("OnShow", w.Refresh)
  OnChanged(function(what) if what ~= "drag" and what ~= "select" and w:IsShown() then w.Refresh() end end)
  win = w
  return w
end

function ShowToc()
  EnsureProject()
  local w = win or Build()
  w:Show()
  w:Raise()
  w.Refresh()
  return w
end
function ToggleToc() if win and win:IsShown() then win:Hide() else ShowToc() end end
function TocFrame() return win end

ns.stamps = ns.stamps or {}
ns.stamps["UI/TocWindow.lua"] = VERSION
