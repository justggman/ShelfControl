-- The stand of the simulator cases inside wow-ui-sim: the player's bags (the simulator has no item data).
-- Everything else is the simulator's own copy of the game's UI. There is no EllesmereUI here: the add-on
-- runs without it, and the cases about what the theme made for it takes from it put that add-on's two
-- globals in place themselves (SC_SIM.EllesmereUI).
-- SC_SIM is what the cases and scenes steer and read: new = { ["bag:slot"] = true } the slots the game
-- calls new, removed = the ones the add-on or the game's button told the game to forget, chat and
-- errors = what was written to the chat frame and to the red line at the top, used = the slots whose
-- item was used (away from a vendor), sold = the slots whose stack a vendor took, deaf = the server drops
-- every sale.
-- families = { [bag] = the bag family the game reports for it }: the fifth bag is the player's herb bag.
SC_SIM = { new = {}, removed = {}, chat = {}, errors = {}, used = {}, sold = {}, families = {} }

-- on: the player has EllesmereUI - its font function (SC_SIM.EUI_FONT, not the game's number font), and
-- the currencies he ticked in its bag for this character ({ [currency id] = place }), which is all the
-- add-on reads of it. Off: he has not.
SC_SIM.EUI_FONT = "Fonts\\FRIZQT__.TTF"
function SC_SIM.EllesmereUI(on)
  if not on then
    EllesmereUI, EllesmereUIDB = nil, nil
    return
  end
  EllesmereUI = { GetFontPath = function() return SC_SIM.EUI_FONT end }
  EllesmereUIDB = { chars = { [UnitGUID("player")] = { bagCurrency = { [1792] = 1, [3402] = 2 } } } }
end

-- Templates the simulator has and the game (WoW Forever) has not. A frame made from one of them fails here
-- as it fails in the game («Couldn't find inherited node»), so a case catches it before a player does.
-- Found in the game: ItemButtonTemplate (2026-12-10, the cells of another character's bags were empty).
SC_SIM.GAME_LACKS = { ItemButtonTemplate = true }
do
  local create = CreateFrame
  CreateFrame = function(kind, name, parent, template, ...)
    if type(template) == "string" then
      for t in template:gmatch("[^,%s]+") do
        if SC_SIM.GAME_LACKS[t] then error("CreateFrame(): Couldn't find inherited node '" .. t .. "'", 2) end
      end
    end
    return create(kind, name, parent, template, ...)
  end
end

if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
  hooksecurefunc(DEFAULT_CHAT_FRAME, "AddMessage", function(_, text) SC_SIM.chat[#SC_SIM.chat + 1] = tostring(text) end)
end
if UIErrorsFrame and UIErrorsFrame.AddMessage then
  hooksecurefunc(UIErrorsFrame, "AddMessage", function(_, text) SC_SIM.errors[#SC_SIM.errors + 1] = tostring(text) end)
end

local DATA = SC_SIM_BAGDATA
local ICONS = "Interface\\Icons\\"
local KEYRING = Enum.BagIndex.Keyring
local BANK1 = Enum.BagIndex.CharacterBankTab_1

local sizes, content = {}, {}
for _, b in ipairs(DATA.bags) do sizes[b.bag] = b.size; content[b.bag] = {} end
if KEYRING then sizes[KEYRING] = 12; content[KEYRING] = {} end
if BANK1 then sizes[BANK1] = 28; content[BANK1] = {} end
SC_SIM.sizes, SC_SIM.content = sizes, content

DATA.items[7146] = { name = "The Scarlet Key", q = 2, ilvl = 40, cls = 13, sub = 0, sell = 0, icon = "inv_misc_key_01", subName = "Key", clsName = "Key" }
DATA.items[5396] = { name = "Key to Searing Gorge", q = 1, ilvl = 43, cls = 13, sub = 0, sell = 0, icon = "inv_misc_key_03", subName = "Key", clsName = "Key" }
DATA.items[11000] = { name = "Shadowforge Key", q = 1, ilvl = 52, cls = 13, sub = 0, sell = 0, icon = "inv_misc_key_08", subName = "Key", clsName = "Key" }

local cursor              -- the item picked up from a slot: { bag, slot, id, count = a part of the stack or nil }
local money

-- Everything as it is at the start: the bags as the player had them, three keys on a keyring of twelve,
-- the first bags' items once more in the bank, nothing on the cursor, no vendor.
function SC_SIM.Restore()
  for _, slots in pairs(content) do
    for slot in pairs(slots) do slots[slot] = nil end
  end
  for _, s in ipairs(DATA.slots) do content[s.bag][s.slot] = { id = s.id, count = s.count } end
  if KEYRING then
    for slot, id in ipairs({ 7146, 5396, 11000 }) do content[KEYRING][slot] = { id = id, count = 1 } end
  end
  if BANK1 then
    local n = 0
    for _, s in ipairs(DATA.slots) do
      if n < 19 and s.bag >= 1 then n = n + 1; content[BANK1][n] = { id = s.id, count = s.count } end
    end
  end
  for _, list in ipairs({ SC_SIM.new, SC_SIM.removed, SC_SIM.used, SC_SIM.sold }) do
    for k in pairs(list) do list[k] = nil end
  end
  for bag in pairs(SC_SIM.families) do SC_SIM.families[bag] = nil end
  SC_SIM.families[Enum.BagIndex.ReagentBag] = 32
  cursor, money, SC_SIM.deaf = nil, 1234567, nil
end
SC_SIM.Restore()

local function Link(id)
  local it = DATA.items[id]
  return "|cffffffff|Hitem:" .. id .. "::::::::44:::::|h[" .. (it and it.name or id) .. "]|h|r"
end
local function IdOf(v)
  if type(v) == "number" then return v end
  return tonumber((tostring(v or ""):match("item:(%d+)")))
end

C_Container.GetContainerNumSlots = function(bag) return sizes[bag] or 0 end
C_Container.GetContainerNumFreeSlots = function(bag)
  local n = 0
  for slot = 1, sizes[bag] or 0 do if not content[bag][slot] then n = n + 1 end end
  return n, SC_SIM.families[bag] or 0
end
C_Container.GetContainerItemInfo = function(bag, slot)
  local s = content[bag] and content[bag][slot]
  if not s then return nil end
  local it = DATA.items[s.id]
  return { iconFileID = ICONS .. it.icon, stackCount = s.count,
           isLocked = s.locked or (cursor ~= nil and cursor.bag == bag and cursor.slot == slot), quality = it.q, isReadable = false,
           hasLoot = false, hyperlink = s.link or Link(s.id), isFiltered = false, hasNoValue = (it.sell or 0) == 0, itemID = s.id,
           isBound = s.bound or false }
end
C_Container.GetContainerItemLink = function(bag, slot)
  local s = content[bag] and content[bag][slot]
  return s and Link(s.id) or nil
end
C_Container.GetContainerItemQuestInfo = function(bag, slot)
  local s = content[bag] and content[bag][slot]
  local it = s and DATA.items[s.id]
  -- questStart, questActive: set by a case (the bag data has no quest that an item starts)
  return { isQuestItem = it and it.quest or false, questID = it and it.questStart or nil,
           isActive = it and it.questActive or false }
end
-- set: the names of the equipment sets an item is saved in, set by a case (the bag data has no sets)
C_Container.GetContainerItemEquipmentSetInfo = function(bag, slot)
  local s = content[bag] and content[bag][slot]
  local it = s and DATA.items[s.id]
  return it and it.set ~= nil or false, it and it.set or ""
end
C_Container.GetContainerItemCooldown = function() return 0, 0, 0 end

-- The quest log: SC_SIM.quests = { { id = quest id, objectives = { { type, text } } } }, empty at first.
SC_SIM.quests = {}
C_QuestLog = C_QuestLog or {}
C_QuestLog.GetNumQuestLogEntries = function() return #SC_SIM.quests, #SC_SIM.quests end
C_QuestLog.GetInfo = function(i)
  local q = SC_SIM.quests[i]
  return q and { questID = q.id, isHeader = false } or nil
end
C_QuestLog.GetQuestObjectives = function(id)
  for _, q in ipairs(SC_SIM.quests) do
    if q.id == id then return q.objectives end
  end
  return {}
end
local BAG_NAMES = { [0] = "Backpack", [32] = "Herb Pouch", [64] = "Enchanted Mageweave Pouch", [4] = "Soul Pouch" }
C_Container.GetBagName = function(bag)
  if bag == 0 then return BAG_NAMES[0] end
  return BAG_NAMES[SC_SIM.families[bag] or 0] or ("Bag " .. bag)
end
C_Container.IsBattlePayItem = function() return false end

-- The slot an item is worn in, as the game names it: weapons and armor have one unless the stand's item
-- says it has none (slotless), nothing else has.
local function EquipLoc(it)
  if (it.cls == 2 or it.cls == 4) and not it.slotless then return "INVTYPE_WEAPON" end
  return "INVTYPE_NON_EQUIP_IGNORE"
end
C_Item.GetItemInfo = function(v)
  local id = IdOf(v)
  local it = id and DATA.items[id]
  if not it then return nil end
  return it.name, Link(id), it.q, it.ilvl, 1, it.clsName, it.subName, it.maxStack or 20, EquipLoc(it), ICONS .. it.icon, it.sell, it.cls, it.sub, it.bind,
    0, nil, it.reagent or false
end
C_Item.GetItemInfoInstant = function(v)
  local id = IdOf(v)
  local it = id and DATA.items[id]
  if not it then return nil end
  return id, it.clsName, it.subName, EquipLoc(it), ICONS .. it.icon, it.cls, it.sub
end
-- family, reagent: set by a case (the bag data has neither)
C_Item.GetItemFamily = function(v)
  local it = DATA.items[IdOf(v)]
  return it and it.family or 0
end

-- new items: what the stand says is new
C_NewItems.IsNewItem = function(bag, slot) return SC_SIM.new[bag .. ":" .. slot] == true end
C_NewItems.RemoveNewItem = function(bag, slot)
  if SC_SIM.new[bag .. ":" .. slot] then SC_SIM.removed[#SC_SIM.removed + 1] = bag .. ":" .. slot end
  SC_SIM.new[bag .. ":" .. slot] = nil
end

GetMoney = function() return money end

-- The cursor and the use of an item, as far as the add-on goes. An item picked up from a slot is held
-- (its slot is locked) until it is put into a slot or let go. Put into a slot: back into its own - nothing
-- changes; onto a stack of the same item - the two become one; else the two swap. A part of a stack
-- (SplitContainerItem, the game's Shift-click) goes into an empty slot or onto a stack of the same item;
-- onto another item the game refuses and the part stays on the cursor. Using an item at a vendor sells
-- the stack.
GetCursorInfo = function()
  if cursor then return "item", cursor.id, Link(cursor.id) end
end
CursorHasItem = function() return cursor ~= nil end
ClearCursor = function() cursor = nil end
C_Container.SplitContainerItem = function(bag, slot, n)
  local there = content[bag] and content[bag][slot]
  if cursor or not there or n < 1 or n >= there.count then return end
  cursor = { bag = bag, slot = slot, id = there.id, count = n }
end
C_Container.PickupContainerItem = function(bag, slot)
  if not content[bag] then return end
  local there = content[bag][slot]
  if not cursor then
    if there then cursor = { bag = bag, slot = slot, id = there.id } end
    return
  end
  local from = content[cursor.bag][cursor.slot]
  if cursor.bag == bag and cursor.slot == slot then cursor = nil; return end
  if there and there.refuse then return end
  if cursor.count then
    if there and there.id ~= cursor.id then return end
    if there then there.count = there.count + cursor.count
    else content[bag][slot] = { id = cursor.id, count = cursor.count } end
    from.count = from.count - cursor.count
  elseif there and there.id == from.id then
    there.count = there.count + from.count
    content[cursor.bag][cursor.slot] = nil
  else
    content[cursor.bag][cursor.slot], content[bag][slot] = there, from
  end
  cursor = nil
end
C_Container.UseContainerItem = function(bag, slot)
  local s = content[bag] and content[bag][slot]
  if not s then return end
  if MerchantFrame and MerchantFrame:IsShown() then
    -- at a vendor: the stack is sold for its price; an item without one, a locked one, and any item
    -- while the server is deaf (SC_SIM.deaf: it drops the request, as it does when too many come) stay
    local price = DATA.items[s.id].sell or 0
    local locked = cursor ~= nil and cursor.bag == bag and cursor.slot == slot
    if price == 0 or locked or SC_SIM.deaf then return end
    content[bag][slot] = nil
    money = money + price * s.count
    SC_SIM.sold[#SC_SIM.sold + 1] = bag .. ":" .. slot
    return
  end
  SC_SIM.used[#SC_SIM.used + 1] = bag .. ":" .. slot
end

-- currencies: honor and tokens under one heading, as the game's currency window lists them
local CURRENCY = {
  [1792] = { name = "Honor", quantity = 6722, iconFileID = ICONS .. "achievement_legionpvptier4" },
  [3402] = { name = "Forever Token", quantity = 140, iconFileID = ICONS .. "inv_misc_coin_17" },
}
local CURRENCY_LIST = { { name = "Player vs. Player", isHeader = true }, 1792, 3402 }
C_CurrencyInfo.GetCurrencyInfo = function(id) return CURRENCY[id] end
C_CurrencyInfo.GetBackpackCurrencyInfo = function() return nil end
C_CurrencyInfo.GetCurrencyListSize = function() return #CURRENCY_LIST end
C_CurrencyInfo.GetCurrencyListInfo = function(i)
  local e = CURRENCY_LIST[i]
  if type(e) == "table" then return e end
  return CURRENCY[e]
end
C_CurrencyInfo.GetCurrencyListLink = function(i)
  local e = CURRENCY_LIST[i]
  return type(e) == "number" and ("|cffffffff|Hcurrency:" .. e .. "|h[" .. CURRENCY[e].name .. "]|h|r") or nil
end
C_CurrencyInfo.GetCurrencyIDFromLink = function(link) return tonumber((tostring(link or ""):match("currency:(%d+)"))) end

-- game functions the simulator lacks (the game has them): the answers of an ordinary item
local function Missing(tbl, name, value)
  if type(_G[tbl]) ~= "table" then _G[tbl] = {} end
  if _G[tbl][name] == nil then _G[tbl][name] = function() return value end end
end
for _, n in ipairs({ "IsCorruptedItem", "IsCosmeticItem", "IsCurioItem", "IsRelicItem", "IsDecorItem",
                     "IsAnimaItemByID", "GetItemInventoryTypeByID" }) do Missing("C_Item", n, false) end
Missing("C_AzeriteEmpoweredItem", "IsAzeriteEmpoweredItemByID", false)
Missing("C_Soulbinds", "IsItemConduitByItemInfo", false)
Missing("C_ItemSocketInfo", "IsArtifactRelicItem", false)
Missing("C_TradeSkillUI", "GetItemReagentQualityInfo", nil)
Missing("C_TradeSkillUI", "GetItemCraftedQualityInfo", nil)
