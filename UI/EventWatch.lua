-- Framesmith by generalwrex. Created 2026-12-03.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/EventWatch.lua
-- The event watcher (/fsm events, or Events in the Logic window): the game's events as they
-- happen, with their values. Filter them, pause, and click one to make an On Game Event box for
-- it (its first value is {value} in the boxes after it). Noisy events (every frame, every combat
-- log line) can be hidden.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local watch
local MAX = 300 -- events kept
local ROW_H = 18
local NOISY = { COMBAT_LOG_EVENT_UNFILTERED = true, UNIT_AURA = true, UNIT_POWER_FREQUENT = true, UNIT_POWER_UPDATE = true,
  CURSOR_CHANGED = true, UPDATE_MOUSEOVER_UNIT = true, UNIT_COMBAT = true, MODIFIER_STATE_CHANGED = true,
  ACTIONBAR_UPDATE_COOLDOWN = true, SPELL_UPDATE_COOLDOWN = true, BAG_UPDATE_COOLDOWN = true, UNIT_SPELLCAST_SUCCEEDED = true,
  UPDATE_UI_WIDGET = true, UNIT_THREAT_LIST_UPDATE = true, UNIT_ABSORB_AMOUNT_CHANGED = true, NAME_PLATE_UNIT_ADDED = true,
  NAME_PLATE_UNIT_REMOVED = true, GLOBAL_MOUSE_UP = true, GLOBAL_MOUSE_DOWN = true, UNIT_HEALTH = false }

local log = {}       -- { event, args, at }
local counts = {}
local grouped, order = {}, {} -- one entry per event (Grouped view): last values, first seen order

-- everything that fires all the time (on top of the list above)
local function Noisy(event)
  if NOISY[event] then return true end
  return event:find("^UNIT_") or event:find("^CHAT_MSG_ADDON") or event:find("COOLDOWN") or event:find("^COMBAT_LOG")
    or event:find("^UPDATE_") or event:find("^ACTIONBAR_") or event:find("^SPELL_UPDATE") or event:find("_FREQUENT$")
end

local function Joined(...)
  local parts = {}
  for i = 1, math.min(6, select("#", ...)) do parts[#parts + 1] = tostring((select(i, ...))) end
  if select("#", ...) > 6 then parts[#parts + 1] = "..." end
  return table.concat(parts, ", ")
end

function EventWatchAdd(event, ...)
  if not watch or watch.paused then return end
  if watch.hideNoisy and Noisy(event) then return end
  counts[event] = (counts[event] or 0) + 1
  if not grouped[event] then grouped[event] = {}; order[#order + 1] = event end
  grouped[event].args = Joined(...)
  grouped[event].lastAt = GetTime and GetTime() or 0
  table.insert(log, 1, { event = event, args = Joined(...), first = (...) ~= nil and tostring((...)) or "", at = GetTime and GetTime() or 0 })
  while #log > MAX do table.remove(log) end
  watch.dirty = true
end

local function Row(i)
  local r = watch.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, watch.list)
  r:SetHeight(ROW_H)
  r.bg = r:CreateTexture(nil, "BACKGROUND")
  r.bg:SetAllPoints()
  r.ev = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.ev:SetPoint("LEFT", 4, 0)
  r.ev:SetWidth(210)
  r.ev:SetJustifyH("LEFT")
  r.ev:SetWordWrap(false)
  r.args = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.args:SetPoint("LEFT", r.ev, "RIGHT", 6, 0)
  r.args:SetPoint("RIGHT", -4, 0)
  r.args:SetJustifyH("LEFT")
  r.args:SetWordWrap(false)
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(0.9, 0.45, 0.15, 0.2)
  r:SetScript("OnClick", function(self) if self.event then Safely("event box", EventWatchMakeBox, self.event) end end)
  TipOn(r, function() return r.event or "" end, function() return (r.argText or "") .. "\n\nClick: an On Game Event box for it in the Logic window." end)
  watch.rows[i] = r
  return r
end

---An On Game Event box for this event, in the Logic window (next to the others)
function EventWatchMakeBox(event)
  local w = ShowLogic()
  local x, y = NextBoxSpot(w)
  local box = LogicAddBox("gameevent", x, y, { text = event })
  if box and FocusLogicBox then FocusLogicBox(box.id) end
  return box
end

function RefreshEventWatch()
  if not (watch and watch:IsShown()) then return end
  watch.dirty = nil
  local q = (watch.search:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local n = 0
  -- "What I do": only events since the click that weren't already firing on their own before it
  local mineOnly = watch.since ~= nil
  local function Mine(ev, at)
    if not mineOnly then return true end
    return (at or 0) >= watch.since and not watch.background[ev]
  end
  local source = log
  if not watch.stream then
    -- grouped: one row per event, in the order they first came (rows don't run away)
    source = {}
    for _, ev in ipairs(order) do source[#source + 1] = { event = ev, args = grouped[ev].args, at = grouped[ev].lastAt } end
  end
  for _, e in ipairs(source) do
    if (q == "" or FuzzyScore(e.event, q)) and Mine(e.event, e.at) then
      n = n + 1
      if n > 120 then break end
      local r = Row(n)
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 0, -(n - 1) * ROW_H)
      r:SetPoint("RIGHT", watch.list, "RIGHT", 0, 0)
      r.bg:SetColorTexture(1, 1, 1, (n % 2 == 0) and 0.03 or 0)
      r.event, r.argText = e.event, e.args
      r.ev:SetText(e.event .. " |cff808080x" .. (counts[e.event] or 1) .. "|r")
      r.args:SetText(e.args)
      r:Show()
    end
  end
  for i = n + 1, #watch.rows do watch.rows[i]:Hide() end
  watch.list:SetHeight(math.max(1, n * ROW_H))
  local kinds = 0
  for _ in pairs(counts) do kinds = kinds + 1 end
  watch.count:SetText(#log .. " events, " .. kinds .. " kinds" .. (watch.paused and "  |cffff8040(paused)|r" or ""))
  watch.empty:SetShown(n == 0)
  watch.empty:SetText(mineOnly and "Now do something (open the bank, loot, target a mob)..." or "Waiting for events... (move, open a bag, target something)")
end

local function Build()
  local p = Panel("FramesmithEvents", { title = "Game events, live", w = 620, h = 380, key = "events", resizable = true, minW = 420, minH = 220, maxW = 1200, maxH = 1000, strata = TOOL_STRATA })
  p.solid = true
  SkinPanel(p)
  CloseOnEscape(p)
  p.search = TextField(p, 200, nil)
  p.search:SetPoint("TOPLEFT", 18, -30)
  p.search:SetWidth(110)
  p.search:HookScript("OnTextChanged", function() RefreshEventWatch() end)
  TipOn(p.search, "Filter", "Part of an event name (fuzzy): lev finds PLAYER_LEVEL_UP.")
  p.pause = FlatButton(p, "Pause", 60, { 1, 0.6, 0.2 }, function(self)
    p.paused = not p.paused
    self:SetText(p.paused and "Go on" or "Pause")
    RefreshEventWatch()
  end, "Pause", "Stops adding events so you can read them.", 20)
  p.pause:SetPoint("LEFT", p.search, "RIGHT", 10, 0)
  p.clear = FlatButton(p, "Clear", 54, nil, function() log, counts, grouped, order = {}, {}, {}, {}; RefreshEventWatch() end, "Clear", "Empties the list.", 20)
  p.clear:SetPoint("LEFT", p.pause, "RIGHT", 4, 0)
  p.hideNoisy = true
  p.noisy = FlatButton(p, "Noisy: hidden", 96, nil, function(self)
    p.hideNoisy = not p.hideNoisy
    self:SetText(p.hideNoisy and "Noisy: hidden" or "Noisy: shown")
  end, "Noisy events", "The ones that fire all the time (combat log, auras, cooldowns, the mouse).", 20)
  p.noisy:SetPoint("LEFT", p.clear, "RIGHT", 4, 0)
  p.mode = FlatButton(p, "Grouped", 70, nil, function(self)
    p.stream = not p.stream
    self:SetText(p.stream and "Stream" or "Grouped")
    RefreshEventWatch()
  end, "Grouped or Stream", "Grouped: one row per event with how many times and its last values (calm). Stream: every single one as it comes, newest on top.", 20)
  p.mode:SetPoint("LEFT", p.noisy, "RIGHT", 4, 0)
  p.mine = FlatButton(p, "What I do", 72, { 0.3, 0.9, 0.4 }, function(self)
    if p.since then
      p.since, p.background = nil, nil
      self:SetText("What I do")
    else
      local now = GetTime and GetTime() or 0
      p.since, p.background = now, {}
      -- what fired by itself in the last 5 seconds is background, not you
      for _, e in ipairs(log) do if (e.at or 0) >= now - 5 then p.background[e.event] = true end end
      self:SetText("|cff60ff70Showing yours|r")
    end
    RefreshEventWatch()
  end, "What I do", "Click, then do the thing (open the bank, loot, target): only the events after the click show, without the ones that were already firing on their own. Click again for all.", 20)
  p.mine:SetPoint("LEFT", p.mode, "RIGHT", 4, 0)
  p.count = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.count:SetPoint("TOPRIGHT", -16, -58)
  local head = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  head:SetPoint("TOPLEFT", 16, -56)
  head:SetText("Event                                                 Its values (click a row: a box for it)")
  local scroll, list = ScrollArea(p)
  scroll:SetPoint("TOPLEFT", 10, -72)
  scroll:SetPoint("BOTTOMRIGHT", -28, 12)
  list:SetWidth(520)
  scroll:HookScript("OnSizeChanged", function(_, sw) if sw and sw > 0 then list:SetWidth(sw) end end)
  p.list = list
  p.rows = {}
  p.empty = list:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.empty:SetPoint("TOPLEFT", 6, -6)
  p.empty:SetText("Waiting for events... (move, open a bag, target something)")
  -- listening while it's open only
  p.listener = CreateFrame("Frame")
  p.listener:SetScript("OnEvent", function(_, event, ...) EventWatchAdd(event, ...) end)
  p:HookScript("OnShow", function()
    if p.listener.RegisterAllEvents then p.listener:RegisterAllEvents() end
    RefreshEventWatch()
  end)
  p:HookScript("OnHide", function() if p.listener.UnregisterAllEvents then p.listener:UnregisterAllEvents() end end)
  -- redraw a few times a second at most
  p.tick = 0
  p:SetScript("OnUpdate", function(self, elapsed)
    self.tick = self.tick + (elapsed or 0)
    if self.dirty and self.tick > 1 then self.tick = 0; RefreshEventWatch() end
  end)
  watch = p
  return p
end

function ShowEventWatch()
  local p = watch or Build()
  p:Show()
  p:Raise()
  RefreshEventWatch()
  return p
end
function ToggleEventWatch() if watch and watch:IsShown() then watch:Hide() else ShowEventWatch() end end
function EventWatchFrame() return watch end

ns.stamps = ns.stamps or {}
ns.stamps["UI/EventWatch.lua"] = VERSION
