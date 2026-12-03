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
    elseif event == "PLAYER_LOGIN" then
      ApplyTheme()
      if UpdateMinimapButton then Safely("minimap button", UpdateMinimapButton) end
    end
  end)
end)

ns.stamps = ns.stamps or {}
ns.stamps["Core/Events.lua"] = VERSION
