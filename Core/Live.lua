-- Framesmith by generalwrex. Created 2026-12-03.
-- Read the LICENSE file before using any of this code.
-- Framesmith: Core/Live.lua
-- Run it live (/fsm live, File > Run it live): the project's exported code runs right now, as
-- your addon will, without /reload. Its saved data goes to a test table in Framesmith's own saved
-- data (not the real addon's), and everything it starts is tracked so Stop takes it all away
-- again: its frames hide and stop listening, its timers stop, its slash commands go. Run again
-- after a change swaps in a fresh copy.
-- Also here: what changed since the last export, and the publishing files (.pkgmeta, the release
-- workflow, a README and CHANGELOG to start from).

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local live -- { name, frames, tickers, slashes, gen }
local gen = 0

function LiveRunning() return live and live.name end

---Stop the live copy: its frames hide and go quiet, timers stop, slash commands go
function StopLive(quiet)
  if not live then return end
  for _, f in ipairs(live.frames) do
    pcall(function()
      if f.UnregisterAllEvents then f:UnregisterAllEvents() end
      if f.SetScript and f.HasScript and f:HasScript("OnUpdate") then f:SetScript("OnUpdate", nil) end
      if f.Hide then f:Hide() end
    end)
  end
  for _, t in ipairs(live.tickers) do if t.Cancel then pcall(t.Cancel, t) end end
  for key in pairs(live.slashes) do
    SlashCmdList[key] = nil
    for i = 1, 9 do
      local cmd = _G["SLASH_" .. key .. i]
      if cmd then
        if hash_SlashCmdList then hash_SlashCmdList[tostring(cmd):upper()] = nil end
        _G["SLASH_" .. key .. i] = nil
      end
    end
  end
  if not quiet then Print("Stopped the live copy of " .. live.name .. ".") end
  live = nil
  if LiveBar then LiveBar(false) end
end

---Run the project's code live. Returns true, or false and the error.
function RunLive(p)
  p = p or project
  if not p then return false, "no project" end
  if InCombatLockdown() then Print("After combat.") return false, "combat" end
  StopLive(true)
  gen = gen + 1
  local myGen = gen
  live = { name = p.name, frames = {}, tickers = {}, slashes = {}, gen = myGen }
  local run = live
  -- its saved data: a test table that's kept between runs (not the real addon's)
  db.liveSaved = db.liveSaved or {}
  db.liveSaved[p.name] = db.liveSaved[p.name] or {}
  local savedName = SavedVarName(p)
  local savedTable = db.liveSaved[p.name]
  -- what it makes and starts, written down so Stop can undo it
  local function Track(f) run.frames[#run.frames + 1] = f return f end
  local timer = {
    After = function(s, fn) C_Timer.After(s, function() if live and live.gen == myGen then fn() end end) end,
    NewTicker = function(s, fn, n) local t = C_Timer.NewTicker(s, fn, n) run.tickers[#run.tickers + 1] = t return t end,
    NewTimer = function(s, fn) local t = C_Timer.NewTimer(s, fn) run.tickers[#run.tickers + 1] = t return t end,
  }
  setmetatable(timer, { __index = C_Timer })
  local env = setmetatable({}, {
    __index = function(_, k)
      if k == savedName then return savedTable end
      if k == "C_Timer" then return timer end
      if k == "CreateFrame" then return function(...) return Track(CreateFrame(...)) end end
      return _G[k]
    end,
    __newindex = function(_, k, v)
      if k == savedName then savedTable = v; db.liveSaved[p.name] = v return end
      local key = type(k) == "string" and k:match("^SLASH_(.-)%d+$")
      if key then run.slashes[key] = true end
      _G[k] = v
    end,
  })
  local fnName = "Create" .. TitleName(p.name, "Design")
  local ok, code = pcall(ExportLua, p, { style = "function", noCall = true, design = false, fnName = fnName })
  if not ok then StopLive(true) return false, code end
  code = code .. "\nreturn " .. fnName .. "()\n"
  local fn, err
  if _VERSION == "Lua 5.1" then
    fn, err = (loadstring or load)(code, "=" .. p.name)
    if fn then setfenv(fn, env) end
  else
    fn, err = load(code, "=" .. p.name, "t", env)
  end
  if not fn then StopLive(true) return false, err end
  local ran, res = pcall(fn)
  if not ran then StopLive(true) return false, res end
  -- the slash commands it registered (SlashCmdList entries) go on Stop too
  for k in pairs(SlashCmdList) do if type(k) == "string" and run.slashes[k] == nil and _G["SLASH_" .. k .. "1"] and run.slashes[k] then run.slashes[k] = true end end
  live.ui = res
  if LiveBar then LiveBar(true) end
  return true
end

------------------------------------------------------------------------
-- What changed since the last export
------------------------------------------------------------------------
---Remember the project as exported now (Export, Save for the companion, Mark as exported)
function MarkExported(p)
  p = p or project
  if not p then return end
  p.lastExport = { nodes = CopyDeep(p.nodes), toc = CopyDeep(p.toc), graph = CopyDeep(p.graph), at = time() }
end

local function Same(a, b)
  if type(a) ~= type(b) then return false end
  if type(a) ~= "table" then return a == b end
  for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

---The changes since the last export: { { what, text, id } }; nil when it was never exported
function DesignChanges(p)
  p = p or project
  local old = p and p.lastExport
  if not old then return nil end
  local out = {}
  local function Add(what, text, id) out[#out + 1] = { what = what, text = text, id = id } end
  for id, n in pairs(p.nodes) do
    local o = old.nodes[id]
    if not o then Add("added", n.name .. " (" .. TYPES[n.type].label .. ")", id)
    else
      local bits = {}
      if o.name ~= n.name then bits[#bits + 1] = "renamed from " .. tostring(o.name) end
      if (o.w or 0) ~= (n.w or 0) or (o.h or 0) ~= (n.h or 0) then bits[#bits + 1] = "size" end
      if not Same(o.anchor or {}, n.anchor or {}) or o.parent ~= n.parent or o.fill ~= n.fill then bits[#bits + 1] = "place" end
      for k, v in pairs(n.props or {}) do if not Same(v, (o.props or {})[k]) then bits[#bits + 1] = k end end
      for k in pairs(o.props or {}) do if (n.props or {})[k] == nil then bits[#bits + 1] = k end end
      if o.hidden ~= n.hidden then bits[#bits + 1] = "hidden" end
      if #bits > 0 then Add("changed", n.name .. ": " .. table.concat(bits, ", "), id) end
    end
  end
  for id, o in pairs(old.nodes) do if not p.nodes[id] then Add("removed", tostring(o.name), nil) end end
  local gNew, gOld = (p.graph and p.graph.boxes) or {}, (old.graph and old.graph.boxes) or {}
  local added, removed, changed = 0, 0, 0
  for id, b in pairs(gNew) do
    if not gOld[id] then added = added + 1 elseif not Same(b.v, gOld[id].v) or b.kind ~= gOld[id].kind then changed = changed + 1 end
  end
  for id in pairs(gOld) do if not gNew[id] then removed = removed + 1 end end
  if not Same((p.graph and p.graph.links) or {}, (old.graph and old.graph.links) or {}) and added + removed + changed == 0 then changed = changed + 1 end
  if added + removed + changed > 0 then
    Add("logic", ("Logic: %d added, %d removed, %d changed"):format(added, removed, changed), nil)
  end
  local tocBits = {}
  for k, v in pairs(p.toc or {}) do if not Same(v, (old.toc or {})[k]) then tocBits[#tocBits + 1] = k end end
  for k in pairs(old.toc or {}) do if (p.toc or {})[k] == nil then tocBits[#tocBits + 1] = k end end
  if #tocBits > 0 then table.sort(tocBits); Add("toc", ".toc: " .. table.concat(tocBits, ", "), nil) end
  table.sort(out, function(a, b) if a.what ~= b.what then return a.what < b.what end return a.text < b.text end)
  return out
end

------------------------------------------------------------------------
-- Publishing: the files a CurseForge / GitHub release needs
------------------------------------------------------------------------
---{ [path] = text } for .pkgmeta, the GitHub release workflow, README.md, CHANGELOG.md
function PublishFiles(p)
  p = p or project
  local folder = TocValue(p, "Folder")
  local title = TocValue(p, "Title") or p.name
  local files = {}
  files[".pkgmeta"] = table.concat({
    "package-as: " .. folder,
    "",
    "ignore:",
    "  - Design.lua",
    "  - README.md",
    "  - .github",
    "",
  }, "\n")
  files[".github/workflows/release.yml"] = table.concat({
    "# Push a tag like v1.0.0 and this builds the zip and uploads it to CurseForge",
    "# (add your CurseForge API key as the repository secret CF_API_KEY first).",
    "name: Package and release",
    "on:",
    "  push:",
    "    tags:",
    "      - \"v*\"",
    "jobs:",
    "  release:",
    "    runs-on: ubuntu-latest",
    "    env:",
    "      CF_API_KEY: ${{ secrets.CF_API_KEY }}",
    "      GITHUB_OAUTH: ${{ secrets.GITHUB_TOKEN }}",
    "    steps:",
    "      - uses: actions/checkout@v4",
    "        with:",
    "          fetch-depth: 0",
    "      - uses: BigWigsMods/packager@v2",
    "",
  }, "\n")
  local slash = TocValue(p, "Slash") or ""
  files["README.md"] = table.concat({
    "# " .. title,
    "",
    tostring(TocValue(p, "Notes") or ""),
    "",
    slash ~= "" and ("Type `" .. slash .. "` to show or hide it.") or "",
    "",
    "Made with Framesmith.",
    "",
  }, "\n")
  files["CHANGELOG.md"] = table.concat({
    "# " .. title .. " changelog",
    "",
    "## " .. tostring(TocValue(p, "Version") or "1.0.0"):gsub("@project%-version@", "1.0.0"),
    "",
    "- First version.",
    "",
  }, "\n")
  if (TocValue(p, "X-Curse-Project-ID") or "") == "" then
    files["CURSEFORGE.txt"] = "Put your CurseForge project ID in the .toc (## X-Curse-Project-ID) so the packager knows where to upload.\n"
  end
  return files
end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Live.lua"] = VERSION
