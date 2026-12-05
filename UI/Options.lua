-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/Options.lua
-- The Settings window (/fsm options): every switch, Simple / Advanced, the look, and the way back
-- into setup and the tour.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local win

OPTIONS = {
  { "snap", "Snap to the grid", "Moving and resizing jump to the grid. Shift+arrow keys move one grid step either way." },
  { "grid", "Grid lines", "Faint lines on the screen while you design (every 4th one a bit brighter)." },
  { "guides", "Center lines", "Pink lines through the middle of the screen." },
  { "dim", "Dark screen behind", "Darkens the game behind your design so it stands out." },
  { "outlines", "Outline every element", "A faint outline around everything, picked or not, so you can see empty frames." },
  { "dropInto", "Drop into frames", "Dropping an element over a frame puts it inside that frame. Hold Alt while dropping to keep it where it was." },
  { "keys", "Keyboard shortcuts", "While designing: arrows move (Shift: a grid step), Delete, Ctrl+Z / Ctrl+Y, Ctrl+C / Ctrl+V, Ctrl+D duplicates, Ctrl+A picks everything, Escape unpicks. Off in combat." },
  { "alignGuides", "Lined-up guides", "While you drag or resize: when an edge or the middle lines up with another element, a line runs across both and the sides light up. Sides that meet show a gold dotted line." },
  { "statusBar", "Status bar while designing", "A thin bar along the bottom: what's picked (size and spot), snap and grid, how many elements, your last change. It sits between the Elements and History panels." },
  { "testPrint", "Test mode says what you clicked", "In test mode, clicks, ticks and picks are said in chat." },
  { "confirmDelete", "Ask before deleting a project", "Deleting a project can't be undone." },
  { "startFrame", "New projects start with a frame", "A new blank project has a Frame in it, picked, so you can start adding to it right away." },
  { "inboxAsk", "Ask about changed designs", "When Framesmith Companion sends a design you changed outside the game (an addon's Design.lua), Framesmith asks after /reload: update the project, open it as a new one, see it in the code window, later, or ignore." },
  { "askLast", "Ask to open the last project", "Starting Framesmith asks: open the last project, start a new one, or see them all. Once a session." },
  { "exportComments", "Comments in exported code", "A comment above each element saying what it is." },
  { "exportDesign", "Design at the bottom of exports", "The design as plain table text at the end of exported code, so Import reads it back." },
  { "exportDesignPretty", "Readable design block", "The design at the bottom of exports (and an addon's Design.lua) spread over many indented lines. Off: one compact line, out of your way." },
  { "codeColors", "Code: colors", "Syntax colors in the code window." },
  { "codeCheck", "Code: check while typing", "The code window compiles your code as you type (nothing runs) and lists problems under it." },
  { "lintGlobals", "Lint: globals", "Warn about globals you set by accident (forgot local?) and names the game doesn't have (typos)." },
  { "lintUnused", "Lint: unused locals", "Notes for locals you never use and locals that hide another one with the same name." },
  { "lintFrames", "Lint: frames never placed", "Warn when a frame, texture or text is made but never given a SetPoint / SetAllPoints (it won't show)." },
  { "minimapButton", "Minimap button", "Click: design. Right-click: settings. Drag it around the minimap." },
  { "showErrors", "Errors in chat", "Also say errors in chat. They're always kept for /fsm bug." },
}

local function Build()
  local p = Panel("FramesmithSettings", { title = "Framesmith Settings", w = 440, h = 758, key = "settings", strata = "TOOLTIP" })
  p.solid = true
  SkinPanel(p)
  tinsert(UISpecialFrames, "FramesmithSettings")
  local logo = p:CreateTexture(nil, "ARTWORK")
  logo:SetSize(20, 20)
  logo:SetPoint("TOPLEFT", 10, -6)
  logo:SetTexture(ICON)
  p.title:ClearAllPoints()
  p.title:SetPoint("LEFT", logo, "RIGHT", 6, 0)
  p.rows = {}
  local prev
  for _, o in ipairs(OPTIONS) do
    local row = ToggleRow(p, o[1], o[2], o[3], function()
      RebuildGrid()
      Changed("settings")
      if UpdateMinimapButton then UpdateMinimapButton() end
    end, 400)
    if prev then row:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -2) else row:SetPoint("TOPLEFT", 20, -34) end
    p.rows[#p.rows + 1] = row
    prev = row
  end
  -- numbers
  local undoLabel = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  undoLabel:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 6, -12)
  undoLabel:SetText("Undo steps kept")
  p.undo = TextField(p, 50, function(text)
    Settings().undoSteps = math.max(5, math.min(500, math.floor(tonumber(text) or 60)))
    p.undo:Set(Settings().undoSteps)
  end)
  p.undo:SetPoint("LEFT", undoLabel, "RIGHT", 12, 0)
  TipOn(p.undo, "Undo steps", "How many changes Ctrl+Z can take back (5 to 500).")
  local gridLabel = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  gridLabel:SetPoint("LEFT", p.undo, "RIGHT", 24, 0)
  gridLabel:SetText("Grid size")
  p.gridSize = TextField(p, 40, function(text)
    Settings().gridSize = math.max(2, math.min(64, math.floor(tonumber(text) or 16)))
    p.gridSize:Set(Settings().gridSize)
    RebuildGrid()
    RefreshToolbar()
  end)
  p.gridSize:SetPoint("LEFT", gridLabel, "RIGHT", 12, 0)
  TipOn(p.gridSize, "Grid size", "Any size from 2 to 64 (the toolbar's Grid button has the usual ones).")

  -- mode and theme
  local function Pair(label, y, choices, get, set, tips)
    local fs = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetPoint("TOPLEFT", undoLabel, "BOTTOMLEFT", -4, y)
    fs:SetText(label)
    local buttons = {}
    for i, c in ipairs(choices) do
      local b = SmallButton(p, c[2], 110, function()
        set(c[1])
        for _, x in ipairs(buttons) do x.Mark() end
      end, c[2], tips and tips[i])
      b:SetPoint("TOPLEFT", fs, "TOPLEFT", 90 + (i - 1) * 114, 4)
      function b.Mark()
        if get() == c[1] then b:LockHighlight(); b:SetText("> " .. c[2]) else b:UnlockHighlight(); b:SetText(c[2]) end
      end
      buttons[i] = b
    end
    p:HookScript("OnShow", function() for _, x in ipairs(buttons) do x.Mark() end end)
    return buttons
  end
  p.mode = Pair("Mode", -22, { { "simple", "Simple" }, { "advanced", "Advanced" } }, function() return db.mode or "advanced" end,
    function(v) db.mode = v; Changed("settings"); if ns.RefreshPaletteMode then ns.RefreshPaletteMode() end end,
    { "The everyday elements and properties: frames, windows, buttons, text, checkboxes, text boxes, bars, pictures.",
      "Everything: sliders, dropdowns, scroll lists, tabs, divider lines, anchors to other elements, layers, global names, more templates." })
  p.theme = Pair("Look", -52, { { "classic", "Classic" }, { "modern", "Modern" } }, function() return Settings().theme end,
    function(v) Settings().theme = v; ApplyTheme() end)

  -- into the rest
  local tour = SmallButton(p, "Show me around", 130, function() p:Hide(); if not Designing() then StartDesigning() end; StartTour() end)
  tour:SetPoint("BOTTOMLEFT", 18, 40)
  local setup = SmallButton(p, "Setup again", 110, function() p:Hide(); ShowSetup() end, "Setup again", "The first-open questions: Simple or Advanced, the look.")
  setup:SetPoint("LEFT", tour, "RIGHT", 4, 0)
  local bug = SmallButton(p, "Report a bug", 110, function() p:Hide(); ShowBugReport() end)
  bug:SetPoint("LEFT", setup, "RIGHT", 4, 0)
  local reset = SmallButton(p, "Reset windows", 130, function() ResetPanels(); if Designing() then ShowTools() end end,
    "Reset windows", "Every Framesmith window and the status bar back where they started, at their first size.")
  reset:SetPoint("BOTTOMLEFT", 18, 14)
  local help = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  help:SetPoint("BOTTOMRIGHT", -16, 18)
  help:SetText("Commands: /fsm help   " .. VERSION)
  p:HookScript("OnShow", function()
    for _, r in ipairs(p.rows) do r:Refresh() end
    p.undo:Set(Settings().undoSteps or 60)
    p.gridSize:Set(Settings().gridSize or 16)
    ApplyTheme()
  end)
  win = p
  return p
end

function OpenOptions()
  local p = win or Build()
  p:SetShown(not p:IsShown())
end
function OptionsFrame() return win end

ns.stamps = ns.stamps or {}
ns.stamps["UI/Options.lua"] = VERSION
