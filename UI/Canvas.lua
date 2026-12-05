-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/Canvas.lua
-- The screen you design on. Your design is drawn with real frames (the stage); on top of each
-- element sits a handle frame of ours that takes the clicks: select, drag to move, the 8 grips
-- to resize, right-click for the menu. The design's own frames never get our scripts, so test
-- mode just hides the handles and your frames work for real.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

designing = false
local stage, gridFrame, guideFrame, handleLayer, dim
local widgets, pools, handles = {}, {}, {}
---The design frame drawn for an element (nil when it isn't built)
function WidgetOf(id) return widgets[id] end
local handlePool = {}
local gridLines = {}
HANDLE_STRATA = "FULLSCREEN"   -- above designs (they're usually MEDIUM to DIALOG)
TOOL_STRATA = "FULLSCREEN_DIALOG" -- our panels, above the handles

function WidgetOf(id) return widgets[id] end
function HandleOf(id) return handles[id] end
function Stage() return stage end
function Designing() return designing end

function CursorXY()
  local x, y = GetCursorPosition()
  local s = UIParent:GetEffectiveScale() or 1
  if not s or s <= 0 then s = 1 end
  return x / s, y / s
end

------------------------------------------------------------------------
-- Building the stage, grid and guides
------------------------------------------------------------------------
local function BuildStage()
  stage = CreateFrame("Frame", "FramesmithStage", UIParent)
  stage:SetAllPoints(UIParent)
  stage:SetFrameStrata("BACKGROUND")
  stage:Hide()

  dim = CreateFrame("Frame", "FramesmithDim", UIParent)
  dim:SetAllPoints(UIParent)
  dim:SetFrameStrata("BACKGROUND")
  dim:SetFrameLevel(0)
  dim.tex = dim:CreateTexture(nil, "BACKGROUND")
  dim.tex:SetAllPoints()
  dim.tex:SetColorTexture(0, 0, 0, 0.6)
  dim:Hide()

  gridFrame = CreateFrame("Frame", "FramesmithGrid", UIParent)
  gridFrame:SetAllPoints(UIParent)
  gridFrame:SetFrameStrata("BACKGROUND")
  gridFrame:SetFrameLevel(1)
  gridFrame:Hide()

  guideFrame = CreateFrame("Frame", "FramesmithGuides", UIParent)
  guideFrame:SetAllPoints(UIParent)
  guideFrame:SetFrameStrata(HANDLE_STRATA)
  guideFrame:SetFrameLevel(1)
  guideFrame.v = guideFrame:CreateTexture(nil, "OVERLAY")
  guideFrame.v:SetColorTexture(1, 0.4, 0.8, 0.45)
  guideFrame.v:SetWidth(1)
  guideFrame.v:SetPoint("TOP")
  guideFrame.v:SetPoint("BOTTOM")
  guideFrame.h = guideFrame:CreateTexture(nil, "OVERLAY")
  guideFrame.h:SetColorTexture(1, 0.4, 0.8, 0.45)
  guideFrame.h:SetHeight(1)
  guideFrame.h:SetPoint("LEFT")
  guideFrame.h:SetPoint("RIGHT")
  guideFrame:Hide()

  handleLayer = CreateFrame("Frame", "FramesmithHandles", UIParent)
  handleLayer:SetAllPoints(UIParent)
  handleLayer:SetFrameStrata(HANDLE_STRATA)
  handleLayer:Hide()
end

function RebuildGrid()
  if not gridFrame then return end
  for _, l in ipairs(gridLines) do l:Hide() end
  if not (designing and Settings().grid) or TestMode() then gridFrame:Hide() return end
  gridFrame:Show()
  local step = math.max(4, Settings().gridSize or 16)
  local w, h = ScreenSize()
  local i = 0
  local function Line(vertical, at, major)
    i = i + 1
    local l = gridLines[i]
    if not l then l = gridFrame:CreateTexture(nil, "BACKGROUND"); gridLines[i] = l end
    l:ClearAllPoints()
    l:SetColorTexture(1, 1, 1, major and 0.11 or 0.05)
    if vertical then
      l:SetSize(1, h)
      l:SetPoint("BOTTOMLEFT", gridFrame, "BOTTOMLEFT", at, 0)
    else
      l:SetSize(w, 1)
      l:SetPoint("BOTTOMLEFT", gridFrame, "BOTTOMLEFT", 0, at)
    end
    l:Show()
  end
  -- out from the middle of the screen, so the center lines are grid lines on any screen shape
  local cx, cy = w / 2, h / 2
  local kx, ky = math.floor(cx / step), math.floor(cy / step)
  for k = -kx, kx do Line(true, cx + k * step, k % 4 == 0) end
  for k = -ky, ky do Line(false, cy + k * step, k % 4 == 0) end
end

------------------------------------------------------------------------
-- The design's frames
------------------------------------------------------------------------
local function Acquire(typeKey)
  local pool = pools[typeKey]
  local f = pool and table.remove(pool)
  if not f then f = TYPES[typeKey].build(stage) end
  f.fsType = typeKey
  return f
end

local function Release(id)
  local f = widgets[id]
  if not f then return end
  widgets[id] = nil
  f.fsNode = nil
  f:Hide()
  f:ClearAllPoints()
  f:SetParent(stage)
  pools[f.fsType] = pools[f.fsType] or {}
  table.insert(pools[f.fsType], f)
end

-- mouse on a frame and its own parts (not on other elements inside it: they do their own)
function SetMouseDeep(f, on)
  if f.EnableMouse then f:EnableMouse(on) end
  if f.EnableMouseWheel and f:GetObjectType() == "ScrollFrame" then f:EnableMouseWheel(on) end
  for _, c in ipairs({ f:GetChildren() }) do
    if type(c) == "table" and not rawget(c, "fsNode") then SetMouseDeep(c, on) end
  end
  if not on and f.ClearFocus and f:GetObjectType() == "EditBox" then f:ClearFocus() end
end

local function ParentFrameFor(node)
  local parent = ParentOf(node)
  if not parent then return stage end
  local pf = widgets[parent.id]
  if not pf then return stage end
  local t = TYPES[parent.type]
  if t.content then return t.content(pf, node) or pf end
  return pf
end

local function EffectiveStrata(node)
  local n = node
  while n do
    if n.strata then return n.strata end
    n = ParentOf(n)
  end
  return "MEDIUM"
end

local function Place(f, node, parentFrame)
  f:ClearAllPoints()
  if node.fill then
    local i = node.inset or 0
    f:SetPoint("TOPLEFT", parentFrame, "TOPLEFT", i, -(node.insetTop or i))
    f:SetPoint("BOTTOMRIGHT", parentFrame, "BOTTOMRIGHT", -i, i)
  elseif node.fillX or node.fillY then
    if node.fillX then f:SetHeight(math.max(1, node.h or 1)) else f:SetWidth(math.max(1, node.w or 1)) end
    for _, sp in ipairs(StretchPoints(node)) do f:SetPoint(sp[1], parentFrame, sp[2], sp[3], sp[4]) end
  else
    f:SetSize(math.max(1, node.w or 1), math.max(1, node.h or 1))
    local a = node.anchor
    local rel = a.rel and widgets[a.rel] or parentFrame
    f:SetPoint(a.point or "CENTER", rel, a.relPoint or a.point or "CENTER", a.x or 0, a.y or 0)
  end
end

---Draw the design (frames made, reused or put away to match it)
function SyncWidgets()
  if not stage then return end
  local live = {}
  local test = TestMode()
  Walk(function(node)
    live[node.id] = true
    local f = widgets[node.id]
    if f and f.fsType ~= node.type then Release(node.id); f = nil end
    if not f then f = Acquire(node.type); widgets[node.id] = f end
    f.fsNode = node
    local parentFrame = ParentFrameFor(node)
    if f:GetParent() ~= parentFrame then f:SetParent(parentFrame) end
    local parent = ParentOf(node)
    local strata = EffectiveStrata(node)
    if f.SetFrameStrata then f:SetFrameStrata(strata) end
    local siblingIndex = IndexIn(SiblingsOf(node), node.id) or 1
    -- counted from the frame it really sits in (a window's content, a tab page, a scroll list's
    -- inside), not the element: else it can share a level with that inner frame, which takes its
    -- clicks in test mode (sliders and checkboxes that wouldn't move)
    local base = (parentFrame and parentFrame ~= Stage() and parentFrame.GetFrameLevel and parentFrame:GetFrameLevel())
      or (parent and widgets[parent.id] and (widgets[parent.id]:GetFrameLevel() or 1)) or 5
    if f.SetFrameLevel then f:SetFrameLevel(node.level or math.min(base + siblingIndex, 9000)) end
    Place(f, node, parentFrame)
    Safely("draw " .. node.type, TYPES[node.type].apply, f, node)
    -- hidden elements show faintly while designing (so you can still find them)
    if node.hidden and test then f:Hide()
    else
      f:Show()
      f:SetAlpha((node.alpha or 1) * ((node.hidden and not test) and 0.35 or 1))
    end
    SetMouseDeep(f, test)
  end)
  for id in pairs(widgets) do if not live[id] then Release(id) end end
end

------------------------------------------------------------------------
-- Handles: one per element, taking the clicks while designing
------------------------------------------------------------------------
local GRIPS = { "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }
local drag -- { kind = "move"|"size", grip, start = {x, y}, nodes = {...}, moved }

local function EdgeTex(h, p1, p2, w, hh)
  local t = h:CreateTexture(nil, "OVERLAY")
  t:SetPoint(p1)
  t:SetPoint(p2)
  if w then t:SetWidth(w) else t:SetHeight(hh) end
  return t
end

local function HandleColor(h, r, g, b, a)
  for _, e in ipairs(h.edges) do e:SetColorTexture(r, g, b, a) end
end

local function StartDrag(kind, node, grip)
  local x, y = CursorXY()
  drag = { kind = kind, grip = grip, sx = x, sy = y, node = node, moved = false, nodes = {} }
  local list = kind == "move" and TopSelected() or { node }
  for _, n in ipairs(list) do
    local l, r, t, b = RectOf(n)
    drag.nodes[#drag.nodes + 1] = { n = n, x = n.anchor.x or 0, y = n.anchor.y or 0, l = l, r = r, t = t, b = b, w = n.w, h = n.h }
  end
  handleLayer:SetScript("OnUpdate", function() Safely("drag", DragUpdate) end)
end

function DragUpdate()
  if not drag then return end
  local x, y = CursorXY()
  local dx, dy = x - drag.sx, y - drag.sy
  if not drag.moved then
    if math.abs(dx) < 3 and math.abs(dy) < 3 then return end
    drag.moved = true
    Mark(drag.kind == "move" and ("move " .. ((drag.nodes[1] and drag.nodes[1].n.name) or "")) or ("resize " .. ((drag.nodes[1] and drag.nodes[1].n.name) or "")))
  end
  if drag.kind == "move" then
    local first = drag.nodes[1]
    if not first or first.n.fill then return end
    -- the first one's top-left snaps to the grid lines on screen; the others move the same
    local cx, cy = dx, dy
    if Settings().snap and first.l then
      cx, cy = SnapX(first.l + dx) - first.l, SnapY(first.t + dy) - first.t
      -- near the middle of its frame: exactly centered
      if first.r and first.b then
        local w, h = first.r - first.l, first.t - first.b
        local nl, nt = SnapCenter(first.n, first.l + dx, first.t + dy, w, h)
        if nl then cx = nl - first.l end
        if nt then cy = nt - first.t end
      end
    end
    for _, s in ipairs(drag.nodes) do
      if not s.n.fill then
        s.n.anchor.x = Round(s.x + cx)
        s.n.anchor.y = Round(s.y + cy)
      end
    end
  else
    local s = drag.nodes[1]
    if not s or not s.l then return end
    local grip = drag.grip
    local l, r, t, b = s.l, s.r, s.t, s.b
    -- edges snap to the grid lines on screen
    local SX, SY = SnapX, SnapY
    if grip:find("LEFT") then l = math.min(SX(s.l + dx), r - 4) end
    if grip:find("RIGHT") then r = math.max(SX(s.r + dx), l + 4) end
    if grip:find("TOP") then t = math.max(SY(s.t + dy), b + 4) end
    if grip:find("BOTTOM") then b = math.min(SY(s.b + dy), t - 4) end
    -- put the anchor back to where it started, then size and place from the new rect
    s.n.anchor.x, s.n.anchor.y = s.x, s.y
    s.n.w, s.n.h = s.w, s.h
    s.n.w = Round(r - l)
    s.n.h = Round(t - b)
    PlaceAt(s.n, l, t)
  end
  Changed("drag")
  if ShowAlignGuides then Safely("align guides", ShowAlignGuides, drag.nodes) end
end

local function DropTarget(x, y, moving)
  -- the deepest container under the cursor that isn't being moved (or inside one that is)
  local best, bestDepth
  Walk(function(n, depth)
    if not IsContainer(n) then return end
    for _, s in ipairs(moving) do if IsInside(n, s.n) then return end end
    local l, r, t, b = RectOf(n)
    if l and x >= l and x <= r and y <= t and y >= b and (not bestDepth or depth >= bestDepth) then
      best, bestDepth = n, depth
    end
  end)
  return best
end

function EndDrag()
  if not drag then return end
  handleLayer:SetScript("OnUpdate", nil)
  if HideAlignGuides then HideAlignGuides() end
  local d = drag
  drag = nil
  if not d.moved then return end
  if d.kind == "move" and Settings().dropInto and not IsAltKeyDown() then
    local x, y = CursorXY()
    local target = DropTarget(x, y, d.nodes)
    local targetId = target and target.id or nil
    local moved = 0
    for _, s in ipairs(d.nodes) do
      if s.n.parent ~= targetId then
        if MoveNode(s.n, targetId) then moved = moved + 1 end
      end
    end
    if moved > 0 then
      Print(moved == 1 and ("Moved into " .. (target and target.name or "the screen") .. ".")
        or (moved .. " moved into " .. (target and target.name or "the screen") .. "."))
    end
  end
  Changed("move")
end

local function HandleMouseDown(h, mouse)
  local node = h.fsNode
  if not node then return end
  HideMenu()
  if mouse == "RightButton" then
    if not IsSelected(node.id) then Select(node.id) end
    ShowElementMenu(node)
    return
  end
  if mouse ~= "LeftButton" then return end
  if IsControlKeyDown() or IsShiftKeyDown() then
    Select(node.id, true)
    return
  end
  if not IsSelected(node.id) then Select(node.id) end
  StartDrag("move", node)
end

local function MakeHandle()
  local h = CreateFrame("Button", nil, handleLayer)
  h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  h.edges = {
    EdgeTex(h, "TOPLEFT", "TOPRIGHT", nil, 1), EdgeTex(h, "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1),
    EdgeTex(h, "TOPLEFT", "BOTTOMLEFT", 1), EdgeTex(h, "TOPRIGHT", "BOTTOMRIGHT", 1),
  }
  h.fill = h:CreateTexture(nil, "BACKGROUND")
  h.fill:SetAllPoints()
  h.tag = h:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  h.tag:SetPoint("BOTTOMLEFT", h, "TOPLEFT", 0, 2)
  h.tag:SetJustifyH("LEFT")
  h.tagBg = h:CreateTexture(nil, "ARTWORK")
  h.tagBg:SetColorTexture(0, 0, 0, 0.75)
  h.tagBg:SetPoint("TOPLEFT", h.tag, "TOPLEFT", -2, 1)
  h.tagBg:SetPoint("BOTTOMRIGHT", h.tag, "BOTTOMRIGHT", 2, -1)
  h.grips = {}
  for _, g in ipairs(GRIPS) do
    local grip = CreateFrame("Button", nil, h)
    grip:SetSize(8, 8)
    grip:SetPoint("CENTER", h, g, 0, 0)
    grip.tex = grip:CreateTexture(nil, "OVERLAY")
    grip.tex:SetAllPoints()
    grip.tex:SetColorTexture(1, 0.82, 0, 1)
    grip.point = g
    grip:SetScript("OnMouseDown", function(self, mouse)
      if mouse == "LeftButton" and h.fsNode then Safely("resize", StartDrag, "size", h.fsNode, self.point) end
    end)
    grip:SetScript("OnMouseUp", function() Safely("resize", EndDrag) end)
    h.grips[g] = grip
  end
  h:SetScript("OnMouseDown", function(self, mouse) Safely("handle", HandleMouseDown, self, mouse) end)
  h:SetScript("OnMouseUp", function() Safely("drag", EndDrag) end)
  h:SetScript("OnEnter", function(self)
    self.hover = true
    RefreshHandle(self)
    if self.fsNode and not drag then
      GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
      GameTooltip:AddLine(self.fsNode.name .. " |cff999999(" .. TYPES[self.fsNode.type].label .. ")|r")
      GameTooltip:AddLine("Drag: move. Grips: resize. Right-click: menu.", 1, 1, 1, true)
      if not IsSimple() then GameTooltip:AddLine("Ctrl-click: pick more. Alt while dropping: don't put it inside.", 0.6, 0.6, 0.6, true) end
      GameTooltip:Show()
    end
  end)
  h:SetScript("OnLeave", function(self) self.hover = nil; RefreshHandle(self); GameTooltip_Hide() end)
  return h
end

function RefreshHandle(h)
  local node = h.fsNode
  if not node then return end
  local sel = IsSelected(node.id)
  local first = sel and FirstSelected() == node
  if sel then HandleColor(h, 0.2, 0.9, 1, 1)
  elseif h.hover then HandleColor(h, 1, 1, 1, 0.6)
  else HandleColor(h, 1, 1, 1, Settings().outlines == false and 0 or 0.12) end
  h.fill:SetColorTexture(0.2, 0.9, 1, sel and 0.08 or 0)
  h.tag:SetShown(sel)
  h.tagBg:SetShown(sel)
  if sel then h.tag:SetText(node.name .. "  " .. Round(node.w or 0) .. "x" .. Round(node.h or 0)) end
  local showGrips = first and #selOrder == 1 and not node.fill
  for _, g in pairs(h.grips) do g:SetShown(showGrips and true or false) end
end

function SyncHandles()
  if not handleLayer then return end
  local live = {}
  local base = 10
  Walk(function(node, depth)
    live[node.id] = true
    local h = handles[node.id]
    if not h then h = table.remove(handlePool) or MakeHandle(); handles[node.id] = h end
    h.fsNode = node
    h:ClearAllPoints()
    local f = widgets[node.id]
    if f then h:SetAllPoints(f) end
    -- deeper elements sit on top, so a click lands on the innermost one
    h:SetFrameLevel(base + depth * 12 + (IndexIn(SiblingsOf(node), node.id) or 1))
    -- elements on a tab page that isn't showing can't be clicked
    local hiddenTab = false
    local p = ParentOf(node)
    local n = node
    while p do
      if p.type == "Tabs" and (n.tab or 1) ~= (Prop(p, "page") or 1) then hiddenTab = true end
      n, p = p, ParentOf(p)
    end
    h:SetShown(not hiddenTab)
    RefreshHandle(h)
  end)
  for id, h in pairs(handles) do
    if not live[id] then h:Hide(); h.fsNode = nil; handles[id] = nil; handlePool[#handlePool + 1] = h end
  end
end

------------------------------------------------------------------------
-- Right-click menu on an element
------------------------------------------------------------------------
function ShowElementMenu(node)
  local items = {
    { title = true, text = node.name .. " (" .. TYPES[node.type].label .. ")" },
    { text = "Duplicate", func = Duplicate, tip = "Ctrl+D" },
    { text = "Copy", func = CopySelected, tip = "Ctrl+C" },
    { text = "Paste", func = Paste, disabled = not clipboard, tip = "Ctrl+V: into the picked frame (or beside the picked element)." },
    { text = "Bring forward", func = function() Edit("forward", ReorderNode, node, 1) end, tip = "Drawn after the next element (on top of it)." },
    { text = "Send backward", func = function() Edit("backward", ReorderNode, node, -1) end },
  }
  if node.parent then
    items[#items + 1] = { text = "Take out of " .. (ParentOf(node).name or "frame"), func = function()
      local grand = ParentOf(ParentOf(node))
      Edit("take out", MoveNode, node, grand and grand.id or nil)
    end, tip = "Puts it in the frame around its frame (or on the screen), same spot." }
  end
  items[#items + 1] = { text = node.fill and "Stop filling the parent" or "Fill the parent", func = function()
    Edit("fill", function() KeepSpot(node, function() node.fill = not node.fill or nil end) end)
  end, tip = "Stretches it over the frame it's in (or the whole screen)." }
  items[#items + 1] = { text = node.hidden and "Show it" or "Start hidden", func = function()
    Edit("hidden", function() node.hidden = not node.hidden or nil end)
  end, tip = "Hidden elements start hidden in the exported code. Here they show faintly." }
  if not IsSimple() then
    items[#items + 1] = { title = true, text = "Layer" }
    for _, s in ipairs({ "LOW", "MEDIUM", "HIGH", "DIALOG" }) do
      items[#items + 1] = { text = s, checked = (node.strata or "") == s, func = function() Edit("strata", function() node.strata = s end) end }
    end
  end
  items[#items + 1] = { text = "|cffff5555Delete|r", func = DeleteSelected, tip = "Delete key. Undo with Ctrl+Z." }
  ShowMenu(nil, items)
end

------------------------------------------------------------------------
-- Keyboard shortcuts while designing
------------------------------------------------------------------------
local keys
-- Shortcuts only while the mouse is over your design or one of our panels: anywhere else the
-- keys are the game's (arrows turn you, Backspace and Delete don't touch the design)
function MouseOverDesign()
  for _, h in pairs(handles) do
    if h:IsShown() and h:IsMouseOver() then return true end
  end
  for _, f in pairs(panels) do
    if f:IsShown() and f:IsMouseOver() then return true end
  end
  return false
end

local function KeyDown(self, key)
  local function Pass() if not InCombatLockdown() then self:SetPropagateKeyboardInput(true) end end
  local function Eat() if not InCombatLockdown() then self:SetPropagateKeyboardInput(false) end end
  if InCombatLockdown() or not Settings().keys or TestMode() or (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()) then return Pass() end
  -- over the Logic window: Delete removes its picked box, Ctrl+Z / Ctrl+Y still work; nothing else
  local lw = LogicFrame and LogicFrame()
  if lw and lw:IsShown() and lw:IsMouseOver() then
    if (key == "DELETE" or key == "BACKSPACE") and LogicPickedBox and LogicPickedBox() then
      LogicDeleteBox(LogicPickedBox())
      return Eat()
    end
    local ctrl = IsControlKeyDown()
    if ctrl and key == "Z" then if IsShiftKeyDown() then Redo() else Undo() end return Eat() end
    if ctrl and key == "Y" then Redo() return Eat() end
    return Pass()
  end
  if not MouseOverDesign() then return Pass() end
  local ctrl, shift = IsControlKeyDown(), IsShiftKeyDown()
  local step = shift and (Settings().gridSize or 16) or 1
  local handled = true
  if key == "LEFT" then NudgeSelected(-step, 0)
  elseif key == "RIGHT" then NudgeSelected(step, 0)
  elseif key == "UP" then NudgeSelected(0, step)
  elseif key == "DOWN" then NudgeSelected(0, -step)
  elseif key == "DELETE" or key == "BACKSPACE" then if #selOrder > 0 then DeleteSelected() else handled = false end
  elseif ctrl and key == "Z" then if shift then Redo() else Undo() end
  elseif ctrl and key == "Y" then Redo()
  elseif ctrl and key == "C" then CopySelected()
  elseif ctrl and key == "V" then Paste()
  elseif ctrl and key == "D" then Duplicate()
  elseif ctrl and key == "A" then SelectAll()
  elseif key == "ESCAPE" and #selOrder > 0 then Select(nil)
  else handled = false end
  if handled then Eat() else Pass() end
end

local function BuildKeys()
  keys = CreateFrame("Frame", "FramesmithKeys", UIParent)
  keys:EnableKeyboard(true)
  if not InCombatLockdown() then keys:SetPropagateKeyboardInput(true) end
  keys:SetScript("OnKeyDown", function(self, key) Safely("key " .. tostring(key), KeyDown, self, key) end)
  keys:Hide()
end

------------------------------------------------------------------------
-- Start / stop designing
------------------------------------------------------------------------
function RefreshCanvas(what)
  if not designing then return end
  if what == "drag" then
    -- only positions changed: move the frames, keep everything else
    SyncWidgets()
    for _, h in pairs(handles) do RefreshHandle(h) end
    return
  end
  SyncWidgets()
  SyncHandles()
  local test = TestMode()
  handleLayer:SetShown(not test)
  guideFrame:SetShown(Settings().guides and not test)
  dim:SetShown(Settings().dim and true or false)
end
OnChanged(RefreshCanvas)

function StartDesigning()
  if InCombatLockdown() then Print("After combat (the game locks frames in combat).") return end
  if not stage then BuildStage(); BuildKeys() end
  EnsureProject()
  designing = true
  stage:Show()
  handleLayer:Show()
  if keys then keys:Show() end
  RebuildGrid()
  ShowTools()
  Changed("design")
end

function StopDesigning()
  if not designing then return end
  if TestMode() then ExitTestMode() end
  if CleanView and CleanView() then ExitCleanView() end
  designing = false
  drag = nil
  if handleLayer then handleLayer:SetScript("OnUpdate", nil); handleLayer:Hide() end
  if stage then stage:Hide() end
  if gridFrame then gridFrame:Hide() end
  if guideFrame then guideFrame:Hide() end
  if dim then dim:Hide() end
  if keys then keys:Hide() end
  HideMenu()
  HideTools()
end

function ToggleDesigning()
  if designing then StopDesigning() else StartDesigning() end
end

-- combat: the keyboard frame can't change while it's locked, so it steps aside
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event)
  if not keys then return end
  if event == "PLAYER_REGEN_DISABLED" then keys:Hide()
  elseif designing then keys:Show() end
end)

ns.stamps = ns.stamps or {}
ns.stamps["UI/Canvas.lua"] = VERSION
