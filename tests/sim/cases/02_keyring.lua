-- The keyring and the bag slots, the two strips over the bag.
-- The keyring: 0.2.0 showed a far window with empty cells: its buttons came from the game's template,
-- which is hidden until shown, and nobody showed them. Now it is a strip of the bag: over the title
-- bar, by the key button.
local K = SC_KIT
local ns = K.NS()
local KEY = Enum.BagIndex.Keyring
local THREE = { { id = 7146, count = 1 }, { id = 5396, count = 1 }, { id = 11000, count = 1 } }

local function Keys(buttons)
  local n = 0
  for _, b in ipairs(buttons) do if b:HasItem() then n = n + 1 end end
  return n
end

-- The bag opened anew with these keys on the keyring; the strip is closed.
local function OpenWithKeys(keys)
  K.CloseBag()
  local ring = SC_SIM.content[KEY]
  for slot = 1, SC_SIM.sizes[KEY] do ring[slot] = keys[slot] end
  K.OpenBag()
  return ShelfControlKeys, ns.bag.keysButton
end

test("the key button shows the keys in a strip over the title bar", function()
  local strip, button = OpenWithKeys(THREE)
  local bag = ShelfControlBag
  assertFalse(strip:IsShown())
  button:Click()
  assertTrue(strip:IsVisible())
  local buttons = K.ItemButtons(strip)
  assertEquals(4, #buttons)      -- three keys and the free slot that fills the row of four
  assertEquals(3, Keys(buttons))
  for _, b in ipairs(buttons) do
    assertEquals(KEY, b:GetParent():GetID())
    assertFalse(K.Glows(b))
    assertTrue(b:GetFrameLevel() > strip:GetFrameLevel())
  end
  -- a part of the bag window: up and to the left of its button, over the bag's own border, on the screen
  assertEquals(bag, strip:GetParent())
  assertTrue(strip:GetBottom() >= button:GetTop())
  assertTrue(strip:GetRight() <= button:GetLeft())
  assertTrue(strip:GetLeft() >= bag:GetLeft())
  assertTrue(strip:GetTop() > bag:GetTop())
  assertTrue(strip:GetFrameLevel() > bag.border:GetFrameLevel())
  local _, top = K.Rect(strip)
  assertTrue(top <= UIParent:GetHeight())
end)

test("the key button hides the strip again, and the strip closes with the bag", function()
  local strip, button = OpenWithKeys(THREE)
  button:Click()
  assertTrue(strip:IsShown())
  button:Click()
  assertFalse(strip:IsShown())
  button:Click()
  K.CloseBag()
  K.OpenBag()
  assertFalse(strip:IsShown())
end)

test("a second row appears only when a key lies in it", function()
  local strip, button = OpenWithKeys({ THREE[1], THREE[2], THREE[3], nil, THREE[1] })
  button:Click()
  local buttons = K.ItemButtons(strip)
  assertEquals(8, #buttons)
  assertEquals(4, Keys(buttons))
  local one = OpenWithKeys({ THREE[1], THREE[2], THREE[3], THREE[1] })
  ns.bag.keysButton:Click()
  assertEquals(4, #K.ItemButtons(one))
end)

async_test("the strip follows the keyring while it is open", function(done)
  local strip, button = OpenWithKeys(THREE)
  button:Click()
  local ring = SC_SIM.content[KEY]
  ring[1], ring[2], ring[3] = nil, nil, nil
  A_Admin.FireEvent("BAG_UPDATE_DELAYED")
  K.Soon(function()
    done(function()
      assertEquals(0, #K.ItemButtons(strip))
      assertNotNil(K.HasText(strip, "keyring is empty"))
      OpenWithKeys(THREE)
    end)
  end)
end)

-- He asked for it: in the bag there was nowhere to put a new bag or swap one.
test("the bags button shows the bag slots over the bag: a bag goes in, a bag comes out, one strip at a time", function()
  local strip, keysButton = OpenWithKeys(THREE)
  local bag = ns.bag
  local slots, button = bag.bagSlots, bag.buttons[1]
  assertFalse(slots:IsShown())
  button:Click()
  assertTrue(slots:IsVisible())
  assertEquals(bag.frame, slots:GetParent())
  assertTrue(slots:GetTop() > ShelfControlBag:GetTop())      -- above the bag, kept on the screen
  local shown = 0
  for _, b in ipairs(slots.slots) do if b:IsShown() then shown = shown + 1 end end
  assertEquals(ns.Scan.LAST_BAG, shown)      -- bags 1-4 and the reagent bag, empty slots too
  -- a click with a bag on the cursor puts it into the slot; without one it picks the bag there up
  local put, picked = {}, {}
  local realPut, realPick, realHas = PutItemInBag, PickupBagFromSlot, CursorHasItem
  PutItemInBag = function(inv) put[#put + 1] = inv end
  PickupBagFromSlot = function(inv) picked[#picked + 1] = inv end
  CursorHasItem = function() return true end
  slots.slots[1]:Click()
  CursorHasItem = function() return false end
  slots.slots[2]:Click()
  PutItemInBag, PickupBagFromSlot, CursorHasItem = realPut, realPick, realHas
  assertEquals(C_Container.ContainerIDToInventoryID(1), put[1])
  assertEquals(C_Container.ContainerIDToInventoryID(2), picked[1])
  -- the keys and the bag slots would lie over each other: the one opened hides the other
  keysButton:Click()
  assertTrue(strip:IsShown())
  assertFalse(slots:IsShown())
  button:Click()
  assertFalse(strip:IsShown())
  assertTrue(slots:IsShown())
  K.CloseBag()
  K.OpenBag()
  assertFalse(slots:IsShown())
end)
