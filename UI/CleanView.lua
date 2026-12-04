-- Framesmith by generalwrex. Created 2026-12-03.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/CleanView.lua
-- Hide game UI: the game's own UI goes away (bars, minimap, chat, our panels) and only your design
-- stays on the game world, for a clean look or a screenshot. Escape or the small bar at the top
-- brings everything back. Combat brings it back on its own.
-- How: the design's stage moves from UIParent to WorldFrame (same size and scale) and UIParent hides.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local clean = false
local bar

function CleanView() return clean end

local function BuildBar()
  local b = CreateFrame("Frame", "FramesmithCleanBar", WorldFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
  b:SetSize(300, 34)
  b:SetPoint("TOP", 0, -8)
  b:SetFrameStrata("FULLSCREEN_DIALOG")
  b:EnableMouse(true)
  if b.SetBackdrop then
    b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    b:SetBackdropColor(0.05, 0.05, 0.07, 0.9)
    b:SetBackdropBorderColor(0.8, 0.65, 0.2, 0.9)
  end
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.text:SetPoint("LEFT", 12, 0)
  b.text:SetText("Game UI hidden. |cffffffffEscape|r brings it back.")
  b.back = CreateFrame("Button", nil, b, "UIPanelButtonTemplate")
  b.back:SetSize(64, 22)
  b.back:SetPoint("RIGHT", -6, 0)
  b.back:SetText("Show")
  b.back:SetScript("OnClick", function() Safely("clean view", ExitCleanView) end)
  -- fades away after a moment so it's out of your screenshot; the mouse near it brings it back
  b.idle = 0
  b:SetScript("OnUpdate", function(self, elapsed)
    if self:IsMouseOver(20, -20, -20, 20) then
      self.idle = 0
      self:SetAlpha(1)
    else
      self.idle = self.idle + elapsed
      if self.idle > 3 then self:SetAlpha(math.max(0, 1 - (self.idle - 3) * 2)) end
    end
  end)
  b:EnableKeyboard(true)
  b:SetScript("OnKeyDown", function(self, key)
    if InCombatLockdown() then return end
    if key == "ESCAPE" then
      self:SetPropagateKeyboardInput(false)
      Safely("clean view", ExitCleanView)
    else
      self:SetPropagateKeyboardInput(true)
    end
  end)
  b:Hide()
  bar = b
  return b
end

function EnterCleanView()
  if clean then return end
  if InCombatLockdown() then Print("After combat.") return end
  if not Designing() then StartDesigning() end
  local stage = Stage()
  if not stage then return end
  HideMenu()
  local w, h = UIParent:GetSize()
  local scale = UIParent:GetEffectiveScale() / WorldFrame:GetEffectiveScale()
  stage:SetParent(WorldFrame)
  stage:SetScale(scale)
  stage:ClearAllPoints()
  stage:SetSize(w, h)
  stage:SetPoint("CENTER", WorldFrame, "CENTER", 0, 0)
  stage:SetFrameStrata("BACKGROUND")
  clean = true
  local b = bar or BuildBar()
  b.idle = 0
  b:SetAlpha(1)
  if not InCombatLockdown() then b:SetPropagateKeyboardInput(true) end
  b:Show()
  UIParent:Hide()
  Changed("clean")
end

function ExitCleanView()
  if not clean then return end
  clean = false
  if bar then bar:Hide() end
  local stage = Stage()
  if stage then
    stage:SetParent(UIParent)
    stage:SetScale(1)
    stage:ClearAllPoints()
    stage:SetAllPoints(UIParent)
    stage:SetFrameStrata("BACKGROUND")
  end
  if not UIParent:IsShown() then UIParent:Show() end
  Changed("clean")
end

function ToggleCleanView()
  if clean then ExitCleanView() else EnterCleanView() end
end

-- combat starts: give the game its UI back right away (this event comes just before the lock)
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:SetScript("OnEvent", function() if clean then Safely("clean view", ExitCleanView) end end)

ns.stamps = ns.stamps or {}
ns.stamps["UI/CleanView.lua"] = VERSION
