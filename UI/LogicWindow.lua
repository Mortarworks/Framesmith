-- Framesmith by generalwrex. Created 2026-12-03.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/LogicWindow.lua
-- The Logic window (/fsm logic, or Logic on the toolbar): boxes and cables, read left to right.
--   1. a When box (orange) starts a chain: "When okay is clicked"
--   2. Then do boxes (blue) do one thing each: "Say "Saved" in chat"
--   3. Only if boxes (green) pick the yes or the no cable: "Is showMinimap ticked?"
-- Every box reads as a sentence; click the sentence to pick the element or change the text. Drag a
-- box by its title, drag from a box's right dot to the next box's left dot to connect them,
-- right-click a dot to cut its cable, right-click empty space to add a box right there, drag empty
-- space to look around. The strip on top says how, and has Example, Tidy up and Test it. The line
-- at the bottom says what's going on (and which boxes aren't connected yet).

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local win
local BOX_W, PIN = 200, 16
local PIN_Y, PIN_GAP = -38, 20 -- first pin below the box's top, then each next one
local LIST_W = 178
local boxFrames, boxPool = {}, {}
local cablePool, cablesUsed = {}, 0
local linking -- { from, out, pin }
local dragging -- { id, sx, sy, x, y } or { pan = true, ... }

local GROUPS = {
  { key = "When", title = "1  Events", sub = "Script hooks that start a chain", color = { 0.9, 0.45, 0.15 } },
  { key = "Do", title = "2  Actions", sub = "One call per box, run in order", color = { 0.25, 0.55, 0.95 } },
  { key = "If", title = "3  Branches", sub = "if / else: a yes and a no cable", color = { 0.3, 0.75, 0.35 } },
}
local BADGE = { When = "EVENT", Do = "DO", If = "IF" }

-- Flat buttons for this window (a colored edge, dark fill, lights up on hover) instead of the
-- game's red panel buttons
local function FlatButton(parent, text, width, color, onClick, tipTitle, tipText)
  local b = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  b:SetSize(width, 22)
  if b.SetBackdrop then
    b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    b:SetBackdropColor(color[1] * 0.18, color[2] * 0.18, color[3] * 0.18, 0.95)
    b:SetBackdropBorderColor(color[1], color[2], color[3], 0.9)
  end
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.text:SetPoint("CENTER")
  b.text:SetText(text)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetPoint("TOPLEFT", 1, -1)
  hl:SetPoint("BOTTOMRIGHT", -1, 1)
  hl:SetColorTexture(color[1], color[2], color[3], 0.3)
  b:SetScript("OnMouseDown", function(self) self.text:SetPoint("CENTER", 1, -1) end)
  b:SetScript("OnMouseUp", function(self) self.text:SetPoint("CENTER", 0, 0) end)
  if onClick then b:SetScript("OnClick", function(...) Safely("button " .. text, onClick, ...) end) end
  if tipTitle then TipOn(b, tipTitle, tipText) end
  return b
end

local function Cursor(w)
  local x, y = CursorXY()
  local l, t = w.canvas:GetLeft() or 0, w.canvas:GetTop() or 0
  return x - l, y - t
end

local function Hint(text)
  if win and win.status then win.status:SetText(text or "") end
end

------------------------------------------------------------------------
-- Cables: the game's line object when there is one, little dots otherwise
------------------------------------------------------------------------
local function Cable(w)
  cablesUsed = cablesUsed + 1
  local c = cablePool[cablesUsed]
  if not c then
    c = {}
    local ok, line = pcall(w.canvas.CreateLine, w.canvas, nil, "ARTWORK")
    if ok and type(line) == "table" and line.SetStartPoint then
      line:SetThickness(3)
      c.line = line
    else
      c.dots = {}
    end
    cablePool[cablesUsed] = c
  end
  return c
end

local function DrawCable(w, c, x1, y1, x2, y2, r, g, b)
  if c.line then
    c.line:SetColorTexture(r, g, b, 0.9)
    c.line:SetStartPoint("TOPLEFT", w.canvas, x1, y1)
    c.line:SetEndPoint("TOPLEFT", w.canvas, x2, y2)
    c.line:Show()
    return
  end
  local dx, dy = x2 - x1, y2 - y1
  local n = math.max(2, math.min(80, math.floor(math.sqrt(dx * dx + dy * dy) / 6)))
  for i = 1, n do
    local d = c.dots[i]
    if not d then d = w.canvas:CreateTexture(nil, "ARTWORK"); d:SetSize(3, 3); c.dots[i] = d end
    local f = (i - 1) / (n - 1)
    d:ClearAllPoints()
    d:SetPoint("CENTER", w.canvas, "TOPLEFT", x1 + dx * f, y1 + dy * f)
    d:SetColorTexture(r, g, b, 0.9)
    d:Show()
  end
  for i = n + 1, #c.dots do c.dots[i]:Hide() end
end

local function HideCables(from)
  for i = from, #cablePool do
    local c = cablePool[i]
    if c.line then c.line:Hide() end
    for _, d in ipairs(c.dots or {}) do d:Hide() end
  end
end

------------------------------------------------------------------------
-- Boxes
------------------------------------------------------------------------
local NEEDS_ELEMENT = { click = true, changed = true, shown = true, hidden = true, show = true, hide = true, toggle = true,
  settext = true, setvalue = true, check = true, ifchecked = true, ifshown = true }

local function OpenEditor(box)
  local k = LOGIC_KINDS[box.kind]
  win.editBox = box
  win.edit.title:SetText(LogicSentence(box))
  win.edit.label:SetText(k.code and "Your Lua (Enter: new line; Ctrl+Enter or Done: finished)"
    or (k.text and (box.kind == "slash" and "The command (with the /)" or "The text")
    or (box.kind == "wait" and "How many seconds" or "The number")))
  win.edit.help:SetText((box.kind == "settext" or box.kind == "print")
    and "|cffffd100{value}|r = the value that started it (slider number, typed text, the pick, on / off).  |cffffd100{name}|r = any element's value by its name." or "")
  win.edit.box:SetText(tostring((k.code and box.v.code) or (k.text and box.v.text) or box.v.number or ""))
  win.edit.box:SetMultiLine(k.code and true or false)
  win.edit:Show()
  win.edit.box:SetFocus()
  win.edit.box:HighlightText()
end

-- What clicking a box's sentence does: pick the element and / or change the text / number
local function EditValues(box, owner)
  local k = LOGIC_KINDS[box.kind]
  local items = {}
  if NEEDS_ELEMENT[box.kind] then
    items[#items + 1] = { title = true, text = "Which one?" }
    local list = LogicElements(box.kind)
    if #list == 0 then items[#items + 1] = { text = "(nothing of the right kind in your design yet)", disabled = true } end
    for _, n in ipairs(list) do
      items[#items + 1] = { text = n.name .. " |cff999999" .. TYPES[n.type].label .. "|r", checked = box.v.element == n.id,
        func = function() LogicSet(box.id, "element", n.id) end }
    end
  end
  if k.bool then
    items[#items + 1] = { title = true, text = "Tick or untick?" }
    items[#items + 1] = { text = "Tick it", checked = box.v.bool, func = function() LogicSet(box.id, "bool", true) end }
    items[#items + 1] = { text = "Untick it", checked = not box.v.bool, func = function() LogicSet(box.id, "bool", false) end }
  end
  if k.text or k.number or k.code then
    if #items == 0 then OpenEditor(box) return end
    items[#items + 1] = { title = true, text = k.code and "Lua" or (k.text and "Text" or "Number") }
    items[#items + 1] = { text = k.code and "Edit the Lua..." or ("Change the " .. (k.text and "text" or "number") .. "..."),
      func = function() OpenEditor(box) end }
  end
  if #items > 0 then ShowMenu(owner, items) end
end

local function Pin(parent, kind)
  local p = CreateFrame("Button", nil, parent)
  p:SetSize(PIN, PIN)
  p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  p.ring = p:CreateTexture(nil, "ARTWORK")
  p.ring:SetPoint("CENTER")
  p.ring:SetSize(PIN, PIN)
  p.ring:SetTexture("Interface\\COMMON\\Indicator-Gray")
  p.ring:SetVertexColor(0, 0, 0, 0.9)
  p.dot = p:CreateTexture(nil, "OVERLAY")
  p.dot:SetPoint("CENTER")
  p.dot:SetSize(PIN - 4, PIN - 4)
  p.dot:SetTexture("Interface\\COMMON\\Indicator-Gray")
  local hl = p:CreateTexture(nil, "HIGHLIGHT")
  hl:SetPoint("CENTER")
  hl:SetSize(PIN + 6, PIN + 6)
  hl:SetTexture("Interface\\COMMON\\Indicator-Yellow")
  hl:SetBlendMode("ADD")
  p.label = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  p.kind = kind
  return p
end

-- A box and its parts (title, sentence, pins) on one level above the canvas
function RaiseBox(w, f, level)
  local base = (w.canvas:GetFrameLevel() or 1) + level
  f:SetFrameLevel(base)
  for _, c in ipairs({ f:GetChildren() }) do if c.SetFrameLevel then c:SetFrameLevel(base + 1) end end
end

local function MakeBox(w)
  local f = CreateFrame("Frame", nil, w.canvas, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(BOX_W, 72)
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f:SetBackdropColor(0.09, 0.1, 0.13, 0.97)
  end
  -- title bar: a colored badge (WHEN / THEN / IF) and what kind of box it is; drag it to move
  f.head = CreateFrame("Button", nil, f)
  f.head:SetPoint("TOPLEFT", 1, -1)
  f.head:SetPoint("TOPRIGHT", -1, -1)
  f.head:SetHeight(20)
  f.head:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  f.headBg = f.head:CreateTexture(nil, "BACKGROUND")
  f.headBg:SetAllPoints()
  f.badge = f.head:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.badge:SetPoint("LEFT", 6, 0)
  f.title = f.head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.title:SetPoint("LEFT", f.badge, "RIGHT", 6, 0)
  f.title:SetPoint("RIGHT", -18, 0)
  f.title:SetJustifyH("LEFT")
  f.title:SetWordWrap(false)
  f.grip = f.head:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.grip:SetPoint("RIGHT", -5, 0)
  f.grip:SetText(":::")
  -- the sentence: click to pick the element / change the text
  f.value = CreateFrame("Button", nil, f)
  f.value:SetPoint("TOPLEFT", 14, -26)
  f.value:SetPoint("TOPRIGHT", -14, -26)
  f.value:SetHeight(40)
  f.value.text = f.value:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.value.text:SetPoint("TOPLEFT", 0, 0)
  f.value.text:SetPoint("TOPRIGHT", 0, 0)
  f.value.text:SetJustifyH("LEFT")
  f.value.text:SetJustifyV("TOP")
  f.value.text:SetSpacing(2)
  local vhl = f.value:CreateTexture(nil, "HIGHLIGHT")
  vhl:SetPoint("TOPLEFT", -4, 2)
  vhl:SetPoint("BOTTOMRIGHT", 4, -2)
  vhl:SetColorTexture(1, 1, 1, 0.07)
  f.note = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.note:SetPoint("BOTTOMLEFT", 14, 6)
  f.note:SetPoint("BOTTOMRIGHT", -14, 6)
  f.note:SetJustifyH("LEFT")
  f.pinIn = Pin(f, "in")
  f.pinIn:SetPoint("CENTER", f, "TOPLEFT", 0, PIN_Y)
  f.pins = {}
  f.head:SetScript("OnMouseDown", function(self, mouse)
    if mouse ~= "LeftButton" or not f.box then return end
    -- the box you grab comes to the front
    w.topLevel = (w.topLevel or 400) + 3
    RaiseBox(w, f, w.topLevel)
    local x, y = Cursor(w)
    dragging = { id = f.box.id, sx = x, sy = y, x = f.box.x, y = f.box.y }
    Mark()
  end)
  f.head:SetScript("OnMouseUp", function() if dragging and dragging.id then dragging = nil; Changed("logic move") end end)
  f.head:SetScript("OnClick", function(self, mouse)
    if mouse ~= "RightButton" or not f.box then return end
    local id = f.box.id
    ShowMenu(nil, {
      { title = true, text = LogicSentence(f.box, true) },
      { text = "Change it...", func = function() EditValues(f.box, f.value) end },
      { text = "Copy this box", func = function()
        local b = f.box
        LogicAddBox(b.kind, b.x + 24, b.y - 24, CopyDeep(b.v))
      end },
      { text = "Cut all its cables", func = function()
        LogicUnlink(id, "in")
        for _, o in ipairs(LogicOuts(f.box.kind)) do LogicUnlink(id, o) end
      end },
      { text = "|cffff5555Delete|r", func = function() LogicDeleteBox(id) end },
    })
  end)
  TipOn(f.head, function() return f.box and LOGIC_KINDS[f.box.kind].label or "" end,
    function() return f.box and (LOGIC_KINDS[f.box.kind].tip or "") or "" end,
    "Drag to move. Right-click: copy, cut cables, delete.", "ANCHOR_TOP")
  f.value:SetScript("OnClick", function(self) if f.box then EditValues(f.box, self) end end)
  TipOn(f.value, "Click to change", function()
    if not f.box then return "" end
    local k = LOGIC_KINDS[f.box.kind]
    local what = {}
    if NEEDS_ELEMENT[f.box.kind] then what[#what + 1] = "which element" end
    if k.text then what[#what + 1] = "the text" end
    if k.number then what[#what + 1] = "the number" end
    if k.bool then what[#what + 1] = "tick or untick" end
    if k.code then what[#what + 1] = "the Lua" end
    return "Pick " .. table.concat(what, ", ") .. "."
  end, nil, "ANCHOR_BOTTOM")
  f.pinIn:SetScript("OnClick", function(self, mouse) if mouse == "RightButton" and f.box then LogicUnlink(f.box.id, "in") end end)
  TipOn(f.pinIn, "Comes in here", "A cable from the box before this one plugs in here. Right-click: cut it.", nil, "ANCHOR_LEFT")
  return f
end

local function OutPin(w, f, i, name)
  local p = f.pins[i]
  if not p then
    p = Pin(f, "out")
    p.label:SetPoint("RIGHT", p, "LEFT", -3, 0)
    p:SetScript("OnMouseDown", function(self, mouse)
      if mouse ~= "LeftButton" or not f.box then return end
      linking = { from = f.box.id, out = self.name, pin = self }
      Hint("|cffffd100Now let go on the left dot of the box that should run next.|r  (Let go anywhere else to cancel.)")
    end)
    p:SetScript("OnMouseUp", function(self, mouse)
      if mouse ~= "LeftButton" or not linking then return end
      local l = linking
      linking = nil
      -- dropped on an in pin?
      for _, bf in pairs(boxFrames) do
        if bf.box and bf:IsShown() and bf.pinIn:IsShown() and bf.pinIn:IsMouseOver() then
          LogicLink(l.from, l.out, bf.box.id)
          return
        end
      end
      Changed("logic")
    end)
    p:SetScript("OnClick", function(self, mouse) if mouse == "RightButton" and f.box then LogicUnlink(f.box.id, self.name) end end)
    TipOn(p, function() return p.name == "out" and "Then..." or (p.name == "yes" and "If yes..." or "If no...") end,
      "Drag from this dot to the left dot of the box that should run next. Right-click: cut the cable.", nil, "ANCHOR_RIGHT")
    f.pins[i] = p
  end
  p.name = name
  p:ClearAllPoints()
  p:SetPoint("CENTER", f, "TOPRIGHT", 0, PIN_Y - (i - 1) * PIN_GAP)
  if name == "yes" then p.dot:SetVertexColor(0.35, 0.9, 0.4); p.label:SetText("|cff60e070yes|r")
  elseif name == "no" then p.dot:SetVertexColor(0.95, 0.35, 0.3); p.label:SetText("|cffff6050no|r")
  else p.dot:SetVertexColor(1, 1, 1); p.label:SetText("|cff999999then|r") end
  p:Show()
  return p
end

-- Which boxes are part of a chain, which aren't yet, and which still need an element picked
local function Health(g)
  local hasIn, hasOut = {}, {}
  for _, l in ipairs(g.links) do hasIn[l.to] = true; hasOut[l.from] = true end
  local loose, missing, chains = 0, 0, 0
  local state = {}
  for id, box in pairs(g.boxes) do
    local k = LOGIC_KINDS[box.kind]
    local connected = k.event and hasOut[id] or (not k.event and hasIn[id])
    local needs = NEEDS_ELEMENT[box.kind] and not (box.v.element and Node(box.v.element))
    if k.event and hasOut[id] then chains = chains + 1 end
    if not connected then loose = loose + 1 end
    if needs then missing = missing + 1 end
    state[id] = { connected = connected, needs = needs, event = k.event }
  end
  return state, loose, missing, chains
end

local function StatusText(g, loose, missing, chains, count)
  if count == 0 then return "Add an |cffff9933event|r from the list, or open |cffffd100Samples|r." end
  local parts = {}
  parts[#parts + 1] = chains == 1 and "1 chain" or (chains .. " chains")
  if missing > 0 then parts[#parts + 1] = "|cffff6040" .. missing .. (missing == 1 and " box needs" or " boxes need") .. " a frame (red [pick one])|r" end
  if loose > 0 then parts[#parts + 1] = "|cffffd100" .. loose .. (loose == 1 and " box" or " boxes") .. " not wired (dimmed)|r" end
  if missing == 0 and loose == 0 then parts[#parts + 1] = "|cff40ff40ready|r: Test runs it, Export > Lua shows the code" end
  return table.concat(parts, "   ·   ")
end

function RefreshLogic()
  local w = win
  if not (w and w:IsShown() and project) then return end
  local g = Graph()
  w.title:SetText("Logic: " .. project.name)
  local state, loose, missing, chains = Health(g)
  local live, count = {}, 0
  for id, box in pairs(g.boxes) do
    live[id] = true
    count = count + 1
    local f = boxFrames[id]
    if not f then
      f = table.remove(boxPool) or MakeBox(w)
      boxFrames[id] = f
      RaiseBox(w, f, 2 + (id % 120) * 3) -- newer boxes on top
    end
    f.box = box
    local k = LOGIC_KINDS[box.kind]
    local c = k.color
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", w.canvas, "TOPLEFT", box.x + (g.panX or 0), box.y + (g.panY or 0))
    f.badge:SetText(BADGE[k.group] or "")
    f.title:SetText(k.label)
    f.headBg:SetColorTexture(c[1] * 0.55, c[2] * 0.55, c[3] * 0.55, 1)
    local hint = LogicLuaHint(box)
    f.value.text:SetText(LogicSentence(box) .. (hint ~= "" and ("\n|cff7f8a9a" .. (hint:gsub("|", "||")) .. "|r") or ""))
    local st = state[id]
    if f.SetBackdropBorderColor then
      if st.needs then f:SetBackdropBorderColor(1, 0.3, 0.2, 1)
      else f:SetBackdropBorderColor(c[1], c[2], c[3], 1) end
    end
    f:SetAlpha(st.connected and 1 or 0.6)
    f.note:SetText(not st.connected and "not wired" or "")
    f.pinIn:SetShown(LogicHasIn(box.kind))
    f.pinIn.dot:SetVertexColor(c[1], c[2], c[3])
    local outs = LogicOuts(box.kind)
    for i, name in ipairs(outs) do OutPin(w, f, i, name) end
    for i = #outs + 1, #f.pins do f.pins[i]:Hide() end
    -- tall enough for the sentence, the pins and the note
    local th = f.value.text:GetStringHeight() or 14
    if th <= 0 then th = 14 end
    f.value:SetHeight(math.max(16, th))
    f:SetHeight(math.max(26 + th + (f.note:GetText() ~= "" and 22 or 12), -PIN_Y + (#outs - 1) * PIN_GAP + 18, 64))
    f:Show()
  end
  for id, f in pairs(boxFrames) do
    if not live[id] then f:Hide(); f.box = nil; boxFrames[id] = nil; boxPool[#boxPool + 1] = f end
  end
  -- cables
  cablesUsed = 0
  for _, l in ipairs(g.links) do
    local a, b = boxFrames[l.from], boxFrames[l.to]
    if a and b then
      local outs = LogicOuts(a.box.kind)
      local idx = 1
      for i, n in ipairs(outs) do if n == l.out then idx = i end end
      local x1 = a.box.x + (g.panX or 0) + BOX_W
      local y1 = a.box.y + (g.panY or 0) + PIN_Y - (idx - 1) * PIN_GAP
      local x2 = b.box.x + (g.panX or 0)
      local y2 = b.box.y + (g.panY or 0) + PIN_Y
      local c = l.out == "no" and { 0.95, 0.35, 0.3 } or l.out == "yes" and { 0.35, 0.9, 0.4 } or { 0.9, 0.9, 0.9 }
      DrawCable(w, Cable(w), x1, y1, x2, y2, c[1], c[2], c[3])
    end
  end
  w.cablesDrawn = cablesUsed
  HideCables(cablesUsed + 1)
  w.empty:SetShown(count == 0)
  if not linking then Hint(StatusText(g, loose, missing, chains, count)) end
end

-- Where a new box goes: right of the newest box (a chain reads left to right), next row when the
-- view runs out; the first one at the top left of what you're looking at. Never on another box.
function NextBoxSpot(w)
  local g = Graph()
  local panX, panY = g.panX or 0, g.panY or 0
  local cw, ch = w.canvas:GetWidth() or 700, w.canvas:GetHeight() or 400
  local newest
  for _, b in pairs(g.boxes) do if not newest or b.id > newest.id then newest = b end end
  local x, y = 24 - panX, -24 - panY
  if newest then
    x, y = newest.x + BOX_W + 50, newest.y
    if x + BOX_W + panX > cw - 10 then x, y = 24 - panX, newest.y - 110 end
  end
  local function Clear(px, py)
    for _, b in pairs(g.boxes) do
      if px < b.x + BOX_W + 10 and px + BOX_W + 10 > b.x and py > b.y - 90 and py - 90 < b.y then return false end
    end
    return true
  end
  for _ = 1, 60 do
    if Clear(x, y) then break end
    y = y - 100
    if y + panY < -(ch - 60) then y = -24 - panY; x = x + BOX_W + 50 end
  end
  return Round(x), Round(y)
end

---Tidy up: each chain on its own row, left to right; yes / no branches stacked under each other;
---boxes that aren't in a chain go in a row at the bottom.
function LogicTidy()
  local g = Graph()
  local COL, ROW = BOX_W + 56, 110
  Edit("logic tidy", function()
    local placed = {}
    local function Place(box, col, row)
      if placed[box.id] then return 0 end
      placed[box.id] = true
      box.x, box.y = 24 + col * COL, -24 - row * ROW
      local used = 0
      for _, out in ipairs(LogicOuts(box.kind)) do
        local nxt = LogicNext(g, box.id, out)
        if nxt then used = used + math.max(1, Place(nxt, col + 1, row + used)) end
      end
      return math.max(1, used)
    end
    local ids = {}
    for id in pairs(g.boxes) do ids[#ids + 1] = id end
    table.sort(ids)
    local row = 0
    for _, id in ipairs(ids) do
      local b = g.boxes[id]
      if LOGIC_KINDS[b.kind].event then row = row + Place(b, 0, row) end
    end
    local col = 0
    for _, id in ipairs(ids) do
      local b = g.boxes[id]
      if not placed[id] then
        b.x, b.y = 24 + col * COL, -24 - row * ROW
        placed[id] = true
        col = col + 1
        if col >= 4 then col = 0; row = row + 1 end
      end
    end
    g.panX, g.panY = 0, 0
  end)
end

---Example: a small chain made from what's in the design (a button and a label if there are any)
function LogicExample()
  local button, label, slider
  Walk(function(n)
    if n.type == "Button" and not button then button = n end
    if n.type == "Label" and not label then label = n end
    if n.type == "Slider" and not slider then slider = n end
  end)
  local x, y = NextBoxSpot(win)
  local first
  Mark()
  if slider and label then
    first = LogicAddBox("changed", x, y, { element = slider.id })
    local b = LogicAddBox("settext", x + BOX_W + 50, y, { element = label.id, text = "Value: {value}" })
    LogicLink(first.id, "out", b.id)
  elseif button then
    first = LogicAddBox("click", x, y, { element = button.id })
    local b = LogicAddBox("print", x + BOX_W + 50, y, { text = "You clicked {value}!" })
    local c = LogicAddBox("sound", x + 2 * (BOX_W + 50), y, { number = 856 })
    LogicLink(first.id, "out", b.id)
    LogicLink(b.id, "out", c.id)
  else
    first = LogicAddBox("load", x, y)
    local b = LogicAddBox("print", x + BOX_W + 50, y, { text = "My addon is here!" })
    LogicLink(first.id, "out", b.id)
  end
  return first
end

-- the add-a-box menu (right-click on empty space): grouped like the list on the left
local function AddMenu(x, y)
  local items = {}
  for _, grp in ipairs(GROUPS) do
    items[#items + 1] = { title = true, text = grp.title }
    for _, key in ipairs(LOGIC_ORDER) do
      local k = LOGIC_KINDS[key]
      if k.group == grp.key then
        items[#items + 1] = { text = k.label, func = function() LogicAddBox(key, x, y) end }
      end
    end
  end
  ShowMenu(nil, items)
end

-- one row in the list on the left: a colored stripe and the box's name
local function AddRow(list, key, k, width, onClick)
  local b = CreateFrame("Button", nil, list)
  b:SetSize(width, 20)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.bg:SetColorTexture(1, 1, 1, 0.03)
  b.stripe = b:CreateTexture(nil, "ARTWORK")
  b.stripe:SetPoint("TOPLEFT")
  b.stripe:SetPoint("BOTTOMLEFT")
  b.stripe:SetWidth(4)
  b.stripe:SetColorTexture(k.color[1], k.color[2], k.color[3], 1)
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.text:SetPoint("LEFT", 12, 0)
  b.text:SetPoint("RIGHT", -18, 0)
  b.text:SetJustifyH("LEFT")
  b.text:SetText(k.label)
  b.plus = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.plus:SetPoint("RIGHT", -6, 0)
  b.plus:SetText("+")
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(k.color[1], k.color[2], k.color[3], 0.25)
  b:SetScript("OnClick", function() Safely("logic add", onClick) end)
  TipOn(b, k.label, (k.say and ("Reads like: |cffffffff" .. k.say:gsub("{el}", "|cffffd100something|r"):gsub("{(%w+)}", "...") .. "|r\n") or "") .. (k.tip or ""),
    "Click to add it.", "ANCHOR_RIGHT")
  return b
end

local function Build()
  local w = Panel("FramesmithLogic", { title = "Logic", w = 980, h = 640, key = "logic", resizable = true, minW = 760, minH = 420, maxW = 1800, maxH = 1200, strata = TOOL_STRATA })
  w.solid = true
  SkinPanel(w)
  CloseOnEscape(w)
  -- the list of boxes to add, in three numbered groups
  local scroll, list = ScrollArea(w)
  scroll:SetPoint("TOPLEFT", 10, -28)
  scroll:SetPoint("BOTTOMLEFT", 10, 30)
  scroll:SetWidth(LIST_W)
  list:SetWidth(LIST_W - 4)
  local y = 2
  w.addRows = {}
  for _, grp in ipairs(GROUPS) do
    local h = list:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h:SetPoint("TOPLEFT", 0, -y)
    h:SetText(grp.title)
    h:SetTextColor(grp.color[1], grp.color[2], grp.color[3])
    local s = list:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    s:SetPoint("TOPLEFT", 0, -(y + 16))
    s:SetText(grp.sub)
    y = y + 32
    for _, key in ipairs(LOGIC_ORDER) do
      local k = LOGIC_KINDS[key]
      if k.group == grp.key then
        local b = AddRow(list, key, k, LIST_W - 8, function()
          local x, y2 = NextBoxSpot(w)
          LogicAddBox(key, x, y2)
        end)
        b:SetPoint("TOPLEFT", 0, -y)
        w.addRows[key] = b
        y = y + 22
      end
    end
    y = y + 8
  end
  list:SetHeight(y + 4)

  -- the bar on top: how to wire it, plus Samples / Example / Tidy / Test
  local strip = CreateFrame("Frame", nil, w)
  strip:SetPoint("TOPLEFT", LIST_W + 22, -28)
  strip:SetPoint("TOPRIGHT", -12, -28)
  strip:SetHeight(30)
  local sbg = strip:CreateTexture(nil, "BACKGROUND")
  sbg:SetAllPoints()
  sbg:SetColorTexture(1, 1, 1, 0.04)
  local GREEN, GOLD, GRAY = { 0.3, 0.9, 0.4 }, { 1, 0.82, 0 }, { 0.6, 0.65, 0.75 }
  strip.test = FlatButton(strip, "|cff60ff70>|r  Test", 66, GREEN, function() w:Hide(); EnterTestMode() end, "Test",
    "Closes this and starts test mode: the chains run for real. Escape comes back.")
  strip.test:SetPoint("RIGHT", -4, 0)
  strip.tidy = FlatButton(strip, "Tidy", 54, GRAY, function() LogicTidy() end, "Tidy",
    "One row per chain, left to right; yes / no branches stacked.")
  strip.tidy:SetPoint("RIGHT", strip.test, "LEFT", -4, 0)
  strip.example = FlatButton(strip, "Example", 66, GRAY, function() LogicExample() end, "Example",
    "Adds a small working chain built from your design.")
  strip.example:SetPoint("RIGHT", strip.tidy, "LEFT", -4, 0)
  strip.samples = FlatButton(strip, "Samples", 66, GOLD, function(self) ShowMenu(self, SampleMenuItems()) end, "Samples",
    "Opens a sample project (design + logic) to look at, test and export.")
  strip.samples:SetPoint("RIGHT", strip.example, "LEFT", -4, 0)
  strip.steps = strip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  strip.steps:SetPoint("LEFT", 10, 0)
  strip.steps:SetPoint("RIGHT", strip.samples, "LEFT", -8, 0)
  strip.steps:SetJustifyH("LEFT")
  strip.steps:SetWordWrap(false)
  strip.steps:SetText("|cffff9933Event|r  >  |cff5599ffActions|r  >  |cff60c070Branches|r     |cff999999wire right dot to left dot|r")
  w.strip = strip

  -- the canvas
  local canvas = CreateFrame("Frame", nil, w, BackdropTemplateMixin and "BackdropTemplate" or nil)
  canvas:SetPoint("TOPLEFT", LIST_W + 22, -62)
  canvas:SetPoint("BOTTOMRIGHT", -12, 30)
  if canvas.SetClipsChildren then canvas:SetClipsChildren(true) end
  local bg = canvas:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.045, 0.05, 0.065, 1)
  canvas:EnableMouse(true)
  canvas:SetScript("OnMouseDown", function(self, mouse)
    local x, y2 = Cursor(w)
    if mouse == "RightButton" then
      local g = Graph()
      AddMenu(Round(x - (g.panX or 0) - 10), Round(y2 - (g.panY or 0) + 10))
      return
    end
    if mouse ~= "LeftButton" then return end
    local g = Graph()
    dragging = { pan = true, sx = x, sy = y2, x = g.panX or 0, y = g.panY or 0 }
    Hint("Panning")
  end)
  canvas:SetScript("OnMouseUp", function() if dragging and dragging.pan then dragging = nil; RefreshLogic() end end)
  w.canvas = canvas
  w.empty = CreateFrame("Frame", nil, canvas)
  w.empty:SetSize(460, 150)
  w.empty:SetPoint("CENTER")
  w.empty.title = w.empty:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  w.empty.title:SetPoint("TOP", 0, 0)
  w.empty.title:SetText("No logic yet")
  w.empty.text = w.empty:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  w.empty.text:SetPoint("TOP", w.empty.title, "BOTTOM", 0, -10)
  w.empty.text:SetWidth(440)
  w.empty.text:SetSpacing(3)
  w.empty.text:SetText("An event becomes a script hook; each box wired after it is a line in that function.\n|cffff9933On Click okay|r  >  |cff5599ffPrint \"Saved\"|r  >  |cff5599ffHide settingsWindow|r\n\nAdd boxes from the list or right-click here.")
  w.empty.example = FlatButton(w.empty, "Example", 90, { 0.6, 0.65, 0.75 }, function() LogicExample() end)
  w.empty.example:SetPoint("TOPRIGHT", w.empty.text, "BOTTOM", -4, -12)
  w.empty.samples = FlatButton(w.empty, "Samples", 90, { 1, 0.82, 0 }, function(self) ShowMenu(self, SampleMenuItems()) end)
  w.empty.samples:SetPoint("TOPLEFT", w.empty.text, "BOTTOM", 4, -12)

  -- what's going on, at the bottom
  w.status = w:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  w.status:SetPoint("BOTTOMLEFT", LIST_W + 24, 10)
  w.status:SetPoint("BOTTOMRIGHT", -14, 10)
  w.status:SetJustifyH("LEFT")
  w.status:SetWordWrap(false)
  w.helpLine = w:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  w.helpLine:SetPoint("BOTTOMLEFT", 12, 10)
  w.helpLine:SetWidth(LIST_W)
  w.helpLine:SetJustifyH("LEFT")
  w.helpLine:SetText("Right-click the board: add here")

  -- the temporary cable while linking, box dragging and panning
  w.tempCable = { dots = {} }
  w:SetScript("OnUpdate", function()
    if dragging then
      local x, y2 = Cursor(w)
      local g = Graph()
      if dragging.pan then
        g.panX = Round(dragging.x + (x - dragging.sx))
        g.panY = Round(dragging.y + (y2 - dragging.sy))
      else
        local b = g.boxes[dragging.id]
        if b then b.x = Round(dragging.x + (x - dragging.sx)); b.y = Round(dragging.y + (y2 - dragging.sy)) end
      end
      RefreshLogic()
    end
    if linking and linking.pin then
      local px, py = linking.pin:GetCenter()
      local l, t = canvas:GetLeft() or 0, canvas:GetTop() or 0
      local x, y2 = Cursor(w)
      if px then
        local ok, line = pcall(canvas.CreateLine, canvas, nil, "OVERLAY")
        w.tempCable = w.tempCable.line and w.tempCable or ((ok and type(line) == "table" and line.SetStartPoint) and { line = line } or w.tempCable)
        if w.tempCable.line then w.tempCable.line:SetThickness(2) end
        DrawCable(w, w.tempCable, px - l, py - t, x, y2, 1, 0.82, 0)
      end
    elseif w.tempCable then
      if w.tempCable.line then w.tempCable.line:Hide() end
      for _, d in ipairs(w.tempCable.dots or {}) do d:Hide() end
    end
  end)

  -- editing a text / number / Lua value
  local edit = CreateFrame("Frame", nil, w, BackdropTemplateMixin and "BackdropTemplate" or nil)
  edit:SetSize(440, 190)
  edit:SetPoint("CENTER", canvas, "CENTER")
  edit:SetFrameLevel(w:GetFrameLevel() + 50)
  edit.solid = true
  themed.panels[edit] = true
  SkinPanel(edit)
  edit:EnableMouse(true)
  edit.title = edit:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  edit.title:SetPoint("TOPLEFT", 14, -12)
  edit.title:SetPoint("TOPRIGHT", -14, -12)
  edit.title:SetJustifyH("LEFT")
  edit.title:SetWordWrap(false)
  edit.label = edit:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  edit.label:SetPoint("TOPLEFT", 14, -34)
  local escroll = CreateFrame("ScrollFrame", nil, edit, "UIPanelScrollFrameTemplate")
  escroll:SetPoint("TOPLEFT", 14, -52)
  escroll:SetPoint("BOTTOMRIGHT", -34, 64)
  local ebg = edit:CreateTexture(nil, "ARTWORK")
  ebg:SetPoint("TOPLEFT", escroll, "TOPLEFT", -4, 4)
  ebg:SetPoint("BOTTOMRIGHT", escroll, "BOTTOMRIGHT", 4, -4)
  ebg:SetColorTexture(0, 0, 0, 0.45)
  local ebox = CreateFrame("EditBox", nil, escroll)
  ebox:SetAutoFocus(false)
  ebox:SetFontObject("ChatFontNormal")
  ebox:SetWidth(380)
  escroll:SetScrollChild(ebox)
  edit.box = ebox
  edit.help = edit:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  edit.help:SetPoint("BOTTOMLEFT", 14, 38)
  edit.help:SetPoint("BOTTOMRIGHT", -14, 38)
  edit.help:SetJustifyH("LEFT")
  local function Done()
    local b = win.editBox
    if b then
      local k = LOGIC_KINDS[b.kind]
      local text = ebox:GetText() or ""
      if k.code then LogicSet(b.id, "code", text)
      elseif k.text then LogicSet(b.id, "text", text)
      elseif k.number then LogicSet(b.id, "number", tonumber(text) or b.v.number) end
    end
    win.editBox = nil
    edit:Hide()
  end
  ebox:SetScript("OnEnterPressed", function(self)
    if self:IsMultiLine() and not IsControlKeyDown() then self:Insert("\n") return end
    Done()
  end)
  ebox:SetScript("OnEscapePressed", function() win.editBox = nil; edit:Hide() end)
  edit.ok = FlatButton(edit, "Done", 80, { 0.3, 0.9, 0.4 }, Done)
  edit.ok:SetPoint("BOTTOMRIGHT", -12, 10)
  edit.cancel = FlatButton(edit, CANCEL or "Cancel", 80, { 0.6, 0.65, 0.75 }, function() win.editBox = nil; edit:Hide() end)
  edit.cancel:SetPoint("RIGHT", edit.ok, "LEFT", -4, 0)
  edit:Hide()
  w.edit = edit

  w.Refresh = RefreshLogic
  w.OnResized = RefreshLogic
  w:HookScript("OnShow", RefreshLogic)
  w:HookScript("OnHide", function() linking, dragging = nil, nil end)
  OnChanged(function(what) if what ~= "drag" and w:IsShown() then RefreshLogic() end end)
  win = w
  return w
end

function ShowLogic()
  EnsureProject()
  local w = win or Build()
  w:Show()
  w:Raise()
  RefreshLogic()
  return w
end
function ToggleLogic() if win and win:IsShown() then win:Hide() else ShowLogic() end end
function LogicFrame() return win end
function LogicBoxFrame(id) return boxFrames[id] end

ns.stamps = ns.stamps or {}
ns.stamps["UI/LogicWindow.lua"] = VERSION
