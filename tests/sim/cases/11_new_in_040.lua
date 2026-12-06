-- What 0.4.0 added: the sell buttons that may always be seen, a filter for a built-in group, a section
-- whose groups each start a new row, the gap between groups, a new group made in a section of the
-- player's choice, the cost of the last opening.
local K = SC_KIT
local ns = K.NS()
local G, T = ns.Groups, ns.L

test("«Show the button: always» - the sell buttons are there without a vendor, and a click only says where selling works", function()
  local bag = K.Reset()
  assertFalse(bag.sellRound:IsShown())
  ns.SetOpt("sellShow", "always")
  assertTrue(bag.sellRound:IsShown())
  local inHeader = K.Header(bag, "sell").sellButton
  assertTrue(inHeader ~= nil and inHeader:IsVisible())
  local said = #SC_SIM.errors
  bag.sellRound:Click()
  assertEquals(said + 1, #SC_SIM.errors)
  assertEquals(T.ST_SELL_NO_VENDOR, SC_SIM.errors[#SC_SIM.errors])
  assertEquals(0, #SC_SIM.sold)
  -- the switch of the button still takes both away
  ns.SetOpt("sellButton", false)
  assertFalse(bag.sellRound:IsShown())
  assertFalse(inHeader:IsVisible())
  ns.SetOpt("sellButton", true)
  ns.SetOpt("sellShow", "vendor")
  assertFalse(bag.sellRound:IsShown())
end)

test("an item type and a word given to a built-in group: the group takes them too; taken off, nothing of it is kept", function()
  local bag = K.Reset()
  local _, b, s, cloth = K.ItemOf(bag, "cloth")
  assertNotNil(cloth)
  local _, _, _, _, _, _, _, _, _, _, _, cls, sub = C_Item.GetItemInfo(cloth)
  assertTrue(ns.SetTypeGroup(G.TypeKey(cls, sub), "food"))
  assertEquals("food", K.Holders(bag)[b .. ":" .. s].cell.group)
  assertEquals("food", ShelfControlDB.settings.groupTypes[G.TypeKey(cls, sub)])
  -- by a word of the name, on another group
  local _, pb, ps, potion = K.ItemOf(bag, "potions")
  assertTrue(ns.SetGroupWords("tools", ns.Lower((C_Item.GetItemInfo(potion)))))
  assertEquals("tools", K.Holders(bag)[pb .. ":" .. ps].cell.group)
  assertTrue(ns.SetGroupWords("tools", ""))
  assertEquals("potions", K.Holders(bag)[pb .. ":" .. ps].cell.group)
  assertTrue(ns.SetTypeGroup(G.TypeKey(cls, sub), nil))
  assertEquals("cloth", K.Holders(bag)[b .. ":" .. s].cell.group)
  assertNil(ShelfControlDB.settings.groupFilters)
  assertNil(ShelfControlDB.settings.groupTypes)
end)

test("«every group on a new row» for one section: its groups stand one under another", function()
  local bag = K.Reset()
  local function Labels()
    local list = {}
    for _, id in ipairs(ns.SectionGroups("consumables")) do
      local label = K.Label(bag, id)
      if label then list[#list + 1] = label end
    end
    return list
  end
  local before = Labels()
  assertTrue(#before > 1)
  local sideBySide = false
  for i = 2, #before do
    if before[i]:GetLeft() > before[1]:GetLeft() + 1 then sideBySide = true end
  end
  assertTrue(sideBySide)
  assertTrue(ns.SetSectionRows("consumables", true))
  local now = Labels()
  assertEquals(#before, #now)
  for i = 2, #now do
    assertAlmostEquals(now[1]:GetLeft(), now[i]:GetLeft(), 0.5)
    assertTrue(now[i]:GetTop() < now[i - 1]:GetTop() - 1)
  end
  assertTrue(ns.SetSectionRows("consumables", false))
  assertNil(ShelfControlDB.settings.sectionRows)
end)

test("the gap between groups is a setting: the groups of a row stand that far apart", function()
  local bag = K.Reset()
  -- the spaces between neighbours in the rows of groups, as the window was laid out
  local function Gaps()
    local set, blocks = {}, bag.lay.blocks
    for i = 2, #blocks do
      local a, c = blocks[i - 1], blocks[i]
      if a.section == c.section and a.y == c.y then set[c.x - (a.x + a.w)] = true end
    end
    return set
  end
  assertTrue(Gaps()[14])
  local width = ShelfControlBag:GetWidth()
  ns.SetOpt("groupGap", 30)
  assertTrue(Gaps()[30])
  assertNil(Gaps()[14])
  assertAlmostEquals(width, ShelfControlBag:GetWidth(), 0.01)
  ns.SetOpt("groupGap", 14)
  assertNil(ShelfControlDB.settings.groupGap)
end)

test("a new group is made in the section it was asked for and is drawn there, empty, as a place to drop things", function()
  local bag = K.Reset()
  local c = ns.AddGroup("For the raid", "consumables")
  assertNotNil(c)
  assertEquals("consumables", G.SectionOf(c.id))
  local list = ns.SectionGroups("consumables")
  assertEquals(c.id, list[#list])
  assertNotNil(K.Label(bag, c.id))
  assertTrue(ns.DeleteGroup(c.id))
  assertNil(K.Label(bag, c.id))
end)

test("/shelf perf tells what the last opening of the bag cost", function()
  local bag = K.Reset()
  assertNotNil(bag.perf)
  assertEquals(#bag.stacks, bag.perf.items)
  local said = #SC_SIM.chat
  SlashCmdList.SHELFCONTROL("perf")
  local line
  for i = said + 1, #SC_SIM.chat do
    if SC_SIM.chat[i]:find(T.BAG_TITLE, 1, true) then line = SC_SIM.chat[i] end
  end
  assertNotNil(line)
  assertNotNil(line:find(tostring(bag.perf.items), 1, true))
end)
