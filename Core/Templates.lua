-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: Core/Templates.lua
-- Ready-made pieces: a few elements put together (a dialog, a unit frame, an action bar...).
-- They're ordinary elements once added: change anything.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

-- Add an element and name it (y goes down from the parent's top: use negative numbers)
local function Add(typeKey, parent, name, x, y, w, h, props)
  local n = AddNode(typeKey, parent and parent.id, x, y, props, w, h)
  n.name = UniqueName(name)
  return n
end

TEMPLATES = {
  { key = "settings", label = "Settings window", icon = "Interface\\Icons\\INV_Misc_Gear_01", simple = true,
    tip = "A window with checkboxes, a slider and an Okay button.",
    make = function(parent)
      local w = Add("Window", parent, "settingsWindow", nil, nil, 300, 260, { title = "Settings" })
      Add("Checkbox", w, "showMinimap", 20, -40, 26, 26, { text = "Show the minimap button", checked = true })
      Add("Checkbox", w, "playSounds", 20, -70, 26, 26, { text = "Play sounds" })
      Add("Checkbox", w, "lockFrames", 20, -100, 26, 26, { text = "Lock frames" })
      Add("Slider", w, "scale", 70, -160, 160, 17, { label = "Scale", min = 50, max = 150, value = 100, step = 5 })
      Add("Button", w, "okay", 94, -210, 112, 24, { text = "Okay", action = "close window" })
      return w
    end },
  { key = "dialog", label = "Yes / No dialog", icon = "Interface\\Icons\\INV_Misc_Note_04", simple = true,
    tip = "A question with two buttons.",
    make = function(parent)
      local f = Add("Frame", parent, "dialog", nil, nil, 320, 120, { backdrop = "dialog", bg = { 1, 1, 1, 1 }, edge = { 1, 1, 1, 1 } })
      Add("Label", f, "question", 20, -24, 280, 40, { text = "Are you sure?", font = "GameFontHighlight" })
      Add("Button", f, "yes", 44, -76, 104, 24, { text = "Yes", action = "close window" })
      Add("Button", f, "no", 172, -76, 104, 24, { text = "No", action = "close window" })
      return f
    end },
  { key = "unitframe", label = "Unit frame", icon = "Interface\\Icons\\Spell_Holy_PowerWordShield", simple = true,
    tip = "Like the game's own: a round portrait in a gold ring, the level in a badge, the name, health and mana, all kept up to date.",
    make = function(parent)
      local GOLD = { 0.85, 0.66, 0.25, 1 }
      local WHITE = "Interface\\Buttons\\WHITE8X8"
      local f = Add("Frame", parent, "unitFrame", nil, nil, 250, 78, { backdrop = "none" })
      -- the bars, in a box with a gold edge
      local box = Add("Frame", f, "bars", 56, -12, 190, 52, { backdrop = "flat", bg = { 0.05, 0.05, 0.07, 0.9 }, edge = GOLD })
      Add("Label", box, "unitName", 4, -3, 182, 14, { text = "Unit name", live = "{player.name}", justifyH = "CENTER", font = "GameFontNormalSmall" })
      Add("StatusBar", box, "health", 4, -19, 182, 14, { value = 80, color = { 0.15, 0.75, 0.2, 1 }, liveValue = "{player.health}", liveMax = "{player.healthmax}" })
      Add("StatusBar", box, "mana", 4, -36, 182, 10, { value = 60, color = { 0.2, 0.4, 0.95, 1 }, showText = false, liveValue = "{player.power}", liveMax = "{player.powermax}" })
      -- the portrait: a gold circle with the face cut round on top
      Add("Texture", f, "ring", 0, 0, 66, 66, { texture = WHITE, tint = GOLD, round = true, crop = false })
      Add("Texture", f, "portrait", 3, -3, 60, 60, { texture = "Interface\\Icons\\INV_Misc_Head_Human_01", portrait = "player", round = true })
      -- the level, in a small round badge
      Add("Texture", f, "levelRing", 0, -50, 26, 26, { texture = WHITE, tint = GOLD, round = true, crop = false })
      Add("Texture", f, "levelBg", 2, -52, 22, 22, { texture = WHITE, tint = { 0.12, 0.08, 0.06, 1 }, round = true, crop = false })
      Add("Label", f, "level", 2, -52, 22, 22, { text = "60", live = "{player.level}", justifyH = "CENTER", font = "GameFontHighlightSmall" })
      return f
    end },
  { key = "actionbar", label = "Action bar", icon = "Interface\\Icons\\Ability_Warrior_Charge",
    tip = "A row of six icon buttons.",
    make = function(parent)
      local f = Add("Frame", parent, "actionBar", nil, nil, 248, 48, { backdrop = "tooltip" })
      local icons = { "Spell_Fire_Fireball02", "Spell_Frost_FrostBolt02", "Spell_Arcane_Blink", "Spell_Nature_Polymorph",
        "Spell_Frost_IceStorm", "Spell_Holy_MagicalSentry" }
      for i, icon in ipairs(icons) do
        Add("Button", f, "slot" .. i, 8 + (i - 1) * 39, -8, 32, 32, { style = "icon", icon = "Interface\\Icons\\" .. icon, text = "Slot " .. i })
      end
      return f
    end },
  { key = "list", label = "List window", icon = "Interface\\Icons\\INV_Scroll_05",
    tip = "A window with a search box and a scroll list of rows.",
    make = function(parent)
      local w = Add("Window", parent, "listWindow", nil, nil, 280, 320, { title = "List" })
      Add("EditBox", w, "search", 18, -32, 244, 24)
      local s = Add("ScrollFrame", w, "rows", 10, -62, 260, 248, { inner = 400 })
      s.fill, s.inset, s.insetTop = true, 10, 62 -- under the search box, follows the window's size
      for i = 1, 8 do
        Add("Label", s, "row" .. i, 6, -6 - (i - 1) * 22, 200, 20, { text = "Row " .. i, justifyH = "LEFT", font = "GameFontHighlight" })
      end
      return w
    end },
  { key = "tabbed", label = "Tabbed window", icon = "Interface\\Icons\\INV_Misc_Book_08",
    tip = "A window with three tab pages.",
    make = function(parent)
      local w = Add("Window", parent, "tabbedWindow", nil, nil, 340, 260, { title = "My Addon" })
      local t = Add("Tabs", w, "pages", 10, -28, 320, 222, { tabs = "General, Options, About" })
      -- fills the window under its title bar, so it follows when the window is resized
      t.fill, t.inset, t.insetTop = true, 10, 28
      for i, text in ipairs({ "Things on the General page", "Options go here", "Made by you" }) do
        t.props.page = i
        local l = Add("Label", t, "pageText" .. i, 16, -16, 280, 20, { text = text, justifyH = "LEFT" })
        l.tab = i
      end
      t.props.page = 1
      return w
    end },
  { key = "tooltipbox", label = "Info box", icon = "Interface\\Icons\\INV_Misc_Book_01",
    tip = "A tooltip-style box with a title, a line and some text.",
    make = function(parent)
      local f = Add("Frame", parent, "infoBox", nil, nil, 220, 100, { backdrop = "tooltip" })
      Add("Label", f, "title", 10, -10, 200, 18, { text = "Title", justifyH = "LEFT", font = "GameFontNormal" })
      Add("Line", f, "divider", 10, -31, 200, 1)
      Add("Label", f, "body", 10, -38, 200, 52, { text = "Some text about it.", justifyH = "LEFT", justifyV = "TOP", font = "GameFontHighlightSmall", color = { 1, 1, 1, 1 } })
      return f
    end },
}
TEMPLATE_BY_KEY = {}
for _, t in ipairs(TEMPLATES) do TEMPLATE_BY_KEY[t.key] = t end

---Add a template into parent (nil = the screen). Returns its top element.
function AddTemplate(key, parent)
  local t = TEMPLATE_BY_KEY[key]
  if not t then return nil end
  local top
  Edit("add " .. t.label, function()
    top = t.make(parent)
    if top and not parent then
      -- several on the screen don't land exactly on top of each other
      local n = #project.roots - 1
      local g = Settings().gridSize or 16
      top.anchor.x = (n % 5) * g * 2
      top.anchor.y = -(n % 5) * g * 2
    end
    SnapToGrid(top)
  end)
  if top then Select(top.id) end
  return top
end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Templates.lua"] = VERSION
