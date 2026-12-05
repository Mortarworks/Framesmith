-- Framesmith by generalwrex. Created 2026-12-04.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/FilesWindow.lua
-- Files: how the exported addon is split into files and folders. Off = one .lua file (like
-- always). On = startup in Core\Init.lua, every top-level window in its own UI\<Window>.lua and
-- the logic in Core\Logic.lua. Every path can be changed (folders with \); pieces with the same
-- path share a file. The list on the right is what the .toc loads, in order. /fsm files

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local win
local ROW_H = 26

local function Build()
  local w = Panel("FramesmithFiles", { title = "Files", w = 620, h = 420, key = "files", resizable = true, minW = 560, minH = 320, maxW = 1000, maxH = 900, strata = TOOL_STRATA })
  w.solid = true
  SkinPanel(w)
  CloseOnEscape(w)
  w.split = ToggleRow(w, "filesSplit", "Split into files",
    "Off: the addon is one .lua file. On: startup, every top-level window and the logic each get a file, in folders you choose.", function() w.Refresh() end, 220)
  w.split.get = function() return IsSplit(project) end
  w.split.set = function(v) Edit(v and "split into files" or "one file", SetSplit, project, v) end
  w.split:SetPoint("TOPLEFT", 14, -30)
  w.note = w:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  w.note:SetPoint("TOPLEFT", 16, -58)
  w.note:SetPoint("TOPRIGHT", -16, -58)
  w.note:SetJustifyH("LEFT")
  w.note:SetText("Use \\ for folders (UI\\Bags.lua). Give two pieces the same path to put them in one file.")
  -- the pieces and their paths (left)
  local scroll, content = ScrollArea(w)
  scroll:SetPoint("TOPLEFT", 10, -78)
  -- (the game hangs a scroll list's scrollbar about 22 px outside its right edge: room for it
  -- before the file list on the right)
  scroll:SetPoint("BOTTOMRIGHT", -250, 44)
  content:SetWidth(360)
  w.content = content
  w.rows = {}
  -- what the .toc loads (right)
  w.listHead = w:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  w.listHead:SetPoint("TOPLEFT", w, "TOPRIGHT", -214, -80)
  w.listHead:SetText("The .toc loads")
  w.list = w:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  w.list:SetPoint("TOPLEFT", w.listHead, "BOTTOMLEFT", 0, -6)
  w.list:SetWidth(200)
  w.list:SetJustifyH("LEFT")
  w.list:SetJustifyV("TOP")
  w.reset = SmallButton(w, "Default layout", 120, function() Edit("default file layout", ResetFileLayout, project) end,
    "Default layout", "Core\\Init.lua, UI\\<Window>.lua for each window, Core\\Logic.lua.", 22)
  w.reset:SetPoint("BOTTOMLEFT", 14, 12)
  w.toc = SmallButton(w, "Edit the .toc", 110, function() ShowToc() end, "Edit the .toc", "Title, saved data, icon and the rest of the .toc.", 22)
  w.toc:SetPoint("LEFT", w.reset, "RIGHT", 6, 0)
  w.export = SmallButton(w, "Export", 80, function() ShowExport("addonlua") end, "Export", "The addon's files, ready to copy or save for the companion.", 22)
  w.export:SetPoint("BOTTOMRIGHT", -24, 12)

  local function Row(i)
    local r = CreateFrame("Frame", nil, content)
    r:SetHeight(ROW_H)
    r.label = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    r.label:SetPoint("LEFT", 4, 0)
    r.label:SetWidth(130)
    r.label:SetJustifyH("LEFT")
    r.label:SetWordWrap(false)
    r.field = TextField(r, 200, function(text) if r.commit then r.commit(text) end end)
    r.field:SetPoint("LEFT", 140, 0)
    r.field:SetPoint("RIGHT", -6, 0)
    w.rows[i] = r
    return r
  end

  function w.Refresh()
    if not (w:IsShown() and project) then return end
    w.title:SetText("Files: " .. project.name)
    w.split:Refresh()
    local on = IsSplit(project)
    local pieces = { { "Startup", "main" } }
    for _, id in ipairs(project.roots or {}) do
      local n = project.nodes[id]
      if n then pieces[#pieces + 1] = { n.name, "root", n } end
    end
    pieces[#pieces + 1] = { "Logic", "logic" }
    local y = 0
    for i, pc in ipairs(pieces) do
      local r = w.rows[i] or Row(i)
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 0, -y)
      r:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -y)
      r.label:SetText(pc[2] == "root" and ("|cffffd100" .. pc[1] .. "|r") or pc[1])
      r.field:Set(FilePathOf(project, pc[2], pc[3]))
      r.field:SetEnabled(on)
      r.field:SetAlpha(on and 1 or 0.45)
      r.commit = function(text)
        local clean = CleanFilePath(text, nil)
        if not clean then
          Print("That path won't work: letters, digits and _ only, folders split by \\, ending in .lua.")
          w.Refresh()
          return
        end
        Edit("file for " .. pc[1], SetFilePath, project, pc[2], pc[3], clean)
      end
      r:Show()
      y = y + ROW_H
    end
    for k = #pieces + 1, #w.rows do w.rows[k]:Hide() end
    -- no top-level windows yet: say so where their rows would be
    if not w.empty then
      w.empty = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
      w.empty:SetJustifyH("LEFT")
      w.empty:SetText("No windows yet: add a Frame or Window and it gets its own file here.")
    end
    w.empty:ClearAllPoints()
    w.empty:SetPoint("TOPLEFT", 4, -(y + 6))
    w.empty:SetPoint("TOPRIGHT", content, "TOPRIGHT", -4, -(y + 6))
    w.empty:SetShown(#pieces == 2)
    content:SetHeight(math.max(40, y + (#pieces == 2 and 24 or 0)))
    -- the files the .toc will load, in order
    local folder = AddonFolderName(project)
    local lines = {}
    if on then
      for k, path in ipairs(SplitFileOrder(project)) do lines[#lines + 1] = k .. ".  " .. path end
    else
      lines[1] = "1.  " .. folder .. ".lua"
    end
    w.list:SetText(table.concat(lines, "\n"))
    w.note:SetShown(on)
  end
  w:HookScript("OnShow", w.Refresh)
  OnChanged(function(what) if what ~= "drag" and what ~= "select" and win and win:IsShown() then w.Refresh() end end)
  win = w
  return w
end

function ShowFiles()
  EnsureProject()
  local w = win or Build()
  w:Show()
  w:Raise()
  w.Refresh()
  return w
end
function ToggleFiles() if win and win:IsShown() then win:Hide() else ShowFiles() end end
function FilesFrame() return win end

ns.stamps = ns.stamps or {}
ns.stamps["UI/FilesWindow.lua"] = VERSION
