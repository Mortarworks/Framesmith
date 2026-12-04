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

-- events (only an out). say = how the box reads: {el} = its element, {text}, {number}, {bool}, {code}
local WHEN, DO, IF = { 0.9, 0.45, 0.15 }, { 0.25, 0.55, 0.95 }, { 0.3, 0.75, 0.35 }
K({ key = "click", group = "When", label = "On Click", lua = "{el}:HookScript(\"OnClick\", ...)", event = true, element = CLICKABLE, color = WHEN,
  say = "When {el} is clicked", tip = "Starts when a button (or checkbox) is clicked." })
K({ key = "changed", group = "When", label = "On Change", lua = "{el}: OnValueChanged, OnClick, OnEnterPressed or OnPick", event = true, element = CHANGES, color = WHEN,
  say = "When {el} changes", tip = "Starts when a checkbox is ticked or unticked, a slider moves, Enter is pressed in a text box, or a dropdown choice is picked. Its new value is {value} in the boxes after it." })
K({ key = "shown", group = "When", label = "On Show", lua = "{el}:HookScript(\"OnShow\", ...)", event = true, element = ANY, color = WHEN,
  say = "When {el} shows", tip = "Starts when the element appears (it was hidden, or its window opened)." })
K({ key = "hidden", group = "When", label = "On Hide", lua = "{el}:HookScript(\"OnHide\", ...)", event = true, element = ANY, color = WHEN,
  say = "When {el} hides", tip = "Starts when the element is hidden or its window is closed." })
K({ key = "load", group = "When", label = "On Load", lua = "runs at the end of Create...(), once", event = true, color = WHEN,
  say = "When the addon loads", tip = "Starts once, when everything has been made (test mode: when it starts)." })
K({ key = "slash", group = "When", label = "Slash Command", lua = "SLASH_...1 = {text}; SlashCmdList[...]", event = true, text = "/mycommand", color = WHEN,
  say = "When {text} is typed", tip = "Starts when someone types this command (in the exported code; in test mode use the box's Run button)." })
-- actions (in and out)
local VALUE_TIP = "Put |cffffd100{value}|r in the text for the value that started it (a slider's number, what was typed, the dropdown pick, on / off), or |cffffd100{elementName}|r for any element's value by its name."
K({ key = "show", group = "Do", label = "Show", lua = "{el}:Show()", element = ANY, color = DO, say = "Show {el}" })
K({ key = "hide", group = "Do", label = "Hide", lua = "{el}:Hide()", element = ANY, color = DO, say = "Hide {el}" })
K({ key = "toggle", group = "Do", label = "Toggle", lua = "{el}:SetShown(not {el}:IsShown())", element = ANY, color = DO, say = "Toggle {el}" })
K({ key = "settext", group = "Do", label = "Set Text", lua = "{el}:SetText(...)", element = TEXTY, text = "New text", color = DO,
  say = "Set {el} text to {text}", tip = VALUE_TIP })
K({ key = "print", group = "Do", label = "Print", lua = "print(...)", text = "Hello!", color = DO, say = "Print {text}", tip = VALUE_TIP })
K({ key = "sound", group = "Do", label = "Play Sound", lua = "PlaySound({number})", number = 856, color = DO, say = "Play sound {number}",
  tip = "A sound kit ID (856 = a click, 8959 = raid warning, 12867 = the level-up fanfare)." })
K({ key = "setvalue", group = "Do", label = "Set Value", lua = "{el}:SetValue({number})", element = VALUED, number = 50, color = DO,
  say = "Set {el} to {number}", tip = "Moves a slider or fills a bar to this number." })
K({ key = "check", group = "Do", label = "Set Checked", lua = "{el}:SetChecked(...)", element = { Checkbox = true }, bool = true, color = DO, say = "{bool} {el}" })
K({ key = "wait", group = "Do", label = "Wait", lua = "C_Timer.After({number}, function() ... end)", number = 1, color = { 0.6, 0.6, 0.65 }, say = "Wait {number}s",
  tip = "Seconds before the next box runs." })
K({ key = "code", group = "Do", label = "Run Lua", lua = "pasted in as is", code = "print(\"hi\")", color = { 0.6, 0.45, 0.85 }, say = "Lua: {code}",
  tip = "Any Lua. In the exported code it's pasted in as is." })
-- checks (in, yes, no)
K({ key = "ifchecked", group = "If", label = "If Checked", lua = "if {el}:GetChecked() then ... else ... end", element = { Checkbox = true }, branch = true, color = IF,
  say = "If {el} is checked", tip = "Goes on down the yes cable if it's ticked, the no cable if not." })
K({ key = "ifshown", group = "If", label = "If Shown", lua = "if {el}:IsShown() then ... else ... end", element = ANY, branch = true, color = IF,
  say = "If {el} is shown", tip = "Goes on down the yes cable if it's showing, the no cable if not." })

---How a box reads, as a sentence ("When okay is clicked", "Change scaleShown's text to ...").
---plain = no color codes (for code comments); otherwise element names gold, values white, missing red.
function LogicSentence(box, plain)
  local k = LOGIC_KINDS[box.kind]
  if not k then return "?" end
  local v = box.v or {}
  local function C(color, s) return plain and s or ("|cff" .. color .. s .. "|r") end
  local el = v.element and Node(v.element)
  local fill = {
    el = el and C("ffd100", el.name) or C("ff6040", "[pick one]"),
    text = C("ffffff", "\"" .. (tostring(v.text or ""):gsub("|", "||")) .. "\""),
    number = C("ffffff", tostring(v.number or 0)),
    bool = v.bool == false and "Uncheck" or "Check",
    code = C("ffffff", ((v.code or ""):gsub("\n", " "):sub(1, 36))),
  }
  return ((k.say or k.label):gsub("{(%w+)}", function(key) return fill[key] end))
end

---The Lua a box turns into, short (shown under its sentence; the export writes the real thing)
function LogicLuaHint(box)
  local k = LOGIC_KINDS[box.kind]
  if not (k and k.lua) then return "" end
  local v = box.v or {}
  local el = v.element and Node(v.element)
  if box.kind == "changed" and el then
    local script = (el.type == "Slider" and "OnValueChanged") or (el.type == "EditBox" and "OnEnterPressed")
      or (el.type == "Dropdown" and "OnPick") or "OnClick"
    return script == "OnPick" and (el.name .. ".OnPick = function(choice) ...") or (el.name .. ":HookScript(\"" .. script .. "\", ...)")
  end
  return (k.lua:gsub("{(%w+)}", function(key)
    if key == "el" then return el and el.name or "?" end
    if key == "text" then return "\"" .. tostring(v.text or "") .. "\"" end
    if key == "number" then return tostring(v.number or 0) end
  end))
end

function LogicOuts(kind)
  local k = LOGIC_KINDS[kind]
  if not k then return {} end
  if k.branch then return { "yes", "no" } end
  return { "out" }
end
function LogicHasIn(kind) local k = LOGIC_KINDS[kind] return k and not k.event end

function Graph(p)
  p = p or project
  p.graph = p.graph or { nextId = 1, boxes = {}, links = {}, panX = 0, panY = 0, wide = true }
  -- boxes got wider (168 -> 200): spread out graphs laid out for the narrow ones, once
  if not p.graph.wide then
    for _, b in pairs(p.graph.boxes or {}) do b.x = math.floor((b.x or 0) * 1.25 + 0.5); b.y = math.floor((b.y or 0) * 1.15 + 0.5) end
    p.graph.wide = true
  end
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
  local g = { nextId = 1, boxes = {}, links = {}, panX = tonumber(t.panX) or 0, panY = tonumber(t.panY) or 0, wide = t.wide == true or nil }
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

local function NumberText(v, step)
  v = tonumber(v) or 0
  step = tonumber(step) or 1
  if step >= 1 and step == math.floor(step) then return tostring(math.floor(v + 0.5)) end
  return (("%.2f"):format(v):gsub("0+$", ""):gsub("%.$", ""))
end

---An element's value as text, while testing (slider number, typed text, pick, on / off, label text)
function LogicValueOf(node)
  local f = node and WidgetOf(node.id)
  if not f then return "" end
  local t = node.type
  if t == "Slider" then return NumberText(f:GetValue(), Prop(node, "step") or 1)
  elseif t == "StatusBar" then return NumberText(f:GetValue(), 1)
  elseif t == "Checkbox" then return f:GetChecked() and "on" or "off"
  elseif t == "EditBox" then return f:GetText() or ""
  elseif t == "Dropdown" then local v = rawget(f, "value") return v and v:GetText() or ""
  else
    local fs = rawget(f, "fs") or rawget(f, "label") or rawget(f, "titleText")
    if fs and fs.GetText then return fs:GetText() or "" end
    return f.GetText and f:GetText() or ""
  end
end

local function NodeByName(name)
  for _, n in pairs(project and project.nodes or {}) do if n.name == name then return n end end
end

---{value} = the element that started the chain, {name} = that element's value; others stay as typed
function LogicFill(text, srcId)
  return (tostring(text or ""):gsub("{([%w_]+)}", function(key)
    local n = key == "value" and srcId and Node(srcId) or NodeByName(key)
    if n then return LogicValueOf(n) end
  end))
end

-- run a chain from box (following its cables); depth guards against loops; src = the element
-- that started it (for {value})
function LogicRunFrom(g, box, depth, src)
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
    if target.SetText then target:SetText(LogicFill(v.text, src)) end
  elseif k == "print" then Print("|cff40ff40[Test]|r " .. LogicFill(v.text, src))
  elseif k == "sound" then if PlaySound then pcall(PlaySound, tonumber(v.number) or 856) end
  elseif k == "setvalue" and f and f.SetValue then f:SetValue(tonumber(v.number) or 0)
  elseif k == "check" and f and f.SetChecked then f:SetChecked(v.bool and true or false)
  elseif k == "wait" then
    C_Timer.After(math.max(0, tonumber(v.number) or 0), function() Safely("logic wait", LogicRunFrom, g, nextBox, depth + 1, src) end)
    return
  elseif k == "code" then
    -- your elements by name (like the locals in the exported code); everything else is the game's
    local env = setmetatable({}, {
      __index = function(_, key)
        local n = NodeByName(key)
        if n and WidgetOf(n.id) then return WidgetOf(n.id) end
        return _G[key]
      end,
      __newindex = function(_, key, value) _G[key] = value end,
    })
    local fn, err
    if _VERSION == "Lua 5.1" then
      fn, err = compile(v.code or "", "=logic")
      if fn and setfenv then setfenv(fn, env) end
    else
      fn, err = load(v.code or "", "=logic", "t", env) -- newer Lua (the test runner)
    end
    if fn then local ok, e = pcall(fn) if not ok then Print("|cffff5555Run Lua box:|r " .. tostring(e)) end
    else Print("|cffff5555Run Lua box doesn't compile:|r " .. tostring(err)) end
  elseif k == "ifchecked" or k == "ifshown" then
    local yes
    if k == "ifchecked" then yes = f and f.GetChecked and f:GetChecked() and true or false
    else yes = f and f:IsShown() and true or false end
    return LogicRunFrom(g, LogicNext(g, box.id, yes and "yes" or "no"), depth + 1, src)
  end
  return LogicRunFrom(g, nextBox, depth + 1, src)
end

---Something happened in test mode: run every chain that starts there
function LogicFire(event, elementId)
  if not (TestMode() and project and project.graph) then return end
  local g = project.graph
  for _, box in pairs(g.boxes) do
    if box.kind == event and (event == "load" or event == "slash" or box.v.element == elementId) then
      Safely("logic " .. event, LogicRunFrom, g, LogicNext(g, box.id, "out"), 0, elementId)
    end
  end
end

------------------------------------------------------------------------
-- Export: plain Lua hooked onto the elements (called by the exporter once everything exists)
------------------------------------------------------------------------
-- Lua that reads an element's value as text (the exported twin of LogicValueOf)
local function ValueExpr(ctx, node)
  local var = ctx:VarOf(node)
  local t = node.type
  if t == "Slider" then
    local step = tonumber(Prop(node, "step")) or 1
    if step >= 1 and step == math.floor(step) then return "math.floor(" .. var .. ":GetValue() + 0.5)" end
    return "(\"%.2f\"):format(" .. var .. ":GetValue())"
  elseif t == "StatusBar" then return "math.floor(" .. var .. ":GetValue() + 0.5)"
  elseif t == "Checkbox" then return "(" .. var .. ":GetChecked() and \"on\" or \"off\")"
  elseif t == "EditBox" then return var .. ":GetText()"
  elseif t == "Dropdown" then return var .. ".value:GetText()"
  elseif t == "Label" or t == "Button" then return var .. ":GetText()"
  end
  return "\"\""
end

---Text with {value} / {name} in it as a Lua expression ("Volume: " .. math.floor(volume:GetValue() + 0.5))
local function TextExpr(ctx, text, src)
  text = tostring(text or "")
  local parts, pos = {}, 1
  for s, key, e in text:gmatch("(){([%w_]+)}()") do
    local n = key == "value" and src or NodeByName(key)
    if n then
      if s > pos then parts[#parts + 1] = Quote(text:sub(pos, s - 1)) end
      local expr = ValueExpr(ctx, n)
      parts[#parts + 1] = (expr:find("^%(") or expr:find(":GetText%(%)$")) and expr or ("tostring(" .. expr .. ")")
      pos = e
    end
  end
  if #parts == 0 then return Quote(text) end
  if pos <= #text then parts[#parts + 1] = Quote(text:sub(pos)) end
  return table.concat(parts, " .. ")
end

local function Statements(ctx, g, box, indent, depth, out, src)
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
    local tx = TextExpr(ctx, v.text, src)
    if el.type == "Checkbox" then L(var .. ".label:SetText(" .. tx .. ")")
    elseif el.type == "Window" then
      L((Prop(el, "template") == "BasicFrameTemplateWithInset" and (var .. ".TitleText:SetText(") or (var .. ":SetTitle(")) .. tx .. ")")
    else L(var .. ":SetText(" .. tx .. ")") end
  elseif k == "print" then L("print(" .. TextExpr(ctx, v.text, src) .. ")")
  elseif k == "sound" then L("PlaySound(" .. (tonumber(v.number) or 856) .. ")")
  elseif k == "setvalue" and var then L(var .. ":SetValue(" .. (tonumber(v.number) or 0) .. ")")
  elseif k == "check" and var then L(var .. ":SetChecked(" .. tostring(v.bool and true or false) .. ")")
  elseif k == "wait" then
    L("C_Timer.After(" .. (tonumber(v.number) or 0) .. ", function()")
    Statements(ctx, g, nextBox, indent + 1, depth + 1, out, src)
    L("end)")
    return
  elseif k == "code" then
    for line in ((v.code or "") .. "\n"):gmatch("([^\n]*)\n") do L(line) end
  elseif (k == "ifchecked" or k == "ifshown") and var then
    L("if " .. var .. (k == "ifchecked" and ":GetChecked()" or ":IsShown()") .. " then")
    Statements(ctx, g, LogicNext(g, box.id, "yes"), indent + 1, depth + 1, out, src)
    local no = LogicNext(g, box.id, "no")
    if no then L("else"); Statements(ctx, g, no, indent + 1, depth + 1, out, src) end
    L("end")
    return
  end
  Statements(ctx, g, nextBox, indent, depth + 1, out, src)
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
      local el = box.v.element and p.nodes[box.v.element]
      Statements(ctx, g, first, 1, 0, body, el)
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
          lines[#lines + 1] = "-- Logic: " .. LogicSentence(box, true)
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
