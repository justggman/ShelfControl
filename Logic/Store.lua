-- Store: the player's own choices and what follows from them. Pure Lua, tested on the stand.
--   «Pinned» and which slot a moved item goes to.
--   Which items are new is not kept here: the game knows it (C_NewItems, see UI\ItemButton.lua).
local _, ns = ...
local S = {}
ns.Store = S

---------------------------------------------------------------- «Pinned»
-- First pins of a character: only the hearthstone; everything else is the player's choice.
S.DEFAULT_PINS = { 6948 }

function S.IndexOf(list, id)
  for i, v in ipairs(list) do if v == id then return i end end
end

-- Puts id at the end of the strip (an already pinned item moves to the end: that is how the order changes).
function S.Pin(list, id)
  local i = S.IndexOf(list, id)
  if i then table.remove(list, i) end
  table.insert(list, id)
end

function S.Unpin(list, id)
  local i = S.IndexOf(list, id)
  if i then table.remove(list, i); return true end
  return false
end

-- The pins of a window for this character, seeded once with the defaults (the bag only).
function S.Pins(cdb, window)
  local p = cdb.pins[window]
  if type(p) ~= "table" then
    p = {}
    if window == "bag" then
      for _, id in ipairs(S.DEFAULT_PINS) do table.insert(p, id) end
    end
    cdb.pins[window] = p
  end
  return p
end

---------------------------------------------------------------- one cell for several slots
-- What a merging window puts into one cell (UI\Window.lua, W:MakeUnits): nil - the slot keeps a cell of
-- its own. Stacks of an item that stacks go together by its id. Things that lie one per slot go
-- together when their kind is ticked in the setting «mergeSingles» (kinds: a set of S.SINGLE_KINDS), and
-- only copies that are the same in every way: the whole link (suffix, enchant) and whether it is bound.
-- What is worn (weapons and armor) never: two of them are two choices for the player. An item the game
-- has not described yet (no class) waits in its own cell.
local GEAR = { [2] = true, [4] = true }   -- item classes: weapon, armor
local SOUL_SHARD = 6265

-- The kinds in the order the settings list them; every kind is ticked in a new profile.
S.SINGLE_KINDS = { "chests", "recipes", "bags", "shards", "other" }

-- chests: what opens (the bag slot says it has loot) and the misc «junk» class where lockboxes and
-- fishing crates are (a locked box has no loot yet); recipes: the recipe class (books too); bags: bags
-- and quivers; shards: the warlock's soul shard.
function S.SingleKind(st)
  if st.itemID == SOUL_SHARD then return "shards" end
  if st.loot or (st.cls == 15 and st.sub == 0) then return "chests" end
  if st.cls == 9 then return "recipes" end
  if st.cls == 1 or st.cls == 11 then return "bags" end
  return "other"
end

function S.MergeKey(st, kinds)
  if st.stackable then return st.itemID end
  if not kinds or not st.link or st.cls == nil or GEAR[st.cls] then return nil end
  if not kinds[S.SingleKind(st)] then return nil end
  return "1:" .. st.link .. (st.bound and ":bound" or "")
end

-- A part split off a stack keeps a cell of its own while the window is open (W:Scan, W:MakeUnits): the
-- slots of item id that hold it now and did not before (before: the window's last read, by key) go into
-- fresh as key -> id. Whether any did.
function S.MarkFresh(fresh, before, stacks, id)
  local any = false
  if not before or not id then return any end
  for _, st in ipairs(stacks) do
    if st.itemID == id and not (before[st.key] and before[st.key].itemID == id) then
      fresh[st.key] = id
      any = true
    end
  end
  return any
end

function S.Totals(stacks)
  local t = {}
  for _, st in ipairs(stacks) do t[st.itemID] = (t[st.itemID] or 0) + (st.count or 0) end
  return t
end

---------------------------------------------------------------- moving a group between bags and bank
-- A free slot for an item among slots { bag, slot, family, free }: a profession bag (family ~= 0) takes
-- only items whose family shares a bit with it; an ordinary bag takes everything. Profession bags first,
-- as the game does.
function S.FreeSlotFor(itemFamily, free)
  itemFamily = itemFamily or 0
  local best
  for _, f in ipairs(free) do
    if not f.used then
      if f.family ~= 0 then
        if itemFamily ~= 0 and ns.BitAnd(itemFamily, f.family) ~= 0 then return f end
      elseif not best then
        best = f
      end
    end
  end
  return best
end

-- A free slot of a bag made for the item, for one that lies in an ordinary bag: slots as above, reagent marks
-- those of the reagent bag (it takes any crafting reagent and has no family). A bag of the item's own kind
-- goes first: the reagent bag's room is of use to more things. nil: no such bag, or no room in it.
function S.HomeSlotFor(itemFamily, isReagent, free)
  itemFamily = itemFamily or 0
  local best
  for _, f in ipairs(free) do
    if f.family ~= 0 then
      if ns.BitAnd(itemFamily, f.family) ~= 0 then return f end
    elseif f.reagent and isReagent and not best then
      best = f
    end
  end
  return best
end

-- bit.band without the bit library (the stand's Lua 5.1 has none).
function ns.BitAnd(a, b)
  if bit and bit.band then return bit.band(a, b) end
  local r, m = 0, 1
  while a > 0 and b > 0 do
    if a % 2 == 1 and b % 2 == 1 then r = r + m end
    a, b, m = math.floor(a / 2), math.floor(b / 2), m * 2
  end
  return r
end
