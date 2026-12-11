-- Scan: what is in a set of bags, read from the game (C_Container, C_Item).
local _, ns = ...
local Scan = {}
ns.Scan = Scan

local function NumSlots(bag)
  return (C_Container.GetContainerNumSlots(bag)) or 0
end

-- The character's bags: backpack 0, bags 1-4 and the reagent bag 5 when the client has one.
Scan.LAST_BAG = (Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag) or NUM_BAG_SLOTS or 4
function Scan.PlayerBags()
  local list = {}
  for bag = 0, Scan.LAST_BAG do
    if NumSlots(bag) > 0 then table.insert(list, bag) end
  end
  return list
end

-- The bank: WoW Forever has character bank tabs (CharacterBankTab_1 is the bank itself, the next ones
-- are the bank bag slots); an older client has the bank container -1 and bags after the player's.
function Scan.BankBags()
  local list = {}
  local idx = Enum and Enum.BagIndex
  if idx and idx.CharacterBankTab_1 then
    for i = 1, 12 do
      local bag = idx["CharacterBankTab_" .. i]
      if bag and NumSlots(bag) > 0 then table.insert(list, bag) end
    end
    return list
  end
  local bank = BANK_CONTAINER or -1
  if NumSlots(bank) > 0 then table.insert(list, bank) end
  local first = (NUM_BAG_SLOTS or 4) + 1
  for bag = first, first + (NUM_BANKBAGSLOTS or 6) - 1 do
    if NumSlots(bag) > 0 then table.insert(list, bag) end
  end
  return list
end

Scan.KEYRING = Enum and Enum.BagIndex and Enum.BagIndex.Keyring or nil

-- Has the item no slot to be worn in? The game names the slot of everything that can be worn; for the
-- rest it gives an empty name or its «not equippable» one.
local function Slotless(equipLoc)
  return equipLoc ~= nil and (equipLoc == "" or equipLoc:find("NON_EQUIP", 1, true) ~= nil)
end

-- Details of an item; some may be missing while the client has not loaded it yet (pending = true).
function Scan.ItemDetails(itemID, link)
  local name, _, q, ilvl, _, typeName, subName, maxStack, equipLoc, icon, sell, cls, sub, bind = C_Item.GetItemInfo(link or itemID)
  local d = { name = name, q = q, ilvl = ilvl, sell = sell, cls = cls, sub = sub, bind = bind, icon = icon,
              typeName = typeName, subName = subName, maxStack = maxStack, slotless = Slotless(equipLoc) }
  if not name then
    d.pending = true
    if C_Item.GetItemInfoInstant then
      local _, _, _, loc, _, c, s = C_Item.GetItemInfoInstant(itemID)
      d.cls, d.sub, d.slotless = c, s, Slotless(loc)
    end
    if link then d.name = link:match("%[(.-)%]") end
    if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
  end
  return d
end

-- What the quests in the log ask for: the names of their item objectives (the game gives no item id
-- there, only the text «Name: 2/5» or «2/5 Name») and, when the player has QuestieDB, the ids of every
-- item its data names for those quests - the objectives, the item a quest hands out, the items it needs
-- besides (one to combine with another). QuestieDB is read where it is installed, nothing of it is
-- copied here. Read again after the log changed.
local QUESTIEDB_CONTRACT = 5      -- the version of QuestieDB's public api (its srcpi.lua) this reads
local needs
ns.On("QUEST_LOG_UPDATE", function() needs = nil end)

local function QuestieQuests()
  local db = LibQuestieDB
  if type(db) == "table" and db.RequireContract and db.RequireContract(QUESTIEDB_CONTRACT) then return db.Quest end
end

local function AddQuestieItems(ids, quests, questID)
  if not quests.Exists(questID) then return end
  local objectives = quests.Get(questID, "objectives")
  for _, o in ipairs(objectives and objectives[3] or {}) do
    if type(o) == "table" and o[1] then ids[o[1]] = true end
  end
  local given = quests.Get(questID, "sourceItemId")
  if given and given > 0 then ids[given] = true end
  for _, id in ipairs(quests.Get(questID, "requiredSourceItems") or {}) do ids[id] = true end
end

function Scan.QuestNeeds()
  if needs then return needs end
  needs = { names = {}, ids = {} }
  local log = C_QuestLog
  if not (log and log.GetNumQuestLogEntries and log.GetInfo and log.GetQuestObjectives) then return needs end
  local quests = QuestieQuests()
  for i = 1, (log.GetNumQuestLogEntries()) or 0 do
    local info = log.GetInfo(i)
    if info and not info.isHeader and info.questID then
      for _, o in ipairs(log.GetQuestObjectives(info.questID) or {}) do
        if o.type == "item" and o.text then
          local name = o.text:gsub("^%d+%s*/%s*%d+%s*", ""):gsub("%s*:?%s*%d+%s*/%s*%d+%s*$", "")
          if name ~= "" then needs.names[name] = true end
        end
      end
      if quests then AddQuestieItems(needs.ids, quests, info.questID) end
    end
  end
  return needs
end

-- The type of a bag that takes only some things, by the game's bag family (a bit per kind of thing;
-- 0: the bag takes anything). The bits are the ones the bags have in the game's own item table (WoW
-- Forever 1.60.1): quiver 1, ammo pouch 2, soul bag 4, herb bag 32, enchanting bag 64, mining bag 1024,
-- the skinner's satchel 33554432 (8: the leatherworking bag of older clients). The bag of the fifth slot
-- with no family is the reagent bag. An ordinary bag has no type (nil).
local FAMILY_TYPES = { { 1, "ammo" }, { 2, "ammo" }, { 4, "soul" }, { 8, "leather" }, { 33554432, "leather" },
                       { 32, "herb" }, { 64, "enchant" }, { 1024, "mining" } }
function Scan.BagType(family, fifthSlot)
  family = family or 0
  if family == 0 then return fifthSlot and "reagent" or nil end
  for _, f in ipairs(FAMILY_TYPES) do
    if ns.BitAnd(family, f[1]) ~= 0 then return f[2] end
  end
  return "other"
end

-- One record per filled slot (bagKind: the kind of its bag, as in empties; stackable: more than one of
-- the item fits a slot), plus the free slots by bag type.
-- Returns stacks, empties ({ kind, free, special, btype, name } in bag order), the free slots
-- ({ bag, slot, family, kind }), anyPending.
-- special: the bag takes only some things; btype: which (Scan.BagType).
function Scan.Read(bags)
  local stacks, empties, kinds, freeSlots, pending = {}, {}, {}, {}, false
  local needs = Scan.QuestNeeds()
  local reagentBag = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
  local order = 0
  for _, bag in ipairs(bags) do
    local n = NumSlots(bag)
    local free, family = C_Container.GetContainerNumFreeSlots(bag)
    family = family or 0
    local btype = Scan.BagType(family, reagentBag ~= nil and bag == reagentBag)
    local special = btype ~= nil
    local kind = special and ("family" .. family .. (bag == reagentBag and "r" or "")) or "normal"
    if not kinds[kind] then
      kinds[kind] = { kind = kind, free = 0, special = special, btype = btype,
                      name = special and C_Container.GetBagName and C_Container.GetBagName(bag) or nil }
      table.insert(empties, kinds[kind])
    end
    kinds[kind].free = kinds[kind].free + (free or 0)
    for slot = 1, n do
      order = order + 1
      local info = C_Container.GetContainerItemInfo(bag, slot)
      if info and info.itemID then
        local d = Scan.ItemDetails(info.itemID, info.hyperlink)
        if d.pending then pending = true end
        local quest, start = false, false
        if C_Container.GetContainerItemQuestInfo then
          local qi = C_Container.GetContainerItemQuestInfo(bag, slot)
          quest = qi and (qi.isQuestItem or (qi.questID ~= nil)) or false
          start = qi and qi.questID ~= nil and not qi.isActive or false   -- it starts a quest not taken yet
        end
        -- Is this very slot's item saved in an equipment set? Asked per slot: C_EquipmentSet.GetItemLocations
        -- crashes WoW Forever for some sets and is never called.
        local set = C_Container.GetContainerItemEquipmentSetInfo
                    and C_Container.GetContainerItemEquipmentSetInfo(bag, slot) or false
        table.insert(stacks, {
          key = bag .. ":" .. slot, bag = bag, slot = slot, order = order,
          itemID = info.itemID, count = info.stackCount or 1, icon = info.iconFileID, link = info.hyperlink,
          q = info.quality or d.q or 1, locked = info.isLocked, noValue = info.hasNoValue,
          name = d.name or ("#" .. info.itemID), ilvl = d.ilvl, sell = d.sell or 0, cls = d.cls, sub = d.sub,
          bind = d.bind, bound = info.isBound, quest = quest, start = start, needed = needs.ids[info.itemID] or (d.name ~= nil and needs.names[d.name]) or nil, slotless = d.slotless, special = special, btype = btype, family = family,
          bagKind = kind, set = set, loot = info.hasLoot or false,
          typeName = d.typeName, subName = d.subName, stackable = (d.maxStack or 1) > 1,
        })
      else
        table.insert(freeSlots, { bag = bag, slot = slot, family = family, kind = kind })
      end
    end
  end
  return stacks, empties, freeSlots, pending
end

-- What one slot holds now (for the mover), in the same shape as Read's records.
function Scan.Slot(bag, slot)
  local info = C_Container.GetContainerItemInfo(bag, slot)
  if not info or not info.itemID then return nil end
  local d = Scan.ItemDetails(info.itemID, info.hyperlink)
  local quest = false
  if C_Container.GetContainerItemQuestInfo then
    local qi = C_Container.GetContainerItemQuestInfo(bag, slot)
    quest = qi and (qi.isQuestItem or (qi.questID ~= nil)) or false
  end
  return { bag = bag, slot = slot, itemID = info.itemID, count = info.stackCount, locked = info.isLocked,
           noValue = info.hasNoValue, sell = d.sell or 0, quest = quest or d.bind == 4 or d.cls == 12 }
end
