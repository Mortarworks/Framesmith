-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/Tour.lua
-- The tour: a gold frame around each part and a note beside it, Back / Next / Close. Steps marked
-- advanced only show in Advanced mode. /fsm tour, the ? on the toolbar, or the end of setup.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local callout, glow
local step, steps = 0, nil

local function Bar(key) return function() local b = ToolbarFrame() return b and (key and b[key] or b) end end
local function PanelPart(key) return function() return panels[key] end end

TOUR_STEPS = {
  { title = "Framesmith", target = Bar(),
    text = "You design right on the game screen. Everything you make is a real game frame, and it all saves as you go." },
  { title = "Projects", target = Bar("project"),
    text = "Your designs, by name. Make as many as you like, copy them, rename them." },
  { title = "Toolbox", target = PanelPart("palette"),
    text = "Click an element to add it (into the frame you picked), or drag it right where you want it. Type in the box to find one. Ready-made pieces and Samples are at the bottom." },
  { title = "On the screen", target = Bar(),
    text = "Drag an element to move it, drag the gold grips to resize. Drop it on a frame to put it inside. Right-click it for the menu." },
  { title = "Elements", target = PanelPart("tree"),
    text = "Everything in the design as a tree. Drag a row onto a frame to put it inside, or between rows to change the order. Up, Down, In and Out do the same with clicks." },
  { title = "Properties", target = PanelPart("inspector"),
    text = "Name, size, where it sits, and its look: text, colors, pictures, what a button does." },
  { title = "Where it sits", advanced = true, target = PanelPart("inspector"),
    text = "Pick which of its points sticks to which point of its frame (or of another element in the same frame). It stays put when you change these." },
  { title = "Undo", target = Bar("undo"),
    text = "Ctrl+Z and Ctrl+Y work too. Arrow keys nudge, Shift+arrows move a grid step, Ctrl+D duplicates." },
  { title = "Snap and grid", target = Bar("snap"),
    text = "In View: Snap makes moving and resizing jump to the grid; set its size, show center lines, pick which windows show, or Reset windows." },
  { title = "Line up", advanced = true, target = Bar("align"),
    text = "In Edit: Ctrl-click a few elements, then Line up their edges, spread them evenly or give them the same size." },
  { title = "Test", target = Bar("test"),
    text = "Try it for real: buttons click, checkboxes tick, tabs switch, windows drag and close. Escape comes back, everything as you designed it." },
  { title = "Export", target = Bar("export"),
    text = "In File: your design as clean Lua for your addon, as a whole starter addon, or as a string to share. Import reads any of them back." },
  { title = "Code", target = Bar("code"),
    text = "In Tools: a Lua editor right in the game, with colors, line numbers and snippets, and it checks your code as you type (nothing runs until you click Run)." },
  { title = "Logic", target = Bar("logic"),
    text = "In Tools: make it do things without code: a When box (a button clicked...) cabled to Do boxes (show, hide, set text, play a sound...). Test mode runs it, Export writes it as Lua." },
  { title = ".toc", target = Bar("toc"),
    text = "In Tools: your addon's .toc (title, saved data, icon, category and more, all filled in for you) and Files (one .lua or a file per window)." },
  { title = "Settings", target = Bar("settings"),
    text = "In Tools: Simple or Advanced, Classic or Modern, and a switch for everything. Help lists the commands." },
}

local function Build()
  glow = CreateFrame("Frame", "FramesmithTourGlow", UIParent)
  glow:SetFrameStrata("TOOLTIP")
  glow:EnableMouse(false)
  -- just the outline (it sits above our panels: a fill would cover the part it points at)
  local function Edge(p1, p2, w, h)
    local t = glow:CreateTexture(nil, "OVERLAY")
    t:SetColorTexture(1, 0.82, 0, 1)
    t:SetPoint(p1); t:SetPoint(p2)
    if w then t:SetWidth(w) else t:SetHeight(h) end
  end
  Edge("TOPLEFT", "TOPRIGHT", nil, 2)
  Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
  Edge("TOPLEFT", "BOTTOMLEFT", 2)
  Edge("TOPRIGHT", "BOTTOMRIGHT", 2)
  glow:Hide()

  local c = CreateFrame("Frame", "FramesmithTour", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  c:SetSize(290, 150)
  c:SetFrameStrata("TOOLTIP")
  -- the note (and its buttons) always draws above the outline
  glow:SetFrameLevel(2)
  c:SetFrameLevel(40)
  c:SetClampedToScreen(true)
  c:EnableMouse(true)
  c.solid = true
  themed.panels[c] = true
  themed.roots[c] = true
  SkinPanel(c)
  c:Hide()
  c.count = c:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  c.count:SetPoint("TOPRIGHT", -12, -10)
  c.title = c:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  c.title:SetPoint("TOPLEFT", 12, -10)
  c.title:SetWidth(210)
  c.title:SetJustifyH("LEFT")
  c.text = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  c.text:SetPoint("TOPLEFT", 12, -30)
  c.text:SetWidth(266)
  c.text:SetJustifyH("LEFT")
  c.back = SmallButton(c, "Back", 64, function() ShowStep(step - 1) end, nil, nil, 20)
  c.back:SetPoint("BOTTOMLEFT", 10, 10)
  c.next = SmallButton(c, "Next", 64, function() ShowStep(step + 1) end, nil, nil, 20)
  c.next:SetPoint("BOTTOMRIGHT", -10, 10)
  c.close = SmallButton(c, "Close", 64, function() EndTour() end, nil, nil, 20)
  c.close:SetPoint("RIGHT", c.next, "LEFT", -4, 0)
  c:EnableKeyboard(true)
  if c.SetPropagateKeyboardInput then c:SetPropagateKeyboardInput(true) end
  c:SetScript("OnKeyDown", function(self, key)
    if InCombatLockdown() then return end
    if key == "ESCAPE" then
      self:SetPropagateKeyboardInput(false)
      EndTour()
    else
      self:SetPropagateKeyboardInput(true)
    end
  end)
  callout = c
end

function ShowStep(n)
  if not steps then return end
  if n < 1 then n = 1 end
  if n > #steps then return EndTour() end
  step = n
  local s = steps[n]
  local target = s.target and s.target()
  if target and not target:IsShown() then
    -- a panel you hid: show it for the tour
    for key, f in pairs(panels) do if f == target then TogglePanel(key, true) end end
  end
  if target and not target:IsShown() then target = nil end
  callout.title:SetText(s.title)
  callout.text:SetText(s.text)
  callout.count:SetText(n .. " / " .. #steps)
  callout.back:SetEnabled(n > 1)
  callout.next:SetText(n == #steps and "Done" or "Next")
  callout:ClearAllPoints()
  glow:ClearAllPoints()
  if target then
    glow:SetPoint("TOPLEFT", target, "TOPLEFT", -4, 4)
    glow:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 4, -4)
    glow:Show()
    -- beside the part, on whichever side has room
    local l, r, t, b = target:GetLeft(), target:GetRight(), target:GetTop(), target:GetBottom()
    local w, h = ScreenSize()
    if b and b > 200 and t and t > h - 80 then
      callout:SetPoint("TOP", target, "BOTTOM", 0, -12)
    elseif r and r + 310 < w then
      callout:SetPoint("TOPLEFT", target, "TOPRIGHT", 12, 0)
    else
      callout:SetPoint("TOPRIGHT", target, "TOPLEFT", -12, 0)
    end
  else
    glow:Hide()
    callout:SetPoint("CENTER")
  end
  callout:Show()
  callout:Raise()
end

function StartTour()
  if InCombatLockdown() then return Print("After combat.") end
  if not callout then Build() end
  if not Designing() then StartDesigning() end
  steps = {}
  for _, s in ipairs(TOUR_STEPS) do
    if not (s.advanced and IsSimple()) then steps[#steps + 1] = s end
  end
  ShowStep(1)
end

function EndTour()
  if db then db.tourSeen = true end
  if callout then callout:Hide() end
  if glow then glow:Hide() end
  steps, step = nil, 0
end

function TourStep() return step, steps and #steps or 0 end
function TourFrame() return callout end

ns.stamps = ns.stamps or {}
ns.stamps["UI/Tour.lua"] = VERSION
