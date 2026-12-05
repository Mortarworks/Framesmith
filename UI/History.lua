-- Framesmith by generalwrex. Created 2026-12-03.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/History.lua
-- The History box (bottom right while designing): Undo and Redo, and every step you can go back
-- to, newest first, with what it was ("Add Button", "Move okay", "Set text"). Click a step to
-- jump right back to before it; the steps you undid stay below "Now" (grayed) until you change
-- something, click one to redo up to it.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local hist
local ROW_H = 18

local function Pretty(label)
  label = tostring(label or "change"):gsub("^%l", string.upper)
  return label
end

local function Ago(at)
  if not at then return "" end
  local s = math.max(0, time() - at)
  if s < 60 then return s .. "s" elseif s < 3600 then return math.floor(s / 60) .. "m" end
  return math.floor(s / 3600) .. "h"
end

local function Row(i)
  local r = hist.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, hist.list)
  r:SetHeight(ROW_H)
  r.bg = r:CreateTexture(nil, "BACKGROUND")
  r.bg:SetAllPoints()
  r.mark = r:CreateTexture(nil, "ARTWORK")
  r.mark:SetPoint("LEFT", 2, 0)
  r.mark:SetSize(3, ROW_H - 4)
  r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.text:SetPoint("LEFT", 10, 0)
  r.text:SetPoint("RIGHT", -34, 0)
  r.text:SetJustifyH("LEFT")
  r.text:SetWordWrap(false)
  r.ago = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.ago:SetPoint("RIGHT", -4, 0)
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 0.82, 0, 0.15)
  r:SetScript("OnClick", function(self)
    if self.undoN then Safely("history", UndoTimes, self.undoN)
    elseif self.redoN then Safely("history", RedoTimes, self.redoN) end
  end)
  TipOn(r, function() return r.tipTitle or "" end, function() return r.tipText or "" end)
  hist.rows[i] = r
  return r
end

function RefreshHistory()
  if not (hist and hist:IsShown()) then return end
  local past, future = UndoSteps(), RedoSteps()
  local n = 0
  local function Put(text, color, ago, undoN, redoN, markColor, tipTitle, tipText)
    n = n + 1
    local r = Row(n)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 0, -(n - 1) * ROW_H)
    r:SetPoint("RIGHT", hist.list, "RIGHT", 0, 0)
    r.text:SetText(text)
    r.text:SetTextColor(color[1], color[2], color[3])
    r.ago:SetText(ago or "")
    r.bg:SetColorTexture(1, 1, 1, (n % 2 == 0) and 0.03 or 0)
    r.mark:SetColorTexture(markColor[1], markColor[2], markColor[3], markColor[4] or 1)
    r.undoN, r.redoN = undoN, redoN
    r.tipTitle, r.tipText = tipTitle, tipText
    r:Show()
  end
  -- what you undid (the furthest at the top), then now, then what you can undo (newest first)
  for i = #future, 1, -1 do
    Put(Pretty(future[i].label), { 0.5, 0.5, 0.55 }, Ago(future[i].at), nil, i, { 0.35, 0.35, 0.4, 0.6 },
      "Redo up to here", i == 1 and "Redoes this step." or ("Redoes " .. i .. " steps."))
  end
  Put("Now", { 1, 0.82, 0 }, "", nil, nil, { 1, 0.82, 0 }, "Now", "How your design is now.")
  for i, step in ipairs(past) do
    Put(Pretty(step.label), { 0.9, 0.9, 0.9 }, Ago(step.at), i, nil, { 0.3, 0.6, 1 },
      "Go back to before this", i == 1 and "Undoes this step (Ctrl+Z)." or ("Undoes " .. i .. " steps."))
  end
  for i = n + 1, #hist.rows do hist.rows[i]:Hide() end
  hist.list:SetHeight(math.max(1, n * ROW_H))
  hist.undoB:SetEnabled(#past > 0)
  hist.redoB:SetEnabled(#future > 0)
  hist.count:SetText(#past .. " back · " .. #future .. " ahead")
  -- keep "Now" in view
  if hist.scroll.SetVerticalScroll then
    local nowTop = #future * ROW_H
    local view = hist.scroll:GetHeight() or 100
    local at = hist.scroll:GetVerticalScroll() or 0
    if nowTop < at or nowTop + ROW_H > at + view then hist.scroll:SetVerticalScroll(math.max(0, nowTop - view / 2)) end
  end
end

function BuildHistory()
  if hist then return hist end
  local p = Panel("FramesmithHistory", { title = "History", w = 266, h = 156, key = "history", resizable = true, minW = 180, minH = 140, maxW = 400, maxH = 700, strata = TOOL_STRATA })
  p.close:SetScript("OnClick", function() TogglePanel("history", false) end)
  p.undoB = SmallButton(p, "Undo", 64, function() Undo() end, "Undo", "Ctrl+Z", 20)
  p.undoB:SetPoint("BOTTOMLEFT", 10, 8)
  p.redoB = SmallButton(p, "Redo", 64, function() Redo() end, "Redo", "Ctrl+Y or Ctrl+Shift+Z", 20)
  p.redoB:SetPoint("LEFT", p.undoB, "RIGHT", 4, 0)
  p.count = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.count:SetPoint("BOTTOMRIGHT", -12, 13)
  local scroll, list = ScrollArea(p)
  scroll:SetPoint("TOPLEFT", 8, -28)
  scroll:SetPoint("BOTTOMRIGHT", -28, 34)
  list:SetWidth(180)
  scroll:HookScript("OnSizeChanged", function(_, sw) if sw and sw > 0 then list:SetWidth(sw) end end)
  p.scroll, p.list = scroll, list
  p.rows = {}
  p.Refresh = RefreshHistory
  p:HookScript("OnShow", RefreshHistory)
  hist = p
  return p
end

function HistoryFrame() return hist end

OnChanged(function(what) if what ~= "drag" and hist and hist:IsShown() then RefreshHistory() end end)

ns.stamps = ns.stamps or {}
ns.stamps["UI/History.lua"] = VERSION
