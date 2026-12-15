-- A right click on a cell that stands for several stacks, at a vendor: all its stacks are sold
-- (Features\WholeCell.lua). Not tried in the game: the stand's vendor takes a stack at once and pays its
-- price, the game's answers a moment later.
local K = SC_KIT
local ns = K.NS()
local MERCHANT = Enum.PlayerInteractionType.Merchant

-- An item of the player's bags that a vendor buys (priced) or does not.
local function AnItem(priced)
  for _, at in ipairs(K.FilledSlots()) do
    local id = SC_SIM.content[at[1]][at[2]].id
    local sell = SC_SIM_BAGDATA.items[id].sell or 0
    if (sell > 0) == priced then return id, sell end
  end
end

-- The bags hold nothing but these stacks of one item; the slots they are in.
local function Stock(id, counts)
  for _, at in ipairs(K.FilledSlots()) do SC_SIM.content[at[1]][at[2]] = nil end
  local slots, i = {}, 0
  for bag = 0, 4 do
    for slot = 1, SC_SIM.sizes[bag] or 0 do
      i = i + 1
      if counts[i] then
        SC_SIM.content[bag][slot] = { id = id, count = counts[i] }
        slots[i] = { bag, slot }
      end
    end
  end
  assertEquals(#counts, #slots)
  A_Admin.FireEvent("BAG_UPDATE_DELAYED")
  K.Run(3 * 0.05)
  return slots
end

local function Left()
  return #K.FilledSlots()
end

-- The cell of the item in the bag window.
local function CellOf(bag, id)
  for _, h in pairs(K.Holders(bag)) do
    if h.cell.itemID == id then return h end
  end
end

local function Vendor(open)
  A_Admin.FireEvent(open and "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" or "PLAYER_INTERACTION_MANAGER_FRAME_HIDE", MERCHANT)
  K.Run(2 * 0.05)
end

local function Redraw()
  A_Admin.FireEvent("BAG_UPDATE_DELAYED")
  K.Run(3 * 0.05)
end

test("a cell of two stacks (20 + 5) is sold whole by one right click at a vendor", function()
  local bag = K.Reset()
  local id, price = AnItem(true)
  Vendor(true)
  Stock(id, { 20, 5 })
  local h = CellOf(bag, id)
  assertEquals(2, h.cell.stack.merged)
  assertEquals("25", h.button.Count:GetText())
  local money, said = GetMoney(), #SC_SIM.errors
  h.button:Click("RightButton")
  K.Run(1)
  assertEquals(2, #SC_SIM.sold)
  assertEquals(0, Left())
  assertEquals(money + 25 * price, GetMoney())
  assertEquals(0, #SC_SIM.used)
  assertEquals(said, #SC_SIM.errors)
end)

test("the vendor is closed in the middle: the sale stops, nothing is used, the red line says how many went", function()
  local bag = K.Reset()
  local id = AnItem(true)
  Vendor(true)
  Stock(id, { 20, 20, 20, 20 })
  local said = #SC_SIM.errors
  CellOf(bag, id).button:Click("RightButton")
  K.Run(0.1)                                   -- the game's own stack and one more
  local sold = #SC_SIM.sold
  Vendor(false)
  K.Run(2)
  assertTrue(sold >= 1 and sold < 4)
  assertEquals(sold, #SC_SIM.sold)
  assertEquals(4 - sold, Left())
  assertEquals(0, #SC_SIM.used)
  assertEquals(said + 1, #SC_SIM.errors)
end)

test("the vendor's window goes without a word from the game: no stack is used after it", function()
  local bag = K.Reset()
  local id = AnItem(true)
  Vendor(true)
  Stock(id, { 20, 20, 20, 20 })
  CellOf(bag, id).button:Click("RightButton")
  local sold = #SC_SIM.sold
  MerchantFrame:Hide()
  K.Run(2)
  MerchantFrame:Show()                         -- as it was, for Reset to close it the game's way
  assertEquals(1, sold)
  assertEquals(1, #SC_SIM.sold)
  assertEquals(3, Left())
  assertEquals(0, #SC_SIM.used)
end)

test("a right click with Shift, Ctrl or Alt held sells no stack of ours", function()
  for _, key in ipairs({ "SetShiftKeyDown", "SetControlKeyDown", "SetAltKeyDown" }) do
    local bag = K.Reset()
    local id = AnItem(true)
    Vendor(true)
    Stock(id, { 20, 5, 5 })
    A_Admin[key](true)
    CellOf(bag, id).button:Click("RightButton")
    local after = Left()
    K.Run(1)
    A_Admin[key](false)
    assertTrue(after >= 2)                     -- the click took one stack at most: the game's own
    assertEquals(after, Left())
  end
end)

test("a cell of one stack, and stacks shown apart, are sold one by a click as before", function()
  local bag = K.Reset()
  local id = AnItem(true)
  Vendor(true)
  Stock(id, { 20 })
  local said = #SC_SIM.errors
  CellOf(bag, id).button:Click("RightButton")
  K.Run(1)
  assertEquals(1, #SC_SIM.sold)
  assertEquals(said, #SC_SIM.errors)

  bag = K.Reset()
  ns.SetOpt("merge", false)
  Vendor(true)
  Stock(id, { 20, 5 })
  CellOf(bag, id).button:Click("RightButton")
  K.Run(1)
  assertEquals(1, #SC_SIM.sold)
  assertEquals(1, Left())
end)

test("more stacks than the vendor keeps for buyback: one click sells that many, the next the rest", function()
  local bag = K.Reset()
  local id = AnItem(true)
  local counts = {}
  for i = 1, BUYBACK_ITEMS_PER_PAGE + 2 do counts[i] = 5 end
  Vendor(true)
  Stock(id, counts)
  local said = #SC_SIM.errors
  CellOf(bag, id).button:Click("RightButton")
  K.Run(5)
  assertEquals(BUYBACK_ITEMS_PER_PAGE, #SC_SIM.sold)
  assertEquals(2, Left())
  assertEquals(said + 1, #SC_SIM.errors)
  Redraw()
  CellOf(bag, id).button:Click("RightButton")
  K.Run(1)
  assertEquals(0, Left())
  assertEquals(said + 1, #SC_SIM.errors)
  assertEquals(0, #SC_SIM.used)
end)

test("the server drops a sale: the stack stays, the work ends, and the next click sells the rest", function()
  local bag = K.Reset()
  local id = AnItem(true)
  Vendor(true)
  Stock(id, { 20, 5, 5 })
  local said = #SC_SIM.errors
  SC_SIM.deaf = true
  CellOf(bag, id).button:Click("RightButton")  -- even the game's own sale is dropped
  K.Run(5)
  assertEquals(0, #SC_SIM.sold)
  assertEquals(said, #SC_SIM.errors)           -- nothing of ours went: nothing to say
  SC_SIM.deaf = nil
  CellOf(bag, id).button:Click("RightButton")
  SC_SIM.deaf = true                           -- deaf after the game's own stack
  K.Run(5)
  assertEquals(1, #SC_SIM.sold)
  assertEquals(2, Left())
  assertEquals(said + 1, #SC_SIM.errors)
  SC_SIM.deaf = nil
  Redraw()
  CellOf(bag, id).button:Click("RightButton")
  K.Run(1)
  assertEquals(0, Left())
  assertEquals(0, #SC_SIM.used)
end)

test("an item the vendor does not buy: nothing is asked of him and nothing waits", function()
  local bag = K.Reset()
  local id = AnItem(false)
  assertNotNil(id)
  Vendor(true)
  Stock(id, { 3, 2 })
  local said = #SC_SIM.errors
  CellOf(bag, id).button:Click("RightButton")
  K.Run(5)
  assertEquals(2, Left())
  assertEquals(0, #SC_SIM.sold)
  assertEquals(0, #SC_SIM.used)
  assertEquals(said, #SC_SIM.errors)
end)

test("in a fight the click is the game's alone; away from a vendor one stack is used and no more", function()
  local bag = K.Reset()
  local id = AnItem(true)
  Vendor(true)
  Stock(id, { 20, 5, 5 })
  local h = CellOf(bag, id)
  A_Admin.SetInCombat(true)
  h.button:Click("RightButton")
  K.Run(1)
  A_Admin.SetInCombat(false)
  assertTrue(#SC_SIM.sold <= 1)
  assertTrue(Left() >= 2)

  bag = K.Reset()
  Stock(id, { 20, 20, 20 })
  CellOf(bag, id).button:Click("RightButton")
  K.Run(1)
  assertEquals(1, #SC_SIM.used)
  assertEquals(0, #SC_SIM.sold)
  assertEquals(3, Left())
end)
