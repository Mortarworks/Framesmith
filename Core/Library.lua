-- Framesmith by generalwrex. Created 2026-12-03.
-- Read the LICENSE file before using any of this code.
-- Framesmith: Core/Library.lua
-- Your own library, kept across projects (FramesmithDB):
--   styles: an element's look (its props that aren't text or numbers it needs: font, colors,
--     backdrop, the window look...) by name, applied to any picked elements of the same type.
--   pieces: picked elements (with everything inside them) saved by name; the Toolbox lists them
--     under My pieces, and adding one puts a copy into the picked frame.

local ADDON, ns = ...
ns.env = ns.env or setmetatable({ ADDON = ADDON, ns = ns }, { __index = _G })
setfenv(1, ns.env)

-- props that are content, not look (a style leaves them alone)
local NOT_LOOK = { text = true, title = true, label = true, tooltip = true, options = true, tabs = true, value = true,
  min = true, max = true, step = true, selected = true, page = true, checked = true, live = true, liveValue = true,
  liveMax = true, action = true, inner = true, icon = true, texture = true }

local function Lib()
  db.styles = db.styles or {}
  db.pieces = db.pieces or {}
  return db
end

---Save the look of a node as a style
function SaveStyle(name, node)
  name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if name == "" or not node then return false end
  local look = {}
  for _, p in ipairs(TYPES[node.type].props or {}) do
    if not NOT_LOOK[p.key] then look[p.key] = CopyDeep(Prop(node, p.key)) end
  end
  Lib().styles[name] = { type = node.type, props = look, alpha = node.alpha, at = time() }
  return true
end

---Style names for a type (sorted)
function StylesFor(typeKey)
  local list = {}
  for name, st in pairs(Lib().styles) do if not typeKey or st.type == typeKey then list[#list + 1] = name end end
  table.sort(list)
  return list
end

---Apply a style to the picked elements of its type; returns how many changed
function ApplyStyle(name)
  local st = Lib().styles[name]
  if not st then return 0 end
  local n = 0
  Edit("style " .. name, function()
    for _, node in ipairs(Selected()) do
      if node.type == st.type then
        node.props = node.props or {}
        for k, v in pairs(st.props) do node.props[k] = CopyDeep(v) end
        if st.alpha then node.alpha = st.alpha end
        n = n + 1
      end
    end
  end)
  return n
end

function DeleteStyle(name) Lib().styles[name] = nil end

---Save the picked elements (and what's in them) as a piece
function SavePiece(name)
  name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local list = TopSelected()
  if name == "" or #list == 0 then return false end
  local trees = {}
  for _, n in ipairs(list) do trees[#trees + 1] = CopyTree(n) end
  local first = list[1]
  Lib().pieces[name] = { trees = trees, icon = TYPES[first.type].icon, count = #list, at = time() }
  Changed("library")
  return true
end

function PieceNames()
  local list = {}
  for name in pairs(Lib().pieces) do list[#list + 1] = name end
  table.sort(list)
  return list
end
function PieceInfo(name) return Lib().pieces[name] end

---Add a saved piece into the picked frame (or the screen); returns the new top elements
function AddPiece(name)
  local piece = Lib().pieces[name]
  if not piece then return nil end
  EnsureProject()
  local parent = AddTargetParent()
  local tops
  Edit("add " .. name, function() tops = PasteTrees(piece.trees, parent and parent.id or nil, Settings().gridSize or 16) end)
  if tops and tops[1] then Select(tops[1].id) end
  return tops
end

function DeletePiece(name) Lib().pieces[name] = nil; Changed("library") end

ns.stamps = ns.stamps or {}
ns.stamps["Core/Library.lua"] = VERSION
