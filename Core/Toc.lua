-- Framesmith by generalwrex. Created 2026-12-03.
-- Read the LICENSE file before using any of this code.
-- Framesmith: Core/Toc.lua
-- The exported addon's .toc: every field, filled in for you (the game's interface number, your
-- name, the project's name, saved data named after the addon) and editable in the toc window.
-- Ready-made toc templates fill in the usual fields for a kind of addon. Saved with the project
-- (project.toc), so it goes along with export and import.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local CATEGORIES = { "", "Action Bars", "Auction & Economy", "Bags & Inventory", "Boss Encounters", "Buffs & Debuffs",
  "Chat & Communication", "Class", "Combat", "Data Broker", "Development Tools", "Guild", "Libraries", "Mail", "Map & Minimap",
  "Miscellaneous", "Plugins", "Professions", "PvP", "Quests & Leveling", "Roleplay", "Tooltip", "Unit Frames" }
local LICENSES = { "", "MIT", "All Rights Reserved", "GPL-3.0", "LGPL-3.0", "Apache-2.0", "BSD-3-Clause", "CC0-1.0", "Unlicense" }

local function Interface()
  local n = select(4, GetBuildInfo())
  if type(n) ~= "number" or n <= 0 then n = 16001 end
  return tostring(n)
end
local function Author()
  local first, last = UnitName("player")
  first = first or "You"
  if type(last) == "string" and last ~= "" then return first .. " " .. last end
  return first
end

-- key = the .toc field (or one of ours: Folder, Slash, Extra); default(p) fills it in
TOC_FIELDS = {
  { key = "Folder", label = "Folder name", kind = "text", ours = true, default = function(p) return TitleName(p.name, "MyAddon") end,
    tip = "The addon's folder in Interface\\AddOns, and the name of its .toc and .lua. Letters and numbers." },
  { key = "Interface", label = "Interface", kind = "text", default = function() return Interface() end,
    tip = "The game version it's for. Filled in from the game you're playing (Forever's number)." },
  { key = "Title", label = "Title", kind = "text", default = function(p) return p.name end, tip = "The name in the AddOns list. Color codes work: |cff40ff40green|r." },
  { key = "Notes", label = "Notes", kind = "text", default = function() return "Made with Framesmith" end, tip = "The line under the name in the AddOns list." },
  { key = "Author", label = "Author", kind = "text", default = function() return Author() end },
  { key = "Version", label = "Version", kind = "text", default = function() return "1.0.0" end, tip = "Packagers like the BigWigs packager can put @project-version@ here." },
  { key = "Slash", label = "Slash command", kind = "text", ours = true, default = function(p) return "/" .. TitleName(p.name, "MyAddon"):lower() end,
    tip = "The command that shows and hides your design (in the addon's .lua)." },
  { key = "SavedVariables", label = "Saved data", kind = "text", default = function(p) return TitleName(p.name, "MyAddon") .. "DB" end,
    tip = "Global tables saved for the whole account, comma separated. Empty: nothing saved." },
  { key = "SavedVariablesPerCharacter", label = "Per character", kind = "text", default = function() return "" end,
    tip = "Global tables saved for each character, comma separated." },
  { key = "IconTexture", label = "Icon", kind = "texture", default = function() return "" end,
    tip = "The icon in the AddOns list (and the addon compartment). Any texture path or file ID." },
  { key = "Category", label = "Category", kind = "choice", choices = CATEGORIES, default = function() return "" end,
    tip = "Groups it in the AddOns list. Empty: none." },
  { key = "X-License", label = "License", kind = "choice", choices = LICENSES, default = function() return "" end },
  { key = "X-Website", label = "Website", kind = "text", default = function() return "" end, advanced = true },
  { key = "X-Curse-Project-ID", label = "CurseForge ID", kind = "text", default = function() return "" end, advanced = true,
    tip = "The project ID on CurseForge (the packager uploads there with it)." },
  { key = "X-Wago-ID", label = "Wago ID", kind = "text", default = function() return "" end, advanced = true },
  { key = "Dependencies", label = "Needs", kind = "text", default = function() return "" end, advanced = true,
    tip = "Addons that must be loaded first, comma separated (it won't load without them)." },
  { key = "OptionalDeps", label = "Loads after", kind = "text", default = function() return "" end, advanced = true,
    tip = "Addons to load before it when they're there, comma separated." },
  { key = "LoadOnDemand", label = "Load on demand", kind = "bool", default = function() return false end, advanced = true,
    tip = "Only loads when another addon asks for it (C_AddOns.LoadAddOn)." },
  { key = "DefaultState", label = "Starts off", kind = "bool", default = function() return false end, advanced = true,
    tip = "Disabled until the player turns it on in the AddOns list." },
  -- the rest of what a .toc can say
  { key = "SavedVariablesMachine", label = "Per computer", kind = "text", default = function() return "" end, advanced = true,
    tip = "Global tables saved for this computer (all accounts), comma separated." },
  { key = "IconAtlas", label = "Icon atlas", kind = "text", default = function() return "" end, advanced = true,
    tip = "An atlas name for the icon instead of a texture (used when Icon is empty)." },
  { key = "Group", label = "Group", kind = "text", default = function() return "" end, advanced = true,
    tip = "Shows it under another addon in the AddOns list (that addon's folder name)." },
  { key = "LoadWith", label = "Load with", kind = "text", default = function() return "" end, advanced = true,
    tip = "Loads (on demand) as soon as one of these addons loads, comma separated." },
  { key = "LoadManagers", label = "Load managers", kind = "text", default = function() return "" end, advanced = true,
    tip = "Addons that load this one on demand; without them it loads like a normal addon." },
  { key = "LoadFirst", label = "Load first", kind = "bool", default = function() return false end, advanced = true,
    tip = "Asks to load before other addons (the game may only honor it for some)." },
  { key = "AllowLoad", label = "Allow load", kind = "choice", choices = { "", "Game", "Glue", "Both" }, default = function() return "" end, advanced = true,
    tip = "Where it may load: in the game, at the login / character screens (Glue), or both. Empty: the game." },
  { key = "AllowLoadGameType", label = "Game types", kind = "text", default = function() return "" end, advanced = true,
    tip = "Which game flavors it loads in, comma separated (mainline, classic...). Empty: all." },
  { key = "OnlyBetaAndPTR", label = "Beta / PTR only", kind = "bool", default = function() return false end, advanced = true,
    tip = "Only loads on test realms." },
  { key = "Compartment", label = "Addon compartment", kind = "bool", ours = true, default = function() return false end,
    tip = "An entry in the game's addon compartment (the button by the minimap): click shows and hides your design. Writes the AddonCompartmentFunc lines and the functions." },
  { key = "Minimap", label = "Minimap button", kind = "texture", ours = true, default = function() return "" end,
    tip = "Pick an icon to get a minimap button (drag it around the edge) that shows and hides your design. Empty: none." },
  { key = "Shown", label = "Show at login", kind = "bool", ours = true, default = function() return false end,
    tip = "Your design shows when you log in. Off: it waits for the slash command (or the minimap / compartment button)." },
  { key = "TitleLocales", label = "Title translations", kind = "text", ours = true, default = function() return "" end, advanced = true,
    tip = "Title in other languages: deDE: Mein Addon; frFR: Mon addon (writes ## Title-deDE: ...)." },
  { key = "NotesLocales", label = "Notes translations", kind = "text", ours = true, default = function() return "" end, advanced = true,
    tip = "Notes in other languages, the same way: deDE: ...; esES: ..." },
  { key = "X-WoWI-ID", label = "WoWInterface ID", kind = "text", default = function() return "" end, advanced = true },
  { key = "X-Email", label = "Email", kind = "text", default = function() return "" end, advanced = true },
  { key = "X-Credits", label = "Credits", kind = "text", default = function() return "" end, advanced = true },
  { key = "X-Localizations", label = "Languages", kind = "text", default = function() return "" end, advanced = true,
    tip = "The languages it's translated into, comma separated (enUS, deDE...)." },
  { key = "X-Date", label = "Date", kind = "text", default = function() return "" end, advanced = true,
    tip = "Packagers can put @project-date-iso@ here." },
  { key = "Publish", label = "Publishing files", kind = "bool", ours = true, default = function() return false end, advanced = true,
    tip = "The exported addon also gets .pkgmeta, a GitHub release workflow (uploads to CurseForge on a v* tag), a README and a CHANGELOG." },
  { key = "Files", label = "More files", kind = "text", ours = true, default = function() return "" end, advanced = true,
    tip = "Other files the .toc loads before the main .lua, comma separated (Locales\\enUS.lua, Libs\\MyLib.xml)." },
  { key = "Extra", label = "More lines", kind = "text", ours = true, default = function() return "" end, advanced = true,
    tip = "Anything else for the .toc, written as is. Separate lines with \\n, e.g. ## X-Discord: https://..." },
}

---The global function names for the addon compartment (they're in the .toc and the .lua)
function CompartmentNames(p)
  local base = TocValue(p, "Folder")
  return base .. "_OnAddonCompartmentClick", base .. "_OnAddonCompartmentEnter", base .. "_OnAddonCompartmentLeave"
end
TOC_BY_KEY = {}
for _, f in ipairs(TOC_FIELDS) do TOC_BY_KEY[f.key] = f end

-- Ready-made tocs: they set some fields (the rest keep what you had)
TOC_TEMPLATES = {
  { key = "simple", label = "Simple addon", tip = "Saved data for the whole account, nothing else.",
    values = function(p) return { SavedVariables = TitleName(p.name, "MyAddon") .. "DB", SavedVariablesPerCharacter = "", LoadOnDemand = false, Dependencies = "" } end },
  { key = "perchar", label = "Account + character data", tip = "Saved data for the account and for each character.",
    values = function(p) local n = TitleName(p.name, "MyAddon") return { SavedVariables = n .. "DB", SavedVariablesPerCharacter = n .. "CharDB" } end },
  { key = "curseforge", label = "For CurseForge", tip = "MIT license, @project-version@ for the packager, a Category, the CurseForge ID field to fill.",
    values = function() return { ["X-License"] = "MIT", Version = "@project-version@", Category = "Miscellaneous" } end },
  { key = "plugin", label = "Plugin for another addon", tip = "Needs its parent addon and loads on demand. Write the parent's name in Needs.",
    values = function() return { LoadOnDemand = true, Dependencies = "ParentAddon", Category = "Plugins" } end },
  { key = "library", label = "Library", tip = "No saved data, in the Libraries category.",
    values = function() return { SavedVariables = "", SavedVariablesPerCharacter = "", Category = "Libraries" } end },
  { key = "dev", label = "Development tool", tip = "Starts off in the AddOns list, Development Tools category.",
    values = function() return { DefaultState = true, Category = "Development Tools" } end },
}

---The value of a toc field for a project: what you set, or the filled-in default
function TocValue(p, key)
  local t = p.toc
  if t and t[key] ~= nil then return t[key] end
  local f = TOC_BY_KEY[key]
  return f and f.default(p)
end

function SetTocValue(p, key, value)
  Edit("toc " .. key, function()
    p.toc = p.toc or {}
    if key == "Folder" then value = TitleName(value ~= "" and value or p.name, "MyAddon") end
    if key == "Slash" and value ~= "" and value:sub(1, 1) ~= "/" then value = "/" .. value end
    if key == "Slash" then value = value:gsub("[^%w/]", ""):lower() end
    p.toc[key] = value
  end)
end

function ApplyTocTemplate(p, key)
  for _, t in ipairs(TOC_TEMPLATES) do
    if t.key == key then
      Edit("toc template " .. t.label, function()
        p.toc = p.toc or {}
        for k, v in pairs(t.values(p)) do p.toc[k] = v end
      end)
      return true
    end
  end
end

function ResetToc(p) Edit("toc reset", function() p.toc = nil end) end

---A .toc typed (or pasted) by hand, read back into the fields: known ## lines set their field
---(the ones left out are cleared), Title-xx / Notes-xx go to the translations, the
---AddonCompartmentFunc lines turn the compartment on, other ## lines go to More lines, and file
---lines (other than the addon's own .lua) go to More files. An Interface number that matches the
---game stays automatic. One undo step.
function ParseTocText(p, text)
  local known, extra, files, titles, notes = {}, {}, {}, {}, {}
  local compartment = false
  local main = TocValue(p, "Folder") .. ".lua"
  for raw in (tostring(text or "") .. "\n"):gmatch("([^\n]*)\n") do
    local line = raw:gsub("\r", ""):gsub("^%s+", ""):gsub("%s+$", "")
    local key, value = line:match("^##%s*([^:]+):%s*(.*)$")
    if key then
      key = key:gsub("%s+$", "")
      local loc = key:match("^Title%-(%a%a%a%a)$")
      local nloc = key:match("^Notes%-(%a%a%a%a)$")
      if loc then titles[#titles + 1] = loc .. ": " .. value
      elseif nloc then notes[#notes + 1] = nloc .. ": " .. value
      elseif key:match("^AddonCompartmentFunc") then compartment = true
      elseif TOC_BY_KEY[key] and not TOC_BY_KEY[key].ours then known[key] = value
      else extra[#extra + 1] = line end
    elseif line ~= "" and not line:match("^#") then
      if line:lower() ~= main:lower() then files[#files + 1] = line end
    end
  end
  Edit("toc typed", function()
    p.toc = p.toc or {}
    for _, f in ipairs(TOC_FIELDS) do
      if not f.ours then
        local v = known[f.key]
        if f.kind == "bool" then
          p.toc[f.key] = v ~= nil and v ~= "" and v ~= "0" and v:lower() ~= "false" or false
        elseif f.key == "Interface" and (v == nil or v == Interface()) then
          p.toc[f.key] = nil -- stays automatic (the game's number)
        else
          p.toc[f.key] = v or ""
        end
      end
    end
    p.toc.TitleLocales = table.concat(titles, "; ")
    p.toc.NotesLocales = table.concat(notes, "; ")
    p.toc.Compartment = compartment
    p.toc.Files = table.concat(files, ", ")
    p.toc.Extra = table.concat(extra, "\\n")
  end)
end

---The .toc text
function BuildToc(p)
  local lines = {}
  for _, f in ipairs(TOC_FIELDS) do
    if not f.ours then
      local v = TocValue(p, f.key)
      if f.kind == "bool" then
        if v then lines[#lines + 1] = "## " .. f.key .. ": " .. (f.key == "DefaultState" and "disabled" or "1") end
      elseif v ~= nil and tostring(v) ~= "" then
        lines[#lines + 1] = "## " .. f.key .. ": " .. tostring(v):gsub("[\r\n]", " ")
      end
    end
  end
  -- translations: "deDE: Titel; frFR: Titre" -> ## Title-deDE: Titel
  for _, pair in ipairs({ { "TitleLocales", "Title" }, { "NotesLocales", "Notes" } }) do
    for loc, text in tostring(TocValue(p, pair[1]) or ""):gmatch("(%a%a%a%a)%s*[:=]%s*([^;]+)") do
      text = text:gsub("^%s+", ""):gsub("%s+$", "")
      if text ~= "" then lines[#lines + 1] = "## " .. pair[2] .. "-" .. loc .. ": " .. text end
    end
  end
  if TocValue(p, "Compartment") then
    local click, enter, leave = CompartmentNames(p)
    lines[#lines + 1] = "## AddonCompartmentFunc: " .. click
    lines[#lines + 1] = "## AddonCompartmentFuncOnEnter: " .. enter
    lines[#lines + 1] = "## AddonCompartmentFuncOnLeave: " .. leave
  end
  local extra = TocValue(p, "Extra")
  if extra and extra ~= "" then
    for line in (extra:gsub("\\n", "\n") .. "\n"):gmatch("([^\n]*)\n") do
      if line ~= "" then lines[#lines + 1] = line end
    end
  end
  lines[#lines + 1] = ""
  for file in tostring(TocValue(p, "Files") or ""):gmatch("[^,]+") do
    file = file:gsub("^%s+", ""):gsub("%s+$", ""):gsub("/", "\\")
    if file ~= "" then lines[#lines + 1] = file end
  end
  if IsSplit and IsSplit(p) then
    for _, path in ipairs(SplitFileOrder(p)) do lines[#lines + 1] = path end
  else
    lines[#lines + 1] = TocValue(p, "Folder") .. ".lua"
  end
  lines[#lines + 1] = ""
  return table.concat(lines, "\n")
end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Toc.lua"] = VERSION
