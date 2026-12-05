-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/Bug.lua
-- /fsm bug: a copyable report for a CurseForge or GitHub comment.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local win

function BugReportText()
  local lines = {}
  local function Add(t) lines[#lines + 1] = t end
  local build, buildNumber, _, interface = GetBuildInfo()
  Add("What I was doing: ")
  Add("")
  Add(("Framesmith %s · game %s (%s, interface %s) · %s"):format(VERSION, tostring(build or "?"), tostring(buildNumber or "?"),
    tostring(interface or "?"), GetLocale and GetLocale() or "?"))
  Add(("Projects %d · open: %s (%d elements) · designing %s · testing %s · mode %s"):format(CountKeys(db.projects),
    project and project.name or "none", project and CountKeys(project.nodes) or 0, tostring(Designing()), tostring(TestMode()), tostring(db.mode)))
  local keys = {}
  for k, v in pairs(db) do if type(v) ~= "table" then keys[#keys + 1] = k .. "=" .. tostring(v) end end
  table.sort(keys)
  Add("Settings: " .. table.concat(keys, ", "))
  local loaded = {}
  if C_AddOns and C_AddOns.GetNumAddOns then
    for i = 1, C_AddOns.GetNumAddOns() do
      local name = C_AddOns.GetAddOnInfo and C_AddOns.GetAddOnInfo(i)
      if name and name ~= ADDON and C_AddOns.IsAddOnLoaded(i) then loaded[#loaded + 1] = name end
    end
  end
  table.sort(loaded)
  local shown = {}
  for i = 1, math.min(#loaded, 25) do shown[i] = loaded[i] end
  Add(("Other addons (%d): %s%s"):format(#loaded, #shown > 0 and table.concat(shown, ", ") or "none",
    #loaded > 25 and (", +%d more"):format(#loaded - 25) or ""))
  local errors = db.errors or {}
  if #errors == 0 then
    Add("Errors: none caught")
  else
    Add(("Errors (last %d of %d):"):format(math.min(#errors, 5), #errors))
    for i = math.max(1, #errors - 4), #errors do
      local e = errors[i]
      Add(("- %s %s: %s"):format(date("%m-%d %H:%M", e.at or 0), tostring(e.where), tostring(e.error):sub(1, 220)))
    end
  end
  return table.concat(lines, "\n")
end

---The online guide: the game can't open websites, so the link comes in a box to copy
function ShowGuide()
  ShowCopyBox("Framesmith guide",
    "A step-by-step tutorial, every element, box and {token}, How do I..., and answers to common questions. Ctrl+C the link, then paste it in your browser:",
    GUIDE_URL, 150)
end

---The Mortarworks Discord, also a link to copy
function ShowDiscord()
  ShowCopyBox("Framesmith on Discord",
    "Help, bugs and chat: when you join, pick Framesmith and you'll get its help and bugs channels. Ctrl+C the link, then paste it in your browser:",
    DISCORD_URL, 150)
end

function ShowCopyBox(titleText, hintText, text, height)
  if not win then
    local w = Panel("FramesmithBugWindow", { title = "", w = 520, h = 340, key = "bug", strata = "TOOLTIP" })
    w.solid = true
    SkinPanel(w)
    tinsert(UISpecialFrames, "FramesmithBugWindow")
    w.hint = w:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    w.hint:SetPoint("TOPLEFT", 12, -28)
    w.hint:SetPoint("TOPRIGHT", -12, -28)
    w.hint:SetJustifyH("LEFT")
    local scroll = CreateFrame("ScrollFrame", nil, w, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", w.hint, "BOTTOMLEFT", 2, -8)
    scroll:SetPoint("BOTTOMRIGHT", -34, 42)
    w.ok = SmallButton(w, "Okay", 90, function() w:Hide() end, nil, nil, 22)
    w.ok:SetPoint("BOTTOMRIGHT", -14, 12)
    local box = CreateFrame("EditBox", nil, scroll)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetFontObject("ChatFontNormal")
    box:SetWidth(460)
    box:SetScript("OnEscapePressed", function() w:Hide() end)
    scroll:SetScrollChild(box)
    w.box = box
    win = w
  end
  win:SetHeight(height or 340)
  win.title:SetText(titleText)
  win.hint:SetText(hintText)
  win.box:SetText(text)
  win:Show()
  ApplyTheme()
  win.box:SetFocus()
  win.box:HighlightText()
end

function ShowBugReport()
  ShowCopyBox("Framesmith Bug Report", "Write what you were doing on the first line, then Ctrl+A, Ctrl+C.", BugReportText())
end
function BugFrame() return win end

ns.stamps = ns.stamps or {}
ns.stamps["UI/Bug.lua"] = VERSION
