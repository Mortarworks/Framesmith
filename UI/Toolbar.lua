-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/Toolbar.lua
-- The bar along the top while designing: the project, undo / redo, snap and grid, align, test,
-- export / import, which panels show, settings and the tour.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local bar
TOOL_PANELS = { "palette", "tree", "inspector", "history" }

local function OnOff(v) return v and "|cff40ff40on|r" or "|cff808080off|r" end

local function AlignMenu(owner)
  local n = #selOrder
  ShowMenu(owner, {
    { title = true, text = n <= 1 and "Line up in its frame" or ("Line up " .. n .. " (to the first one picked)") },
    { text = "Left edges", func = function() Align("left") end, disabled = n == 0 },
    { text = "Centers (left-right)", func = function() Align("hcenter") end, disabled = n == 0 },
    { text = "Right edges", func = function() Align("right") end, disabled = n == 0 },
    { text = "Top edges", func = function() Align("top") end, disabled = n == 0 },
    { text = "Middles (up-down)", func = function() Align("vcenter") end, disabled = n == 0 },
    { text = "Bottom edges", func = function() Align("bottom") end, disabled = n == 0 },
    { title = true, text = "Spread out (3 or more)" },
    { text = "Even gaps left to right", func = function() Distribute("h") end, disabled = n < 3 },
    { text = "Even gaps top to bottom", func = function() Distribute("v") end, disabled = n < 3 },
    { title = true, text = "Size (like the first one)" },
    { text = "Same width", func = function() MatchSize("w") end, disabled = n < 2 },
    { text = "Same height", func = function() MatchSize("h") end, disabled = n < 2 },
    { text = "Same size", func = function() MatchSize("both") end, disabled = n < 2 },
  })
end

-- File: the usual menu, for projects and getting things out
function FileMenu(owner)
  local items = { { title = true, text = project and project.name or "Framesmith" } }
  local function I(text, func, tip, disabled) items[#items + 1] = { text = text, func = func, tip = tip, disabled = disabled } end
  local function T(text) items[#items + 1] = { title = true, text = text } end
  I("New project", function() CreateProject("My Design") end, "A blank project (starts with a frame).")
  I("Open...", function() ToggleProjects() end, "Every project: open, rename, copy, delete.")
  I("Samples...", function() ShowMenu(owner, SampleMenuItems()) end, "Ready-made projects with logic, up to a whole addon.")
  -- the last few you worked on
  local recent = {}
  for name, p in pairs(db.projects or {}) do if not (project and name == project.name) then recent[#recent + 1] = p end end
  table.sort(recent, function(a, b) return (a.modified or 0) > (b.modified or 0) end)
  if #recent > 0 then
    T("Recent")
    for i = 1, math.min(5, #recent) do
      local name = recent[i].name
      I(name, function() OpenProject(name) end)
    end
  end
  T("This project")
  I("Save a copy", function() if project then CreateProject(project.name .. " copy", project) end end, "A copy of it, opened (the original stays as it is).")
  I("Rename...", function() ToggleProjects() end, "In the Projects window: type the new name and press Enter.")
  I("Import...", function() ShowImport() end, "Paste exported code, a design string or a Design.lua.")
  T("Get it out")
  I("Export Lua...", function() ShowExport("lua") end, "The design as Lua code.")
  I("Export addon...", function() ShowExport("addonlua") end, "A whole addon: .toc, .lua and Design.lua.")
  I("Save for the Windows companion", function()
    local folder = SaveForCompanion(project, "addon")
    Print(("Saved %s for the companion: /reload, then Write to AddOns in Framesmith Companion."):format(folder))
  end, "The companion writes the addon folder after /reload.")
  I("Edit the .toc...", function() ToggleToc() end)
  T("Make it do things")
  I("Logic...", function() ToggleLogic() end)
  I("Code window...", function() ToggleCode() end)
  I("Test mode", function() EnterTestMode() end, "Escape comes back.")
  I("Hide game UI", function() EnterCleanView() end, "Only your design on screen. Escape comes back.")
  T("Framesmith")
  I("Settings", function() OpenOptions() end)
  I("Show me around", function() StartTour() end)
  I("Report a bug", function() ShowBugReport() end)
  I("Stop designing", function() StopDesigning() end, "Everything is saved as you go.")
  ShowMenu(owner, items)
end

local function GridMenu(owner)
  local items = { { title = true, text = "Grid size" } }
  for _, s in ipairs({ 4, 8, 10, 16, 20, 32 }) do
    items[#items + 1] = { text = s .. " px", checked = Settings().gridSize == s, func = function()
      Settings().gridSize = s
      RebuildGrid()
      RefreshToolbar()
    end }
  end
  items[#items + 1] = { title = true, text = "Show" }
  items[#items + 1] = { text = "Grid lines", checked = Settings().grid, func = function() Settings().grid = not Settings().grid; RebuildGrid(); RefreshToolbar() end }
  items[#items + 1] = { text = "Center lines", checked = Settings().guides, func = function() Settings().guides = not Settings().guides; Changed("settings") end }
  items[#items + 1] = { text = "Dark screen behind", checked = Settings().dim, func = function() Settings().dim = not Settings().dim; Changed("settings") end }
  ShowMenu(owner, items)
end

local function PanelsMenu(owner)
  local labels = { palette = "Toolbox", tree = "Elements (tree)", inspector = "Properties", history = "History (undo / redo)" }
  local items = { { title = true, text = "Panels" } }
  for _, key in ipairs(TOOL_PANELS) do
    items[#items + 1] = { text = labels[key], checked = panels[key] and panels[key]:IsShown(), func = function() TogglePanel(key) end }
  end
  items[#items + 1] = { text = "Put the panels back", func = function() ResetPanels(); ShowTools() end, tip = "Back to where they started." }
  ShowMenu(owner, items)
end

local function Build()
  local b = Panel("FramesmithToolbar", { w = 980, h = 36, key = "toolbar", noClose = true, strata = TOOL_STRATA })
  local x = 8
  local function Add(btn, w, gap)
    btn:SetPoint("LEFT", b, "LEFT", x, 0)
    x = x + (w or btn:GetWidth()) + (gap or 4)
    return btn
  end
  b.logo = b:CreateTexture(nil, "ARTWORK")
  b.logo:SetSize(20, 20)
  b.logo:SetPoint("LEFT", 8, 0)
  b.logo:SetTexture(ICON)
  x = 32
  b.file = Add(SmallButton(b, "File", 50, function(self) FileMenu(self) end, "File",
    "New, open (and recent ones), samples, save a copy, import, export, the .toc, the companion."), 50, 2)
  b.project = Add(SmallButton(b, "Project", 170, function() ToggleProjects() end, "Projects",
    "Your designs: open, make a new one, rename, copy, delete, import."), 170)
  b.undo = Add(SmallButton(b, "Undo", 52, function() Undo() end, "Undo", "Ctrl+Z"), 52, 2)
  b.redo = Add(SmallButton(b, "Redo", 52, function() Redo() end, "Redo", "Ctrl+Y or Ctrl+Shift+Z"), 52, 10)
  b.snap = Add(SmallButton(b, "Snap", 76, function()
    Settings().snap = not Settings().snap
    RefreshToolbar()
  end, "Snap to grid", "Moving and resizing jump to the grid. Shift+arrow keys move one grid step."), 76, 2)
  b.grid = Add(SmallButton(b, "Grid 16", 70, function(self) GridMenu(self) end, "Grid",
    "Grid size, grid lines, center lines, and a dark screen behind your design."), 70, 10)
  b.align = Add(SmallButton(b, "Line up", 70, function(self) AlignMenu(self) end, "Line up",
    "Line up edges or centers, spread out with even gaps, same size. Ctrl-click elements to pick more than one."), 70, 10)
  b.test = Add(SmallButton(b, "|cff40ff40Test|r", 60, function() EnterTestMode() end, "Test",
    "Try your design for real: buttons click, tabs switch, windows drag. Escape comes back."), 60, 2)
  b.clean = Add(SmallButton(b, "Hide UI", 64, function() EnterCleanView() end, "Hide game UI",
    "Hides the game's UI (bars, minimap, chat, these panels) and leaves only your design on screen, for a clean look or a screenshot. Escape brings it all back."), 64, 2)
  b.export = Add(SmallButton(b, "Export", 64, function() ShowExport() end, "Export",
    "Your design as Lua code, as a whole starter addon, or as a design string to share."), 64, 2)
  b.import = Add(SmallButton(b, "Import", 64, function() ShowImport() end, "Import",
    "Paste exported code or a design string: it opens as a new project."), 64, 2)
  b.code = Add(SmallButton(b, "Code", 56, function() ToggleCode() end, "Code",
    "A Lua editor: colors, line numbers, a compile check and lint while you type, and Run."), 56, 2)
  b.logic = Add(SmallButton(b, "Logic", 56, function() ToggleLogic() end, "Logic",
    "Make it do things without code: boxes and cables (When clicked, then Show, Set text, If ticked...). Test mode runs it; Export writes it as Lua."), 56, 2)
  b.toc = Add(SmallButton(b, ".toc", 48, function() ToggleToc() end, ".toc",
    "The exported addon's .toc: title, saved data, icon, category, dependencies, with ready-made toc templates."), 48, 10)
  b.panels = Add(SmallButton(b, "Panels", 64, function(self) PanelsMenu(self) end, "Panels",
    "Show or hide the Toolbox, Elements and Properties, or put them back where they started."), 64, 2)
  b.settings = Add(SmallButton(b, "Settings", 70, function() OpenOptions() end, "Settings", "Everything Framesmith can do differently."), 70, 2)
  b.help = Add(SmallButton(b, "?", 26, function() StartTour() end, "Show me around", "A short tour of the panels."), 26, 10)
  b.done = Add(SmallButton(b, "Done", 56, function() StopDesigning() end, "Done", "Stop designing. Everything is saved as you go."), 56)
  b:SetWidth(x + 4)
  b.fsDefaultW = x + 4
  bar = b
  return b
end

function ToolbarFrame() return bar end

function RefreshToolbar()
  if not (bar and bar:IsShown()) then return end
  bar.project:SetText((project and project.name or "Project") .. " |cff999999v|r")
  bar.undo:SetEnabled(CanUndo())
  bar.redo:SetEnabled(CanRedo())
  bar.snap:SetText("Snap " .. OnOff(Settings().snap))
  bar.grid:SetText("Grid " .. (Settings().gridSize or 16))
  bar.align:SetShown(not IsSimple())
end
OnChanged(function(what) if what ~= "drag" then RefreshToolbar() end end)

function TogglePanel(key, show)
  local f = panels[key]
  if not f then return end
  if show == nil then show = not f:IsShown() end
  f:SetShown(show)
  db.toolsHidden = db.toolsHidden or {}
  db.toolsHidden[key] = not show or nil
  if show and f.Refresh then Safely("panel " .. key, f.Refresh) end
end

function ShowTools()
  if not bar then Build() end
  BuildPalette()
  BuildTree()
  BuildInspector()
  BuildHistory()
  bar:Show()
  db.toolsHidden = db.toolsHidden or {}
  for _, key in ipairs(TOOL_PANELS) do
    if panels[key] then panels[key]:SetShown(not db.toolsHidden[key]) end
  end
  if ApplyTheme then Safely("theme", ApplyTheme) end
  RefreshToolbar()
end

function HideTools()
  if bar then bar:Hide() end
  for _, key in ipairs(TOOL_PANELS) do if panels[key] then panels[key]:Hide() end end
  for _, key in ipairs({ "projects", "export", "icons", "logic", "toc", "code" }) do if panels[key] then panels[key]:Hide() end end
end

ns.stamps = ns.stamps or {}
ns.stamps["UI/Toolbar.lua"] = VERSION
