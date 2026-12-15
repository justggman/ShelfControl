-- Consumables that go to the group of their use (ns.CONSUMABLE_ORDER) keep their own item type: the
-- question «this one or everything like it» names that type, and «everything» moves that type alone.
local K = SC_KIT
local ns = K.NS()
local G = ns.Groups

local RUM, STONE = 21151, 7964            -- «Food and drink» and «Other» to the game; «Elixirs» by use
local function GroupOf(bag, id)
  for _, h in pairs(K.Holders(bag)) do
    if h.cell.itemID == id and not h.cell.pinned then return h.cell.group end
  end
end

test("an item placed by its use: the question names its own type, not the type of the group", function()
  local bag = K.Reset()
  assertEquals("elixirs", GroupOf(bag, RUM))
  assertEquals("elixirs", GroupOf(bag, STONE))
  local d = bag:MoveOf(RUM, "potions")
  assertEquals("type", d.kind)
  assertEquals("0:5", d.id)
  d = bag:MoveOf(STONE, "potions")
  assertEquals("0:8", d.id)
end)

test("the player's own rule for elixirs does not take the rum that only stands with them", function()
  local bag = K.Reset()
  assertTrue(ns.SetTypeGroup("0:2", "food"))
  assertEquals("elixirs", GroupOf(bag, RUM))
  assertEquals("elixirs", GroupOf(bag, STONE))
  assertTrue(ns.SetTypeGroup("0:2", nil))
  assertNil(ShelfControlDB.settings.groupTypes)
end)

test("«everything like it» moves the rum's own type, also back to its type's group, and is taken back", function()
  local bag = K.Reset()
  ns.MoveAll(bag:MoveOf(RUM, "potions"))
  assertEquals("potions", ShelfControlDB.settings.groupTypes["0:5"])
  assertEquals("potions", GroupOf(bag, RUM))
  assertEquals("elixirs", GroupOf(bag, STONE))
  ns.MoveAll(bag:MoveOf(RUM, "food"))
  assertEquals("food", ShelfControlDB.settings.groupTypes["0:5"])
  assertEquals("food", GroupOf(bag, RUM))
  -- the choice is listed among the changes of «Food» and taken back from there
  local edits = {}
  for _, e in ipairs(ns.Setup.GroupEdits.OfGroup("food")) do
    if e.id == "type.0:5" then edits[#edits + 1] = e end
  end
  assertEquals(1, #edits)
  assertEquals(ns.L.SET_EDIT_BY_USE, edits[1].old)        -- taken back, it goes by use again
  ns.Setup.GroupEdits.Revert(edits)
  assertNil(ShelfControlDB.settings.groupTypes)
  assertEquals("elixirs", GroupOf(bag, RUM))
end)

test("a type that is not a consumable keeps its group's name as what was before", function()
  K.Reset()
  assertTrue(ns.SetTypeGroup("7:5", "food"))
  local old
  for _, e in ipairs(ns.Setup.GroupEdits.OfGroup("food")) do
    if e.id == "type.7:5" then old = e.old end
  end
  assertEquals(G.GroupName("cloth"), old)
  assertTrue(ns.SetTypeGroup("7:5", nil))
  assertNil(ShelfControlDB.settings.groupTypes)
end)

test("this one alone: the rum's own move, taken back by moving it home", function()
  local bag = K.Reset()
  ns.MoveOne(bag:MoveOf(RUM, "food"))
  assertEquals("food", ns.db.rules[RUM])
  assertEquals("food", GroupOf(bag, RUM))
  assertNil(bag:MoveOf(RUM, "elixirs"))
  assertNil(ns.db.rules[RUM])
  assertEquals("elixirs", GroupOf(bag, RUM))
end)
