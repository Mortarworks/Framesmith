-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: Core/Export.lua
-- Turns a design into Lua: a .lua file to paste into your addon, or a whole starter addon (.toc +
-- .lua). The design itself goes at the bottom as plain table text, so Import can read it back.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

DESIGN_TAG = "Framesmith design"

---The code without the design block at its bottom (just the Lua, for the code window)
function StripDesign(text)
  text = text or ""
  local at = text:find("%-%-%[=*%[ " .. DESIGN_TAG)
  if not at then return text end
  return (text:sub(1, at - 1):gsub("%s+$", "")) .. "\n"
end
local MAX_LOCALS = 150 -- Lua allows 200 locals in one function; bigger designs keep them in a table

local Ctx = {}
Ctx.__index = Ctx

local function NewCtx(p, opts)
  local ctx = setmetatable({ lines = {}, after = {}, depth = 0, vars = {}, used = {}, helpers = {}, content = {},
    made = {}, p = p, opts = opts or {} }, Ctx)
  local count = CountKeys(p.nodes)
  ctx.tableMode = count > MAX_LOCALS
  return ctx
end

function Ctx:Line(s)
  if self.tableMode then s = s:gsub("^local (ui%.)", "%1") end
  self.lines[#self.lines + 1] = ("  "):rep(self.depth) .. s
end
function Ctx:Blank() if self.lines[#self.lines] ~= "" then self.lines[#self.lines + 1] = "" end end
function Ctx:Comment(s) if self.opts.comments ~= false then self:Line("-- " .. s) end end
function Ctx:After(fn) self.after[#self.after + 1] = fn end
function Ctx:NeedHelper(key) self.helpers[key] = true end
function Ctx:SetContent(node, fn) self.content[node.id] = fn end

local RESERVED = { ui = true, UIParent = true, ADDON = true, ns = true, MakeDropdown = true, MakeTabs = true }
function Ctx:VarOf(node)
  local v = self.vars[node.id]
  if v then return v end
  local base = VarName(node.name, "element")
  local name, i = base, 2
  while self.used[name] or RESERVED[name] or _G[name] ~= nil and type(_G[name]) == "function" do name = base .. i; i = i + 1 end
  self.used[name] = true
  v = self.tableMode and ("ui." .. name) or name
  self.vars[node.id] = v
  return v
end

-- the global name a frame gets: its own (Advanced: Global name), or one made up when needed (Escape)
function Ctx:GlobalName(node, needed)
  local g = node.global
  if (not g or g == "") and needed then g = TitleName(self.p.name, "My") .. TitleName(node.name, "Frame") end
  if not g or g == "" then return "nil" end
  return Quote(g)
end

function Ctx:WindowVar(node)
  local w = WindowOf(node)
  return w and self:VarOf(w)
end

-- what a child is created on: its parent's content (scroll list inside, tab page) or the parent
function Ctx:ParentExpr(node)
  local parent = ParentOf(node)
  if not parent then return "UIParent" end
  local fn = self.content[parent.id]
  if fn then return fn(node) end
  return self:VarOf(parent)
end

local function N(v) return tostring(Round(v)) end

function Ctx:Points(node, v)
  local parent = self:ParentExpr(node)
  if node.fill then
    local i = Round(node.inset or 0)
    local top = Round(node.insetTop or i)
    if i == 0 and top == 0 then self:Line(v .. ":SetAllPoints(" .. parent .. ")")
    else
      self:Line(("%s:SetPoint(\"TOPLEFT\", %s, \"TOPLEFT\", %d, %d)"):format(v, parent, i, -top))
      self:Line(("%s:SetPoint(\"BOTTOMRIGHT\", %s, \"BOTTOMRIGHT\", %d, %d)"):format(v, parent, -i, i))
    end
    return
  end
  if node.fillX or node.fillY then
    -- stretched across / up and down its frame: two points
    for _, sp in ipairs(StretchPoints(node)) do
      self:Line(("%s:SetPoint(%s, %s, %s, %s, %s)"):format(v, Quote(sp[1]), parent, Quote(sp[2]), N(sp[3]), N(sp[4])))
    end
    return
  end
  local a = node.anchor
  local rel = a.rel and Node(a.rel)
  local line = function()
    local relExpr = rel and self:VarOf(rel) or parent
    return ("%s:SetPoint(%s, %s, %s, %s, %s)"):format(v, Quote(a.point or "CENTER"), relExpr,
      Quote(a.relPoint or a.point or "CENTER"), N(a.x or 0), N(a.y or 0))
  end
  if rel and not self.made[rel.id] then self:After(line) else self:Line(line()) end
end

function Ctx:Emit(node)
  local t = TYPES[node.type]
  local v = self:VarOf(node)
  local parent = self:ParentExpr(node)
  if self.opts.comments ~= false then self:Comment(t.label .. ": " .. (node.name or "")) end
  t.emit(self, node, v, parent)
  self.made[node.id] = true
  if node.fillX then self:Line(("%s:SetHeight(%s)"):format(v, N(node.h or 0)))
  elseif node.fillY then self:Line(("%s:SetWidth(%s)"):format(v, N(node.w or 0)))
  elseif not node.fill then self:Line(("%s:SetSize(%s, %s)"):format(v, N(node.w or 0), N(node.h or 0))) end
  self:Points(node, v)
  if not t.region then
    if node.strata or not node.parent then self:Line(v .. ":SetFrameStrata(" .. Quote(node.strata or "MEDIUM") .. ")") end
    if node.level then self:Line(v .. ":SetFrameLevel(" .. N(node.level) .. ")") end
  end
  if node.alpha and node.alpha < 1 then self:Line(v .. ":SetAlpha(" .. (Round(node.alpha * 100) / 100) .. ")") end
  if node.hidden then self:Line(v .. ":Hide()") end
  local p = ParentOf(node)
  if p and not self.tableMode then self:Line(self:VarOf(p) .. "." .. VarName(node.name, "element") .. " = " .. v) end
  for _, cid in ipairs(node.children) do
    local c = Node(cid)
    if c then self:Blank(); self:Emit(c) end
  end
end

function Ctx:FlushAfter()
  if #self.after == 0 then return end
  self:Blank()
  self:Comment("Hooked up once everything exists")
  for _, fn in ipairs(self.after) do self:Line(fn()) end
  self.after = {}
end

-- The longest run of = in "]=*]" inside text, so the design's long comment never ends early
local function LongLevel(text)
  local most = -1
  for eq in text:gmatch("%](=*)%]") do if #eq > most then most = #eq end end
  for eq in text:gmatch("%](=*)$") do if #eq > most then most = #eq end end
  return math.max(1, most + 1)
end

function DesignTable(p)
  return { format = "Framesmith", version = 1, name = p.name, nextId = p.nextId, roots = CopyDeep(p.roots), nodes = CopyDeep(p.nodes),
    toc = p.toc and CopyDeep(p.toc) or nil, graph = p.graph and CopyDeep(p.graph) or nil,
    files = p.files and CopyDeep(p.files) or nil }
end

-- One compact line by default (it's only there for Import); the Readable design block setting
-- spreads it over indented lines
function DesignText(p)
  local pretty = Settings and Settings().exportDesignPretty
  return Serialize(DesignTable(p), pretty and "  " or nil)
end

---The design on its own, as a Lua file (an exported addon keeps it as Design.lua in its root;
---the toc doesn't load it, Import reads it back)
function DesignFile(p)
  return table.concat({
    "-- " .. p.name .. ": the Framesmith design of this addon.",
    "-- The game doesn't load this file (it isn't in the .toc). Framesmith's Import reads it back,",
    "-- so you can keep working on the design. Made with Framesmith " .. VERSION .. ".",
    "return " .. DesignText(p),
    "",
  }, "\n")
end

function DesignBlock(p)
  local body = DesignText(p)
  local eq = ("="):rep(LongLevel(body))
  return "--[" .. eq .. "[ " .. DESIGN_TAG .. " (Framesmith's Import reads this back; delete it if you like)\n" .. body .. "\n]" .. eq .. "]"
end

---The design as Lua code. opts: { style = "function"|"plain", comments = bool, design = bool, fnName }
-- After the elements: deferred lines, hidden windows, translations, live text, the logic's hooks
-- and slash commands (one-file and split exports both use this)
local function EmitTail(body, p, roots, opts)
  body:FlushAfter()
  -- an addon starts with its windows closed (the slash command / minimap button opens them),
  -- before the logic's On Load boxes run
  if opts.hideRoots then
    body:Blank()
    for _, n in ipairs(roots) do body:Line(body:VarOf(n) .. ":Hide() -- shown by the slash command") end
  end
  -- the logic window's boxes and cables, as hooks on the elements
  if TranslationLines then
    local tr = TranslationLines(body, p)
    if #tr > 0 then body:Blank(); for _, l in ipairs(tr) do body:Line(l) end end
  end
  local live = LiveLines(body, p) -- (first: it may use variables / saved data the logic sets up)
  local logic, slashes = LogicLines(body, p)
  if #live > 0 then
    for _, l in ipairs(live) do logic[#logic + 1] = l end
  end
  if #logic > 0 or #slashes > 0 then body:Blank() end
  for _, l in ipairs(logic) do body:Line(l) end
  for _, sc in ipairs(slashes) do
    local key = ("FS_" .. TitleName(p.name, "Design") .. "_" .. (sc.command:gsub("[^%w]", ""))):upper()
    local cmd = sc.command:sub(1, 1) == "/" and sc.command or ("/" .. sc.command)
    body:Line("-- Logic: slash command " .. cmd)
    body:Line("SLASH_" .. key .. "1 = " .. Quote(cmd:lower()))
    body:Line("SlashCmdList[" .. Quote(key) .. "] = function(msg)")
    for _, b in ipairs(sc.body) do body:Line(b) end
    body:Line("end")
  end
end

local function HelperLines(helpers)
  local out = {}
  for _, key in ipairs({ "Dropdown", "Tabs", "ListPick", "Compare", "MoveItems" }) do
    if helpers[key] then
      for line in EXPORT_HELPERS[key]:gmatch("([^\n]*)\n") do out[#out + 1] = line end
      out[#out + 1] = ""
    end
  end
  return out
end

function ExportLua(p, opts)
  p = p or project
  opts = opts or {}
  if opts.style == nil then opts.style = Settings().exportStyle end
  if opts.comments == nil then opts.comments = Settings().exportComments end
  if opts.design == nil then opts.design = Settings().exportDesign end
  local ctx = NewCtx(p, opts)
  local fnName = opts.fnName or ("Create" .. TitleName(p.name, "Design"))

  -- the elements first (so we know which helpers they need)
  local body = NewCtx(p, opts)
  body.depth = opts.style == "function" and 1 or 0
  if body.tableMode then body:Line("local ui = {}") end
  local roots = {}
  for _, id in ipairs(p.roots) do if p.nodes[id] then roots[#roots + 1] = p.nodes[id] end end
  local saved = project
  project = p -- Node() / ParentOf() read the project being exported
  local ok, err = pcall(function()
    for i, n in ipairs(roots) do
      if i > 1 then body:Blank() end
      body:Emit(n)
    end
    EmitTail(body, p, roots, opts)
  end)
  project = saved
  if not ok then error(err, 0) end

  if opts.comments ~= false then
    ctx:Line("-- " .. p.name)
    ctx:Line("-- Made with Framesmith " .. VERSION .. " (" .. date("%Y-%m-%d") .. ").")
    if opts.style == "function" then
      ctx:Line("-- " .. fnName .. "() makes it and gives back a table with the top-level parts.")
    end
    ctx:Blank()
  end
  for _, l in ipairs(HelperLines(body.helpers)) do ctx.lines[#ctx.lines + 1] = l end
  if opts.style == "function" then
    ctx:Line("local function " .. fnName .. "()")
    if not body.tableMode then ctx:Line("  local ui = {}") end
    for _, l in ipairs(body.lines) do ctx.lines[#ctx.lines + 1] = l end
    if not body.tableMode then
      for _, n in ipairs(roots) do ctx:Line("  ui." .. VarName(n.name, "element") .. " = " .. body:VarOf(n)) end
    end
    ctx:Line("  return ui")
    ctx:Line("end")
    if not opts.noCall then
      ctx:Blank()
      -- (just the call: an unused "local ui" made the lint note it. Keep what it gives back,
      -- local ui = Create...(), when you need the parts later)
      ctx:Line("-- Make it now. To use its parts later, keep what it gives back: local ui = " .. fnName .. "()")
      ctx:Line(fnName .. "()")
    end
  else
    for _, l in ipairs(body.lines) do ctx.lines[#ctx.lines + 1] = l end
  end
  if opts.design ~= false then
    ctx:Blank()
    ctx.lines[#ctx.lines + 1] = DesignBlock(p)
  end
  return table.concat(ctx.lines, "\n") .. "\n"
end

------------------------------------------------------------------------
-- Split into files: where each piece goes (the .toc window's Files section edits it)
--   p.files = { main = "Core\\Init.lua", logic = "Core\\Logic.lua", roots = { [rootId] = "UI\\Main.lua" } }
-- Startup (slash command, minimap button, saved data, making everything) is "main"; every
-- top-level window gets its own file; the logic's hooks are "logic". Pieces with the same path
-- share a file. The files share the addon's own table (ns): ns.el holds every element.
------------------------------------------------------------------------
local function Roots(p)
  local roots = {}
  for _, id in ipairs(p.roots or {}) do if p.nodes[id] then roots[#roots + 1] = p.nodes[id] end end
  return roots
end

---A file path the game accepts: folders and a name of letters, digits and _, ending in .lua
function CleanFilePath(s, fallback)
  s = tostring(s or ""):gsub("/", "\\"):gsub("%s", ""):gsub("^\\+", ""):gsub("\\\\+", "\\")
  if s == "" then return fallback end
  if not s:lower():match("%.lua$") then s = s .. ".lua" end
  for seg in (s:sub(1, -5) .. "\\"):gmatch("([^\\]*)\\") do
    if not seg:match("^[%a_][%w_]*$") or #seg > 60 then return fallback end
  end
  return s
end

function DefaultFilePath(p, kind, node)
  if kind == "main" then return "Core\\Init.lua" end
  if kind == "logic" then return "Core\\Logic.lua" end
  return "UI\\" .. TitleName(node and node.name or "Window", "Window") .. ".lua"
end

---Where a piece goes (kind "main", "logic" or "root" with its node)
function FilePathOf(p, kind, node)
  local f = p.files or {}
  local set
  if kind == "root" then set = f.roots and node and f.roots[node.id] else set = f[kind] end
  return CleanFilePath(set, DefaultFilePath(p, kind, node))
end

function SetFilePath(p, kind, node, path)
  p.files = p.files or {}
  local clean = CleanFilePath(path, nil)
  if kind == "root" then
    p.files.roots = p.files.roots or {}
    p.files.roots[node.id] = clean
  else
    p.files[kind] = clean
  end
  return clean
end

function ResetFileLayout(p)
  local split = p.files and p.files.split
  p.files = split and { split = true } or nil
end

function IsSplit(p) return p and p.files and p.files.split and true or false end
function SetSplit(p, on)
  p.files = p.files or {}
  p.files.split = on and true or nil
end

---The files in load order: the windows' files, the logic, then startup (each path once)
function SplitFileOrder(p)
  local order, seen = {}, {}
  local function Add(path) if not seen[path] then seen[path] = true; order[#order + 1] = path end end
  for _, n in ipairs(Roots(p)) do Add(FilePathOf(p, "root", n)) end
  Add(FilePathOf(p, "logic"))
  Add(FilePathOf(p, "main"))
  return order
end

-- the elements' code per top-level window, and the rest (logic and so on), from one shared context
local function SplitCode(p, opts)
  local body = NewCtx(p, opts)
  body.depth = 1
  local roots = Roots(p)
  local parts, tail = {}, {}
  local saved = project
  project = p
  local ok, err = pcall(function()
    for _, n in ipairs(roots) do
      local s = #body.lines + 1
      body:Emit(n)
      local lines = {}
      for k = s, #body.lines do lines[#lines + 1] = body.lines[k] end
      parts[#parts + 1] = { node = n, lines = lines }
    end
    local s = #body.lines + 1
    EmitTail(body, p, roots, opts)
    for k = s, #body.lines do tail[#tail + 1] = body.lines[k] end
  end)
  project = saved
  if not ok then error(err, 0) end
  return body, parts, tail, roots
end

local function SubtreeVars(body, p, node, out)
  local v = body.vars[node.id]
  if v then out[#out + 1] = v end
  for _, id in ipairs(node.children or {}) do
    local c = p.nodes[id]
    if c then SubtreeVars(body, p, c, out) end
  end
  return out
end

---Every split file's text (except startup, which ExportAddon writes): { [path] = { lines } },
---plus the Create function names per top-level window
local function SplitBodies(p, opts)
  local body, parts, tail, roots = SplitCode(p, opts)
  local files, order, creates = {}, {}, {}
  local helpers = HelperLines(body.helpers)
  local function File(path)
    if files[path] then return files[path] end
    local t = { "local ADDON, ns = ...", "ns.el = ns.el or {}", "" }
    for _, l in ipairs(helpers) do t[#t + 1] = l end
    if body.tableMode then t[#t + 1] = "local ui = ns.el"; t[#t + 1] = "" end
    files[path] = t
    order[#order + 1] = path
    return t
  end
  local usedNames = {}
  for _, part in ipairs(parts) do
    local n = part.node
    local fn = "Create" .. TitleName(n.name, "Window")
    local base, k = fn, 2
    while usedNames[fn] do fn = base .. k; k = k + 1 end
    usedNames[fn] = true
    local t = File(FilePathOf(p, "root", n))
    t[#t + 1] = "-- " .. n.name .. ": makes it and gives it back"
    t[#t + 1] = "function ns." .. fn .. "()"
    for _, l in ipairs(part.lines) do t[#t + 1] = l end
    if not body.tableMode then
      t[#t + 1] = "  -- every element, for the other files (ns.el.<name>)"
      for _, v in ipairs(SubtreeVars(body, p, n, {})) do t[#t + 1] = "  ns.el." .. v .. " = " .. v end
    end
    t[#t + 1] = "  return " .. body:VarOf(n)
    t[#t + 1] = "end"
    t[#t + 1] = ""
    creates[#creates + 1] = { fn = fn, var = VarName(n.name, "element") }
  end
  local hasLogic = false
  for _, l in ipairs(tail) do if l:match("%S") then hasLogic = true break end end
  if hasLogic then
    local t = File(FilePathOf(p, "logic"))
    t[#t + 1] = "-- The logic: hooks on the elements (runs once everything is made)"
    t[#t + 1] = "function ns.SetupLogic()"
    if not body.tableMode then
      local all = {}
      for _, n in ipairs(roots) do SubtreeVars(body, p, n, all) end
      for _, v in ipairs(all) do t[#t + 1] = "  local " .. v .. " = ns.el." .. v end
    end
    for _, l in ipairs(tail) do t[#t + 1] = l end
    t[#t + 1] = "end"
    t[#t + 1] = ""
  end
  return files, order, creates, hasLogic
end

------------------------------------------------------------------------
-- A whole starter addon: <Name>.toc and <Name>.lua
------------------------------------------------------------------------
function AddonFolderName(p)
  return TocValue(p or project, "Folder")
end

---A whole addon from the design: the .toc (from the toc window's fields), the .lua (the design's
---code, a slash command, saved data set up) and Design.lua (the design, for Import)
function ExportAddon(p, opts)
  p = p or project
  opts = opts or {}
  local name = opts.folder or AddonFolderName(p)
  local slashText = TocValue(p, "Slash") or ""
  local slash = slashText:gsub("[^%w]", ""):lower()
  if slash == "" then slash = name:lower():gsub("[^%w]", "") end
  local toc = BuildToc(p)
  -- saved data the toc names: each one starts as an empty table when the addon loads
  local saved = {}
  for _, key in ipairs({ "SavedVariables", "SavedVariablesPerCharacter" }) do
    for v in tostring(TocValue(p, key) or ""):gmatch("[%a_][%w_]*") do saved[#saved + 1] = v end
  end
  local fnName = "Create" .. TitleName(p.name, "Design")
  local shown = TocValue(p, "Shown") and true or false
  -- the design goes in its own file (Design.lua), not at the bottom of the code
  local split = IsSplit(p) and not opts.oneFile
  local codeOpts = { style = "function", comments = opts.comments, design = false, fnName = fnName, noCall = true, hideRoots = not shown }
  local splitFiles, splitOrder, creates, hasLogic
  local code
  if split then
    splitFiles, splitOrder, creates, hasLogic = SplitBodies(p, codeOpts)
  else
    code = ExportLua(p, codeOpts)
  end
  local out = {
    "-- " .. p.name .. " (" .. name .. ")",
    "-- Made with Framesmith " .. VERSION .. ". /" .. slash .. " shows and hides it.",
    "",
    "local ADDON, ns = ...",
    "",
    split and "ns.el = ns.el or {}" or code,
    "local ui",
    "",
    "-- Show or hide everything",
    "local function Toggle()",
    "  if not ui then return end",
    "  for _, part in pairs(ui) do",
    "    if type(part) == \"table\" and part.SetShown then part:SetShown(not part:IsShown()) end",
    "  end",
    "end",
    "",
    "SLASH_" .. slash:upper() .. "1 = \"/" .. slash .. "\"",
    "SlashCmdList[\"" .. slash:upper() .. "\"] = Toggle",
    "",
  }
  local function Add(t) for _, l in ipairs(t) do out[#out + 1] = l end end
  -- the addon compartment (the button by the minimap): the functions the .toc names
  if TocValue(p, "Compartment") then
    local click, enter, leave = CompartmentNames(p)
    Add({ "-- The addon compartment entry (named in the .toc)",
      "function " .. click .. "() Toggle() end",
      "function " .. enter .. "(_, button)",
      "  GameTooltip:SetOwner(button, \"ANCHOR_LEFT\")",
      "  GameTooltip:AddLine(" .. Quote(TocValue(p, "Title") or name) .. ")",
      "  GameTooltip:AddLine(\"Click to show or hide.\", 1, 1, 1)",
      "  GameTooltip:Show()",
      "end",
      "function " .. leave .. "() GameTooltip:Hide() end",
      "" })
  end
  -- a minimap button (drag it around the edge; where it sits is kept in the saved data)
  local mini = TocValue(p, "Minimap")
  if mini and mini ~= "" then
    local keep = saved[1]
    Add({ "-- The minimap button",
      "local function MakeMinimapButton()",
      "  local b = CreateFrame(\"Button\", ADDON .. \"MinimapButton\", Minimap)",
      "  b:SetSize(31, 31)",
      "  b:SetFrameStrata(\"MEDIUM\")",
      "  b:SetFrameLevel(8)",
      "  b:SetHighlightTexture(\"Interface\\\\Minimap\\\\UI-Minimap-ZoomButton-Highlight\")",
      "  local icon = b:CreateTexture(nil, \"BACKGROUND\")",
      "  icon:SetSize(20, 20)",
      "  icon:SetPoint(\"CENTER\", 0, 1)",
      "  icon:SetTexture(" .. (tonumber(mini) and tostring(mini) or Quote(mini)) .. ")",
      "  local border = b:CreateTexture(nil, \"OVERLAY\")",
      "  border:SetSize(53, 53)",
      "  border:SetPoint(\"TOPLEFT\")",
      "  border:SetTexture(\"Interface\\\\Minimap\\\\MiniMap-TrackingBorder\")",
      keep and ("  local angle = " .. keep .. ".minimapAngle or math.rad(225)") or "  local angle = math.rad(225)",
      "  local function Place()",
      "    b:ClearAllPoints()",
      "    b:SetPoint(\"CENTER\", Minimap, \"CENTER\", math.cos(angle) * 80, math.sin(angle) * 80)",
      "  end",
      "  Place()",
      "  b:RegisterForDrag(\"LeftButton\")",
      "  b:SetScript(\"OnDragStart\", function(self)",
      "    self:SetScript(\"OnUpdate\", function()",
      "      local mx, my = Minimap:GetCenter()",
      "      local cx, cy = GetCursorPosition()",
      "      local s = Minimap:GetEffectiveScale()",
      "      angle = math.atan2(cy / s - my, cx / s - mx)",
      "      Place()",
      "    end)",
      "  end)",
      "  b:SetScript(\"OnDragStop\", function(self)",
      "    self:SetScript(\"OnUpdate\", nil)",
      keep and ("    " .. keep .. ".minimapAngle = angle") or "    -- (add saved data in the .toc to keep where it is)",
      "  end)",
      "  b:SetScript(\"OnClick\", Toggle)",
      "  b:SetScript(\"OnEnter\", function(self)",
      "    GameTooltip:SetOwner(self, \"ANCHOR_LEFT\")",
      "    GameTooltip:AddLine(" .. Quote(TocValue(p, "Title") or name) .. ")",
      "    GameTooltip:AddLine(\"Click: show or hide. Drag: move it.\", 1, 1, 1)",
      "    GameTooltip:Show()",
      "  end)",
      "  b:SetScript(\"OnLeave\", GameTooltip_Hide)",
      "end",
      "" })
  end
  -- everything is made once the addon (and its saved data) has loaded
  Add({ "-- Made once the addon has loaded (its saved data is ready then)",
    "local loader = CreateFrame(\"Frame\")",
    "loader:RegisterEvent(\"ADDON_LOADED\")",
    "loader:SetScript(\"OnEvent\", function(self, _, loaded)",
    "  if loaded ~= ADDON then return end",
    "  self:UnregisterEvent(\"ADDON_LOADED\")" })
  for _, v in ipairs(saved) do out[#out + 1] = "  " .. v .. " = " .. v .. " or {}" end
  if split then
    out[#out + 1] = "  ui = {}"
    for _, c in ipairs(creates) do out[#out + 1] = "  ui." .. c.var .. " = ns." .. c.fn .. "()" end
    if hasLogic then out[#out + 1] = "  ns.SetupLogic()" end
  else
    out[#out + 1] = "  ui = " .. fnName .. "()"
  end
  if mini and mini ~= "" then out[#out + 1] = "  MakeMinimapButton()" end
  Add({ "end)", "" })
  local lua = table.concat(out, "\n")
  local files = { [name .. ".toc"] = toc, ["Design.lua"] = DesignFile(p) }
  local fileOrder = {}
  if split then
    -- startup may share a file with other pieces: it goes at the end of that file
    local mainPath = FilePathOf(p, "main")
    for _, path in ipairs(SplitFileOrder(p)) do
      local t = splitFiles[path]
      local text
      if path == mainPath then
        local rest = t and table.concat(t, "\n", 3) or nil -- (lines 1-2: its own ADDON, ns / ns.el)
        text = rest and (lua:gsub("ns%.el = ns%.el or {}\n", function() return "ns.el = ns.el or {}\n" .. rest .. "\n" end, 1)) or lua
      else
        text = t and table.concat(t, "\n") .. "\n" or ""
      end
      local header = "-- " .. p.name .. ": " .. path .. "\n-- Made with Framesmith " .. VERSION .. ".\n"
      files[path] = path == mainPath and text or (header .. text)
      fileOrder[#fileOrder + 1] = path
    end
  else
    files[name .. ".lua"] = lua
    fileOrder[1] = name .. ".lua"
  end
  if TocValue(p, "Publish") and PublishFiles then
    for path, text in pairs(PublishFiles(p)) do files[path] = text end
  end
  return { folder = name, files = files, slash = "/" .. slash, order = fileOrder, split = split }
end

---Keep an export in saved data for the Windows companion (it writes the files after you log out
---or /reload). Returns the folder name.
function SaveForCompanion(p, what)
  p = p or project
  db.exports = db.exports or {}
  local entry
  if what == "addon" then
    local a = ExportAddon(p)
    entry = { kind = "addon", folder = a.folder, files = a.files }
  else
    local name = AddonFolderName(p)
    entry = { kind = "lua", folder = name, files = { [name .. ".lua"] = ExportLua(p) } }
  end
  entry.project, entry.at, entry.version = p.name, time(), VERSION
  if MarkExported then MarkExported(p) end
  db.exports[entry.folder] = entry
  if LinkSend then LinkSend("saved", { folder = entry.folder, kind = entry.kind, project = p.name }) end
  return entry.folder
end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Export.lua"] = VERSION
