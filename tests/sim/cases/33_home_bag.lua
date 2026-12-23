-- What lies in an ordinary bag goes to the bag made for it once that one has room (Features\Stacks.lua).
local K = SC_KIT
local ns = K.NS()
local SPECIAL, BANK = Enum.BagIndex.ReagentBag, Enum.BagIndex.CharacterBankTab_1
local items = SC_SIM_BAGDATA.items
local A, B = SC_SIM.content[0][1].id, nil
for _, s in ipairs(SC_SIM_BAGDATA.slots) do
  if s.id and s.id ~= A and items[s.id].cls == 7 then B = s.id; break end
end

local function Count(bag, slot, id)
  local item = SC_SIM.content[bag][slot]
  return item and (id == nil or item.id == id) and item.count or 0
end
local function InBag(bag, id)
  local n = 0
  for _, item in pairs(SC_SIM.content[bag]) do if item.id == id then n = n + item.count end end
  return n
end

-- Empty bags; the fifth slot holds a bag of this family (0: the reagent bag), full of B but for `free` slots.
local function Setup(family, free)
  local bag = K.Reset()
  K.CloseBag()
  for b = 0, ns.Scan.LAST_BAG do
    local slots = SC_SIM.content[b]
    if slots then for slot in pairs(slots) do slots[slot] = nil end end
  end
  SC_SIM.families[SPECIAL] = family
  for slot = 1, SC_SIM.sizes[SPECIAL] - free do SC_SIM.content[SPECIAL][slot] = { id = B, count = 20 } end
  ns.SetOpt("merge", true)
  return bag
end
local function With(id, fields, fn)
  local it, old = items[id], {}
  for k, v in pairs(fields) do old[k] = it[k] or false; it[k] = v end
  local ok, err = pcall(fn)
  for k, v in pairs(old) do it[k] = v or nil end
  if not ok then error(err, 0) end
end

test("a herb waits while the herb bag is full and goes there when it has room, its cell stays", function()
  With(A, { family = 32 }, function()
    local bag = Setup(32, 0)
    SC_SIM.content[0][1] = { id = A, count = 20 }
    K.OpenBag()
    K.Run(0.8)
    assertEquals(20, Count(0, 1, A))
    K.CloseBag()
    SC_SIM.content[SPECIAL][2] = nil
    K.OpenBag()
    K.Run(0.8)
    assertEquals(0, Count(0, 1))
    assertEquals(20, Count(SPECIAL, 2, A))
    assertNil(GetCursorInfo())
    local cells, gaps = 0, 0
    for _, c in ipairs(ns.Layout.AllCells(bag.lay)) do
      if c.itemID == A then
        cells = cells + 1
        if c.state == "gap" then gaps = gaps + 1 end
      end
    end
    assertEquals(1, cells)
    assertEquals(0, gaps)
  end)
end)

test("the reagent bag takes reagents and nothing else", function()
  With(A, { reagent = true }, function()
    Setup(0, 3)
    SC_SIM.content[0][1] = { id = A, count = 20 }
    SC_SIM.content[0][2] = { id = B, count = 20 }
    K.OpenBag()
    K.Run(1.2)
    assertEquals(20, InBag(SPECIAL, A))
    assertEquals(20, Count(0, 2, B))
  end)
end)

test("partial stacks collect in the special bag, not out of it", function()
  With(A, { family = 32 }, function()
    Setup(32, 1)
    SC_SIM.content[0][1] = { id = A, count = 5 }
    SC_SIM.content[SPECIAL][SC_SIM.sizes[SPECIAL]] = { id = A, count = 7 }
    K.OpenBag()
    K.Run(0.8)
    assertEquals(12, Count(SPECIAL, SC_SIM.sizes[SPECIAL], A))
    assertEquals(0, Count(0, 1))
  end)
end)

test("bags, locked stacks and hand-made parts stay; with grouping off nothing moves", function()
  With(A, { family = 32 }, function()
    Setup(32, 3)
    SC_SIM.content[0][1] = { id = A, count = 20, locked = true }
    K.OpenBag()
    K.Run(0.6)
    assertEquals(20, Count(0, 1, A))
    K.CloseBag()
    SC_SIM.content[0][1].locked = nil
    ns.SetOpt("merge", false)
    K.OpenBag()
    K.Run(0.6)
    assertEquals(20, Count(0, 1, A))
    ns.bag.splitItems = { [A] = true }
    ns.SetOpt("merge", true)
    K.Run(0.6)
    assertEquals(20, Count(0, 1, A))
    K.CloseBag()
    With(A, { cls = 1 }, function()
      K.OpenBag()
      K.Run(0.6)
      assertEquals(20, Count(0, 1, A))
      K.CloseBag()
    end)
    K.OpenBag()
    K.Run(0.6)
    assertEquals(0, Count(0, 1))
  end)
end)

test("in the bank an item goes to the special bag of the bank", function()
  local tab = Enum.BagIndex.CharacterBankTab_2
  local size, content = SC_SIM.sizes[tab], SC_SIM.content[tab]
  With(A, { family = 32 }, function()
    Setup(32, 3)
    for slot in pairs(SC_SIM.content[BANK]) do SC_SIM.content[BANK][slot] = nil end
    SC_SIM.sizes[tab], SC_SIM.content[tab], SC_SIM.families[tab] = 6, {}, 32
    SC_SIM.content[BANK][3] = { id = A, count = 20 }
    A_Admin.FireEvent("BANKFRAME_OPENED")
    K.Run(0.8)
    local moved = Count(tab, 1, A)
    A_Admin.FireEvent("BANKFRAME_CLOSED")
    K.Run(0.3)
    SC_SIM.sizes[tab], SC_SIM.content[tab], SC_SIM.families[tab] = size, content, nil
    assertEquals(20, moved)
    assertEquals(0, InBag(SPECIAL, A))
  end)
end)

-- last: the refusal is remembered for the session
test("a refused move returns the item and is not tried again this session", function()
  With(B, { family = 32 }, function()
    Setup(32, 1)
    SC_SIM.content[0][1] = { id = B, count = 20 }
    local pickup, tries = C_Container.PickupContainerItem, 0
    C_Container.PickupContainerItem = function(bag, slot)
      if bag == SPECIAL and CursorHasItem() then tries = tries + 1; return end
      return pickup(bag, slot)
    end
    K.OpenBag()
    K.Run(0.8)
    K.CloseBag()
    K.OpenBag()
    K.Run(0.8)
    C_Container.PickupContainerItem = pickup
    assertEquals(1, tries)
    assertEquals(20, Count(0, 1, B))
    assertNil(GetCursorInfo())
  end)
end)
