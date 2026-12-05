-- Framesmith by generalwrex. Created 2026-12-03.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/TocWindow.lua
-- The toc window (/fsm toc, .toc on the toolbar, or Export > Edit the .toc): at the top, your
-- addon the way the game's AddOns list will show it; under it every .toc field, grouped, filled
-- in for you; on the right the .toc file itself with its lines colored. Ready-made toc templates.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local win
local LABEL_W = 108
local LEFT_W = 400

-- The fields, grouped the way you think about them
local SECTIONS = {
  { "Basics", { "Title", "Notes", "Author", "Version", "Interface" } },
  { "Your addon", { "Folder", "Slash", "IconTexture", "Shown", "Minimap", "Compartment" } },
  { "Saved data", { "SavedVariables", "SavedVariablesPerCharacter" } },
  { "In the AddOns list", { "Category", "X-License", "DefaultState" } },
  { "More saved data", { "SavedVariablesMachine" }, true },
  { "AddOns list, more", { "Group", "IconAtlas" }, true },
  { "Loading", { "Dependencies", "OptionalDeps", "LoadOnDemand", "LoadWith", "LoadManagers", "LoadFirst", "AllowLoad", "AllowLoadGameType", "OnlyBetaAndPTR" }, true },
  { "Translations", { "TitleLocales", "NotesLocales", "X-Localizations" }, true },
  { "Sites and credits", { "X-Website", "X-Curse-Project-ID", "X-Wago-ID", "X-WoWI-ID", "X-Email", "X-Credits", "X-Date" }, true },
  { "Anything else", { "Files", "Extra", "Publish" }, true },
}

local function Row(parent)
  local r = CreateFrame("Frame", nil, parent)
  r:SetHeight(26)
  r:EnableMouse(true)
  r.stripe = r:CreateTexture(nil, "BACKGROUND")
  r.stripe:SetAllPoints()
  themed.stripes[r.stripe] = true
  r.label = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  r.label:SetPoint("LEFT", 8, 0)
  r.label:SetWidth(LABEL_W)
  r.label:SetJustifyH("LEFT")
  r.label:SetWordWrap(false)
  r.field = TextField(r, 200, function(text) if r.commit then r.commit(text) end end)
  -- the file and the card follow what you type, before Enter
  r.field:HookScript("OnTextChanged", function(self, user) if user and r.onLive then Safely("toc live", r.onLive, self:GetText() or "") end end)
  r.field:SetPoint("LEFT", LABEL_W + 14, 0)
  r.field:SetPoint("RIGHT", -8, 0)
  r.icon = IconButton(r, 22, nil, function() if r.pick then r.pick() end end, "Pick an icon", "Opens the icon picker.")
  r.icon:SetPoint("LEFT", LABEL_W + 8, 0)
  r.choice = SmallButton(r, "", 200, function(self) if r.click then r.click(self) end end, nil, nil, 20)
  r.choice:SetPoint("LEFT", LABEL_W + 8, 0)
  r.choice:SetPoint("RIGHT", -8, 0)
  -- on / off as a little pill
  r.toggle = CreateFrame("Button", nil, r, BackdropTemplateMixin and "BackdropTemplate" or nil)
  r.toggle:SetPoint("LEFT", LABEL_W + 8, 0)
  r.toggle:SetSize(54, 18)
  if r.toggle.SetBackdrop then r.toggle:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 }) end
  r.toggle.text = r.toggle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.toggle.text:SetPoint("CENTER")
  r.toggle:SetScript("OnClick", function() if r.click then r.click() end end)
  r.hint = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.hint:SetPoint("LEFT", r.toggle, "RIGHT", 8, 0)
  r.hint:SetPoint("RIGHT", -8, 0)
  r.hint:SetJustifyH("LEFT")
  r.hint:SetWordWrap(false)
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

-- The .toc text with its parts colored: ## and the key gold, the value light, file lines blue
local function ColoredToc(text)
  local out, n = {}, 0
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do
    n = n + 1
    local shown = line:gsub("|", "||")
    local key, value = shown:match("^(##%s*[^:]+:)%s?(.*)$")
    if key then shown = "|cffe0b44a" .. key .. "|r |cffe8e6df" .. value .. "|r"
    elseif shown:match("^#") then shown = "|cff6f7a6a" .. shown .. "|r"
    elseif shown ~= "" then shown = "|cff8fc4ff" .. shown .. "|r" end
    out[n] = shown
  end
  if out[#out] == "" then out[#out] = nil end
  return table.concat(out, "\n"), #out
end

local function Build()
  local w = Panel("FramesmithToc", { title = "Addon .toc", w = 840, h = 600, key = "toc", resizable = true, minW = 760, minH = 460, maxW = 1400, maxH = 1100, strata = TOOL_STRATA })
  w.solid = true
  SkinPanel(w)
  CloseOnEscape(w)

  -- your addon the way the AddOns list will show it
  local card = CreateFrame("Frame", nil, w, BackdropTemplateMixin and "BackdropTemplate" or nil)
  card:SetPoint("TOPLEFT", 14, -30)
  card:SetSize(LEFT_W, 68)
  if card.SetBackdrop then
    card:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    card:SetBackdropColor(0.05, 0.05, 0.06, 0.9)
    card:SetBackdropBorderColor(0.88, 0.7, 0.29, 0.55)
  end
  card.icon = card:CreateTexture(nil, "ARTWORK")
  card.icon:SetSize(44, 44)
  card.icon:SetPoint("LEFT", 12, 0)
  card.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  card.title = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  card.title:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 10, -2)
  card.title:SetPoint("RIGHT", -12, 0)
  card.title:SetJustifyH("LEFT")
  card.title:SetWordWrap(false)
  card.notes = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  card.notes:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -3)
  card.notes:SetPoint("RIGHT", -12, 0)
  card.notes:SetJustifyH("LEFT")
  card.notes:SetWordWrap(false)
  card.meta = card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  card.meta:SetPoint("TOPLEFT", card.notes, "BOTTOMLEFT", 0, -3)
  card.meta:SetPoint("RIGHT", -12, 0)
  card.meta:SetJustifyH("LEFT")
  card.meta:SetWordWrap(false)
  TipOn(card, "In the AddOns list", "How the game's AddOns list will show your addon: its icon, title, notes, version and author.")
  w.card = card

  -- template and fill-in buttons under the card
  w.templates = SmallButton(w, "Start from a template", 160, function(self)
    local items = { { title = true, text = "Fills in the usual fields for:" } }
    for _, t in ipairs(TOC_TEMPLATES) do
      items[#items + 1] = { text = t.label, tip = t.tip, func = function() ApplyTocTemplate(project, t.key); w.Refresh() end }
    end
    ShowMenu(self, items)
  end, "Toc templates", "Ready-made settings for a kind of addon: simple, account + character data, for CurseForge, a plugin, a library, a development tool.")
  w.templates:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -8)
  w.reset = SmallButton(w, "Fill in again", 110, function() ResetToc(project); w.Refresh() end,
    "Fill in again", "Every field back to what Framesmith fills in for you (Ctrl+Z undoes it).")
  w.reset:SetPoint("LEFT", w.templates, "RIGHT", 4, 0)
  w.exportB = SmallButton(w, "Export", 80, function() ShowExport("toc") end, "Export the addon", "The Export window with this .toc and the addon's .lua.")
  w.exportB:SetPoint("LEFT", w.reset, "RIGHT", 4, 0)

  -- the fields
  local scroll, content = ScrollArea(w)
  scroll:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -38)
  scroll:SetPoint("BOTTOMLEFT", 14, 14)
  scroll:SetWidth(LEFT_W)
  content:SetWidth(LEFT_W - 24)
  w.content = content
  w.rows, w.heads = {}, {}

  -- the file
  local fileHead = w:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  fileHead:SetPoint("TOPLEFT", LEFT_W + 40, -32)
  w.fileHead = fileHead
  w.copy = SmallButton(w, "Copy", 64, function()
    ShowCopyBox(TocValue(project, "Folder") .. ".toc", "Ctrl+A, Ctrl+C. Save it as " .. TocValue(project, "Folder") .. ".toc in the addon's folder.", BuildToc(project))
  end, "Copy", "The .toc in a box to copy.", 20)
  w.copy:SetPoint("TOPRIGHT", -16, -28)
  -- type the .toc by hand: the file turns into a text box; Apply reads it back into the fields
  w.editB = SmallButton(w, "Edit", 64, function()
    if w.typing then w.ApplyTyped() else w.StartTyping() end
  end, "Edit the .toc as text", "Type or paste a whole .toc. Apply reads it back into the fields (lines it doesn't know go to More lines, extra files to More files).", 20)
  w.editB:SetPoint("RIGHT", w.copy, "LEFT", -4, 0)
  w.cancelB = SmallButton(w, CANCEL or "Cancel", 64, function() w.StopTyping() end, nil, nil, 20)
  w.cancelB:SetPoint("RIGHT", w.editB, "LEFT", -4, 0)
  w.cancelB:Hide()
  local file = CreateFrame("Frame", nil, w, BackdropTemplateMixin and "BackdropTemplate" or nil)
  file:SetPoint("TOPLEFT", LEFT_W + 36, -54)
  file:SetPoint("BOTTOMRIGHT", -14, 14)
  if file.SetBackdrop then
    file:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    file:SetBackdropColor(0.04, 0.045, 0.06, 1)
    file:SetBackdropBorderColor(0.2, 0.22, 0.28, 1)
  end
  local gutterBg = file:CreateTexture(nil, "BORDER")
  gutterBg:SetPoint("TOPLEFT", 1, -1)
  gutterBg:SetPoint("BOTTOMLEFT", 1, 1)
  gutterBg:SetWidth(30)
  gutterBg:SetColorTexture(0.08, 0.09, 0.12, 1)
  local fscroll = CreateFrame("ScrollFrame", nil, file, "UIPanelScrollFrameTemplate")
  fscroll:SetPoint("TOPLEFT", 4, -8)
  fscroll:SetPoint("BOTTOMRIGHT", -26, 8)
  local fcontent = CreateFrame("Frame", nil, fscroll)
  fcontent:SetSize(300, 100)
  fscroll:SetScrollChild(fcontent)
  fscroll:HookScript("OnSizeChanged", function(_, sw) if sw and sw > 0 then fcontent:SetWidth(sw) end end)
  w.lineNums = fcontent:CreateFontString(nil, "OVERLAY", "ChatFontNormal")
  w.lineNums:SetPoint("TOPLEFT", 0, 0)
  w.lineNums:SetWidth(22)
  w.lineNums:SetJustifyH("RIGHT")
  w.lineNums:SetJustifyV("TOP")
  w.lineNums:SetTextColor(0.4, 0.42, 0.48)
  w.fileText = fcontent:CreateFontString(nil, "OVERLAY", "ChatFontNormal")
  w.fileText:SetPoint("TOPLEFT", 34, 0)
  w.fileText:SetPoint("TOPRIGHT", 0, 0)
  w.fileText:SetJustifyH("LEFT")
  w.fileText:SetJustifyV("TOP")
  w.fileText:SetWordWrap(false)
  -- the game shows only the first line of a no-wrap text with line breaks in it, so the file is
  -- drawn one line per text (fileText keeps the whole thing, hidden, for copying and tests)
  w.fileText:SetAlpha(0)
  w.fileLines = {}
  w.fileContent = fcontent
  -- the typing box (over the file while editing)
  local tscroll = CreateFrame("ScrollFrame", nil, file, "UIPanelScrollFrameTemplate")
  tscroll:SetPoint("TOPLEFT", 4, -8)
  tscroll:SetPoint("BOTTOMRIGHT", -26, 8)
  -- line numbers in the same strip as the plain view, the typing box right of them
  local holder = CreateFrame("Frame", nil, tscroll)
  holder:SetSize(300, 100)
  local tnums = holder:CreateFontString(nil, "OVERLAY", "ChatFontNormal")
  tnums:SetPoint("TOPLEFT", 0, 0)
  tnums:SetWidth(22)
  tnums:SetJustifyH("RIGHT")
  tnums:SetJustifyV("TOP")
  tnums:SetTextColor(0.4, 0.42, 0.48)
  local measure = holder:CreateFontString(nil, "OVERLAY", "ChatFontNormal")
  measure:SetWordWrap(false)
  measure:Hide()
  local tbox = CreateFrame("EditBox", nil, holder)
  tbox:SetMultiLine(true)
  tbox:SetAutoFocus(false)
  tbox:SetFontObject("ChatFontNormal")
  tbox:SetPoint("TOPLEFT", 34, 0)
  tbox:SetWidth(266)
  tbox:SetMaxLetters(0)
  tbox:SetScript("OnEscapePressed", function() w.StopTyping() end)
  -- one number per line; a line too long for the box wraps, and the rows it wraps onto get none
  local function Numbers()
    local text = tbox:GetText() or ""
    local boxW = math.max(40, tbox:GetWidth() - 4)
    local lineH = (tnums.GetLineHeight and tnums:GetLineHeight()) or 14
    if not lineH or lineH <= 0 then lineH = 14 end
    local out, rows = {}, 0
    local k = 0
    for line in (text .. "\n"):gmatch("(.-)\n") do
      k = k + 1
      measure:SetText(line ~= "" and line or " ")
      local wrap = math.max(1, math.ceil((measure:GetStringWidth() or 0) / boxW))
      out[#out + 1] = tostring(k)
      for _ = 2, wrap do out[#out + 1] = " " end
      rows = rows + wrap
    end
    tnums:SetText(table.concat(out, "\n"))
    tnums:SetHeight(rows * lineH + 4)
    holder:SetHeight(math.max(40, rows * lineH + 10))
  end
  tbox:HookScript("OnTextChanged", function() Safely("toc numbers", Numbers) end)
  tscroll:SetScrollChild(holder)
  tscroll:HookScript("OnSizeChanged", function(_, sw)
    if sw and sw > 0 then holder:SetWidth(sw); tbox:SetWidth(sw - 34); Safely("toc numbers", Numbers) end
  end)
  w.typeNums = tnums
  tscroll:EnableMouse(true)
  tscroll:SetScript("OnMouseDown", function() tbox:SetFocus() end)
  tscroll:Hide()
  w.typeScroll, w.typeBox = tscroll, tbox

  function w.StartTyping()
    w.typing = true
    tbox:SetText(BuildToc(project))
    fscroll:Hide()
    tscroll:Show()
    w.editB:SetText("|cff40ff40Apply|r")
    w.cancelB:Show()
    tbox:SetFocus()
  end
  function w.StopTyping()
    w.typing = nil
    tbox:ClearFocus()
    tscroll:Hide()
    fscroll:Show()
    w.editB:SetText("Edit")
    w.cancelB:Hide()
  end
  function w.ApplyTyped()
    ParseTocText(project, tbox:GetText() or "")
    w.StopTyping()
    w.Refresh()
  end

  local function Heading2(i, text)
    local h = w.heads[i]
    if not h then h = Heading(content, text, LEFT_W - 24); w.heads[i] = h end
    h.fs:SetText(text)
    return h
  end

  function w.Refresh()
    if not (w:IsShown() and project) then return end
    w.title:SetText("Addon .toc: " .. project.name)
    -- the card
    local icon = TocValue(project, "IconTexture")
    local none = icon == nil or icon == ""
    card.icon:SetTexture(none and "Interface\\Icons\\INV_Misc_QuestionMark" or (tonumber(icon) or icon))
    card.icon:SetAlpha(none and 0.35 or 1)
    card.title:SetText(TocValue(project, "Title") or "")
    card.notes:SetText(TocValue(project, "Notes") or "")
    local ver = TocValue(project, "Version") or ""
    card.meta:SetText(("Version %s  ·  by %s  ·  %s"):format(ver ~= "" and ver or "?", TocValue(project, "Author") or "?",
      (TocValue(project, "Category") or "") ~= "" and TocValue(project, "Category") or "no category"))
    -- the fields, by section
    local y, i, hi = 0, 0, 0
    local stripe = 0
    for _, sec in ipairs(SECTIONS) do
      if not (sec[3] and IsSimple()) then
        hi = hi + 1
        local h = Heading2(hi, sec[1])
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", 0, -(y + (hi > 1 and 8 or 0)))
        h:Show()
        y = y + 22 + (hi > 1 and 8 or 0)
        for _, key in ipairs(sec[2]) do
          local f = TOC_BY_KEY[key]
          i = i + 1
          stripe = stripe + 1
          local r = w.rows[i] or Row(content)
          w.rows[i] = r
          r.label:SetText(f.label)
          r.tip = f.tip
          r.stripe:SetShown(stripe % 2 == 0)
          local v = TocValue(project, f.key)
          r.field:SetShown(f.kind == "text" or f.kind == "texture")
          r.icon:SetShown(f.kind == "texture")
          r.choice:SetShown(f.kind == "choice")
          r.toggle:SetShown(f.kind == "bool")
          r.hint:SetShown(f.kind == "bool")
          r.field:ClearAllPoints()
          r.field:SetPoint("LEFT", LABEL_W + (f.kind == "texture" and 38 or 14), 0)
          r.field:SetPoint("RIGHT", -8, 0)
          r.commit = function(text) SetTocValue(project, f.key, f.kind == "texture" and (tonumber(text) or text) or text); w.Refresh() end
          r.onLive = function(text) w.Preview(f.key, text) end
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
            local empty = v == nil or v == ""
            r.icon.icon:SetTexture(empty and "Interface\\Icons\\INV_Misc_QuestionMark" or (tonumber(v) or v))
            r.icon.icon:SetAlpha(empty and 0.3 or 1)
          end
          if f.kind == "choice" then r.choice:SetText((v == nil or v == "") and "(none)" or v) end
          if f.kind == "bool" then
            r.toggle.text:SetText(v and "on" or "off")
            if r.toggle.SetBackdropColor then
              if v then r.toggle:SetBackdropColor(0.16, 0.42, 0.2, 1); r.toggle:SetBackdropBorderColor(0.4, 0.9, 0.45, 1)
              else r.toggle:SetBackdropColor(0.1, 0.1, 0.12, 1); r.toggle:SetBackdropBorderColor(0.35, 0.35, 0.4, 1) end
            end
            r.hint:SetText(f.tip or "")
          end
          r:ClearAllPoints()
          r:SetPoint("TOPLEFT", 0, -y)
          r:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -y)
          r:Show()
          y = y + 27
        end
      end
    end
    for k = i + 1, #w.rows do w.rows[k]:Hide() end
    for k = hi + 1, #w.heads do w.heads[k]:Hide() end
    content:SetHeight(y + 6)
    w.RenderFile()
  end

  -- the card and the file, from the project's toc (Preview: with one field as typed, not saved yet)
  function w.Preview(key, text)
    project.toc = project.toc or {}
    local had, old = project.toc[key] ~= nil, project.toc[key]
    project.toc[key] = text
    local ok, err = pcall(w.RenderFile)
    if had then project.toc[key] = old else project.toc[key] = nil end
    if not ok then error(err, 0) end
  end

  function w.RenderFile()
    card.title:SetText(TocValue(project, "Title") or "")
    card.notes:SetText(TocValue(project, "Notes") or "")
    local ver = TocValue(project, "Version") or ""
    card.meta:SetText(("Version %s  ·  by %s  ·  %s"):format(ver ~= "" and ver or "?", TocValue(project, "Author") or "?",
      (TocValue(project, "Category") or "") ~= "" and TocValue(project, "Category") or "no category"))
    local folder = TocValue(project, "Folder")
    w.fileHead:SetText(folder .. ".toc")
    local colored, count = ColoredToc(BuildToc(project))
    w.fileText:SetText(colored)
    local lines = {}
    for line in (colored .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
    local nums = {}
    for k = 1, count do nums[k] = tostring(k) end
    w.lineNums:SetText(table.concat(nums, "\n"))
    -- explicit heights: the text grows down from the top, one line each
    local lineH = (w.fileText.GetLineHeight and w.fileText:GetLineHeight()) or 0
    if not lineH or lineH <= 0 then lineH = 14 end
    w.fileText:SetHeight(count * lineH + 4)
    for k = 1, math.max(#lines, #w.fileLines) do
      local fs = w.fileLines[k]
      if not fs and lines[k] then
        fs = w.fileContent:CreateFontString(nil, "OVERLAY", "ChatFontNormal")
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        w.fileLines[k] = fs
      end
      if fs then
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", w.fileContent, "TOPLEFT", 34, -(k - 1) * lineH)
        fs:SetPoint("TOPRIGHT", w.fileContent, "TOPRIGHT", 0, -(k - 1) * lineH)
        fs:SetHeight(lineH)
        fs:SetText(lines[k] or "")
        fs:SetShown(lines[k] ~= nil)
      end
    end
    w.lineNums:SetHeight(count * lineH + 4)
    w.fileContent:SetHeight(math.max(40, count * lineH + 10))
  end
  w:HookScript("OnShow", w.Refresh)
  w:HookScript("OnHide", function() if w.typing then w.StopTyping() end end)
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
