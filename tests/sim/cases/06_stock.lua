-- Clicks on an item: the game's own right click, and Alt+right click for the item's menu, from which the
-- stock level with its bar and its ghost is set. Not tried in the game before 0.3.0.
local K = SC_KIT
local ns = K.NS()

-- Alt+right click on an item button, «Stock levels» in its menu, then the number typed into the stock box
-- and Enter.
local function SetStock(holder, n)
  A_Admin.SetAltKeyDown(true)
  holder.button:Click("RightButton")
  A_Admin.SetAltKeyDown(false)
  local row = K.MenuRow("norm")
  if not row then return false end
  row:Click()
  local box = ShelfControlNorm
  if not (box and box:IsShown()) then return false end
  box.box:SetText(tostring(n))
  box.box:GetScript("OnEnterPressed")(box.box)
  return true
end

test("a right click uses the item of the button's own slot: the game's own click", function()
  local bag = K.Reset()
  local h, b, s = K.ItemOf(bag, "potions")
  h.button:Click("RightButton")
  assertEquals(1, #SC_SIM.used)
  assertEquals(b .. ":" .. s, SC_SIM.used[1])
  assertFalse(ShelfControlNorm ~= nil and ShelfControlNorm:IsShown())
end)

test("Alt+right click and «Stock levels» open the stock box and do not use the item; the level is kept for the character", function()
  local bag = K.Reset()
  local h, b, s, id = K.ItemOf(bag, "potions")
  assertTrue(SetStock(h, 25))
  assertEquals(0, #SC_SIM.used)
  assertFalse(ShelfControlNorm:IsShown())
  assertEquals(25, ShelfControlCharDB.norms[id].n)
  local now = K.Holders(bag)[b .. ":" .. s]
  assertTrue(now.overlay.bar:IsShown())
  assertTrue(now.overlay.barBg:IsShown())
  -- 0 takes the level away
  assertTrue(SetStock(now, 0))
  assertNil(ShelfControlCharDB.norms[id])
  assertFalse(K.Holders(bag)[b .. ":" .. s].overlay.bar:IsShown())
end)

test("with stock levels switched off the item's menu has no row for them", function()
  local bag = K.Reset()
  ns.SetOpt("norms", false)
  local h = K.ItemOf(bag, "potions")
  assertFalse(SetStock(h, 5))
  assertNotNil(K.MenuRows())                         -- the menu is open: the groups are still offered
  ns.SetOpt("norms", true)
end)

async_test("when none of an item with a stock level is left, its ghost stays in its place", function(done)
  local bag = K.Reset()
  local h, b, s, id = K.ItemOf(bag, "elixirs")
  local set = SetStock(h, 5)
  h = K.Holders(bag)[b .. ":" .. s]
  local left, top = h:GetLeft(), h:GetTop()
  for _, slots in pairs(SC_SIM.content) do
    for slot, item in pairs(slots) do
      if item.id == id then slots[slot] = nil end
    end
  end
  A_Admin.FireEvent("BAG_UPDATE_DELAYED")
  K.Soon(function()
    done(function()
      assertTrue(set)
      assertNil(K.Holders(bag)[b .. ":" .. s])
      local ghost = K.Cell(bag, function(d)
        return d.state == "ghost" and d.itemID == id
      end)
      assertNotNil(ghost)
      assertAlmostEquals(left, ghost:GetLeft(), 0.5)
      assertAlmostEquals(top, ghost:GetTop(), 0.5)
      assertTrue(ghost.icon:IsShown())             -- the item's icon, grey, with «0»
      assertTrue(ghost.icon:IsDesaturated())
      assertEquals("0", ghost.text:GetText())
    end)
  end)
end)

async_test("an item that is used up leaves a gap, and nothing else moves", function(done)
  local bag = K.Reset()
  local _, b, s, id = K.ItemOf(bag, "food")
  local before = {}
  for key, h in pairs(K.Holders(bag)) do before[key] = { h:GetLeft(), h:GetTop() } end
  -- every stack of it: the cell stands for all of them
  for _, at in ipairs(K.FilledSlots()) do
    if SC_SIM.content[at[1]][at[2]].id == id then SC_SIM.content[at[1]][at[2]] = nil end
  end
  A_Admin.FireEvent("BAG_UPDATE_DELAYED")
  K.Soon(function()
    done(function()
      local now = K.Holders(bag)
      assertNil(now[b .. ":" .. s])
      for key, h in pairs(now) do
        assertAlmostEquals(before[key][1], h:GetLeft(), 0.01)
        assertAlmostEquals(before[key][2], h:GetTop(), 0.01)
      end
      assertNotNil(K.Cell(bag, function(d) return d.state == "gap" end))
    end)
  end)
end)
