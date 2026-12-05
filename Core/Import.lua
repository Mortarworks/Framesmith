-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: Core/Import.lua
-- Reads a design back: exported Lua (the design block at its bottom) or a design string someone
-- shared. Only table text is read; nothing in it ever runs.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

SHARE_PREFIX = "FSM1:"

-- translations: { [locale] = { [prop] = text } }, strings only
function CleanTranslations(t)
  if type(t) ~= "table" then return nil end
  local out
  for loc, props in pairs(t) do
    if type(loc) == "string" and loc:match("^%a%a%a%a$") and type(props) == "table" then
      for k, v in pairs(props) do
        if type(k) == "string" and type(v) == "string" then
          out = out or {}
          out[loc] = out[loc] or {}
          out[loc][k] = v
        end
      end
    end
  end
  return out
end

---A one-line design string to share in chat or on a site.
function ShareString(p)
  return SHARE_PREFIX .. Serialize(DesignTable(p or project))
end

-- The table text inside whatever was pasted
local function FindDesign(text)
  text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if text:sub(1, #SHARE_PREFIX) == SHARE_PREFIX then return text:sub(#SHARE_PREFIX + 1) end
  -- an exported addon's Design.lua: comment lines, then return { ... }
  local rest = text
  while rest:match("^%-%-") and not rest:match("^%-%-%[=*%[") do
    rest = (rest:match("^[^\n]*\n(.*)$") or ""):gsub("^%s+", "")
  end
  local returned = rest:match("^return%s*(%b{})%s*$")
  if returned then return returned end
  local at = text:find(DESIGN_TAG, 1, true)
  if at then
    local open = text:sub(1, at - 1):match(".*%-%-%[(=*)%[%s*$")
    if open then
      local startBody = text:find("\n", at, true)
      local close = "]" .. open .. "]"
      local stop = startBody and text:find(close, startBody, true)
      if stop then return text:sub(startBody + 1, stop - 1) end
    end
    return nil, "The design at the bottom is cut off. Copy all of it."
  end
  if text:sub(1, 1) == "{" then return text end
  return nil, "No Framesmith design in that text. Paste exported code (with the design at its bottom), an addon's Design.lua, or a design string."
end

local function Num(v, default) return type(v) == "number" and v == v and v or default end
local VALID_POINT = {}
for _, p in ipairs({ "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }) do VALID_POINT[p] = true end

-- Only what a design can hold, checked: unknown types become frames, numbers stay numbers
local function CleanDesign(t)
  if type(t) ~= "table" or t.format ~= "Framesmith" then return nil, "That isn't a Framesmith design." end
  if type(t.nodes) ~= "table" or type(t.roots) ~= "table" then return nil, "The design has no elements." end
  local p = NewProjectTable(type(t.name) == "string" and t.name ~= "" and t.name:sub(1, 60) or "Imported")
  local count = 0
  for id, n in pairs(t.nodes) do
    if type(id) == "number" and type(n) == "table" then
      count = count + 1
      if count > 2000 then return nil, "Too many elements (2000 at most)." end
      local a = type(n.anchor) == "table" and n.anchor or {}
      local props = {}
      if type(n.props) == "table" then
        for k, v in pairs(n.props) do
          if type(k) == "string" and (type(v) == "string" or type(v) == "number" or type(v) == "boolean") then props[k] = v
          elseif type(k) == "string" and type(v) == "table" then
            props[k] = { Num(v[1], 1), Num(v[2], 1), Num(v[3], 1), Num(v[4], 1) }
          end
        end
      end
      local children = {}
      for _, c in ipairs(type(n.children) == "table" and n.children or {}) do if type(c) == "number" then children[#children + 1] = c end end
      p.nodes[id] = {
        id = id, type = TYPES[n.type] and n.type or "Frame",
        name = type(n.name) == "string" and n.name:sub(1, 60) or "element",
        parent = type(n.parent) == "number" and n.parent or nil, children = children,
        tab = type(n.tab) == "number" and n.tab or nil,
        w = math.max(1, Num(n.w, 100)), h = math.max(1, Num(n.h, 40)),
        fill = n.fill == true or nil, inset = Num(n.inset, nil), insetTop = Num(n.insetTop, nil),
        fillX = n.fillX == true or nil, fillY = n.fillY == true or nil, tr = CleanTranslations(n.tr),
        anchor = { point = VALID_POINT[a.point] and a.point or "CENTER", relPoint = VALID_POINT[a.relPoint] and a.relPoint or nil,
          rel = type(a.rel) == "number" and a.rel or nil, x = Num(a.x, 0), y = Num(a.y, 0) },
        strata = type(n.strata) == "string" and n.strata or nil, level = Num(n.level, nil),
        hidden = n.hidden == true or nil, alpha = Num(n.alpha, nil),
        global = type(n.global) == "string" and n.global or nil, props = props,
      }
    end
  end
  for _, id in ipairs(t.roots) do if type(id) == "number" then p.roots[#p.roots + 1] = id end end
  p.nextId = Num(t.nextId, 1)
  -- the .toc fields (plain values only)
  if type(t.toc) == "table" then
    p.toc = {}
    for k, v in pairs(t.toc) do
      if type(k) == "string" and TOC_BY_KEY[k] and (type(v) == "string" or type(v) == "number" or type(v) == "boolean") then p.toc[k] = v end
    end
  end
  -- the file layout (split into files): paths are checked, anything odd is dropped
  if type(t.files) == "table" and CleanFilePath then
    local f = { split = t.files.split == true or nil }
    if type(t.files.main) == "string" then f.main = CleanFilePath(t.files.main, nil) end
    if type(t.files.logic) == "string" then f.logic = CleanFilePath(t.files.logic, nil) end
    if type(t.files.roots) == "table" then
      f.roots = {}
      for id, path in pairs(t.files.roots) do
        if type(id) == "number" and type(path) == "string" then f.roots[id] = CleanFilePath(path, nil) end
      end
    end
    p.files = f
  end
  -- the logic (boxes and cables), checked by the logic editor
  if type(t.graph) == "table" and CleanGraph then p.graph = CleanGraph(t.graph) end
  -- parents and children must agree; anything orphaned goes on the screen
  local seen = {}
  local function Claim(list, parentId)
    local out = {}
    for _, id in ipairs(list) do
      local n = p.nodes[id]
      if n and not seen[id] then
        seen[id] = true
        n.parent = parentId
        out[#out + 1] = id
      end
    end
    return out
  end
  p.roots = Claim(p.roots, nil)
  local queue = {}
  for _, id in ipairs(p.roots) do queue[#queue + 1] = id end
  local i = 1
  while queue[i] do
    local n = p.nodes[queue[i]]
    n.children = Claim(n.children, n.id)
    for _, c in ipairs(n.children) do queue[#queue + 1] = c end
    i = i + 1
  end
  for id, n in pairs(p.nodes) do
    if not seen[id] then n.parent = nil; p.roots[#p.roots + 1] = id; seen[id] = true end
  end
  for _, n in pairs(p.nodes) do
    if n.anchor.rel and not (p.nodes[n.anchor.rel] and p.nodes[n.anchor.rel].parent == n.parent) then n.anchor.rel = nil end
  end
  FixProject(p)
  return p, count
end

---Reads pasted text into a design table. Returns project table, element count, or nil, error.
function ParseDesign(text)
  local body, err = FindDesign(text)
  if not body then return nil, err end
  local t, perr = Deserialize(body)
  if not t then return nil, "Couldn't read the design: " .. tostring(perr) end
  return CleanDesign(t)
end

---Import pasted text as a new project (opened). Returns name or nil, error.
function ImportDesign(text, asName)
  local p, count = ParseDesign(text)
  if not p then return nil, count end
  local name = CreateProject(asName or p.name, p)
  return name, count
end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Import.lua"] = VERSION
