-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/IconPicker.lua
-- Pick an icon: every icon the game's macro window offers (when the client gives them out), plus
-- a named list you can search. Or type any texture path or file ID.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local picker
local COLS, LINES, CELL = 8, 6, 36
local all, filtered

-- Named icons (searchable). The game's own list adds thousands more (by file ID).
local NAMED = {
  "INV_Misc_QuestionMark", "INV_Misc_Bag_10", "INV_Misc_Bag_08", "INV_Misc_Book_09", "INV_Misc_Book_11", "INV_Misc_Note_01",
  "INV_Misc_Note_05", "INV_Scroll_03", "INV_Scroll_05", "INV_Misc_Gear_01", "INV_Misc_Gear_08", "INV_Misc_Key_03",
  "INV_Misc_Coin_01", "INV_Misc_Coin_17", "INV_Misc_Gem_Ruby_02", "INV_Misc_Gem_Sapphire_02", "INV_Misc_Gem_Emerald_02",
  "INV_Misc_Head_Human_01", "INV_Misc_Head_Orc_01", "INV_Misc_Map_01", "INV_Misc_Spyglass_03", "INV_Misc_PocketWatch_01",
  "INV_Misc_Rune_01", "INV_Misc_Rune_06", "INV_Misc_EngGizmos_17", "INV_Misc_Toy_10", "INV_Misc_Food_15", "INV_Drink_05",
  "INV_Potion_51", "INV_Potion_54", "INV_Potion_76", "INV_Sword_04", "INV_Sword_27", "INV_Axe_09", "INV_Mace_01",
  "INV_Staff_13", "INV_Wand_07", "INV_Weapon_Bow_07", "INV_Shield_06", "INV_Helmet_03", "INV_Chest_Plate06",
  "INV_Boots_05", "INV_Gauntlets_04", "INV_Jewelry_Ring_03", "INV_Jewelry_Necklace_07", "INV_Banner_02", "INV_Letter_15",
  "INV_Fabric_Linen_01", "INV_Ore_Copper_01", "INV_Ingot_03", "INV_Misc_Herb_07", "INV_Misc_Fish_02", "INV_Box_01",
  "INV_Crate_01", "INV_Hammer_20", "INV_Pick_02", "Spell_Fire_Fireball02", "Spell_Fire_FlameBolt", "Spell_Frost_FrostBolt02",
  "Spell_Frost_IceStorm", "Spell_Arcane_Blink", "Spell_Arcane_TeleportStormWind", "Spell_Arcane_PortalOrgrimmar",
  "Spell_Nature_Polymorph", "Spell_Nature_Lightning", "Spell_Nature_HealingTouch", "Spell_Nature_Rejuvenation",
  "Spell_Holy_Heal", "Spell_Holy_PowerWordShield", "Spell_Holy_MagicalSentry", "Spell_Holy_HolyBolt", "Spell_Shadow_ShadowBolt",
  "Spell_Shadow_DeathCoil", "Spell_Shadow_Teleport", "Spell_Magic_PolymorphChicken", "Ability_Warrior_Charge",
  "Ability_Warrior_DefensiveStance", "Ability_Rogue_Sprint", "Ability_Stealth", "Ability_Hunter_SniperShot",
  "Ability_Mount_RidingHorse", "Ability_Racial_BearForm", "Ability_Druid_CatForm", "Ability_Marksmanship",
  "Achievement_Boss_Ragnaros", "Trade_Engineering", "Trade_Alchemy", "Trade_BlackSmithing", "Trade_Tailoring",
  "Trade_LeatherWorking", "Trade_Mining", "Trade_Herbalism", "Trade_Fishing", "INV_Misc_Flower_02", "INV_Misc_Orb_01",
}

local function Build()
  all = {}
  for _, name in ipairs(NAMED) do all[#all + 1] = { tex = "Interface\\Icons\\" .. name, name = name } end
  -- the game's own icon lists (file IDs), when this client has them
  local ids = {}
  if GetLooseMacroIcons then pcall(GetLooseMacroIcons, ids) end
  if GetMacroIcons then pcall(GetMacroIcons, ids) end
  if GetMacroItemIcons then pcall(GetMacroItemIcons, ids) end
  local seen = {}
  for _, v in ipairs(ids) do
    if v and not seen[v] then
      seen[v] = true
      local name = type(v) == "string" and v or nil
      all[#all + 1] = { tex = type(v) == "number" and v or ("Interface\\Icons\\" .. tostring(v)), name = name, id = type(v) == "number" and v or nil }
    end
  end
  filtered = all

  local p = Panel("FramesmithIconPicker", { title = "Pick a picture", w = COLS * CELL + 28, h = LINES * CELL + 172, key = "icons", strata = "TOOLTIP" })
  p.solid = true
  SkinPanel(p)
  CloseOnEscape(p)
  p.search = TextField(p, 150, nil)
  p.search:SetPoint("TOPLEFT", 16, -28)
  p.search:SetScript("OnTextChanged", function(self)
    local q = self:GetText() or ""
    if q == "" then filtered = all
    else
      local scored = {}
      for _, ic in ipairs(all) do
        local s = ic.name and FuzzyScore(ic.name, q)
        if not s and ic.id and tostring(ic.id):find(q, 1, true) then s = 50 end
        if s then scored[#scored + 1] = { ic = ic, s = s } end
      end
      table.sort(scored, function(a, b) return a.s < b.s end)
      filtered = {}
      for i, x in ipairs(scored) do filtered[i] = x.ic end
    end
    p.page = 1
    p.Draw()
  end)
  TipOn(p.search, "Search", "Names like fire, sword, potion. File IDs too.")
  p.count = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.count:SetPoint("LEFT", p.search, "RIGHT", 8, 0)
  p.cells = {}
  for i = 1, COLS * LINES do
    local c = CreateFrame("Button", nil, p)
    c:SetSize(CELL - 4, CELL - 4)
    c:SetPoint("TOPLEFT", 14 + ((i - 1) % COLS) * CELL, -56 - math.floor((i - 1) / COLS) * CELL)
    c.tex = c:CreateTexture(nil, "ARTWORK")
    c.tex:SetAllPoints()
    c.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local hl = c:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.25)
    c.pick = c:CreateTexture(nil, "OVERLAY")
    c.pick:SetPoint("TOPLEFT", -2, 2)
    c.pick:SetPoint("BOTTOMRIGHT", 2, -2)
    c.pick:SetColorTexture(1, 0.82, 0, 0.35)
    c:SetScript("OnClick", function(self)
      if not self.icon then return end
      p.chosen = self.icon.tex
      p.path:Set(tostring(p.chosen))
      p.Draw()
    end)
    c:SetScript("OnDoubleClick", function(self) if self.icon then p.chosen = self.icon.tex; p.Use() end end)
    c:SetScript("OnEnter", function(self)
      if not self.icon then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(self.icon.name or ("File " .. tostring(self.icon.id)))
      GameTooltip:AddLine("Click: pick. Double-click: use it.", 0.6, 0.6, 0.6)
      GameTooltip:Show()
    end)
    c:SetScript("OnLeave", GameTooltip_Hide)
    p.cells[i] = c
  end
  local bottom = -56 - LINES * CELL - 6
  p.prev = SmallButton(p, "<", 30, function() p.page = math.max(1, p.page - 1); p.Draw() end, nil, nil, 20)
  p.prev:SetPoint("TOPLEFT", 14, bottom)
  p.nextB = SmallButton(p, ">", 30, function() p.page = p.page + 1; p.Draw() end, nil, nil, 20)
  p.nextB:SetPoint("TOPRIGHT", -14, bottom)
  -- a bar with a handle to drag between the arrows (any page in one go), like a scrollbar
  p.bar = CreateFrame("Slider", nil, p, BackdropTemplateMixin and "BackdropTemplate" or nil)
  p.bar:SetOrientation("HORIZONTAL")
  p.bar:SetHeight(16)
  p.bar:SetPoint("LEFT", p.prev, "RIGHT", 8, 0)
  p.bar:SetPoint("RIGHT", p.nextB, "LEFT", -8, 0)
  if p.bar.SetBackdrop then
    p.bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    p.bar:SetBackdropColor(0, 0, 0, 0.5)
    p.bar:SetBackdropBorderColor(1, 1, 1, 0.15)
  end
  local thumb = p.bar:CreateTexture(nil, "OVERLAY")
  thumb:SetSize(44, 14)
  thumb:SetColorTexture(0.9, 0.7, 0.25, 0.85)
  p.bar:SetThumbTexture(thumb)
  p.bar:SetMinMaxValues(1, 1)
  p.bar:SetValueStep(1)
  if p.bar.SetObeyStepOnDrag then p.bar:SetObeyStepOnDrag(true) end
  p.bar:SetValue(1)
  p.bar:SetScript("OnValueChanged", function(_, v)
    if p.drawing then return end
    v = math.floor(v + 0.5)
    if v ~= p.page then p.page = v; p.Draw() end
  end)
  TipOn(p.bar, "Pages", "Drag the handle to any page. The mouse wheel over the pictures turns pages too.")
  p.pageText = p.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  p.pageText:SetPoint("TOP", p.bar, "BOTTOM", 0, -2)
  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(_, delta) p.page = p.page - delta; p.Draw() end)
  local pathLabel = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  pathLabel:SetPoint("TOPLEFT", 16, bottom - 40)
  pathLabel:SetText("Or any texture path / file ID:")
  p.path = TextField(p, COLS * CELL - 10, function(text) p.chosen = tonumber(text) or text end)
  p.path:SetPoint("TOPLEFT", 18, bottom - 54)
  p.useB = SmallButton(p, "Use it", 90, function() p.chosen = tonumber(p.path:GetText()) or p.path:GetText(); p.Use() end, nil, nil, 22)
  p.useB:SetPoint("BOTTOMRIGHT", -14, 12)
  p.cancel = SmallButton(p, "Cancel", 80, function() p:Hide() end, nil, nil, 22)
  p.cancel:SetPoint("RIGHT", p.useB, "LEFT", -6, 0)
  p.page = 1

  function p.Draw()
    local per = COLS * LINES
    local pages = math.max(1, math.ceil(#filtered / per))
    p.page = math.max(1, math.min(p.page, pages))
    for i, c in ipairs(p.cells) do
      local ic = filtered[(p.page - 1) * per + i]
      c.icon = ic
      if ic then
        c.tex:SetTexture(ic.tex)
        c.pick:SetShown(p.chosen ~= nil and ic.tex == p.chosen)
        c:Show()
      else c:Hide() end
    end
    p.pageText:SetText(p.page .. " / " .. pages)
    p.drawing = true
    p.bar:SetMinMaxValues(1, pages)
    p.bar:SetValue(p.page)
    p.drawing = nil
    p.count:SetText(#filtered .. " icons")
    p.prev:SetEnabled(p.page > 1)
    p.nextB:SetEnabled(p.page < pages)
  end
  function p.Use()
    if p.chosen == nil or p.chosen == "" then return end
    local fn = p.onPick
    p:Hide()
    if fn then Safely("icon picked", fn, p.chosen) end
  end
  picker = p
  return p
end

function ShowIconPicker(onPick, current)
  local p = picker or Build()
  p.onPick = onPick
  p.chosen = current
  p.path:Set(current and tostring(current) or "")
  p.search:SetText("")
  p.page = 1
  p.Draw()
  p:Show()
  p:Raise()
  return p
end

function IconPickerFrame() return picker end

ns.stamps = ns.stamps or {}
ns.stamps["UI/IconPicker.lua"] = VERSION
