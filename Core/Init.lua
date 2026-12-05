-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: Core/Init.lua
-- Settings, saved data, chat output and safe calls. Every other file shares this namespace.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

for key, value in pairs(_G) do
  if type(key) == "string" and key:sub(-5) == "Mixin" and type(value) == "table" then rawset(ns.env, key, value) end
end

AUTHOR = "Natop (generalwrex)"
GUIDE_URL = "https://mortarworks.github.io/framesmith/" -- the online guide (tutorial, every box and token, FAQ)
ISSUES_URL = "https://github.com/Mortarworks/Framesmith/issues"
DISCORD_URL = "https://discord.gg/FcyJtQF74K" -- Mortarworks Discord: help and bugs channels per addon
TITLE = "Framesmith"
ICON = "Interface\\AddOns\\Framesmith\\Media\\Icon2"
VERSION = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version"))
  or (GetAddOnMetadata and GetAddOnMetadata(ADDON, "Version")) or "?"

DEFAULTS = {
  snap = true,             -- moving and resizing snap to the grid
  grid = true,             -- grid lines on the screen while designing
  gridSize = 16,
  guides = true,           -- center lines of the screen and the selected element's parent
  dropInto = true,         -- dropping an element over a frame puts it inside that frame
  keys = true,             -- keyboard shortcuts while designing (arrows, Delete, Ctrl+Z...)
  confirmDelete = true,    -- ask before deleting a project
  startFrame = true,       -- a new project starts with a Frame in it
  askLast = true,          -- starting Framesmith asks: open the last project or a new one
  inboxAsk = true,         -- after /reload: ask about designs the companion sent (changed outside the game)
  undoSteps = 60,
  mode = nil,              -- "simple" | "advanced" (nil = before the setup: everything shows)
  exportStyle = "function",-- "function": wrapped in a Create function; "plain": straight lines
  exportComments = true,   -- comments in exported code
  exportDesign = true,     -- the design itself at the bottom of exported code (Import reads it back)
  exportDesignPretty = false, -- that design block (and Design.lua) indented over many lines; off = one compact line
  alignGuides = true,      -- while dragging: lines where edges and middles line up, dots where sides meet
  statusBar = true,        -- the bar along the bottom while designing (picked element, snap, last change)
  testPrint = true,        -- test mode: say in chat what you clicked
  dim = false,             -- darken the game behind your design
  outlines = true,         -- a faint outline around every element, picked or not
  codeColors = true,       -- code window: syntax colors
  codeCheck = true,        -- code window: compile check and lint while you type
  lintGlobals = true,      -- lint: globals set by accident, names the game doesn't have
  lintUnused = true,       -- lint: locals never used, locals hiding another one
  lintFrames = true,       -- lint: frames made but never placed
  minimapButton = true,
  theme = "classic",
  showErrors = false,
  projects = {},
  windows = {},
}
SETTING_KEYS = {}
for k in pairs(DEFAULTS) do SETTING_KEYS[#SETTING_KEYS + 1] = k end

function Settings() return db or DEFAULTS end
function IsSimple() return db and db.mode == "simple" or false end

function IconTag(size) return "|T" .. ICON .. ":" .. (size or 14) .. "|t" end
PREFIX = IconTag(14) .. " |cffe8a33dFramesmith:|r "
function Print(msg) print(PREFIX .. msg) end

function Try(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d, e = pcall(fn, ...)
  if ok then return a, b, c, d, e end
end

local shownErrors = {}
function RecordError(label, err)
  err = tostring(err)
  if FramesmithDB then
    FramesmithDB.errors = FramesmithDB.errors or {}
    local list = FramesmithDB.errors
    list[#list + 1] = { at = time(), where = tostring(label), error = err }
    while #list > 30 do table.remove(list, 1) end
  end
  if db and db.showErrors and not shownErrors[err] then
    shownErrors[err] = true
    Print("|cffff5555error in " .. tostring(label) .. ":|r " .. err .. " |cff999999(/fsm bug to report)|r")
  end
end

local depth = 0
---Runs fn; an error is saved for /fsm bug (and said in chat with "Errors in chat" on) instead of popping up.
function Safely(label, fn, ...)
  local prev
  if depth == 0 and geterrorhandler and seterrorhandler then
    prev = geterrorhandler()
    pcall(seterrorhandler, function(msg) RecordError(label, msg) end)
  end
  depth = depth + 1
  local ok, err = pcall(fn, ...)
  depth = depth - 1
  if prev then pcall(seterrorhandler, prev) end
  if ok then return true end
  RecordError(label, err)
  return false
end
ns.Safely = Safely

function CopyDeep(t)
  if type(t) ~= "table" then return t end
  local out = {}
  for k, v in pairs(t) do out[k] = CopyDeep(v) end
  return out
end

function Round(v) return math.floor((v or 0) + 0.5) end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Init.lua"] = VERSION
