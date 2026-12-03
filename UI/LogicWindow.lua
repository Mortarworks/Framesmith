-- Framesmith by generalwrex. Created 2026-12-03.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/LogicWindow.lua
-- The Logic window (/fsm logic, or Logic on the toolbar): boxes and cables. Add a box from the
-- list on the left; drag a box by its title; drag from an out pin (right side) to another box's in
-- pin (left side) to connect them; right-click a pin to cut its cable, a box for its menu. Drag
-- the empty space to look around. Every change is an undo step and saves with the project.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local win
local BOX_W, PIN = 168, 14
local boxFrames, boxPool = {}, {}
local cablePool, cablesUsed = {}, 0
local linking -- { from, out, pin }
local dragging -- { id, sx, sy, x, y } or { pan = true, ... }

local function Cursor(w)
  local x, y = CursorXY()
  local l, t = w.canvas:GetLeft() or 0, w.canvas:GetTop() or 0
  return x - l, y - t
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

local function ValueText(box)
  local k = LOGIC_KINDS[box.kind]
  local parts = {}
  if NEEDS_ELEMENT[box.kind] then
    local el = box.v.element and Node(box.v.element)
    parts[#parts + 1] = el and ("|cffffd100" .. el.name .. "|r") or "|cff999999(pick an element)|r"
  end
  if k.text then parts[#parts + 1] = Quote(box.v.text or ""):gsub("|", "||") end
  if k.number then parts[#parts + 1] = tostring(box.v.number or 0) .. (box.kind == "wait" and " s" or "") end
  if k.bool then parts[#parts + 1] = box.v.bool and "tick" or "untick" end
  if k.code then parts[#parts + 1] = (box.v.code or ""):gsub("\n", " "):sub(1, 40) end
  return table.concat(parts, "  ")
end

-- What clicking the value line does: pick the element, then edit the text / number
local function EditValues(box, owner)
  local k = LOGIC_KINDS[box.kind]
  local items = {}
  if NEEDS_ELEMENT[box.kind] then
    items[#items + 1] = { title = true, text = "Which element" }
    local list = LogicElements(box.kind)
    if #list == 0 then items[#items + 1] = { text = "(none of the right kind in the design)", disabled = true } end
    for _, n in ipairs(list) do
      items[#items + 1] = { text = n.name .. " |cff999999" .. TYPES[n.type].label .. "|r", checked = box.v.element == n.id,
        func = function() LogicSet(box.id, "element", n.id) end }
    end
  end
  if k.bool then
    items[#items + 1] = { title = true, text = "Tick or untick" }
    items[#items + 1] = { text = "Tick it", checked = box.v.bool, func = function() LogicSet(box.id, "bool", true) end }
    items[#items + 1] = { text = "Untick it", checked = not box.v.bool, func = function() LogicSet(box.id, "bool", false) end }
  end
  if k.text or k.number or k.code then
    items[#items + 1] = { text = k.code and "Edit the Lua..." or ("Change the " .. (k.text and "text" or "number") .. "..."), func = function()
      win.editBox = box
      win.edit.label:SetText(k.code and "Lua (Enter: new line, Ctrl+Enter or the button: done)" or (k.text and "Text" or (box.kind == "wait" and "Seconds" or "Number")))
      win.edit.box:SetText(tostring((k.code and box.v.code) or (k.text and box.v.text) or box.v.number or ""))
      win.edit.box:SetMultiLine(k.code and true or false)
      win.edit:Show()
      win.edit.box:SetFocus()
      win.edit.box:HighlightText()
    end }
  end
  if #items > 0 then ShowMenu(owner, items) end
end

local function Pin(parent, kind)
  local p = CreateFrame("Button", nil, parent)
  p:SetSize(PIN, PIN)
  p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  p.dot = p:CreateTexture(nil, "OVERLAY")
  p.dot:SetPoint("CENTER")
  p.dot:SetSize(10, 10)
  p.dot:SetTexture("Interface\\COMMON\\Indicator-Gray")
  p.ring = p:CreateTexture(nil, "ARTWORK")
  p.ring:SetAllPoints()
  p.ring:SetColorTexture(0, 0, 0, 0.6)
  local hl = p:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 0.82, 0, 0.5)
  p.label = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  p.kind = kind
  return p
end

-- A box and its parts (title, value line, pins) on one level above the canvas
function RaiseBox(w, f, level)
  local base = (w.canvas:GetFrameLevel() or 1) + level
  f:SetFrameLevel(base)
  for _, c in ipairs({ f:GetChildren() }) do if c.SetFrameLevel then c:SetFrameLevel(base + 1) end end
end

local function MakeBox(w)
  local f = CreateFrame("Frame", nil, w.canvas, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(BOX_W, 64)
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f:SetBackdropColor(0.1, 0.11, 0.14, 0.97)
  end
  f.head = CreateFrame("Button", nil, f)
  f.head:SetPoint("TOPLEFT", 1, -1)
  f.head:SetPoint("TOPRIGHT", -1, -1)
  f.head:SetHeight(20)
  f.head:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  f.headBg = f.head:CreateTexture(nil, "BACKGROUND")
  f.headBg:SetAllPoints()
  f.title = f.head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.title:SetPoint("LEFT", 6, 0)
  f.title:SetPoint("RIGHT", -6, 0)
  f.title:SetJustifyH("LEFT")
  f.title:SetWordWrap(false)
  f.value = CreateFrame("Button", nil, f)
  f.value:SetPoint("TOPLEFT", 16, -24)
  f.value:SetPoint("TOPRIGHT", -16, -24)
  f.value:SetHeight(32)
  f.value.text = f.value:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.value.text:SetAllPoints()
  f.value.text:SetJustifyH("LEFT")
  f.value.text:SetJustifyV("TOP")
  local vhl = f.value:CreateTexture(nil, "HIGHLIGHT")
  vhl:SetAllPoints()
  vhl:SetColorTexture(1, 1, 1, 0.06)
  f.pinIn = Pin(f, "in")
  f.pinIn:SetPoint("CENTER", f, "TOPLEFT", 0, -34)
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
      { title = true, text = LOGIC_KINDS[f.box.kind].label },
      { text = "Duplicate", func = function()
        local b = f.box
        local copy = LogicAddBox(b.kind, b.x + 24, b.y - 24, CopyDeep(b.v))
      end },
      { text = "Cut all its cables", func = function()
        LogicUnlink(id, "in")
        for _, o in ipairs(LogicOuts(f.box.kind)) do LogicUnlink(id, o) end
      end },
      { text = "|cffff5555Delete|r", func = function() LogicDeleteBox(id) end },
    })
  end)
  f.value:SetScript("OnClick", function(self) if f.box then EditValues(f.box, self) end end)
  f.pinIn:SetScript("OnClick", function(self, mouse) if mouse == "RightButton" and f.box then LogicUnlink(f.box.id, "in") end end)
  TipOn(f.pinIn, "In", "Drag a cable from another box's out pin to here. Right-click: cut.", nil, "ANCHOR_BOTTOMLEFT")
  return f
end

local function OutPin(w, f, i, name)
  local p = f.pins[i]
  if not p then
    p = Pin(f, "out")
    p.label:SetPoint("RIGHT", p, "LEFT", -2, 0)
    p:SetScript("OnMouseDown", function(self, mouse)
      if mouse ~= "LeftButton" or not f.box then return end
      linking = { from = f.box.id, out = self.name, pin = self }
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
    TipOn(p, function() return p.name == "out" and "Out" or (p.name == "yes" and "Yes" or "No") end,
      "Drag from here to another box's in pin. Right-click: cut.", nil, "ANCHOR_BOTTOMRIGHT")
    f.pins[i] = p
  end
  p.name = name
  p:ClearAllPoints()
  p:SetPoint("CENTER", f, "TOPRIGHT", 0, -34 - (i - 1) * 18)
  p.label:SetText(name == "out" and "" or (name == "yes" and "yes" or "no"))
  p:Show()
  return p
end

function RefreshLogic()
  local w = win
  if not (w and w:IsShown() and project) then return end
  local g = Graph()
  w.title:SetText("Logic: " .. project.name)
  local live = {}
  for id, box in pairs(g.boxes) do
    live[id] = true
    local f = boxFrames[id]
    if not f then
      f = table.remove(boxPool) or MakeBox(w)
      boxFrames[id] = f
      RaiseBox(w, f, 2 + (id % 120) * 3) -- newer boxes on top
    end
    f.box = box
    local k = LOGIC_KINDS[box.kind]
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", w.canvas, "TOPLEFT", box.x + (g.panX or 0), box.y + (g.panY or 0))
    f.title:SetText(k.label)
    f.headBg:SetColorTexture(k.color[1] * 0.6, k.color[2] * 0.6, k.color[3] * 0.6, 1)
    if f.SetBackdropBorderColor then f:SetBackdropBorderColor(k.color[1], k.color[2], k.color[3], 1) end
    f.value.text:SetText(ValueText(box))
    f.pinIn:SetShown(LogicHasIn(box.kind))
    local outs = LogicOuts(box.kind)
    for i, name in ipairs(outs) do OutPin(w, f, i, name) end
    for i = #outs + 1, #f.pins do f.pins[i]:Hide() end
    f:SetHeight(math.max(60, 30 + #outs * 18 + 10))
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
      local y1 = a.box.y + (g.panY or 0) - 34 - (idx - 1) * 18
      local x2 = b.box.x + (g.panX or 0)
      local y2 = b.box.y + (g.panY or 0) - 34
      local c = l.out == "no" and { 0.9, 0.35, 0.3 } or l.out == "yes" and { 0.35, 0.85, 0.4 } or { 0.95, 0.95, 0.95 }
      DrawCable(w, Cable(w), x1, y1, x2, y2, c[1], c[2], c[3])
    end
  end
  w.cablesDrawn = cablesUsed
  HideCables(cablesUsed + 1)
  local n = 0
  for _ in pairs(g.boxes) do n = n + 1 end
  w.empty:SetShown(n == 0)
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
    x, y = newest.x + BOX_W + 40, newest.y
    if x + BOX_W + panX > cw - 10 then x, y = 24 - panX, newest.y - 100 end
  end
  local function Clear(px, py)
    for _, b in pairs(g.boxes) do
      if px < b.x + BOX_W + 10 and px + BOX_W + 10 > b.x and py > b.y - 80 and py - 80 < b.y then return false end
    end
    return true
  end
  for _ = 1, 60 do
    if Clear(x, y) then break end
    y = y - 90
    if y + panY < -(ch - 60) then y = -24 - panY; x = x + BOX_W + 40 end
  end
  return Round(x), Round(y)
end

local function Build()
  local w = Panel("FramesmithLogic", { title = "Logic", w = 920, h = 560, key = "logic", resizable = true, minW = 640, minH = 380, maxW = 1800, maxH = 1200, strata = TOOL_STRATA })
  w.solid = true
  SkinPanel(w)
  CloseOnEscape(w)
  -- the list of boxes to add
  local scroll, list = ScrollArea(w)
  scroll:SetPoint("TOPLEFT", 10, -28)
  scroll:SetPoint("BOTTOMLEFT", 10, 12)
  scroll:SetWidth(150)
  list:SetWidth(146)
  local y = 0
  local lastGroup
  w.addRows = {}
  for _, key in ipairs(LOGIC_ORDER) do
    local k = LOGIC_KINDS[key]
    if k.group ~= lastGroup then
      local h = Heading(list, k.group == "When" and "When (starts it)" or (k.group == "Do" and "Do" or "If (yes / no)"), 140)
      h:SetPoint("TOPLEFT", 0, -y)
      y = y + 20
      lastGroup = k.group
    end
    local b = SmallButton(list, k.label, 140, function()
      local x, y2 = NextBoxSpot(w)
      LogicAddBox(key, x, y2)
    end, k.label, k.tip, 20)
    b:SetPoint("TOPLEFT", 0, -y)
    w.addRows[key] = b
    y = y + 22
  end
  list:SetHeight(y + 4)
  -- the canvas
  local canvas = CreateFrame("Frame", nil, w, BackdropTemplateMixin and "BackdropTemplate" or nil)
  canvas:SetPoint("TOPLEFT", 172, -28)
  canvas:SetPoint("BOTTOMRIGHT", -12, 12)
  if canvas.SetClipsChildren then canvas:SetClipsChildren(true) end
  local bg = canvas:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.05, 0.055, 0.07, 1)
  canvas:EnableMouse(true)
  canvas:SetScript("OnMouseDown", function(self, mouse)
    if mouse ~= "LeftButton" then return end
    local x, y2 = Cursor(w)
    local g = Graph()
    dragging = { pan = true, sx = x, sy = y2, x = g.panX or 0, y = g.panY or 0 }
  end)
  canvas:SetScript("OnMouseUp", function() if dragging and dragging.pan then dragging = nil end end)
  w.canvas = canvas
  w.empty = canvas:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  w.empty:SetPoint("CENTER")
  w.empty:SetWidth(420)
  w.empty:SetText("Add a When box from the left (When clicked, say), then Do boxes, and drag a cable from each box's right pin to the next one's left pin. Test mode runs it; Export writes it as Lua.")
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
  edit:SetSize(380, 150)
  edit:SetPoint("CENTER", canvas, "CENTER")
  edit:SetFrameLevel(w:GetFrameLevel() + 50)
  edit.solid = true
  themed.panels[edit] = true
  SkinPanel(edit)
  edit:EnableMouse(true)
  edit.label = edit:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  edit.label:SetPoint("TOPLEFT", 12, -10)
  local escroll = CreateFrame("ScrollFrame", nil, edit, "UIPanelScrollFrameTemplate")
  escroll:SetPoint("TOPLEFT", 12, -28)
  escroll:SetPoint("BOTTOMRIGHT", -32, 40)
  local ebox = CreateFrame("EditBox", nil, escroll)
  ebox:SetAutoFocus(false)
  ebox:SetFontObject("ChatFontNormal")
  ebox:SetWidth(330)
  escroll:SetScrollChild(ebox)
  edit.box = ebox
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
  edit.ok = SmallButton(edit, "Done", 80, Done, nil, nil, 22)
  edit.ok:SetPoint("BOTTOMRIGHT", -12, 10)
  edit.cancel = SmallButton(edit, CANCEL or "Cancel", 80, function() win.editBox = nil; edit:Hide() end, nil, nil, 22)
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
