-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/Tree.lua
-- The Elements panel: everything in your design as a tree. Click to pick (Ctrl-click for more),
-- drag a row onto a frame to put it inside, or between rows to change the order. The eye starts
-- an element hidden; the arrow folds a frame up.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local tree
local ROW = 18
local rowDrag -- { node, startY }

local function Collapsed(id)
  return project and project.collapsed and project.collapsed[id]
end

local function RowUnderCursor()
  if not tree then return nil end
  for _, r in ipairs(tree.rows) do
    if r:IsShown() and r.fsNode and r:IsMouseOver() then return r end
  end
end

---Drop node on another row: a frame takes it inside; anything else, it goes just before that row.
function TreeDrop(node, target, before)
  if not (node and target) or node == target then return false end
  if IsInside(target, node) then return false end
  if IsContainer(target) and not before then
    return Edit("move into " .. target.name, MoveNode, node, target.id)
  end
  local list = SiblingsOf(target)
  local idx = IndexIn(list, target.id)
  local same = node.parent == target.parent
  local cur = same and IndexIn(list, node.id)
  if same and cur and cur < idx then idx = idx - 1 end
  return Edit("move", MoveNode, node, target.parent, idx)
end

local function RowMenu(node)
  if not IsSelected(node.id) then Select(node.id) end
  ShowElementMenu(node)
end

local function MakeRow(content)
  local r = CreateFrame("Button", nil, content)
  r:SetHeight(ROW)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.sel = r:CreateTexture(nil, "BACKGROUND")
  r.sel:SetAllPoints()
  r.sel:SetColorTexture(0.2, 0.9, 1, 0.2)
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 1, 1, 0.08)
  r.drop = r:CreateTexture(nil, "OVERLAY")
  r.drop:SetColorTexture(1, 0.82, 0, 0.9)
  r.drop:SetHeight(2)
  r.drop:SetPoint("TOPLEFT")
  r.drop:SetPoint("TOPRIGHT")
  r.drop:Hide()
  r.into = r:CreateTexture(nil, "BORDER")
  r.into:SetAllPoints()
  r.into:SetColorTexture(1, 0.82, 0, 0.22)
  r.into:Hide()
  r.fold = CreateFrame("Button", nil, r)
  r.fold:SetSize(14, 14)
  r.fold.tex = r.fold:CreateTexture(nil, "ARTWORK")
  r.fold.tex:SetAllPoints()
  r.fold:SetScript("OnClick", function()
    local n = r.fsNode
    if not n then return end
    project.collapsed = project.collapsed or {}
    project.collapsed[n.id] = not project.collapsed[n.id] or nil
    RefreshTree()
  end)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(14, 14)
  r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.text:SetJustifyH("LEFT")
  r.text:SetWordWrap(false)
  r.eye = CreateFrame("Button", nil, r)
  r.eye:SetSize(16, 16)
  r.eye:SetPoint("RIGHT", -2, 0)
  r.eye.tex = r.eye:CreateTexture(nil, "ARTWORK")
  r.eye.tex:SetAllPoints()
  r.eye:SetScript("OnClick", function()
    local n = r.fsNode
    if n then Edit("hidden", function() n.hidden = not n.hidden or nil end) end
  end)
  TipOn(r.eye, "Start hidden", "Hidden elements start hidden in the exported code (show them from your own code). Here they show faintly.")
  r.text:SetPoint("RIGHT", r.eye, "LEFT", -2, 0)
  r:SetScript("OnMouseDown", function(self, mouse)
    if mouse == "LeftButton" and self.fsNode then
      local _, y = CursorXY()
      rowDrag = { node = self.fsNode, y = y, moved = false }
      tree:SetScript("OnUpdate", function() Safely("tree drag", TreeDragUpdate) end)
    end
  end)
  r:SetScript("OnMouseUp", function(self, mouse)
    if mouse ~= "LeftButton" then return end
    local d = rowDrag
    rowDrag = nil
    tree:SetScript("OnUpdate", nil)
    for _, x in ipairs(tree.rows) do x.drop:Hide(); x.into:Hide() end
    if d and d.moved then
      local target = RowUnderCursor()
      if target and target.fsNode then
        local before = IsShiftKeyDown() or not IsContainer(target.fsNode)
        TreeDrop(d.node, target.fsNode, before)
      end
      return
    end
    if self.fsNode then Select(self.fsNode.id, IsControlKeyDown() or IsShiftKeyDown()) end
  end)
  r:SetScript("OnClick", function(self, mouse)
    if mouse == "RightButton" and self.fsNode then RowMenu(self.fsNode) end
  end)
  return r
end

function TreeDragUpdate()
  if not rowDrag then return end
  local _, y = CursorXY()
  if not rowDrag.moved and math.abs(y - rowDrag.y) < 4 then return end
  rowDrag.moved = true
  local target = RowUnderCursor()
  for _, x in ipairs(tree.rows) do
    local on = x == target and x.fsNode ~= rowDrag.node
    local into = on and IsContainer(x.fsNode) and not IsShiftKeyDown()
    x.into:SetShown(into and true or false)
    x.drop:SetShown(on and not into and true or false)
  end
end

function BuildTree()
  if tree then return tree end
  local p = Panel("FramesmithTree", { title = "Elements", w = 256, h = 330, key = "tree", resizable = true, minW = 256, minH = 160, maxW = 460, strata = TOOL_STRATA })
  p.close:SetScript("OnClick", function() TogglePanel("tree", false) end)
  local scroll, content = ScrollArea(p)
  scroll:SetPoint("TOPLEFT", 8, -28)
  scroll:SetPoint("BOTTOMRIGHT", -28, 40)
  content:SetWidth(194)
  p.scroll, p.content = scroll, content
  p.rows = {}
  p.empty = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.empty:SetPoint("TOPLEFT", 4, -4)
  p.empty:SetWidth(180)
  p.empty:SetJustifyH("LEFT")
  p.empty:SetText("Nothing here yet. Click something in Add.")
  -- order and nesting by button too (no dragging needed)
  local function Sel() return FirstSelected() end
  p.up = SmallButton(p, "Up", 40, function() local n = Sel() if n then Edit("up", ReorderNode, n, -1) end end,
    "Up", "Earlier among its siblings (drawn under them).", 20)
  p.up:SetPoint("BOTTOMLEFT", 8, 12)
  p.down = SmallButton(p, "Down", 46, function() local n = Sel() if n then Edit("down", ReorderNode, n, 1) end end,
    "Down", "Later among its siblings (drawn on top).", 20)
  p.down:SetPoint("LEFT", p.up, "RIGHT", 2, 0)
  p.indent = SmallButton(p, "In", 34, function()
    local n = Sel()
    if not n then return end
    local list = SiblingsOf(n)
    local i = IndexIn(list, n.id)
    for j = (i or 1) - 1, 1, -1 do
      local prev = Node(list[j])
      if prev and IsContainer(prev) then Edit("into " .. prev.name, MoveNode, n, prev.id) return end
    end
    Print("Put a frame above it first: In moves it into the frame above.")
  end, "In", "Into the frame just above it in the list.", 20)
  p.indent:SetPoint("LEFT", p.down, "RIGHT", 2, 0)
  p.outdent = SmallButton(p, "Out", 40, function()
    local n = Sel()
    if not (n and n.parent) then return end
    local parent = ParentOf(n)
    local grand = ParentOf(parent)
    local list = grand and grand.children or project.roots
    Edit("out", MoveNode, n, grand and grand.id or nil, (IndexIn(list, parent.id) or #list) + 1)
  end, "Out", "Out of its frame (right after it).", 20)
  p.outdent:SetPoint("LEFT", p.indent, "RIGHT", 2, 0)
  p.del = SmallButton(p, "Delete", 52, function() DeleteSelected() end, "Delete", "The picked elements and what's inside them. Ctrl+Z brings them back.", 20)
  p.del:SetPoint("BOTTOMRIGHT", -20, 12)
  p.Refresh = RefreshTree
  p.OnResized = RefreshTree
  p:HookScript("OnShow", RefreshTree)
  tree = p
  return p
end

function RefreshTree()
  if not (tree and tree:IsShown() and project) then return end
  local list = {}
  local function Add(ids, depth)
    for _, id in ipairs(ids) do
      local n = Node(id)
      if n then
        list[#list + 1] = { n = n, depth = depth }
        if not Collapsed(id) then Add(n.children, depth + 1) end
      end
    end
  end
  Add(project.roots, 0)
  local w = math.max(120, (tree:GetWidth() or 230) - 36)
  tree.content:SetWidth(w)
  for i, item in ipairs(list) do
    local r = tree.rows[i] or MakeRow(tree.content)
    tree.rows[i] = r
    local n = item.n
    r.fsNode = n
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
    r:SetWidth(w)
    local indent = item.depth * 12
    r.fold:ClearAllPoints()
    r.fold:SetPoint("LEFT", indent, 0)
    local container = IsContainer(n) and #n.children > 0
    r.fold:SetShown(container)
    r.fold.tex:SetTexture(Collapsed(n.id) and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
    r.icon:ClearAllPoints()
    r.icon:SetPoint("LEFT", indent + 15, 0)
    r.icon:SetTexture(TYPES[n.type].icon)
    r.text:ClearAllPoints()
    r.text:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
    r.text:SetPoint("RIGHT", r.eye, "LEFT", -2, 0)
    local tab = ""
    if n.tab and ParentOf(n) and ParentOf(n).type == "Tabs" then
      local names = SplitList(Prop(ParentOf(n), "tabs"))
      tab = " |cff999999[" .. (names[n.tab] or ("page " .. n.tab)) .. "]|r"
    end
    r.text:SetText((n.hidden and "|cff888888" or "") .. n.name .. (n.hidden and "|r" or "") .. tab)
    r.eye.tex:SetTexture(n.hidden and "Interface\\Buttons\\UI-CheckBox-Check-Disabled" or "Interface\\Buttons\\UI-CheckBox-Check")
    r.eye.tex:SetAlpha(n.hidden and 0.4 or 0.9)
    r.sel:SetShown(IsSelected(n.id))
    r:Show()
  end
  for i = #list + 1, #tree.rows do tree.rows[i]:Hide(); tree.rows[i].fsNode = nil end
  tree.content:SetHeight(math.max(10, #list * ROW))
  tree.empty:SetShown(#list == 0)
  local one = #selOrder == 1
  tree.up:SetEnabled(one)
  tree.down:SetEnabled(one)
  tree.indent:SetEnabled(one)
  tree.outdent:SetEnabled(one and FirstSelected() and FirstSelected().parent ~= nil or false)
  tree.del:SetEnabled(#selOrder > 0)
end
OnChanged(function(what) if what ~= "drag" then RefreshTree() end end)

function TreeRows() return tree and tree.rows or {} end

ns.stamps = ns.stamps or {}
ns.stamps["UI/Tree.lua"] = VERSION
