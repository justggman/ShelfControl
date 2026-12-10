-- Equipment sets of the game's own set manager: which set an item in a bag slot is saved in.
-- An item saved in several sets goes with the first of them by name, so each set is one heap in «Sets».
local _, ns = ...
local Sets = {}
ns.EquipSets = Sets

-- The first name of a list "A, B, C" as the game gives it (nil for an empty list).
function Sets.FirstName(list)
  if type(list) ~= "string" then return nil end
  local first
  for name in list:gmatch("[^,]+") do
    name = name:match("^%s*(.-)%s*$")
    if name ~= "" and (first == nil or name < first) then first = name end
  end
  return first
end

-- The sets' items by item id, for a client that names no set per slot. Built once, dropped when the
-- sets change. C_EquipmentSet.GetItemLocations crashes WoW Forever for some sets and is never called.
local byItem
local function ByItem()
  if byItem then return byItem end
  byItem = {}
  local api = C_EquipmentSet
  local ids = api and api.GetEquipmentSetIDs and api.GetEquipmentSetIDs()
  for _, setID in ipairs(ids or {}) do
    local name = api.GetEquipmentSetInfo(setID)
    local items = name and api.GetItemIDs and api.GetItemIDs(setID)
    for _, itemID in pairs(items or {}) do
      if type(itemID) == "number" and itemID > 0 and (byItem[itemID] == nil or name < byItem[itemID]) then
        byItem[itemID] = name
      end
    end
  end
  return byItem
end
ns.On("EQUIPMENT_SETS_CHANGED", function() byItem = nil end)

-- Is the item in this slot saved in a set: false, or the set it goes with (true when no name is known).
function Sets.Of(bag, slot, itemID)
  local info = C_Container.GetContainerItemEquipmentSetInfo
  if not info then return false end
  local inSet, names = info(bag, slot)
  if not inSet then return false end
  return Sets.FirstName(names) or ByItem()[itemID] or true
end
