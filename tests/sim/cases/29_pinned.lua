-- «Pinned» as a group (0.19.0): folded by a click on its name, above or below the groups, its own words,
-- hidden while empty when the player chooses so, and every setting of it on its page in «Группы».
local K = SC_KIT
local ns = K.NS()
local G = ns.Groups

local function Pin(bag, group)
  local _, b, s, id = K.ItemOf(bag, group)
  C_Container.PickupContainerItem(b, s)
  bag.pinsFrame:GetScript("OnReceiveDrag")(bag.pinsFrame)
  K.Run()
  return b, s, id
end

local function PinnedCells(bag)
  local n = 0
  for _, h in pairs(K.Holders(bag)) do
    if h.cell.pinned then n = n + 1 end
  end
  return n
end

test("a click on the name of «Pinned» folds it to its name and the number of its items, another unfolds it", function()
  local bag = K.Reset()
  Pin(bag, "potions")
  local n = PinnedCells(bag)
  assertTrue(n >= 2)                          -- the hearthstone a new player has there, and the potions
  bag.pinFold:Click()
  K.Run()
  assertTrue(ns.Folded("bag")[G.PINNED] == true)
  assertEquals(0, PinnedCells(bag))
  assertEquals("(" .. n .. ")", bag.pinCount:GetText())
  assertTrue(bag.pinArrow:IsShown())
  bag.pinsFrame:Click()                       -- folded, the whole row unfolds it
  K.Run()
  assertNil(ns.Folded("bag")[G.PINNED])
  assertEquals(n, PinnedCells(bag))
  assertFalse(bag.pinArrow:IsShown())
end)

test("«Pinned» below the groups stands under the last of them", function()
  local bag = K.Reset()
  Pin(bag, "potions")
  local top = bag.pinsFrame:GetTop()
  ns.Setup.Catalog.Get("pinsAt"):Set("bottom")
  K.Run()
  assertTrue(bag.pinsFrame:GetTop() < top)
  local h = K.ItemOf(bag, "herbs")
  assertTrue(bag.pinsFrame:GetTop() <= h:GetBottom())
end)

for _, view in ipairs({ "shelves", "headers" }) do
  test(view .. ": Personal is first with Pinned above, below or hidden", function()
    local bag = K.Reset()
    ns.SetOpt("view", view)
    ns.SetGroupAlways("tools", true)
    ns.SetOpt("pinsAt", "top")
    K.Run()
    assertEquals("personal", bag.lay.sections[1].id)
    assertTrue(bag.pinsFrame:IsShown())
    assertTrue(bag.pinsFrame:GetBottom() >= bag.scroll:GetTop())

    ns.SetOpt("pinsAt", "bottom")
    K.Run()
    assertEquals("personal", bag.lay.sections[1].id)
    assertTrue(bag.pinsFrame:IsShown())
    assertTrue(bag.pinsFrame:GetTop() <= bag.scroll:GetBottom())

    ns.SetOpt("pins", false)
    K.Run()
    assertEquals("personal", bag.lay.sections[1].id)
    assertFalse(bag.pinsFrame:IsShown())
  end)
end

test("a word of «Pinned» brings the items with it in the name into the strip", function()
  local bag = K.Reset()
  local _, _, _, id = K.ItemOf(bag, "herbs")
  local name = ns.ItemName(id)
  local n = PinnedCells(bag)
  ns.SetGroupWords(G.PINNED, name)
  K.Run()
  assertTrue(PinnedCells(bag) > n)
  ns.SetGroupWords(G.PINNED, "")
  K.Run()
  assertEquals(n, PinnedCells(bag))
end)

test("an empty «Pinned» hidden while empty is not drawn; an item pinned brings it back", function()
  local bag = K.Reset()
  local pins = ns.Store.Pins(ns.cdb, "bag")
  for i = #pins, 1, -1 do ns.Store.Unpin(pins, pins[i]) end   -- the hearthstone a new player has there
  ns.RelayoutAll()
  K.Run()
  assertEquals(0, PinnedCells(bag))
  assertTrue(bag.pinsFrame:IsShown())
  ns.SetGroupAlways(G.PINNED, false)
  K.Run()
  assertFalse(bag.pinsFrame:IsShown())
  Pin(bag, "potions")
  assertTrue(bag.pinsFrame:IsShown())
end)

test("the settings of «Pinned» are on its page in «Группы», not on «Окно»", function()
  K.Reset()
  for _, id in ipairs({ "pins", "pinsAt" }) do
    local s = ns.Setup.Catalog.Get(id)
    assertEquals("groups", s.tab)
    assertEquals(G.PINNED, s.group)
  end
  ns.Setup.Open("window")
  assertNil(ns.Setup.window.page:RowOf("pins"))
  local row = ns.Setup.ShowSetting(ns.Setup.Catalog.Get("pinsAt"))
  assertNotNil(row)
  ns.Setup.Close()
end)

local function AddPin(bag)
  for _, c in ipairs(bag.cells) do
    if c:IsShown() and c.data and c.data.kind == "addpin" then return c end
  end
end

test("with an item pinned by hand on the cursor the «+» of «Pinned» is «×» and a drop on it unpins the item", function()
  local bag = K.Reset()
  local b, s, id = Pin(bag, "potions")
  assertEquals("+", AddPin(bag).plus:GetText())
  C_Container.PickupContainerItem(b, s)
  A_Admin.FireEvent("CURSOR_CHANGED")
  local add = AddPin(bag)
  assertEquals("×", add.plus:GetText())
  add:GetScript("OnReceiveDrag")(add)
  K.Run()
  assertNil(GetCursorInfo())
  assertNil(ns.Store.IndexOf(ns.Store.Pins(ns.cdb, "bag"), id))
  assertEquals("potions", K.Holders(bag)[b .. ":" .. s].cell.group)
  assertEquals("+", AddPin(bag).plus:GetText())
end)

test("with an item not pinned on the cursor the «+» stays «+» and pins it", function()
  local bag = K.Reset()
  local _, b, s, id = K.ItemOf(bag, "herbs")
  C_Container.PickupContainerItem(b, s)
  A_Admin.FireEvent("CURSOR_CHANGED")
  local add = AddPin(bag)
  assertEquals("+", add.plus:GetText())
  add:GetScript("OnReceiveDrag")(add)
  K.Run()
  assertNotNil(ns.Store.IndexOf(ns.Store.Pins(ns.cdb, "bag"), id))
end)
