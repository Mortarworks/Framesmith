-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: Core/Events.lua
-- Loading the saved data, and logging in.
local ADDON, ns = ...; ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G }); setfenv(1, ns.env)

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(_, event, arg1)
  Safely(event, function()
    if event == "ADDON_LOADED" then
      if arg1 ~= ADDON then return end
      _G.FramesmithDB = _G.FramesmithDB or {}
      db = FramesmithDB
      for k, v in pairs(DEFAULTS) do
        if db[k] == nil then db[k] = type(v) == "table" and {} or v end
      end
      if db.version ~= VERSION then db.errors = {}; db.version = VERSION end
      Safely("version check", StartVersionCheck)
      Safely("link", StartLink)
    elseif event == "PLAYER_LOGIN" then
      ApplyTheme()
      if UpdateMinimapButton then Safely("minimap button", UpdateMinimapButton) end
      -- back to where you were after Framesmith's Reload button
      if db.resume and C_Timer then C_Timer.After(0.5, function() Safely("resume", ResumeAfterReload) end) end
    end
  end)
end)

------------------------------------------------------------------------
-- Reload (the button): remember where you were, /reload, and come back to it
------------------------------------------------------------------------
-- the windows that come back (panels key -> how to open it)
local REOPEN = {
  logic = function() return ShowLogic() end, code = function() return ShowCode() end, toc = function() return ShowToc() end,
  events = function() return ShowEventWatch() end, translate = function() return ShowTranslate() end,
  changes = function() return ShowChanges() end, projects = function() return ToggleProjects() end,
  export = function() return ShowExport() end,
}

---What's open now (project, designing, test mode, windows, picks, the Logic window's Find)
function ResumeState()
  local st = { at = time(), project = project and project.name, designing = Designing and Designing() or false,
    testing = TestMode and TestMode() or false, windows = {}, picked = {} }
  for key, f in pairs(panels) do
    if REOPEN[key] and f.IsShown and f:IsShown() then st.windows[#st.windows + 1] = key end
  end
  table.sort(st.windows)
  for _, id in ipairs(selOrder or {}) do st.picked[#st.picked + 1] = id end
  local lw = LogicFrame and LogicFrame()
  if lw and lw:IsShown() and lw.find and lw.find:IsShown() then st.logicFind = lw.find.search:GetText() or "" end
  return st
end

---Remember where you are and reload the UI (Framesmith comes back the same way)
function ReloadAndResume()
  if InCombatLockdown() then Print("After combat.") return end
  if TestMode and TestMode() then ExitTestMode() db.resume = ResumeState() db.resume.testing = true
  else db.resume = ResumeState() end
  if LiveRunning and LiveRunning() then db.resume.live = true end
  ReloadUI()
end

---After the reload: open it all again (only if the reload was ours, a moment ago)
function ResumeAfterReload()
  local st = db.resume
  db.resume = nil
  if not st or (time() - (st.at or 0)) > 300 then return end
  if st.project and db.projects[st.project] then OpenProject(st.project) end
  if st.designing then StartDesigning() end
  for _, key in ipairs(st.windows or {}) do
    local open = REOPEN[key]
    if open then Safely("reopen " .. key, open) end
  end
  if st.picked and #st.picked > 0 then
    for i, id in ipairs(st.picked) do if Node(id) then Select(id, i > 1) end end
  end
  if st.logicFind and ToggleLogicFind then
    ToggleLogicFind(true)
    local lw = LogicFrame()
    lw.find.search:SetText(st.logicFind)
    if RefreshLogicFind then Safely("logic find", RefreshLogicFind) end
  end
  if st.live and RunLive then Safely("live", RunLive) end
  if st.testing and EnterTestMode then EnterTestMode() end
  Print("Back where you were" .. (st.project and (": " .. st.project) or "") .. ".")
end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Events.lua"] = VERSION
