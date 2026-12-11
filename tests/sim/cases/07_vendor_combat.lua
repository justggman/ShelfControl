-- At a vendor and in a fight. Not tried in the game before 0.3.0.
local K = SC_KIT
local ns = K.NS()

async_test("a window that opens the bags closes the bag it opened; a bag the player opened stays", function(done)
  K.Reset()
  K.CloseBag()
  -- the vendor's window opens and closes the bags as in the game
  local merchant = Enum.PlayerInteractionType.Merchant
  A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", merchant)
  K.Soon(function()
    local opened = ShelfControlBag:IsShown()
    A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", merchant)
    K.Soon(function()
      local closed = not ShelfControlBag:IsShown()
      K.OpenBag()
      A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", merchant)
      K.Soon(function()
        A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", merchant)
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

test("a section folds in a fight too, with no red line", function()
  local bag = K.Reset()
  local said = #SC_SIM.errors
  A_Admin.SetInCombat(true)
  K.Header(bag, "crafting"):Click()
  local folded = ShelfControlDB.collapsed.bag and ShelfControlDB.collapsed.bag.crafting
  K.Header(bag, "crafting"):Click()
  A_Admin.SetInCombat(false)
  assertTrue(folded)
  assertEquals(said, #SC_SIM.errors)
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

-- The player's report: a looted item showed only after the fight, though the loot was in the chat.
async_test("an item that comes in a fight is drawn in its group at once, on a button of the game", function(done)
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
    K.Soon(function()
      done(function()
        assertNotNil(during)
        assertEquals("potions", during.cell.group)
        assertTrue(during.button:IsShown())
        local h = K.Holders(bag)[fb .. ":" .. fs]
        assertNotNil(h)
        assertEquals("potions", h.cell.group)
      end)
    end)
  end)
end)

-- Seen in the game: the bag opened in a fight was empty when it had not been opened since the login,
-- so a potion could not be drunk from it.
test("a bag first opened in a fight shows its items: its buttons were made before it", function()
  local bag = K.Reset()
  local expected = #K.BagButtons()
  K.CloseBag()
  bag.lay = nil                                  -- not opened since the login: nothing laid out
  for _, h in ipairs(bag.pool) do h:Hide(); h.cell = nil end
  A_Admin.FireEvent("PLAYER_REGEN_DISABLED")     -- the game sends it before the lockdown; SetInCombat after it
  A_Admin.SetInCombat(true)
  K.OpenBag()
  local shown = #K.BagButtons()
  A_Admin.SetInCombat(false)
  K.Run()
  assertTrue(ShelfControlBag:IsShown())
  assertEquals(expected, shown)
end)
