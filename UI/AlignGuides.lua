-- Framesmith by generalwrex. Created 2026-12-04.
-- Read the LICENSE file before using any of this code.
-- Framesmith: UI/AlignGuides.lua
-- Smart guides while you drag or resize: when an edge or the middle of what you're moving lines up
-- with another element, a thin line runs across both and the lined-up sides light up. When two
-- sides meet (one's right edge on the other's left), the shared edge shows as a dotted line.
-- Setting: alignGuides.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

local layer
local pool, used = {}, 0
local EPS = 0.6        -- how close counts as lined up (screen units)
local MAX_LINES = 40

local LINE = { 0.35, 0.85, 1, 0.75 }   -- lined up: cyan
local SIDE = { 0.35, 0.85, 1, 1 }      -- the sides that line up
local MEET = { 1, 0.82, 0.2, 1 }       -- sides that meet: gold dots

local function Layer()
  if layer then return layer end
  layer = CreateFrame("Frame", "FramesmithAlignGuides", UIParent)
  layer:SetAllPoints(UIParent)
  layer:SetFrameStrata(HANDLE_STRATA or "FULLSCREEN")
  layer:SetFrameLevel(60)
  return layer
end

local function Tex(c)
  used = used + 1
  local t = pool[used]
  if not t then
    t = Layer():CreateTexture(nil, "OVERLAY")
    pool[used] = t
  end
  t:SetColorTexture(c[1], c[2], c[3], c[4])
  t:ClearAllPoints()
  t:Show()
  return t
end

-- an up-down or left-right line from (x1, y1) to (x2, y2), in screen units
local function Line(x1, y1, x2, y2, c, thick)
  thick = thick or 1
  local t = Tex(c)
  if math.abs(x1 - x2) < 0.01 then
    local lo, hi = math.min(y1, y2), math.max(y1, y2)
    t:SetPoint("BOTTOMLEFT", layer, "BOTTOMLEFT", x1 - thick / 2, lo)
    t:SetSize(thick, math.max(1, hi - lo))
  else
    local lo, hi = math.min(x1, x2), math.max(x1, x2)
    t:SetPoint("BOTTOMLEFT", layer, "BOTTOMLEFT", lo, y1 - thick / 2)
    t:SetSize(math.max(1, hi - lo), thick)
  end
end

local function Dotted(x1, y1, x2, y2, c)
  local vertical = math.abs(x1 - x2) < 0.01
  local lo, hi = vertical and math.min(y1, y2) or math.min(x1, x2), vertical and math.max(y1, y2) or math.max(x1, x2)
  local p = lo
  while p < hi and used < 400 do
    local e = math.min(hi, p + 3)
    if vertical then Line(x1, p, x1, e, c, 2) else Line(p, y1, e, y1, c, 2) end
    p = p + 6
  end
end

function HideAlignGuides()
  for i = 1, used do pool[i]:Hide() end
  used = 0
end

local function Near(a, b) return math.abs(a - b) < EPS end

---Draw the guides for the elements being moved: drag.nodes ({ n = node, ... } list)
function ShowAlignGuides(moving)
  HideAlignGuides()
  if Settings().alignGuides == false or not moving or #moving == 0 then return end
  Layer()
  -- the moving elements' rect, all together
  local L, R, T, B
  local skip = {}
  for _, s in ipairs(moving) do
    local l, r, t, b = RectOf(s.n)
    if l then
      L, R = L and math.min(L, l) or l, R and math.max(R, r) or r
      T, B = T and math.max(T, t) or t, B and math.min(B, b) or b
    end
    skip[s.n.id] = true
  end
  if not L then return end
  local cx, cy = (L + R) / 2, (T + B) / 2
  local lines = 0
  Walk(function(n)
    if lines >= MAX_LINES or skip[n.id] then return end
    for _, s in ipairs(moving) do if IsInside(n, s.n) then return end end
    -- only what you can see: not elements on another tab or hidden ones
    local w = WidgetOf and WidgetOf(n.id)
    if w and w.IsVisible and not w:IsVisible() then return end
    local ol, or_, ot, ob = RectOf(n)
    if not ol then return end
    local ocx, ocy = (ol + or_) / 2, (ot + ob) / 2
    -- up-down lines: an x lines up (left, right or middle)
    for i, x in ipairs({ L, R, cx }) do
      for j, ox in ipairs({ ol, or_, ocx }) do
        if lines < MAX_LINES and Near(x, ox) then
          lines = lines + 1
          local meet = (i == 1 and j == 2) or (i == 2 and j == 1)
          local lo, hi = math.max(B, ob), math.min(T, ot)
          if meet and lo < hi then
            Dotted(x, lo, x, hi, MEET)
          else
            Line(x, math.min(B, ob), x, math.max(T, ot), LINE, 1)
            if i < 3 then Line(x, B, x, T, SIDE, 2) end
            if j < 3 then Line(ox, ob, ox, ot, SIDE, 2) end
          end
        end
      end
    end
    -- left-right lines: a y lines up (top, bottom or middle)
    for i, y in ipairs({ T, B, cy }) do
      for j, oy in ipairs({ ot, ob, ocy }) do
        if lines < MAX_LINES and Near(y, oy) then
          lines = lines + 1
          local meet = (i == 1 and j == 2) or (i == 2 and j == 1)
          local lo, hi = math.max(L, ol), math.min(R, or_)
          if meet and lo < hi then
            Dotted(lo, y, hi, y, MEET)
          else
            Line(math.min(L, ol), y, math.max(R, or_), y, LINE, 1)
            if i < 3 then Line(L, y, R, y, SIDE, 2) end
            if j < 3 then Line(ol, oy, or_, oy, SIDE, 2) end
          end
        end
      end
    end
  end)
  return lines
end

---How many guide pieces are showing (for tests)
function AlignGuideCount() return used end

ns.stamps = ns.stamps or {}
ns.stamps["UI/AlignGuides.lua"] = VERSION
