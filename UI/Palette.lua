-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/Palette.lua
-- The Toolbox: every element (tiles in groups) and ready-made piece, with a search. Click one:
-- it goes into the frame you picked (or the middle of the screen); or drag a tile where you
-- want it on the screen (into the frame under the cursor).

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local palette
local ROW = 24

-- Where a new element goes: inside the picked frame, beside a picked non-frame, else the screen
function AddTargetParent()
  local sel = FirstSelected()
  if not sel then return nil end
  if IsContainer(sel) then return sel end
  return ParentOf(sel)
end

---Where a new w x h element goes inside parent (top-left offsets, y negative): the first empty
---spot going down from the top in grid steps (clear of what's already in it, on the page that's
---showing, under a window's title bar). A full frame: stepped from the top so it can be seen.
function FreeSpot(parent, w, h)
  local cl, cr, ct, cb = ContentRectOf(parent)
  local g = math.max(4, Settings().gridSize or 16)
  if not cl then return g, -g end
  local page = parent.type == "Tabs" and (Prop(parent, "page") or 1) or nil
  local taken = {}
  for _, cid in ipairs(parent.children) do
    local c = Node(cid)
    if c and not c.fill and (not page or (c.tab or 1) == page) then
      local l, r, t, b = RectOf(c)
      if l then taken[#taken + 1] = { l - cl, r - cl, ct - t, ct - b } end -- left, right, top, bottom from the top-left
    end
  end
  local top = parent.type == "Window" and 28 or g
  local pad = math.max(4, g / 2)
  local width, height = cr - cl, ct - cb
  local function Free(x, y)
    if x + w > width - 2 or y + h > height - 2 then return false end
    for _, r in ipairs(taken) do
      if x < r[2] + pad and x + w + pad > r[1] and y < r[4] + pad and y + h + pad > r[3] then return false end
    end
    return true
  end
  for y = top, height - h, g do
    for x = g, math.max(g, width - w), g do
      if Free(x, y) then return x, -y, false end
    end
  end
  local n = #parent.children
  return g + (n % 6) * g, -(top + (n % 6) * g), true
end

-- A full frame: the first frame inside it (on the showing page) that has room takes it instead
local function RoomyParent(parent, w, h, depth)
  local page = parent.type == "Tabs" and (Prop(parent, "page") or 1) or nil
  -- tabs or a scroll list stretched over this frame: that's where things go
  if (depth or 0) <= 4 then
    for _, cid in ipairs(parent.children) do
      local c = Node(cid)
      if c and c.fill and (c.type == "Tabs" or c.type == "ScrollFrame") and (not page or (c.tab or 1) == page) then
        return RoomyParent(c, w, h, (depth or 0) + 1)
      end
    end
  end
  local x, y, full = FreeSpot(parent, w, h)
  if not full or (depth or 0) > 4 then return parent, x, y end
  local pl, pr, pt, pb = ContentRectOf(parent)
  local area = pl and (pr - pl) * (pt - pb) or 0
  for _, cid in ipairs(parent.children) do
    local c = Node(cid)
    local l, r, t, b = RectOf(c)
    -- only an inner frame that covers most of this one (tabs filling a window, say)
    local big = l and area > 0 and ((r - l) * (t - b)) >= area * 0.6
    if c and big and (c.type == "Tabs" or c.type == "ScrollFrame") and (not page or (c.tab or 1) == page) then
      local p2, x2, y2 = RoomyParent(c, w, h, (depth or 0) + 1)
      if p2 then
        local _, _, full2 = FreeSpot(p2, w, h)
        if not full2 then return p2, x2, y2 end
      end
    end
  end
  return parent, x, y
end

function AddElement(typeKey)
  local parent = AddTargetParent()
  local node
  Edit("add " .. typeKey, function()
    local t = TYPES[typeKey]
    if parent then
      local into, x, y = RoomyParent(parent, t.w, t.h)
      node = AddNode(typeKey, into.id, x, y)
      SnapToGrid(node)
    else
      node = AddNode(typeKey, nil)
      -- several in a row don't land on top of each other
      local n = #project.roots - 1
      local g = Settings().gridSize or 16
      node.anchor.x = (n % 5) * g * 2
      node.anchor.y = -(n % 5) * g * 2
      SnapToGrid(node)
    end
  end)
  if node then Select(node.id) end
  return node
end

-- The element groups (anything not listed goes under More)
local GROUPS = {
  { title = "Containers", types = { "Window", "Frame", "Tabs", "ScrollFrame" } },
  { title = "Controls", types = { "Button", "Checkbox", "Slider", "Dropdown", "EditBox", "RadioGroup", "ColorSwatch", "TextArea" } },
  { title = "Display", types = { "Label", "Texture", "StatusBar", "Line", "ItemSlot", "Model", "PaperDoll" } },
}
local TILE_W, TILE_H, COLS = 136, 76, 2 -- two columns that fill the Toolbox (as wide as Elements)

-- each tile shows a small real one of its element (drawn by the same code as the design), at a
-- size that fits the tile, with short texts
local MINI = {
  Frame = { 84, 40, {} },
  Window = { 74, 48, { title = "Window" } },
  Button = { 80, 20, { text = "Button" } },
  Label = { 80, 16, { text = "Label" } },
  Checkbox = { 22, 22, { text = "Check" } },
  EditBox = { 80, 20, { text = "Text" } },
  StatusBar = { 80, 12, { value = 70, showText = false } },
  Texture = { 32, 32, {} },
  Line = { 80, 2, {} },
  Slider = { 76, 14, { label = "", value = 60 } },
  Dropdown = { 84, 22, { options = "Pick one" } },
  ScrollFrame = { 84, 40, { inner = 120 } },
  Tabs = { 88, 46, { tabs = "A, B" } },
  ColorSwatch = { 22, 22, { text = "Color" } },
  RadioGroup = { 70, 40, { options = "One, Two" } },
  TextArea = { 84, 40, { text = "Notes..." } },
  ItemSlot = { 32, 32, {} },
}

local function MiniPreview(b, key)
  local m = MINI[key]
  if not (m and TYPES[key].build and TYPES[key].apply) then return false end
  local holder = CreateFrame("Frame", nil, b)
  holder:SetPoint("TOPLEFT", 4, -4)
  holder:SetPoint("TOPRIGHT", -4, -4)
  holder:SetHeight(TILE_H - 26)
  -- nothing a preview draws may stick out of its tile
  if holder.SetClipsChildren then holder:SetClipsChildren(true) end
  local node = { id = -1, type = key, name = key, w = m[1], h = m[2], props = CopyDeep(m[3]), children = {}, anchor = { point = "CENTER", x = 0, y = 0 } }
  local ok, f = pcall(TYPES[key].build, holder)
  if not (ok and f) then holder:Hide() return false end
  if f.SetSize then f:SetSize(m[1], m[2]) end
  if f.ClearAllPoints then f:ClearAllPoints() end
  f:SetPoint("CENTER", holder, "CENTER", (key == "Checkbox" or key == "ColorSwatch") and -16 or (key == "RadioGroup" and -10 or 0), key == "Slider" and -2 or 0)
  pcall(TYPES[key].apply, f, node)
  if f.SetSize then f:SetSize(m[1], m[2]) end
  if SetMouseDeep and f.EnableMouse then SetMouseDeep(f, false) end
  if f.EnableKeyboard then pcall(f.EnableKeyboard, f, false) end
  b.preview = f
  return true
end

-- the deepest container under a screen point (where a dragged tile lands)
local function ContainerAt(x, y)
  local best, bestDepth
  Walk(function(n, depth)
    if not IsContainer(n) then return end
    local l, r, t, b = RectOf(n)
    if l and x >= l and x <= r and y <= t and y >= b and (not bestDepth or depth >= bestDepth) then best, bestDepth = n, depth end
  end)
  return best
end

---Add an element where it was dropped: inside the frame under the cursor (or on the screen),
---its middle on the cursor, snapped
function AddElementAt(typeKey, x, y)
  local t = TYPES[typeKey]
  if not t then return nil end
  EnsureProject()
  if not Designing() then StartDesigning() end
  local into = ContainerAt(x, y)
  local node
  Edit("add " .. typeKey, function()
    node = AddNode(typeKey, into and into.id or nil, 0, 0)
    local w, h = node.w or t.w or 100, node.h or t.h or 20
    PlaceAt(node, x - w / 2, y + h / 2)
    SnapToGrid(node)
  end)
  if node then Select(node.id) end
  return node
end

-- the picture that follows the cursor while a tile is dragged
local ghost
local function Ghost()
  if ghost then return ghost end
  ghost = CreateFrame("Frame", "FramesmithToolboxGhost", UIParent)
  ghost:SetSize(36, 36)
  ghost:SetFrameStrata("TOOLTIP")
  ghost.icon = ghost:CreateTexture(nil, "OVERLAY")
  ghost.icon:SetAllPoints()
  ghost.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  ghost.icon:SetAlpha(0.85)
  ghost.text = ghost:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  ghost.text:SetPoint("TOP", ghost, "BOTTOM", 0, -2)
  ghost:Hide()
  ghost:SetScript("OnUpdate", function(self)
    local x, y = CursorXY()
    self:ClearAllPoints()
    self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
  end)
  return ghost
end

-- an element tile: icon on top, name under it; click adds it, drag it onto the screen to place it
local function Tile(parent, key)
  local t = TYPES[key]
  local b = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  b:SetSize(TILE_W, TILE_H)
  if b.SetBackdrop then
    b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    b:SetBackdropColor(1, 1, 1, 0.04)
    b:SetBackdropBorderColor(1, 1, 1, 0.08)
  end
  -- a small real one of the element (or its icon if that can't be drawn)
  if not MiniPreview(b, key) then
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(28, 28)
    b.icon:SetPoint("TOP", 0, -12)
    b.icon:SetTexture(t.icon)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  end
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.text:SetPoint("BOTTOMLEFT", 2, 6)
  b.text:SetPoint("BOTTOMRIGHT", -2, 6)
  b.text:SetWordWrap(false)
  b.text:SetText(t.label)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetPoint("TOPLEFT", 1, -1)
  hl:SetPoint("BOTTOMRIGHT", -1, 1)
  hl:SetColorTexture(1, 0.82, 0, 0.18)
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnClick", function() if not b.dragged then Safely("add " .. key, AddElement, key) end b.dragged = nil end)
  b:SetScript("OnDragStart", function()
    b.dragged = true
    local g = Ghost()
    g.icon:SetTexture(t.icon)
    g.text:SetText(t.label)
    g:Show()
  end)
  b:SetScript("OnDragStop", function()
    local g = Ghost()
    g:Hide()
    -- dropped on one of our panels: nothing; on the screen: it goes there
    local over = palette and palette:IsMouseOver()
    if not over then
      for _, k in ipairs(TOOL_PANELS or {}) do if panels[k] and panels[k]:IsShown() and panels[k]:IsMouseOver() then over = true end end
    end
    if not over then
      local x, y = CursorXY()
      Safely("drop " .. key, AddElementAt, key, x, y)
    end
  end)
  TipOn(b, t.label, t.tip, function()
    local par = AddTargetParent()
    return "Click: " .. (par and ("into " .. par.name) or "the middle of the screen") .. ". Or drag it where you want it."
  end, "ANCHOR_RIGHT")
  b.kind, b.key, b.simple, b.label = "type", key, t.simple, t.label
  return b
end

-- a ready-made piece: icon, name, what it is
local function PieceRow(parent, t)
  local r = CreateFrame("Button", nil, parent)
  r:SetHeight(34)
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 0.82, 0, 0.15)
  local stripe = r:CreateTexture(nil, "BACKGROUND")
  stripe:SetAllPoints()
  themed.stripes[stripe] = true
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(26, 26)
  r.icon:SetPoint("LEFT", 4, 0)
  r.icon:SetTexture(t.icon)
  r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.text:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 7, 0)
  r.text:SetPoint("RIGHT", -4, 0)
  r.text:SetJustifyH("LEFT")
  r.text:SetWordWrap(false)
  r.text:SetText(t.label)
  r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.sub:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 7, 0)
  r.sub:SetPoint("RIGHT", -4, 0)
  r.sub:SetJustifyH("LEFT")
  r.sub:SetWordWrap(false)
  r.sub:SetText(t.tip or "")
  r:SetScript("OnClick", function() Safely("add " .. t.label, AddTemplate, t.key, AddTargetParent()) end)
  TipOn(r, t.label, t.tip, function()
    local par = AddTargetParent()
    return par and ("Goes into " .. par.name .. ".") or "Goes in the middle of the screen. Pick a frame first to put it inside."
  end, "ANCHOR_RIGHT")
  r.kind, r.key, r.simple, r.label = "template", t.key, t.simple, t.label
  return r
end

local function Head(parent, text)
  local h = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  h:SetText(text)
  return h
end

function BuildPalette()
  if palette then return palette end
  local p = Panel("FramesmithPalette", { title = "Toolbox", w = 312, h = 632, key = "palette", resizable = true, minW = 312, minH = 260, maxW = 400, strata = TOOL_STRATA })
  p.close:SetScript("OnClick", function() TogglePanel("palette", false) end)
  p.search = TextField(p, 200, nil)
  p.search:SetPoint("TOPLEFT", 16, -30)
  p.search:SetPoint("TOPRIGHT", -12, -30)
  p.search:HookScript("OnTextChanged", function() p.Refresh() end)
  p.search:HookScript("OnEscapePressed", function(self) self:SetText("") end)
  TipOn(p.search, "Find", "Type part of a name: sli finds the slider, set the settings window.")
  p.searchHint = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.searchHint:SetPoint("LEFT", p.search, "LEFT", 6, 0)
  p.searchHint:SetText("Find...")
  local scroll, content = ScrollArea(p)
  scroll:SetPoint("TOPLEFT", 8, -56)
  scroll:SetPoint("BOTTOMRIGHT", -28, 52)
  content:SetWidth(COLS * (TILE_W + 2))
  p.content = content
  p.rows = {}
  p.heads = {}
  for _, grp in ipairs(GROUPS) do p.heads[grp.title] = Head(content, grp.title) end
  p.heads.More = Head(content, "More")
  p.heads.Pieces = Head(content, "Ready-made")
  p.heads.Mine = Head(content, "My pieces")
  p.mineRows = {}
  p.mineNone = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.mineNone:SetText("Pick something, then Style > Save it as a piece.")
  p.mineNone:Hide()
  local listed = {}
  for _, grp in ipairs(GROUPS) do for _, k in ipairs(grp.types) do listed[k] = grp.title end end
  for _, key in ipairs(TYPE_ORDER) do
    local tile = Tile(content, key)
    tile.group = listed[key] or "More"
    p.rows[#p.rows + 1] = tile
  end
  for _, t in ipairs(TEMPLATES) do
    local r = PieceRow(content, t)
    r.group = "Pieces"
    p.rows[#p.rows + 1] = r
  end
  -- where a click puts things, and the samples
  p.where = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.where:SetPoint("BOTTOMLEFT", 14, 32)
  p.where:SetPoint("BOTTOMRIGHT", -12, 32)
  p.where:SetJustifyH("LEFT")
  p.where:SetWordWrap(false)
  p.samples = SmallButton(p, "Samples...", 96, function(self) ShowMenu(self, SampleMenuItems()) end, "Samples",
    "Ready-made projects with their logic wired up, from a slider readout to a whole addon.", 20)
  p.samples:SetPoint("BOTTOMLEFT", 12, 8)
  p.logic = SmallButton(p, "Logic...", 80, function() ToggleLogic() end, "Logic", "Make it do things: events, actions, branches.", 20)
  p.logic:SetPoint("LEFT", p.samples, "RIGHT", 4, 0)

  function p.Refresh()
    local q = (p.search:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    p.searchHint:SetShown(q == "" and not p.search:HasFocus())
    local simple = IsSimple()
    local y = 0
    local order = {}
    for _, grp in ipairs(GROUPS) do order[#order + 1] = grp.title end
    order[#order + 1] = "More"
    order[#order + 1] = "Pieces"
    order[#order + 1] = "Mine"
    for _, gname in ipairs(order) do
      local shown = {}
      -- your own pieces (made fresh each time: they change)
      if gname == "Mine" then
        local names = PieceNames()
        for i, name in ipairs(names) do
          local info = PieceInfo(name)
          local r = p.mineRows[i]
          if not r then
            r = PieceRow(content, { key = name, label = name, icon = info.icon, tip = "" })
            r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            r:SetScript("OnClick", function(self, mouse)
              if mouse == "RightButton" then
                ShowMenu(self, { { title = true, text = self.key }, { text = "|cffff6060Delete this piece|r", func = function() DeletePiece(self.key) end } })
              else Safely("add piece", AddPiece, self.key) end
            end)
            p.mineRows[i] = r
          end
          r.key, r.label, r.group = name, name, "Mine"
          r.icon:SetTexture(info.icon)
          r.text:SetText(name)
          r.sub:SetText((info.count or 1) .. (info.count == 1 and " element" or " elements") .. " (and what's inside)")
          r.mine = true
        end
        for i = #names + 1, #p.mineRows do p.mineRows[i]:Hide(); p.mineRows[i].group = nil end
      end
      local pool = gname == "Mine" and p.mineRows or p.rows
      for _, r in ipairs(pool) do
        if r.group == gname then
          -- (a search finds everything, Simple or not)
          local ok = (q ~= "" or r.simple or not simple) and (q == "" or FuzzyScore(r.label, q))
          r.listed = ok and true or false
          r:SetShown(r.listed)
          if ok then shown[#shown + 1] = r end
        end
      end
      if q ~= "" then table.sort(shown, function(x, y) return (FuzzyScore(x.label, q) or 999) < (FuzzyScore(y.label, q) or 999) end) end
      local h = p.heads[gname]
      h:SetShown(#shown > 0)
      if #shown > 0 then
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", 2, -y)
        y = y + 18
        if gname == "Pieces" or gname == "Mine" then
          for _, r in ipairs(shown) do
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -y)
            r:SetPoint("RIGHT", content, "RIGHT", 0, 0)
            y = y + 36
          end
        else
          for i, r in ipairs(shown) do
            local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", col * (TILE_W + 2), -(y + row * (TILE_H + 2)))
          end
          y = y + math.ceil(#shown / COLS) * (TILE_H + 2)
        end
        y = y + 8
      end
    end
    content:SetHeight(math.max(1, y))
    local par = AddTargetParent()
    p.where:SetText("Click adds to: |cffffd100" .. (par and par.name or "the screen") .. "|r")
  end
  p:HookScript("OnShow", p.Refresh)
  p.search:HookScript("OnEditFocusGained", function() p.searchHint:Hide() end)
  p.search:HookScript("OnEditFocusLost", function() p.Refresh() end)
  palette = p
  return p
end

-- Simple / Advanced switched in Settings, or the picked element changed: show the matching rows
OnChanged(function(what)
  if (what == "settings" or what == "select" or what == "design" or what == "library") and palette and palette:IsShown() then palette.Refresh() end
end)

function PaletteRow(kind, key)
  if not palette then return nil end
  for _, r in ipairs(palette.rows) do if r.kind == kind and r.key == key then return r end end
end

ns.stamps = ns.stamps or {}
ns.stamps["UI/Palette.lua"] = VERSION
