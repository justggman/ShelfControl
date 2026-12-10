-- Moving things by hand: an item onto a group's label or onto «Pinned», a label or a header onto another
-- one, folding a section. None of it had been tried in the game before 0.3.0.
local K = SC_KIT
local ns = K.NS()

local function Count(map)
  local n = 0
  for _ in pairs(map) do n = n + 1 end
  return n
end

test("an item dropped on a group's label moves to that group and stays in its slot", function()
  local bag = K.Reset()
  local h, b, s, id = K.ItemOf(bag, "alchemy")
  assertNotNil(h)
  local label = K.Label(bag, "vendor")
  assertNotNil(label)
  C_Container.PickupContainerItem(b, s)
  assertNotNil(GetCursorInfo())
  label:GetScript("OnReceiveDrag")(label)
  assertNil(GetCursorInfo())
  assertNil(ShelfControlDB.rules[id])                  -- the bag asks first: this one or all like it
  K.Answer("one")
  assertEquals("vendor", ShelfControlDB.rules[id])
  assertEquals(id, SC_SIM.content[b][s].id)
  local shown = K.Holders(bag)
  assertNotNil(shown[b .. ":" .. s])
  for _, other in pairs(shown) do
    if other.cell.itemID == id then assertEquals("vendor", other.cell.group) end   -- every stack of that item
  end
end)

test("a drag with the player's key held picks the item up, as a drag without it does", function()
  local bag = K.Reset()
  local h = K.ItemOf(bag, "alchemy")
  A_Admin.SetAltKeyDown(true)
  h.button:GetScript("OnDragStart")(h.button, "LeftButton")
  A_Admin.SetAltKeyDown(false)
  local held = GetCursorInfo()
  ClearCursor()
  assertNotNil(held)
end)

test("a click on a label with an item held does the same; back on its own group the rule is gone", function()
  local bag = K.Reset()
  local _, b, s, id = K.ItemOf(bag, "alchemy")
  C_Container.PickupContainerItem(b, s)
  K.Label(bag, "vendor"):Click()
  assertNil(GetCursorInfo())
  K.Answer("one")
  assertEquals("vendor", ShelfControlDB.rules[id])
  C_Container.PickupContainerItem(b, s)
  K.Label(bag, "alchemy"):Click()
  assertNil(K.Question())                            -- back where it would be anyway: nothing to ask
  assertNil(ShelfControlDB.rules[id])
  assertEquals("alchemy", K.Holders(bag)[b .. ":" .. s].cell.group)
end)

test("an item dropped on «Pinned» is pinned; dropped back on the groups it is free again", function()
  local bag = K.Reset()
  local _, b, s, id = K.ItemOf(bag, "potions")
  local function Pinned()
    for _, v in ipairs(ShelfControlCharDB.pins.bag or {}) do
      if v == id then return true end
    end
    return false
  end
  C_Container.PickupContainerItem(b, s)
  bag.pinsFrame:GetScript("OnReceiveDrag")(bag.pinsFrame)
  assertNil(GetCursorInfo())
  assertTrue(Pinned())
  assertTrue(K.Holders(bag)[b .. ":" .. s].cell.pinned == true)
  C_Container.PickupContainerItem(b, s)
  bag.content:GetScript("OnReceiveDrag")(bag.content)
  assertNil(GetCursorInfo())
  assertFalse(Pinned())
  assertEquals("potions", K.Holders(bag)[b .. ":" .. s].cell.group)
end)

test("a group's label dragged onto another of its section takes its place, and never leaves the section", function()
  local bag = K.Reset()
  local function Place(group)
    for _, sec in ipairs(bag.lay.sections) do
      for i, g in ipairs(sec.groups) do
        if g == group then return i end
      end
    end
  end
  assertTrue(Place("potions") < Place("food"))
  K.DragOnto(K.Label(bag, "potions"), K.Label(bag, "food"))
  assertTrue(Place("potions") > Place("food"))
  local saved = table.concat(ShelfControlDB.settings.groupOrder, ",")
  K.DragOnto(K.Label(bag, "potions"), K.Label(bag, "herbs"))
  assertEquals(saved, table.concat(ShelfControlDB.settings.groupOrder, ","))
  ns.Setup.Changes.RevertTab("groups")
  assertNil(ShelfControlDB.settings.groupOrder)
  assertTrue(Place("potions") < Place("food"))
end)

test("a section's header dragged onto another takes its place; a reset returns the order", function()
  local bag = K.Reset()
  local function Place(id)
    for i, sec in ipairs(bag.lay.sections) do
      if sec.id == id then return i end
    end
  end
  assertTrue(Place("consumables") < Place("crafting"))
  K.DragOnto(K.Header(bag, "consumables"), K.Header(bag, "crafting"))
  assertTrue(Place("consumables") > Place("crafting"))
  ns.Setup.Changes.RevertTab("groups")
  assertNil(ShelfControlDB.settings.sectionOrder)
  assertTrue(Place("consumables") < Place("crafting"))
end)

test("a click on a section's header folds it, and it is still folded at the next opening", function()
  local bag = K.Reset()
  local all = Count(K.Holders(bag))
  K.Header(bag, "crafting"):Click()
  assertTrue(ShelfControlDB.collapsed.bag.crafting == true)
  local folded = Count(K.Holders(bag))
  assertTrue(folded < all)
  K.CloseBag()
  K.OpenBag()
  assertEquals(folded, Count(K.Holders(bag)))
  K.Header(bag, "crafting"):Click()
  assertEquals(all, Count(K.Holders(bag)))
end)

test("the view «Shelves»: the window is lower, a section is its icon at the left of its items, group names show only under the key, a click on the icon puts it into the bottom row", function()
  local bag = K.Reset()
  local tall, items = bag.content:GetHeight(), K.ItemOf(bag, "herbs"):GetLeft() - bag.content:GetLeft()
  ns.SetOpt("view", "shelves")
  local hdr, herb = K.Header(bag, "crafting"), K.ItemOf(bag, "herbs")
  assertNotNil(hdr)
  assertTrue(bag.content:GetHeight() < tall)
  assertAlmostEquals(bag.content:GetLeft(), hdr:GetLeft(), 0.01)
  assertAlmostEquals(hdr:GetTop(), herb:GetTop(), 0.01)
  assertTrue(herb:GetLeft() - bag.content:GetLeft() > items)
  assertTrue(hdr.icon:IsShown() or hdr.letters:GetText() ~= "")
  assertFalse(hdr.text:IsShown())
  assertNil(K.Label(bag, "herbs"))
  A_Admin.SetAltKeyDown(true)
  bag:ModChanged()
  assertNotNil(K.Label(bag, "herbs"))
  A_Admin.SetAltKeyDown(false)
  bag:ModChanged()
  assertNil(K.Label(bag, "herbs"))
  local all, h, top = Count(K.Holders(bag)), bag.content:GetHeight(), hdr:GetTop()
  hdr:Click()
  hdr = K.Header(bag, "crafting")
  assertTrue(ShelfControlDB.collapsed.bag.crafting == true)
  assertTrue(Count(K.Holders(bag)) < all)
  assertTrue(bag.content:GetHeight() < h)
  assertAlmostEquals(bag.content:GetLeft(), hdr:GetLeft(), 0.01)
  assertAlmostEquals(bag.content:GetBottom(), hdr:GetBottom(), 0.01)
  assertTrue(hdr.count:IsShown() and tonumber(hdr.count:GetText()) > 0)
  hdr:Click()
  assertEquals(all, Count(K.Holders(bag)))
  assertAlmostEquals(top, K.Header(bag, "crafting"):GetTop(), 0.01)
end)

test("the view «Shelves» with «Collapsed shelf: stays in place»: a collapsed section stays where it was, one cell high, with its number", function()
  local bag = K.Reset()
  ns.SetOpt("view", "shelves")
  ns.SetOpt("shelfCollapsed", "stay")
  local hdr = K.Header(bag, "crafting")
  local all, h, top = Count(K.Holders(bag)), bag.content:GetHeight(), bag.content:GetTop() - hdr:GetTop()
  hdr:Click()
  hdr = K.Header(bag, "crafting")
  assertTrue(Count(K.Holders(bag)) < all)
  assertTrue(bag.content:GetHeight() < h)
  assertAlmostEquals(top, bag.content:GetTop() - hdr:GetTop(), 0.01)   -- the window is held by its bottom corner
  assertTrue(hdr:GetBottom() > bag.content:GetBottom() + bag.lay.g.cell)
  assertTrue(hdr.count:IsShown() and tonumber(hdr.count:GetText()) > 0)
  hdr:Click()
  assertEquals(all, Count(K.Holders(bag)))
  assertAlmostEquals(h, bag.content:GetHeight(), 0.01)
end)

test("the view «Shelves»: the strip «Pinned» has a pin in a ring for its name and its items stand in the columns of the shelves; the usual view keeps the word", function()
  local bag = K.Reset()
  assertTrue(bag.pinLabel:IsVisible())
  assertFalse(bag.pinIcon:IsVisible())
  ns.SetOpt("view", "shelves")
  assertFalse(bag.pinLabel:IsVisible())
  assertTrue(bag.pinIcon:IsVisible())
  assertTrue(bag.pinIcon.icon:IsShown() or bag.pinIcon.letters:GetText() ~= "")
  assertEquals(bag.pinIcon.icon:IsShown(), bag.pinIcon.ring:IsShown())
  assertAlmostEquals(bag.content:GetLeft(), bag.pinIcon:GetLeft(), 0.01)
  assertAlmostEquals(K.ItemOf(bag, "herbs"):GetLeft(), bag.pinsFrame:GetLeft(), 0.01)
end)

test("the search dims what does not match and moves nothing", function()
  local bag = K.Reset()
  local before = {}
  for key, h in pairs(K.Holders(bag)) do before[key] = { h:GetLeft(), h:GetTop() } end
  K.Type(bag.searchBox, "potion")
  local lit, dim = 0, 0
  for key, h in pairs(K.Holders(bag)) do
    if h.overlay.dim:IsShown() then dim = dim + 1 else lit = lit + 1 end
    assertAlmostEquals(before[key][1], h:GetLeft(), 0.01)
    assertAlmostEquals(before[key][2], h:GetTop(), 0.01)
  end
  assertTrue(lit > 0)
  assertTrue(dim > 0)
  K.Type(bag.searchBox, "")
  for _, h in pairs(K.Holders(bag)) do assertFalse(h.overlay.dim:IsShown()) end
end)
