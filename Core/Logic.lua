-- Framesmith by generalwrex. Created 2026-12-03.
-- Read the LICENSE file before using any of this code.
-- Framesmith: Core/Logic.lua
-- The logic: boxes linked with cables, no code needed. An event box (a button clicked, a checkbox
-- changed, the addon loaded, a slash command...) starts a chain; each cable runs the next box
-- (show, hide, set text, print, play a sound, wait, if ticked...). Test mode runs it for real, and
-- export turns it into plain Lua hooked onto your elements.
--
-- project.graph = { nextId, panX, panY, boxes = { [id] = { id, kind, x, y, v = { element, text,
--   number, bool } } }, links = { { from = id, out = "out"|"yes"|"no", to = id } } }

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

-- value kinds: element (with the types it takes), text, number, bool, code
LOGIC_KINDS = {}
LOGIC_ORDER = {}
local function K(t) LOGIC_KINDS[t.key] = t; LOGIC_ORDER[#LOGIC_ORDER + 1] = t.key end

local CLICKABLE = { Button = true, Checkbox = true }
local CHANGES = { Checkbox = true, Slider = true, EditBox = true, Dropdown = true }
local ANY = nil
local TEXTY = { Label = true, Button = true, EditBox = true, Checkbox = true, Window = true }
local VALUED = { StatusBar = true, Slider = true }

-- events (only an out)
K({ key = "click", group = "When", label = "When clicked", event = true, element = CLICKABLE, color = { 0.85, 0.35, 0.2 },
  tip = "Starts when a button (or checkbox) is clicked." })
K({ key = "changed", group = "When", label = "When changed", event = true, element = CHANGES, color = { 0.85, 0.35, 0.2 },
  tip = "Starts when a checkbox is ticked or unticked, a slider moves, Enter is pressed in a text box, or a dropdown choice is picked." })
K({ key = "shown", group = "When", label = "When shown", event = true, element = ANY, color = { 0.85, 0.35, 0.2 } })
K({ key = "hidden", group = "When", label = "When hidden", event = true, element = ANY, color = { 0.85, 0.35, 0.2 } })
K({ key = "load", group = "When", label = "When the addon loads", event = true, color = { 0.85, 0.35, 0.2 },
  tip = "Starts once, when everything has been made (test mode: when it starts)." })
K({ key = "slash", group = "When", label = "Slash command", event = true, text = "/mycommand", color = { 0.85, 0.35, 0.2 },
  tip = "Starts when someone types this command (in the exported code; in test mode use the box's Run button)." })
-- actions (in and out)
K({ key = "show", group = "Do", label = "Show", element = ANY, color = { 0.25, 0.55, 0.9 } })
K({ key = "hide", group = "Do", label = "Hide", element = ANY, color = { 0.25, 0.55, 0.9 } })
K({ key = "toggle", group = "Do", label = "Show / hide", element = ANY, color = { 0.25, 0.55, 0.9 } })
K({ key = "settext", group = "Do", label = "Set text", element = TEXTY, text = "New text", color = { 0.25, 0.55, 0.9 } })
K({ key = "print", group = "Do", label = "Say in chat", text = "Hello!", color = { 0.25, 0.55, 0.9 } })
K({ key = "sound", group = "Do", label = "Play a sound", number = 856, color = { 0.25, 0.55, 0.9 },
  tip = "A sound kit ID (856 = a click, 8959 = raid warning, 12867 = the level-up fanfare)." })
K({ key = "setvalue", group = "Do", label = "Set value", element = VALUED, number = 50, color = { 0.25, 0.55, 0.9 } })
K({ key = "check", group = "Do", label = "Tick / untick", element = { Checkbox = true }, bool = true, color = { 0.25, 0.55, 0.9 } })
K({ key = "wait", group = "Do", label = "Wait", number = 1, color = { 0.55, 0.55, 0.6 }, tip = "Seconds before the next box runs." })
K({ key = "code", group = "Do", label = "Run Lua", code = "print(\"hi\")", color = { 0.55, 0.4, 0.8 },
  tip = "Any Lua. In the exported code it's pasted in as is." })
-- checks (in, yes, no)
K({ key = "ifchecked", group = "If", label = "If ticked", element = { Checkbox = true }, branch = true, color = { 0.3, 0.7, 0.35 } })
K({ key = "ifshown", group = "If", label = "If shown", element = ANY, branch = true, color = { 0.3, 0.7, 0.35 } })

function LogicOuts(kind)
  local k = LOGIC_KINDS[kind]
  if not k then return {} end
  if k.branch then return { "yes", "no" } end
  return { "out" }
end
function LogicHasIn(kind) local k = LOGIC_KINDS[kind] return k and not k.event end

function Graph(p)
  p = p or project
  p.graph = p.graph or { nextId = 1, boxes = {}, links = {}, panX = 0, panY = 0 }
  return p.graph
end

function LogicAddBox(kind, x, y, values)
  local k = LOGIC_KINDS[kind]
  if not k then return nil end
  local box
  Edit("logic add " .. kind, function()
    local g = Graph()
    local id = g.nextId
    g.nextId = id + 1
    box = { id = id, kind = kind, x = Round(x or 40), y = Round(y or -40), v = {} }
    if k.text then box.v.text = k.text end
    if k.number then box.v.number = k.number end
    if k.bool then box.v.bool = true end
    if k.code then box.v.code = k.code end
    for key, val in pairs(values or {}) do box.v[key] = val end
    g.boxes[id] = box
  end)
  return box
end

function LogicDeleteBox(id)
  Edit("logic delete", function()
    local g = Graph()
    g.boxes[id] = nil
    local keep = {}
    for _, l in ipairs(g.links) do if l.from ~= id and l.to ~= id then keep[#keep + 1] = l end end
    g.links = keep
  end)
end

---Link from's out pin to to's in pin (one cable per out pin: a new one replaces it)
function LogicLink(from, out, to)
  local g = Graph()
  local a, b = g.boxes[from], g.boxes[to]
  if not (a and b) or from == to or not LogicHasIn(b.kind) then return false end
  Edit("logic link", function()
    local keep = {}
    for _, l in ipairs(g.links) do if not (l.from == from and l.out == out) then keep[#keep + 1] = l end end
    keep[#keep + 1] = { from = from, out = out, to = to }
    g.links = keep
  end)
  return true
end

function LogicUnlink(id, pin)
  Edit("logic unlink", function()
    local g = Graph()
    local keep = {}
    for _, l in ipairs(g.links) do
      local cut = (pin == "in" and l.to == id) or (pin ~= "in" and l.from == id and l.out == pin)
      if not cut then keep[#keep + 1] = l end
    end
    g.links = keep
  end)
end

function LogicSet(id, key, value)
  Edit("logic set " .. key, function()
    local b = Graph().boxes[id]
    if b then b.v[key] = value end
  end)
end

function LogicNext(g, id, out)
  for _, l in ipairs(g.links) do if l.from == id and l.out == out then return g.boxes[l.to] end end
end

-- Elements a box can point at (by type)
function LogicElements(kind)
  local k = LOGIC_KINDS[kind]
  local list = {}
  Walk(function(n)
    if not k.element or k.element[n.type] then list[#list + 1] = n end
  end)
  return list
end

-- Imported graphs: only what a graph can hold
function CleanGraph(t)
  local g = { nextId = 1, boxes = {}, links = {}, panX = tonumber(t.panX) or 0, panY = tonumber(t.panY) or 0 }
  for id, b in pairs(type(t.boxes) == "table" and t.boxes or {}) do
    if type(id) == "number" and type(b) == "table" and LOGIC_KINDS[b.kind] then
      local v = {}
      for key, val in pairs(type(b.v) == "table" and b.v or {}) do
        if (key == "element" or key == "number") and type(val) == "number" then v[key] = val
        elseif (key == "text" or key == "code") and type(val) == "string" then v[key] = val
        elseif key == "bool" and type(val) == "boolean" then v[key] = val end
      end
      g.boxes[id] = { id = id, kind = b.kind, x = tonumber(b.x) or 0, y = tonumber(b.y) or 0, v = v }
      if id >= g.nextId then g.nextId = id + 1 end
    end
  end
  for _, l in ipairs(type(t.links) == "table" and t.links or {}) do
    if type(l) == "table" and g.boxes[l.from] and g.boxes[l.to] and (l.out == "out" or l.out == "yes" or l.out == "no") then
      g.links[#g.links + 1] = { from = l.from, out = l.out, to = l.to }
    end
  end
  return g
end

------------------------------------------------------------------------
-- Running it (test mode)
------------------------------------------------------------------------
local compile = loadstring or load

-- run a chain from box (following its cables); depth guards against loops
function LogicRunFrom(g, box, depth)
  depth = depth or 0
  if not box or depth > 60 then return end
  local k, v = box.kind, box.v
  local el = v.element and Node(v.element)
  local f = el and WidgetOf(el.id)
  local nextBox = LogicNext(g, box.id, "out")
  if k == "show" and f then f:Show(); LogicFire("shown", el.id)
  elseif k == "hide" and f then f:Hide(); LogicFire("hidden", el.id)
  elseif k == "toggle" and f then
    f:SetShown(not f:IsShown())
    LogicFire(f:IsShown() and "shown" or "hidden", el.id)
  elseif k == "settext" and f then
    local target = rawget(f, "fs") or rawget(f, "label") or rawget(f, "titleText") or f
    if target.SetText then target:SetText(v.text or "") end
  elseif k == "print" then Print("|cff40ff40[Test]|r " .. tostring(v.text or ""))
  elseif k == "sound" then if PlaySound then pcall(PlaySound, tonumber(v.number) or 856) end
  elseif k == "setvalue" and f and f.SetValue then f:SetValue(tonumber(v.number) or 0)
  elseif k == "check" and f and f.SetChecked then f:SetChecked(v.bool and true or false)
  elseif k == "wait" then
    C_Timer.After(math.max(0, tonumber(v.number) or 0), function() Safely("logic wait", LogicRunFrom, g, nextBox, depth + 1) end)
    return
  elseif k == "code" then
    local fn, err = compile(v.code or "", "=logic")
    if fn then local ok, e = pcall(fn) if not ok then Print("|cffff5555Run Lua box:|r " .. tostring(e)) end
    else Print("|cffff5555Run Lua box doesn't compile:|r " .. tostring(err)) end
  elseif k == "ifchecked" or k == "ifshown" then
    local yes
    if k == "ifchecked" then yes = f and f.GetChecked and f:GetChecked() and true or false
    else yes = f and f:IsShown() and true or false end
    return LogicRunFrom(g, LogicNext(g, box.id, yes and "yes" or "no"), depth + 1)
  end
  return LogicRunFrom(g, nextBox, depth + 1)
end

---Something happened in test mode: run every chain that starts there
function LogicFire(event, elementId)
  if not (TestMode() and project and project.graph) then return end
  local g = project.graph
  for _, box in pairs(g.boxes) do
    if box.kind == event and (event == "load" or event == "slash" or box.v.element == elementId) then
      Safely("logic " .. event, LogicRunFrom, g, LogicNext(g, box.id, "out"), 0)
    end
  end
end

------------------------------------------------------------------------
-- Export: plain Lua hooked onto the elements (called by the exporter once everything exists)
------------------------------------------------------------------------
local function Statements(ctx, g, box, indent, depth, out)
  depth = depth or 0
  if not box or depth > 60 then return end
  local k, v = box.kind, box.v
  local el = v.element and Node(v.element)
  local var = el and ctx:VarOf(el)
  local pad = ("  "):rep(indent)
  local nextBox = LogicNext(g, box.id, "out")
  local function L(s) out[#out + 1] = pad .. s end
  if k == "show" and var then L(var .. ":Show()")
  elseif k == "hide" and var then L(var .. ":Hide()")
  elseif k == "toggle" and var then L(var .. ":SetShown(not " .. var .. ":IsShown())")
  elseif k == "settext" and var then
    if el.type == "Checkbox" then L(var .. ".label:SetText(" .. Quote(v.text) .. ")")
    elseif el.type == "Window" then
      L((Prop(el, "template") == "BasicFrameTemplateWithInset" and (var .. ".TitleText:SetText(") or (var .. ":SetTitle(")) .. Quote(v.text) .. ")")
    else L(var .. ":SetText(" .. Quote(v.text) .. ")") end
  elseif k == "print" then L("print(" .. Quote(v.text) .. ")")
  elseif k == "sound" then L("PlaySound(" .. (tonumber(v.number) or 856) .. ")")
  elseif k == "setvalue" and var then L(var .. ":SetValue(" .. (tonumber(v.number) or 0) .. ")")
  elseif k == "check" and var then L(var .. ":SetChecked(" .. tostring(v.bool and true or false) .. ")")
  elseif k == "wait" then
    L("C_Timer.After(" .. (tonumber(v.number) or 0) .. ", function()")
    Statements(ctx, g, nextBox, indent + 1, depth + 1, out)
    L("end)")
    return
  elseif k == "code" then
    for line in ((v.code or "") .. "\n"):gmatch("([^\n]*)\n") do L(line) end
  elseif (k == "ifchecked" or k == "ifshown") and var then
    L("if " .. var .. (k == "ifchecked" and ":GetChecked()" or ":IsShown()") .. " then")
    Statements(ctx, g, LogicNext(g, box.id, "yes"), indent + 1, depth + 1, out)
    local no = LogicNext(g, box.id, "no")
    if no then L("else"); Statements(ctx, g, no, indent + 1, depth + 1, out) end
    L("end")
    return
  end
  Statements(ctx, g, nextBox, indent, depth + 1, out)
end

local HOOKS = { click = "OnClick", shown = "OnShow", hidden = "OnHide" }

---Lines of Lua for the project's logic (ctx: the exporter's, so element names match). The slash
---commands come back separately (the addon export registers them).
function LogicLines(ctx, p)
  local g = p.graph
  if not g then return {}, {} end
  local lines, slashes = {}, {}
  local ids = {}
  for id in pairs(g.boxes) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local box = g.boxes[id]
    local k = LOGIC_KINDS[box.kind]
    if k.event then
      local first = LogicNext(g, id, "out")
      local body = {}
      Statements(ctx, g, first, 1, 0, body)
      local el = box.v.element and p.nodes[box.v.element]
      local var = el and ctx:VarOf(el)
      if #body > 0 then
        if box.kind == "load" then
          lines[#lines + 1] = "-- Logic: when it loads"
          lines[#lines + 1] = "do"
          for _, b in ipairs(body) do lines[#lines + 1] = b end
          lines[#lines + 1] = "end"
        elseif box.kind == "slash" then
          slashes[#slashes + 1] = { command = box.v.text or "/mycommand", body = body }
        elseif var then
          local script = HOOKS[box.kind]
          if box.kind == "changed" then
            script = (el.type == "Slider" and "OnValueChanged") or (el.type == "EditBox" and "OnEnterPressed") or (el.type == "Dropdown" and "OnPick") or "OnClick"
          end
          lines[#lines + 1] = "-- Logic: " .. k.label:lower() .. " (" .. el.name .. ")"
          if script == "OnPick" then
            lines[#lines + 1] = var .. ".OnPick = function()"
          else
            lines[#lines + 1] = var .. ":HookScript(" .. Quote(script) .. ", function()"
          end
          for _, b in ipairs(body) do lines[#lines + 1] = b end
          lines[#lines + 1] = script == "OnPick" and "end" or "end)"
        end
      end
    end
  end
  return lines, slashes
end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Logic.lua"] = VERSION
