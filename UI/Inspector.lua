-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/Inspector.lua
-- The Properties panel: everything about the picked element. Name, size, where it sits (which of
-- its points sticks to which point of its frame or a sibling), its look, and its layer.
-- Several picked: line-up buttons instead.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local insp
local LABEL_W, FIELD_X = 78, 84
local rows = {}      -- field rows, reused
local TOKEN_PROPS = { live = true, liveValue = true, liveMax = true } -- text fields that take {tokens}
local shownNode

local POINT_LABELS = { TOPLEFT = "Top left", TOP = "Top", TOPRIGHT = "Top right", LEFT = "Left", CENTER = "Center",
  RIGHT = "Right", BOTTOMLEFT = "Bottom left", BOTTOM = "Bottom", BOTTOMRIGHT = "Bottom right" }

------------------------------------------------------------------------
-- One field row: a label plus whichever control the value needs
------------------------------------------------------------------------
local function FieldRow(content)
  local r = CreateFrame("Frame", nil, content)
  r:SetHeight(22)
  r.label = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  r.label:SetPoint("LEFT", 2, 0)
  r.label:SetWidth(LABEL_W)
  r.label:SetJustifyH("LEFT")
  r.label:SetWordWrap(false)
  r.field = TextField(r, 120, function(text) if r.commit then r.commit(text) end end)
  r.field:SetPoint("LEFT", FIELD_X + 6, 0)
  r.field:SetPoint("RIGHT", -4, 0)
  r.field.fsRevert = function() if r.refresh then r.refresh() end end
  -- a second number box (Size: W and H, Position: X and Y on one row)
  r.field2 = TextField(r, 60, function(text) if r.commit2 then r.commit2(text) end end)
  r.field2.fsRevert = function() if r.refresh then r.refresh() end end
  r.cap1 = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.cap2 = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  -- on / off switches look like pills
  r.toggle = CreateFrame("Button", nil, r, BackdropTemplateMixin and "BackdropTemplate" or nil)
  r.toggle:SetPoint("LEFT", FIELD_X, 0)
  r.toggle:SetPoint("RIGHT", -4, 0)
  r.toggle:SetHeight(18)
  if r.toggle.SetBackdrop then
    r.toggle:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
  end
  r.toggle.text = r.toggle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.toggle.text:SetPoint("LEFT", 6, 0)
  local thl = r.toggle:CreateTexture(nil, "HIGHLIGHT")
  thl:SetAllPoints()
  thl:SetColorTexture(1, 1, 1, 0.08)
  r.toggle:SetScript("OnClick", function() if r.click then Safely("toggle", r.click, r.toggle) end end)
  r.choice = SmallButton(r, "", 120, function(self) if r.click then r.click(self) end end, nil, nil, 20)
  r.choice:SetPoint("LEFT", FIELD_X, 0)
  r.choice:SetPoint("RIGHT", -4, 0)
  -- long choices (BasicFrameTemplateWithInset) end in "..." inside the button instead of spilling out
  local cfs = r.choice:GetFontString()
  if cfs then
    cfs:ClearAllPoints()
    cfs:SetPoint("LEFT", 6, 0)
    cfs:SetPoint("RIGHT", -6, 0)
    cfs:SetWordWrap(false)
  end
  r.swatch = Swatch(r, 20, function() if r.click then r.click() end end, function() if r.clear then r.clear() end end)
  r.swatch:SetPoint("LEFT", FIELD_X, 0)
  r.icon = IconButton(r, 22, nil, function() if r.click then r.click() end end, "Pick a picture", "Opens the icon picker.")
  r.icon:SetPoint("LEFT", FIELD_X, 0)
  -- the {} picker at the end of fields that take {tokens} (Live text, Live value, Live max)
  r.tokens = SmallButton(r, "{}", 24, function(self)
    ShowTokenMenu(self, function(tok)
      InsertToken(r.field, tok)
      r.field.fsDirty = nil
      if r.commit then Safely("field", r.commit, r.field:GetText() or "") end
    end)
  end, "Insert a {token}", "Pick game info, a variable or an element's value to put in this text.", 20)
  r.tokens:SetPoint("RIGHT", -4, 0)
  r.tokens:Hide()
  -- the property's explanation on the row (the controls sit on top and still take clicks)
  r:EnableMouse(true)
  r:SetScript("OnEnter", function(self)
    if not self.tip then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(self.label:GetText())
    GameTooltip:AddLine(self.tip, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", GameTooltip_Hide)
  return r
end

-- a switch's look: green pill when on, gray when off
function SetPill(r, on, text)
  r.toggle.text:SetText(text or (on and "on" or "off"))
  if r.toggle.SetBackdropColor then
    if on then r.toggle:SetBackdropColor(0.14, 0.38, 0.18, 1); r.toggle:SetBackdropBorderColor(0.4, 0.9, 0.45, 1)
    else r.toggle:SetBackdropColor(0.1, 0.1, 0.12, 1); r.toggle:SetBackdropBorderColor(0.35, 0.35, 0.4, 1) end
  end
end

local function UseRow(i, label, kind)
  local r = rows[i]
  if not r then r = FieldRow(insp.content); rows[i] = r end
  r.label:SetText(label)
  r.field2:SetShown(kind == "pair")
  r.tokens:Hide()
  r.cap1:SetShown(kind == "pair")
  r.cap2:SetShown(kind == "pair")
  r.commit2 = nil
  if kind == "pair" then
    local avail = (insp.content:GetWidth() or 232) - FIELD_X - 8
    local half = math.floor(avail / 2) - 14
    r.cap1:ClearAllPoints()
    r.cap1:SetPoint("LEFT", FIELD_X + 2, 0)
    r.field:ClearAllPoints()
    r.field:SetPoint("LEFT", FIELD_X + 16, 0)
    r.field:SetWidth(half)
    r.cap2:ClearAllPoints()
    r.cap2:SetPoint("LEFT", r.field, "RIGHT", 8, 0)
    r.field2:ClearAllPoints()
    r.field2:SetPoint("LEFT", r.cap2, "RIGHT", 6, 0)
    r.field2:SetPoint("RIGHT", -4, 0)
    r.field:Show()
    r.toggle:Hide(); r.choice:Hide(); r.swatch:Hide(); r.icon:Hide()
    r.commit, r.click, r.clear, r.refresh, r.tip, r.live = nil, nil, nil, nil, nil, nil
    r.kind = kind
    r:Show()
    return r
  end
  r.field:SetShown(kind == "text" or kind == "number" or kind == "texture")
  r.toggle:SetShown(kind == "bool")
  r.choice:SetShown(kind == "choice")
  r.swatch:SetShown(kind == "color")
  r.icon:SetShown(kind == "texture")
  r.field:ClearAllPoints()
  r.field:SetPoint("LEFT", kind == "texture" and (FIELD_X + 30) or (FIELD_X + 6), 0)
  r.field:SetPoint("RIGHT", -4, 0)
  r.commit, r.click, r.clear, r.refresh, r.tip, r.live = nil, nil, nil, nil, nil, nil
  r.kind = kind
  r:Show()
  return r
end

local function ChoiceMenu(owner, choices, current, onPick, labels)
  local items = {}
  for _, c in ipairs(choices) do
    items[#items + 1] = { text = labels and labels[c] or tostring(c), checked = c == current, func = function() onPick(c) end }
  end
  ShowMenu(owner, items)
end

------------------------------------------------------------------------
-- The 3x3 point pickers
------------------------------------------------------------------------
local function PointGrid(parent, title, onPick)
  local g = CreateFrame("Frame", nil, parent)
  g:SetSize(70, 74)
  g.title = g:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  g.title:SetPoint("TOPLEFT", 0, 0)
  g.title:SetText(title)
  g.box = g:CreateTexture(nil, "BACKGROUND")
  g.box:SetPoint("TOPLEFT", 4, -16)
  g.box:SetSize(60, 54)
  g.box:SetColorTexture(1, 1, 1, 0.06)
  g.dots = {}
  for i, p in ipairs(POINTS) do
    local d = CreateFrame("Button", nil, g)
    d:SetSize(14, 14)
    local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
    d:SetPoint("TOPLEFT", 4 + col * 23, -16 - row * 20)
    d.tex = d:CreateTexture(nil, "ARTWORK")
    d.tex:SetAllPoints()
    d.point = p
    d:SetScript("OnClick", function() Safely("anchor", onPick, p) end)
    TipOn(d, POINT_LABELS[p])
    g.dots[p] = d
  end
  function g:Set(point)
    for p, d in pairs(self.dots) do
      if p == point then d.tex:SetColorTexture(1, 0.82, 0, 1) else d.tex:SetColorTexture(0.45, 0.45, 0.45, 0.8) end
    end
  end
  return g
end

------------------------------------------------------------------------
-- Building the panel
------------------------------------------------------------------------
function BuildInspector()
  if insp then return insp end
  local p = Panel("FramesmithInspector", { title = "Properties", w = 270, h = 540, key = "inspector", resizable = true, minW = 240, minH = 220, maxW = 460, strata = TOOL_STRATA })
  p.close:SetScript("OnClick", function() TogglePanel("inspector", false) end)
  local scroll, content = ScrollArea(p)
  scroll:SetPoint("TOPLEFT", 8, -28)
  scroll:SetPoint("BOTTOMRIGHT", -28, 24) -- (above the resize grip: the scrollbar's down button sits right there)
  content:SetWidth(232)
  p.scroll, p.content = scroll, content
  insp = p

  -- the card on top: the element's icon, name, where it is, and quick buttons
  p.card = CreateFrame("Frame", nil, content, BackdropTemplateMixin and "BackdropTemplate" or nil)
  p.card:SetPoint("TOPLEFT", 0, 0)
  p.card:SetPoint("TOPRIGHT", 0, 0)
  p.card:SetHeight(70)
  if p.card.SetBackdrop then
    p.card:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    p.card:SetBackdropColor(1, 1, 1, 0.04)
    p.card:SetBackdropBorderColor(1, 0.82, 0, 0.25)
  end
  p.cardIcon = p.card:CreateTexture(nil, "ARTWORK")
  p.cardIcon:SetSize(30, 30)
  p.cardIcon:SetPoint("TOPLEFT", 6, -6)
  p.cardIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  p.head = p.card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  p.head:SetPoint("TOPLEFT", p.cardIcon, "TOPRIGHT", 8, -1)
  p.head:SetPoint("RIGHT", -6, 0)
  p.head:SetJustifyH("LEFT")
  p.head:SetWordWrap(false)
  p.sub = p.card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.sub:SetPoint("TOPLEFT", p.head, "BOTTOMLEFT", 0, -3)
  p.sub:SetPoint("RIGHT", -6, 0)
  p.sub:SetJustifyH("LEFT")
  local function Sel1() return FirstSelected() end
  p.qCopy = FlatButton(p.card, "Copy", 38, { 0.4, 0.7, 1 }, function() Duplicate() end, "Duplicate", "A copy next to it (Ctrl+D).", 18)
  p.qCopy:SetPoint("BOTTOMLEFT", 6, 6)
  p.qCenter = FlatButton(p.card, "Center", 44, nil, function()
    local n = Sel1()
    if not n or n.fill then return end
    Edit("center " .. n.name, function() n.anchor.point, n.anchor.relPoint, n.anchor.rel, n.anchor.x, n.anchor.y = "CENTER", "CENTER", nil, 0, 0 end)
  end, "Center", "Right in the middle of its frame (or the screen).", 18)
  p.qCenter:SetPoint("LEFT", p.qCopy, "RIGHT", 3, 0)
  p.qLogic = FlatButton(p.card, "Logic", 38, { 0.9, 0.45, 0.15 }, function()
    local n = Sel1()
    if not n then return end
    -- the right event for it (clicked / changed / shown), wired from the Logic window
    local kind = (n.type == "Button") and "click" or ((n.type == "Checkbox" or n.type == "Slider" or n.type == "EditBox" or n.type == "Dropdown" or n.type == "ScrollFrame") and "changed") or "shown"
    local w = ShowLogic()
    local has
    for _, b in pairs(Graph().boxes) do if b.kind == kind and b.v.element == n.id then has = b end end
    if not has then
      local x, y = NextBoxSpot(w)
      has = LogicAddBox(kind, x, y, { element = n.id })
    end
    if has and FocusLogicBox then FocusLogicBox(has.id) end
  end, "Logic", "Opens the Logic window on this element's event (On Click, On Change or On Show), adding it if there isn't one yet.", 18)
  p.qLogic:SetPoint("LEFT", p.qCenter, "RIGHT", 3, 0)
  p.qStyle = FlatButton(p.card, "Style", 36, { 0.7, 0.55, 1 }, function(self)
    local n = Sel1()
    if not n then return end
    local items = { { title = true, text = "Styles for " .. TYPES[n.type].label } }
    local names = StylesFor(n.type)
    if #names == 0 then items[#items + 1] = { text = "(none saved yet)", disabled = true } end
    for _, name in ipairs(names) do
      items[#items + 1] = { text = "Apply: " .. name, func = function() ApplyStyle(name) end }
    end
    items[#items + 1] = { title = true, text = "Save" }
    items[#items + 1] = { text = "Save its look as a style...", func = function()
      AskText("Save a style", "Its font, colors, backdrop and look (not its text), for any " .. TYPES[n.type].label .. ".", n.name .. " look",
        function(name) SaveStyle(name, n); Print("Style saved: " .. name .. ". Pick other " .. TYPES[n.type].label .. "s and choose it under Style.") end)
    end }
    items[#items + 1] = { text = "Save it as a piece (My pieces)...", func = function()
      AskText("Save a piece", "It and everything inside it, for any project (Toolbox, My pieces).", n.name,
        function(name) SavePiece(name); Print("Saved to My pieces: " .. name .. ".") end)
    end }
    if #names > 0 then
      items[#items + 1] = { title = true, text = "Delete a style" }
      for _, name in ipairs(names) do items[#items + 1] = { text = "|cffff6060" .. name .. "|r", func = function() DeleteStyle(name) end } end
    end
    ShowMenu(self, items)
  end, "Style", "Save its look and put it on other elements of the same kind, or save it (with what's inside) as your own piece.", 18)
  p.qStyle:SetPoint("LEFT", p.qLogic, "RIGHT", 3, 0)
  p.qDel = FlatButton(p.card, "Delete", 42, { 1, 0.35, 0.3 }, function() DeleteSelected() end, "Delete", "It and what's inside it. Ctrl+Z brings it back.", 18)
  p.qDel:SetPoint("BOTTOMRIGHT", -6, 6)

  -- the sections: a colored bar and a name, click to fold
  db.inspFolded = db.inspFolded or {}
  local function Section(key, text, color)
    local h = CreateFrame("Button", nil, content)
    h:SetHeight(20)
    h.bar = h:CreateTexture(nil, "ARTWORK")
    h.bar:SetPoint("LEFT", 0, 0)
    h.bar:SetSize(3, 14)
    h.bar:SetColorTexture(color[1], color[2], color[3], 1)
    h.fs = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h.fs:SetPoint("LEFT", 8, 0)
    h.fs:SetText(text)
    h.fs:SetTextColor(color[1], color[2], color[3])
    h.arrow = h:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    h.arrow:SetPoint("RIGHT", -4, 0)
    h.line = h:CreateTexture(nil, "BORDER")
    h.line:SetHeight(1)
    h.line:SetPoint("LEFT", h.fs, "RIGHT", 6, 0)
    h.line:SetPoint("RIGHT", h.arrow, "LEFT", -6, 0)
    h.line:SetColorTexture(color[1], color[2], color[3], 0.25)
    local hl = h:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.05)
    h:SetScript("OnClick", function()
      db.inspFolded[key] = not db.inspFolded[key] or nil
      RefreshInspector()
    end)
    TipOn(h, text, "Click to fold or unfold.")
    h.key = key
    -- (kept as a Heading look-alike: fs + line)
    h:SetWidth(228)
    return h
  end
  p.hName = Section("name", "Name", { 0.85, 0.85, 0.9 })
  p.hPlace = Section("place", "Size & place", { 0.4, 0.75, 1 })
  p.hLook = Section("look", "Look", { 1, 0.82, 0 })
  p.hLayer = Section("layer", "Layer", { 0.7, 0.55, 1 })
  p.hLine = Section("line", "Line up", { 0.4, 0.9, 0.5 })

  -- anchors
  p.anchorBox = CreateFrame("Frame", nil, content)
  p.anchorBox:SetSize(228, 100)
  p.gridPoint = PointGrid(p.anchorBox, "Its point", function(pt)
    local n = FirstSelected()
    if not n then return end
    if IsSimple() then Edit("stick", SetAnchor, n, pt, n.anchor.rel, pt)
    else Edit("anchor", SetAnchor, n, pt, n.anchor.rel, n.anchor.relPoint) end
  end)
  p.gridPoint:SetPoint("TOPLEFT", 0, 0)
  p.gridRel = PointGrid(p.anchorBox, "Sticks to", function(pt)
    local n = FirstSelected()
    if n then Edit("anchor", SetAnchor, n, n.anchor.point, n.anchor.rel, pt) end
  end)
  p.gridRel:SetPoint("TOPLEFT", 82, 0)
  p.relTo = SmallButton(p.anchorBox, "Parent", 80, function(self)
    local n = FirstSelected()
    if not n then return end
    local items = { { title = true, text = "Sticks to" }, { text = "Its frame (" .. (ParentOf(n) and ParentOf(n).name or "the screen") .. ")",
      checked = not n.anchor.rel, func = function() Edit("anchor", SetAnchor, n, n.anchor.point, nil, n.anchor.relPoint) end } }
    for _, id in ipairs(SiblingsOf(n)) do
      local s = Node(id)
      if s and s ~= n then
        items[#items + 1] = { text = s.name, checked = n.anchor.rel == id, disabled = not CanAnchorTo(n, id),
          func = function() Edit("anchor", SetAnchor, n, n.anchor.point, id, n.anchor.relPoint) end }
      end
    end
    ShowMenu(self, items)
  end, "Sticks to what", "Its frame, or another element in the same frame (it then moves when that one moves).", 20)
  p.relTo:SetPoint("TOPLEFT", 164, -14)
  p.relTo:SetWidth(64)
  p.center = p.qCenter
  p.anchorNote = p.anchorBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.anchorNote:SetPoint("TOPLEFT", 0, -78)
  p.anchorNote:SetPoint("RIGHT", p.anchorBox, "RIGHT", 0, 0)
  p.anchorNote:SetJustifyH("LEFT")

  -- line up (several picked)
  p.lineBox = CreateFrame("Frame", nil, content)
  p.lineBox:SetSize(228, 96)
  local LINE = { { "Left", "left" }, { "Center", "hcenter" }, { "Right", "right" }, { "Top", "top" }, { "Middle", "vcenter" }, { "Bottom", "bottom" } }
  for i, l in ipairs(LINE) do
    local b = SmallButton(p.lineBox, l[1], 72, function() Align(l[2]) end, nil, nil, 20)
    b:SetPoint("TOPLEFT", ((i - 1) % 3) * 76, -math.floor((i - 1) / 3) * 22)
  end
  local gapsH = SmallButton(p.lineBox, "Gaps across", 110, function() Distribute("h") end, "Even gaps left to right", "3 or more picked.", 20)
  gapsH:SetPoint("TOPLEFT", 0, -48)
  local gapsV = SmallButton(p.lineBox, "Gaps down", 110, function() Distribute("v") end, "Even gaps top to bottom", "3 or more picked.", 20)
  gapsV:SetPoint("TOPLEFT", 114, -48)
  local same = SmallButton(p.lineBox, "Same size as the first", 224, function() MatchSize("both") end, nil, nil, 20)
  same:SetPoint("TOPLEFT", 0, -70)

  p.Refresh = RefreshInspector
  p.OnResized = RefreshInspector
  p:HookScript("OnShow", RefreshInspector)
  return p
end

------------------------------------------------------------------------
-- Filling it in
------------------------------------------------------------------------
local function TypeProps(node, start, y)
  local t = TYPES[node.type]
  local i = start
  local simple = IsSimple()
  for _, prop in ipairs(t.props) do
    if not (prop.advanced and simple) then
      local r = UseRow(i, prop.label, (prop.kind == "font") and "choice" or (prop.kind == "list" and "text") or prop.kind)
      local function Value() return Prop(node, prop.key) end
      if prop.kind == "text" or prop.kind == "list" then
        r.refresh = function() r.field:Set(Value() or "") end
        r.commit = function(text) ChangeProp(node, prop.key, text) end
        if TOKEN_PROPS[prop.key] then
          -- room for the {} picker at the end of the field
          r.tokens:Show()
          r.field:SetPoint("RIGHT", r.tokens, "LEFT", -4, 0)
        end
      elseif prop.kind == "number" then
        r.refresh = function() r.field:Set(Value() or 0) end
        r.commit = function(text) local v = tonumber(text) if v then ChangeProp(node, prop.key, v) else r.refresh() end end
      elseif prop.kind == "bool" then
        r.refresh = function() SetPill(r, Value() and true or false) end
        r.click = function() ChangeProp(node, prop.key, not Value()) end
      elseif prop.kind == "choice" or prop.kind == "font" then
        local choices = prop.kind == "font" and FONTS or prop.choices
        r.refresh = function()
          local v = tostring(Value() or "")
          r.choice:SetText(v:match("([^\\]+)$") or v)
        end
        r.click = function(owner) ChoiceMenu(owner, choices, Value(), function(c) ChangeProp(node, prop.key, c) end) end
      elseif prop.kind == "color" then
        r.refresh = function() r.swatch:SetColor(Value()) end
        r.click = function()
          local c = Value() or { 1, 1, 1, 1 }
          local before = CopyDeep(node.props[prop.key])
          Mark("color " .. prop.label:lower())
          ShowColorPicker({ title = node.name .. ": " .. prop.label, r = c[1], g = c[2], b = c[3], a = c[4],
            onChange = function(cr, cg, cb, ca) node.props[prop.key] = { cr, cg, cb, ca or c[4] or 1 }; Changed("color") end,
            onCancel = function() node.props[prop.key] = before; Changed("color") end })
        end
        r.clear = function() ChangeProp(node, prop.key, false) end
      elseif prop.kind == "texture" then
        r.refresh = function()
          local v = Value()
          r.field:Set(v or "")
          r.icon.icon:SetTexture(tonumber(v) or v)
        end
        r.commit = function(text) ChangeProp(node, prop.key, tonumber(text) or text) end
        r.click = function()
          ShowIconPicker(function(tex) ChangeProp(node, prop.key, tex) end, Value())
        end
      end
      if prop.tip then r.tip = prop.tip else r.tip = nil end
      Safely("inspector field", r.refresh)
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 0, -y)
      r:SetPoint("TOPRIGHT", insp.content, "TOPRIGHT", 0, -y)
      y = y + 24
      i = i + 1
    end
  end
  return i, y
end

local function Place(frame, y, h)
  frame:ClearAllPoints()
  frame:SetPoint("TOPLEFT", 0, -y)
  frame:SetShown(true)
  return y + (h or 20)
end

function RefreshInspector(what)
  if not (insp and insp:IsShown() and project) then return end
  local content = insp.content
  content:SetWidth(math.max(200, (insp:GetWidth() or 270) - 38))
  local sel = Selected()
  for _, r in ipairs(rows) do r:Hide() end
  for _, k in ipairs({ "hName", "hPlace", "hLook", "hLayer", "hLine", "anchorBox", "lineBox" }) do insp[k]:Hide() end
  local folded = db.inspFolded or {}
  local function Section(h, y0)
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", 0, -y0)
    h:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -y0)
    h:Show()
    h.arrow:SetText(folded[h.key] and "+" or "-")
    return y0 + 22, not folded[h.key]
  end
  local y = 0
  local quick = { insp.qCopy, insp.qCenter, insp.qLogic, insp.qStyle, insp.qDel }
  if #sel == 0 then
    shownNode = nil
    insp.cardIcon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    insp.cardIcon:SetAlpha(0.3)
    insp.head:SetText("Nothing picked")
    insp.sub:SetText("Click an element on the screen or in Elements.")
    for _, b in ipairs(quick) do b:Hide() end
    insp.card:SetHeight(48)
    content:SetHeight(60)
    for _, r in ipairs(rows) do r:Hide() end
    return
  end
  insp.cardIcon:SetAlpha(1)
  for _, b in ipairs(quick) do b:Show() end
  insp.card:SetHeight(70)
  if #sel > 1 then
    shownNode = nil
    insp.cardIcon:SetTexture(TYPES[sel[1].type].icon)
    insp.head:SetText(#sel .. " picked")
    insp.sub:SetText("Lined up to the first: " .. sel[1].name)
    insp.qCenter:Hide(); insp.qLogic:Hide(); insp.qStyle:Hide()
    y = 78
    local open
    y, open = Section(insp.hLine, y)
    if open then y = Place(insp.lineBox, y, 100) end
    content:SetHeight(y)
    return
  end
  local n = sel[1]
  shownNode = n
  local t = TYPES[n.type]
  insp.cardIcon:SetTexture(t.icon)
  insp.head:SetText(n.name)
  insp.sub:SetText(t.label .. (ParentOf(n) and (" in " .. ParentOf(n).name) or " on the screen"))
  insp.qCenter:SetEnabled(not n.fill)
  y = 78
  local i = 1
  local function Row(label, kind, refresh, commit, click, live)
    local r = UseRow(i, label, kind)
    r.refresh, r.commit, r.click, r.live = refresh, commit, click, live
    if refresh then Safely("inspector field", refresh) end
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 0, -y)
    r:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -y)
    y = y + 24
    i = i + 1
    return r
  end
  local open
  y, open = Section(insp.hName, y)
  if open then
    local rn = Row("Name", "text", nil, function(text) ChangeField(n, "name", text) end)
    rn.tip = "Also the variable name in the exported code."
    rn.refresh = function() rn.field:Set(n.name) end
    rn.refresh()
    if not IsSimple() then
      local r = Row("Global name", "text", nil, function(text) Edit("global", function() n.global = text ~= "" and text or nil end) end)
      r.tip = "A name the whole game can see (_G). Leave it empty unless something needs it (Escape closing a window makes one for you)."
      r.refresh = function() r.field:Set(n.global or "") end
      r.refresh()
    end
  end
  -- size and place
  y, open = Section(insp.hPlace, y + 4)
  if not open then
    -- (folded)
  elseif n.fill then
    local rf = Row("Fills frame", "bool", nil, nil,
      function() Edit("fill", function() KeepSpot(n, function() n.fill = nil end) end) end)
    rf.tip = "Stretched over its frame. Click to give it its own size again."
    rf.refresh = function() SetPill(rf, true, "on (stretched)") end
    rf.refresh()
    local r = Row("Gap at edges", "number", nil, function(text) ChangeField(n, "inset", tonumber(text) or 0) end)
    r.refresh = function() r.field:Set(n.inset or 0) end
    r.refresh()
    local rt = Row("Gap at top", "number", nil, function(text)
      local v = tonumber(text)
      ChangeField(n, "insetTop", (v and v ~= (n.inset or 0)) and v or nil)
    end)
    rt.tip = "Room at the top, like a window's title bar. Same as the other edges if you leave it."
    rt.refresh = function() rt.field:Set(n.insetTop or n.inset or 0) end
    rt.refresh()
  else
    local rs = Row("Size", "pair", nil, function(text) Edit("width", function() KeepSpot(n, function() n.w = math.max(1, Round(tonumber(text) or n.w)) end) end) end, nil, true)
    rs.commit2 = function(text) Edit("height", function() KeepSpot(n, function() n.h = math.max(1, Round(tonumber(text) or n.h)) end) end) end
    rs.cap1:SetText("W")
    rs.cap2:SetText("H")
    rs.tip = "Width and height."
    rs.refresh = function() rs.field:Set(Round(n.w or 0)); rs.field2:Set(Round(n.h or 0)) end
    rs.refresh()
    local rp = Row("Position", "pair", nil, function(text) ChangeField(n, "x", text) end, nil, true)
    rp.commit2 = function(text) ChangeField(n, "y", text) end
    rp.cap1:SetText("X")
    rp.cap2:SetText("Y")
    rp.tip = "How far from where it's anchored: across (x) and up (y)."
    rp.refresh = function() rp.field:Set(Round(n.anchor.x or 0)); rp.field2:Set(Round(n.anchor.y or 0)) end
    rp.refresh()
    -- anchor
    insp.gridPoint.title:SetText(IsSimple() and "Sticks to" or "Its point")
    insp.gridPoint:Set(n.anchor.point)
    insp.gridRel:Set(n.anchor.relPoint or n.anchor.point)
    insp.gridRel:SetShown(not IsSimple())
    insp.relTo:SetShown(not IsSimple())
    local rel = n.anchor.rel and Node(n.anchor.rel)
    insp.relTo:SetText(rel and rel.name or "Frame")
    insp.anchorNote:SetText(("%s of it sits on the %s of %s."):format(POINT_LABELS[n.anchor.point] or "?",
      (POINT_LABELS[n.anchor.relPoint or n.anchor.point] or "?"):lower(), rel and rel.name or (ParentOf(n) and ParentOf(n).name or "the screen")))
    y = Place(insp.anchorBox, y, 96)
  end
  if ParentOf(n) and ParentOf(n).type == "Tabs" then
    local names = SplitList(Prop(ParentOf(n), "tabs"))
    local r = Row("On tab", "choice", nil, nil, function(owner)
      local idx = {}
      for k = 1, #names do idx[k] = k end
      local labels = {}
      for k, s in ipairs(names) do labels[k] = s end
      ChoiceMenu(owner, idx, n.tab or 1, function(k) Edit("tab", function() n.tab = k end) end, labels)
    end)
    r.refresh = function() r.choice:SetText(names[n.tab or 1] or ("Page " .. (n.tab or 1))) end
    r.refresh()
  end
  if open and not n.fill then
    -- stretch: across its frame, up and down, or both (fills it)
    local STRETCH = { "no", "across", "up and down", "both (fill its frame)" }
    local cur = n.fillX and "across" or (n.fillY and "up and down" or "no")
    local sr = Row("Stretch", "choice", nil, nil, function(owner)
      ChoiceMenu(owner, STRETCH, cur, function(c)
        Edit("stretch " .. c, function()
          KeepSpot(n, function()
            n.fillX, n.fillY = nil, nil
            if c == "across" then n.fillX = true elseif c == "up and down" then n.fillY = true
            elseif c == "both (fill its frame)" then n.fill = true end
          end)
        end)
      end)
    end)
    sr.tip = "Across: as wide as its frame (it keeps its height and where it sits up and down): title bars, footers. Up and down: as tall. Both: fills it. It follows when the frame is resized."
    sr.refresh = function() sr.choice:SetText(cur) end
    sr.refresh()
    if n.fillX or n.fillY then
      local gr = Row("Gap at edges", "number", nil, function(text) ChangeField(n, "inset", tonumber(text) or 0) end)
      gr.refresh = function() gr.field:Set(n.inset or 0) end
      gr.refresh()
    end
  end
  -- look
  y, open = Section(insp.hLook, y + 4)
  if open then
    i, y = TypeProps(n, i, y)
    local hid = Row("Start hidden", "bool", nil, nil, function() Edit("hidden", function() n.hidden = not n.hidden or nil end) end)
    hid.refresh = function() SetPill(hid, n.hidden and true or false) end
    hid.refresh()
  end
  -- layer
  if not IsSimple() then
    y, open = Section(insp.hLayer, y + 4)
    if open and not t.region then
      local rs = Row("Strata", "choice", nil, nil, function(owner)
        ChoiceMenu(owner, STRATA, n.strata, function(s) Edit("strata", function() n.strata = s end) end)
      end)
      rs.refresh = function() rs.choice:SetText(n.strata or (n.parent and "(its frame's)" or "MEDIUM")) end
      rs.refresh()
      local rl = Row("Level", "number", nil, function(text) ChangeField(n, "level", tonumber(text)) end)
      rl.refresh = function() rl.field:Set(n.level or "") end
      rl.refresh()
    end
    if open then
      local ra = Row("See-through", "number", nil, function(text) ChangeField(n, "alpha", tonumber(text)) end)
      ra.refresh = function() ra.field:Set(n.alpha or 1) end
      ra.refresh()
    end
  end
  content:SetHeight(y + 10)
end
OnChanged(function(what)
  if what == "drag" then RefreshInspector("drag") else RefreshInspector() end
end)

function InspectorRows() return rows end
function InspectorFrame() return insp end

ns.stamps = ns.stamps or {}
ns.stamps["UI/Inspector.lua"] = VERSION
