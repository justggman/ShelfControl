-- At a vendor and in a fight. Not tried in the game before 0.3.0.
local K = SC_KIT
local ns = K.NS()

local function SellButtons(bag)
  local n = 0
  for _, h in ipairs(bag.headers) do
    if h:IsVisible() and h.sellButton and h.sellButton:IsVisible() then n = n + 1 end
  end
  return n
end

test("«Sell all to vendor» is there only while a vendor is open", function()
  local bag = K.Reset()
  assertFalse(bag.sellRound:IsShown())
  assertEquals(0, SellButtons(bag))
  A_Admin.FireEvent("MERCHANT_SHOW")
  assertTrue(bag.sellRound:IsShown())
  assertEquals(1, SellButtons(bag))
  ns.SetOpt("sellButton", false)
  assertFalse(bag.sellRound:IsShown())
  assertEquals(0, SellButtons(bag))
  ns.SetOpt("sellButton", true)
  A_Admin.FireEvent("MERCHANT_CLOSED")
  assertFalse(bag.sellRound:IsShown())
  assertEquals(0, SellButtons(bag))
end)

test("without a vendor «Sell all» sells nothing and says so", function()
  K.Reset()
  local said = #SC_SIM.errors
  ns.SellAll()
  assertEquals(said + 1, #SC_SIM.errors)
  assertEquals(0, #SC_SIM.sold)
end)

async_test("at a vendor it sells what lies in «For the vendor», and only that", function(done)
  local bag = K.Reset()
  local _, b, s, id = K.ItemOf(bag, "alchemy")
  C_Container.PickupContainerItem(b, s)
  K.Label(bag, "vendor"):Click()
  K.Answer("one")
  local filled = #K.FilledSlots()
  SC_SIM.atVendor = true
  A_Admin.FireEvent("MERCHANT_SHOW")
  ns.SellAll()
  K.Run(2)                               -- the sale takes one stack every 0.2 s
  do
    done(function()
      assertTrue(#SC_SIM.sold >= 1)
      for _, v in ipairs(SC_SIM.sold) do assertEquals(id, v) end
      assertNil(SC_SIM.content[b][s])
      assertEquals(filled - #SC_SIM.sold, #K.FilledSlots())
      A_Admin.FireEvent("MERCHANT_CLOSED")
    end)
  end
end)

async_test("a window that opens the bags closes the bag it opened; a bag the player opened stays", function(done)
  K.Reset()
  K.CloseBag()
  -- the game knows the window that opened the bags by its name: a vendor's, the mailbox's, an auction's
  local opener = SC_TestOpener or CreateFrame("Frame", "SC_TestOpener")
  OpenAllBags(opener)
  K.Soon(function()
    local opened = ShelfControlBag:IsShown()
    CloseAllBags(opener)
    K.Soon(function()
      local closed = not ShelfControlBag:IsShown()
      K.OpenBag()
      OpenAllBags(opener)
      K.Soon(function()
        CloseAllBags(opener)
        K.Soon(function()
          done(function()
            assertTrue(opened)
            assertTrue(closed)
            assertTrue(ShelfControlBag:IsShown())
          end)
        end)
      end)
    end)
  end)
end)

test("a section cannot be folded in a fight, and the red line says why", function()
  local bag = K.Reset()
  local said = #SC_SIM.errors
  A_Admin.SetInCombat(true)
  K.Header(bag, "crafting"):Click()
  A_Admin.SetInCombat(false)
  assertNil(ShelfControlDB.collapsed.bag and ShelfControlDB.collapsed.bag.crafting)
  assertEquals(said + 1, #SC_SIM.errors)
end)

async_test("the bag opens and closes in a fight with every item in its place", function(done)
  local bag = K.Reset()
  local before = {}
  for key, h in pairs(K.Holders(bag)) do before[key] = { h:GetLeft(), h:GetTop() } end
  A_Admin.SetInCombat(true)
  K.CloseBag()
  K.OpenBag()
  K.Soon(function()
    local shown = ShelfControlBag:IsShown()
    local now = K.Holders(bag)
    A_Admin.SetInCombat(false)
    done(function()
      assertTrue(shown)
      for key, at in pairs(before) do
        assertNotNil(now[key])
        assertAlmostEquals(at[1], now[key]:GetLeft(), 0.01)
        assertAlmostEquals(at[2], now[key]:GetTop(), 0.01)
      end
    end)
  end)
end)

async_test("an item that comes in a fight is drawn in its group when the fight ends", function(done)
  local bag = K.Reset()
  ns.SetOpt("merge", false)          -- a stack of its own cell: merged, it would only add to a number
  local _, pb, ps, potion = K.ItemOf(bag, "potions")
  local fb, fs
  for b = 0, 4 do
    for s = 1, SC_SIM.sizes[b] or 0 do
      if not fb and not SC_SIM.content[b][s] then fb, fs = b, s end
    end
  end
  A_Admin.SetInCombat(true)
  SC_SIM.content[fb][fs] = { id = potion, count = 1 }
  A_Admin.FireEvent("BAG_UPDATE_DELAYED")
  K.Soon(function()
    local during = K.Holders(bag)[fb .. ":" .. fs]
    A_Admin.SetInCombat(false)
    A_Admin.FireEvent("PLAYER_REGEN_ENABLED")
    K.Soon(function()
      done(function()
        assertNil(during)
        local h = K.Holders(bag)[fb .. ":" .. fs]
        assertNotNil(h)
        assertEquals("potions", h.cell.group)
      end)
    end)
  end)
end)

-- Seen in the game: the bag opened in a fight was empty when it had not been opened since the login,
-- so a potion could not be drunk from it.
test("a bag first opened in a fight shows its items: it was laid out as the fight began", function()
  local bag = K.Reset()
  local expected = #K.BagButtons()
  K.CloseBag()
  bag.lay = nil                                  -- not opened since the login: nothing laid out
  for _, h in ipairs(bag.pool) do h:Hide(); h.cell = nil end
  A_Admin.FireEvent("PLAYER_REGEN_DISABLED")     -- comes while buttons can still be moved
  A_Admin.SetInCombat(true)
  K.OpenBag()
  local shown = #K.BagButtons()
  A_Admin.SetInCombat(false)
  A_Admin.FireEvent("PLAYER_REGEN_ENABLED")
  K.Run()
  assertTrue(ShelfControlBag:IsShown())
  assertEquals(expected, shown)
end)
