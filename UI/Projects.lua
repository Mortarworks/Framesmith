-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/Projects.lua
-- Your designs, by name: open one, start a new one (blank or from a ready-made piece), copy,
-- rename, delete (you confirm). Everything saves as you go.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local win, confirm
local ROW = 34

------------------------------------------------------------------------
-- "Are you sure?" (our own, so it sits above our panels)
------------------------------------------------------------------------
function Confirm(text, yesText, onYes)
  if not confirm then
    local c = Panel("FramesmithConfirm", { title = "Framesmith", w = 320, h = 130, key = "confirm", strata = "TOOLTIP" })
    c.solid = true
    SkinPanel(c)
    CloseOnEscape(c)
    c.text = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    c.text:SetPoint("TOPLEFT", 16, -32)
    c.text:SetPoint("TOPRIGHT", -16, -32)
    c.text:SetJustifyH("LEFT")
    c.no = SmallButton(c, CANCEL or "Cancel", 90, function() c:Hide() end)
    c.no:SetPoint("BOTTOMRIGHT", -14, 12)
    c.yes = SmallButton(c, "Yes", 110, function() c:Hide(); if c.onYes then Safely("confirm", c.onYes) end end)
    c.yes:SetPoint("RIGHT", c.no, "LEFT", -6, 0)
    confirm = c
  end
  confirm.text:SetText(text)
  confirm.yes:SetText(yesText or "Yes")
  confirm.onYes = onYes
  confirm:ClearAllPoints()
  confirm:SetPoint("CENTER", 0, 120)
  confirm:Show()
  confirm:Raise()
  return confirm
end
function ConfirmFrame() return confirm end

------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------
local function Build()
  local p = Panel("FramesmithProjects", { title = "Projects", w = 400, h = 420, key = "projects", strata = TOOL_STRATA })
  p.solid = true
  SkinPanel(p)
  CloseOnEscape(p)
  p.search = TextField(p, 200, nil)
  p.search:SetPoint("TOPLEFT", 18, -30)
  p.search:SetScript("OnTextChanged", function() p.Refresh() end)
  TipOn(p.search, "Search", "Type part of a name.")
  p.newB = SmallButton(p, "New", 70, function(self)
    local items = { { title = true, text = "Start a new project" },
      { text = Settings().startFrame ~= false and "Blank (with a frame)" or "Blank", func = function() CreateProject("My Design"); p.Refresh() end } }
    for _, t in ipairs(TEMPLATES) do
      items[#items + 1] = { text = "With a " .. t.label:lower(), func = function()
        CreateProject(t.label, nil, true)
        AddTemplate(t.key, nil)
        p.Refresh()
      end }
    end
    ShowMenu(self, items)
  end, "New project", "Blank, or starting with a ready-made piece.")
  p.newB:SetPoint("TOPRIGHT", -14, -28)
  p.samples = SmallButton(p, "Samples", 74, function(self)
    local items = SampleMenuItems()
    for _, it in ipairs(items) do
      local f = it.func
      if f then it.func = function() f(); p.Refresh() end end
    end
    ShowMenu(self, items)
  end, "Samples", "Ready-made projects with logic and code wired up, from a slider readout to a showcase addon using everything. Each opens as a new project.")
  p.samples:SetPoint("RIGHT", p.newB, "LEFT", -4, 0)
  local scroll, content = ScrollArea(p)
  scroll:SetPoint("TOPLEFT", 12, -58)
  scroll:SetPoint("BOTTOMRIGHT", -32, 76)
  content:SetWidth(352)
  p.content = content
  p.rows = {}

  -- rename box + buttons for the open project
  p.nameLabel = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  p.nameLabel:SetPoint("BOTTOMLEFT", 18, 50)
  p.nameLabel:SetText("Name")
  p.name = TextField(p, 200, function(text)
    if not project then return end
    local ok, err = RenameProject(project.name, text)
    if not ok then Print(err); p.name:Set(project.name) end
    p.Refresh()
  end)
  p.name:SetPoint("LEFT", p.nameLabel, "RIGHT", 10, 0)
  TipOn(p.name, "Rename", "Type a new name for the open project and press Enter. It's also the addon's name when you export one.")
  p.copy = SmallButton(p, "Copy", 70, function()
    if project then CreateProject(project.name .. " copy", project); p.Refresh() end
  end, "Copy", "A copy of the open project, opened.")
  p.copy:SetPoint("BOTTOMLEFT", 14, 14)
  p.del = SmallButton(p, "|cffff5555Delete|r", 80, function()
    if not project then return end
    local name = project.name
    local function Go() DeleteProject(name); p.Refresh() end
    if Settings().confirmDelete then
      Confirm(("Delete %s? It can't be undone (export it first to keep a copy)."):format(name), "Delete", Go)
    else Go() end
  end, "Delete", "Deletes the open project (you confirm first).")
  p.del:SetPoint("LEFT", p.copy, "RIGHT", 4, 0)
  p.import = SmallButton(p, "Import", 80, function() ShowImport() end, "Import", "Paste exported code or a design string.")
  p.import:SetPoint("LEFT", p.del, "RIGHT", 4, 0)
  p.export = SmallButton(p, "Export", 80, function() ShowExport() end, "Export", "The open project as code, an addon or a design string.")
  p.export:SetPoint("LEFT", p.import, "RIGHT", 4, 0)

  function p.Refresh()
    if not p:IsShown() then return end
    local q = p.search:GetText() or ""
    local list = {}
    for _, name in ipairs(ProjectNames()) do
      local s = FuzzyScore(name, q)
      if s then list[#list + 1] = { name = name, s = s } end
    end
    if q ~= "" then table.sort(list, function(a, b) return a.s < b.s end) end
    for i, item in ipairs(list) do
      local r = p.rows[i]
      if not r then
        r = CreateFrame("Button", nil, content)
        r:SetHeight(ROW - 2)
        local stripe = r:CreateTexture(nil, "BACKGROUND")
        stripe:SetAllPoints()
        themed.stripes[stripe] = true
        r.sel = r:CreateTexture(nil, "BORDER")
        r.sel:SetAllPoints()
        r.sel:SetColorTexture(1, 0.82, 0, 0.18)
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.08)
        r.title = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        r.title:SetPoint("TOPLEFT", 8, -3)
        r.title:SetPoint("TOPRIGHT", -8, -3)
        r.title:SetJustifyH("LEFT")
        r.title:SetWordWrap(false)
        r.info = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        r.info:SetPoint("BOTTOMLEFT", 8, 3)
        r:SetScript("OnClick", function(self)
          OpenProject(self.name)
          if not Designing() then StartDesigning() end
          p.Refresh()
        end)
        p.rows[i] = r
      end
      local pr = db.projects[item.name]
      r.name = item.name
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
      r:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -(i - 1) * ROW)
      r.title:SetText(item.name)
      r.info:SetText(("%d elements, changed %s"):format(CountKeys(pr.nodes), date("%Y-%m-%d %H:%M", pr.modified or 0)))
      r.sel:SetShown(project and project.name == item.name)
      r:Show()
    end
    for i = #list + 1, #p.rows do p.rows[i]:Hide() end
    content:SetHeight(math.max(10, #list * ROW))
    p.name:Set(project and project.name or "")
  end
  p:HookScript("OnShow", p.Refresh)
  OnChanged(function(what) if what ~= "drag" and what ~= "select" then p.Refresh() end end)
  win = p
  return p
end

------------------------------------------------------------------------
-- Starting Framesmith: open the last project, or a new one (asked once a session, setting askLast)
------------------------------------------------------------------------
local startWin
askedLast = false

local function BuildStart()
  local s = Panel("FramesmithStart", { title = "Framesmith", w = 380, h = 196, key = "start", strata = "TOOLTIP" })
  s.solid = true
  SkinPanel(s)
  CloseOnEscape(s)
  s.text = s:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  s.text:SetPoint("TOPLEFT", 16, -32)
  s.text:SetPoint("TOPRIGHT", -16, -32)
  s.text:SetJustifyH("LEFT")
  s.text:SetText("Pick up where you left off?")
  s.info = s:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  s.info:SetPoint("TOPLEFT", s.text, "BOTTOMLEFT", 0, -6)
  s.info:SetPoint("TOPRIGHT", s.text, "BOTTOMRIGHT", 0, -6)
  s.info:SetJustifyH("LEFT")
  s.open = SmallButton(s, "Open", 348, function()
    s:Hide()
    if db.current and db.projects[db.current] then OpenProject(db.current) end
    StartDesigning()
  end, nil, nil, 26)
  s.open:SetPoint("TOPLEFT", 16, -82)
  s.new = SmallButton(s, "New project", 172, function()
    s:Hide()
    CreateProject("My Design")
    StartDesigning()
  end, "New project", "A blank project (with a frame in it, if that's on in Settings).", 24)
  s.new:SetPoint("TOPLEFT", s.open, "BOTTOMLEFT", 0, -6)
  s.list = SmallButton(s, "All projects", 172, function()
    s:Hide()
    StartDesigning()
    ToggleProjects()
  end, nil, nil, 24)
  s.list:SetPoint("LEFT", s.new, "RIGHT", 4, 0)
  s.ask = ToggleRow(s, "askLast", "Ask every time I start", "Off: Framesmith just opens your last project.", nil, 348)
  s.ask:SetPoint("BOTTOMLEFT", 16, 12)
  startWin = s
  return s
end

---Starting Framesmith: asks first when there's a last project (once a session). True when it asked.
function MaybeAskLast()
  if askedLast or Settings().askLast == false then return false end
  local last = db.current and db.projects[db.current]
  if not last then return false end
  askedLast = true
  local s = startWin or BuildStart()
  s.open:SetText(("Open \"%s\""):format(last.name))
  s.info:SetText(("%d elements, changed %s"):format(CountKeys(last.nodes), date("%Y-%m-%d %H:%M", last.modified or 0)))
  s.ask:Refresh()
  s:Show()
  s:Raise()
  ApplyTheme()
  return true
end
function StartFrame() return startWin end

function ToggleProjects()
  local p = win or Build()
  if not project then EnsureProject() end
  p:SetShown(not p:IsShown())
end
function ProjectsFrame() return win end

ns.stamps = ns.stamps or {}
ns.stamps["UI/Projects.lua"] = VERSION
