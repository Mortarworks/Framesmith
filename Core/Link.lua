-- Framesmith by generalwrex. Created 2026-12-04.
-- Read the LICENSE file before using any of this code.
-- Framesmith: Core/Link.lua
-- A tiny two-way link with Framesmith Companion (the optional Windows program). The game can't
-- talk to programs, so each side leaves messages in a file the other one reads:
--   Companion -> game: Inbox.lua in this addon's folder (the toc loads it), table FramesmithLink:
--     { app = "Framesmith Companion", version = "0.4.2", at = <when it last ran>, ack = <last id of
--       ours it read>, msgs = { { id = 1, kind = "wrote", at = <time>, data = { folder = "X" } }, ... } }
--   Game -> Companion: our saved data, FramesmithDB.link = { seq, ack, out = { messages like above } }.
-- The game reads Inbox.lua when the UI loads and writes saved data at /reload or logout, so a
-- message arrives on the other side at the next /reload. Every message has a number: each side
-- remembers the last number it handled (ack), so nothing is handled twice, and drops what the
-- other side has acked. Data is flat: strings, numbers and true/false only.
--   LinkSend(kind, data, replace)  queue a message for the companion (replace = drop older ones of that kind)
--   LinkOn(kind, fn)               fn(data, msg) for each new message of that kind from the companion
--   Companion()                    what the companion last said about itself, or nil if it never ran here
-- Versions: both sides say their app version and LINK_PROTO (the shape of these tables). A side
-- only reads messages from a proto it knows; a newer proto on the other side = "update me".

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local MAX_OUT = 50
LINK_PROTO = 1
local handlers = {}

local function State()
  db.link = db.link or {}
  local s = db.link
  s.seq = tonumber(s.seq) or 0
  s.ack = tonumber(s.ack) or 0
  s.out = type(s.out) == "table" and s.out or {}
  s.proto = LINK_PROTO
  return s
end

local function Flat(data)
  local t = {}
  for k, v in pairs(type(data) == "table" and data or {}) do
    local tv = type(v)
    if type(k) == "string" and (tv == "string" or tv == "number" or tv == "boolean") then t[k] = v end
  end
  return t
end

---What Inbox.lua says about the companion: { app, version, at } or nil (never ran here)
function Companion()
  local l = rawget(_G, "FramesmithLink")
  if type(l) ~= "table" or type(l.version) ~= "string" then return nil end
  return { app = l.app or "Framesmith Companion", version = l.version, at = tonumber(l.at) or 0, proto = tonumber(l.proto) or 1,
    framesmith = type(l.framesmith) == "string" and l.framesmith or nil }
end

---Queue a message for the companion. It gets it after the next /reload or logout.
function LinkSend(kind, data, replace)
  if not db then return end
  local s = State()
  if replace then
    for i = #s.out, 1, -1 do if s.out[i].kind == kind then table.remove(s.out, i) end end
  end
  s.seq = s.seq + 1
  s.out[#s.out + 1] = { id = s.seq, kind = kind, at = time(), data = Flat(data) }
  while #s.out > MAX_OUT do table.remove(s.out, 1) end
  return s.seq
end

---Handle messages of one kind from the companion: fn(data, msg)
function LinkOn(kind, fn) handlers[kind] = fn end

---After load: drop what the companion has read, hand new messages to their handlers
function LinkPoll()
  if not db then return 0 end
  local s = State()
  local l = rawget(_G, "FramesmithLink")
  if type(l) ~= "table" then return 0 end
  -- a link from a newer companion: don't guess at its messages
  if (tonumber(l.proto) or 1) > LINK_PROTO then return 0 end
  -- Inbox.lua started over (deleted): the companion's numbers start at 1 again
  if (tonumber(l.seq) or 0) < s.ack then s.ack = 0 end
  local acked = tonumber(l.ack) or 0
  for i = #s.out, 1, -1 do if (tonumber(s.out[i].id) or 0) <= acked then table.remove(s.out, i) end end
  local new = {}
  for _, m in ipairs(type(l.msgs) == "table" and l.msgs or {}) do
    if type(m) == "table" and (tonumber(m.id) or 0) > s.ack and type(m.kind) == "string" then new[#new + 1] = m end
  end
  table.sort(new, function(a, b) return a.id < b.id end)
  for _, m in ipairs(new) do
    s.ack = math.max(s.ack, m.id)
    local fn = handlers[m.kind]
    if fn then Safely("link " .. m.kind, fn, Flat(m.data), m) end
  end
  return #new
end

---"0.4.2 (ran 3 days ago)" style line for the companion, or nil
function CompanionLine()
  local c = Companion()
  if not c then return nil end
  local ago = time() - c.at
  local when = ago < 3600 and "just now" or ago < 86400 and (math.floor(ago / 3600) .. " h ago") or (math.floor(ago / 86400) .. " days ago")
  local mm = LinkMismatch()
  return c.version .. " (last ran " .. when .. ")" .. (mm == "companion" and ", |cffff8040needs an update|r" or mm == "framesmith" and ", |cffff8040newer than this Framesmith|r" or "")
end

------------------------------------------------------------------------
-- What goes over the link
------------------------------------------------------------------------
-- companion wrote an export into AddOns
LinkOn("wrote", function(d, m)
  db.written = db.written or {}
  if d.folder then db.written[d.folder] = tonumber(m.at) or time() end
  Print(("Framesmith Companion wrote |cffffd100%s|r to AddOns%s."):format(tostring(d.folder or "?"),
    d.files and (" (" .. d.files .. " files)") or ""))
end)

-- companion says something worth telling you (one line)
LinkOn("note", function(d) if d.text then Print("Companion: " .. d.text) end end)

---Is the link out of step? "framesmith" = update Framesmith, "companion" = update the companion, nil = fine
function LinkMismatch()
  local c = Companion()
  if not c then return nil end
  if c.proto > LINK_PROTO then return "framesmith" end
  if c.proto < LINK_PROTO then return "companion" end
end

---Called once the saved data is loaded
function StartLink()
  LinkPoll()
  local mm = LinkMismatch()
  if mm == "framesmith" then
    Print("Framesmith Companion is newer than this Framesmith: update Framesmith so they understand each other.")
  elseif mm == "companion" then
    Print("Framesmith Companion is older than this Framesmith: update it (it can update itself, About tab).")
  end
  -- hello: our version, so the companion knows what it's talking to (only the newest one waits)
  LinkSend("hello", { version = VERSION, proto = LINK_PROTO, companion = Companion() and Companion().version or "" }, true)
end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Link.lua"] = VERSION
