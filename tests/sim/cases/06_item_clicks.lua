-- The game's own right click on an item, and the gap an item leaves when it is used up.
local K = SC_KIT
local ns = K.NS()

test("a right click uses the item of the button's own slot: the game's own click", function()
  local bag = K.Reset()
  local h, b, s = K.ItemOf(bag, "potions")
  h.button:Click("RightButton")
  assertEquals(1, #SC_SIM.used)
  assertEquals(b .. ":" .. s, SC_SIM.used[1])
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
