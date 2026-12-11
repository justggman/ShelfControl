-- Things that lie one per slot (chests, lockboxes, recipes, empty bags) in one cell with their number
-- while their kind is ticked in «mergeSingles» (all are, by default): only exact copies (the whole link, bound or not), never
-- what is worn (Logic\Store.lua, S.MergeKey). The stand's items stack by 20; a case makes some lie one
-- per slot and gives that back at its end.
local K = SC_KIT
local ns = K.NS()
local MERCHANT = Enum.PlayerInteractionType.Merchant

-- An item of the stand: worn (weapon or armor) or not, priced at a vendor or not.
local function AnItem(worn, priced)
  local ids = {}
  for id in pairs(SC_SIM_BAGDATA.items) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local it = SC_SIM_BAGDATA.items[id]
    local isWorn = it.cls == 2 or it.cls == 4
    if isWorn == worn and ((it.sell or 0) > 0) == priced and not it.quest then return id end
  end
end

-- The bags hold nothing but these slots { { id, link?, bound? } }, each item one per slot.
local single = {}
local function Stock(slots)
  for _, at in ipairs(K.FilledSlots()) do SC_SIM.content[at[1]][at[2]] = nil end
  local i = 0
  for bag = 0, 4 do
    for slot = 1, SC_SIM.sizes[bag] or 0 do
      i = i + 1
      local s = slots[i]
      if s then
        SC_SIM_BAGDATA.items[s[1]].maxStack = 1
        single[s[1]] = true
        SC_SIM.content[bag][slot] = { id = s[1], count = 1, link = s[2], bound = s[3] }
      end
    end
  end
  A_Admin.FireEvent("BAG_UPDATE_DELAYED")
  K.Run(3 * 0.05)
end

local function Done()
  for id in pairs(single) do SC_SIM_BAGDATA.items[id].maxStack = nil end
  single = {}
  ns.SetOpt("mergeSingles", ns.DEFAULTS.mergeSingles)
end

-- The cells of an item in the bag window.
local function CellsOf(bag, id)
  local list = {}
  for _, h in pairs(K.Holders(bag)) do
    if h.cell.itemID == id then list[#list + 1] = h end
  end
  return list
end

local function LinkOf(id, suffix)
  return "|cffffffff|Hitem:" .. id .. "::::::" .. suffix .. "::44:::::|h[x]|h|r"
end

test("three copies of an item are one cell «3»; with its kind not ticked each is on its own", function()
  local bag = K.Reset()
  local id = AnItem(false, true)
  Stock({ { id }, { id }, { id } })
  local cells = CellsOf(bag, id)
  assertEquals(1, #cells)
  assertEquals(3, cells[1].cell.stack.merged)
  assertEquals("3", cells[1].button.Count:GetText())
  ns.SetOpt("mergeSingles", {})
  K.Run(3 * 0.05)
  assertEquals(3, #CellsOf(bag, id))
  Done()
end)

test("the settings list every kind of single items, in the order of the rule", function()
  local choices = ns.Setup.Catalog.Get("mergeSingles").choices
  assertEquals(#ns.Store.SINGLE_KINDS, #choices)
  for i, kind in ipairs(ns.Store.SINGLE_KINDS) do assertEquals(kind, choices[i].value) end
  assertEquals(#ns.Store.SINGLE_KINDS, #ns.DEFAULTS.mergeSingles)
end)

test("copies that differ (a suffix, bound or not) are cells of their own", function()
  local bag = K.Reset()
  local id = AnItem(false, true)
  Stock({ { id, LinkOf(id, "") }, { id, LinkOf(id, "") }, { id, LinkOf(id, "1") }, { id, LinkOf(id, ""), true } })
  local cells = CellsOf(bag, id)
  assertEquals(3, #cells)
  local merged = 0
  for _, h in ipairs(cells) do merged = merged + (h.cell.stack.merged or 1) end
  assertEquals(4, merged)
  Done()
end)

test("weapons and armor are never merged, even exact copies", function()
  local bag = K.Reset()
  local id = AnItem(true, true)
  assertNotNil(id)
  Stock({ { id }, { id } })
  assertEquals(2, #CellsOf(bag, id))
  Done()
end)

test("a right click at a vendor on a cell of two chests sells both", function()
  local bag = K.Reset()
  local id = AnItem(false, true)
  Stock({ { id }, { id } })
  A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", MERCHANT)
  K.Run(2 * 0.05)
  local h = CellsOf(bag, id)[1]
  assertEquals(2, h.cell.stack.merged)
  h.button:Click("RightButton")
  K.Run(1)
  assertEquals(2, #SC_SIM.sold)
  assertEquals(0, #K.FilledSlots())
  A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", MERCHANT)
  Done()
end)
