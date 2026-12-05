-- Framesmith by generalwrex. Created 2026-12-02.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/CodeWindow.lua
-- The code window (/fsm code): a Lua editor with line numbers and colors. While you type it
-- compiles the code (nothing runs) and lints it; problems are listed under it (click one to go to
-- its line) and the line with an error is marked. Run runs it for real, only when you click.
-- From export loads your design's code; Import design reads the design at its bottom back.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local win
local GUTTER = 34
local LEVEL_COLOR = { error = "|cffff5555", warning = "|cffffd100", info = "|cff9d9d9d" }

local codeFont
local function CodeFont()
  if codeFont then return codeFont end
  codeFont = CreateFont("FramesmithCodeFont")
  local base = _G.ChatFontNormal
  local file = base and base.GetFont and base:GetFont() or "Fonts\\ARIALN.TTF"
  if type(file) ~= "string" then file = "Fonts\\ARIALN.TTF" end
  codeFont:SetFont(file, Settings().codeSize or 13, "")
  return codeFont
end

-- Visual rows per line (long lines wrap), measured with a hidden string in the same font
local function Rows(w, lines, avail)
  local rows = {}
  for i, line in ipairs(lines) do
    w.measure:SetText(line == "" and " " or line:gsub("|", "||"))
    local width = w.measure:GetStringWidth() or 0
    rows[i] = math.max(1, math.ceil((width + 2) / math.max(40, avail)))
  end
  return rows
end

local function SplitLines(text)
  local lines = {}
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = line end
  return lines
end

local function LineHeight(w)
  w.measure:SetText("Xg")
  local h = w.measure:GetStringHeight() or 13
  if h <= 0 then h = 13 end
  return h
end

local CHUNK = 40 -- lines per colored font string

-- one piece of the colored copy (made the first time it's needed)
function ColoredChunk(w, k)
  local fs = w.chunks[k]
  if fs then return fs end
  fs = w.overlay:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(CodeFont())
  fs:SetJustifyH("LEFT")
  fs:SetJustifyV("TOP")
  if fs.SetNonSpaceWrap then fs:SetNonSpaceWrap(true) end
  w.chunks[k] = fs
  return fs
end

local function Refresh(w)
  local text = w.box:GetText() or ""
  db.codeText = text
  local lines = SplitLines(text)
  local avail = (w.box:GetWidth() or 400) - 4
  local rows = Rows(w, lines, avail)
  -- line numbers, with blank rows where a long line wraps
  local g = {}
  for i, n in ipairs(rows) do
    g[#g + 1] = tostring(i)
    for _ = 2, n do g[#g + 1] = "" end
  end
  w.gutter:SetText(table.concat(g, "\n"))
  local lh = LineHeight(w)
  -- check and lint
  local result = { problems = {}, kinds = {} }
  if Settings().codeCheck ~= false then
    result = LintCode(text, { globals = Settings().lintGlobals ~= false, unknown = Settings().lintGlobals ~= false,
      unused = Settings().lintUnused ~= false, shadow = Settings().lintUnused ~= false, frames = Settings().lintFrames ~= false })
  end
  w.result = result
  -- colors on top of the (dimmed) text you type into
  -- (in chunks of lines: one font string stops drawing partway once it gets long, and color
  -- codes make it about three times the code's length)
  if Settings().codeColors ~= false then
    local colored = SplitLines(Colorize(text, result))
    -- each chunk sits right under the one before, as tall as it really drew (adding up guessed
    -- wrapped lines made long code drift a line off the text)
    local top, k = 0, 0
    for first = 1, #colored, CHUNK do
      k = k + 1
      local fs = ColoredChunk(w, k)
      local last = math.min(#colored, first + CHUNK - 1)
      fs:ClearAllPoints()
      fs:SetPoint("TOPLEFT", w.box, "TOPLEFT", 0, -top)
      fs:SetPoint("TOPRIGHT", w.box, "TOPRIGHT", 0, -top)
      fs:SetText(table.concat(colored, "\n", first, last))
      local hgt = fs:GetStringHeight() or 0
      if hgt <= 0 then
        local n = 0
        for i = first, last do n = n + (rows[i] or 1) end
        hgt = n * lh
      end
      fs:Show()
      top = top + hgt
    end
    for i = k + 1, #w.chunks do w.chunks[i]:Hide() end
    w.box:SetTextColor(0.42, 0.42, 0.46, 1)
  else
    for _, fs in ipairs(w.chunks) do fs:Hide() end
    w.box:SetTextColor(0.9, 0.9, 0.9, 1)
  end
  -- the error line, marked
  local err
  for _, p in ipairs(result.problems) do if p.level == "error" then err = p break end end
  if err then
    local before = 0
    for i = 1, err.line - 1 do before = before + (rows[i] or 1) end
    w.errBar:ClearAllPoints()
    w.errBar:SetPoint("TOPLEFT", w.box, "TOPLEFT", -GUTTER, -before * lh)
    w.errBar:SetPoint("TOPRIGHT", w.box, "TOPRIGHT", 0, -before * lh)
    w.errBar:SetHeight(lh * (rows[err.line] or 1))
    w.errBar:Show()
  else
    w.errBar:Hide()
  end
  -- the list under it
  local n = { error = 0, warning = 0, info = 0 }
  for i, p in ipairs(result.problems) do
    n[p.level] = n[p.level] + 1
    local r = w.rows[i]
    if not r then
      r = CreateFrame("Button", nil, w.listContent)
      r:SetHeight(16)
      r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      r.text:SetPoint("LEFT", 4, 0)
      r.text:SetPoint("RIGHT", -4, 0)
      r.text:SetJustifyH("LEFT")
      r.text:SetWordWrap(false)
      local hl = r:CreateTexture(nil, "HIGHLIGHT")
      hl:SetAllPoints()
      hl:SetColorTexture(1, 1, 1, 0.08)
      r:SetScript("OnClick", function(self) Safely("go to line", GoToLine, self.line) end)
      w.rows[i] = r
    end
    r.line = p.line
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 0, -(i - 1) * 16)
    r:SetPoint("TOPRIGHT", w.listContent, "TOPRIGHT", 0, -(i - 1) * 16)
    r.text:SetText(("%sLine %d|r  %s"):format(LEVEL_COLOR[p.level], p.line, (p.text or ""):gsub("|", "||")))
    r:Show()
  end
  for i = #result.problems + 1, #w.rows do w.rows[i]:Hide() end
  w.listContent:SetHeight(math.max(10, #result.problems * 16))
  if Settings().codeCheck == false then
    w.status:SetText("|cff9d9d9dChecking is off (Settings).|r")
  elseif n.error > 0 then
    w.status:SetText(("|cffff5555Doesn't compile|r (line %d). %d warnings."):format(err.line, n.warning))
  else
    w.status:SetText(("|cff40ff40Compiles.|r %d warnings, %d notes."):format(n.warning, n.info))
  end
  -- the editor fills at least the visible area, so a click anywhere in it puts the cursor in it
  local total = 0
  for _, n in ipairs(rows) do total = total + n end
  local h = math.max((w.scroll:GetHeight() or 0) - 4, total * lh + 20)
  w.box:SetHeight(h)
  w.content:SetHeight(h)
end

function GoToLine(line)
  local w = win
  if not w then return end
  local text = w.box:GetText() or ""
  local pos, l = 0, 1
  while l < line do
    local nl = text:find("\n", pos + 1, true)
    if not nl then break end
    pos, l = nl, l + 1
  end
  w.box:SetFocus()
  w.box:SetCursorPosition(pos)
end

local function Later(w)
  w.pending = (w.pending or 0) + 1
  local mine = w.pending
  C_Timer.After(Settings().codeCheck == false and 0 or 0.35, function()
    if w.pending == mine then Safely("code check", Refresh, w) end
  end)
end

local function Build()
  local w = Panel("FramesmithCode", { title = "Code", w = 760, h = 600, key = "code", resizable = true, minW = 740, minH = 360, maxW = 1600, maxH = 1200, strata = TOOL_STRATA })
  w.solid = true
  SkinPanel(w)
  CloseOnEscape(w)
  w.measure = w:CreateFontString(nil, "BACKGROUND")
  w.measure:SetFontObject(CodeFont())
  w.measure:SetPoint("TOPLEFT", 10, -10)
  w.measure:Hide()

  -- buttons
  local x = 12
  local function Btn(text, width, fn, tipTitle, tipText)
    local b = SmallButton(w, text, width, fn, tipTitle, tipText, 22)
    b:SetPoint("TOPLEFT", x, -28)
    x = x + width + 4
    return b
  end
  -- (the row ends at 522 px: the Colors/Check switches start at 558 in the 760 px window)
  w.fromExport = Btn("From export", 92, function()
    EnsureProject()
    w.box:SetText(StripDesign(ExportLua(project)))
    w.box:SetCursorPosition(0)
    Refresh(w)
  end, "From export", "Puts your design's exported code in here (the open project).")
  w.importB = Btn("Import design", 100, function()
    local name, info = ImportDesign(w.box:GetText() or "")
    if name then Print(("Opened %s (%d elements) from the code window."):format(name, info))
      if not Designing() then StartDesigning() end
    else Print(tostring(info)) end
  end, "Import design", "Reads the design at the bottom of the code (edit it here if you like) into a new project.")
  w.snippets = Btn("Snippets", 68, function() ShowSnippetMenu(w.snippets) end,
    "Snippets", "Ready-made bits of addon code (slash command, events, saved data, timers, frames, Forever's own ways). Click one to put it where your cursor is.")
  w.check = Btn("Check", 56, function() Refresh(w) end, "Check", "Compiles it (nothing runs) and lints it now.")
  w.run = Btn("|cffff8040Run|r", 48, function()
    local text = w.box:GetText() or ""
    local ok, line, msg = RunCode(text, (project and AddonFolderName(project)) or "FramesmithRun")
    if ok then
      w.status:SetText("|cff40ff40Ran without errors.|r Frames it made stay until /reload.")
      Print("Code ran without errors.")
    else
      w.status:SetText(("|cffff5555Error%s:|r %s"):format(line and (" on line " .. line) or "", tostring(msg):gsub("|", "||")))
      if line then GoToLine(line) end
    end
  end, "Run", "Runs the code in the game for real (only when you click). Errors are caught and shown with their line. Frames it makes stay until /reload.")
  w.copy = Btn("Select all", 72, function() w.box:SetFocus(); w.box:HighlightText() end, "Select all", "Then Ctrl+C to copy.")
  w.clear = Btn("Clear", 50, function() w.box:SetText(""); Refresh(w) end)
  w.colorsT = ToggleRow(w, "codeColors", "Colors", "Syntax colors on the code.", function() Refresh(w) end, 90)
  w.colorsT:SetPoint("TOPRIGHT", -112, -30)
  w.checkT = ToggleRow(w, "codeCheck", "Check", "Compile check and lint while you type.", function() Refresh(w) end, 90)
  w.checkT:SetPoint("LEFT", w.colorsT, "RIGHT", 4, 0)

  -- the editor
  local scroll = CreateFrame("ScrollFrame", nil, w, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 10, -58)
  scroll:SetPoint("BOTTOMRIGHT", -30, 150)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(700, 400)
  scroll:SetScrollChild(content)
  w.scroll, w.content = scroll, content
  local bg = content:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.07, 0.07, 0.09, 1)
  local gutterBg = content:CreateTexture(nil, "BORDER")
  gutterBg:SetPoint("TOPLEFT")
  gutterBg:SetPoint("BOTTOMLEFT")
  gutterBg:SetWidth(GUTTER - 4)
  gutterBg:SetColorTexture(0.11, 0.11, 0.14, 1)
  w.gutter = content:CreateFontString(nil, "OVERLAY")
  w.gutter:SetFontObject(CodeFont())
  w.gutter:SetPoint("TOPRIGHT", content, "TOPLEFT", GUTTER - 8, 0)
  w.gutter:SetWidth(GUTTER - 8)
  w.gutter:SetJustifyH("RIGHT")
  w.gutter:SetJustifyV("TOP")
  w.gutter:SetTextColor(0.45, 0.45, 0.5)
  local box = CreateFrame("EditBox", nil, content)
  box:SetMultiLine(true)
  box:SetAutoFocus(false)
  box:SetFontObject(CodeFont())
  box:SetMaxLetters(0)
  box:SetPoint("TOPLEFT", GUTTER, 0)
  box:SetWidth(660)
  box:SetTextInsets(0, 0, 0, 0)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  box:SetScript("OnTabPressed", function(self) self:Insert("  ") end)
  box:SetScript("OnTextChanged", function(self, user) if user then Later(w) end end)
  box:SetScript("OnCursorChanged", function(self, cx, cy, cw, ch)
    -- keep the cursor in view while typing
    local top = -cy
    local view = scroll:GetHeight() or 300
    local at = scroll:GetVerticalScroll() or 0
    if top < at then scroll:SetVerticalScroll(top)
    elseif top + (ch or 14) > at + view then scroll:SetVerticalScroll(top + (ch or 14) - view) end
  end)
  w.box = box
  -- the error line mark (under the text)
  w.errBar = content:CreateTexture(nil, "ARTWORK")
  w.errBar:SetColorTexture(1, 0.2, 0.2, 0.22)
  w.errBar:Hide()
  -- the colored copy of the text, drawn over the dimmed text you type into
  local overlay = CreateFrame("Frame", nil, content)
  overlay:SetAllPoints(box)
  overlay:EnableMouse(false)
  overlay:SetFrameLevel((box:GetFrameLevel() or 1) + 2)
  w.overlay = overlay
  w.chunks = {}
  w.colored = ColoredChunk(w, 1)
  -- clicking anywhere in the code area puts the cursor in it
  content:EnableMouse(true)
  content:SetScript("OnMouseDown", function() box:SetFocus() end)
  scroll:EnableMouse(true)
  scroll:SetScript("OnMouseDown", function() box:SetFocus(); box:SetCursorPosition(#(box:GetText() or "")) end)
  scroll:HookScript("OnSizeChanged", function(_, sw)
    if not sw or sw <= 0 then return end
    content:SetWidth(sw)
    box:SetWidth(sw - GUTTER - 6)
    Later(w)
  end)

  -- problems
  local listLabel = w:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  listLabel:SetPoint("BOTTOMLEFT", 14, 128)
  listLabel:SetText("Problems (click one to go to its line)")
  local listScroll, listContent = ScrollArea(w)
  listScroll:SetPoint("TOPLEFT", w, "BOTTOMLEFT", 10, 124)
  listScroll:SetPoint("BOTTOMRIGHT", -30, 32)
  w.listContent = listContent
  w.rows = {}
  w.status = w:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  w.status:SetPoint("BOTTOMLEFT", 14, 12)
  w.status:SetPoint("BOTTOMRIGHT", -24, 12)
  w.status:SetJustifyH("LEFT")
  w.status:SetWordWrap(false)
  w.OnResized = function() Later(w) end
  w:HookScript("OnShow", function() Safely("code window", Refresh, w) end)
  w.Refresh = function() Refresh(w) end
  win = w
  return w
end

---Put a snippet's code where the cursor is (on a line of its own)
function InsertSnippet(s)
  local w = win or Build()
  if not w:IsShown() then ShowCode() end
  local text = w.box:GetText() or ""
  local at = w.box:GetCursorPosition() or #text
  local code = s.code
  if at > 0 and text:sub(at, at) ~= "\n" then code = "\n" .. code end
  w.box:SetFocus()
  w.box:Insert(code)
  Refresh(w)
  w.status:SetText(("|cff40ff40Added:|r %s. %s"):format(s.name, w.status:GetText() or ""))
end

---The Snippets menu, under the button that opened it
function ShowSnippetMenu(owner)
  return ShowMenu(owner, SnippetMenuItems(function(s) InsertSnippet(s) end))
end

---Open the code window (with text, or what was in it last time)
function ShowCode(text)
  local w = win or Build()
  if text then w.box:SetText(text)
  elseif (w.box:GetText() or "") == "" and db.codeText then w.box:SetText(db.codeText) end
  w:Show()
  w:Raise()
  Refresh(w)
  return w
end

function ToggleCode()
  if win and win:IsShown() then win:Hide() else ShowCode() end
end
function CodeFrame() return win end

ns.stamps = ns.stamps or {}
ns.stamps["UI/CodeWindow.lua"] = VERSION
