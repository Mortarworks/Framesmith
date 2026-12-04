-- Framesmith by generalwrex. Created 2026-12-03.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/LiveBar.lua
-- The small bar while a project runs live (Run again, Stop), and the What changed window
-- (everything different since the last export; click an element's line to pick it).

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local bar, changes

function LiveBar(show)
  if not bar then
    local b = CreateFrame("Frame", "FramesmithLiveBar", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetSize(360, 34)
    b:SetPoint("TOP", 0, -8)
    b:SetFrameStrata("FULLSCREEN_DIALOG")
    b:EnableMouse(true)
    b:SetMovable(true)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", b.StartMoving)
    b:SetScript("OnDragStop", b.StopMovingOrSizing)
    if b.SetBackdrop then
      b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
      b:SetBackdropColor(0.05, 0.08, 0.05, 0.92)
      b:SetBackdropBorderColor(0.3, 0.9, 0.4, 0.9)
    end
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", 12, 0)
    b.text:SetPoint("RIGHT", -150, 0)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    b.stop = FlatButton(b, "Stop", 56, { 1, 0.4, 0.35 }, function() StopLive() end, "Stop", "Its frames hide, its timers and slash commands go.", 22)
    b.stop:SetPoint("RIGHT", -6, 0)
    b.again = FlatButton(b, "Run again", 76, { 0.3, 0.9, 0.4 }, function()
      local ok, err = RunLive()
      if not ok then Print("|cffff5555Didn't run:|r " .. tostring(err)) end
    end, "Run again", "A fresh copy with your latest changes.", 22)
    b.again:SetPoint("RIGHT", b.stop, "LEFT", -4, 0)
    b:Hide()
    bar = b
  end
  if show then
    bar.text:SetText("|cff60ff70Running live:|r " .. tostring(LiveRunning() or "") .. "  (drag me)")
    bar:Show()
  else
    bar:Hide()
  end
end

function ShowChanges()
  if not changes then
    local p = Panel("FramesmithChanges", { title = "What changed since the export", w = 420, h = 320, key = "changes", resizable = true, minW = 320, minH = 180, maxW = 900, maxH = 900, strata = TOOL_STRATA })
    p.solid = true
    SkinPanel(p)
    CloseOnEscape(p)
    p.note = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    p.note:SetPoint("TOPLEFT", 16, -30)
    p.note:SetPoint("RIGHT", -16, 0)
    p.note:SetJustifyH("LEFT")
    local scroll, list = ScrollArea(p)
    scroll:SetPoint("TOPLEFT", 10, -50)
    scroll:SetPoint("BOTTOMRIGHT", -28, 40)
    list:SetWidth(380)
    scroll:HookScript("OnSizeChanged", function(_, sw) if sw and sw > 0 then list:SetWidth(sw) end end)
    p.list, p.rows = list, {}
    p.mark = FlatButton(p, "Mark as exported now", 150, { 0.3, 0.9, 0.4 }, function() MarkExported(); p.Refresh() end,
      "Mark as exported", "From now on, changes are counted from here.", 22)
    p.mark:SetPoint("BOTTOMLEFT", 12, 10)
    function p.Refresh()
      local list2 = DesignChanges()
      local n = 0
      local COLORS = { added = "|cff60ff70", removed = "|cffff6060", changed = "|cffffd100", logic = "|cffff9933", toc = "|cff80c0ff" }
      if not list2 then
        p.note:SetText("Not exported yet (Save for the companion marks it, or Mark as exported now).")
        list2 = {}
      else
        local at = project.lastExport.at
        p.note:SetText(#list2 == 0 and "Nothing changed since the export." or (#list2 .. " changes since " .. (at and date("%Y-%m-%d %H:%M", at) or "the export") .. ". Click an element to pick it."))
      end
      for _, c in ipairs(list2) do
        n = n + 1
        local r = p.rows[n]
        if not r then
          r = CreateFrame("Button", nil, list)
          r:SetHeight(18)
          r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
          r.text:SetPoint("LEFT", 4, 0)
          r.text:SetPoint("RIGHT", -4, 0)
          r.text:SetJustifyH("LEFT")
          r.text:SetWordWrap(false)
          local hl = r:CreateTexture(nil, "HIGHLIGHT")
          hl:SetAllPoints()
          hl:SetColorTexture(1, 0.82, 0, 0.12)
          r:SetScript("OnClick", function(self) if self.id and Node(self.id) then Select(self.id) end end)
          p.rows[n] = r
        end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -(n - 1) * 18)
        r:SetPoint("RIGHT", list, "RIGHT", 0, 0)
        r.id = c.id
        r.text:SetText((COLORS[c.what] or "") .. c.what .. "|r  " .. c.text)
        r:Show()
      end
      for i = n + 1, #p.rows do p.rows[i]:Hide() end
      list:SetHeight(math.max(1, n * 18))
    end
    p:HookScript("OnShow", p.Refresh)
    OnChanged(function(what) if what ~= "drag" and p:IsShown() then p.Refresh() end end)
    changes = p
  end
  changes:Show()
  changes:Raise()
  changes.Refresh()
  return changes
end
function ChangesFrame() return changes end

ns.stamps = ns.stamps or {}
ns.stamps["UI/LiveBar.lua"] = VERSION
