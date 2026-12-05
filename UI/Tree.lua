-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/Tree.lua
-- The Elements panel: everything in your design as a tree, with a search. Click to pick
-- (Ctrl-click for more), drag a row onto a frame to put it inside, or between rows to change the
-- order. The eye starts an element hidden; the arrow folds a frame up; the orange badge counts
-- the logic boxes that use it (click: see them in the Logic window).

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local tree
local ROW = 22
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
  r.stripe = r:CreateTexture(nil, "BACKGROUND")
  r.stripe:SetAllPoints()
  r.stripe:SetColorTexture(1, 1, 1, 0.025)
  r.sel = r:CreateTexture(nil, "BACKGROUND", nil, 1)
  r.sel:SetAllPoints()
  r.sel:SetColorTexture(1, 0.82, 0, 0.14)
  r.selBar = r:CreateTexture(nil, "ARTWORK")
  r.selBar:SetPoint("TOPLEFT")
  r.selBar:SetPoint("BOTTOMLEFT")
  r.selBar:SetWidth(3)
  r.selBar:SetColorTexture(1, 0.82, 0, 1)
  -- indent guides (one per level)
  r.guides = {}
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
  r.kindText = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.kindText:SetJustifyH("RIGHT")
  -- logic tied to it: click to see it in the Logic window
  r.logic = CreateFrame("Button", nil, r, BackdropTemplateMixin and "BackdropTemplate" or nil)
  r.logic:SetSize(20, 14)
  if r.logic.SetBackdrop then
    r.logic:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    r.logic:SetBackdropColor(0.35, 0.18, 0.05, 1)
    r.logic:SetBackdropBorderColor(0.9, 0.45, 0.15, 1)
  end
  r.logic.text = r.logic:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.logic.text:SetPoint("CENTER")
  r.logic:SetScript("OnClick", function()
    local n = r.fsNode
    if not n then return end
    ShowLogic()
    ToggleLogicFind(true)
    local f = LogicFrame().find
    f.search:SetText(n.name)
    Safely("logic find", RefreshLogicFind)
    RefreshLogic()
  end)
  TipOn(r.logic, "Logic", function() return r.logic.tip or "" end, "Click: its boxes in the Logic window.")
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
  local p = Panel("FramesmithTree", { title = "Elements", w = 312, h = 329, key = "tree", resizable = true, minW = 290, minH = 180, maxW = 460, strata = TOOL_STRATA })
  p.close:SetScript("OnClick", function() TogglePanel("tree", false) end)
  p.search = TextField(p, 200, nil)
  p.search:SetPoint("TOPLEFT", 16, -30)
  p.search:SetPoint("TOPRIGHT", -60, -30)
  p.search:HookScript("OnTextChanged", function() RefreshTree() end)
  p.search:HookScript("OnEscapePressed", function(self) self:SetText("") end)
  p.search:HookScript("OnEnterPressed", function()
    local r = p.rows[1]
    if r and r:IsShown() and r.fsNode then Select(r.fsNode.id) end
  end)
  TipOn(p.search, "Find", "Part of a name, a type or its text (gre finds the Greet button). Enter picks the first.")
  p.searchHint = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.searchHint:SetPoint("LEFT", p.search, "LEFT", 6, 0)
  p.searchHint:SetText("Find...")
  p.search:HookScript("OnEditFocusGained", function() p.searchHint:Hide() end)
  p.search:HookScript("OnEditFocusLost", function() RefreshTree() end)
  p.count = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.count:SetPoint("LEFT", p.search, "RIGHT", 8, 0)
  local scroll, content = ScrollArea(p)
  scroll:SetPoint("TOPLEFT", 8, -56)
  scroll:SetPoint("BOTTOMRIGHT", -28, 40)
  content:SetWidth(194)
  p.scroll, p.content = scroll, content
  p.rows = {}
  p.empty = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.empty:SetPoint("TOPLEFT", 4, -4)
  p.empty:SetWidth(180)
  p.empty:SetJustifyH("LEFT")
  p.empty:SetText("Nothing here yet. Click (or drag) something in the Toolbox.")
  -- order and nesting by button too (no dragging needed)
  local function Sel() return FirstSelected() end
  p.up = FlatButton(p, "Up", 36, nil, function() local n = Sel() if n then Edit("up", ReorderNode, n, -1) end end,
    "Up", "Earlier among its siblings (drawn under them).", 20)
  p.up:SetPoint("BOTTOMLEFT", 8, 12)
  p.down = FlatButton(p, "Down", 46, nil, function() local n = Sel() if n then Edit("down", ReorderNode, n, 1) end end,
    "Down", "Later among its siblings (drawn on top).", 20)
  p.down:SetPoint("LEFT", p.up, "RIGHT", 2, 0)
  p.indent = FlatButton(p, "In", 30, nil, function()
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
  p.outdent = FlatButton(p, "Out", 36, nil, function()
    local n = Sel()
    if not (n and n.parent) then return end
    local parent = ParentOf(n)
    local grand = ParentOf(parent)
    local list = grand and grand.children or project.roots
    Edit("out", MoveNode, n, grand and grand.id or nil, (IndexIn(list, parent.id) or #list) + 1)
  end, "Out", "Out of its frame (right after it).", 20)
  p.outdent:SetPoint("LEFT", p.indent, "RIGHT", 2, 0)
  p.dup = FlatButton(p, "Copy", 46, { 0.4, 0.7, 1 }, function() Duplicate() end, "Duplicate", "A copy of the picked elements, next to them (Ctrl+D).", 20)
  p.dup:SetPoint("LEFT", p.outdent, "RIGHT", 6, 0)
  p.del = FlatButton(p, "Delete", 56, { 1, 0.35, 0.3 }, function() DeleteSelected() end, "Delete", "The picked elements and what's inside them. Ctrl+Z brings them back.", 20)
  p.del:SetPoint("LEFT", p.dup, "RIGHT", 2, 0)
  p.Refresh = RefreshTree
  p.OnResized = RefreshTree
  p:HookScript("OnShow", RefreshTree)
  tree = p
  return p
end

function RefreshTree()
  if not (tree and tree:IsShown() and project) then return end
  local q = (tree.search:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
  tree.searchHint:SetShown(q == "" and not tree.search:HasFocus())
  -- searching: the matches and the frames they're in
  local keep
  if q ~= "" then
    keep = {}
    for id, n in pairs(project.nodes) do
      local hit = FuzzyScore(n.name, q) or FuzzyScore(TYPES[n.type].label, q)
      local own = Prop(n, "text") or Prop(n, "title") or Prop(n, "label")
      if not hit and type(own) == "string" and own ~= "" then hit = FuzzyScore(own, q) end
      if hit then
        keep[id] = true
        local p = ParentOf(n)
        while p do keep[p.id] = true; p = ParentOf(p) end
      end
    end
  end
  -- logic boxes per element
  local logicCount = {}
  for _, b in pairs(project.graph and project.graph.boxes or {}) do
    if b.v and b.v.element then logicCount[b.v.element] = (logicCount[b.v.element] or 0) + 1 end
  end
  local list = {}
  local total = 0
  local function Add(ids, depth)
    for _, id in ipairs(ids) do
      local n = Node(id)
      if n then
        total = total + 1
        if not keep or keep[id] then
          list[#list + 1] = { n = n, depth = depth }
          if keep or not Collapsed(id) then Add(n.children, depth + 1) end
        end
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
    local indent = item.depth * 14
    -- the guide lines for the levels it's under
    for d = 1, item.depth do
      local gl = r.guides[d]
      if not gl then gl = r:CreateTexture(nil, "BORDER"); gl:SetColorTexture(1, 1, 1, 0.09); gl:SetWidth(1); r.guides[d] = gl end
      gl:ClearAllPoints()
      gl:SetPoint("TOPLEFT", (d - 1) * 14 + 7, 0)
      gl:SetPoint("BOTTOMLEFT", (d - 1) * 14 + 7, 0)
      gl:Show()
    end
    for d = item.depth + 1, #r.guides do r.guides[d]:Hide() end
    r.stripe:SetShown(i % 2 == 0)
    r.fold:ClearAllPoints()
    r.fold:SetPoint("LEFT", indent, 0)
    local container = IsContainer(n) and #n.children > 0
    r.fold:SetShown(container)
    r.fold.tex:SetTexture(Collapsed(n.id) and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
    r.icon:ClearAllPoints()
    r.icon:SetPoint("LEFT", indent + 15, 0)
    r.icon:SetTexture(TYPES[n.type].icon)
    -- right side: logic badge, the type, the eye
    local lc = logicCount[n.id] or 0
    r.logic:SetShown(lc > 0)
    r.logic.text:SetText(lc)
    r.logic.tip = lc == 1 and "1 logic box uses it." or (lc .. " logic boxes use it.")
    r.logic:ClearAllPoints()
    r.logic:SetPoint("RIGHT", r.eye, "LEFT", -3, 0)
    r.kindText:ClearAllPoints()
    r.kindText:SetPoint("RIGHT", lc > 0 and r.logic or r.eye, "LEFT", -4, 0)
    r.kindText:SetText(TYPES[n.type].label)
    r.kindText:SetShown((tree:GetWidth() or 0) > 230)
    r.text:ClearAllPoints()
    r.text:SetPoint("LEFT", r.icon, "RIGHT", 5, 0)
    r.text:SetPoint("RIGHT", r.kindText:IsShown() and r.kindText or r.eye, "LEFT", -4, 0)
    local tab = ""
    if n.tab and ParentOf(n) and ParentOf(n).type == "Tabs" then
      local names = SplitList(Prop(ParentOf(n), "tabs"))
      tab = " |cff999999[" .. (names[n.tab] or ("page " .. n.tab)) .. "]|r"
    end
    r.text:SetText((n.hidden and "|cff888888" or "") .. n.name .. (n.hidden and "|r" or "") .. tab)
    r.eye.tex:SetTexture(n.hidden and "Interface\\Buttons\\UI-CheckBox-Check-Disabled" or "Interface\\Buttons\\UI-CheckBox-Check")
    r.eye.tex:SetAlpha(n.hidden and 0.4 or 0.9)
    r.sel:SetShown(IsSelected(n.id))
    r.selBar:SetShown(IsSelected(n.id))
    r:Show()
  end
  for i = #list + 1, #tree.rows do tree.rows[i]:Hide(); tree.rows[i].fsNode = nil end
  tree.content:SetHeight(math.max(10, #list * ROW))
  tree.empty:SetShown(#list == 0)
  tree.empty:SetText(q ~= "" and ("Nothing called \"" .. q .. "\".") or "Nothing here yet. Click (or drag) something in the Toolbox.")
  tree.count:SetText(keep and (#list .. " / " .. total) or (total .. (total == 1 and " element" or "")))
  local one = #selOrder == 1
  tree.up:SetEnabled(one)
  tree.down:SetEnabled(one)
  tree.indent:SetEnabled(one)
  tree.outdent:SetEnabled(one and FirstSelected() and FirstSelected().parent ~= nil or false)
  tree.del:SetEnabled(#selOrder > 0)
  tree.dup:SetEnabled(#selOrder > 0)
end
OnChanged(function(what) if what ~= "drag" then RefreshTree() end end)

function TreeRows() return tree and tree.rows or {} end

ns.stamps = ns.stamps or {}
ns.stamps["UI/Tree.lua"] = VERSION
