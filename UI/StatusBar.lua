-- Framesmith by generalwrex. Created 2026-12-04.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/StatusBar.lua
-- A thin bar along the bottom while you design: what's picked (size and spot), stats (elements,
-- frames per second, latency, Framesmith's memory), your last change and the time. It sits between the bottoms of the Elements and
-- History panels, or just above the action bars when those are hidden. Setting: statusBar.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local bar

local memKB, memAt = 0, 0
local function MemoryKB()
  -- asking for memory use is slow-ish: once every 5 seconds is plenty
  if GetTime() - memAt > 5 and UpdateAddOnMemoryUsage and GetAddOnMemoryUsage then
    memAt = GetTime()
    UpdateAddOnMemoryUsage()
    memKB = GetAddOnMemoryUsage(ADDON) or 0
  end
  return memKB
end

local function Build()
  local f = CreateFrame("Frame", "FramesmithStatusBar", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetHeight(26)
  f:SetFrameStrata(TOOL_STRATA)
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f:SetBackdropColor(0.05, 0.05, 0.07, 0.92)
    f:SetBackdropBorderColor(0.9, 0.7, 0.25, 0.5)
  end
  local function Text(justify)
    local t = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    t:SetJustifyH(justify)
    t:SetWordWrap(false)
    return t
  end
  f.left = Text("LEFT")
  f.left:SetPoint("LEFT", 8, 0)
  f.right = Text("RIGHT")
  f.right:SetPoint("RIGHT", -8, 0)
  f.mid = Text("CENTER")
  f.mid:SetPoint("CENTER")
  -- drag it anywhere (it stays there); right-click puts it back between the panels
  f:EnableMouse(true)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self.fsMoving = true; self:StartMoving() end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    self.fsMoving = nil
    local l, b = self:GetLeft(), self:GetBottom()
    db.statusBarPos = { x = math.floor(l + 0.5), y = math.floor(b + 0.5), w = math.floor(self:GetWidth() + 0.5) }
  end)
  f:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" then db.statusBarPos = nil; Safely("status bar", RefreshStatusBar) end
  end)
  TipOn(f, "Status bar", "Drag to move it. Right-click puts it back between the Elements and History panels. Settings can turn it off.")
  f:Hide()
  bar = f
  return f
end

local function Shown(key)
  local p = panels and panels[key]
  return p and p:IsShown() and p:GetLeft() and p or nil
end

-- between the Elements and History panels' bottoms, else above the action bars
local function Place(f)
  if f.fsMoving then return end
  f:ClearAllPoints()
  local pos = db and db.statusBarPos
  if pos then
    f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", pos.x, pos.y)
    f:SetWidth(pos.w or 900)
    return
  end
  local tree, hist = Shown("tree"), Shown("history")
  local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
  if tree and hist and hist:GetLeft() - tree:GetRight() > 200 then
    local left, right = tree:GetRight() + 8, hist:GetLeft() - 8
    local bottom = math.min(tree:GetBottom(), hist:GetBottom())
    f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left / s, bottom / s)
    f:SetWidth((right - left) / s)
  else
    f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 150)
    f:SetWidth(math.min(1200, UIParent:GetWidth() * 0.8))
  end
end

local function Fill(f)
  local n = FirstSelected and FirstSelected()
  local picked = Selected and Selected() or {}
  if #picked > 1 then
    f.left:SetText(("|cffffd100%d picked|r"):format(#picked))
  elseif n then
    local w, h = n.w or 0, n.h or 0
    local a = n.anchor or {}
    f.left:SetText(("|cffffd100%s|r  %s  %dx%d  at %d, %d"):format(n.name or "?", n.type or "", w, h, a.x or 0, a.y or 0))
  else
    f.left:SetText("|cff999999Nothing picked: click an element|r")
  end
  local count = project and CountKeys(project.nodes or {}) or 0
  local fps = GetFramerate and GetFramerate() or 0
  local _, _, home, world = GetNetStats and GetNetStats()
  local kb = MemoryKB()
  local mem = kb >= 1024 and ("%.1f MB"):format(kb / 1024) or ("%d KB"):format(kb)
  f.mid:SetText(("%d element%s  ·  %d fps  ·  %d ms  ·  Framesmith %s"):format(count, count == 1 and "" or "s", fps, math.max(home or 0, world or 0), mem))
  local past = UndoSteps and UndoSteps() or {}
  local last = past[1]
  local label = last and (tostring(last.label or "change"):gsub("^%l", string.upper)) or nil
  f.right:SetText((label and ("|cff999999Last:|r " .. label .. "   ") or "") .. "|cffffd100" .. date("%H:%M") .. "|r")
  -- the left and right text get what the taskbar leaves them
  local side = math.max(60, f:GetWidth() * 0.3)
  f.left:SetWidth(side)
  f.right:SetWidth(side)
end

---Show, place and fill the bar (or hide it)
function RefreshStatusBar()
  local want = Settings().statusBar ~= false and Designing and Designing() and not (TestMode and TestMode())
  if not want then
    if bar then bar:Hide() end
    return
  end
  local f = bar or Build()
  Place(f)
  Fill(f)
  f:Show()
end
function StatusBarFrame() return bar end

OnChanged(function() Safely("status bar", RefreshStatusBar) end)
-- panels move and the picked element changes without an edit: a light check keeps it in step
if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(0.25, function()
    if (bar and bar:IsShown()) or (Designing and Designing()) then Safely("status bar", RefreshStatusBar) end
  end)
end

ns.stamps = ns.stamps or {}
ns.stamps["UI/StatusBar.lua"] = VERSION
