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
  { key = "Extra", label = "More lines", kind = "text", ours = true, default = function() return "" end, advanced = true,
    tip = "Anything else for the .toc, written as is. Separate lines with \\n, e.g. ## X-Discord: https://..." },
}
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
  local extra = TocValue(p, "Extra")
  if extra and extra ~= "" then
    for line in (extra:gsub("\\n", "\n") .. "\n"):gmatch("([^\n]*)\n") do
      if line ~= "" then lines[#lines + 1] = line end
    end
  end
  lines[#lines + 1] = ""
  lines[#lines + 1] = TocValue(p, "Folder") .. ".lua"
  lines[#lines + 1] = ""
  return table.concat(lines, "\n")
end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Toc.lua"] = VERSION
