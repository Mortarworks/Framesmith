-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: Core/Util.lua
-- Helpers: fuzzy search, Lua string quoting, and a table writer + reader for designs. The reader
-- only understands plain table text (strings, numbers, true/false, nested tables): imported text
-- is never run as code.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

-- Fuzzy match: the letters of q in order in name. Lower is better, nil = no match.
function FuzzyScore(name, q)
  local lname = tostring(name):lower()
  q = tostring(q or ""):lower()
  if q == "" then return 0 end
  local start = lname:find(q, 1, true)
  if start then return start end
  local pos, score, last = 0, 100, 0
  for c in q:gsub("%s+", ""):gmatch(".") do
    local at = lname:find(c, pos + 1, true)
    if not at then return nil end
    score = score + (at - last)
    last, pos = at, at
  end
  return score
end

function CountKeys(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

------------------------------------------------------------------------
-- Lua text
------------------------------------------------------------------------
local ESC = { ["\\"] = "\\\\", ['"'] = '\\"', ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
---A Lua string literal for any text: quotes, backslashes, new lines and control characters escaped.
function Quote(s)
  s = tostring(s == nil and "" or s)
  return '"' .. s:gsub('[%c"\\]', function(c) return ESC[c] or ("\\%03d"):format(c:byte()) end) .. '"'
end

local KEYWORDS = {}
for w in ("and break do else elseif end false for function if in local nil not or repeat return then true until while goto")
  :gmatch("%a+") do KEYWORDS[w] = true end
function IsIdentifier(s)
  return type(s) == "string" and s:match("^[%a_][%w_]*$") ~= nil and not KEYWORDS[s]
end

---A Lua variable name from anything ("Close button" -> closeButton).
function VarName(s, fallback)
  s = tostring(s or ""):gsub("[^%w%s_]", " ")
  local out = ""
  for word in s:gmatch("[%w_]+") do
    if out == "" then out = word:sub(1, 1):lower() .. word:sub(2)
    else out = out .. word:sub(1, 1):upper() .. word:sub(2) end
  end
  if out == "" or not out:match("^[%a_]") then out = (fallback or "widget") .. out end
  if KEYWORDS[out] then out = out .. "_" end
  return out
end

---A name usable as a global frame name or addon folder ("My Window" -> MyWindow).
function TitleName(s, fallback)
  local v = VarName(s, fallback)
  return v:sub(1, 1):upper() .. v:sub(2)
end

local function SortedKeys(t)
  local nums, strs = {}, {}
  for k in pairs(t) do
    if type(k) == "number" then nums[#nums + 1] = k elseif type(k) == "string" then strs[#strs + 1] = k end
  end
  table.sort(nums)
  table.sort(strs)
  return nums, strs
end

local function Num(v)
  if v == math.floor(v) and math.abs(v) < 2 ^ 31 then return ("%d"):format(v) end
  local s = ("%.4f"):format(v):gsub("0+$", ""):gsub("%.$", "")
  return s
end

---Writes a table as Lua table text. indent = nil: one line.
function Serialize(v, indent, depth)
  depth = depth or 0
  local t = type(v)
  if t == "string" then return Quote(v) end
  if t == "number" then return Num(v) end
  if t == "boolean" then return tostring(v) end
  if t ~= "table" then return "nil" end
  if depth > 40 then return "{}" end
  local nums, strs = SortedKeys(v)
  local parts, n = {}, #v
  local inArray = {}
  for i = 1, n do
    if v[i] ~= nil then parts[#parts + 1] = Serialize(v[i], indent, depth + 1); inArray[i] = true end
  end
  for _, k in ipairs(nums) do
    if not inArray[k] and type(v[k]) ~= "function" then parts[#parts + 1] = "[" .. Num(k) .. "] = " .. Serialize(v[k], indent, depth + 1) end
  end
  for _, k in ipairs(strs) do
    local x = v[k]
    if type(x) ~= "function" and type(x) ~= "userdata" then
      parts[#parts + 1] = (IsIdentifier(k) and k or ("[" .. Quote(k) .. "]")) .. " = " .. Serialize(x, indent, depth + 1)
    end
  end
  if #parts == 0 then return "{}" end
  if not indent then return "{ " .. table.concat(parts, ", ") .. " }" end
  local pad = indent:rep(depth + 1)
  return "{\n" .. pad .. table.concat(parts, ",\n" .. pad) .. "\n" .. indent:rep(depth) .. "}"
end

------------------------------------------------------------------------
-- Reading table text back (no code runs)
------------------------------------------------------------------------
local UNESC = { n = "\n", t = "\t", r = "\r", a = "\a", b = "\b", f = "\f", v = "\v", ["\\"] = "\\", ['"'] = '"', ["'"] = "'", ["\n"] = "\n" }

---Reads Lua table text written by Serialize (or by hand). Returns value or nil, error.
function Deserialize(text)
  if type(text) ~= "string" then return nil, "no text" end
  if #text > 2000000 then return nil, "too long" end
  local pos, len = 1, #text
  local function Fail(msg) error({ msg = msg .. " (at character " .. pos .. ")" }, 0) end
  local function Skip()
    while pos <= len do
      local c = text:sub(pos, pos)
      if c:match("%s") then pos = pos + 1
      elseif text:sub(pos, pos + 1) == "--" then
        local e = text:find("\n", pos, true)
        pos = e and e + 1 or len + 1
      else break end
    end
  end
  local Value
  local function String()
    local q = text:sub(pos, pos)
    pos = pos + 1
    local out = {}
    while true do
      if pos > len then Fail("unfinished text") end
      local c = text:sub(pos, pos)
      if c == q then pos = pos + 1; break end
      if c == "\n" then Fail("new line inside text") end
      if c == "\\" then
        local n = text:sub(pos + 1, pos + 1)
        local digits = text:match("^%d%d?%d?", pos + 1)
        if digits then
          local code = tonumber(digits)
          if code > 255 then Fail("bad escape") end
          out[#out + 1] = string.char(code)
          pos = pos + 1 + #digits
        elseif UNESC[n] then
          out[#out + 1] = UNESC[n]
          pos = pos + 2
        else Fail("bad escape") end
      else
        out[#out + 1] = c
        pos = pos + 1
      end
    end
    return table.concat(out)
  end
  local function Number()
    local s = text:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos) or text:match("^-?%.%d+", pos)
    if not s or s == "" or s == "-" then Fail("bad number") end
    local v = tonumber(s)
    if not v then Fail("bad number") end
    pos = pos + #s
    return v
  end
  local depthNow = 0
  local function Table()
    pos = pos + 1
    depthNow = depthNow + 1
    if depthNow > 40 then Fail("too deep") end
    local t, n = {}, 0
    while true do
      Skip()
      local c = text:sub(pos, pos)
      if c == "}" then pos = pos + 1; break end
      if pos > len then Fail("unfinished table") end
      local key
      if c == "[" then
        pos = pos + 1
        Skip()
        key = Value()
        Skip()
        if text:sub(pos, pos) ~= "]" then Fail("expected ]") end
        pos = pos + 1
        Skip()
        if text:sub(pos, pos) ~= "=" then Fail("expected =") end
        pos = pos + 1
      else
        local id = text:match("^[%a_][%w_]*", pos)
        if id and id ~= "true" and id ~= "false" and id ~= "nil" then
          local after = pos + #id
          local p2 = after
          while text:sub(p2, p2):match("%s") do p2 = p2 + 1 end
          if text:sub(p2, p2) == "=" and text:sub(p2 + 1, p2 + 1) ~= "=" then
            key = id
            pos = p2 + 1
          end
        end
      end
      Skip()
      local v = Value()
      if key == nil then n = n + 1; t[n] = v
      elseif type(key) == "string" or type(key) == "number" then t[key] = v
      else Fail("bad key") end
      Skip()
      local sep = text:sub(pos, pos)
      if sep == "," or sep == ";" then pos = pos + 1
      elseif sep ~= "}" then Fail("expected , or }") end
    end
    depthNow = depthNow - 1
    return t
  end
  Value = function()
    Skip()
    local c = text:sub(pos, pos)
    if c == "{" then return Table() end
    if c == '"' or c == "'" then return String() end
    if c:match("[%d%-%.]") then return Number() end
    for _, w in ipairs({ "true", "false", "nil" }) do
      if text:sub(pos, pos + #w - 1) == w and not text:sub(pos + #w, pos + #w):match("[%w_]") then
        pos = pos + #w
        if w == "true" then return true elseif w == "false" then return false end
        return nil
      end
    end
    Fail("unexpected '" .. c .. "'")
  end
  local ok, result = pcall(function()
    local v = Value()
    Skip()
    if pos <= len then Fail("extra text after the table") end
    return v
  end)
  if ok then return result end
  return nil, type(result) == "table" and result.msg or tostring(result)
end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Util.lua"] = VERSION
