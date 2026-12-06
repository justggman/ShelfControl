-- Store: the player's own choices and what follows from them. Pure Lua, tested on the stand.
--   «Pinned», stock levels and ghosts, what «Sell all to vendor» sells, and which slot a moved item
--   goes to. Which items are new is not kept here: the game knows it (C_NewItems, see UI\ItemButton.lua).
local _, ns = ...
local G = ns.Groups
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

---------------------------------------------------------------- stock level
-- n <= 0 or nil removes the norm. info: what is needed to draw a ghost and find its group when none are left.
function S.SetNorm(norms, itemID, n, info)
  n = tonumber(n)
  if not n or n <= 0 then norms[itemID] = nil; return nil end
  n = math.floor(n)
  info = info or {}
  local old = norms[itemID] or {}
  norms[itemID] = { n = n, icon = info.icon or old.icon, name = info.name or old.name, q = info.q or old.q,
                    group = info.group or old.group, ilvl = info.ilvl or old.ilvl,
                    cls = info.cls or old.cls, sub = info.sub or old.sub }
  return n
end

function S.NormOf(norms, itemID)
  local r = norms[itemID]
  return r and r.n or nil
end

-- The stock bar on the icon: filled share (0..1) and whether it is below the norm.
function S.NormBar(total, n)
  if not n or n <= 0 then return nil end
  total = total or 0
  return math.min(1, total / n), total < n
end

-- Ghosts: items with a stock level and none in the given stacks. groupOf(itemID, norm) gives the group
-- (norm: the saved record, with the item's built-in group, class, subclass and name).
function S.Ghosts(norms, totals, groupOf)
  local list = {}
  for id, r in pairs(norms) do
    if (totals[id] or 0) == 0 then
      table.insert(list, { itemID = id, name = r.name, icon = r.icon, q = r.q, ilvl = r.ilvl,
                           group = groupOf and groupOf(id, r) or r.group or G.MISC })
    end
  end
  table.sort(list, function(a, b) return a.itemID < b.itemID end)
  return list
end

function S.Totals(stacks)
  local t = {}
  for _, st in ipairs(stacks) do t[st.itemID] = (t[st.itemID] or 0) + (st.count or 0) end
  return t
end

---------------------------------------------------------------- selling
-- What «Sell all to vendor» sells: the stacks in the group «For the vendor» (grey items with a price
-- get there by the rule, anything else only when the player put it there himself), never pinned ones,
-- never an item with no vendor price, never a quest item, never a locked slot.
-- ctx: groupOf(stack), isPinned(itemID). Returns the stacks and the expected sum in copper.
function S.SellList(stacks, ctx)
  local list, sum = {}, 0
  for _, st in ipairs(stacks) do
    local group = ctx.groupOf and ctx.groupOf(st) or st.group
    local price = st.sell or 0
    if group == G.VENDOR and price > 0 and not st.noValue and not st.quest and st.bind ~= 4 and (st.cls ~= 12)
       and not st.locked and not (ctx.isPinned and ctx.isPinned(st.itemID)) then
      table.insert(list, st)
      sum = sum + price * (st.count or 1)
    end
  end
  return list, sum
end

-- Right before selling a slot: is it still the same item, sellable? (the slot may have changed since the list)
function S.StillSellable(planned, now)
  return now ~= nil and now.itemID == planned.itemID and not now.locked and not now.noValue
         and (now.sell or 0) > 0 and not now.quest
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
