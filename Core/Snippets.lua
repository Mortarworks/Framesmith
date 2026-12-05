-- Framesmith by generalwrex. Created 2026-12-04.
-- Read the LICENSE file before using any of this code.
-- Framesmith: Core/Snippets.lua
-- Ready-to-paste Lua for WoW Forever addons, for the code window's Snippets button.
-- Each one: name, group (menu heading), tip (tooltip) and code. "MyAddon" is the name to change.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

-- menu headings, in this order
SNIPPET_GROUPS = { "Basics", "Events", "Saved data", "Timers", "Frames", "Forever" }

SNIPPETS = {
  {
    name = "Slash command", group = "Basics",
    tip = "Type /myaddon in chat to run it. Anything after the command comes in as msg.",
    code = [=[
-- Slash command: /myaddon (and /ma)
SLASH_MYADDON1 = "/myaddon"
SLASH_MYADDON2 = "/ma"
SlashCmdList["MYADDON"] = function(msg)
  msg = (msg or ""):lower()
  if msg == "help" then
    print("MyAddon: /myaddon help, /myaddon show")
  elseif msg == "show" then
    print("MyAddon: show something here")
  else
    print("MyAddon: try /myaddon help")
  end
end
]=],
  },
  {
    name = "Colored chat message", group = "Basics",
    tip = "Prints to chat with your addon's name in color. A pipe, cff and six hex digits start a color; a pipe and r end it.",
    code = [=[
-- Colored chat message
local function Say(msg)
  print("|cff33ff99MyAddon:|r " .. tostring(msg))
end
Say("Hello! |cffffd100Gold text|r and |cffff5555red text|r.")
]=],
  },
  {
    name = "Event frame (loaded + login)", group = "Events",
    tip = "Runs code when your addon's saved data is loaded (ADDON_LOADED) and when you enter the world (PLAYER_LOGIN).",
    code = [=[
-- Event frame: your saved data is ready on ADDON_LOADED, the game world on PLAYER_LOGIN
local addonName = ...
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, arg1)
  if event == "ADDON_LOADED" and arg1 == addonName then
    MyAddonDB = MyAddonDB or {}
    self:UnregisterEvent("ADDON_LOADED")
  elseif event == "PLAYER_LOGIN" then
    print("MyAddon loaded. Hi!")
  end
end)
]=],
  },
  {
    name = "Hook a game function", group = "Events",
    tip = "Runs your code right after one of the game's functions, without breaking it (hooksecurefunc).",
    code = [=[
-- Run code after a game function (the game's own code runs first, untouched)
hooksecurefunc("ToggleGameMenu", function()
  print("MyAddon: the game menu was toggled")
end)
-- or a method on a frame:
-- hooksecurefunc(GameTooltip, "SetUnit", function(tooltip, unit) end)
]=],
  },
  {
    name = "Saved data with defaults", group = "Saved data",
    tip = "Settings that stay after /reload and logout: one table for the account, one per character. Add the two ## lines to your .toc.",
    code = [=[
-- Saved data. Put these two lines in your .toc:
-- ## SavedVariables: MyAddonDB
-- ## SavedVariablesPerCharacter: MyAddonCharDB
local addonName = ...
local DEFAULTS = { scale = 1, showMinimap = true }   -- shared by all your characters
local CHAR_DEFAULTS = { seenIntro = false }          -- one per character

local function FillDefaults(saved, defaults)
  for key, value in pairs(defaults) do
    if saved[key] == nil then saved[key] = value end
  end
  return saved
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, event, name)
  if name ~= addonName then return end
  MyAddonDB = FillDefaults(MyAddonDB or {}, DEFAULTS)
  MyAddonCharDB = FillDefaults(MyAddonCharDB or {}, CHAR_DEFAULTS)
  self:UnregisterEvent("ADDON_LOADED")
end)
]=],
  },
  {
    name = "Run later (C_Timer.After)", group = "Timers",
    tip = "Runs code once, a few seconds from now.",
    code = [=[
-- Run code once, 2 seconds from now
C_Timer.After(2, function()
  print("MyAddon: 2 seconds later")
end)
]=],
  },
  {
    name = "Repeat (C_Timer.NewTicker)", group = "Timers",
    tip = "Runs code every few seconds, a set number of times or until you cancel it.",
    code = [=[
-- Run code every 5 seconds (keep the ticker to stop it later)
local count = 0
local ticker = C_Timer.NewTicker(5, function(self)
  count = count + 1
  print("MyAddon: tick " .. count)
  if count >= 3 then self:Cancel() end
end)
-- ticker:Cancel() stops it from anywhere
-- C_Timer.NewTicker(5, fn, 10) runs it 10 times only
]=],
  },
  {
    name = "Movable window", group = "Frames",
    tip = "A window you drag by holding the left mouse button. It stays on the screen (clamped) and closes with its X.",
    code = [=[
-- A window you can drag around (it can't leave the screen)
local win = CreateFrame("Frame", "MyAddonWindow", UIParent, "BasicFrameTemplateWithInset")
win:SetSize(300, 200)
win:SetPoint("CENTER")
win:SetMovable(true)
win:SetClampedToScreen(true)
win:EnableMouse(true)
win:RegisterForDrag("LeftButton")
win:SetScript("OnDragStart", win.StartMoving)
win:SetScript("OnDragStop", win.StopMovingOrSizing)
win.title = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
win.title:SetPoint("TOP", 0, -5)
win.title:SetText("MyAddon")
tinsert(UISpecialFrames, "MyAddonWindow") -- Escape closes it
]=],
  },
  {
    name = "Button with a click", group = "Frames",
    tip = "A standard red game button that does something when you click it.",
    code = [=[
-- A button that does something when clicked
local button = CreateFrame("Button", nil, UIParent, "UIPanelButtonTemplate")
button:SetSize(120, 24)
button:SetPoint("CENTER", 0, -60)
button:SetText("Click me")
button:SetScript("OnClick", function(self, mouseButton)
  print("MyAddon: clicked with " .. mouseButton)
end)
]=],
  },
  {
    name = "Tooltip on hover", group = "Frames",
    tip = "Shows the game's tooltip (GameTooltip) while the mouse is over a frame.",
    code = [=[
-- Tooltip while the mouse is over a frame (here: a button)
local hoverMe = CreateFrame("Button", nil, UIParent, "UIPanelButtonTemplate")
hoverMe:SetSize(120, 24)
hoverMe:SetPoint("CENTER", 0, -90)
hoverMe:SetText("Hover me")
hoverMe:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:AddLine("MyAddon")
  GameTooltip:AddLine("Some help text that wraps when it's long.", 1, 1, 1, true)
  GameTooltip:Show()
end)
hoverMe:SetScript("OnLeave", function() GameTooltip:Hide() end)
]=],
  },
  {
    name = "Health bar (secret values)", group = "Forever",
    tip = "On Forever, health and power are secret: no math or joining text with them. Pass them straight to a bar or SetFormattedText. issecretvalue(v) tells you.",
    code = [=[
-- Health bar. On Forever UnitHealth/UnitPower give "secret" values: you can't do math or
-- join text with them. Pass them straight to SetValue / SetMinMaxValues / SetText / SetFormattedText.
local bar = CreateFrame("StatusBar", nil, UIParent)
bar:SetSize(200, 18)
bar:SetPoint("CENTER", 0, -130)
bar:SetStatusBarTexture("Interface/TargetingFrame/UI-StatusBar")
bar:SetStatusBarColor(0.1, 0.8, 0.1)
bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
bar.text:SetPoint("CENTER")

local function UpdateHealth()
  local hp, maxHp = UnitHealth("player"), UnitHealthMax("player")
  bar:SetMinMaxValues(0, maxHp)
  bar:SetValue(hp)
  bar.text:SetFormattedText("%s / %s", hp, maxHp) -- the game formats it, so secrets are fine
  if not issecretvalue(hp) then
    -- only here can you do math with it
    -- local percent = hp / maxHp * 100
  end
end

bar:RegisterUnitEvent("UNIT_HEALTH", "player")
bar:RegisterUnitEvent("UNIT_MAXHEALTH", "player")
bar:RegisterEvent("PLAYER_ENTERING_WORLD")
bar:SetScript("OnEvent", UpdateHealth)
]=],
  },
  {
    name = "Full player name", group = "Forever",
    tip = "On Forever UnitName gives the first name and the surname separately. This joins them.",
    code = [=[
-- Full name. On Forever UnitName gives the first name and the surname apart.
local function PlayerFullName()
  local first, last = UnitName("player")
  if last and last ~= "" then return first .. " " .. last end
  return first
end
print("MyAddon: you are " .. tostring(PlayerFullName()))
]=],
  },
  {
    name = "Item count", group = "Forever",
    tip = "How many of an item you have. Forever has C_Item.GetItemCount (the old plain GetItemCount isn't there).",
    code = [=[
-- How many of an item you have (C_Item.GetItemCount; plain GetItemCount isn't on Forever)
local ITEM_ID = 6948 -- Hearthstone
local inBags = C_Item.GetItemCount(ITEM_ID)
local withBank = C_Item.GetItemCount(ITEM_ID, true)
print(("MyAddon: %d in your bags, %d with the bank"):format(inBags, withBank))
]=],
  },
  {
    name = "Money text", group = "Forever",
    tip = "Your gold as text, like 12 Gold 34 Silver 56 Copper (C_CurrencyInfo.GetCoinText).",
    code = [=[
-- Your money as text (amounts are in copper)
local money = GetMoney()
print("MyAddon: you have " .. C_CurrencyInfo.GetCoinText(money))
]=],
  },
}

---The menu items for the code window: one title row per group, then its snippets.
---onPick(snippet) runs when one is clicked.
function SnippetMenuItems(onPick)
  local items = {}
  for _, group in ipairs(SNIPPET_GROUPS) do
    local first = true
    for _, s in ipairs(SNIPPETS) do
      if s.group == group then
        if first then items[#items + 1] = { title = true, text = group }; first = false end
        items[#items + 1] = { text = s.name, tip = s.tip, func = function() onPick(s) end }
      end
    end
  end
  return items
end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Snippets.lua"] = VERSION
