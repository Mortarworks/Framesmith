-- Framesmith by generalwrex. Created 2026-12-03.
-- Read the LICENSE file before using any of this code.
-- Framesmith: Core/Samples.lua
-- Sample projects: small designs with their logic already wired up, to look at, test and pull
-- apart. Each one opens as a new project of its own (yours to change), with the Logic window open.
-- /fsm sample, the Samples button in Projects, or Samples in the Logic window.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local function Add(typeKey, parent, name, x, y, w, h, props)
  local n = AddNode(typeKey, parent and parent.id, x, y, props, w, h)
  n.name = UniqueName(name)
  return n
end

local function Named(name)
  for _, n in pairs(project.nodes) do if n.name == name then return n end end
end

-- a chain: first box, then each next one on its out cable
local function Chain(...)
  local boxes = { ... }
  for i = 1, #boxes - 1 do LogicLink(boxes[i].id, "out", boxes[i + 1].id) end
  return boxes[1]
end

local function Box(kind, values) return LogicAddBox(kind, 0, 0, values) end

-- an element on a tab page of a Tabs element
local function OnTab(tabs, page, typeKey, name, x, y, w, h, props)
  tabs.props.page = page
  local n = Add(typeKey, tabs, name, x, y, w, h, props)
  n.tab = page
  return n
end

SAMPLES = {
  { key = "showcase", label = "Showcase: every element and every box",
    about = "A whole sample addon: a tabbed window with every element type, and logic using every event, action and branch. /showcase toggles it in test mode and in the export.",
    make = function()
      local w = Add("Window", nil, "showcase", nil, nil, 560, 400, { title = "Showcase" })
      local t = Add("Tabs", w, "pages", 10, -28, 540, 362, { tabs = "Controls, Pictures, About, Extras" })
      t.fill, t.inset, t.insetTop = true, 10, 28
      -- page 1: controls
      local enable = OnTab(t, 1, "Checkbox", "enableBox", 16, -14, 26, 26, { text = "Enabled", checked = true })
      local level = OnTab(t, 1, "Slider", "level", 40, -70, 180, 17, { label = "Level", min = 1, max = 60, value = 30, step = 1 })
      local levelText = OnTab(t, 1, "Label", "levelText", 240, -66, 150, 20, { text = "Level: 30", justifyH = "LEFT", font = "GameFontHighlight" })
      local progress = OnTab(t, 1, "StatusBar", "progress", 16, -112, 370, 16, { value = 0, color = { 0.25, 0.6, 1, 1 } })
      local nameBox = OnTab(t, 1, "EditBox", "nameBox", 22, -146, 180, 24, { text = "Natop" })
      local greet = OnTab(t, 1, "Button", "greet", 214, -146, 100, 24, { text = "Greet", action = "none" })
      local reset = OnTab(t, 1, "Button", "reset", 318, -146, 70, 24, { text = "Reset", action = "none" })
      local sizePick = OnTab(t, 1, "Dropdown", "sizePick", 16, -186, 150, 24, { options = "Small, Medium, Large", selected = 2 })
      local status = OnTab(t, 1, "Label", "status", 180, -190, 210, 18, { text = "Ready.", justifyH = "LEFT", font = "GameFontHighlightSmall", color = { 0.7, 0.7, 0.7, 1 } })
      -- page 2: pictures and a list
      OnTab(t, 2, "Texture", "icon", 16, -14, 48, 48, { texture = "Interface\\Icons\\Spell_Arcane_Blink" })
      OnTab(t, 2, "Label", "iconText", 76, -20, 300, 36, { text = "A picture, a divider, a panel you can show and hide, and a scroll list.", justifyH = "LEFT", justifyV = "TOP" })
      OnTab(t, 2, "Line", "divider", 16, -72, 370, 2)
      local infoBtn = OnTab(t, 2, "Button", "infoBtn", 16, -84, 110, 22, { text = "Info panel", action = "none" })
      local info = OnTab(t, 2, "Frame", "infoPanel", 136, -82, 250, 60, { backdrop = "tooltip" })
      Add("Label", info, "infoText", 10, -10, 230, 40, { text = "Shown and hidden by an If Shown box.", justifyH = "LEFT", justifyV = "TOP", font = "GameFontHighlightSmall" })
      local list = OnTab(t, 2, "ScrollFrame", "list", 16, -152, 370, 90, { inner = 200 })
      for i = 1, 8 do
        Add("Label", list, "row" .. i, 8, -6 - (i - 1) * 22, 300, 20, { text = "Row " .. i, justifyH = "LEFT", font = "GameFontHighlight" })
      end
      -- page 3: about
      OnTab(t, 3, "Label", "aboutText", 16, -16, 370, 80, { text = "Made with Framesmith. Every box kind is used in this sample's logic: open the Logic window and follow the cables.", justifyH = "LEFT", justifyV = "TOP", font = "GameFontHighlight" })
      local close = OnTab(t, 3, "Button", "closeBtn", 16, -110, 100, 24, { text = "Close", action = "none" })
      local sayHi = OnTab(t, 3, "Button", "sayHi", 124, -110, 110, 24, { text = "Say hi in /say", action = "none" })
      local clock = OnTab(t, 3, "Label", "clock", 16, -150, 370, 20, { text = "...", justifyH = "LEFT", font = "GameFontHighlightSmall", color = { 0.6, 0.8, 1, 1 } })
      -- page 4: the extra controls (radio, color, notes, an item, a model, the paperdoll)
      local size = OnTab(t, 4, "RadioGroup", "sizeChoice", 16, -14, 140, 64, { options = "Small, Medium, Large", selected = 2 })
      local col = OnTab(t, 4, "ColorSwatch", "accent", 16, -92, 26, 26, { text = "Accent color", color = { 1, 0.5, 0, 1 } })
      local notes = OnTab(t, 4, "TextArea", "notes", 16, -128, 200, 90, { text = "Notes are kept between sessions." })
      OnTab(t, 4, "ItemSlot", "hearth", 16, -230, 37, 37, { item = 6948, count = true })
      OnTab(t, 4, "Model", "me", 230, -14, 90, 140, { unit = "player" })
      OnTab(t, 4, "PaperDoll", "gear", 330, -8, 190, 300, { slot = 26 })
      local extrasText = OnTab(t, 4, "Label", "extrasText", 60, -240, 160, 30, { text = "", justifyH = "LEFT", font = "GameFontHighlightSmall" })
      t.props.page = 1

      -- logic: every event...
      -- your own code: a helper function made once on load, called later from a click
      Chain(Box("load"), Box("hide", { element = info.id }), Box("setvar", { key = "greets", text = "0" }),
        Box("restore", { key = "level", element = level.id }), Box("code", { code = table.concat({
        "-- helpers the other Lua boxes can call",
        "ShowcaseUtil = ShowcaseUtil or {}",
        "function ShowcaseUtil.Title(name)",
        "  name = strtrim(name or \"\")",
        "  if name == \"\" then return \"Stranger\" end",
        "  return (name:gsub(\"^%l\", string.upper))",
        "end",
        "function ShowcaseUtil.Rank(lvl)",
        "  if lvl >= 60 then return \"max level\" elseif lvl >= 40 then return \"veteran\" end",
        "  return \"adventurer\"",
        "end",
      }, "\n") }), Box("print", { text = "Showcase loaded. Type /showcase." }))
      -- a slash command with words after it: "/showcase reset" resets, plain "/showcase" toggles
      local word = Box("ifvalue", { text = "{value}", op = "is", cmp = "reset" })
      Chain(Box("slash", { text = "/showcase" }), word)
      LogicLink(word.id, "yes", Chain(Box("setvalue", { element = level.id, number = 30 }), Box("print", { text = "Showcase reset." })).id)
      LogicLink(word.id, "no", Box("toggle", { element = w.id }).id)
      -- the game's own events and a timer
      Chain(Box("gameevent", { text = "PLAYER_LEVEL_UP" }), Box("print", { text = "Ding! Level {value}, {player.name}!" }))
      Chain(Box("every", { number = 1 }), Box("settext", { element = clock.id, text = "{time}  ·  {zone}  ·  {player.health} / {player.healthmax} health  ·  {gold} gold" }))
      -- variables: count the greetings, say something on the third
      local many = Box("ifvalue", { text = "{var.greets}", op = ">=", cmp = "3" })
      Chain(Box("click", { element = greet.id }), Box("addvar", { key = "greets", number = 1 }), Box("getvalue", { key = "who", element = nameBox.id }), many)
      LogicLink(many.id, "no", Box("print", { text = "(hello number {var.greets} from {var.who})" }).id)
      LogicLink(many.id, "yes", Box("print", { text = "That's {var.greets} hellos now." }).id)
      -- saved data: the level slider is remembered between sessions
      Chain(Box("changed", { element = level.id }), Box("save", { key = "level", text = "{value}" }))
      -- a list you can click: the picked row shows on the page
      Chain(Box("changed", { element = list.id }), Box("settext", { element = Named("iconText").id, text = "You picked {value}." }))
      -- bags and the Auction House
      local sortB = OnTab(t, 3, "Button", "sortBags", 242, -110, 110, 24, { text = "Sort my bags", action = "none" })
      local junkB = OnTab(t, 3, "Button", "junkOut", 242, -78, 110, 24, { text = "Sell my junk", action = "none" })
      Chain(Box("click", { element = junkB.id }), Box("moveitems", { op = "sell junk", text = "*" }))
      Chain(Box("click", { element = sortB.id }), Box("bags", { op = "sort bags" }), Box("print", { text = "{bags.free} of {bags.slots} bag slots free, {money}." }))
      Chain(Box("gameevent", { text = "AUCTION_HOUSE_SHOW" }), Box("ahsearch", { text = "Linen Cloth" }))
      -- the extras: picks, a color and notes that are remembered
      Chain(Box("changed", { element = size.id }), Box("settext", { element = extrasText.id, text = "Size: {value}" }))
      Chain(Box("changed", { element = col.id }), Box("settext", { element = extrasText.id, text = "Color: {value}" }))
      Chain(Box("changed", { element = notes.id }), Box("save", { key = "notes", text = "{value}" }))
      Chain(Box("shown", { element = notes.id }), Box("restore", { key = "notes", element = notes.id }))
      -- chat: only when you click it
      Chain(Box("click", { element = sayHi.id }), Box("sendchat", { text = "Hi from {player.name}!", op = "SAY" }))
      Chain(Box("shown", { element = w.id }), Box("sound", { number = 856 }))
      Chain(Box("hidden", { element = w.id }), Box("print", { text = "Showcase closed." }))
      Chain(Box("changed", { element = level.id }), Box("settext", { element = levelText.id, text = "Level: {value}" }))
      Chain(Box("changed", { element = sizePick.id }), Box("settext", { element = status.id, text = "Size: {value}" }))
      -- ...every action...
      Chain(Box("click", { element = greet.id }), Box("print", { text = "Hello, {nameBox}! Level {level}, size {sizePick}." }),
        Box("setvalue", { element = progress.id, number = 100 }), Box("wait", { number = 1 }),
        Box("setvalue", { element = progress.id, number = 0 }), Box("settext", { element = status.id, text = "Greeted {nameBox}." }),
        Box("code", { code = table.concat({
          "-- your elements are there by name (nameBox, level...), like in the exported code",
          "local lvl = math.floor(level:GetValue() + 0.5)",
          "print(ShowcaseUtil.Title(nameBox:GetText()) .. \" is a level \" .. lvl .. \" \" .. ShowcaseUtil.Rank(lvl) .. \".\")",
        }, "\n") }))
      Chain(Box("click", { element = reset.id }), Box("check", { element = enable.id, bool = true }),
        Box("setvalue", { element = level.id, number = 30 }), Box("code", { code = "print(\"Reset (this line is your own Lua)\")" }))
      Chain(Box("click", { element = close.id }), Box("hide", { element = w.id }))
      -- ...and both branches
      local ticked = Box("ifchecked", { element = enable.id })
      Chain(Box("changed", { element = enable.id }), ticked)
      LogicLink(ticked.id, "yes", Chain(Box("show", { element = greet.id }), Box("settext", { element = status.id, text = "Enabled." })).id)
      LogicLink(ticked.id, "no", Chain(Box("hide", { element = greet.id }), Box("settext", { element = status.id, text = "Disabled." })).id)
      local shownQ = Box("ifshown", { element = info.id })
      Chain(Box("click", { element = infoBtn.id }), shownQ)
      LogicLink(shownQ.id, "yes", Box("hide", { element = info.id }).id)
      LogicLink(shownQ.id, "no", Box("show", { element = info.id }).id)
      -- and its .toc, ready to export as an addon
      if SetTocValue then
        SetTocValue(project, "Folder", "Showcase")
        SetTocValue(project, "Title", "Showcase")
        SetTocValue(project, "Notes", "Every Framesmith element and logic box in one addon.")
        SetTocValue(project, "Slash", "/showcase")
        SetTocValue(project, "SavedVariables", "ShowcaseDB")
        SetTocValue(project, "Minimap", "Interface\\Icons\\Spell_Arcane_Blink")
        SetTocValue(project, "Compartment", true)
        SetTocValue(project, "IconTexture", "Interface\\Icons\\Spell_Arcane_Blink")
      end
    end },
  { key = "bank", label = "Bank helper",
    about = "When the bank opens, cloth and herbs go into it on their own (you pick what in a text box, remembered); a button takes them back out.",
    make = function()
      local w = Add("Window", nil, "bankHelper", nil, nil, 300, 170, { title = "Bank Helper" })
      Add("Label", w, "what", 20, -36, 260, 16, { text = "What goes to the bank (part of a name):", justifyH = "LEFT", font = "GameFontNormalSmall" })
      local box = Add("EditBox", w, "filter", 26, -56, 248, 24, { text = "cloth" })
      local auto = Add("Checkbox", w, "autoBank", 20, -86, 26, 26, { text = "Do it when the bank opens", checked = true })
      local back = Add("Button", w, "takeBack", 20, -126, 124, 24, { text = "Take it back", action = "none" })
      local now = Add("Button", w, "bankNow", 156, -126, 124, 24, { text = "Bank it now", action = "none" })
      local yes = Box("ifchecked", { element = auto.id })
      Chain(Box("gameevent", { text = "BANKFRAME_OPENED" }), yes)
      LogicLink(yes.id, "yes", Chain(Box("moveitems", { op = "bags to bank", text = "{filter}" }), Box("print", { text = "Banked your {filter}." })).id)
      Chain(Box("click", { element = now.id }), Box("moveitems", { op = "bags to bank", text = "{filter}" }))
      Chain(Box("click", { element = back.id }), Box("moveitems", { op = "bank to bags", text = "{filter}" }))
      Chain(Box("changed", { element = box.id }), Box("save", { key = "filter", text = "{value}" }))
      Chain(Box("changed", { element = auto.id }), Box("save", { key = "auto", text = "{value}" }))
      Chain(Box("load"), Box("restore", { key = "filter", element = box.id }), Box("restore", { key = "auto", element = auto.id }))
      SetTocValue(project, "SavedVariables", "BankHelperDB")
      SetTocValue(project, "Shown", true)
    end },
  { key = "junk", label = "Junk seller",
    about = "Sells your gray items as soon as you open a vendor, and says how much gold you have after.",
    make = function()
      local w = Add("Window", nil, "junkWindow", nil, nil, 260, 110, { title = "Junk Seller" })
      local on = Add("Checkbox", w, "sellJunk", 20, -40, 26, 26, { text = "Sell gray items at vendors", checked = true })
      local yes = Box("ifchecked", { element = on.id })
      Chain(Box("gameevent", { text = "MERCHANT_SHOW" }), yes)
      LogicLink(yes.id, "yes", Chain(Box("moveitems", { op = "sell junk", text = "*" }), Box("wait", { number = 2 }), Box("print", { text = "Junk sold. You have {money}." })).id)
      Chain(Box("changed", { element = on.id }), Box("save", { key = "on", text = "{value}" }))
      Chain(Box("load"), Box("restore", { key = "on", element = on.id }))
      SetTocValue(project, "SavedVariables", "JunkSellerDB")
    end },
  { key = "shopping", label = "AH shopping list",
    about = "A list of things to buy: click one and it goes into the Auction House search box (press Search yourself).",
    make = function()
      local w = Add("Window", nil, "shopping", nil, nil, 240, 260, { title = "Shopping List" })
      local list = Add("ScrollFrame", w, "items", 10, -28, 220, 190, { inner = 200 })
      list.fill, list.inset, list.insetTop = true, 10, 28
      for i, name in ipairs({ "Linen Cloth", "Wool Cloth", "Copper Ore", "Peacebloom", "Silverleaf", "Light Leather" }) do
        Add("Label", list, "item" .. i, 6, -6 - (i - 1) * 22, 190, 20, { text = name, justifyH = "LEFT", font = "GameFontHighlight" })
      end
      Chain(Box("changed", { element = list.id }), Box("ahsearch", { text = "{value}" }), Box("print", { text = "Searching for {value}: press Search." }))
      Chain(Box("gameevent", { text = "AUCTION_HOUSE_SHOW" }), Box("show", { element = w.id }))
      Chain(Box("gameevent", { text = "AUCTION_HOUSE_CLOSED" }), Box("hide", { element = w.id }))
    end },
  { key = "combat", label = "Combat alert",
    about = "A red banner when combat starts, gone when it ends, with a sound and a count of fights this session.",
    make = function()
      local f = Add("Frame", nil, "combatBanner", nil, nil, 240, 40, { backdrop = "flat", bg = { 0.5, 0, 0, 0.75 }, edge = { 1, 0.2, 0.2, 1 } })
      local l = Add("Label", f, "combatText", 10, -10, 220, 20, { text = "IN COMBAT", font = "GameFontNormalLarge", color = { 1, 0.3, 0.3, 1 } })
      Chain(Box("load"), Box("hide", { element = f.id }), Box("setvar", { key = "fights", text = "0" }))
      Chain(Box("gameevent", { text = "PLAYER_REGEN_DISABLED" }), Box("addvar", { key = "fights", number = 1 }),
        Box("settext", { element = l.id, text = "IN COMBAT (fight {var.fights})" }), Box("show", { element = f.id }), Box("sound", { number = 8959 }))
      Chain(Box("gameevent", { text = "PLAYER_REGEN_ENABLED" }), Box("hide", { element = f.id }))
      SetTocValue(project, "Shown", true)
    end },
  { key = "lootme", label = "LootMe: loot reminder",
    about = "A big LOOT THE BOSS! banner when a boss you fought dies (or a rare, from the Lua box on load), with a raid warning sound, until you open the loot. Click it to close it; /lmtest shows it.",
    make = function()
      -- the banner: no box, just big text with a bag on each side
      local f = Add("Frame", nil, "lootBanner", nil, nil, 460, 76, { backdrop = "none" })
      f.anchor.point, f.anchor.relPoint, f.anchor.x, f.anchor.y = "TOP", "TOP", 0, -110
      local click = Add("Button", f, "bannerClick", 0, 0, 460, 76, { style = "plain", text = "", action = "none" })
      local title = Add("Label", f, "lootText", 64, -4, 332, 42, { text = "LOOT THE BOSS!", font = "GameFontNormalHuge", color = { 1, 0.82, 0, 1 } })
      Add("Texture", f, "bagLeft", 20, -10, 32, 32, { texture = "Interface\\Icons\\INV_Misc_Bag_10" })
      Add("Texture", f, "bagRight", 408, -10, 32, 32, { texture = "Interface\\Icons\\INV_Misc_Bag_10" })
      local name = Add("Label", f, "bossName", 64, -48, 332, 22, { text = "Boss name", font = "GameFontHighlightLarge", color = { 1, 1, 1, 1 } })
      -- on load: hidden; the big title font; rares seen on target, focus, mouseover and nameplates
      Chain(Box("load"), Box("hide", { element = f.id }), Box("code", { code = [==[
-- The big title, like the real LootMe
local titleText = lootText.fs or lootText
titleText:SetFont("Fonts\\FRIZQT__.TTF", 34, "THICKOUTLINE")

-- Rares too, from the game's own unit info (no combat log: Forever blocks it for addons).
-- Some unit values are "secret" on Forever: Plain() drops those so we never touch one.
local function Plain(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end
local function IsMob(guid)
  return type(guid) == "string" and (guid:find("^Creature%-") or guid:find("^Vehicle%-")) and true or false
end
local function KindOfUnit(unit)
  if Plain(UnitIsPlayer(unit)) then return nil end
  local cls = Plain(UnitClassification(unit))
  if cls == "worldboss" then return "rare" end
  if Plain(UnitLevel(unit)) == -1 then return "boss" end
  if cls == "rare" or cls == "rareelite" then return "rare" end
end
local seen, done = {}, {}
local function Remind(who)
  local label = bossName.fs or bossName
  label:SetText(who or "Rare")
  lootBanner:Show()
  PlaySound(8959, "Master")
end
-- ask the game whether the corpse has loot for you (it can take a moment to know)
local function CheckLootThen(guid, who, tries)
  C_Timer.After(tries == 0 and 0.8 or 1.5, function()
    local ok, hasLoot = pcall(CanLootUnit, guid)
    hasLoot = ok and Plain(hasLoot)
    if not ok or hasLoot == nil or hasLoot then Remind(who)
    elseif tries < 2 then CheckLootThen(guid, who, tries + 1) end
  end)
end
-- remember rares and bosses we see; remind when one is dead and ours
local function NoteUnit(unit)
  if not Plain(UnitExists(unit)) then return end
  local guid = Plain(UnitGUID(unit))
  if not IsMob(guid) then return end
  local kind = KindOfUnit(unit)
  if kind and not seen[guid] then seen[guid] = Plain(UnitName(unit)) or "?" end
  local who = seen[guid]
  if not who or done[guid] or not Plain(UnitIsDead(unit)) then return end
  done[guid] = true
  if Plain(UnitIsTapDenied(unit)) then return end -- someone else's kill
  who = who ~= "?" and who or nil
  if CanLootUnit then CheckLootThen(guid, who, 0) else Remind(who) end
end
local watch = CreateFrame("Frame")
for _, ev in ipairs({ "UNIT_HEALTH", "UNIT_FLAGS", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED" }) do
  pcall(watch.RegisterEvent, watch, ev)
end
watch:SetScript("OnEvent", function(_, event, unit)
  if event == "PLAYER_TARGET_CHANGED" then NoteUnit("target")
  elseif event == "PLAYER_FOCUS_CHANGED" then NoteUnit("focus")
  elseif event == "UPDATE_MOUSEOVER_UNIT" then NoteUnit("mouseover")
  elseif unit and unit ~= "player" and not unit:find("^party%d") and not unit:find("^raid%d") then NoteUnit(unit) end
end)]==] }))
      -- bosses: a won encounter ({arg5} is 1 on success, {arg2} the boss's name), or a boss kill
      local won = Box("gameevent", { text = "ENCOUNTER_END" })
      local ok = Box("ifvalue", { text = "{arg5}", op = "is", cmp = "1" })
      LogicLink(won.id, "out", ok.id)
      LogicLink(ok.id, "yes", Chain(Box("settext", { element = name.id, text = "{arg2}" }), Box("show", { element = f.id }), Box("sound", { number = 8959 })).id)
      Chain(Box("gameevent", { text = "BOSS_KILL" }), Box("settext", { element = name.id, text = "{arg2}" }), Box("show", { element = f.id }), Box("sound", { number = 8959 }))
      -- looting, a click, or a test
      Chain(Box("gameevent", { text = "LOOT_OPENED" }), Box("hide", { element = f.id }))
      Chain(Box("click", { element = click.id }), Box("hide", { element = f.id }))
      Chain(Box("slash", { text = "/lmtest" }), Box("settext", { element = name.id, text = "Big Test Boss" }), Box("show", { element = f.id }), Box("sound", { number = 8959 }))
      SetTocValue(project, "Shown", true)
    end },
  { key = "gold", label = "Gold tracker",
    about = "Remembers your gold when you log in and shows how much you've made (or spent) since, kept up to date.",
    make = function()
      local f = Add("Frame", nil, "goldPanel", nil, nil, 220, 54, { backdrop = "tooltip", movable = true })
      local now = Add("Label", f, "goldNow", 10, -8, 200, 18, { text = "...", justifyH = "LEFT", live = "Now: {money}" })
      local start = Add("Label", f, "goldStart", 10, -28, 200, 18, { text = "...", justifyH = "LEFT", font = "GameFontHighlightSmall" })
      Chain(Box("gameevent", { text = "PLAYER_LOGIN" }), Box("save", { key = "loginGold", text = "{gold}" }))
      Chain(Box("every", { number = 5 }), Box("settext", { element = start.id, text = "At login: {saved.loginGold} gold" }))
      SetTocValue(project, "SavedVariables", "GoldTrackerDB")
      SetTocValue(project, "Shown", true)
    end },
  { key = "mail", label = "Mail notifier",
    about = "Says when new mail arrives and how many letters wait when you open the mailbox.",
    make = function()
      local f = Add("Frame", nil, "mailPanel", nil, nil, 200, 32, { backdrop = "tooltip", movable = true })
      Add("Label", f, "mailText", 10, -8, 180, 16, { text = "...", justifyH = "LEFT", live = "Mail: {mail.new} new" })
      Chain(Box("gameevent", { text = "UPDATE_PENDING_MAIL" }), Box("print", { text = "You've got mail!" }), Box("sound", { number = 3338 }))
      Chain(Box("gameevent", { text = "MAIL_SHOW" }), Box("print", { text = "{mail.count} letters in your inbox." }))
      SetTocValue(project, "Shown", true)
    end },
  { key = "remember", label = "Remembers its settings",
    about = "Options that are still set next time you log in: Save Value when they change, Load Value when the addon loads (saved data from the .toc).",
    make = function()
      local w = Add("Window", nil, "optionsWindow", nil, nil, 280, 190, { title = "My Options" })
      local c = Add("Checkbox", w, "showStuff", 20, -40, 26, 26, { text = "Show the extra stuff" })
      local s = Add("Slider", w, "size", 60, -100, 160, 17, { label = "Size", min = 50, max = 150, value = 100, step = 5 })
      local n = Add("EditBox", w, "nickname", 26, -140, 228, 24, { text = "" })
      Chain(Box("changed", { element = c.id }), Box("save", { key = "showStuff", text = "{value}" }))
      Chain(Box("changed", { element = s.id }), Box("save", { key = "size", text = "{value}" }))
      Chain(Box("changed", { element = n.id }), Box("save", { key = "nickname", text = "{value}" }), Box("print", { text = "Saved, {saved.nickname}." }))
      Chain(Box("load"), Box("restore", { key = "showStuff", element = c.id }), Box("restore", { key = "size", element = s.id }),
        Box("restore", { key = "nickname", element = n.id }))
      SetTocValue(project, "SavedVariables", "MyOptionsDB")
    end },
  { key = "levelup", label = "Level-up announcer",
    about = "A game event: when you level up it prints the new level, and a checkbox decides whether it also tells your guild.",
    make = function()
      local w = Add("Window", nil, "dingWindow", nil, nil, 280, 130, { title = "Ding!" })
      local c = Add("Checkbox", w, "tellGuild", 20, -40, 26, 26, { text = "Tell my guild" })
      Add("Label", w, "note", 20, -80, 240, 30, { text = "Level up to see it work (or /fsm test and wait).", justifyH = "LEFT", font = "GameFontHighlightSmall" })
      local tell = Box("ifchecked", { element = c.id })
      Chain(Box("gameevent", { text = "PLAYER_LEVEL_UP" }), Box("print", { text = "Ding! {player.name} is level {value}." }), Box("sound", { number = 888 }), tell)
      LogicLink(tell.id, "yes", Box("sendchat", { text = "Ding! Level {value}!", op = "GUILD" }).id)
      Chain(Box("changed", { element = c.id }), Box("save", { key = "tellGuild", text = "{value}" }))
      Chain(Box("load"), Box("restore", { key = "tellGuild", element = c.id }))
      SetTocValue(project, "SavedVariables", "DingDB")
    end },
  { key = "counter", label = "Click counter",
    about = "Variables: every click adds 1, an If Value Is box congratulates you at 10, Reset sets it back.",
    make = function()
      local w = Add("Window", nil, "counterWindow", nil, nil, 240, 160, { title = "Counter" })
      local l = Add("Label", w, "countText", 20, -40, 200, 30, { text = "0", font = "GameFontNormalHuge" })
      local b = Add("Button", w, "plusOne", 30, -90, 90, 24, { text = "+1", action = "none" })
      local r = Add("Button", w, "resetIt", 124, -90, 90, 24, { text = "Reset", action = "none" })
      local ten = Box("ifvalue", { text = "{var.count}", op = "is", cmp = "10" })
      Chain(Box("click", { element = b.id }), Box("addvar", { key = "count", number = 1 }), Box("settext", { element = l.id, text = "{var.count}" }), ten)
      LogicLink(ten.id, "yes", Chain(Box("print", { text = "Ten clicks!" }), Box("sound", { number = 8959 })).id)
      Chain(Box("click", { element = r.id }), Box("setvar", { key = "count", text = "0" }), Box("settext", { element = l.id, text = "0" }))
      Chain(Box("load"), Box("setvar", { key = "count", text = "0" }))
    end },
  { key = "info", label = "Live player info",
    about = "Every N Seconds plus game info: your health, gold, zone and the time, kept up to date.",
    make = function()
      local w = Add("Frame", nil, "infoPanel", nil, nil, 260, 96, { backdrop = "tooltip", movable = true })
      local a = Add("Label", w, "who", 12, -10, 236, 18, { text = "...", justifyH = "LEFT" })
      local b = Add("Label", w, "health", 12, -32, 236, 18, { text = "...", justifyH = "LEFT", font = "GameFontHighlight" })
      local c = Add("Label", w, "where", 12, -54, 236, 18, { text = "...", justifyH = "LEFT", font = "GameFontHighlightSmall" })
      Chain(Box("every", { number = 1 }), Box("settext", { element = a.id, text = "{player.name}, level {player.level} {player.class}" }),
        Box("settext", { element = b.id, text = "{player.health} / {player.healthmax} health" }),
        Box("settext", { element = c.id, text = "{zone} · {time} · {gold} gold" }))
    end },
  { key = "slash", label = "Slash command with options",
    about = "/mytool show, /mytool hide, /mytool say <text>: If Value Is boxes on the words after the command.",
    make = function()
      local w = Add("Window", nil, "toolWindow", nil, nil, 260, 120, { title = "My Tool" })
      Add("Label", w, "help", 16, -40, 228, 60, { text = "/mytool show\n/mytool hide\n/mytool anything else", justifyH = "LEFT", justifyV = "TOP" })
      local isShow = Box("ifvalue", { text = "{value}", op = "is", cmp = "show" })
      local isHide = Box("ifvalue", { text = "{value}", op = "is", cmp = "hide" })
      Chain(Box("slash", { text = "/mytool" }), isShow)
      LogicLink(isShow.id, "yes", Box("show", { element = w.id }).id)
      LogicLink(isShow.id, "no", isHide.id)
      LogicLink(isHide.id, "yes", Box("hide", { element = w.id }).id)
      LogicLink(isHide.id, "no", Box("print", { text = "You typed: {value}. Try /mytool show or /mytool hide." }).id)
    end },
  { key = "slider", label = "Slider readout",
    about = "A slider and a label: moving the slider writes its number into the label ({value}).",
    make = function()
      local w = Add("Window", nil, "volumeWindow", nil, nil, 300, 170, { title = "Volume" })
      local s = Add("Slider", w, "volume", 70, -64, 160, 17, { label = "Volume", min = 0, max = 100, value = 50, step = 1 })
      local l = Add("Label", w, "readout", 20, -116, 260, 20, { text = "Volume: 50", font = "GameFontHighlight" })
      Chain(Box("changed", { element = s.id }), Box("settext", { element = l.id, text = "Volume: {value}" }))
    end },
  { key = "greeter", label = "Greeter",
    about = "Type a name, click Say hi: it says hello to that name in chat and plays a sound ({nameBox}).",
    make = function()
      local w = Add("Window", nil, "greeter", nil, nil, 300, 160, { title = "Greeter" })
      Add("Label", w, "askName", 20, -34, 260, 16, { text = "What's your name?", justifyH = "LEFT", font = "GameFontNormalSmall" })
      Add("EditBox", w, "nameBox", 26, -54, 248, 24)
      local b = Add("Button", w, "sayHi", 90, -100, 120, 24, { text = "Say hi", action = "none" })
      Chain(Box("click", { element = b.id }), Box("print", { text = "Hello, {nameBox}!" }), Box("sound", { number = 856 }))
    end },
  { key = "panel", label = "Show more / less",
    about = "A checkbox shows or hides a panel and says so in a label. Uses an If box: yes and no go different ways.",
    make = function()
      local w = Add("Window", nil, "morePanel", nil, nil, 320, 230, { title = "Panel" })
      local c = Add("Checkbox", w, "showMore", 20, -36, 26, 26, { text = "Show more" })
      local extra = Add("Frame", w, "extra", 20, -72, 280, 96, { backdrop = "tooltip" })
      Add("Label", extra, "extraText", 12, -12, 256, 70, { text = "Here's more! Untick the box and it goes away again.", justifyH = "LEFT", justifyV = "TOP" })
      local st = Add("Label", w, "status", 20, -190, 280, 18, { text = "More: off", justifyH = "LEFT" })
      local check = Box("ifchecked", { element = c.id })
      Chain(Box("changed", { element = c.id }), check)
      LogicLink(check.id, "yes", Chain(Box("show", { element = extra.id }), Box("settext", { element = st.id, text = "More: on" })).id)
      LogicLink(check.id, "no", Chain(Box("hide", { element = extra.id }), Box("settext", { element = st.id, text = "More: off" })).id)
      Chain(Box("load"), Box("hide", { element = extra.id }))
    end },
  { key = "settings", label = "Settings with a slash command",
    about = "The settings window, hidden at first: /mysettings opens and closes it, Okay says what you picked.",
    make = function()
      AddTemplate("settings", nil)
      local win, okay = Named("settingsWindow"), Named("okay")
      Chain(Box("load"), Box("hide", { element = win.id }), Box("print", { text = "Type /mysettings to open the settings." }))
      Chain(Box("slash", { text = "/mysettings" }), Box("toggle", { element = win.id }))
      Chain(Box("click", { element = okay.id }), Box("print", { text = "Saved: scale {scale}, minimap button {showMinimap}, sounds {playSounds}." }))
    end },
  { key = "wait", label = "Countdown",
    about = "Click Start: the label counts 3, 2, 1, Go! with Wait boxes in between, then a sound.",
    make = function()
      local w = Add("Window", nil, "countdown", nil, nil, 240, 150, { title = "Countdown" })
      local l = Add("Label", w, "count", 20, -40, 200, 40, { text = "Ready?", font = "GameFontNormalHuge" })
      local b = Add("Button", w, "start", 60, -100, 120, 24, { text = "Start", action = "none" })
      Chain(Box("click", { element = b.id }),
        Box("settext", { element = l.id, text = "3" }), Box("wait", { number = 1 }),
        Box("settext", { element = l.id, text = "2" }), Box("wait", { number = 1 }),
        Box("settext", { element = l.id, text = "1" }), Box("wait", { number = 1 }),
        Box("settext", { element = l.id, text = "Go!" }), Box("sound", { number = 8959 }))
    end },
}
SAMPLE_BY_KEY = {}
for _, s in ipairs(SAMPLES) do SAMPLE_BY_KEY[s.key] = s end

---Open a sample as a new project of its own (with the Logic window, tidied)
function OpenSample(key)
  local s = SAMPLE_BY_KEY[key]
  if not s then return nil end
  if InCombatLockdown() then Print("After combat.") return nil end
  CreateProject("Sample: " .. s.label, nil, true)
  s.make()
  if not Designing() then StartDesigning() end
  Changed("design")
  if ShowLogic then
    ShowLogic()
    if LogicTidy then LogicTidy() end
  end
  Print("|cffffd100" .. s.label .. "|r: " .. s.about .. " Test runs it; Export > Lua shows the code it turns into.")
  return project
end

---The samples as menu items (for Projects, the Logic window and the toolbar)
function SampleMenuItems()
  local items = { { title = true, text = "Open a sample (a new project)" } }
  for _, s in ipairs(SAMPLES) do
    items[#items + 1] = { text = s.label, tip = s.about, func = function() OpenSample(s.key) end }
  end
  return items
end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Samples.lua"] = VERSION
