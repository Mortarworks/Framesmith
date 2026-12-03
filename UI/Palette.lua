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

function AddElement(typeKey)
  local parent = AddTargetParent()
  local node
  Edit("add " .. typeKey, function()
    local t = TYPES[typeKey]
    if parent then
      -- a little in from the top-left, stepping down for each one already there
      local cl, cr, ct, cb = ContentRectOf(parent)
      local n = #parent.children
      local g = Settings().gridSize or 16
      local x = SnapValue(g + (n % 6) * g)
      local y = -SnapValue(math.max(g, 28) + (n % 6) * g)
      if cl and (x + t.w > cr - cl) then x = 0 end
      node = AddNode(typeKey, parent.id, x, y)
    else
      node = AddNode(typeKey, nil)
      -- several in a row don't land on top of each other
      local n = #project.roots - 1
      node.anchor.x = (n % 5) * 24
      node.anchor.y = -(n % 5) * 24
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
