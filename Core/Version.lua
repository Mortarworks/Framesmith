-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: Core/Version.lua
-- "A newer Framesmith is out": the only thing Framesmith says to other players is its version
-- number (MortarStack's Version module, on a hidden channel plus guild and group). Always on.
local ADDON, ns = ...; ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G }); setfenv(1, ns.env)

VERSION_CHANNEL = "FramesmithNet"
versionCheck = nil

function StartVersionCheck()
  local MS = _G.MortarStack
  if versionCheck or not (MS and MS:Has("Version")) then return end
  versionCheck = MS:Get("Version").New({
    prefix = "Framesmith",
    channel = VERSION_CHANNEL,
    name = "Framesmith",
    version = VERSION,
    enabled = function() return true end,
    print = Print,
    safely = Safely,
    notice = "A newer %s is out: |cffffffff%s|r (you have %s). Grab it from CurseForge.",
  })
  versionCheck.Start()
  _G.FramesmithVersionCheck = versionCheck -- for tools: stats and announcing a release
end

function NewestVersionHeard()
  return versionCheck and versionCheck.Newest()
end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Version.lua"] = VERSION
