-- An item carried by hand between the bank and the bag (a player's report of 2026-12-08, the view
-- «Shelves», two groups in one row): wherever in the other window it is let go - a «+», a group's name,
-- a cell with another item - it is put into that window and stands in its own group there; the window
-- asks nothing about groups and keeps no rule. A part of a stack (Shift-click) goes the same way.
local K = SC_KIT
local ns = K.NS()
local BANK = Enum.BagIndex.CharacterBankTab_1

-- The bag and the bank open in «Shelves», no reserve cells unless «reserve» (with them off the bank shows no
-- «+» at all, W:PaintSpare), the key held as the player holds it to see the names and the «+».
local function Open(reserve)
  local bag = K.Reset()
  ns.SetOpt("view", "shelves")
  ns.SetOpt("reserve", reserve == true)
  A_Admin.FireEvent("BANKFRAME_OPENED")
  K.Run(0.15)
  A_Admin.SetAltKeyDown(true)
  A_Admin.FireEvent("MODIFIER_STATE_CHANGED", "LALT", 1)
  return bag, ns.bank
end

local function Close()
  A_Admin.SetAltKeyDown(false)
  ClearCursor()
  StaticPopup_Hide("SHELFCONTROL_MOVE")
  A_Admin.FireEvent("BANKFRAME_CLOSED")
end

-- Runs the checks, closes the bank whatever they say, then tells their failure.
local function Check(fn)
  local ok, err = pcall(fn)
  Close()
  if not ok then error(err, 0) end
end

-- How many of an item the slots of a window hold.
local function Have(win, id)
  local n = 0
  for _, b in ipairs(win.opts.bags()) do
    for _, item in pairs(SC_SIM.content[b] or {}) do
      if item.id == id then n = n + item.count end
    end
  end
  return n
end

-- A stack of the bank whose item the bag has too, in a group that another group follows in its row
-- (the report: «Metal & Stone» with «Cloth» after it): its slot, item, group, and a cell of the bag
-- with another item of another group.
local function Pick(bag, minCount)
  local groupOf, last = {}, {}
  for _, h in pairs(K.Holders(bag)) do
    if not h.cell.pinned then
      groupOf[h.cell.itemID] = h.cell.group
      local _, y = h:GetCenter()
      local row = math.floor(y + 0.5)
      if not last[row] or h:GetLeft() > last[row]:GetLeft() then last[row] = h end
    end
  end
  local lastGroup = {}
  for _, h in pairs(last) do lastGroup[h.cell.group] = true end
  for slot = 1, SC_SIM.sizes[BANK] do
    local item = SC_SIM.content[BANK][slot]
    local group = item and groupOf[item.id]
    if group and not lastGroup[group] and item.count >= (minCount or 1) then
      local other
      for _, h in pairs(K.Holders(bag)) do
        if h.cell.group ~= group and h.cell.itemID ~= item.id and not h.cell.pinned then other = h; break end
      end
      return slot, item.id, group, other
    end
  end
  error("the stand has no item for this case", 2)
end

-- After a drop: nothing on the cursor, no question, no rule; «moved» of the item left the bank and are in
-- the bag, every cell of the item in the bag stands in the item's group.
local function Landed(bag, bank, id, group, inBag, inBank, moved)
  assertNil(GetCursorInfo())
  assertNil(K.Question())
  assertNil(ShelfControlDB.rules[id])
  assertEquals(inBank - moved, Have(bank, id))
  assertEquals(inBag + moved, Have(bag, id))
  local cells = 0
  for _, h in pairs(K.Holders(bag)) do
    if h.cell.itemID == id then
      cells = cells + 1
      assertEquals(group, h.cell.group)
    end
  end
  assertTrue(cells > 0)
end

local function Try(target, part, reserve)
  local bag, bank = Open(reserve)
  Check(function()
    local slot, id, group, other = Pick(bag)
    if part then                                   -- a stack big enough to take a part of
      SC_SIM.content[BANK][slot].count = part + 4
      A_Admin.FireEvent("PLAYERBANKSLOTS_CHANGED")
      K.Run(0.15)
    end
    local inBag, inBank = Have(bag, id), Have(bank, id)
    local count = SC_SIM.content[BANK][slot].count
    K.Hold(BANK, slot, part)
    assertNotNil(GetCursorInfo())
    local frame = target(bag, group, other, id)
    assertNotNil(frame)
    K.DropOn(bag, frame)
    Landed(bag, bank, id, group, inBag, inBank, part or count)
  end)
end

local function Plus(bag) return K.Cell(bag, function(d) return d.kind == "reserve" and d.group ~= nil end) end
local function Name(bag, group) return K.Label(bag, group) end
local function OtherName(bag, group)
  for _, l in ipairs(bag.labels) do
    if l:IsVisible() and l.group and l.group ~= group then return l end
  end
end
local function Occupied(_, _, other) return other.button end
local function Same(bag, _, _, id)
  for _, h in pairs(K.Holders(bag)) do
    if h.cell.itemID == id then return h.button end
  end
end

test("from the bank onto a «+» of the bag: the item is in the bag, in its own group, nothing is asked", function()
  Try(Plus, nil, true)
end)

test("from the bank onto the name of its group in the bag (another group follows in the row)", function()
  Try(Name)
end)

test("from the bank onto the name of another group: still its own group, no question", function()
  Try(OtherName)
end)

test("from the bank onto a cell with another item: no swap, the item goes to a free slot of the bag", function()
  local bag, bank = Open()
  Check(function()
    local slot, id, group, other = Pick(bag)
    local ob, os, oid = other:GetID(), other.button:GetID(), other.cell.itemID
    local inBag, inBank = Have(bag, id), Have(bank, id)
    local count = SC_SIM.content[BANK][slot].count
    K.Hold(BANK, slot)
    -- the frame that takes the drop lies over the game's button and its overlay, and only over the groups
    assertTrue(bag.catcher:IsVisible())
    assertTrue(bag.catcher:GetFrameLevel() > other.overlay:GetFrameLevel())
    assertFalse(bank.catcher:IsVisible())
    K.DropOn(bag, other.button)
    assertFalse(bag.catcher:IsVisible())
    assertEquals(oid, SC_SIM.content[ob][os].id)          -- the other item stayed where it was
    assertNil(SC_SIM.content[BANK][slot])
    Landed(bag, bank, id, group, inBag, inBank, count)
  end)
end)

test("from the bank onto a stack of the same item: the two stack, as in the game", function()
  local bag, bank = Open()
  Check(function()
    local slot, id, group = Pick(bag)
    local same = Same(bag, nil, nil, id)
    local sb, ss = same:GetParent():GetID(), same:GetID()
    local before = SC_SIM.content[sb][ss].count
    local count = SC_SIM.content[BANK][slot].count
    local inBag, inBank = Have(bag, id), Have(bank, id)
    K.Hold(BANK, slot)
    K.DropOn(bag, same)
    assertEquals(before + count, SC_SIM.content[sb][ss].count)
    Landed(bag, bank, id, group, inBag, inBank, count)
  end)
end)

test("a part of a stack (Shift-click) from the bank onto a «+»", function() Try(Plus, 1, true) end)
test("a part of a stack (Shift-click) from the bank onto a group's name", function() Try(Name, 1) end)
test("a part of a stack (Shift-click) from the bank onto a cell with another item", function() Try(Occupied, 1) end)

test("back from the bag into the bank: onto a name and onto a cell with another item", function()
  for _, onName in ipairs({ true, false }) do
    local bag, bank = Open()
    Check(function()
      local _, b, s, id = K.ItemOf(bag, "cloth")
      assertNotNil(id)
      local count = SC_SIM.content[b][s].count
      local inBag, inBank = Have(bag, id), Have(bank, id)
      local target
      if onName then
        for _, l in ipairs(bank.labels) do
          if l:IsVisible() and l.group then target = l; break end
        end
      else
        for _, h in pairs(K.Holders(bank)) do
          if h.cell.itemID ~= id then target = h.button; break end
        end
      end
      assertNotNil(target)
      K.Hold(b, s)
      K.DropOn(bank, target)
      assertNil(GetCursorInfo())
      assertNil(K.Question())
      assertNil(ShelfControlDB.rules[id])
      assertNil(SC_SIM.content[b][s])
      assertEquals(inBag - count, Have(bag, id))
      assertEquals(inBank + count, Have(bank, id))
    end)
  end
end)

test("an item of the same window is not caught: its drop on a name still asks about the group", function()
  local bag = Open()
  Check(function()
    local _, b, s, id = K.ItemOf(bag, "alchemy")
    K.Hold(b, s)
    assertFalse(bag.catcher ~= nil and bag.catcher:IsVisible())
    K.DropOn(bag, K.Label(bag, "vendor"))
    assertNotNil(K.Question())
    assertEquals(id, SC_SIM.content[b][s].id)
  end)
end)

test("the bag has no room: the item stays on the cursor and in the bank", function()
  local bag = Open()
  Check(function()
    local slot = Pick(bag)
    for _, bg in ipairs(bag.opts.bags()) do
      for i = 1, SC_SIM.sizes[bg] or 0 do
        SC_SIM.content[bg][i] = SC_SIM.content[bg][i] or { id = 7146, count = 1 }
      end
    end
    A_Admin.FireEvent("BAG_UPDATE_DELAYED")
    K.Run(0.15)
    local other
    for _, h in pairs(K.Holders(bag)) do
      if h.cell.itemID == 7146 then other = h; break end
    end
    assertNotNil(other)
    K.Hold(BANK, slot)
    K.DropOn(bag, other.button)
    assertNotNil(GetCursorInfo())
    assertNotNil(SC_SIM.content[BANK][slot])
    assertEquals(7146, SC_SIM.content[other:GetID()][other.button:GetID()].id)
  end)
end)

test("everything like it sent to another group: the chat says what moved and where it is taken back", function()
  local bag = K.Reset()
  local _, b, s, id = K.ItemOf(bag, "alchemy")
  local said
  local print = ns.Print
  ns.Print = function(msg) said = msg end
  C_Container.PickupContainerItem(b, s)
  K.Label(bag, "vendor"):Click()
  local ok, err = pcall(function()
    local asked = K.Question()
    assertNotNil(asked)
    local text = (asked.GetTextFontString and asked:GetTextFontString() or asked.Text or asked.text):GetText()
    assertNotNil(text:find(ns.L.MOVE_ONE, 1, true))       -- the question says what each answer moves
    assertNotNil(text:find(ns.L.MOVE_ALL, 1, true))
    K.Answer("all")
    assertNil(ShelfControlDB.rules[id])
    assertEquals("vendor", K.Holders(bag)[b .. ":" .. s].cell.group)
    assertNotNil(said)
    assertNotNil(said:find(ns.Groups.GroupName("vendor"), 1, true))
    assertNotNil(said:find(ns.L.SET_TAB_GROUPS, 1, true))  -- where it is taken back: the tab, the list
    assertNotNil(said:find(ns.L.SET_CATCHES, 1, true))
  end)
  ns.Print = print
  if not ok then error(err, 0) end
end)
