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
  I("Run it live (no /reload)", function()
    local ok, err = RunLive()
    if ok then Print("Running " .. project.name .. " live. Stop is on the bar at the top.") else Print("|cffff5555Didn't run:|r " .. tostring(err)) end
  end, "Your addon runs for real right now, as exported: its saved data goes in a test table. Stop takes it all away.")
  I("What changed since the export...", function() ShowChanges() end, "Every element, logic and .toc change since you last exported.")
  I("Publishing files...", function()
    local files = PublishFiles(project)
    local names = {}
    for name in pairs(files) do names[#names + 1] = name end
    table.sort(names)
    local items = { { title = true, text = "Copy one (or turn on Publishing files in the .toc to export them)" } }
    for _, name in ipairs(names) do
      items[#items + 1] = { text = name, func = function() ShowCopyBox(name, "Ctrl+A, Ctrl+C. Save it as " .. name .. " in the addon's folder.", files[name]) end }
    end
    ShowMenu(owner, items)
  end, ".pkgmeta, a GitHub release workflow for CurseForge, a README and a CHANGELOG to start from.")
  I("Save for the Windows companion", function()
    local folder = SaveForCompanion(project, "addon")
    Print(("Saved %s for the companion: /reload, then Write to AddOns in Framesmith Companion."):format(folder))
  end, "The companion writes the addon folder after /reload.")
  I("Edit the .toc...", function() ToggleToc() end)
  I("Files (split into files)...", function() ToggleFiles() end, "One .lua file, or a file per window, the logic and startup, in folders you pick.")
  I("Translations...", function() ShowTranslate() end, "Every text in other languages; the addon picks the player's.")
  T("Make it do things")
  I("Logic...", function() ToggleLogic() end)
  I("Code window...", function() ToggleCode() end)
  I("Watch game events...", function() ShowEventWatch() end, "The game's events as they happen; click one for an On Game Event box.")
  I("Test mode", function() EnterTestMode() end, "Escape comes back.")
  I("Hide game UI", function() EnterCleanView() end, "Only your design on screen. Escape comes back.")
  T("Framesmith")
  I("Settings", function() OpenOptions() end)
  I("Show me around", function() StartTour() end)
  I("Report a bug", function() ShowBugReport() end)
  I("Reload (and come back here)", function() ReloadAndResume() end, "/reload, then Framesmith opens again just as it was.")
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
  items[#items + 1] = { text = "Reset windows", func = function() ResetPanels(); ShowTools() end, tip = "Every window and the status bar back where they started, at their first size." }
  ShowMenu(owner, items)
end

-- The menus along the top (File is above). Each one lists what used to be a row of buttons.
local PANEL_LABELS = { palette = "Toolbox", tree = "Elements", inspector = "Properties", history = "History" }

function EditMenu(owner)
  local n = #selOrder
  ShowMenu(owner, {
    { title = true, text = "Edit" },
    { text = "Undo   (Ctrl+Z)", func = function() Undo() end, disabled = not CanUndo() },
    { text = "Redo   (Ctrl+Y)", func = function() Redo() end, disabled = not CanRedo() },
    { title = true, text = n > 0 and (n == 1 and "What's picked" or (n .. " picked")) or "Nothing picked" },
    { text = "Copy it   (Ctrl+D)", func = function() Duplicate() end, disabled = n == 0, tip = "A copy next to it." },
    { text = "Delete   (Delete)", func = function() DeleteSelected() end, disabled = n == 0, tip = "Ctrl+Z brings it back." },
    { text = "Pick everything   (Ctrl+A)", func = function() SelectAll() end },
    { text = "Line up...", func = function() AlignMenu(owner) end, disabled = n == 0, tip = "Edges, middles, even gaps, same size." },
    { title = true, text = "Changes" },
    { text = "History", checked = panels.history and panels.history:IsShown(), func = function() TogglePanel("history") end, tip = "Every step: click one to go back to it." },
  })
end

function ViewMenu(owner)
  local st = Settings()
  local items = { { title = true, text = "Windows" } }
  for _, key in ipairs(TOOL_PANELS) do
    items[#items + 1] = { text = PANEL_LABELS[key], checked = panels[key] and panels[key]:IsShown(), func = function() TogglePanel(key) end }
  end
  items[#items + 1] = { text = "Status bar", checked = st.statusBar ~= false, func = function()
    st.statusBar = not (st.statusBar ~= false)
    if RefreshStatusBar then Safely("status bar", RefreshStatusBar) end
  end, tip = "The bar along the bottom: what's picked, stats, your last change." }
  items[#items + 1] = { text = "Reset windows", func = function() ResetPanels(); ShowTools() end, tip = "Every window and the status bar back where they started, at their first size." }
  items[#items + 1] = { title = true, text = "Grid" }
  items[#items + 1] = { text = "Snap to grid", checked = st.snap, func = function() st.snap = not st.snap; RefreshToolbar() end, tip = "Moving and resizing jump to the grid lines." }
  items[#items + 1] = { text = "Grid size, lines, dark screen...", func = function() GridMenu(owner) end }
  items[#items + 1] = { text = "Lined-up guides", checked = st.alignGuides ~= false, func = function() st.alignGuides = not (st.alignGuides ~= false) end,
    tip = "While dragging: lines where edges and middles line up, dots where sides meet." }
  items[#items + 1] = { title = true, text = "Screen" }
  items[#items + 1] = { text = "Hide game UI", func = function() EnterCleanView() end, tip = "Only your design on screen. Escape brings it all back." }
  ShowMenu(owner, items)
end

function ToolsMenu(owner)
  local live = LiveRunning and LiveRunning()
  ShowMenu(owner, {
    { title = true, text = "Make it work" },
    { text = "Logic", func = function() ToggleLogic() end, tip = "Boxes and cables: make it do things without code." },
    { text = "Code", func = function() ToggleCode() end, tip = "A Lua editor: colors, a live check, snippets, Run." },
    { text = live and "Stop the live copy" or "Run it live", func = function() if live then StopLive() else RunLive() end end,
      tip = "Your addon running for real right now, no /reload." },
    { title = true, text = "Your addon" },
    { text = ".toc", func = function() ToggleToc() end, tip = "Title, saved data, icon and the rest of the .toc." },
    { text = "Files", func = function() ToggleFiles() end, tip = "One .lua file, or a file per window, the logic and startup." },
    { text = "Translations", func = function() ShowTranslate() end, tip = "Your texts in other languages." },
    { text = "What changed since the export", func = function() ShowChanges() end },
    { title = true, text = "Look around" },
    { text = "Game events, live", func = function() ToggleEventWatch() end, tip = "Watch the game's events as they happen." },
    { text = "Settings", func = function() OpenOptions() end, tip = "Everything Framesmith can do differently." },
  })
end

function HelpMenu(owner)
  ShowMenu(owner, {
    { title = true, text = "Help" },
    { text = "Show me around", func = function() StartTour() end, tip = "A short tour of the windows." },
    { text = "Guide (website)", func = function() ShowGuide() end, tip = "The online guide: a tutorial that builds a whole addon, every box and {token}, How do I..., common questions. A link to copy." },
    { text = "Discord (help and chat)", func = function() ShowDiscord() end, tip = "The Mortarworks Discord: Framesmith's help and bugs channels, plus general chat. A link to copy." },
    { text = "Commands", func = function() RunCommand("help") end, tip = "Every /fsm command, in chat." },
    { text = "Text tokens", func = function() RunCommand("tokens") end, tip = "Every {token} you can put in text, in chat." },
    { text = "Report a bug", func = function() ShowBugReport() end },
    { text = "Framesmith Companion", func = function() ShowCompanionInfo() end, tip = "The optional Windows app: is it set up, where to get it." },
    { text = "About", func = function() RunCommand("about") end },
  })
end

-- the groups along the bar, left to right (a thin line between groups)
local GRAY, BLUE, GREEN, ORANGE, GOLD, RED = { 0.6, 0.65, 0.75 }, { 0.4, 0.7, 1 }, { 0.3, 0.9, 0.4 }, { 0.95, 0.5, 0.2 }, { 1, 0.82, 0 }, { 1, 0.4, 0.35 }

local function Build()
  local b = Panel("FramesmithToolbar", { w = 980, h = 38, key = "toolbar", noClose = true, strata = TOOL_STRATA })
  b.logo = b:CreateTexture(nil, "ARTWORK")
  b.logo:SetSize(22, 22)
  b.logo:SetPoint("LEFT", 8, 0)
  b.logo:SetTexture(ICON)
  local function F(key, text, w, color, fn, tipT, tipX)
    b[key] = FlatButton(b, text, w, color, fn, tipT, tipX, 24)
    return b[key]
  end
  -- the menus, like any program's: File Edit View Tools Help
  F("file", "File", 40, GOLD, function(self) FileMenu(self) end, "File",
    "New, open (and recent ones), samples, save a copy, import, export, the .toc, the companion.")
  F("edit", "Edit", 40, GOLD, function(self) EditMenu(self) end, "Edit", "Undo, copy, delete, pick everything, line up, history.")
  F("view", "View", 44, GOLD, function(self) ViewMenu(self) end, "View",
    "Which windows show, the status bar, Reset windows, snap and grid, lined-up guides, hide the game's UI.")
  F("tools", "Tools", 46, GOLD, function(self) ToolsMenu(self) end, "Tools",
    "Logic, Code, .toc, Files, translations, game events, run it live, Settings.")
  F("helpMenu", "Help", 44, GOLD, function(self) HelpMenu(self) end, "Help", "The tour, the commands, text tokens, report a bug, the companion.")
  F("project", "Project", 170, GRAY, function() ToggleProjects() end, "Projects",
    "Your designs: open, make a new one, rename, copy, delete, import.")
  -- the few you use all the time
  F("undo", "Undo", 46, GRAY, function() Undo() end, "Undo", "Ctrl+Z (the History box lists every step).")
  F("redo", "Redo", 46, GRAY, function() Redo() end, "Redo", "Ctrl+Y or Ctrl+Shift+Z")
  F("test", "|cff60ff70>|r Test", 60, GREEN, function() EnterTestMode() end, "Test",
    "Try your design for real: buttons click, tabs switch, logic runs. Escape comes back.")
  F("reload", "Reload", 54, BLUE, function() ReloadAndResume() end, "Reload",
    "Reloads the game's UI (your other addons pick up changes) and brings Framesmith back just as it was: the project, the open windows, what you picked, test mode.")
  F("done", "Done", 50, RED, function() StopDesigning() end, "Done", "Stop designing. Everything is saved as you go.")
  -- what the tour and older code point at, now in the menus
  b.snap, b.grid, b.align, b.export, b.code, b.logic, b.toc, b.settings = b.view, b.view, b.edit, b.file, b.tools, b.tools, b.tools, b.tools
  b.groups = {
    { "file", "edit", "view", "tools", "helpMenu" }, { "project" }, { "undo", "redo" }, { "test", "reload" }, { "done" },
  }
  b.seps = {}
  bar = b
  return b
end

-- lay the bar out (hidden buttons leave no gap)
local function LayoutBar()
  local b = bar
  local x = 36
  local sep = 0
  for gi, group in ipairs(b.groups) do
    local any = false
    for _, key in ipairs(group) do
      local btn = b[key]
      if btn:IsShown() then
        btn:ClearAllPoints()
        btn:SetPoint("LEFT", b, "LEFT", x, 0)
        x = x + btn:GetWidth() + 3
        any = true
      end
    end
    if any and gi < #b.groups then
      sep = sep + 1
      local t = b.seps[sep]
      if not t then t = b:CreateTexture(nil, "ARTWORK"); t:SetColorTexture(1, 1, 1, 0.14); t:SetSize(1, 20); b.seps[sep] = t end
      t:ClearAllPoints()
      t:SetPoint("LEFT", b, "LEFT", x + 3, 0)
      t:Show()
      x = x + 10
    end
  end
  for i = sep + 1, #b.seps do b.seps[i]:Hide() end
  b:SetWidth(x + 6)
  b.fsDefaultW = x + 6
end

function ToolbarFrame() return bar end

function RefreshToolbar()
  if not (bar and bar:IsShown()) then return end
  local steps = #UndoSteps()
  bar.project:SetText((project and project.name or "Project") .. (steps > 0 and (" |cff808080(" .. steps .. ")|r") or ""))
  bar.undo:SetEnabled(CanUndo())
  bar.redo:SetEnabled(CanRedo())
  LayoutBar()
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
