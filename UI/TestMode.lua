-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/TestMode.lua
-- Test mode: our handles and panels step aside and your design works like it will in game
-- (buttons click, checkboxes tick, sliders slide, tabs switch, windows drag and close).
-- Back to designing puts every element back the way you designed it.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local testing = false
local banner

function TestMode() return testing end

local function BuildBanner()
  local b = CreateFrame("Frame", "FramesmithTestBanner", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  b:SetSize(380, 44)
  b:SetPoint("TOP", 0, -8)
  b:SetFrameStrata(TOOL_STRATA)
  b:EnableMouse(true)
  b.solid = true
  themed.panels[b] = true
  themed.roots[b] = true
  SkinPanel(b)
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  b.text:SetPoint("LEFT", 14, 0)
  b.text:SetText("|cff40ff40Testing|r: click around.")
  b.back = SmallButton(b, "Back to designing", 150, function() ExitTestMode() end, "Back to designing",
    "Puts every element back the way you designed it. Escape does the same.")
  b.back:SetPoint("RIGHT", -10, 0)
  b:EnableKeyboard(true)
  if not InCombatLockdown() then b:SetPropagateKeyboardInput(true) end
  b:SetScript("OnKeyDown", function(self, key)
    if InCombatLockdown() then return end
    if key == "ESCAPE" then
      self:SetPropagateKeyboardInput(false)
      Safely("test mode", ExitTestMode)
    else
      self:SetPropagateKeyboardInput(true)
    end
  end)
  b:Hide()
  banner = b
  return b
end

function TestBanner() return banner end

function EnterTestMode()
  if testing then return end
  if InCombatLockdown() then Print("After combat.") return end
  if not Designing() then StartDesigning() end
  testing = true
  HideMenu()
  HideTools()
  RebuildGrid()
  local b = banner or BuildBanner()
  if ApplyTheme then Safely("theme", ApplyTheme) end
  b:Show()
  Changed("test")
  LogicStartRuntime() -- game events, timers and slash commands, for real while testing
  LogicFire("load")
end

function ExitTestMode()
  if not testing then return end
  testing = false
  LogicStopRuntime()
  if banner then banner:Hide() end
  -- a fresh draw: tabs back on their page, closed windows back, dropdowns back to their pick
  for _, n in ipairs(AllNodes()) do
    local f = WidgetOf(n.id)
    if f then f.testPage, f.picked, f.tested = nil, nil, nil end
  end
  RebuildGrid()
  if Designing() then ShowTools() end
  Changed("design")
end

function ToggleTestMode()
  if testing then ExitTestMode() else EnterTestMode() end
end

ns.stamps = ns.stamps or {}
ns.stamps["UI/TestMode.lua"] = VERSION
