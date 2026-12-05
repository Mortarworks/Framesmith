-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/ExportWindow.lua
-- Export: your design as a .lua file to paste into your addon, as a whole starter addon (two
-- files), or as a design string to share. Copy with Ctrl+A, Ctrl+C. "Save for the Windows
-- companion" keeps it in saved data, and Framesmith Companion writes the files for you.
-- Import: paste any of those back in.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local exportWin, importWin
local TABS = {
  { "lua", "Lua file", "Paste it into one of your addon's .lua files. Change the names to your own if you like." },
  { "toc", "Addon: .toc", "A whole addon: make a folder in Interface\\AddOns named %s, save this as %s.toc in it..." },
  { "addonlua", "Addon: .lua", "...and this as %s.lua next to it. /reload, then %s shows it. (The companion also writes Design.lua: the design, for Import.)" },
  { "string", "Design string", "Share it anywhere: whoever pastes it into Framesmith's Import gets your design." },
}

local function CopyBox(parent)
  local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
  local box = CreateFrame("EditBox", nil, scroll)
  box:SetMultiLine(true)
  box:SetAutoFocus(false)
  box:SetFontObject("ChatFontNormal")
  box:SetWidth(560)
  box:SetMaxLetters(0)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  scroll:SetScrollChild(box)
  scroll:HookScript("OnSizeChanged", function(_, w) if w and w > 0 then box:SetWidth(w) end end)
  return scroll, box
end

local function BuildExport()
  local p = Panel("FramesmithExport", { title = "Export", w = 640, h = 500, key = "export", resizable = true, minW = 520, minH = 360, maxW = 1200, maxH = 1000, strata = TOOL_STRATA })
  p.solid = true
  SkinPanel(p)
  CloseOnEscape(p)
  p.tabs = {}
  local x = 14
  for _, t in ipairs(TABS) do
    local b = SmallButton(p, t[2], 120, function() p.which = t[1]; p.Refresh() end, nil, nil, 22)
    b:SetPoint("TOPLEFT", x, -28)
    x = x + 124
    b.key = t[1]
    p.tabs[#p.tabs + 1] = b
  end
  p.note = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  p.note:SetPoint("TOPLEFT", 16, -56)
  p.note:SetPoint("TOPRIGHT", -16, -56)
  p.note:SetJustifyH("LEFT")
  local scroll, box = CopyBox(p)
  scroll:SetPoint("TOPLEFT", 14, -78)
  scroll:SetPoint("BOTTOMRIGHT", -34, 76)
  p.box = box
  -- code options (Settings has them too)
  p.style = ToggleRow(p, "exportStyle", "Wrapped in a function", "On: everything is made by one Create... function that gives back the top parts. Off: plain lines, made right away.", function() p.Refresh() end, 190)
  p.style.get = function() return Settings().exportStyle == "function" end
  p.style.set = function(v) Settings().exportStyle = v and "function" or "plain" end
  p.style:Refresh()
  p.style:SetPoint("BOTTOMLEFT", 14, 44)
  p.comments = ToggleRow(p, "exportComments", "Comments", "A comment above each element saying what it is.", function() p.Refresh() end, 120)
  p.comments:SetPoint("LEFT", p.style, "RIGHT", 6, 0)
  p.design = ToggleRow(p, "exportDesign", "Design at the bottom", "The design as table text at the end of the code, so Import can read it back later. Safe to delete.", function() p.Refresh() end, 170)
  p.design:SetPoint("LEFT", p.comments, "RIGHT", 6, 0)
  p.selectAll = SmallButton(p, "Select all", 100, function() box:SetFocus(); box:HighlightText() end, "Select all", "Then Ctrl+C to copy.")
  p.selectAll:SetPoint("BOTTOMLEFT", 14, 12)
  p.companion = SmallButton(p, "Save for the Windows companion", 230, function()
    local folder = SaveForCompanion(project, (p.which == "toc" or p.which == "addonlua") and "addon" or "lua")
    Print(("Saved %s for Framesmith Companion. It writes the files after you /reload or log out."):format(folder))
    if not Companion() then Print("Framesmith Companion hasn't run on this PC yet. No companion? Copy the code instead, or /fsm companion to get it.") end
    p.Refresh()
  end, "Save for the Windows companion",
    "Keeps this export in Framesmith's saved data. The game writes saved data when you /reload or log out; then Framesmith Companion (a small Windows program) makes the addon folder for you. On the Addon tabs it saves the whole addon, otherwise the .lua file.")
  p.companion:SetPoint("LEFT", p.selectAll, "RIGHT", 6, 0)
  p.toCode = SmallButton(p, "Open in code window", 150, function()
    local text = p.box:GetText() or ""
    ShowCode(StripDesign(text))
  end, "Open in code window", "This code in the code window: edit it with colors and a live check, run it, or import its design back.")
  p.toCode:SetPoint("BOTTOMRIGHT", -24, 12)
  p.editToc = SmallButton(p, "Edit the .toc", 110, function() ShowToc() end, "Edit the .toc",
    "Every field of the addon's .toc (title, saved data, icon, category, dependencies...), with ready-made toc templates.")
  p.editToc:SetPoint("BOTTOMRIGHT", -24, 12)
  -- split into files: which file shows, and the Files window
  p.filesB = SmallButton(p, "Files...", 70, function() ShowFiles() end, "Files",
    "One .lua file, or split into files and folders (a file per window, the logic, startup).", 22)
  p.filesB:SetPoint("TOPRIGHT", -14, -28)
  p.filePick = SmallButton(p, "File", 190, function(self)
    local items = { { title = true, text = "Show which file" } }
    for _, path in ipairs(p.splitOrder or {}) do
      items[#items + 1] = { text = path, checked = path == p.splitFile, func = function() p.splitFile = path; p.Refresh() end }
    end
    ShowMenu(self, items)
  end, "File", "The addon is split into files: pick which one shows here.", 22)
  p.filePick:SetPoint("TOPRIGHT", -14, -52)
  p.filePick:Hide()
  -- what the companion is, and where to get it (a link to copy)
  p.what = SmallButton(p, "?", 22, function() ShowCompanionInfo() end, "What's this?",
    "What Framesmith Companion is, whether it's set up here, and where to get it.")
  p.what:SetPoint("LEFT", p.companion, "RIGHT", 2, 0)
  p.saved = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.saved:SetPoint("LEFT", p.what, "RIGHT", 8, 0)
  p.saved:SetWidth(100)
  p.saved:SetJustifyH("LEFT")
  p.saved:SetWordWrap(false)
  p.which = "lua"

  function p.Refresh()
    if not (p:IsShown() and project) then return end
    local folder = AddonFolderName(project)
    local slash = "/" .. folder:lower():gsub("[^%w]", "")
    local text, note
    if p.which == "lua" then text = ExportLua(project)
    elseif p.which == "toc" then text = ExportAddon(project).files[folder .. ".toc"]
    elseif p.which == "addonlua" then
      local a = ExportAddon(project)
      p.splitOrder = a.split and a.order or nil
      if a.split then
        if not (p.splitFile and a.files[p.splitFile]) then p.splitFile = a.order[1] end
        text = a.files[p.splitFile]
      else
        text = a.files[folder .. ".lua"]
      end
    else text = ShareString(project) end
    for _, t in ipairs(TABS) do if t[1] == p.which then note = t[3]:format(folder, folder, slash) end end
    if p.which == "addonlua" then
      note = p.splitOrder and ("Split into %d files: this is %s. Pick another with File. The companion writes them all."):format(#p.splitOrder, p.splitFile)
        or TABS[3][3]:format(folder, slash)
    end
    local picking = p.which == "addonlua" and p.splitOrder ~= nil
    p.filePick:SetShown(picking)
    if picking then p.filePick:SetText("File: " .. (p.splitFile or "?")) end
    -- the note makes room for the file button
    p.note:ClearAllPoints()
    p.note:SetPoint("TOPLEFT", 16, -56)
    p.note:SetPoint("TOPRIGHT", picking and -212 or -16, -56)
    p.note:SetText(note)
    p.box:SetText(text)
    p.title:SetText("Export: " .. project.name)
    for _, b in ipairs(p.tabs) do
      if b.key == p.which then b:LockHighlight() else b:UnlockHighlight() end
    end
    local codeTab = p.which ~= "string"
    p.style:SetShown(codeTab and p.which ~= "toc")
    p.comments:SetShown(codeTab and p.which ~= "toc")
    p.design:SetShown(codeTab and p.which ~= "toc")
    p.style:Refresh(); p.comments:Refresh(); p.design:Refresh()
    local e = db.exports and db.exports[folder]
    local wrote = db.written and db.written[folder]
    if wrote and e and wrote >= (e.at or 0) then p.saved:SetText("Written " .. date("%H:%M", wrote))
    elseif e then p.saved:SetText("Saved " .. date("%H:%M", e.at or 0) .. " (" .. e.kind .. ")")
    else p.saved:SetText(Companion() and "" or "|cff999999No companion|r") end
    p.companion:SetShown(p.which ~= "string")
    p.what:SetShown(p.which ~= "string")
    p.editToc:SetShown(p.which == "toc")
    p.toCode:SetShown(p.which ~= "toc")
  end
  p:HookScript("OnShow", p.Refresh)
  OnChanged(function(what) if what ~= "drag" and what ~= "select" then p.Refresh() end end)
  exportWin = p
  return p
end

function ShowExport(which)
  EnsureProject()
  local p = exportWin or BuildExport()
  if which then p.which = which end
  p:Show()
  p.Refresh()
  return p
end
function ExportFrame() return exportWin end

local COMPANION_URL = "https://github.com/Mortarworks/FramesmithCompanion/releases"
---What Framesmith Companion is, whether it has run on this PC, and the link to get it
function ShowCompanionInfo()
  local line = CompanionLine and CompanionLine()
  local hint
  if line then
    hint = "Framesmith Companion " .. line .. ". It writes your saved exports into AddOns. Its page:"
  else
    hint = "Framesmith Companion hasn't run on this PC. It's optional (free, Windows): it writes your saved exports into AddOns for you. Framesmith works fully without it. Ctrl+C the link:"
  end
  ShowCopyBox("Framesmith Companion", hint, COMPANION_URL, 150)
end

local function BuildImport()
  local p = Panel("FramesmithImport", { title = "Import", w = 560, h = 420, key = "import", resizable = true, minW = 420, minH = 300, maxW = 1200, maxH = 1000, strata = TOOL_STRATA })
  p.solid = true
  SkinPanel(p)
  CloseOnEscape(p)
  p.note = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  p.note:SetPoint("TOPLEFT", 16, -30)
  p.note:SetPoint("TOPRIGHT", -16, -30)
  p.note:SetJustifyH("LEFT")
  p.note:SetText("Paste code Framesmith exported (it reads the design at the bottom) or a design string (FSM1:...). It opens as a new project; nothing in it runs.")
  local scroll, box = CopyBox(p)
  scroll:SetPoint("TOPLEFT", 14, -60)
  scroll:SetPoint("BOTTOMRIGHT", -34, 50)
  p.box = box
  p.result = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  p.result:SetPoint("BOTTOMLEFT", 16, 18)
  p.result:SetPoint("BOTTOMRIGHT", -150, 18)
  p.result:SetJustifyH("LEFT")
  p.go = SmallButton(p, "Import it", 120, function()
    local name, err = ImportDesign(box:GetText() or "")
    if name then
      p.result:SetText("|cff40ff40Opened " .. name .. " (" .. err .. " elements).|r")
      box:SetText("")
      if not Designing() then StartDesigning() end
    else
      p.result:SetText("|cffff5555" .. tostring(err) .. "|r")
    end
  end)
  p.go:SetPoint("BOTTOMRIGHT", -14, 12)
  importWin = p
  return p
end

function ShowImport(text)
  local p = importWin or BuildImport()
  p.result:SetText("")
  if text then p.box:SetText(text) end
  p:Show()
  p.box:SetFocus()
  return p
end
function ImportFrame() return importWin end

ns.stamps = ns.stamps or {}
ns.stamps["UI/ExportWindow.lua"] = VERSION
