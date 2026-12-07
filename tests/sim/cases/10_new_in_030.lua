-- What 0.3.0 added: stacks of one item in one cell, groups folded to their label, a cell for every free
-- slot, the player's own groups with a filter, his names for groups, the opacity of the background.
local K = SC_KIT
local ns = K.NS()
local G = ns.Groups

-- The player's bags by item: [item id] = { n = stacks, total = pieces }, and how many items there are.
local function ByItem()
  local by, items = {}, 0
  for _, at in ipairs(K.FilledSlots()) do
    local s = SC_SIM.content[at[1]][at[2]]
    if not by[s.id] then by[s.id] = { n = 0, total = 0 }; items = items + 1 end
    by[s.id].n, by[s.id].total = by[s.id].n + 1, by[s.id].total + s.count
  end
  return by, items
end

local function EmptyCells(bag)
  local n = 0
  for _, c in ipairs(bag.cells) do
    if c:IsVisible() and c.data and c.data.kind == "empty" then n = n + 1 end
  end
  return n
end

test("stacks of one item are one cell with their sum; the round button shows every stack again", function()
  local bag = K.Reset()
  local by, items = ByItem()
  local several = 0
  for _, h in pairs(K.Holders(bag)) do
    local st = by[h.cell.itemID]
    if st.n > 1 then
      several = several + 1
      assertEquals(st.n, h.cell.stack.merged)
      assertEquals(tostring(st.total), h.button.Count:GetText())
      assertTrue(h.button.Count:IsShown())
      -- the item's tooltip gets the add-on's line only while the player's key is held
      local function Lines()
        return K.TooltipLines(function()
          GameTooltip:SetOwner(h.button, "ANCHOR_RIGHT")
          bag:ExtendTooltip(h)
        end)
      end
      assertEquals(0, #Lines())
      A_Admin.SetAltKeyDown(true)
      assertNotNil(table.concat(Lines(), "|"):find(tostring(st.n), 1, true))
      A_Admin.SetAltKeyDown(false)
    end
  end
  assertTrue(several > 0)
  assertEquals(items, #K.BagButtons())
  bag.mergeButton:Click()
  assertTrue(ShelfControlDB.settings.merge == false)
  assertEquals(#K.FilledSlots(), #K.BagButtons())
  bag.mergeButton:Click()
  assertNil(ShelfControlDB.settings.merge)
  assertEquals(items, #K.BagButtons())
end)

-- Seen in the game after 0.7.4: walking away from the auctioneer or the mailbox goes through
-- PlayerInteractionFrameManager (AuctionHouseFrame closes without AUCTION_HOUSE_CLOSED ever firing), so an
-- event flag stayed true and every stack stayed apart. The add-on now checks the frames themselves.
test("while a trade, the mailbox or the auction house is on screen every stack has its own cell, and merges back without *_CLOSED events", function()
  local bag = K.Reset()
  local _, items = ByItem()
  -- TradeFrame shown and hidden
  TradeFrame:Show()
  assertEquals("trade", ns.HandingBy())
  assertEquals(#K.FilledSlots(), #K.BagButtons())
  assertTrue(bag.mergeButton.icon:IsDesaturated())
  A_Admin.FireEvent("TRADE_CLOSED")
  assertNil(ns.HandingBy())
  assertEquals(items, #K.BagButtons())
  assertFalse(bag.mergeButton.icon:IsDesaturated())
  -- Mailbox and Auction House opened and walked away from via PlayerInteractionFrameManager
  for _, case in ipairs({
    { "mail", Enum.PlayerInteractionType.MailInfo, "mailbox" },
    { "auction", Enum.PlayerInteractionType.Auctioneer, "auction house" },
  }) do
    A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", case[2])
    assertEquals(case[1], ns.HandingBy())
    assertEquals(#K.FilledSlots(), #K.BagButtons())
    assertTrue(bag.mergeButton.icon:IsDesaturated())
    local before = #SC_SIM.chat
    SlashCmdList.SHELFCONTROL("debug")
    assertNotNil((SC_SIM.chat[#SC_SIM.chat] or ""):find(case[3], 1, true))
    assertTrue(#SC_SIM.chat > before)
    A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", case[2])
    assertNil(ns.HandingBy())
    assertFalse(ns.HandingOver())
    assertEquals(items, #K.BagButtons())
    assertFalse(bag.mergeButton.icon:IsDesaturated())
  end
end)

async_test("the bank open: real stacks in the bag and in the bank", function(done)
  K.Reset()
  local _, items = ByItem()
  A_Admin.FireEvent("BANKFRAME_OPENED")
  K.Soon(function()
    local inBag, inBank = #K.BagButtons(), #K.ItemButtons(ShelfControlBank)
    local bankSlots = 0
    for _ in pairs(SC_SIM.content[Enum.BagIndex.CharacterBankTab_1]) do bankSlots = bankSlots + 1 end
    A_Admin.FireEvent("BANKFRAME_CLOSED")
    K.OpenBag()
    done(function()
      assertEquals(#K.FilledSlots(), inBag)
      assertEquals(bankSlots, inBank)
      assertEquals(items, #K.BagButtons())
    end)
  end)
end)

async_test("walking away from the banker closes the bank for the add-on: the stacks are merged again", function(done)
  local bag = K.Reset()
  local _, items = ByItem()
  A_Admin.FireEvent("BANKFRAME_OPENED")
  K.Soon(function()
    local apart = #K.BagButtons()
    -- the game ends the interaction; its own BANKFRAME_CLOSED does not come
    A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", Enum.PlayerInteractionType.Banker)
    K.OpenBag()
    done(function()
      assertEquals(#K.FilledSlots(), apart)
      assertFalse(ns.bankOpen)
      assertFalse(ns.HandingOver())
      assertFalse(ShelfControlBank:IsShown())
      assertEquals(items, #K.BagButtons())
      assertFalse(bag.mergeButton.icon:IsDesaturated())
    end)
  end)
end)

-- Seen in the game after 0.7.1: the stacks stayed apart after the bank, the round button grey. Closing the
-- bank window asked the game to close the bank and waited for its BANKFRAME_CLOSED, which does not come
-- when the game has ended the bank already.
async_test("closing the bank window ends the bank for the add-on, though the game says nothing more", function(done)
  local bag = K.Reset()
  local _, items = ByItem()
  A_Admin.FireEvent("BANKFRAME_OPENED")
  K.Soon(function()
    local realClose = C_Bank and C_Bank.CloseBankFrame
    if realClose then C_Bank.CloseBankFrame = function() end end
    ns.bank:Close()
    if realClose then C_Bank.CloseBankFrame = realClose end
    K.OpenBag()
    done(function()
      assertFalse(ns.bankOpen)
      assertFalse(ns.HandingOver())
      assertEquals(items, #K.BagButtons())
      assertFalse(bag.mergeButton.icon:IsDesaturated())
    end)
  end)
end)

test("the stack a merged cell stands for runs out: the cell stays where it is with what is left", function()
  local bag = K.Reset()
  local by = ByItem()
  local cell
  for _, h in pairs(K.Holders(bag)) do
    if by[h.cell.itemID].n > 1 and not h.cell.pinned then cell = h end
  end
  assertNotNil(cell)
  local id, left, top = cell.cell.itemID, cell:GetLeft(), cell:GetTop()
  local gone = SC_SIM.content[cell:GetID()][cell.button:GetID()].count
  SC_SIM.content[cell:GetID()][cell.button:GetID()] = nil
  bag:Update()
  local now
  for _, h in pairs(K.Holders(bag)) do
    if h.cell.itemID == id then now = h end
  end
  assertNotNil(now)
  assertAlmostEquals(left, now:GetLeft(), 0.01)
  assertAlmostEquals(top, now:GetTop(), 0.01)
  if by[id].n > 2 then assertEquals(tostring(by[id].total - gone), now.button.Count:GetText()) end
end)

test("a click on a group's label folds the group to its label with the number of its items", function()
  local bag = K.Reset()
  local all, n = #K.BagButtons(), 0
  for _, h in pairs(K.Holders(bag)) do
    if h.cell.group == "potions" and not h.cell.pinned then n = n + 1 end
  end
  assertTrue(n > 0)
  local height = ShelfControlBag:GetHeight()
  K.Label(bag, "potions"):Click()
  assertTrue(ShelfControlDB.folded.bag.potions == true)
  assertEquals(all - n, #K.BagButtons())
  assertNotNil(K.Label(bag, "potions").text:GetText():find("(" .. n .. ")", 1, true))
  assertTrue(K.Label(bag, "potions").arrow:IsShown())
  assertTrue(ShelfControlBag:GetHeight() <= height)
  -- still folded at the next opening; a potion that comes in is counted, not drawn
  K.CloseBag()
  K.OpenBag()
  assertEquals(all - n, #K.BagButtons())
  K.Label(bag, "potions"):Click()
  assertNil(ShelfControlDB.folded.bag.potions)
  assertEquals(all, #K.BagButtons())
  assertFalse(K.Label(bag, "potions").arrow:IsShown())
end)

test("«every free slot» draws a cell for each of them; an item dropped on one goes into a free slot", function()
  local bag = K.Reset()
  local free = 0
  for b = 0, Enum.BagIndex.ReagentBag do free = free + (C_Container.GetContainerNumFreeSlots(b)) end
  assertTrue(EmptyCells(bag) < free)
  ns.SetOpt("emptyEach", true)
  assertEquals(free, EmptyCells(bag))
  local cell = K.Cell(bag, function(d) return d.kind == "empty" and not d.special end)
  assertFalse(cell.text:IsShown())
  local _, b, s, id = K.ItemOf(bag, "herbs")
  C_Container.PickupContainerItem(b, s)
  cell:Click()
  assertNil(GetCursorInfo())
  assertNil(SC_SIM.content[b][s])
  local moved = false
  for _, at in ipairs(K.FilledSlots()) do
    if SC_SIM.content[at[1]][at[2]].id == id and not (at[1] == b and at[2] == s) then moved = true end
  end
  assertTrue(moved)
  ns.SetOpt("emptyEach", false)
  assertTrue(EmptyCells(bag) < free)
end)

test("a group of the player's own takes the item types and the words given to it; an item he moved by hand stays where he put it", function()
  local bag = K.Reset()
  local _, b, s, cloth = K.ItemOf(bag, "cloth")
  assertNotNil(cloth)
  local c = ns.AddGroup("Mine")
  assertNotNil(c)
  assertNotNil(K.Label(bag, c.id))                    -- drawn while it is empty too: the place to drop things on
  -- by the type of the item
  local _, _, _, _, _, _, _, _, _, _, _, cls, sub = C_Item.GetItemInfo(cloth)
  assertTrue(ns.SetTypeGroup(G.TypeKey(cls, sub), c.id))
  for _, h in pairs(K.Holders(bag)) do
    local _, _, _, _, _, _, _, _, _, _, _, hc, hs = C_Item.GetItemInfo(h.cell.itemID)
    if not h.cell.pinned then assertEquals(hc == cls and hs == sub, h.cell.group == c.id) end
  end
  assertEquals(c.id, K.Holders(bag)[b .. ":" .. s].cell.group)
  assertEquals("Mine", K.Label(bag, c.id).text:GetText())
  -- an item of that type moved by hand to another group stays there
  C_Container.PickupContainerItem(b, s)
  K.Label(bag, "vendor"):Click()
  K.Answer("one")
  assertEquals("vendor", ShelfControlDB.rules[cloth])
  assertEquals("vendor", K.Holders(bag)[b .. ":" .. s].cell.group)
  -- dropped back on the group its type gives it, the move is forgotten
  C_Container.PickupContainerItem(b, s)
  K.Label(bag, c.id):Click()
  assertNil(ShelfControlDB.rules[cloth])
  assertEquals(c.id, K.Holders(bag)[b .. ":" .. s].cell.group)
  ns.SetTypeGroup(G.TypeKey(cls, sub), nil)
  assertEquals("cloth", K.Holders(bag)[b .. ":" .. s].cell.group)
  -- by words of the name (the stand's items are named as the player's game names them)
  local _, _, _, potion = K.ItemOf(bag, "potions")
  local word = ns.Lower((C_Item.GetItemInfo(potion)))
  ns.SetGroupWords(c.id, " no such word ;" .. word .. ", ")
  local hit = 0
  for _, h in pairs(K.Holders(bag)) do
    local name = ns.Lower((C_Item.GetItemInfo(h.cell.itemID)))
    if not h.cell.pinned and name:find(word, 1, true) then
      hit = hit + 1
      assertEquals(c.id, h.cell.group)
    else
      assertTrue(h.cell.group ~= c.id)
    end
  end
  assertTrue(hit > 0)
  -- deleted, everything is back in the built-in groups
  assertTrue(ns.DeleteGroup(c.id))
  for _, h in pairs(K.Holders(bag)) do
    if not h.cell.pinned then assertTrue(G.IsGroup(h.cell.group) and not G.IsCustom(h.cell.group)) end
  end
end)

test("the player's name for a group and a section is shown at once; an empty one returns the usual name", function()
  local bag = K.Reset()
  local usual = K.Label(bag, "potions").text:GetText()
  assertTrue(ns.SetGroupName("potions", "  Flasks  "))
  assertEquals("Flasks", K.Label(bag, "potions").text:GetText())
  local ok = ns.SetGroupName("food", "flasks")              -- taken, whatever the letter case
  assertFalse(ok)
  assertTrue(ns.SetGroupName("potions", ""))
  assertEquals(usual, K.Label(bag, "potions").text:GetText())
  assertNil(ShelfControlDB.settings.groupNames)
  assertTrue(ns.SetSectionName("crafting", "Workshop"))
  assertNotNil(K.Header(bag, "crafting").text:GetText():find("Workshop", 1, true))
  assertTrue(ns.SetSectionName("crafting", ""))
  assertNil(ShelfControlDB.settings.sectionNames)
end)

test("the background's opacity is the add-on's own setting", function()
  K.Reset()
  assertAlmostEquals(1, ShelfControlBag.bg:GetAlpha(), 0.001)
  ns.SetOpt("bgOpacity", 40)
  assertAlmostEquals(0.4, ShelfControlBag.bg:GetAlpha(), 0.001)
  ns.SetOpt("bgOpacity", 100)
  assertAlmostEquals(1, ShelfControlBag.bg:GetAlpha(), 0.001)
end)

test("the bag is sorted anew at every opening: an item moved by hand is where its group is, not where it was dropped", function()
  local bag = K.Reset()
  local _, b, s, id = K.ItemOf(bag, "alchemy")
  C_Container.PickupContainerItem(b, s)
  K.Label(bag, "vendor"):Click()
  K.Answer("one")
  K.CloseBag()
  K.OpenBag()
  assertEquals("vendor", K.Holders(bag)[b .. ":" .. s].cell.group)
  -- the settings list of moves forgets it
  assertTrue(ns.SetItemGroup(id, nil))
  assertEquals("alchemy", K.Holders(bag)[b .. ":" .. s].cell.group)
end)
