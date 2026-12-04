-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/Palette.lua
-- The Add panel: every element and ready-made piece. Click one: it goes into the frame you
-- picked (or the middle of the screen when nothing is picked).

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

local function Row(parent, icon, label, tipTitle, tipText, onClick)
  local r = CreateFrame("Button", nil, parent)
  r:SetHeight(ROW - 2)
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 0.82, 0, 0.15)
  local stripe = r:CreateTexture(nil, "BACKGROUND")
  stripe:SetAllPoints()
  themed.stripes[stripe] = true
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(18, 18)
  r.icon:SetPoint("LEFT", 3, 0)
  r.icon:SetTexture(icon)
  r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
  r.text:SetPoint("RIGHT", -4, 0)
  r.text:SetJustifyH("LEFT")
  r.text:SetWordWrap(false)
  r.text:SetText(label)
  r:SetScript("OnClick", function() Safely("add " .. label, onClick) end)
  TipOn(r, tipTitle, tipText, function()
    local p = AddTargetParent()
    return p and ("Goes into " .. p.name .. ".") or "Goes in the middle of the screen. Pick a frame first to put it inside."
  end)
  return r
end

function BuildPalette()
  if palette then return palette end
  local p = Panel("FramesmithPalette", { title = "Add", w = 176, h = 560, key = "palette", resizable = true, minW = 150, minH = 200, maxW = 320, strata = TOOL_STRATA })
  p.close:SetScript("OnClick", function() TogglePanel("palette", false) end)
  local scroll, content = ScrollArea(p)
  scroll:SetPoint("TOPLEFT", 8, -28)
  scroll:SetPoint("BOTTOMRIGHT", -28, 18)
  content:SetWidth(140)
  p.rows = {}
  p.headers = {}
  p.headers.elements = Heading(content, "Elements", 140)
  p.headers.templates = Heading(content, "Ready-made", 140)
  for _, key in ipairs(TYPE_ORDER) do
    local t = TYPES[key]
    local r = Row(content, t.icon, t.label, t.label, t.tip, function() AddElement(key) end)
    r.simple, r.kind, r.key = t.simple, "type", key
    p.rows[#p.rows + 1] = r
  end
  for _, t in ipairs(TEMPLATES) do
    local r = Row(content, t.icon, t.label, t.label, t.tip, function() AddTemplate(t.key, AddTargetParent()) end)
    r.simple, r.kind, r.key = t.simple, "template", t.key
    p.rows[#p.rows + 1] = r
  end
  function p.Refresh()
    local y = 0
    local simple = IsSimple()
    for _, kind in ipairs({ "type", "template" }) do
      local h = p.headers[kind == "type" and "elements" or "templates"]
      h:ClearAllPoints()
      h:SetPoint("TOPLEFT", 0, -y)
      h:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -y)
      y = y + 20
      for _, r in ipairs(p.rows) do
        if r.kind == kind then
          local show = r.simple or not simple
          r:SetShown(show)
          if show then
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -y)
            r:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -y)
            y = y + ROW
          end
        end
      end
      y = y + 6
    end
    content:SetHeight(y)
  end
  p:HookScript("OnShow", p.Refresh)
  palette = p
  return p
end

-- Simple / Advanced switched in Settings: show the matching rows
OnChanged(function(what)
  if what == "settings" and palette and palette:IsShown() then palette.Refresh() end
end)

function PaletteRow(kind, key)
  if not palette then return nil end
  for _, r in ipairs(palette.rows) do if r.kind == kind and r.key == key then return r end end
end

ns.stamps = ns.stamps or {}
ns.stamps["UI/Palette.lua"] = VERSION
