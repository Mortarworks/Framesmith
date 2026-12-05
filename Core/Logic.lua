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

local CLICKABLE = { Button = true, Checkbox = true, ScrollFrame = true, ItemSlot = true, ColorSwatch = true }
local CHANGES = { Checkbox = true, Slider = true, EditBox = true, Dropdown = true, ScrollFrame = true, ColorSwatch = true, RadioGroup = true, TextArea = true }
local ANY = nil
local TEXTY = { Label = true, Button = true, EditBox = true, Checkbox = true, Window = true, TextArea = true }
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

-- more events: the game's own events, a timer
K({ key = "gameevent", group = "When", label = "On Game Event", lua = "frame:RegisterEvent(\"{text}\")", event = true, text = "PLAYER_LEVEL_UP", color = WHEN,
  say = "When the game says {text}", tip = "Starts on a game event (leveling up, entering combat, bags changing...). {value} is the event's first value (the new level, say), {args} all of them." })
K({ key = "every", group = "When", label = "Every N Seconds", lua = "C_Timer.NewTicker({number}, ...)", event = true, number = 1, color = WHEN,
  say = "Every {number}s", tip = "Starts over and over (live displays: health, gold, the time...)." })
-- variables and saved data
local VARS = { 0.85, 0.7, 0.25 }
K({ key = "setvar", group = "Do", label = "Set Variable", lua = "vars.{key} = {text}", key0 = "count", text = "0", color = VARS,
  say = "Set {key} to {text}", tip = "A value the other boxes can use as {var.name}. Text can use {value}, {var.x}, {player.level}..." })
K({ key = "getvalue", group = "Do", label = "Get Value", lua = "vars.{key} = {el}'s value", key0 = "value", element = { Slider = true, Checkbox = true, EditBox = true, Label = true, StatusBar = true, Dropdown = true, Button = true, ScrollFrame = true, ColorSwatch = true, RadioGroup = true, TextArea = true, ItemSlot = true }, color = VARS,
  say = "Get {el}'s value into {key}", tip = "Reads an element's value into a variable: a slider's number, on / off, typed text, the pick, a list's picked row, a label's text. Use it later as {var.name}." })
K({ key = "addvar", group = "Do", label = "Add to Variable", lua = "vars.{key} = vars.{key} + {number}", key0 = "count", number = 1, color = VARS,
  say = "Add {number} to {key}", tip = "Counts up (or down with a minus number). Starts from 0." })
K({ key = "save", group = "Do", label = "Save Value", lua = "{saved}.{key} = {text}", key0 = "setting", text = "{value}", color = VARS,
  say = "Save {text} as {key}", tip = "Kept between sessions (the addon's saved data from the .toc). Read it back with Load Value or {saved.name}." })
K({ key = "restore", group = "Do", label = "Load Value", lua = "{el}: set from {saved}.{key}", key0 = "setting", element = { Slider = true, Checkbox = true, EditBox = true, Label = true, StatusBar = true, Dropdown = true, Button = true, TextArea = true }, color = VARS,
  say = "Load {key} into {el}", tip = "Puts a saved value back: a slider's number, a checkbox's tick, a text box's text..." })
K({ key = "sendchat", group = "Do", label = "Send Chat", lua = "SendChatMessage({text}, \"{op}\")", text = "Hello!", op0 = "SAY", color = DO,
  say = "Send {text} to {op}", tip = "Says it in a chat channel (say, party, guild...). Test mode only shows what it would send." })
BAG_ACTIONS = { "open all bags", "close all bags", "toggle bags", "sort bags", "sort bank" }
K({ key = "bags", group = "Do", label = "Bags & Bank", lua = "OpenAllBags() / C_Container.SortBags()...", op0 = "open all bags", color = DO,
  say = "{op}", tip = "Opens, closes or toggles your bags, or sorts the bags or the (open) bank." })
K({ key = "ahsearch", group = "Do", label = "AH Search Text", lua = "AuctionHouseFrame.SearchBar.SearchBox:SetText(...)", text = "Linen Cloth", color = DO,
  say = "Put {text} in the AH search", tip = "Fills in the Auction House search box (when the AH is open). Pressing Search is up to the player: the game only lets a click do that." })
MOVE_HOWS = { "bags to bank", "bank to bags", "sell junk" }
K({ key = "moveitems", group = "Do", label = "Move Items", lua = "MoveItems(\"{op}\", {text})", op0 = "bags to bank", text = "cloth", color = DO,
  say = "Move {text} {op}", tip = "Moves items one at a time: bags to bank or bank to bags while the bank is open, or sells your gray items while a vendor is open. Which ones: part of a name (cloth), an item ID, or * for everything (sell junk ignores it)." })
EXPORT_HELPERS = EXPORT_HELPERS or {}
EXPORT_HELPERS.MoveItems = table.concat({
  "-- Move Items: bags <-> bank (bank open) or gray items to a vendor (vendor open), one every 0.1 s",
  "local function BankBags()",
  "  local list = {}",
  "  if Enum and Enum.BagIndex and Enum.BagIndex.CharacterBankTab_1 then",
  "    for i = 1, 9 do local b = Enum.BagIndex[\"CharacterBankTab_\" .. i] if b then list[#list + 1] = b end end",
  "  else",
  "    list = { -1, 5, 6, 7, 8, 9, 10, 11 } -- the older bank: main bank and its bags",
  "  end",
  "  return list",
  "end",
  "local function MoveItems(how, filter)",
  "  filter = strtrim(tostring(filter or \"\")):lower()",
  "  local from = {}",
  "  if how == \"bank to bags\" then from = BankBags() else for b = 0, 4 do from[#from + 1] = b end end",
  "  local todo = {}",
  "  for _, bag in ipairs(from) do",
  "    for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do",
  "      local info = C_Container.GetContainerItemInfo(bag, slot)",
  "      if info then",
  "        local name = (info.hyperlink and info.hyperlink:match(\"%[(.-)%]\") or \"\"):lower()",
  "        local ok",
  "        if how == \"sell junk\" then ok = info.quality == 0 and not info.hasNoValue",
  "        else ok = filter == \"\" or filter == \"*\" or tostring(info.itemID) == filter or name:find(filter, 1, true) ~= nil end",
  "        if ok then todo[#todo + 1] = { bag, slot } end",
  "      end",
  "    end",
  "  end",
  "  local i = 0",
  "  if #todo > 0 then",
  "    C_Timer.NewTicker(0.1, function(t)",
  "      i = i + 1",
  "      local s = todo[i]",
  "      if not s then t:Cancel() return end",
  "      C_Container.UseContainerItem(s[1], s[2])",
  "    end, #todo + 1)",
  "  end",
  "  return #todo",
  "end",
  "",
}, "\n")
-- the same code runs in test mode
local moveFn
function LogicMoveItems(how, filter)
  if not moveFn then
    local chunk = (loadstring or load)(EXPORT_HELPERS.MoveItems .. "\nreturn MoveItems")
    moveFn = chunk and chunk()
  end
  if not moveFn then return 0 end
  local ok, n = pcall(moveFn, how, filter)
  return ok and n or 0
end
AH_SEARCH_LUA = "if AuctionHouseFrame and AuctionHouseFrame.SearchBar and AuctionHouseFrame.SearchBar.SearchBox then AuctionHouseFrame.SearchBar.SearchBox:SetText(%s) end"
local BAG_LUA = { ["open all bags"] = "OpenAllBags()", ["close all bags"] = "CloseAllBags()", ["toggle bags"] = "ToggleAllBags()",
  ["sort bags"] = "C_Container.SortBags()", ["sort bank"] = "C_Container.SortBankBags()" }
function BagActionLua(op) return BAG_LUA[op] or BAG_LUA["open all bags"] end

-- a general check
K({ key = "ifvalue", group = "If", label = "If Value Is", lua = "if {text} {op} {cmp} then", text = "{value}", op0 = "is", cmp0 = "", branch = true, color = IF,
  say = "If {text} {op} {cmp}", tip = "Compares two values (numbers as numbers): is, is not, contains, more / less than, is empty. Slash command words, slider numbers, variables..." })

LOGIC_OPS = { "is", "is not", ">", "<", ">=", "<=", "contains", "starts with", "is empty", "is not empty" }
-- how each reads (menus and the box's sentence)
LOGIC_OP_WORDS = { ["is"] = "is (equal to)", ["is not"] = "is not", [">"] = "is more than (>)", ["<"] = "is less than (<)",
  [">="] = "is at least (>=)", ["<="] = "is at most (<=)", ["contains"] = "contains", ["starts with"] = "starts with",
  ["is empty"] = "is empty", ["is not empty"] = "is not empty" }
CHAT_CHANNELS = { "SAY", "YELL", "PARTY", "RAID", "GUILD", "OFFICER", "EMOTE", "INSTANCE_CHAT" }
-- game events to pick from (any other can be typed)
GAME_EVENTS = {
  { "PLAYER_LOGIN", "you log in (once)" }, { "PLAYER_ENTERING_WORLD", "log in, reload, loading screens" },
  { "PLAYER_LEVEL_UP", "you level up ({value} = new level)" }, { "PLAYER_REGEN_DISABLED", "combat starts" },
  { "PLAYER_REGEN_ENABLED", "combat ends" }, { "PLAYER_DEAD", "you die" }, { "PLAYER_ALIVE", "you're back" },
  { "PLAYER_TARGET_CHANGED", "your target changes" }, { "UNIT_HEALTH", "someone's health changes ({value} = unit)" },
  { "PLAYER_MONEY", "your gold changes" }, { "BAG_UPDATE", "your bags change" }, { "ZONE_CHANGED_NEW_AREA", "new zone" },
  { "ZONE_CHANGED", "new sub zone" }, { "GROUP_ROSTER_UPDATE", "your group changes" }, { "CHAT_MSG_SAY", "someone says something ({value} = text)" },
  { "CHAT_MSG_GUILD", "guild chat ({value} = text)" }, { "CHAT_MSG_PARTY", "party chat ({value} = text)" },
  { "CHAT_MSG_WHISPER", "a whisper ({value} = text)" }, { "MAIL_SHOW", "the mailbox opens" }, { "MERCHANT_SHOW", "a vendor opens" },
  { "BANKFRAME_OPENED", "the bank opens" }, { "LOOT_OPENED", "the loot window opens" }, { "QUEST_ACCEPTED", "you take a quest" },
  { "QUEST_TURNED_IN", "you hand in a quest" }, { "ACHIEVEMENT_EARNED", "an achievement" }, { "UPDATE_INSTANCE_INFO", "instance info updates" },
  { "BANKFRAME_CLOSED", "the bank closes" }, { "PLAYERBANKSLOTS_CHANGED", "something moved in the bank" },
  { "GUILDBANKFRAME_OPENED", "the guild bank opens" }, { "GUILDBANKFRAME_CLOSED", "the guild bank closes" },
  { "GUILDBANKBAGSLOTS_CHANGED", "something moved in the guild bank" }, { "GUILDBANK_UPDATE_MONEY", "guild bank gold changes" },
  { "AUCTION_HOUSE_SHOW", "the Auction House opens" }, { "AUCTION_HOUSE_CLOSED", "the Auction House closes" },
  { "MERCHANT_CLOSED", "the vendor closes" }, { "MAIL_CLOSED", "the mailbox closes" }, { "MAIL_INBOX_UPDATE", "the inbox changes" },
  { "UPDATE_PENDING_MAIL", "new mail arrives" }, { "CHAT_MSG_LOOT", "you loot something ({value} = the loot line)" },
  { "TRADE_SHOW", "a trade window opens" }, { "TRADE_CLOSED", "the trade window closes" },
}

-- game info for text: {player.name}, {zone}... (what it is in test mode, and the Lua in the export)
-- On Forever UnitName gives the first name and the surname apart ("Archmage", "Naage"): the full
-- name is both
local function FullName(unit)
  local first, last = UnitName(unit)
  if not first then return "" end
  return (last and last ~= "") and (first .. " " .. last) or first
end
local FULL_NAME_LUA = "(function(u) local a, b = UnitName(u) if not a then return \"\" end return (b and b ~= \"\") and (a .. \" \" .. b) or a end)(%q)"
GAME_TOKENS = {
  ["player.name"] = { function() return FullName("player") end, FULL_NAME_LUA:format("player") },
  ["player.level"] = { function() return UnitLevel("player") or 0 end, "UnitLevel(\"player\")" },
  ["player.health"] = { function() return UnitHealth("player") or 0 end, "UnitHealth(\"player\")" },
  ["player.healthmax"] = { function() return UnitHealthMax("player") or 0 end, "UnitHealthMax(\"player\")" },
  ["player.power"] = { function() return UnitPower("player") or 0 end, "UnitPower(\"player\")" },
  ["player.powermax"] = { function() return UnitPowerMax("player") or 0 end, "UnitPowerMax(\"player\")" },
  ["player.class"] = { function() return (UnitClass("player")) or "" end, "(UnitClass(\"player\"))" },
  ["player.race"] = { function() return (UnitRace("player")) or "" end, "(UnitRace(\"player\"))" },
  ["target.name"] = { function() return FullName("target") end, FULL_NAME_LUA:format("target") },
  ["target.level"] = { function() return UnitLevel("target") or 0 end, "UnitLevel(\"target\")" },
  ["target.health"] = { function() return UnitHealth("target") or 0 end, "UnitHealth(\"target\")" },
  ["zone"] = { function() return GetZoneText and GetZoneText() or "" end, "GetZoneText()" },
  ["subzone"] = { function() return GetSubZoneText and GetSubZoneText() or "" end, "GetSubZoneText()" },
  ["realm"] = { function() return GetRealmName and GetRealmName() or "" end, "GetRealmName()" },
  ["gold"] = { function() return math.floor((GetMoney and GetMoney() or 0) / 10000) end, "math.floor(GetMoney() / 10000)" },
  ["time"] = { function() return date("%H:%M") end, "date(\"%H:%M\")" },
  ["date"] = { function() return date("%Y-%m-%d") end, "date(\"%Y-%m-%d\")" },
  ["fps"] = { function() return math.floor(GetFramerate and GetFramerate() or 0) end, "math.floor(GetFramerate())" },
  -- bags, money, mail
  ["bags.free"] = { function() local n = 0 for b = 0, 4 do n = n + ((C_Container and C_Container.GetContainerNumFreeSlots and C_Container.GetContainerNumFreeSlots(b)) or 0) end return n end,
    "(function() local n = 0 for b = 0, 4 do n = n + (C_Container.GetContainerNumFreeSlots(b) or 0) end return n end)()" },
  ["bags.slots"] = { function() local n = 0 for b = 0, 4 do n = n + ((C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerNumSlots(b)) or 0) end return n end,
    "(function() local n = 0 for b = 0, 4 do n = n + (C_Container.GetContainerNumSlots(b) or 0) end return n end)()" },
  ["money"] = { function() return C_CurrencyInfo and C_CurrencyInfo.GetCoinText and C_CurrencyInfo.GetCoinText(GetMoney and GetMoney() or 0, " ") or "" end, "C_CurrencyInfo.GetCoinText(GetMoney(), \" \")" },
  ["mail.count"] = { function() return GetInboxNumItems and (GetInboxNumItems()) or 0 end, "(GetInboxNumItems())" },
  ["mail.new"] = { function() return (HasNewMail and HasNewMail()) and "yes" or "no" end, "(HasNewMail() and \"yes\" or \"no\")" },
}
-- {count.ITEMID}: how many you carry; {total.ITEMID}: with the bank
local function ItemToken(key)
  local kind, id = key:match("^(%a+)%.(%d+)$")
  if kind == "count" then return function() return C_Item and C_Item.GetItemCount and C_Item.GetItemCount(tonumber(id)) or 0 end, "C_Item.GetItemCount(" .. id .. ")" end
  if kind == "total" then return function() return C_Item and C_Item.GetItemCount and C_Item.GetItemCount(tonumber(id), true) or 0 end, "C_Item.GetItemCount(" .. id .. ", true)" end
end
LogicItemToken = ItemToken
GAME_TOKEN_ORDER = { "player.name", "player.level", "player.health", "player.healthmax", "player.power", "player.class",
  "player.race", "target.name", "target.level", "target.health", "zone", "subzone", "realm", "gold", "money", "bags.free",
  "bags.slots", "mail.count", "mail.new", "time", "date", "fps" }

-- what each {token} is, in plain words (the {} picker and /fsm tokens show these)
GAME_TOKEN_INFO = {
  ["player.name"] = "your name", ["player.level"] = "your level", ["player.health"] = "your health",
  ["player.healthmax"] = "your most health", ["player.power"] = "your mana, rage or energy",
  ["player.powermax"] = "your most mana, rage or energy", ["player.class"] = "your class", ["player.race"] = "your race",
  ["target.name"] = "your target's name", ["target.level"] = "your target's level", ["target.health"] = "your target's health",
  ["zone"] = "the zone you're in", ["subzone"] = "the spot in the zone", ["realm"] = "your realm",
  ["time"] = "the time (hh:mm)", ["date"] = "today's date", ["fps"] = "frames per second",
  ["gold"] = "your gold (whole gold only)", ["money"] = "your money as gold, silver, copper",
  ["bags.free"] = "free bag slots", ["bags.slots"] = "all bag slots",
  ["mail.count"] = "letters in your mailbox", ["mail.new"] = "new mail? yes or no",
  ["value"] = "what started this chain (typed text, a value...)", ["args"] = "everything that came with it",
  ["var.NAME"] = "a variable (change NAME to its name)", ["saved.NAME"] = "a saved value (change NAME to its name)",
  ["count.ITEMID"] = "how many you carry (change ITEMID to the item's ID)",
  ["total.ITEMID"] = "how many you have with the bank (change ITEMID)",
}
-- the picker's groups, in order
TOKEN_GROUPS = {
  { "You", { "player.name", "player.level", "player.health", "player.healthmax", "player.power", "player.powermax", "player.class", "player.race" } },
  { "Target", { "target.name", "target.level", "target.health" } },
  { "Where & when", { "zone", "subzone", "realm", "time", "date", "fps" } },
  { "Bags, money, mail", { "gold", "money", "bags.free", "bags.slots", "mail.count", "mail.new" } },
  { "From the chain", { "value", "args" } },
  { "Your data", { "var.NAME", "saved.NAME" } },
  { "Items", { "count.ITEMID", "total.ITEMID" } },
}

-- the open project's element names, sorted
local function ElementNames()
  local names = {}
  for _, n in pairs(project and project.nodes or {}) do
    if n.name and n.name ~= "" then names[#names + 1] = n.name end
  end
  table.sort(names, function(a, b) return a:lower() < b:lower() end)
  return names
end

---Menu items (for ShowMenu) listing every {token}, grouped under title rows. onPick("{key}") when
---one is clicked. With group (a TOKEN_GROUPS title or "Elements") only that group.
function TokenMenuItems(onPick, group)
  local items = {}
  local function Add(key, info)
    items[#items + 1] = { text = "|cffffd100{" .. key .. "}|r  |cff999999" .. (info or "") .. "|r",
      func = function() if onPick then onPick("{" .. key .. "}") end end }
  end
  for _, g in ipairs(TOKEN_GROUPS) do
    if not group or group == g[1] then
      items[#items + 1] = { text = g[1], title = true }
      for _, key in ipairs(g[2]) do Add(key, GAME_TOKEN_INFO[key]) end
    end
  end
  if not group or group == "Elements" then
    items[#items + 1] = { text = "Elements", title = true }
    local names = ElementNames()
    for _, name in ipairs(names) do Add(name, "its value or text") end
    if #names == 0 then items[#items + 1] = { text = "(no elements yet)", disabled = true } end
  end
  return items
end

---Open the {} picker under owner. When everything doesn't fit on the screen, the groups come first.
function ShowTokenMenu(owner, onPick)
  local all = TokenMenuItems(onPick)
  local room = (UIParent and UIParent:GetHeight() or 768) - 40
  if #all * 18 + 12 <= room then ShowMenu(owner, all) return end
  local groups = {}
  local names = {}
  for _, g in ipairs(TOKEN_GROUPS) do names[#names + 1] = g[1] end
  names[#names + 1] = "Elements"
  groups[1] = { text = "Pick a group", title = true }
  for _, name in ipairs(names) do
    groups[#groups + 1] = { text = name .. "  >", func = function()
      local list = TokenMenuItems(onPick, name)
      list[#list + 1] = { text = "< Back", func = function() ShowTokenMenu(owner, onPick) end }
      ShowMenu(owner, list)
    end }
  end
  ShowMenu(owner, groups)
end

---Put a token into an edit box at its cursor (at the end when the box can't insert)
function InsertToken(edit, tok)
  local before = edit:GetText() or ""
  if edit.Insert then edit:Insert(tok) end
  if (edit:GetText() or "") == before then edit:SetText(before .. tok) end
end

---Compare two values the way If Value Is does (numbers as numbers, text without case)
function LogicCompare(a, op, b)
  if op == "is empty" then return a == nil or tostring(a):gsub("%s", "") == "" end
  if op == "is not empty" then return a ~= nil and tostring(a):gsub("%s", "") ~= "" end
  local x, y = tonumber(a), tonumber(b)
  if op == ">" or op == "<" or op == ">=" or op == "<=" then
    if not (x and y) then return false end
    if op == ">" then return x > y elseif op == "<" then return x < y elseif op == ">=" then return x >= y end
    return x <= y
  end
  local sa, sb = tostring(a or ""):lower():gsub("^%s+", ""):gsub("%s+$", ""), tostring(b or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if x and y then sa, sb = tostring(x), tostring(y) end
  if op == "contains" then return sa:find(sb, 1, true) ~= nil end
  if op == "starts with" then return sa:sub(1, #sb) == sb end
  if op == "is not" then return sa ~= sb end
  return sa == sb
end

-- the exported twin of LogicCompare (added to the code when an If Value Is box is used)
EXPORT_HELPERS = EXPORT_HELPERS or {}
EXPORT_HELPERS.Compare = table.concat({
  "-- If Value Is: numbers as numbers, text without case",
  "local function Compare(a, op, b)",
  "  if op == \"is empty\" then return a == nil or tostring(a):gsub(\"%s\", \"\") == \"\" end",
  "  if op == \"is not empty\" then return a ~= nil and tostring(a):gsub(\"%s\", \"\") ~= \"\" end",
  "  local x, y = tonumber(a), tonumber(b)",
  "  if op == \">\" or op == \"<\" or op == \">=\" or op == \"<=\" then",
  "    if not (x and y) then return false end",
  "    if op == \">\" then return x > y elseif op == \"<\" then return x < y elseif op == \">=\" then return x >= y end",
  "    return x <= y",
  "  end",
  "  local sa, sb = strtrim(tostring(a or \"\")):lower(), strtrim(tostring(b or \"\")):lower()",
  "  if x and y then sa, sb = tostring(x), tostring(y) end",
  "  if op == \"contains\" then return sa:find(sb, 1, true) ~= nil end",
  "  if op == \"starts with\" then return sa:sub(1, #sb) == sb end",
  "  if op == \"is not\" then return sa ~= sb end",
  "  return sa == sb",
  "end",
  "",
}, "\n")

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
    key = C("ffd860", tostring(v.key or "?")),
    op = C("80c0ff", box.kind == "ifvalue" and (LOGIC_OP_WORDS[v.op or "is"] or tostring(v.op)):gsub(" %(.-%)$", "") or tostring(v.op or "is")),
    cmp = C("ffffff", "\"" .. (tostring(v.cmp or ""):gsub("|", "||")) .. "\""),
  }
  if box.kind == "ifvalue" and (v.op == "is empty" or v.op == "is not empty") then fill.cmp = "" end
  return ((k.say or k.label):gsub("{(%w+)}", function(key) return fill[key] end))
end

---The Lua a box turns into, short (shown under its sentence; the export writes the real thing)
function LogicLuaHint(box)
  local k = LOGIC_KINDS[box.kind]
  if not (k and k.lua) then return "" end
  local v = box.v or {}
  local el = v.element and Node(v.element)
  if box.kind == "bags" then return BagActionLua(v.op) end
  if box.kind == "moveitems" then return "MoveItems(\"" .. tostring(v.op or "bags to bank") .. "\", \"" .. tostring(v.text or "") .. "\")" end
  if box.kind == "changed" and el then
    local script = (el.type == "Slider" and "OnValueChanged") or (el.type == "EditBox" and "OnEnterPressed")
      or ((el.type == "Dropdown" or el.type == "ScrollFrame" or el.type == "ColorSwatch" or el.type == "RadioGroup") and "OnPick") or (el.type == "TextArea" and "OnEditFocusLost") or "OnClick"
    return script == "OnPick" and (el.name .. ".OnPick = function(choice) ...") or (el.name .. ":HookScript(\"" .. script .. "\", ...)")
  end
  return (k.lua:gsub("{(%w+)}", function(key)
    if key == "el" then return el and el.name or "?" end
    if key == "text" then return "\"" .. tostring(v.text or "") .. "\"" end
    if key == "number" then return tostring(v.number or 0) end
    if key == "key" then return tostring(v.key or "?") end
    if key == "op" then return tostring(v.op or "") end
    if key == "cmp" then return "\"" .. tostring(v.cmp or "") .. "\"" end
    if key == "saved" then return SavedVarName(project) end
  end))
end

function LogicOuts(kind)
  local k = LOGIC_KINDS[kind]
  if not k then return {} end
  if k.branch then return { "yes", "no" } end
  return { "out" }
end
function LogicHasIn(kind) local k = LOGIC_KINDS[kind] return k and not k.event end

---The saved data table the logic's Save / Load Value use: the first SavedVariables in the .toc
function SavedVarName(p)
  p = p or project
  local first = p and TocValue and tostring(TocValue(p, "SavedVariables") or ""):match("[%a_][%w_]*")
  return first or ((p and TitleName(p.name, "MyAddon") or "MyAddon") .. "DB")
end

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
    if k.key0 then box.v.key = k.key0 end
    if k.op0 then box.v.op = k.op0 end
    if k.cmp0 then box.v.cmp = k.cmp0 end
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
        elseif (key == "text" or key == "code" or key == "key" or key == "op" or key == "cmp") and type(val) == "string" then v[key] = val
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
  elseif t == "ScrollFrame" or t == "RadioGroup" then return tostring(rawget(f, "picked") or "")
  elseif t == "ColorSwatch" then return tostring(rawget(f, "hex") or "")
  elseif t == "TextArea" then local e = rawget(f, "edit") return e and e:GetText() or ""
  elseif t == "ItemSlot" then
    local id = rawget(f, "itemID")
    return id and ((C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or tostring(id)) or ""
  else
    local fs = rawget(f, "fs") or rawget(f, "label") or rawget(f, "titleText")
    if fs and fs.GetText then return fs:GetText() or "" end
    return f.GetText and f:GetText() or ""
  end
end

local function NodeByName(name)
  for _, n in pairs(project and project.nodes or {}) do if n.name == name then return n end end
end

-- test mode's variables (fresh each test) and saved data (kept, like the real thing, per project)
LOGIC_VARS = {}
function LogicTestSaved()
  db.testSaved = db.testSaved or {}
  local key = project and project.name or "?"
  db.testSaved[key] = db.testSaved[key] or {}
  return db.testSaved[key]
end

-- what started a chain: an element id, or { value = ..., args = ... } (a slash command's words,
-- a game event's values)
local function SourceValue(src)
  if type(src) == "table" then return src.value, src.args end
  if src and Node(src) then return LogicValueOf(Node(src)), nil end
  return nil, nil
end

---Fill in {value}, {args}, {var.name}, {saved.name}, {player.name} (and the other game info),
---{elementName}; anything else stays as typed
-- Some game values are "secret" on Forever (health, power...): an addon may show them (SetText,
-- SetFormattedText, a bar's SetValue) but can't join them into a string or do math with them.
local function IsSecret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
LogicIsSecret = IsSecret

-- one {key} as its value (raw: may be a secret), or nil when it isn't a known key
local function TokenRaw(key, src)
  if key == "value" then local v = SourceValue(src) return v ~= nil and v or "" end
  if key == "args" then local _, a = SourceValue(src) return a or "" end
  -- {arg1}, {arg2}...: one of a game event's values (ENCOUNTER_END's boss name is {arg2})
  local an = key:match("^arg(%d+)$")
  if an then
    local list = type(src) == "table" and src.list
    local v = list and list[tonumber(an)]
    if v == nil then return "" end
    return v
  end
  local var = key:match("^var%.(.+)$")
  if var then return LOGIC_VARS[var] or "" end
  local sv = key:match("^saved%.(.+)$")
  if sv then local v = LogicTestSaved()[sv] return v ~= nil and v or "" end
  if GAME_TOKENS[key] then local ok, v = pcall(GAME_TOKENS[key][1]) return ok and v or "" end
  local itemFn = ItemToken(key)
  if itemFn then local ok, v = pcall(itemFn) return ok and v or 0 end
  local n = NodeByName(key)
  if n then return LogicValueOf(n) end
end

---Fill in {value}, {args}, {var.name}, {saved.name}, {player.name} (and the other game info),
---{elementName}; anything else stays as typed. A secret value shows as ? here (use LogicSetText
---to show it for real).
function LogicFill(text, src)
  return (tostring(text or ""):gsub("{([%w_%.]+)}", function(key)
    local v = TokenRaw(key, src)
    if v == nil then return nil end
    if IsSecret(v) then return "?" end
    return tostring(v)
  end))
end

---The text as a format ("%s" for each {key}) and its values, secrets left as they are
function LogicFillFormat(text, src)
  local args = {}
  local fmt = tostring(text or ""):gsub("%%", "%%%%"):gsub("{([%w_%.]+)}", function(key)
    local v = TokenRaw(key, src)
    if v == nil then return nil end
    args[#args + 1] = v
    return "%s"
  end)
  return fmt, args
end

---Put text with {keys} on a font string or button: secret values go through SetFormattedText,
---the only way the game lets an addon show them
function LogicSetText(target, text, src)
  if not (target and target.SetText) then return end
  local fmt, args = LogicFillFormat(text, src)
  local secret = false
  for _, v in ipairs(args) do if IsSecret(v) then secret = true break end end
  if secret and target.SetFormattedText then
    target:SetFormattedText(fmt, unpack(args))
  else
    target:SetText(LogicFill(text, src))
  end
end

---A Live value for a bar: a lone {key} gives its value as it is (secret or not, SetValue takes
---it); anything else becomes a number
function LogicBarValue(text, fallback)
  local key = tostring(text or ""):match("^%s*{([%w_%.]+)}%s*$")
  if key then
    local v = TokenRaw(key, nil)
    if v ~= nil and (IsSecret(v) or type(v) == "number") then return v end
    return tonumber(v) or fallback
  end
  return tonumber(LogicFill(text, nil)) or fallback
end

-- put a value into an element (Load Value)
local function PutValue(node, f, value)
  local t = node.type
  if value == nil then return end
  if (t == "Slider" or t == "StatusBar") and f.SetValue then f:SetValue(tonumber(value) or 0)
  elseif t == "Checkbox" and f.SetChecked then f:SetChecked(value == true or value == "on" or value == "true" or value == 1)
  elseif t == "Dropdown" then local fs = rawget(f, "value") if fs then fs:SetText(tostring(value)) end
  elseif t == "TextArea" then local e = rawget(f, "edit") if e then e:SetText(tostring(value)) end
  else
    local target = rawget(f, "fs") or rawget(f, "label") or rawget(f, "titleText") or f
    if target.SetText then target:SetText(tostring(value)) end
  end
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
    local target = rawget(f, "fs") or rawget(f, "edit") or rawget(f, "label") or rawget(f, "titleText") or f
    LogicSetText(target, v.text, src)
  elseif k == "print" then Print("|cff40ff40[Test]|r " .. LogicFill(v.text, src))
  elseif k == "setvar" and v.key then
    local val = LogicFill(v.text, src)
    LOGIC_VARS[v.key] = tonumber(val) or val
  elseif k == "addvar" and v.key then
    LOGIC_VARS[v.key] = (tonumber(LOGIC_VARS[v.key]) or 0) + (tonumber(v.number) or 0)
  elseif k == "getvalue" and el and v.key then
    local val = LogicValueOf(el)
    LOGIC_VARS[v.key] = tonumber(val) or val
  elseif k == "save" and v.key then
    local val = LogicFill(v.text, src)
    LogicTestSaved()[v.key] = tonumber(val) or val
  elseif k == "restore" and f and v.key then PutValue(el, f, LogicTestSaved()[v.key])
  elseif k == "bags" then
    local ok, fn = pcall(loadstring or load, BagActionLua(v.op))
    if ok and fn then pcall(fn) end
  elseif k == "moveitems" then
    local n = LogicMoveItems(v.op or "bags to bank", LogicFill(v.text, src))
    Print("|cff40ff40[Test]|r " .. (v.op or "bags to bank") .. ": " .. n .. " item" .. (n == 1 and "" or "s"))
  elseif k == "ahsearch" then
    local sb = AuctionHouseFrame and AuctionHouseFrame.SearchBar and AuctionHouseFrame.SearchBar.SearchBox
    if sb then sb:SetText(LogicFill(v.text, src)) else Print("|cff40ff40[Test]|r AH search: " .. LogicFill(v.text, src) .. " (open the Auction House to see it)") end
  elseif k == "sendchat" then
    Print("|cff40ff40[Test]|r would send to " .. tostring(v.op or "SAY") .. ": " .. LogicFill(v.text, src))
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
  elseif k == "ifchecked" or k == "ifshown" or k == "ifvalue" then
    local yes
    if k == "ifchecked" then yes = f and f.GetChecked and f:GetChecked() and true or false
    elseif k == "ifshown" then yes = f and f:IsShown() and true or false
    else yes = LogicCompare(LogicFill(v.text, src), v.op or "is", LogicFill(v.cmp, src)) end
    return LogicRunFrom(g, LogicNext(g, box.id, yes and "yes" or "no"), depth + 1, src)
  end
  return LogicRunFrom(g, nextBox, depth + 1, src)
end

---Something happened in test mode: run every chain that starts there. src: the element (id), or
---{ value, args } for a slash command / game event
function LogicFire(event, elementId, src)
  if not (TestMode() and project and project.graph) then return end
  local g = project.graph
  for _, box in pairs(g.boxes) do
    if box.kind == event and (event == "load" or box.v.element == elementId) then
      Safely("logic " .. event, LogicRunFrom, g, LogicNext(g, box.id, "out"), 0, src or elementId)
    end
  end
end

---Run one event box's chain (a slash command's Run in the Logic window, a game event, a timer)
function LogicRunBox(id, src)
  local g = project and project.graph
  local box = g and g.boxes[id]
  if not box then return end
  Safely("logic run", LogicRunFrom, g, LogicNext(g, box.id, "out"), 0, src)
end

-- while testing: the game events and timers the logic listens to, for real
local runtime = { tickers = {} }
function LogicStartRuntime()
  LogicStopRuntime()
  LOGIC_VARS = {}
  local g = project and project.graph
  if not g then return end
  runtime.frame = runtime.frame or CreateFrame("Frame")
  local wanted = {}
  for id, box in pairs(g.boxes) do
    if box.kind == "gameevent" and box.v.text and box.v.text ~= "" then
      local ev = box.v.text:upper()
      wanted[ev] = wanted[ev] or {}
      table.insert(wanted[ev], id)
    elseif box.kind == "every" then
      local secs = math.max(0.1, tonumber(box.v.number) or 1)
      runtime.tickers[#runtime.tickers + 1] = C_Timer.NewTicker(secs, function()
        if TestMode() then LogicRunBox(id, nil) end
      end)
    end
  end
  -- slash commands, registered for real while testing (gone again after)
  runtime.slashes = {}
  local n = 0
  for id, box in pairs(g.boxes) do
    if box.kind == "slash" and box.v.text and box.v.text ~= "" then
      n = n + 1
      local key = "FRAMESMITHTEST" .. n
      local cmd = box.v.text:sub(1, 1) == "/" and box.v.text:lower() or ("/" .. box.v.text:lower())
      _G["SLASH_" .. key .. "1"] = cmd
      SlashCmdList[key] = function(msg) LogicRunBox(id, { value = strtrim and strtrim(msg or "") or (msg or ""), args = msg or "" }) end
      runtime.slashes[#runtime.slashes + 1] = { key = key, cmd = cmd }
    end
  end
  runtime.events = wanted
  for ev in pairs(wanted) do
    local ok = pcall(runtime.frame.RegisterEvent, runtime.frame, ev)
    if not ok then Print("|cffff5555Logic:|r " .. ev .. " isn't a game event (On Game Event box).") end
  end
  runtime.frame:SetScript("OnEvent", function(_, ev, ...)
    if not TestMode() then return end
    local parts, list = {}, {}
    for i = 1, select("#", ...) do
      local v = (select(i, ...))
      list[i] = v
      parts[#parts + 1] = IsSecret(v) and "?" or tostring(v)
    end
    local first = (...)
    local src = { value = first ~= nil and (IsSecret(first) and "?" or tostring(first)) or "", args = table.concat(parts, " "), list = list }
    for _, id in ipairs(runtime.events and runtime.events[ev] or {}) do LogicRunBox(id, src) end
  end)
end

function LogicRuntimeFrame() return runtime.frame end

function LogicStopRuntime()
  if runtime.frame then runtime.frame:UnregisterAllEvents() end
  for _, sc in ipairs(runtime.slashes or {}) do
    SlashCmdList[sc.key] = nil
    _G["SLASH_" .. sc.key .. "1"] = nil
    if hash_SlashCmdList then hash_SlashCmdList[sc.cmd:upper()] = nil end
  end
  runtime.slashes = {}
  for _, t in ipairs(runtime.tickers) do if t.Cancel then t:Cancel() end end
  runtime.tickers = {}
end

---A slash command typed while testing ("/showcase hide"): the box with that command runs, with
---the words after it as {value}. Returns true when one matched.
function LogicTrySlash(msg)
  local g = project and project.graph
  if not (TestMode() and g) then return false end
  local cmd, rest = tostring(msg or ""):match("^%s*(/?%S+)%s*(.-)%s*$")
  if not cmd then return false end
  if cmd:sub(1, 1) ~= "/" then cmd = "/" .. cmd end
  local hit = false
  for id, box in pairs(g.boxes) do
    if box.kind == "slash" then
      local c = tostring(box.v.text or ""):lower()
      if c:sub(1, 1) ~= "/" then c = "/" .. c end
      if c == cmd:lower() then hit = true; LogicRunBox(id, { value = rest, args = rest }) end
    end
  end
  return hit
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
  elseif t == "ScrollFrame" or t == "RadioGroup" then return "(" .. var .. ".picked or \"\")"
  elseif t == "ColorSwatch" then return "(" .. var .. ".hex or \"\")"
  elseif t == "TextArea" then return var .. ".edit:GetText()"
  elseif t == "ItemSlot" then return "(C_Item.GetItemNameByID(" .. var .. ".itemID) or \"\")"
  elseif t == "Label" or t == "Button" then return var .. ":GetText()"
  end
  return "\"\""
end

-- {key} as Lua (nil: stays as typed). src: the element that started the chain, or
-- { expr = "...", args = "..." } (a slash command's msg, a game event's values)
local function TokenExpr(ctx, key, src)
  if key == "value" then
    if type(src) == "table" and src.expr then
      if src.expr == "value" then ctx.usesEventValue = true end
      return "tostring(" .. src.expr .. " or \"\")"
    end
    if type(src) == "table" and src.type then return ValueExpr(ctx, src) end
    return "\"\""
  end
  if key == "args" then
    if type(src) == "table" and src.args == "args" then ctx.usesEventArgs = true end
    return (type(src) == "table" and src.args) and ("tostring(" .. src.args .. " or \"\")") or "\"\""
  end
  -- {arg1}, {arg2}...: one of a game event's values, as it is (inside the event handler)
  local an = key:match("^arg(%d+)$")
  if an then
    if type(src) == "table" and src.args == "args" then return "(select(" .. an .. ", ...) or \"\")" end
    return "\"\""
  end
  local var = key:match("^var%.([%w_]+)$")
  if var then ctx.usesVars = true return "tostring(vars." .. var .. " or \"\")" end
  local sv = key:match("^saved%.([%w_]+)$")
  if sv then ctx.usesSaved = true return "tostring(" .. SavedVarName(ctx.p) .. "." .. sv .. " or \"\")" end
  if GAME_TOKENS[key] then return GAME_TOKENS[key][2] end
  local _, itemLua = ItemToken(key)
  if itemLua then return itemLua end
  local n = NodeByName(key)
  if n then return ValueExpr(ctx, n) end
end

---Text with {value} / {name} / {player.level}... in it as a Lua expression
---("Volume: " .. math.floor(volume:GetValue() + 0.5))
local function TextExpr(ctx, text, src)
  text = tostring(text or "")
  local parts, pos = {}, 1
  for s, key, e in text:gmatch("(){([%w_%.]+)}()") do
    local expr = TokenExpr(ctx, key, src)
    if expr then
      if s > pos then parts[#parts + 1] = Quote(text:sub(pos, s - 1)) end
      parts[#parts + 1] = (expr:find("^%(") or expr:find(":GetText%(%)$") or expr:find("^tostring%(") or expr == "\"\"") and expr or ("tostring(" .. expr .. ")")
      pos = e
    end
  end
  if #parts == 0 then return Quote(text) end
  if pos <= #text then parts[#parts + 1] = Quote(text:sub(pos)) end
  return table.concat(parts, " .. ")
end

function LogicTextExpr(ctx, text, src) return TextExpr(ctx, text, src) end

-- How exported code puts text with {keys} on something: SetFormattedText with the values as they
-- are (some are secret on Forever: health, power... they can only be shown, never joined into a
-- string). Text without keys: plain SetText.
local function SetTextCall(ctx, target, text, src)
  text = tostring(text or "")
  local fmt, args, pos = {}, {}, 1
  for s, key, e in text:gmatch("(){([%w_%.]+)}()") do
    local expr = TokenExpr(ctx, key, src)
    if expr then
      fmt[#fmt + 1] = text:sub(pos, s - 1):gsub("%%", "%%%%")
      fmt[#fmt + 1] = "%s"
      args[#args + 1] = expr
      pos = e
    end
  end
  if #args == 0 then return target .. ":SetText(" .. Quote(text) .. ")" end
  fmt[#fmt + 1] = text:sub(pos):gsub("%%", "%%%%")
  return target .. ":SetFormattedText(" .. Quote(table.concat(fmt)) .. ", " .. table.concat(args, ", ") .. ")"
end
LogicSetTextCall = SetTextCall

-- a bar's Live value as Lua: a lone {key} as it is (SetValue takes secrets), else a number
local function BarExpr(ctx, text, fallback)
  local key = tostring(text or ""):match("^%s*{([%w_%.]+)}%s*$")
  local expr = key and TokenExpr(ctx, key, nil)
  if expr and not expr:find("^tostring%(") and not expr:find(":GetText%(%)$") then return "(" .. expr .. " or " .. fallback .. ")" end
  return "(tonumber(" .. TextExpr(ctx, text, nil) .. ") or " .. fallback .. ")"
end

---Live text / bar values (the Live properties) as Lua: one ticker for all of them, twice a second
function LiveLines(ctx, p)
  local inner = {}
  local ids = {}
  for id in pairs(p.nodes) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local n = p.nodes[id]
    local var = ctx:VarOf(n)
    local live = n.props and n.props.live
    if (n.type == "Label" or n.type == "Button") and type(live) == "string" and live ~= "" then
      inner[#inner + 1] = "  " .. SetTextCall(ctx, var, live, nil)
    elseif n.type == "StatusBar" then
      local lv, lm = n.props and n.props.liveValue, n.props and n.props.liveMax
      if type(lm) == "string" and lm ~= "" then
        inner[#inner + 1] = "  " .. var .. ":SetMinMaxValues(" .. tostring(Prop(n, "min") or 0) .. ", " .. BarExpr(ctx, lm, tostring(Prop(n, "max") or 100)) .. ")"
      end
      if type(lv) == "string" and lv ~= "" then
        inner[#inner + 1] = "  " .. var .. ":SetValue(" .. BarExpr(ctx, lv, "0") .. ")"
      end
    end
  end
  if #inner == 0 then return {} end
  local out = { "-- Live text and values (they keep themselves up to date)", "local function UpdateLive()" }
  for _, l in ipairs(inner) do out[#out + 1] = l end
  out[#out + 1] = "end"
  out[#out + 1] = "UpdateLive()"
  out[#out + 1] = "C_Timer.NewTicker(0.5, UpdateLive)"
  return out
end

---While designing and testing: the Live properties, filled in twice a second
function UpdateLiveWidgets()
  if not (project and Designing and Designing()) then return end
  for id, n in pairs(project.nodes) do
    local f = WidgetOf(id)
    if f and n.props then
      if (n.type == "Label" or n.type == "Button") and type(n.props.live) == "string" and n.props.live ~= "" then
        local target = rawget(f, "fs") or f
        LogicSetText(target, n.props.live, nil)
      elseif n.type == "StatusBar" then
        if type(n.props.liveMax) == "string" and n.props.liveMax ~= "" and f.SetMinMaxValues then
          f:SetMinMaxValues(Prop(n, "min") or 0, LogicBarValue(n.props.liveMax, Prop(n, "max") or 100))
        end
        if type(n.props.liveValue) == "string" and n.props.liveValue ~= "" and f.SetValue then
          f:SetValue(LogicBarValue(n.props.liveValue, 0))
        end
      end
    end
  end
end
if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(0.5, function() Safely("live", UpdateLiveWidgets) end) end

-- a value to store: a plain number stays a number, anything else is the text
local function StoreExpr(ctx, text, src)
  text = tostring(text or "")
  if tonumber(text) then return text end
  local only = text:match("^{([%w_%.]+)}$")
  local e = TextExpr(ctx, text, src)
  if only then return "(tonumber(" .. e .. ") or " .. e .. ")" end
  return e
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
    if el.type == "Checkbox" then L(SetTextCall(ctx, var .. ".label", v.text, src))
    elseif el.type == "TextArea" then L(var .. ".edit:SetText(" .. tx .. ")")
    elseif el.type == "Window" then
      if Prop(el, "template") == "BasicFrameTemplateWithInset" then L(SetTextCall(ctx, var .. ".TitleText", v.text, src))
      else L(var .. ":SetTitle(" .. tx .. ")") end
    else L(SetTextCall(ctx, var, v.text, src)) end
  elseif k == "print" then L("print(" .. TextExpr(ctx, v.text, src) .. ")")
  elseif k == "setvar" and v.key then
    ctx.usesVars = true
    L("vars." .. VarName(v.key, "value") .. " = " .. StoreExpr(ctx, v.text, src))
  elseif k == "getvalue" and var and v.key then
    ctx.usesVars = true
    L("vars." .. VarName(v.key, "value") .. " = " .. ValueExpr(ctx, el))
  elseif k == "addvar" and v.key then
    ctx.usesVars = true
    local name = "vars." .. VarName(v.key, "value")
    L(name .. " = (tonumber(" .. name .. ") or 0) + " .. (tonumber(v.number) or 0))
  elseif k == "save" and v.key then
    ctx.usesSaved = true
    L(SavedVarName(ctx.p) .. "." .. VarName(v.key, "value") .. " = " .. StoreExpr(ctx, v.text, src))
  elseif k == "restore" and var and v.key then
    ctx.usesSaved = true
    local sv = SavedVarName(ctx.p) .. "." .. VarName(v.key, "value")
    local t = el.type
    L("if " .. sv .. " ~= nil then")
    if t == "Slider" or t == "StatusBar" then L("  " .. var .. ":SetValue(tonumber(" .. sv .. ") or 0)")
    elseif t == "Checkbox" then L("  " .. var .. ":SetChecked(" .. sv .. " == true or " .. sv .. " == \"on\")")
    elseif t == "Dropdown" then L("  " .. var .. ".value:SetText(tostring(" .. sv .. "))")
    elseif t == "TextArea" then L("  " .. var .. ".edit:SetText(tostring(" .. sv .. "))")
    else L("  " .. var .. ":SetText(tostring(" .. sv .. "))") end
    L("end")
  elseif k == "bags" then
    L(BagActionLua(v.op))
  elseif k == "moveitems" then
    ctx.helpers.MoveItems = true
    L("MoveItems(" .. Quote(v.op or "bags to bank") .. ", " .. TextExpr(ctx, v.text, src) .. ")")
  elseif k == "ahsearch" then
    L(AH_SEARCH_LUA:format(TextExpr(ctx, v.text, src)))
  elseif k == "sendchat" then
    L("SendChatMessage(" .. TextExpr(ctx, v.text, src) .. ", " .. Quote(v.op or "SAY") .. ")")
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
  elseif ((k == "ifchecked" or k == "ifshown") and var) or k == "ifvalue" then
    if k == "ifvalue" then
      ctx.helpers.Compare = true
      L("if Compare(" .. TextExpr(ctx, v.text, src) .. ", " .. Quote(v.op or "is") .. ", " .. TextExpr(ctx, v.cmp, src) .. ") then")
    else
      L("if " .. var .. (k == "ifchecked" and ":GetChecked()" or ":IsShown()") .. " then")
    end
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
  local events, eventBodies = {}, {}
  ctx.p = p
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
      local src = el
      if box.kind == "slash" then src = { expr = "strtrim(msg or \"\")", args = "msg" }
      elseif box.kind == "gameevent" then src = { expr = "value", args = "args" } end
      Statements(ctx, g, first, 1, 0, body, src)
      local var = el and ctx:VarOf(el)
      if #body > 0 then
        if box.kind == "gameevent" then
          local ev = tostring(box.v.text or ""):upper():gsub("[^%w_]", "")
          if ev ~= "" then
            events[#events + 1] = ev
            eventBodies[#eventBodies + 1] = { event = ev, body = body, say = LogicSentence(box, true) }
          end
        elseif box.kind == "every" then
          lines[#lines + 1] = "-- Logic: " .. LogicSentence(box, true)
          lines[#lines + 1] = "C_Timer.NewTicker(" .. math.max(0.1, tonumber(box.v.number) or 1) .. ", function()"
          for _, b in ipairs(body) do lines[#lines + 1] = b end
          lines[#lines + 1] = "end)"
        elseif box.kind == "load" then
          lines[#lines + 1] = "-- Logic: when it loads"
          lines[#lines + 1] = "do"
          for _, b in ipairs(body) do lines[#lines + 1] = b end
          lines[#lines + 1] = "end"
        elseif box.kind == "slash" then
          slashes[#slashes + 1] = { command = box.v.text or "/mycommand", body = body }
        elseif var then
          local script = HOOKS[box.kind]
          if box.kind == "changed" then
            script = (el.type == "Slider" and "OnValueChanged") or (el.type == "EditBox" and "OnEnterPressed") or (el.type == "TextArea" and "OnEditFocusLost")
              or ((el.type == "Dropdown" or el.type == "ScrollFrame" or el.type == "ColorSwatch" or el.type == "RadioGroup") and "OnPick") or "OnClick"
          elseif box.kind == "click" and el.type == "ScrollFrame" then
            script = "OnPick"
          end
          lines[#lines + 1] = "-- Logic: " .. LogicSentence(box, true)
          if script == "OnPick" then
            -- (keeps one set before: a list or dropdown can have both On Click and On Change)
            lines[#lines + 1] = "do"
            lines[#lines + 1] = "  local before = " .. var .. ".OnPick"
            lines[#lines + 1] = "  " .. var .. ".OnPick = function(...)"
            lines[#lines + 1] = "    if before then before(...) end"
            for _, b in ipairs(body) do lines[#lines + 1] = "  " .. b end
            lines[#lines + 1] = "  end"
            lines[#lines + 1] = "end"
          else
            lines[#lines + 1] = (el.type == "TextArea" and (var .. ".edit") or var) .. ":HookScript(" .. Quote(script) .. ", function()"
            for _, b in ipairs(body) do lines[#lines + 1] = b end
            lines[#lines + 1] = "end)"
          end
        end
      end
    end
  end
  -- game events: one frame listens to all of them
  if #eventBodies > 0 then
    lines[#lines + 1] = "-- Logic: game events"
    lines[#lines + 1] = "local gameEvents = CreateFrame(\"Frame\")"
    local seen = {}
    for _, ev in ipairs(events) do
      if not seen[ev] then seen[ev] = true; lines[#lines + 1] = "gameEvents:RegisterEvent(" .. Quote(ev) .. ")" end
    end
    lines[#lines + 1] = "gameEvents:SetScript(\"OnEvent\", function(_, event, ...)"
    if ctx.usesEventValue then lines[#lines + 1] = "  local value = ... -- the event's first value ({value})" end
    if ctx.usesEventArgs then lines[#lines + 1] = "  local args = strjoin(\" \", tostringall(...)) -- all of them ({args})" end
    for i, eb in ipairs(eventBodies) do
      lines[#lines + 1] = "  " .. (i == 1 and "if" or "elseif") .. " event == " .. Quote(eb.event) .. " then -- " .. eb.say
      for _, b in ipairs(eb.body) do lines[#lines + 1] = "  " .. b end
    end
    lines[#lines + 1] = "  end"
    lines[#lines + 1] = "end)"
  end
  -- what the boxes need first: variables, the saved data table
  local pre = {}
  if ctx.usesVars then pre[#pre + 1] = "local vars = {} -- Set Variable / Add to Variable ({var.name})" end
  if ctx.usesSaved then
    local sv = SavedVarName(p)
    pre[#pre + 1] = sv .. " = " .. sv .. " or {} -- saved data (in the .toc): Save Value / Load Value"
  end
  for i = #pre, 1, -1 do table.insert(lines, 1, pre[i]) end
  return lines, slashes
end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Logic.lua"] = VERSION
