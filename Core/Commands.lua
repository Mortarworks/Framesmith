-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: Core/Commands.lua
-- /fsm (also /framesmith) and the key bindings.
local ADDON, ns = ...; ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G }); setfenv(1, ns.env)

local HELP = {
  "/fsm  design (start or stop)",
  "/fsm test  test mode: your design works for real (Escape comes back)",
  "/fsm hide  hide the game's UI, only your design stays (Escape brings it back)",
  "/fsm live [stop]  run your addon for real right now, no /reload (stop takes it away)",
  "/fsm changes  what changed since the last export",
  "/fsm translate  the design's texts in other languages",
  "/fsm reload  /reload and come back just as you were (project, windows, picks, test mode)",
  "/fsm events  watch the game's events live (click one: a box for it)",
  "/fsm sample [name]  open a sample project (showcase, slider, greeter, panel, settings, wait)",
  "/fsm projects  your designs: open, new, copy, rename, delete",
  "/fsm new <name>  a new blank project",
  "/fsm open <name>  open a project (part of the name is enough)",
  "/fsm add <element>  add an element (frame, window, button, label, checkbox, editbox, statusbar, texture, line, slider, dropdown, scrollframe, tabs)",
  "/fsm template <name>  add a ready-made piece (settings, dialog, unitframe, actionbar, list, tabbed, tooltipbox)",
  "/fsm export [lua|addon|string]  the export window",
  "/fsm import  paste a design back in",
  "/fsm code  the code window (colors, live check, lint, Run)",
  "/fsm snippets  the code window with its Snippets menu (ready-made bits of addon code)",
  "/fsm toc  the exported addon's .toc: every field, ready-made toc templates",
  "/fsm files  one .lua file, or split into files and folders (a file per window, the logic, startup)",
  "/fsm logic  boxes and cables: make it do things without code",
  "/fsm tokens  every {token} you can put in Live text and Logic texts, and what it is",
  "/fsm undo, /fsm redo",
  "/fsm grid <size>  grid size (2 to 64)",
  "/fsm panels  reset windows: every window and the status bar back where they started",
  "/fsm tour  a short tour",
  "/fsm setup  the first-open setup again",
  "/fsm options  settings",
  "/fsm bug  copy-paste info for a bug report",
  "/fsm companion  the optional Windows companion: is it set up, where to get it",
  "/fsm guide  the online guide: a tutorial, every box and {token}, common questions (a link to copy)",
  "/fsm discord  the Discord: help, bugs and chat (a link to copy)",
  "/fsm about",
}

local function FindProject(q)
  local best, bestScore
  for _, name in ipairs(ProjectNames()) do
    local s = FuzzyScore(name, q)
    if s and (not bestScore or s < bestScore) then best, bestScore = name, s end
  end
  return best
end

local function FindType(q)
  q = (q or ""):lower()
  for _, key in ipairs(TYPE_ORDER) do
    if key:lower() == q or TYPES[key].label:lower() == q then return key end
  end
  for _, key in ipairs(TYPE_ORDER) do
    if FuzzyScore(key, q) or FuzzyScore(TYPES[key].label, q) then return key end
  end
end

---/fsm, the key binding and the minimap button: stop, or start (setup first time, then ask
---about the last project once a session)
function OpenFramesmith()
  if designing then StopDesigning() return end
  if MaybeShowSetup() then return end
  if MaybeAskLast() then return end
  StartDesigning()
end

function RunCommand(msg)
  msg = msg or ""
  local cmd, rest = msg:match("^%s*(%S*)%s*(.-)%s*$")
  cmd = (cmd or ""):lower()
  if cmd == "" or cmd == "design" then OpenFramesmith()
  elseif cmd == "test" then ToggleTestMode()
  elseif cmd == "hide" or cmd == "clean" then ToggleCleanView()
  elseif cmd == "events" then ToggleEventWatch()
  elseif cmd == "reload" or cmd == "rl" then ReloadAndResume()
  elseif cmd == "live" then
    if (rest or ""):lower() == "stop" then StopLive()
    else
      local ok, err = RunLive()
      if ok then Print("Running " .. project.name .. " live. /fsm live stop (or Stop on the bar) takes it away.")
      else Print("|cffff5555Didn't run:|r " .. tostring(err)) end
    end
  elseif cmd == "changes" then ShowChanges()
  elseif cmd == "translate" or cmd == "translations" then ShowTranslate()
  elseif cmd == "sample" or cmd == "samples" then
    local q = (rest or ""):lower()
    if q == "" then
      Print("Samples (/fsm sample <name>):")
      for _, s in ipairs(SAMPLES) do print("  |cffffd100" .. s.key .. "|r  " .. s.label) end
    else
      local hit
      for _, s in ipairs(SAMPLES) do if s.key:find(q, 1, true) or s.label:lower():find(q, 1, true) then hit = hit or s end end
      if hit then OpenSample(hit.key) else Print("No sample called " .. q .. ".") end
    end
  elseif cmd == "projects" or cmd == "project" then ToggleProjects()
  elseif cmd == "new" then
    CreateProject(rest ~= "" and rest or "My Design")
    if not designing then StartDesigning() end
    Print("New project: " .. project.name)
  elseif cmd == "open" then
    local name = FindProject(rest)
    if name then OpenProject(name); if not designing then StartDesigning() end; Print("Opened " .. name)
    else Print("No project like \"" .. rest .. "\". /fsm projects lists them.") end
  elseif cmd == "add" then
    local key = FindType(rest)
    if not key then Print("No element like \"" .. rest .. "\".") return end
    if not designing then StartDesigning() end
    AddElement(key)
  elseif cmd == "template" then
    local t = TEMPLATE_BY_KEY[rest:lower()]
    if not t then
      for _, x in ipairs(TEMPLATES) do if FuzzyScore(x.label, rest) then t = x break end end
    end
    if not t then Print("No ready-made piece like \"" .. rest .. "\".") return end
    if not designing then StartDesigning() end
    AddTemplate(t.key, AddTargetParent())
  elseif cmd == "export" then
    local which = ({ lua = "lua", addon = "toc", string = "string", share = "string" })[rest:lower()]
    ShowExport(which)
  elseif cmd == "import" then ShowImport()
  elseif cmd == "code" then ToggleCode()
  elseif cmd == "snippets" then local cw = ShowCode(); ShowSnippetMenu(cw.snippets)
  elseif cmd == "toc" then ToggleToc()
  elseif cmd == "files" then ToggleFiles()
  elseif cmd == "logic" then ToggleLogic()
  elseif cmd == "tokens" or cmd == "token" then
    Print("Tokens (type them in Live text, Live value / max, or a Logic box's text):")
    for _, it in ipairs(TokenMenuItems()) do
      if it.title then print("  |cffe8a33d" .. it.text .. "|r") else print("    " .. it.text) end
    end
  elseif cmd == "undo" then Undo()
  elseif cmd == "redo" then Redo()
  elseif cmd == "grid" then
    local n = tonumber(rest)
    if n then Settings().gridSize = math.max(2, math.min(64, math.floor(n))); RebuildGrid(); RefreshToolbar() end
    Print("Grid size: " .. Settings().gridSize)
  elseif cmd == "panels" or cmd == "reset" then
    ResetPanels()
    if designing then ShowTools() end
  elseif cmd == "tour" then StartTour()
  elseif cmd == "setup" then ShowSetup()
  elseif cmd == "options" or cmd == "settings" or cmd == "config" then OpenOptions()
  elseif cmd == "bug" then ShowBugReport()
  elseif cmd == "about" then
    Print("Framesmith " .. VERSION .. " by " .. AUTHOR)
    local newest = NewestVersionHeard and NewestVersionHeard()
    if newest then Print("|cff40ff40A newer version is out: " .. newest .. "|r") end
    Print("Framesmith Companion: " .. (CompanionLine and CompanionLine() or "not set up (optional; /fsm companion)"))
    Print("Guide: " .. GUIDE_URL .. "  Bugs and ideas: " .. ISSUES_URL)
    Print("Help and chat on Discord: " .. DISCORD_URL)
  elseif cmd == "companion" then ShowCompanionInfo()
  elseif cmd == "guide" or cmd == "wiki" or cmd == "docs" then ShowGuide()
  elseif cmd == "discord" then ShowDiscord()
  else
    Print("Commands:")
    for _, line in ipairs(HELP) do print("  " .. line) end
  end
end

_G.SLASH_FRAMESMITH1 = "/fsm"
_G.SLASH_FRAMESMITH2 = "/framesmith"
_G.SlashCmdList.FRAMESMITH = function(msg) Safely("command", RunCommand, msg) end

-- Key bindings (Key Bindings > AddOns > Framesmith)
_G.BINDING_HEADER_FRAMESMITH = "Framesmith"
_G.BINDING_NAME_FRAMESMITH_DESIGN = "Design (start or stop)"
_G.BINDING_NAME_FRAMESMITH_TEST = "Test mode (start or stop)"
_G.BINDING_NAME_FRAMESMITH_PROJECTS = "Projects"
_G.BINDING_NAME_FRAMESMITH_CLEAN = "Hide game UI (only your design shows)"
_G.FramesmithToggleDesign = function() Safely("design", OpenFramesmith) end
_G.FramesmithToggleTest = function() Safely("test", ToggleTestMode) end
_G.FramesmithToggleClean = function() Safely("clean view", ToggleCleanView) end
_G.FramesmithToggleProjects = function() Safely("projects", ToggleProjects) end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Commands.lua"] = VERSION
