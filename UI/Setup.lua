-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/Setup.lua
-- The first time you open Framesmith: Simple or Advanced, the look, then the tour (or straight in).
-- Closing it counts as done (Simple stays). /fsm setup runs it again.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local W, H = 460, 380
local win

local function BigChoice(parent, title, text, onClick)
  local b = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  b:SetSize(196, 150)
  if b.SetBackdrop then
    b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    b:SetBackdropColor(0.1, 0.1, 0.12, 0.9)
    b:SetBackdropBorderColor(1, 0.82, 0, 0.9)
  end
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetPoint("TOPLEFT", 3, -3)
  hl:SetPoint("BOTTOMRIGHT", -3, 3)
  hl:SetColorTexture(1, 0.82, 0, 0.12)
  b.title = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  b.title:SetPoint("TOP", 0, -12)
  b.title:SetText(title)
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.text:SetPoint("TOPLEFT", 12, -40)
  b.text:SetWidth(172)
  b.text:SetJustifyH("LEFT")
  b.text:SetText(text)
  b:SetScript("OnClick", function() Safely("setup", onClick) end)
  return b
end

local function Finish(tour)
  db.setupDone = true
  if win then win:Hide() end
  if not Designing() then StartDesigning() end
  if tour then C_Timer.After(0.3, function() Safely("tour", StartTour) end) end
end

local function Build()
  local p = Panel("FramesmithSetup", { title = "Welcome to Framesmith", w = W, h = H, key = "setup", strata = "TOOLTIP" })
  p.solid = true
  SkinPanel(p)
  p:HookScript("OnHide", function()
    if db.mode == nil then db.mode = "simple" end
    db.setupDone = true
  end)

  local p1 = CreateFrame("Frame", nil, p)
  p1:SetPoint("TOPLEFT", 0, -30)
  p1:SetPoint("BOTTOMRIGHT")
  local hello = p1:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  hello:SetPoint("TOPLEFT", 24, -6)
  hello:SetWidth(W - 48)
  hello:SetJustifyH("LEFT")
  hello:SetText("Build addon windows right on the game screen, try them out, and get clean Lua for your addon.\n\nHow much do you want to see?")
  p.simple = BigChoice(p1, "Simple", "The everyday parts: frames, windows, buttons, text, checkboxes, text boxes, bars, pictures. Fewer settings on screen.\n\nSwitch any time in Settings.", function()
    db.mode = "simple"; p.ShowPage(2)
  end)
  p.simple:SetPoint("TOPLEFT", 24, -80)
  p.advanced = BigChoice(p1, "Advanced", "Everything: sliders, dropdowns, scroll lists, tabs, anchoring to other elements, layers, global names, line up and spread out.", function()
    db.mode = "advanced"; p.ShowPage(2)
  end)
  p.advanced:SetPoint("TOPRIGHT", -24, -80)

  local p2 = CreateFrame("Frame", nil, p)
  p2:SetPoint("TOPLEFT", 0, -30)
  p2:SetPoint("BOTTOMRIGHT")
  local head = p2:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  head:SetPoint("TOPLEFT", 24, -6)
  head:SetWidth(W - 48)
  head:SetJustifyH("LEFT")
  head:SetText("A few choices (all of them are in Settings later):")
  local rows = {}
  local prev
  for _, key in ipairs({ "snap", "grid", "keys", "minimapButton" }) do
    for _, o in ipairs(OPTIONS) do
      if o[1] == key then
        local r = ToggleRow(p2, o[1], o[2], o[3], function() if UpdateMinimapButton then UpdateMinimapButton() end end, W - 48)
        if prev then r:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -2) else r:SetPoint("TOPLEFT", 24, -34) end
        rows[#rows + 1] = r
        prev = r
      end
    end
  end
  local look = p2:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  look:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -16)
  look:SetText("Look")
  p.looks = {}
  for i, t in ipairs({ { "classic", "Classic" }, { "modern", "Modern" } }) do
    local b = SmallButton(p2, t[2], 100, function()
      Settings().theme = t[1]
      ApplyTheme()
      for _, x in ipairs(p.looks) do x.Mark() end
    end)
    b:SetPoint("LEFT", look, "RIGHT", 16 + (i - 1) * 104, 0)
    function b.Mark() if Settings().theme == t[1] then b:LockHighlight() else b:UnlockHighlight() end end
    p.looks[i] = b
  end
  local back = SmallButton(p2, "Back", 80, function() p.ShowPage(1) end, nil, nil, 24)
  back:SetPoint("BOTTOMLEFT", 24, 18)
  p.tourB = SmallButton(p2, "Show me around", 140, function() Finish(true) end, "Show me around", "Opens the designer and walks you through it (a minute).", 24)
  p.tourB:SetPoint("BOTTOMRIGHT", -24, 18)
  p.skip = SmallButton(p2, "Start designing", 130, function() Finish(false) end, nil, nil, 24)
  p.skip:SetPoint("RIGHT", p.tourB, "LEFT", -6, 0)

  function p.ShowPage(n)
    p1:SetShown(n == 1)
    p2:SetShown(n == 2)
    for _, r in ipairs(rows) do r:Refresh() end
    for _, x in ipairs(p.looks) do x.Mark() end
    p.page = n
  end
  win = p
  return p
end

function ShowSetup()
  local p = win or Build()
  p:Show()
  p.ShowPage(1)
  ApplyTheme()
  return p
end
function SetupFrame() return win end

---First open: the setup instead of the designer
function MaybeShowSetup()
  if db.setupDone then return false end
  ShowSetup()
  return true
end

ns.stamps = ns.stamps or {}
ns.stamps["UI/Setup.lua"] = VERSION
