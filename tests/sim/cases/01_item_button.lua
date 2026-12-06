-- The glow of new items. 0.2.0 lit every item at login: the game's item button template shows its
-- shop-item highlight until someone hides it, and the add-on never did. These cases run on the
-- simulator's copy of the game's own template, where that is true as it is in the game.
-- Every case prepares the bag itself: the simulator does not run them in the order they are written.
local K = SC_KIT
local ns = K.NS()

local function Key(s) return s[1] .. ":" .. s[2] end

local function Glowing(buttons)
  local n = 0
  for _, b in ipairs(buttons) do if K.Glows(b) then n = n + 1 end end
  return n
end

-- The bag opened anew with exactly these slots new, every stack in a cell of its own.
local function OpenWithNew(...)
  K.CloseBag()
  ShelfControlDB.settings.newItems = nil
  ShelfControlDB.settings.merge = false
  for k in pairs(SC_SIM.new) do SC_SIM.new[k] = nil end
  for _, s in ipairs({ ... }) do SC_SIM.new[Key(s)] = true end
  K.OpenBag()
  return K.BagButtons()
end

test("game: a button made from the item button template is hidden, and its shop highlight is on", function()
  local holder = CreateFrame("Frame", nil, UIParent)
  local btn = CreateFrame("ItemButton", nil, holder, "ContainerFrameItemButtonTemplate")
  assertFalse(btn:IsShown())
  assertTrue(btn.BattlepayItemTexture:IsShown())
  -- and its frame level is its own, whatever its parent's is
  holder:SetFrameLevel(60)
  local high = CreateFrame("ItemButton", nil, holder, "ContainerFrameItemButtonTemplate")
  assertEquals(10, high:GetFrameLevel())
end)

test("an opened bag shows every item, and nothing glows", function()
  local buttons = OpenWithNew()
  assertEquals(#K.FilledSlots(), #buttons)
  for _, b in ipairs(buttons) do
    assertTrue(b:IsShown())
    assertFalse(b.BattlepayItemTexture:IsShown())
    assertFalse(b.NewItemTexture:IsShown())
  end
end)

test("a cell, its item button and the button's overlay lie one above the other", function()
  OpenWithNew()
  local seen = 0
  for _, h in ipairs(ns.bag.pool) do
    if h:IsVisible() then
      seen = seen + 1
      assertTrue(h.button:GetFrameLevel() > h:GetFrameLevel())
      assertTrue(h.overlay:GetFrameLevel() > h.button:GetFrameLevel())
    end
  end
  assertEquals(#K.FilledSlots(), seen)
end)

test("an item the game calls new glows until the pointer comes over it", function()
  local filled = K.FilledSlots()
  local a, b = filled[1], filled[2]
  local buttons = OpenWithNew(a, b)
  local first, second = K.ButtonAt(buttons, a[1], a[2]), K.ButtonAt(buttons, b[1], b[2])
  assertTrue(first.NewItemTexture:IsShown())
  assertTrue(second.NewItemTexture:IsShown())
  assertEquals(2, Glowing(buttons))
  -- the pointer over the first one: the game's own handler of the button tells the game the item was seen
  pcall(first:GetScript("OnEnter"), first)
  assertFalse(K.Glows(first))
  assertNil(SC_SIM.new[Key(a)])
  assertTrue(second.NewItemTexture:IsShown())
end)

async_test("a glow the pointer put out stays out at the next repaint", function(done)
  local filled = K.FilledSlots()
  local a, b = filled[1], filled[2]
  local buttons = OpenWithNew(a, b)
  local first = K.ButtonAt(buttons, a[1], a[2])
  pcall(first:GetScript("OnEnter"), first)
  A_Admin.FireEvent("BAG_NEW_ITEMS_UPDATED")
  K.Soon(function()
    done(function()
      local now = K.BagButtons()
      assertFalse(K.Glows(K.ButtonAt(now, a[1], a[2])))
      assertTrue(K.Glows(K.ButtonAt(now, b[1], b[2])))
      assertEquals(1, Glowing(now))
    end)
  end)
end)

async_test("an item that becomes new while the bag is open lights up", function(done)
  local s = K.FilledSlots()[5]
  assertEquals(0, Glowing(OpenWithNew()))
  SC_SIM.new[Key(s)] = true
  A_Admin.FireEvent("BAG_NEW_ITEMS_UPDATED")
  K.Soon(function()
    done(function()
      local now = K.BagButtons()
      assertTrue(K.ButtonAt(now, s[1], s[2]).NewItemTexture:IsShown())
      assertEquals(1, Glowing(now))
    end)
  end)
end)

test("closing the bag forgets what was new, as the game's bag does", function()
  local filled = K.FilledSlots()
  assertEquals(2, Glowing(OpenWithNew(filled[3], filled[4])))
  K.CloseBag()
  assertNil(next(SC_SIM.new))
  K.OpenBag()
  assertEquals(0, Glowing(K.BagButtons()))
end)

test("with the new item glow switched off nothing glows", function()
  OpenWithNew(K.FilledSlots()[1])
  ns.SetOpt("newItems", false)
  assertEquals(0, Glowing(K.BagButtons()))
  ns.SetOpt("newItems", true)
  assertEquals(1, Glowing(K.BagButtons()))
end)
