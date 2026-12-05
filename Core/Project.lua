-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: Core/Project.lua
-- Projects (many, by name) and what's in them: elements in a tree, where each one sits (an anchor
-- to its parent or a sibling), undo / redo, copy / paste, selection, align and distribute.
--
-- project = { name, created, modified, nextId, roots = {ids}, nodes = { [id] = node } }
-- node = { id, type, name, parent (id or nil = the screen), children = {ids}, tab (page in Tabs),
--   w, h, fill (stretch over the parent), inset, anchor = { point, rel (sibling id or nil = parent),
--   relPoint, x, y }, strata, level, hidden, alpha, props = {} }

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

project = nil          -- the open project
selection = {}         -- [id] = true
selOrder = {}          -- ids in the order picked (the first is the one align lines up to)
local undo, redo = {}, {}
clipboard = nil

------------------------------------------------------------------------
-- Projects
------------------------------------------------------------------------
function NewProjectTable(name)
  return { name = name, created = time(), modified = time(), nextId = 1, roots = {}, nodes = {}, version = 1 }
end

function ProjectNames()
  local list = {}
  for name in pairs(db.projects) do list[#list + 1] = name end
  table.sort(list, function(a, b) return a:lower() < b:lower() end)
  return list
end

function UniqueProjectName(base)
  base = (base and base ~= "") and base or "My Design"
  if not db.projects[base] then return base end
  local i = 2
  while db.projects[base .. " " .. i] do i = i + 1 end
  return base .. " " .. i
end

function OpenProject(name)
  local p = db.projects[name]
  if not p then return false end
  FixProject(p)
  project = p
  db.current = name
  selection, selOrder = {}, {}
  undo, redo = {}, {}
  Changed("open")
  return true
end

---A new project (a copy of from, or blank). A blank one starts with a Frame in it, picked
---(setting startFrame), unless noStarter (a ready-made piece goes in instead).
function CreateProject(name, from, noStarter)
  name = UniqueProjectName(name)
  local p = from and CopyDeep(from) or NewProjectTable(name)
  p.name = name
  p.created, p.modified = time(), time()
  db.projects[name] = p
  OpenProject(name)
  if not from and not noStarter and Settings().startFrame ~= false then
    local f = AddNode("Frame", nil)
    f.name = UniqueName("mainFrame")
    SnapToGrid(f)
    Select(f.id)
  end
  return name
end

function RenameProject(old, new)
  new = tostring(new or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if new == "" or not db.projects[old] then return false, "Give it a name." end
  if new ~= old and db.projects[new] then return false, "There's already a project called " .. new .. "." end
  local p = db.projects[old]
  db.projects[old] = nil
  p.name = new
  db.projects[new] = p
  if db.current == old then db.current = new end
  Changed("rename")
  return true
end

function DeleteProject(name)
  if not db.projects[name] then return end
  db.projects[name] = nil
  if db.current == name then
    project = nil
    db.current = nil
    local names = ProjectNames()
    if names[1] then OpenProject(names[1]) else CreateProject("My Design") end
  else
    Changed("delete project")
  end
end

-- The open project, made if there's none
function EnsureProject()
  if project then return project end
  if db.current and db.projects[db.current] then OpenProject(db.current) return project end
  local names = ProjectNames()
  if names[1] then OpenProject(names[1]) else CreateProject("My Design") end
  return project
end

-- Old or hand-made data: fill in what's missing, drop what points nowhere
function FixProject(p)
  p.nodes = p.nodes or {}
  p.roots = p.roots or {}
  p.nextId = p.nextId or 1
  for id, n in pairs(p.nodes) do
    n.id = id
    n.children = n.children or {}
    n.props = n.props or {}
    n.anchor = n.anchor or { point = "CENTER", relPoint = "CENTER", x = 0, y = 0 }
    if not TYPES[n.type] then n.type = "Frame" end
    if id >= p.nextId then p.nextId = id + 1 end
  end
  local function Clean(list)
    local out = {}
    for _, id in ipairs(list) do if p.nodes[id] then out[#out + 1] = id end end
    return out
  end
  p.roots = Clean(p.roots)
  for _, n in pairs(p.nodes) do n.children = Clean(n.children) end
end

------------------------------------------------------------------------
-- Change: every edit goes through here (undo step, redraw)
------------------------------------------------------------------------
listeners = {}
function OnChanged(fn) listeners[#listeners + 1] = fn end
function Changed(what)
  if project then project.modified = time() end
  for _, fn in ipairs(listeners) do Safely("refresh " .. tostring(what), fn, what) end
end

local function Snapshot()
  return { nodes = CopyDeep(project.nodes), roots = CopyDeep(project.roots), nextId = project.nextId,
    toc = CopyDeep(project.toc), graph = CopyDeep(project.graph), files = CopyDeep(project.files) }
end
-- Back to a snapshot. Node tables that exist in both stay the same tables (filled in again), so
-- anything holding one (a panel, a drag) still points at the real thing.
local function Restore(s)
  local old = project.nodes
  local nodes = {}
  for id, saved in pairs(s.nodes) do
    local n = old[id]
    if n then
      for k in pairs(n) do n[k] = nil end
      for k, v in pairs(CopyDeep(saved)) do n[k] = v end
    else
      n = CopyDeep(saved)
    end
    nodes[id] = n
  end
  project.nodes, project.roots, project.nextId = nodes, CopyDeep(s.roots), s.nextId
  project.toc, project.graph, project.files = CopyDeep(s.toc), CopyDeep(s.graph), CopyDeep(s.files)
  for id in pairs(selection) do if not project.nodes[id] then selection[id] = nil end end
  local order = {}
  for _, id in ipairs(selOrder) do if selection[id] then order[#order + 1] = id end end
  selOrder = order
end

---Remember how things are now (for Undo). Call before changing anything. label: what the change
---is (the History box shows it)
function Mark(label)
  if not project then return end
  local snap = Snapshot()
  snap.label, snap.at = label or "change", time()
  undo[#undo + 1] = snap
  while #undo > (Settings().undoSteps or 60) do table.remove(undo, 1) end
  redo = {}
end

---Mark, run fn, then redraw. fn changes the project.
function Edit(label, fn, ...)
  if not project then return end
  Mark(label)
  local ok = Safely(label, fn, ...)
  Changed(label)
  return ok
end

function CanUndo() return #undo > 0 end
function CanRedo() return #redo > 0 end
function Undo()
  if not (project and #undo > 0) then return end
  local back = table.remove(undo)
  local snap = Snapshot()
  snap.label, snap.at = back.label, back.at
  redo[#redo + 1] = snap
  Restore(back)
  Changed("undo")
end
function Redo()
  if not (project and #redo > 0) then return end
  local fwd = table.remove(redo)
  local snap = Snapshot()
  snap.label, snap.at = fwd.label, fwd.at
  undo[#undo + 1] = snap
  Restore(fwd)
  Changed("redo")
end

---The steps you can undo (newest first) and redo (next first): { label, at }
function UndoSteps()
  local list = {}
  for i = #undo, 1, -1 do list[#list + 1] = { label = undo[i].label or "change", at = undo[i].at } end
  return list
end
function RedoSteps()
  local list = {}
  for i = #redo, 1, -1 do list[#list + 1] = { label = redo[i].label or "change", at = redo[i].at } end
  return list
end
---Undo n steps at once (the History box), or redo n
function UndoTimes(n) for _ = 1, n or 1 do if #undo == 0 then break end Undo() end end
function RedoTimes(n) for _ = 1, n or 1 do if #redo == 0 then break end Redo() end end
---Opening another project starts its history fresh
function ClearHistory() undo, redo = {}, {} end

------------------------------------------------------------------------
-- Nodes and the tree
------------------------------------------------------------------------
function Node(id) return project and id and project.nodes[id] end
function ParentOf(node) return node and node.parent and Node(node.parent) end
function SiblingsOf(node)
  local p = ParentOf(node)
  return p and p.children or project.roots
end
function IndexIn(list, id) for i, x in ipairs(list) do if x == id then return i end end end

function IsContainer(node) return node and TYPES[node.type] and TYPES[node.type].container or false end
function IsRegion(node) return node and TYPES[node.type] and TYPES[node.type].region or false end

---Is a inside b (or b itself)?
function IsInside(a, b)
  local n = a
  while n do
    if n.id == b.id then return true end
    n = ParentOf(n)
  end
  return false
end

function DepthOf(node)
  local d, n = 0, ParentOf(node)
  while n do d = d + 1; n = ParentOf(n) end
  return d
end

---Every node, parents before children, in tree order.
function Walk(fn, list, depth)
  list = list or (project and project.roots) or {}
  depth = depth or 0
  for _, id in ipairs(list) do
    local n = Node(id)
    if n then
      fn(n, depth)
      Walk(fn, n.children, depth + 1)
    end
  end
end

function AllNodes()
  local out = {}
  Walk(function(n) out[#out + 1] = n end)
  return out
end

-- The window an element is in (the top-most frame above it), for "close window" buttons
function WindowOf(node)
  local n, top = node, nil
  while ParentOf(n) do n = ParentOf(n); top = n end
  return top
end

function NextSibling(node)
  local list = SiblingsOf(node)
  local i = IndexIn(list, node.id)
  return i and Node(list[i + 1])
end

function UniqueName(base, except)
  base = (base and base ~= "") and base or "element"
  local used = {}
  for _, n in pairs(project.nodes) do if n ~= except then used[(n.name or ""):lower()] = true end end
  if not used[base:lower()] then return base end
  local i = 2
  while used[(base .. i):lower()] do i = i + 1 end
  return base .. i
end

---A new element of a type, put in parentId (nil = the screen) at x, y (top-left offset in the parent).
function AddNode(typeKey, parentId, x, y, props, w, h)
  local t = TYPES[typeKey]
  if not t then return nil end
  local id = project.nextId
  project.nextId = id + 1
  local parent = Node(parentId)
  if parent and not IsContainer(parent) then parent = ParentOf(parent) end
  local node = {
    id = id, type = typeKey, name = UniqueName(VarName(t.label)), parent = parent and parent.id or nil, children = {},
    w = w or t.w, h = h or t.h, props = CopyDeep(props or {}),
    anchor = { point = "TOPLEFT", relPoint = "TOPLEFT", x = x or 0, y = y or 0 },
  }
  if parent and parent.type == "Tabs" then node.tab = Prop(parent, "page") or 1 end
  if not parent then
    -- on the screen: centered, so it shows up in the middle wherever the screen is
    if x == nil then node.anchor = { point = "CENTER", relPoint = "CENTER", x = 0, y = 0 } end
  end
  project.nodes[id] = node
  local list = parent and parent.children or project.roots
  list[#list + 1] = id
  return node
end

local function RemoveFromParent(node)
  local list = SiblingsOf(node)
  local i = IndexIn(list, node.id)
  if i then table.remove(list, i) end
end

function DeleteNode(node)
  if not node then return end
  for _, cid in ipairs(CopyDeep(node.children)) do DeleteNode(Node(cid)) end
  RemoveFromParent(node)
  project.nodes[node.id] = nil
  selection[node.id] = nil
  -- siblings anchored to it go back to their parent (same spot)
  for _, n in pairs(project.nodes) do
    if n.anchor and n.anchor.rel == node.id then KeepSpot(n, function() n.anchor.rel = nil end) end
  end
end

---Put node into newParent (nil = the screen) at index (nil = last), keeping it where it is on screen.
function MoveNode(node, newParentId, index)
  local newParent = Node(newParentId)
  if newParent and (not IsContainer(newParent) or IsInside(newParent, node)) then return false end
  local l, r, t, b = RectOf(node)
  RemoveFromParent(node)
  node.parent = newParent and newParent.id or nil
  if newParent and newParent.type == "Tabs" then node.tab = Prop(newParent, "page") or 1 else node.tab = nil end
  local list = newParent and newParent.children or project.roots
  index = index and math.max(1, math.min(index, #list + 1)) or (#list + 1)
  table.insert(list, index, node.id)
  -- a sibling anchor can't cross parents: back to the parent, same spot
  node.anchor.rel = nil
  if l then PlaceAt(node, l, t) end
  return true
end

---Move node up (-1) or down (+1) among its siblings (drawn later = on top).
function ReorderNode(node, step)
  local list = SiblingsOf(node)
  local i = IndexIn(list, node.id)
  local j = i and i + step
  if not (j and j >= 1 and j <= #list) then return false end
  list[i], list[j] = list[j], list[i]
  return true
end

------------------------------------------------------------------------
-- Where things are on screen. Everything is worked out from the design itself (not read back from
-- the game), so it's the same in game, in the mock and in exported code.
-- A rect is left, right, top, bottom in screen units, y going up.
------------------------------------------------------------------------
function ScreenSize()
  local w = UIParent and UIParent:GetWidth() or 0
  local h = UIParent and UIParent:GetHeight() or 0
  if not w or w <= 0 then w = 1920 end
  if not h or h <= 0 then h = 1080 end
  return w, h
end

---Stretch across (fillX) or up and down (fillY): the two points it's pinned by, each
---{ point, relPoint, x, y } (to its frame; the gap is node.inset)
function StretchPoints(node)
  local a = node.anchor or {}
  local i = node.inset or 0
  local pt, rp = a.point or "CENTER", a.relPoint or a.point or "CENTER"
  if node.fillX then
    local v = pt:match("^TOP") or pt:match("^BOTTOM") or ""
    local rv = rp:match("^TOP") or rp:match("^BOTTOM") or ""
    return { { v .. "LEFT", rv .. "LEFT", i, a.y or 0 }, { v .. "RIGHT", rv .. "RIGHT", -i, a.y or 0 } }
  elseif node.fillY then
    local hz = pt:match("LEFT$") or pt:match("RIGHT$") or ""
    local rhz = rp:match("LEFT$") or rp:match("RIGHT$") or ""
    return { { "TOP" .. hz, "TOP" .. rhz, a.x or 0, -i }, { "BOTTOM" .. hz, "BOTTOM" .. rhz, a.x or 0, i } }
  end
end

function PointParts(p)
  p = p or "CENTER"
  return (p:find("LEFT") and 0 or p:find("RIGHT") and 1 or 0.5), (p:find("TOP") and 1 or p:find("BOTTOM") and 0 or 0.5)
end

-- the area a node's children are placed in (a scroll list's inside, a tab page)
function ContentRectOf(node)
  if not node then
    local w, h = ScreenSize()
    return 0, w, h, 0
  end
  local l, r, t, b = RectOf(node)
  if not l then return nil end
  local tp = TYPES[node.type]
  if tp and tp.contentRect then return tp.contentRect(node, l, r, t, b) end
  return l, r, t, b
end

local busy = {}
function RectOf(node)
  if not node then return nil end
  if busy[node.id] then return nil end -- anchored in a loop
  busy[node.id] = true
  local pl, pr, pt, pb = ContentRectOf(ParentOf(node))
  local l, r, t, b
  if pl then
    if node.fill then
      local i = node.inset or 0
      l, r, t, b = pl + i, pr - i, pt - (node.insetTop or i), pb + i
    elseif node.fillX or node.fillY then
      -- stretched one way, placed the other way by its anchor (to its frame)
      local i = node.inset or 0
      local a = node.anchor
      local rh, rv = PointParts(a.relPoint or a.point)
      local h, v = PointParts(a.point)
      if node.fillX then
        l, r = pl + i, pr - i
        local py = pb + (pt - pb) * rv + (a.y or 0)
        b = py - (node.h or 0) * v
        t = b + (node.h or 0)
      else
        b, t = pb + i, pt - i
        local px = pl + (pr - pl) * rh + (a.x or 0)
        l = px - (node.w or 0) * h
        r = l + (node.w or 0)
      end
    else
      local a = node.anchor
      local rl, rr, rt, rb = pl, pr, pt, pb
      if a.rel and Node(a.rel) then rl, rr, rt, rb = RectOf(Node(a.rel)) end
      if rl then
        local rh, rv = PointParts(a.relPoint or a.point)
        local h, v = PointParts(a.point)
        local w, hh = node.w or 0, node.h or 0
        local px = rl + (rr - rl) * rh + (a.x or 0)
        local py = rb + (rt - rb) * rv + (a.y or 0)
        l = px - w * h
        b = py - hh * v
        r, t = l + w, b + hh
      end
    end
  end
  busy[node.id] = nil
  return l, r, t, b
end

---Move node so its top-left corner is at screen (left, top), keeping its anchor points.
function PlaceAt(node, left, top)
  local l, r, t, b = RectOf(node)
  if not l then return end
  node.anchor.x = Round((node.anchor.x or 0) + (left - l))
  node.anchor.y = Round((node.anchor.y or 0) + (top - t))
end

---Run fn (which changes the anchor) without the element moving on screen.
function KeepSpot(node, fn)
  local l, r, t, b = RectOf(node)
  fn()
  if l and not node.fill then PlaceAt(node, l, t) end
end

---Can node be anchored to sibling relId without a loop?
function CanAnchorTo(node, relId)
  if not relId then return true end
  local rel = Node(relId)
  if not rel or rel.id == node.id or rel.parent ~= node.parent then return false end
  local seen, n = {}, rel
  while n and n.anchor and n.anchor.rel do
    if n.anchor.rel == node.id or seen[n.id] then return false end
    seen[n.id] = true
    n = Node(n.anchor.rel)
  end
  return true
end

function SetAnchor(node, point, relId, relPoint)
  if not CanAnchorTo(node, relId) then return false end
  KeepSpot(node, function()
    node.fill = nil
    node.anchor.point = point or node.anchor.point
    node.anchor.rel = relId
    node.anchor.relPoint = relPoint or node.anchor.relPoint or node.anchor.point
  end)
  return true
end

function SnapValue(v)
  if not Settings().snap then return Round(v) end
  local g = Settings().gridSize or 16
  return math.floor(v / g + 0.5) * g
end

-- The grid lines on screen go out from the middle of the screen (the center lines are grid
-- lines too), so it works the same on any screen shape: 16:9, 16:10, ultrawide.
function GridCenter() local w, h = ScreenSize() return w / 2, h / 2 end
function SnapX(x) local cx = GridCenter() return cx + SnapValue(x - cx) end
function SnapY(y) local _, cy = GridCenter() return cy + SnapValue(y - cy) end

---While moving: if the element's middle is close to its frame's middle (the screen's middle for
---elements on the screen), it lands exactly centered. Returns the new left/top or nil.
function SnapCenter(node, l, t, w, h)
  if not Settings().snap then return nil, nil end
  local pl, pr, pt, pb = ContentRectOf(ParentOf(node))
  if not pl then return nil, nil end
  local g = math.max(4, Settings().gridSize or 16) / 2
  local mx, my = (pl + pr) / 2, (pt + pb) / 2
  local nl, nt
  if math.abs(l + w / 2 - mx) <= g then nl = mx - w / 2 end
  if math.abs(t - h / 2 - my) <= g then nt = my + h / 2 end
  return nl, nt
end

---Move node so its top-left corner sits on the nearest grid crossing (snap on)
function SnapToGrid(node)
  if not (node and Settings().snap) or node.fill then return end
  local l, r, t, b = RectOf(node)
  if l then PlaceAt(node, SnapX(l), SnapY(t)) end
end

------------------------------------------------------------------------
-- Selection
------------------------------------------------------------------------
function Selected()
  local list = {}
  for _, id in ipairs(selOrder) do if selection[id] and Node(id) then list[#list + 1] = Node(id) end end
  return list
end
function FirstSelected() return Selected()[1] end
function IsSelected(id) return selection[id] and true or false end

function Select(id, add)
  if not add then selection, selOrder = {}, {} end
  if id and Node(id) then
    if add and selection[id] then
      selection[id] = nil
    else
      selection[id] = true
      selOrder[#selOrder + 1] = id
    end
  end
  local order = {}
  for _, x in ipairs(selOrder) do if selection[x] then order[#order + 1] = x end end
  selOrder = order
  Changed("select")
end

function SelectAll()
  selection, selOrder = {}, {}
  Walk(function(n) selection[n.id] = true; selOrder[#selOrder + 1] = n.id end)
  Changed("select")
end

-- Selected, minus anything whose parent is also selected (moving the parent moves them)
function TopSelected()
  local out = {}
  for _, n in ipairs(Selected()) do
    local p, covered = ParentOf(n), false
    while p do if selection[p.id] then covered = true break end p = ParentOf(p) end
    if not covered then out[#out + 1] = n end
  end
  return out
end

------------------------------------------------------------------------
-- Editing helpers used by the windows
------------------------------------------------------------------------
function ChangeProp(node, key, value, quiet)
  if not node then return end
  Edit("set " .. key, function()
    node.props[key] = CopyDeep(value)
  end)
end

function ChangeField(node, key, value)
  if not node then return end
  Edit("set " .. key, function()
    if key == "w" or key == "h" then
      value = math.max(1, Round(tonumber(value) or 1))
    elseif key == "x" or key == "y" then
      node.anchor[key] = Round(tonumber(value) or 0)
      return
    elseif key == "name" then
      value = UniqueName(VarName(value, "element"), node)
    elseif key == "level" then
      value = value and math.max(0, Round(tonumber(value) or 0)) or nil
    elseif key == "alpha" then
      value = math.max(0, math.min(1, tonumber(value) or 1))
    end
    node[key] = value
  end)
end

function NudgeSelected(dx, dy)
  local list = TopSelected()
  if #list == 0 then return end
  Edit("nudge", function()
    for _, n in ipairs(list) do
      if not n.fill then
        n.anchor.x = Round((n.anchor.x or 0) + dx)
        n.anchor.y = Round((n.anchor.y or 0) + dy)
      end
    end
  end)
end

function DeleteSelected()
  local list = TopSelected()
  if #list == 0 then return end
  Edit("delete", function() for _, n in ipairs(list) do DeleteNode(n) end end)
  Select(nil)
end

------------------------------------------------------------------------
-- Copy / paste: a copy of the elements (with what's inside them)
------------------------------------------------------------------------
function CopyTree(node)
  local c = CopyDeep(node)
  c.children = {}
  for _, cid in ipairs(node.children) do c.children[#c.children + 1] = CopyTree(Node(cid)) end
  return c
end

function CopySelected()
  local list = TopSelected()
  if #list == 0 then return 0 end
  clipboard = { from = {} }
  for _, n in ipairs(list) do
    clipboard[#clipboard + 1] = CopyTree(n)
    clipboard.from[n.id] = true
  end
  return #list
end

-- Put copied trees into the project under parentId; offset moves them a little so they show.
function PasteTrees(trees, parentId, offset)
  local added = {}
  local function Place(c, pid, top)
    local id = project.nextId
    project.nextId = id + 1
    local n = CopyDeep(c)
    n.id, n.parent, n.children = id, pid, {}
    n.name = UniqueName(n.name or "element")
    if top then
      n.anchor.rel = nil
      n.anchor.x = (n.anchor.x or 0) + (offset or 0)
      n.anchor.y = (n.anchor.y or 0) - (offset or 0)
      local parent = Node(pid)
      if parent and parent.type == "Tabs" then n.tab = Prop(parent, "page") or 1 end
    end
    project.nodes[id] = n
    local list = Node(pid) and Node(pid).children or project.roots
    list[#list + 1] = id
    -- sibling anchors inside a copied tree point at the old ids: keep them only if they map
    for _, cc in ipairs(c.children or {}) do Place(cc, id, false) end
    added[#added + 1] = n
    return n
  end
  local tops = {}
  for _, c in ipairs(trees) do tops[#tops + 1] = Place(c, parentId, true) end
  -- anchors to old ids go back to the parent (same look: the offsets stay relative)
  for _, n in ipairs(added) do
    if n.anchor.rel and not (Node(n.anchor.rel) and Node(n.anchor.rel).parent == n.parent) then n.anchor.rel = nil end
  end
  return tops
end

function Paste()
  if not (clipboard and #clipboard > 0) then return end
  local target = FirstSelected()
  local parentId = target and (IsContainer(target) and target.id or target.parent) or nil
  -- copy a frame, paste with it still picked: the copy goes beside it, not inside it
  if target and clipboard.from and clipboard.from[target.id] then parentId = target.parent end
  local tops
  Edit("paste", function() tops = PasteTrees(clipboard, parentId, Settings().gridSize or 16) end)
  selection, selOrder = {}, {}
  for _, n in ipairs(tops or {}) do selection[n.id] = true; selOrder[#selOrder + 1] = n.id end
  Changed("select")
end

function Duplicate()
  local saved = clipboard
  if CopySelected() > 0 then
    local list = clipboard
    local first = TopSelected()[1]
    local tops
    Edit("duplicate", function() tops = PasteTrees(list, first and first.parent, Settings().gridSize or 16) end)
    selection, selOrder = {}, {}
    for _, n in ipairs(tops or {}) do selection[n.id] = true; selOrder[#selOrder + 1] = n.id end
    Changed("select")
  end
  clipboard = saved
end

------------------------------------------------------------------------
-- Align and distribute (screen positions; offsets change by the same amount)
------------------------------------------------------------------------
local function Shift(n, dx, dy)
  if n.fill then return end
  n.anchor.x = Round((n.anchor.x or 0) + dx)
  n.anchor.y = Round((n.anchor.y or 0) + dy)
end

---how: left, hcenter, right, top, vcenter, bottom. One element: lines up in its parent.
function Align(how)
  local list = TopSelected()
  if #list == 0 then return end
  local rl, rr, rt, rb
  if #list == 1 then
    rl, rr, rt, rb = ContentRectOf(ParentOf(list[1]))
  else
    rl, rr, rt, rb = RectOf(list[1]) -- the first one picked stays put
  end
  if not rl then return end
  Edit("align " .. how, function()
    for i, n in ipairs(list) do
      if #list == 1 or i > 1 then
        local l, r, t, b = RectOf(n)
        if l then
          if how == "left" then Shift(n, rl - l, 0)
          elseif how == "right" then Shift(n, rr - r, 0)
          elseif how == "hcenter" then Shift(n, (rl + rr) / 2 - (l + r) / 2, 0)
          elseif how == "top" then Shift(n, 0, rt - t)
          elseif how == "bottom" then Shift(n, 0, rb - b)
          elseif how == "vcenter" then Shift(n, 0, (rt + rb) / 2 - (t + b) / 2) end
        end
      end
    end
  end)
end

---Even gaps between 3+ elements: "h" (left to right) or "v" (top to bottom)
function Distribute(dir)
  local list = TopSelected()
  if #list < 3 then return false end
  local items = {}
  for _, n in ipairs(list) do
    local l, r, t, b = RectOf(n)
    if l then items[#items + 1] = { n = n, l = l, r = r, t = t, b = b } end
  end
  if dir == "h" then table.sort(items, function(a, b) return a.l < b.l end)
  else table.sort(items, function(a, b) return a.t > b.t end) end
  local total, span = 0, 0
  for _, it in ipairs(items) do total = total + (dir == "h" and (it.r - it.l) or (it.t - it.b)) end
  if dir == "h" then span = items[#items].r - items[1].l else span = items[1].t - items[#items].b end
  local gap = (span - total) / (#items - 1)
  Edit("distribute", function()
    local pos = dir == "h" and items[1].l or items[1].t
    for _, it in ipairs(items) do
      if dir == "h" then Shift(it.n, pos - it.l, 0); pos = pos + (it.r - it.l) + gap
      else Shift(it.n, 0, pos - it.t); pos = pos - (it.t - it.b) - gap end
    end
  end)
  return true
end

---Same width / height as the first one picked: "w", "h" or "both"
function MatchSize(which)
  local list = TopSelected()
  if #list < 2 then return end
  local first = list[1]
  Edit("same size", function()
    for i = 2, #list do
      KeepSpot(list[i], function()
        if which ~= "h" then list[i].w = first.w end
        if which ~= "w" then list[i].h = first.h end
      end)
    end
  end)
end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Project.lua"] = VERSION
