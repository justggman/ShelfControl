-- A known limit, kept on purpose: the bag near the top of the screen (until 0.13.0 the add-on's default
-- place, BOTTOMRIGHT -80, 110, put the full stand bag there; the lower views of 0.13.0 do not, so the case
-- moves the bag so its top is 38 below the top of the screen). The strip of
-- bag slots stands above the window and is held on the screen, so there it is pressed down onto the
-- title bar and covers the close
-- button and the count of slots (Features/Bag.lua ns.BagSlots). The player keeps the bag lower in the game
-- (the scenes do so too, SC_KIT.SCENE_BAG_POS), where the strip covers nothing. This case passes while the
-- lint finds exactly that; it fails when the overlap goes away or becomes another one, so this file is
-- looked at again.
local K = SC_KIT
local ns = K.NS()

-- The lint's findings on the bag, the texts in quotes left out (they hold counts), sorted.
local function Findings()
  K.Run(0.2)
  local out = {}
  for _, line in ipairs(K.Lint(ShelfControlBag, K.LINT_ALLOW)) do out[#out + 1] = (line:gsub("'.-'", "'…'")) end
  table.sort(out)
  return table.concat(out, "\n")
end

local KNOWN = table.concat({
  "covered Bag.top[Button 1]: under Bag.bagSlots",
  "overlap Bag.top[Button 1]: covers Bag.bagSlots.slots[5]",
  "textunder Bag.top[FontString]: '…' under Bag.bagSlots",
}, "\n")

test("the bag with its top near the top of the screen: the strip of bag slots covers the close button and the count (known limit)", function()
  K.Reset()
  ShelfControlBag:ClearAllPoints()
  ShelfControlBag:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -80, -38)
  local top = ShelfControlBag:GetTop()
  assertTrue(top > UIParent:GetHeight() - 60)
  assertEquals("", Findings())
  ns.bag.bagsButton:Click()
  assertTrue(ns.bag.bagSlots:IsShown())
  assertEquals(KNOWN, Findings())
  ns.bag.bagsButton:Click()
end)

test("the bag where the scenes keep it: the strip of bag slots covers nothing", function()
  K.Reset()
  K.CloseBag()
  K.SceneStart()
  K.OpenBag()
  ns.bag.bagsButton:Click()
  assertTrue(ns.bag.bagSlots:IsShown())
  assertEquals("", Findings())
  ns.bag.bagsButton:Click()
end)
