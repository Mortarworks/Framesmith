-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: Core/Lint.lua
-- Lua for the code window: a tokenizer, syntax colors, the compile check (the game's loadstring
-- compiles without running anything) and lint warnings: globals you set by accident, names the
-- game doesn't have, locals you never use, locals hiding another one, frames never placed.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local KEYWORDS = {}
for w in ("and break do else elseif end false for function goto if in local nil not or repeat return then true until while")
  :gmatch("%a+") do KEYWORDS[w] = true end
LUA_KEYWORDS = KEYWORDS

---Splits code into tokens: { kind, text, line, s, e } with kind name, keyword, string, number,
---comment, op, space, newline. Never fails: anything odd becomes an "op" token.
function Tokenize(code)
  local toks, pos, len, line = {}, 1, #code, 1
  local function Add(kind, s, e)
    local text = code:sub(s, e)
    toks[#toks + 1] = { kind = kind, text = text, line = line, s = s, e = e }
    for _ in text:gmatch("\n") do line = line + 1 end
  end
  while pos <= len do
    local c = code:sub(pos, pos)
    if c == "\n" then
      Add("newline", pos, pos); pos = pos + 1
    elseif c:match("%s") then
      local e = code:find("[^ \t\r\f\v]", pos) or len + 1
      Add("space", pos, e - 1); pos = e
    elseif code:sub(pos, pos + 1) == "--" then
      local eq = code:match("^%-%-%[(=*)%[", pos)
      local e
      if eq then
        local _, close = code:find("]" .. eq .. "]", pos, true)
        e = close or len
      else
        e = (code:find("\n", pos, true) or len + 1) - 1
      end
      Add("comment", pos, e); pos = e + 1
    elseif c == "[" and code:match("^%[=*%[", pos) then
      local eq = code:match("^%[(=*)%[", pos)
      local _, close = code:find("]" .. eq .. "]", pos, true)
      local e = close or len
      Add("string", pos, e); pos = e + 1
    elseif c == '"' or c == "'" then
      local e = pos + 1
      while e <= len do
        local ch = code:sub(e, e)
        if ch == "\\" then e = e + 2
        elseif ch == c or ch == "\n" then break
        else e = e + 1 end
      end
      if code:sub(e, e) == "\n" then e = e - 1 end
      Add("string", pos, math.min(e, len)); pos = math.min(e, len) + 1
    elseif c:match("%d") or (c == "." and code:sub(pos + 1, pos + 1):match("%d")) then
      local e = code:match("^0[xX]%x*()", pos) or code:match("^%d*%.?%d*[eE][-+]?%d+()", pos) or code:match("^%d*%.?%d*()", pos)
      Add("number", pos, e - 1); pos = e
    elseif c:match("[%a_]") then
      local e = code:match("^[%w_]*()", pos)
      local word = code:sub(pos, e - 1)
      Add(KEYWORDS[word] and "keyword" or "name", pos, e - 1); pos = e
    else
      local three, two = code:sub(pos, pos + 2), code:sub(pos, pos + 1)
      local n = (three == "...") and 3 or (two == "==" or two == "~=" or two == "<=" or two == ">=" or two == ".." or two == "::") and 2 or 1
      Add("op", pos, pos + n - 1); pos = pos + n
    end
  end
  return toks
end

------------------------------------------------------------------------
-- Colors (for the code window). The text keeps every character; | is doubled so the game
-- shows it as a | and not as a color code.
------------------------------------------------------------------------
CODE_COLORS = {
  keyword = "ff569cd6", string = "ffce9178", number = "ffb5cea8", comment = "ff6a9955",
  global = "ffdcdcaa", unknown = "fff44747", name = "ffd4d4d4", op = "ffd4d4d4", field = "ff9cdcfe",
}

function Colorize(code, info)
  local out = {}
  local toks = Tokenize(code)
  for i, t in ipairs(toks) do
    local text = t.text:gsub("|", "||")
    local color
    if t.kind == "name" then
      local prev = toks[i - 1]
      local k = info and info.kinds and info.kinds[i]
      if prev and prev.kind == "op" and (prev.text == "." or prev.text == ":") then color = CODE_COLORS.field
      elseif k == "unknown" then color = CODE_COLORS.unknown
      elseif k == "global" then color = CODE_COLORS.global
      else color = CODE_COLORS.name end
    elseif t.kind == "newline" or t.kind == "space" then
      color = nil
    else
      color = CODE_COLORS[t.kind]
    end
    if color and text ~= "" then
      -- color codes don't carry over new lines in a font string: color each line
      text = text:gsub("([^\n]+)", "|c" .. color .. "%1|r")
    end
    out[#out + 1] = text
  end
  return table.concat(out)
end

------------------------------------------------------------------------
-- The compile check: syntax only, nothing runs
------------------------------------------------------------------------
local compile = loadstring or load
---Returns nil when it compiles, else line, message
function CompileCheck(code)
  local fn, err = compile(code, "=code")
  if fn then return nil end
  err = tostring(err)
  local line, msg = err:match("^code:(%d+):%s*(.*)$")
  if not line then line, msg = err:match(":(%d+):%s*(.*)$") end
  return tonumber(line) or 1, msg or err
end

------------------------------------------------------------------------
-- Lint
------------------------------------------------------------------------
-- Globals the code may set on purpose (slash commands, saved data, key bindings)
local function Intentional(name)
  return name:match("^SLASH_") or name:match("^BINDING_") or name:match("DB$") or name:match("DB%d*$")
end

-- Names Lua or the game always has, even when _G can't be asked (the mock)
local BUILTIN = {}
for w in ("_G _VERSION assert collectgarbage error getmetatable ipairs next pairs pcall print rawequal rawget rawset select setmetatable tonumber tostring type unpack xpcall string table math coroutine os bit loadstring load setfenv getfenv debugstack strsplit strjoin strtrim tinsert tremove wipe format date time self arg")
  :gmatch("[%w_]+") do BUILTIN[w] = true end

---Lints code. Returns { problems = { {line, level ("error"|"warning"|"info"), text} }, kinds =
---{[token index] = "global"|"unknown"} } (kinds colors global names in the window).
function LintCode(code, opts)
  opts = opts or {}
  local result = { problems = {}, kinds = {} }
  local function Add(line, level, text) result.problems[#result.problems + 1] = { line = line, level = level, text = text } end
  local errLine, errMsg = CompileCheck(code)
  if errLine then Add(errLine, "error", errMsg) end

  local toks = Tokenize(code)
  -- only the tokens that matter (spaces, new lines and comments out)
  local t = {}
  for i, x in ipairs(toks) do
    if x.kind ~= "space" and x.kind ~= "newline" and x.kind ~= "comment" then x.index = i; t[#t + 1] = x end
  end

  local scopes = { { vars = {}, kind = "main" } }
  local declared = {} -- every local: { name, line, used, scope }
  local setGlobals, readGlobals = {}, {}
  local function Top() return scopes[#scopes] end
  local function Find(name)
    for i = #scopes, 1, -1 do
      local v = scopes[i].vars[name]
      if v then return v end
    end
  end
  local function Declare(name, line)
    if name == "_" or name == "..." then return { name = name, line = line } end
    local outer = Find(name)
    if outer and opts.shadow ~= false and name ~= "self" then
      Add(line, "info", ("local %s hides the one from line %d"):format(name, outer.line))
    end
    local v = { name = name, line = line, used = false }
    Top().vars[name] = v
    declared[#declared + 1] = v
    return v
  end
  local brackets = {}
  -- a function body starts with no open brackets (it may sit inside a call's parentheses)
  local function Push(kind)
    local s = { vars = {}, kind = kind }
    if kind == "function" then s.savedBrackets = brackets; brackets = {} end
    scopes[#scopes + 1] = s
  end
  local function Pop()
    if #scopes > 1 then
      local s = table.remove(scopes)
      if s.savedBrackets then brackets = s.savedBrackets end
    end
  end

  local pendingLocals -- names of "local a, b =" waiting for the end of the expression
  local i = 1
  local function Tok(k) return t[k] end
  local function IsOp(x, s) return x and x.kind == "op" and x.text == s end
  local function IsKw(x, s) return x and x.kind == "keyword" and x.text == s end

  -- function parameters: from "(" to ")"
  local function Params(k, withSelf)
    Push("function")
    if withSelf then Declare("self", t[k] and t[k].line or 1).used = true end
    if not IsOp(t[k], "(") then return k end
    k = k + 1
    while t[k] and not IsOp(t[k], ")") do
      if t[k].kind == "name" then Declare(t[k].text, t[k].line).used = true end
      k = k + 1
    end
    return k + 1
  end

  while i <= #t do
    local x = t[i]
    if x.kind == "keyword" then
      local w = x.text
      if w == "local" and IsKw(t[i + 1], "function") then
        local nameTok = t[i + 2]
        if nameTok and nameTok.kind == "name" then Declare(nameTok.text, nameTok.line) end
        i = Params(i + 3, false)
      elseif w == "local" then
        -- local a, b, c = ...: they exist after the expression (the next statement)
        local k = i + 1
        local names = {}
        while t[k] and t[k].kind == "name" do
          names[#names + 1] = t[k]
          k = k + 1
          if IsOp(t[k], "<") then k = k + 3 end -- attributes (<const>)
          if IsOp(t[k], ",") then k = k + 1 else break end
        end
        if IsOp(t[k], "=") then
          pendingLocals = { names = names, depth = #brackets, scope = #scopes }
          -- a CreateFrame on the right: remember it to see if it's ever placed
          local a, b, c = t[k + 1], t[k + 2], t[k + 3]
          local makesFrame = (a and a.kind == "name" and a.text == "CreateFrame")
            or (b and IsOp(b, ":") and c and (c.text == "CreateTexture" or c.text == "CreateFontString"))
          if makesFrame then
            result.frames = result.frames or {}
            if names[1] then result.frames[#result.frames + 1] = { name = names[1].text, line = names[1].line } end
          end
        else
          for _, n in ipairs(names) do Declare(n.text, n.line) end
        end
        i = k
      elseif w == "function" then
        -- function a.b:c(...) / function name(...) / function(...)
        local k = i + 1
        local withSelf = false
        if t[k] and t[k].kind == "name" then
          local first = t[k]
          local isField = IsOp(t[k + 1], ".") or IsOp(t[k + 1], ":")
          if not isField then
            if not Find(first.text) then
              setGlobals[first.text] = setGlobals[first.text] or first.line
              if not Intentional(first.text) and opts.globals ~= false then
                Add(first.line, "warning", ("function %s is a global (make it local, or put it in a table)"):format(first.text))
              end
            else
              Find(first.text).used = true
            end
          else
            local v = Find(first.text)
            if v then v.used = true elseif not BUILTIN[first.text] then readGlobals[first.text] = readGlobals[first.text] or { line = first.line, index = first.index } end
          end
          while t[k] and (t[k].kind == "name" or IsOp(t[k], ".") or IsOp(t[k], ":")) do
            if IsOp(t[k], ":") then withSelf = true end
            k = k + 1
          end
        end
        i = Params(k, withSelf)
      elseif w == "for" then
        Push("for")
        Top().expectDo = true
        local k = i + 1
        while t[k] and not IsKw(t[k], "in") and not IsOp(t[k], "=") do
          if t[k].kind == "name" then Declare(t[k].text, t[k].line).used = true end
          k = k + 1
        end
        i = k
      elseif w == "while" then
        Push("while")
        Top().expectDo = true
        i = i + 1
      elseif w == "do" then
        if Top().expectDo then Top().expectDo = nil else Push("do") end
        i = i + 1
      elseif w == "if" then
        Push("if"); i = i + 1
      elseif w == "elseif" or w == "else" then
        Pop(); Push("if"); i = i + 1
      elseif w == "repeat" then
        Push("repeat"); i = i + 1
      elseif w == "until" or w == "end" then
        Pop(); i = i + 1
      else
        i = i + 1
      end
    elseif x.kind == "op" then
      local s = x.text
      if s == "(" or s == "[" or s == "{" then brackets[#brackets + 1] = s
      elseif s == ")" or s == "]" or s == "}" then brackets[#brackets] = nil end
      i = i + 1
    elseif x.kind == "name" then
      local prev, nextT = t[i - 1], t[i + 1]
      local isField = prev and (IsOp(prev, ".") or IsOp(prev, ":"))
      local isKey = brackets[#brackets] == "{" and IsOp(nextT, "=") and prev and (IsOp(prev, "{") or IsOp(prev, ",") or IsOp(prev, ";"))
      local isLabel = (prev and IsOp(prev, "::")) or (prev and IsKw(prev, "goto"))
      if not (isField or isKey or isLabel) then
        local v = Find(x.text)
        local assigning = IsOp(nextT, "=") and #brackets == 0
        if v then
          if not assigning then v.used = true end
        elseif assigning then
          setGlobals[x.text] = setGlobals[x.text] or x.line
          result.kinds[x.index] = "global"
          if not Intentional(x.text) and opts.globals ~= false then
            Add(x.line, "warning", ("%s = sets a global (forgot local?)"):format(x.text))
          end
        elseif not BUILTIN[x.text] then
          readGlobals[x.text] = readGlobals[x.text] or { line = x.line, index = x.index }
          result.kinds[x.index] = "global"
        else
          result.kinds[x.index] = "global"
        end
      end
      i = i + 1
    else
      i = i + 1
    end
    -- "local a, b = expr": the names exist once the expression is done (next statement start)
    -- (only back in the scope it was written in: a function inside the expression, like a
    -- callback passed to a call, has its own brackets and statements)
    if pendingLocals and #scopes == pendingLocals.scope and #brackets <= pendingLocals.depth then
      local nx = t[i]
      local nextStarts = not nx or (nx.kind == "keyword" and (nx.text == "local" or nx.text == "if" or nx.text == "for" or nx.text == "while"
        or nx.text == "return" or nx.text == "end" or nx.text == "do" or nx.text == "repeat" or nx.text == "until"
        or nx.text == "else" or nx.text == "elseif" or nx.text == "break"))
        or (nx.kind == "name" and t[i - 1] and (t[i - 1].kind == "name" or IsOp(t[i - 1], ")") or IsOp(t[i - 1], "]") or IsOp(t[i - 1], "}")
          or t[i - 1].kind == "string" or t[i - 1].kind == "number" or IsKw(t[i - 1], "end") or IsKw(t[i - 1], "true") or IsKw(t[i - 1], "false") or IsKw(t[i - 1], "nil")))
      if nextStarts then
        for _, n in ipairs(pendingLocals.names) do Declare(n.text, n.line) end
        pendingLocals = nil
      end
    end
  end
  if pendingLocals then for _, n in ipairs(pendingLocals.names) do Declare(n.text, n.line) end end

  -- names the game doesn't have (and the code never sets)
  LOAD_LATER = LOAD_LATER or { AuctionHouseFrame = true, MerchantFrame = true, MailFrame = true, ProfessionsFrame = true, GuildBankFrame = true }
  if opts.unknown ~= false then
    local names = {}
    for name in pairs(readGlobals) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
      local r = readGlobals[name]
      -- windows the game loads later (the Auction House) count as there
      local exists = rawget(_G, name) ~= nil or (ns.env and rawget(ns.env, name) ~= nil) or LOAD_LATER[name]
      if not exists and not setGlobals[name] and not name:match("^C_") then
        result.kinds[r.index] = "unknown"
        Add(r.line, "warning", ("%s isn't in the game (typo, or set somewhere else?)"):format(name))
      end
    end
  end
  if opts.unused ~= false then
    for _, v in ipairs(declared) do
      if not v.used and v.name ~= "self" and not v.name:match("^_") then
        Add(v.line, "info", ("local %s is never used"):format(v.name))
      end
    end
  end
  -- frames made but never given a spot (they won't show)
  if opts.frames ~= false then
    for _, f in ipairs(result.frames or {}) do
      local pat = f.name:gsub("%p", "%%%0")
      -- frames only used for events (RegisterEvent / OnEvent) don't need a spot
      local eventsOnly = code:find(pat .. ":RegisterEvent", 1) or code:find(pat .. ":SetScript%(%s*\"OnEvent\"", 1)
      -- a function that makes it and gives it back: the caller places it
      local returned = code:find("return%s+" .. pat .. "%f[^%w_]")
      if not eventsOnly and not returned and not (code:find(pat .. ":SetPoint", 1) or code:find(pat .. ":SetAllPoints", 1)) then
        Add(f.line, "warning", ("%s is never placed (no SetPoint / SetAllPoints): it won't show"):format(f.name))
      end
    end
  end
  table.sort(result.problems, function(a, b)
    if a.line ~= b.line then return a.line < b.line end
    return a.level == "error"
  end)
  return result
end

------------------------------------------------------------------------
-- Run (only when you click Run): errors come back with their line
------------------------------------------------------------------------
function RunCode(code, addonName)
  local fn, err = compile(code, "=code")
  if not fn then return false, CompileCheck(code) end
  local where, msg
  local ok = xpcall(function() fn(addonName or "FramesmithRun", {}) end, function(e)
    e = tostring(e)
    where, msg = e:match("^code:(%d+):%s*(.*)$")
    if not where then msg = e end
    return e
  end)
  if ok then return true end
  return false, tonumber(where), msg
end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Lint.lua"] = VERSION
