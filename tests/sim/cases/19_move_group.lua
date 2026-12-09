-- A whole group between the bags and the bank by one click (Features\MoveGroup.lua): while the bank is
-- open the player's key turns the «+» of a group that holds something into the exchange button, a click on
-- it moves the group. With the «+» cells off the bank shows no «+» at all: under the key the name of every
-- group that holds something carries the exchange badge, a click on the name moves it. Not tried in the game: the stand's
-- server moves a stack at once and locks a slot only under the cursor.
local K = SC_KIT
local ns = K.NS()
local T = ns.L

local function Key(down)
  A_Admin.SetAltKeyDown(down)
  A_Admin.FireEvent("MODIFIER_STATE_CHANGED", "LALT", down and 1 or 0)
end

local function Events()
  for _, e in ipairs({ "ITEM_LOCK_CHANGED", "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED" }) do A_Admin.FireEvent(e) end
  K.Run(0.15)
end

local function Open(view, reserve)
  local bag = K.Reset()
  if view then ns.SetOpt("view", view) end
  if reserve == false then ns.SetOpt("reserve", false) end
  A_Admin.FireEvent("BANKFRAME_OPENED")
  K.Run(0.15)
  return bag, ns.bank
end

-- Runs the checks, lets the key go and closes the bank whatever they say, then tells their failure.
local function Check(fn)
  local ok, err = pcall(fn)
  Key(false)
  ClearCursor()
  if ns.bankOpen then A_Admin.FireEvent("BANKFRAME_CLOSED") end
  K.Run(0.3)
  if not ok then error(err, 0) end
end

-- The stacks of a group a window holds now (the pinned ones are not the group's).
local function Stacks(win, group)
  win:Scan()
  local n = 0
  for _, st in ipairs(win.stacks) do
    if st.group == group and not win:IsPinned(st.itemID) then n = n + 1 end
  end
  return n
end

-- The «+» of a group (its reserve cell or the spare one), shown now.
local function Plus(win, group)
  return K.Cell(win, function(d) return d.kind == "reserve" and d.group == group end)
end

-- A group of a window with a «+» and at least «least» stacks; the one with the most of them.
local function Group(win, least)
  local best, most
  for _, c in ipairs(win.cells) do
    local d = c:IsVisible() and c.data
    if d and d.kind == "reserve" and d.group then
      local n = Stacks(win, d.group)
      if n >= (least or 2) and (not most or n > most) then best, most = d.group, n end
    end
  end
  if not best then error("the stand has no group for this case", 2) end
  return best, most
end

-- Leaves a window «keep» free slots: the rest is taken by an item of the window itself.
local function Fill(win, keep)
  local id
  for _, st in ipairs(win.stacks) do id = st.itemID end
  local n = 0
  for _, b in ipairs(win.opts.bags()) do
    for slot = 1, SC_SIM.sizes[b] or 0 do
      if not SC_SIM.content[b][slot] then
        n = n + 1
        if n > keep then SC_SIM.content[b][slot] = { id = id, count = 1 } end
      end
    end
  end
  Events()
end

local function Click(cell) cell:GetScript("OnClick")(cell, "LeftButton") end
local function IsSwap(cell) return cell.swap:IsShown() and not cell.plus:IsShown() end
local function IsPlus(cell) return cell.plus:IsShown() and not cell.swap:IsShown() end

-- The spare «+» of a window: how many are shown, how many there are.
local function Spares(win)
  local shown, all = 0, 0
  for _, c in ipairs(win.cells) do
    if c.data and c.data.spare then
      all = all + 1
      if c:IsVisible() then shown = shown + 1 end
    end
  end
  return shown, all
end

-- The groups of a window that hold something, and those whose name (a label, a tag, the header of a
-- section of one group) shows the exchange badge now.
local function Badges(win)
  local full, badged = {}, {}
  for _, cell in ipairs(win.lay.cells) do
    if cell.state == "item" and not cell.pinned then full[cell.group] = true end
  end
  for _, b in ipairs(win.labels) do
    if b:IsVisible() and b.swap:IsShown() then badged[b.group] = true end
  end
  for _, h in ipairs(win.headers) do
    if h:IsVisible() and h.swap:IsShown() then badged[h.sec.groups[1]] = true end
  end
  return full, badged
end

local function Count(set)
  local n = 0
  for _ in pairs(set) do n = n + 1 end
  return n
end

for _, view in ipairs({ "shelves", "standard" }) do
  test(view .. ": the «+» cells off, the bank open - no «+» at all; the key down - every group that holds something has the badge on its name", function()
    local bag = K.Reset()
    ns.SetOpt("view", view)
    ns.SetOpt("reserve", false)
    A_Admin.FireEvent("BANKFRAME_OPENED")
    K.Run(0.15)
    Check(function()
      for _, win in ipairs({ bag, ns.bank }) do
        assertEquals(0, (Spares(win)))
        local _, badged = Badges(win)
        assertEquals(0, Count(badged))
      end
      Key(true)
      for _, win in ipairs({ bag, ns.bank }) do
        assertEquals(0, (Spares(win)))
        local full, badged = Badges(win)
        assertTrue(Count(full) > 0)
        for group in pairs(full) do assertTrue(badged[group] == true, tostring(group)) end
        for group in pairs(badged) do assertTrue(full[group] == true, tostring(group)) end
      end
      Key(false)
      for _, win in ipairs({ bag, ns.bank }) do
        local _, badged = Badges(win)
        assertEquals(0, Count(badged))
      end
      assertFalse(ns.Opt("reserve"))
    end)
    assertFalse(ns.Opt("reserve"))
    assertEquals(0, (Spares(bag)))
  end)

  test(view .. ": the «+» cells off, the bank open - the key + a click on a group's name moves the group to the bank", function()
    local bag, bank = Open(view, false)
    Check(function()
      local full = Badges(bag)
      local group, n
      for g in pairs(full) do
        local k = Stacks(bag, g)
        if not n or k > n then group, n = g, k end
      end
      local there = Stacks(bank, group)
      Key(true)
      local name
      for _, b in ipairs(bag.labels) do
        if b:IsVisible() and b.group == group and b.swap:IsShown() then name = b end
      end
      for _, h in ipairs(bag.headers) do
        if h:IsVisible() and h.swap:IsShown() and h.sec.groups[1] == group then name = h end
      end
      assertNotNil(name)
      name:GetScript("OnClick")(name, "LeftButton")
      K.Run(0.15 * (n + 3))
      Events()
      assertEquals(0, Stacks(bag, group))
      assertEquals(there + n, Stacks(bank, group))
    end)
  end)

  test(view .. ": the key down - the «+» of a group with items is the exchange button at once, up - a «+» again; an empty group keeps its «+»", function()
    local bag, bank = Open(view)
    Check(function()
      for _, win in ipairs({ bag, bank }) do
        local cell = Plus(win, (Group(win, 1)))
        assertTrue(IsPlus(cell))
        Key(true)
        assertTrue(IsSwap(cell))
        Key(false)
        assertTrue(IsPlus(cell))
      end
      -- one button in both windows, the game's own, as large as the cell (smaller it looks soft)
      Key(true)
      local a, b = Plus(bag, (Group(bag, 1))), Plus(bank, (Group(bank, 1)))
      assertEquals("Garr_SwapIcon", a.swap:GetAtlas())
      assertEquals(a.swap:GetAtlas(), b.swap:GetAtlas())
      assertEquals(a:GetWidth(), a.swap:GetWidth())
      local empty = K.Cell(bag, function(d) return d.kind == "reserve" and d.group and Stacks(bag, d.group) == 0 end)
      assertNotNil(empty)
      assertTrue(IsPlus(empty))
      local said, chat = #SC_SIM.errors, #SC_SIM.chat
      Click(empty)
      K.Run(0.5)
      assertEquals(said, #SC_SIM.errors)
      assertEquals(chat, #SC_SIM.chat)
    end)
  end)

  test(view .. ": a click on the exchange button moves the whole group to the bank, and from the bank back", function()
    local bag, bank = Open(view)
    Check(function()
      local group, n = Group(bag)
      local there = Stacks(bank, group)
      local chat = #SC_SIM.chat
      Key(true)
      Click(Plus(bag, group))
      K.Run(0.15 * (n + 3))
      Events()
      assertEquals(0, Stacks(bag, group))
      assertEquals(there + n, Stacks(bank, group))
      assertNil(GetCursorInfo())
      local cell = Plus(bank, group)
      assertNotNil(cell)
      assertTrue(IsSwap(cell))
      Click(cell)
      K.Run(0.15 * (there + n + 3))
      Events()
      assertEquals(0, Stacks(bank, group))
      assertEquals(there + n, Stacks(bag, group))
      assertEquals(chat, #SC_SIM.chat)      -- all of it moved: nothing to say
    end)
  end)
end

test("the exchange button says what a click does: to the bank in the bag, to the bags in the bank; a «+» says nothing", function()
  local bag, bank = Open("shelves")
  -- the names lie over the cells under the key: the rows do not open, the «+» stays under the pointer
  ns.SetOpt("altTags", "overlay")
  Check(function()
    for win, text in pairs({ [bag] = T.CLICK_TO_BANK, [bank] = T.CLICK_TO_BAGS }) do
      local cell = Plus(win, (Group(win, 1)))
      A_Admin.SetMouseOverFrame(cell)
      local lines = K.TooltipLines(function() cell:GetScript("OnEnter")(cell) end)
      assertEquals(0, #lines)
      lines = K.TooltipLines(function() Key(true) end)
      assertEquals(text, lines[#lines])
      Key(false)
      cell:GetScript("OnLeave")(cell)
      A_Admin.SetMouseOverFrame(nil)
    end
  end)
end)

test("no room for all: what fits is moved, one line in chat says how many; a second click while it runs starts nothing", function()
  local bag, bank = Open("shelves")
  Check(function()
    Fill(bank, 2)
    local group, n = Group(bag, 3)
    local chat = #SC_SIM.chat
    Key(true)
    Click(Plus(bag, group))
    Click(Plus(bag, group))
    K.Run(0.15 * (n + 4))
    Events()
    assertEquals(n - 2, Stacks(bag, group))
    assertEquals(chat + 1, #SC_SIM.chat)
    assertNotNil(SC_SIM.chat[#SC_SIM.chat]:find(T.F("ST_MOVE_FULL", 2, n), 1, true))
    assertNil(GetCursorInfo())
  end)
end)

test("a locked stack is left and counted as not moved, the rest goes", function()
  local bag = Open("shelves")
  Check(function()
    local group, n = Group(bag, 3)
    local _, b, s = K.ItemOf(bag, group)
    local real = C_Container.GetContainerItemInfo
    C_Container.GetContainerItemInfo = function(bg, sl)
      local info = real(bg, sl)
      if info and bg == b and sl == s then info.isLocked = true end
      return info
    end
    local chat = #SC_SIM.chat
    Key(true)
    local ok, err = pcall(function()
      Click(Plus(bag, group))
      K.Run(0.15 * (n + 4))
    end)
    C_Container.GetContainerItemInfo = real
    if not ok then error(err, 0) end
    Events()
    assertEquals(1, Stacks(bag, group))
    assertNotNil(SC_SIM.content[b][s])
    assertEquals(chat + 1, #SC_SIM.chat)
    assertNotNil(SC_SIM.chat[#SC_SIM.chat]:find(T.F("ST_MOVE_PART", n - 1, n), 1, true))
  end)
end)

test("the bank closed in the middle: the move stops, one line says how many went, the next opening starts clean", function()
  local bag = Open("shelves")
  local group, n = Group(bag, 3)
  local chat = #SC_SIM.chat
  Check(function()
    Key(true)
    Click(Plus(bag, group))
    K.Run(0.15)
    A_Admin.FireEvent("BANKFRAME_CLOSED")
    K.Run(0.15 * (n + 4))
  end)
  local left = Stacks(bag, group)
  assertTrue(left > 0 and left < n)
  assertEquals(chat + 1, #SC_SIM.chat)
  assertNotNil(SC_SIM.chat[#SC_SIM.chat]:find(T.F("ST_MOVE_BANK_CLOSED", n - left, n), 1, true))
  assertNil(GetCursorInfo())
  -- nothing of the stopped move runs on at the next opening
  A_Admin.FireEvent("BANKFRAME_OPENED")
  K.Run(0.15 * (n + 4))
  Check(function() assertEquals(left, Stacks(bag, group)) end)
end)

test("the only free slot is in a profession bag: a stack that bag does not take is not put there", function()
  local bag, bank = Open("shelves")
  Check(function()
    Fill(bank, 1)
    local at
    for _, b in ipairs(bank.opts.bags()) do
      for slot = 1, SC_SIM.sizes[b] or 0 do
        if not SC_SIM.content[b][slot] then at = { b, slot } end
      end
    end
    local was = SC_SIM.families[at[1]]
    SC_SIM.families[at[1]] = 32
    Events()
    local group, n = Group(bag, 2)
    local chat = #SC_SIM.chat
    Key(true)
    local ok, err = pcall(function()
      Click(Plus(bag, group))
      K.Run(0.15 * (n + 4))
    end)
    SC_SIM.families[at[1]] = was
    if not ok then error(err, 0) end
    Events()
    assertNil(SC_SIM.content[at[1]][at[2]])
    assertEquals(n, Stacks(bag, group))
    assertEquals(chat + 1, #SC_SIM.chat)
    assertNotNil(SC_SIM.chat[#SC_SIM.chat]:find(T.F("ST_MOVE_FULL", 0, n), 1, true))
  end)
end)
