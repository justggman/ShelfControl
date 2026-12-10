-- Snapshot: what each character of the account had when it was last seen (ShelfControlDB.chars,
-- Core\DB.lua), so that another character - or this one away from the banker - can look at it.
-- Written while the player plays: the bags, the keyring, the money and the level at login and after
-- every change; the bank while the banker is open. Read back here in the shape of Scan.Read's records,
-- so a window shows a snapshot the way it shows its bags.
local _, ns = ...
local Scan = ns.Scan
local Snap = {}
ns.Snapshot = Snap

local REAGENT_BAG = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag

---------------------------------------------------------------- the character
-- The character's own name as the game writes it: on WoW Forever UnitName gives the first name and the
-- surname ("Noah", "Wun"); the realm is GetRealmName's.
function Snap.FullName()
  local first, second = UnitName("player")
  first = first or "?"
  if type(second) == "string" and second ~= "" then return first .. " " .. second end
  return first
end

function Snap.Me()
  return Snap.FullName() .. "-" .. (GetRealmName and GetRealmName() or "")
end

local function Chars() return ShelfControlDB and ShelfControlDB.chars end

-- The record of a character by its key; nil when it was never seen (or was forgotten).
function Snap.Get(key)
  local chars = Chars()
  return chars and chars[key] or nil
end

---------------------------------------------------------------- writing
-- A link is kept only when it says more than the item id does: an enchant, a gem, a random suffix, bonus
-- ids (the fields of an item string after «item:id»), or a link of another kind than an item.
local function Telling(link)
  if type(link) ~= "string" then return false end
  local s = link:match("|H(item:[^|]+)|h")
  if not s then return link:find("|H", 1, true) ~= nil end
  local i = 0
  for v in (s .. ":"):gmatch("([^:]*):") do
    i = i + 1
    if ((i >= 3 and i <= 8) or i == 14) and v ~= "" and v ~= "0" then return true end
  end
  return false
end

-- One bag as it is now: { size, family, name (a bag that takes only some things), [slot] = item or false }.
-- nil: no bag in that place.
local function ReadBag(bag)
  local n = C_Container.GetContainerNumSlots(bag) or 0
  if n <= 0 then return nil end
  local _, family = C_Container.GetContainerNumFreeSlots(bag)
  family = family or 0
  local b = { size = n, family = family }
  if Scan.BagType(family, REAGENT_BAG ~= nil and bag == REAGENT_BAG) and C_Container.GetBagName then
    b.name = C_Container.GetBagName(bag)
  end
  for slot = 1, n do
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if info and info.itemID then
      b[slot] = { id = info.itemID, n = info.stackCount or 1, q = info.quality,
                  link = Telling(info.hyperlink) and info.hyperlink or nil, bound = info.isBound or nil }
    else
      b[slot] = false
    end
  end
  return b
end

local counts = {}            -- key -> itemID -> { bags, bank }: built when a tooltip asks, dropped at a write

-- The record of this character, made on first sight. Its name, class, faction and level as they are now.
local function Mine()
  local chars = Chars()
  if not chars then return nil end
  local key = Snap.Me()
  local c = chars[key]
  if not c then
    c = { bags = {}, bank = {} }
    chars[key] = c
  end
  c.name = Snap.FullName()
  c.class = select(2, UnitClass("player"))
  c.faction = UnitFactionGroup and UnitFactionGroup("player") or nil
  c.level = UnitLevel and UnitLevel("player") or nil
  c.money = GetMoney and GetMoney() or 0
  c.bags = type(c.bags) == "table" and c.bags or {}
  c.bank = type(c.bank) == "table" and c.bank or {}
  counts[key] = nil
  return c
end

local function IsPlayerBag(bag) return type(bag) == "number" and bag >= 0 and bag <= Scan.LAST_BAG end

local bankOpen = false
local dirty = {}             -- bag -> true: changed since the last write

-- The bags (all, or the changed ones), the keyring, the money and the level.
local function WriteBags(all)
  local c = Mine()
  if not c then return end
  for bag = 0, Scan.LAST_BAG do
    if all or dirty[bag] then c.bags[bag] = ReadBag(bag) end
  end
  if Scan.KEYRING and (all or dirty[Scan.KEYRING]) then c.keys = ReadBag(Scan.KEYRING) end
  c.bagsAt = time()
end

-- The bank: all of it (anew) or the changed tabs. Only while the banker is open: away from him the game
-- does not give the bank's content.
local function WriteBank(all)
  if not bankOpen then return end
  local c = Mine()
  if not c then return end
  local bank = all and {} or c.bank
  local any = false
  for _, bag in ipairs(Scan.BankBags()) do
    if all or dirty[bag] then
      bank[bag] = ReadBag(bag)
      if bank[bag] then any = true end
    end
  end
  if all and not any then return end   -- the game gave no tab at all (none read): what was kept stays
  c.bank = bank
  c.bankAt = time()
end

local function Flush()
  if not ns.active then return end
  local bank = false
  for bag in pairs(dirty) do
    if not IsPlayerBag(bag) and bag ~= Scan.KEYRING then bank = true end
  end
  WriteBags(false)
  if bank then WriteBank(false) end
  dirty = {}
end

-- Every write also tells who shows a snapshot (Features\Alts.lua) to show it again: whose record changed
-- (this character's, unless another one was forgotten).
local function Changed(key) if ns.SnapshotChanged then ns.SnapshotChanged(key or Snap.Me()) end end

-- (ns.NextFrame runs a function once a frame however often it is asked: these are the same functions each time)
local function FlushNow() Flush(); Changed() end
local function LevelNow() if ns.active then Mine(); Changed() end end
local function BankNow() if ns.active then WriteBank(true); Changed() end end

ns.OnStart(function()
  WriteBags(true)
  Changed()
end)
ns.On("BAG_UPDATE", function(_, bag)
  if bag then dirty[bag] = true end
end)
ns.On("BAG_UPDATE_DELAYED", function()
  if next(dirty) then ns.NextFrame("snapshot", FlushNow) end
end)
-- a bag put into a slot or taken out: every bag is read again
ns.On("BAG_CONTAINER_UPDATE", function()
  for bag = 0, Scan.LAST_BAG do dirty[bag] = true end
  ns.NextFrame("snapshot", FlushNow)
end)
ns.On("PLAYER_MONEY", function()
  if not ns.active then return end
  Mine()
  Changed()
end)
-- (the new level is in UnitLevel a moment later)
ns.On("PLAYER_LEVEL_UP", function() ns.NextFrame("snapshot level", LevelNow) end)
-- The bank: read whole once the game has given it (the next frame), then tab by tab as it changes.
ns.On("BANKFRAME_OPENED", function()
  bankOpen = true
  ns.NextFrame("snapshot bank", BankNow)
end)
ns.On("BANKFRAME_CLOSED", function()
  if not bankOpen then return end
  if ns.active then
    for _, bag in ipairs(Scan.BankBags()) do dirty[bag] = true end
    WriteBank(false)
  end
  bankOpen = false
  Changed()
end)
-- The age of a snapshot is how long ago the character was last seen: the bags are as they were at logout.
ns.On("PLAYER_LOGOUT", function()
  local c = ns.active and Snap.Get(Snap.Me())
  if c then c.bagsAt = time() end
end)

---------------------------------------------------------------- forgetting
-- Drops what is kept of a character; it comes back the next time the player logs in with it. Not this one.
function Snap.Forget(key)
  local chars = Chars()
  if not chars or key == Snap.Me() then return false end
  chars[key] = nil
  counts[key] = nil
  Changed(key)
  return true
end

---------------------------------------------------------------- reading
-- The characters the account has a record of: this one first, then by name.
function Snap.List()
  local list, me = {}, Snap.Me()
  for key, c in pairs(Chars() or {}) do list[#list + 1] = { key = key, c = c, me = key == me } end
  table.sort(list, function(a, b)
    if a.me ~= b.me then return a.me end
    return a.c.name < b.c.name
  end)
  return list
end

-- The bags of a part of a record in their order: "bags" (backpack, bags, the reagent bag), "bank" (the tabs).
local function PartBags(c, part)
  local t = part == "bank" and c.bank or c.bags
  local ids = {}
  for bag, b in pairs(type(t) == "table" and t or {}) do
    if type(bag) == "number" and type(b) == "table" then ids[#ids + 1] = bag end
  end
  table.sort(ids)
  return ids, t
end

-- A part of a record ("bags", "bank", "keys") as Scan.Read gives the live bags: stacks, empties,
-- free slots (none: nothing can be put into a snapshot), pending. What the game does not know of the
-- player now - the quest log of that character, cooldowns, locks - is not there: an item for a quest is
-- one of the class «Quest».
function Snap.Read(key, part)
  local c = Snap.Get(key)
  local stacks, empties, kinds, pending = {}, {}, {}, false
  if not c then return stacks, empties, {}, pending end
  local list
  if part == "keys" then
    list = { { bag = Scan.KEYRING or -1, b = c.keys } }
  else
    local ids, t = PartBags(c, part)
    list = {}
    for _, bag in ipairs(ids) do list[#list + 1] = { bag = bag, b = t[bag] } end
  end
  local order = 0
  for _, e in ipairs(list) do
    local bag, b = e.bag, e.b
    if type(b) == "table" then
      local family = tonumber(b.family) or 0
      local reagent = part == "bags" and REAGENT_BAG ~= nil and bag == REAGENT_BAG
      local btype = Scan.BagType(family, reagent)
      local special = btype ~= nil
      local kind = special and ("family" .. family .. (reagent and "r" or "")) or "normal"
      if not kinds[kind] then
        kinds[kind] = { kind = kind, free = 0, special = special, btype = btype, name = special and b.name or nil }
        table.insert(empties, kinds[kind])
      end
      for slot = 1, tonumber(b.size) or 0 do
        order = order + 1
        local s = b[slot]
        if type(s) == "table" and s.id then
          local d = Scan.ItemDetails(s.id, s.link)
          if d.pending then pending = true end
          local icon = d.icon
          if not icon and C_Item.GetItemInfoInstant then icon = select(5, C_Item.GetItemInfoInstant(s.id)) end
          table.insert(stacks, {
            key = bag .. ":" .. slot, bag = bag, slot = slot, order = order,
            itemID = s.id, count = s.n or 1, icon = icon, link = s.link,
            q = s.q or d.q or 1, locked = false, noValue = false,
            name = d.name or ("#" .. s.id), ilvl = d.ilvl, sell = d.sell or 0, cls = d.cls, sub = d.sub,
            bind = d.bind, bound = s.bound or false, quest = d.cls == 12 or d.bind == 4, start = false,
            slotless = d.slotless, special = special, btype = btype, family = family, bagKind = kind, set = false,
            typeName = d.typeName, subName = d.subName, stackable = (d.maxStack or 1) > 1,
          })
        else
          kinds[kind].free = kinds[kind].free + 1
        end
      end
    end
  end
  return stacks, empties, {}, pending
end

-- How many of an item each character has: { { key, c, me, bags, bank }, ... } in the order of Snap.List,
-- only the characters that have some. The keyring counts with the bags.
local function CountsOf(key, c)
  local t = counts[key]
  if t then return t end
  t = {}
  local function Add(b, field)
    if type(b) ~= "table" then return end
    for slot = 1, tonumber(b.size) or 0 do
      local s = b[slot]
      if type(s) == "table" and s.id then
        local e = t[s.id]
        if not e then e = { bags = 0, bank = 0 }; t[s.id] = e end
        e[field] = e[field] + (s.n or 1)
      end
    end
  end
  for _, b in pairs(type(c.bags) == "table" and c.bags or {}) do Add(b, "bags") end
  Add(c.keys, "bags")
  for _, b in pairs(type(c.bank) == "table" and c.bank or {}) do Add(b, "bank") end
  counts[key] = t
  return t
end

function Snap.Counts(itemID)
  local out = {}
  for _, e in ipairs(Snap.List()) do
    local n = CountsOf(e.key, e.c)[itemID]
    if n and n.bags + n.bank > 0 then
      out[#out + 1] = { key = e.key, c = e.c, me = e.me, bags = n.bags, bank = n.bank }
    end
  end
  return out
end
