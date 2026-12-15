-- A part split off a stack in the bag (the game's Shift-click; a player's report of 2026-12-15: «there is
-- nowhere to put the split part»). Let go on a «+», a group's name, a section header or the ground of the
-- window it goes into a free slot - no question, no move, not back onto its stack - and it keeps a cell
-- of its own while the bag is open, also while the bag merges stacks. A whole stack dropped on a name
-- still asks the question of a move.
local K = SC_KIT
local ns = K.NS()

-- How many slots of the bags hold the item, and how many of it they hold.
local function Have(id)
  local n, slots = 0, 0
  for b = 0, 4 do
    for _, item in pairs(SC_SIM.content[b] or {}) do
      if item.id == id then n = n + item.count; slots = slots + 1 end
    end
  end
  return n, slots
end

-- The shown cells of the item, by the number each shows.
local function Cells(bag, id)
  local list = {}
  for _, h in pairs(K.Holders(bag)) do
    if h.cell.itemID == id then list[#list + 1] = h.cell.stack.total or h.cell.stack.count end
  end
  table.sort(list)
  return list
end

-- A stack of the bag in one slot, not pinned, made 10: its bag, slot, item and group.
local function Source(bag)
  local keys = {}
  for key in pairs(K.Holders(bag)) do keys[#keys + 1] = key end
  table.sort(keys)
  for _, key in ipairs(keys) do
    local h = K.Holders(bag)[key]
    local b, s = h:GetID(), h.button:GetID()
    local it = SC_SIM.content[b] and SC_SIM.content[b][s]
    local _, slots = Have(it and it.id)
    if it and it.count >= 2 and slots == 1 and not h.cell.pinned and h.cell.group then
      it.count = 10
      A_Admin.FireEvent("BAG_UPDATE_DELAYED")
      K.Run(0.15)
      return b, s, it.id, h.cell.group
    end
  end
  error("the stand has no stack for this case", 2)
end

local function Plus(bag, group)
  return K.Cell(bag, function(d) return d.kind == "reserve" and d.group == group end)
end
local function OtherName(bag, group)
  for _, l in ipairs(bag.labels) do
    if l:IsVisible() and l.group and l.group ~= group then return l end
  end
end
local function AHeader(bag)
  for _, h in ipairs(bag.headers) do
    if h:IsVisible() and h.sec then return h end
  end
end
local function Ground(bag) return bag.content end

-- Split 3 of 10, let it go on what target(bag, group) gives: in a free slot, a cell of 3 beside one of 7.
local function Split(target, setup)
  local bag = K.Reset()
  if setup then setup(); K.Run(0.15) end
  local b, s, id, group = Source(bag)
  K.Hold(b, s, 3)
  assertNotNil(GetCursorInfo())
  local frame = target(bag, group)
  assertNotNil(frame)
  K.DropOn(bag, frame)
  assertNil(GetCursorInfo())
  assertNil(K.Question())
  assertNil(ShelfControlDB.rules[id])
  local n, slots = Have(id)
  assertEquals(10, n)
  assertEquals(2, slots)
  local cells = Cells(bag, id)
  assertEquals(2, #cells)
  assertEquals(3, cells[1])
  assertEquals(7, cells[2])
  return bag, id
end

test("a split part let go on the «+» of its group lies in a free slot, a cell of its own in the merging bag", function()
  Split(Plus)
end)

test("a split part let go on the name of another group: a free slot, no question, no move", function()
  Split(OtherName)
end)

test("a split part let go on a section header: a free slot", function()
  Split(AHeader)
end)

test("a split part let go on the ground of the bag: a free slot", function()
  Split(Ground)
end)

test("«Shelves»: a split part on the «+» lies in a free slot, a cell of its own", function()
  Split(Plus, function() ns.SetOpt("view", "shelves") end)
end)

test("every stack apart: the split part has its own cell as before", function()
  Split(Plus, function() ns.SetOpt("merge", false) end)
end)

test("the bag closed and opened again: the split part is one cell with its stack again", function()
  local bag, id = Split(Plus)
  A_Admin.FireEvent("BAG_UPDATE_DELAYED")
  K.Run(0.8)
  local _, before = Have(id)
  assertEquals(2, before)
  K.CloseBag()
  K.OpenBag()
  K.Run(0.8)
  local _, after = Have(id)
  assertEquals(1, after)
  local cells = Cells(bag, id)
  assertEquals(1, #cells)
  assertEquals(10, cells[1])
end)

test("a whole stack picked up as usual and let go on another group's name still asks what moves", function()
  local bag = K.Reset()
  local b, s, id, group = Source(bag)
  K.Hold(b, s)
  K.DropOn(bag, OtherName(bag, group))
  assertNotNil(K.Question())
  assertNil(GetCursorInfo())
  local _, slots = Have(id)
  assertEquals(1, slots)
  K.Answer("cancel")
end)

test("a split part with no free slot in the bag: the bag says so and the part stays on the cursor", function()
  local bag = K.Reset()
  local b, s, id, group = Source(bag)
  for bb = 0, 4 do
    for sl = 1, SC_SIM.sizes[bb] or 0 do
      if not SC_SIM.content[bb][sl] then SC_SIM.content[bb][sl] = { id = 6948, count = 1 } end
    end
  end
  A_Admin.FireEvent("BAG_UPDATE_DELAYED")
  K.Run(0.15)
  local said = #SC_SIM.errors
  K.Hold(b, s, 3)
  K.DropOn(bag, Plus(bag, group))
  assertNotNil(GetCursorInfo())
  assertNil(K.Question())
  assertTrue(#SC_SIM.errors > said)
  ClearCursor()
end)
