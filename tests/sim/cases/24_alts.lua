-- The other characters and the bank away from the banker (Game\Snapshot.lua, Features\Alts.lua): what is
-- written of this character, the window of another character's bags, this character's bank where no
-- banker is, a bank never seen, «Забыть персонажа», the menu of the portrait, how many each character has
-- of an item and the gold of all of them (with the key held).
local K = SC_KIT
local ns = K.NS()
local T = ns.L
local Snap, Alts = ns.Snapshot, ns.Alts

local ALT = K.JAINA
local Jaina, FirstItem = K.AltJaina, K.FirstItem

-- How many items a part of a record holds, all stacks together.
local function Held(bags)
  local n = 0
  for _, b in pairs(bags) do
    for slot = 1, b.size do if type(b[slot]) == "table" then n = n + (b[slot].n or 1) end end
  end
  return n
end

-- As a new player has it (K.Reset): nobody else, the own bank never seen.
local Start = K.Reset

local function Shown(f) return f and f:IsShown() or false end

-- The item buttons of a snapshot window on screen (its cells are the game's plain item buttons).
local function Items(win)
  local list = {}
  for _, h in ipairs(win.pool) do
    if h:IsVisible() and h.button and h.button:IsVisible() then list[#list + 1] = h.button end
  end
  return list
end
local function Text(fs) return fs and fs:GetText() or "" end

-- A stand-in of the game's menu description: what Alts.FillMenu puts into it.
local function Recorder()
  local function Node(text)
    local n = { text = text, rows = {} }
    function n:CreateButton(t, fn)
      local c = Node(t)
      c.fn = fn
      table.insert(self.rows, c)
      return c
    end
    function n:CreateDivider() table.insert(self.rows, { divider = true }) end
    function n:CreateTitle(t) table.insert(self.rows, { title = t }) end
    return n
  end
  return Node(nil)
end

---------------------------------------------------------------- writing
test("this character is written at login: its bags, its money, its class and level", function()
  Start()
  local c = Snap.Get(Snap.Me())
  assertTrue(c ~= nil)
  assertEquals(Snap.FullName(), c.name)
  assertEquals(GetMoney(), c.money)
  assertEquals(select(2, UnitClass("player")), c.class)
  assertTrue(type(c.bagsAt) == "number")
  local _, id = FirstItem()
  assertTrue(id ~= nil)
end)

test("the bank is written at the banker and kept when he is gone", function()
  Start()
  assertEquals(nil, Snap.Get(Snap.Me()).bankAt)
  A_Admin.FireEvent("BANKFRAME_OPENED")
  K.Run(0.1)
  local c = Snap.Get(Snap.Me())
  assertTrue(type(c.bankAt) == "number")
  assertTrue(next(c.bank) ~= nil)
  A_Admin.FireEvent("BANKFRAME_CLOSED")
  K.Run(0.1)
  assertTrue(next(Snap.Get(Snap.Me()).bank) ~= nil)
end)

---------------------------------------------------------------- another character's bags
test("another character's bags: a muted window of its own, not live, the live bag closed", function()
  Start()
  Jaina()
  Alts.Show(ALT, "bags")
  K.Run(0.1)
  local win = (Alts.Windows())
  assertTrue(Shown(win.frame))
  assertFalse(Shown(ShelfControlBag))
  local f = win.frame
  assertTrue(Text(f.title):find("Jaina", 1, true) ~= nil)
  assertTrue(Text(f.title):find(T.F("ALT_BAG_TITLE", ""), 1, true) ~= nil)
  assertTrue(Text(f.slotCount):find(T.F("AGE_HOURS", 2), 1, true) ~= nil)
  assertTrue(Text(win.footer.money):find("123", 1, true) ~= nil)
  assertEquals(T.F("ALT_SEARCH", "Jaina"), Text(win.searchBox.Instructions))
  -- the items are there, faded
  local buttons = Items(win)
  assertTrue(#buttons > 0)
  for _, b in ipairs(buttons) do
    if b:IsVisible() and b.icon then assertTrue(math.abs(b.icon:GetAlpha() - 0.6) < 0.01) end
  end
  -- nothing to put things into: no «+», no swap cell, no spare
  local bad = {}
  for _, c in ipairs(win.cells) do
    local d = c:IsVisible() and c.data
    if d and (d.kind == "reserve" or d.kind == "swap" or d.spare) then
      bad[#bad + 1] = tostring(d.kind) .. ":" .. tostring(d.group) .. ":" .. tostring(d.spare) .. ":" .. tostring(d.state)
        .. ":plus=" .. tostring(c.plus and c.plus:IsShown()) .. ":swap=" .. tostring(c.swap and c.swap:IsShown())
    end
  end
  assertEquals("", table.concat(bad, " "))
  -- only the bank and the keys
  assertEquals(win.bankButton, win.buttons[1])
  for _, b in ipairs(win.buttons) do assertTrue(b == win.bankButton or b == win.keysButton) end
  assertFalse(win:PinsOn())
end)

test("the live bag takes the place of another character's bags", function()
  Start()
  Jaina()
  Alts.Show(ALT, "bags")
  K.Run(0.1)
  local win = (Alts.Windows())
  K.OpenBag()
  K.Run(0.1)
  assertTrue(Shown(ShelfControlBag))
  assertFalse(Shown(win.frame))
end)

test("another character's bags open in a fight", function()
  Start()
  Jaina()
  A_Admin.SetInCombat(true)
  Alts.Show(ALT, "bags")
  K.Run(0.1)
  local win = (Alts.Windows())
  assertTrue(Shown(win.frame))
  assertTrue(#Items(win) > 0)
  A_Admin.SetInCombat(false)
end)

test("an item of another character: no menu and nothing moved on a click, a link with Shift", function()
  Start()
  Jaina()
  Alts.Show(ALT, "bags")
  K.Run(0.1)
  local win = (Alts.Windows())
  local btn = Items(win)[1]
  local before = Held(Snap.Get(ALT).bags)
  btn:Click("LeftButton")
  btn:Click("RightButton")
  K.Run(0.1)
  assertEquals(nil, GetCursorInfo())
  assertEquals(nil, ns.SettingsKit.MenuOwner())
  assertEquals(before, Held(Snap.Get(ALT).bags))
  local linked
  local real = HandleModifiedItemClick
  HandleModifiedItemClick = function(link) linked = link end
  A_Admin.SetShiftKeyDown(true)
  local ok, err = pcall(function() btn:Click("LeftButton") end)
  A_Admin.SetShiftKeyDown(false)
  HandleModifiedItemClick = real
  assertTrue(ok, tostring(err))
  assertTrue(linked ~= nil)
end)

---------------------------------------------------------------- the bank away
test("the chest is the first round button of the bag", function()
  local bag = Start()
  assertEquals(bag.bankButton, bag.buttons[1])
end)

test("this character's bank away from the banker: as it was, until the banker opens the live one", function()
  local bag = Start()
  A_Admin.FireEvent("BANKFRAME_OPENED")
  K.Run(0.1)
  A_Admin.FireEvent("BANKFRAME_CLOSED")
  K.Run(0.1)
  K.OpenBag()
  bag.bankButton:Click()
  K.Run(0.1)
  local _, bank = Alts.Windows()
  assertTrue(Shown(bank.frame))
  assertEquals(T.BANK_TITLE, Text(bank.frame.title))
  assertTrue(Text(bank.frame.slotCount):find(T.AGE_NOW, 1, true) ~= nil)
  assertTrue(#Items(bank) > 0)
  -- the chest again: closed
  bag.bankButton:Click()
  K.Run(0.1)
  assertFalse(Shown(bank.frame))
  -- the live bank takes its place
  bag.bankButton:Click()
  K.Run(0.1)
  assertTrue(Shown(bank.frame))
  A_Admin.FireEvent("BANKFRAME_OPENED")
  K.Run(0.1)
  assertFalse(Shown(bank.frame))
  assertTrue(Shown(ns.bank.frame))
end)

test("a bank never seen: a narrow window with one sentence", function()
  local bag = Start()
  bag.bankButton:Click()
  K.Run(0.1)
  local _, bank, unseen = Alts.Windows()
  assertFalse(bank ~= nil and Shown(bank.frame))
  assertTrue(Shown(unseen))
  assertEquals(T.OWN_BANK_UNSEEN, Text(unseen.text))
  assertEquals(T.BANK_TITLE, Text(unseen.title))
  -- another character's
  Jaina(false)
  Alts.Show(ALT, "bank")
  K.Run(0.1)
  assertTrue(Shown(unseen))
  assertTrue(Text(unseen.text):find("Jaina", 1, true) ~= nil)
  assertTrue(Text(unseen.title):find("Jaina", 1, true) ~= nil)
end)

---------------------------------------------------------------- forgetting
test("«Забыть персонажа»: asks, then drops the record and closes its window; never this character", function()
  Start()
  Jaina()
  assertFalse(Snap.Forget(Snap.Me()))
  assertTrue(Snap.Get(Snap.Me()) ~= nil)
  Alts.Show(ALT, "bags")
  K.Run(0.1)
  local win = (Alts.Windows())
  Alts.AskForget(ALT)
  local d = StaticPopup_FindVisible("SHELFCONTROL_FORGET")
  assertTrue(d ~= nil)
  d.button2:Click()
  assertTrue(Snap.Get(ALT) ~= nil)
  Alts.AskForget(ALT)
  d = StaticPopup_FindVisible("SHELFCONTROL_FORGET")
  assertEquals(T.FORGET, d.button1:GetText())
  d.button1:Click()
  K.Run(0.1)
  assertEquals(nil, Snap.Get(ALT))
  assertFalse(Shown(win.frame))
end)

---------------------------------------------------------------- the menu
test("the menu of the portrait: this character ticked and first, the others with their part and «Забыть»", function()
  Start()
  Jaina()
  local root = Recorder()
  Alts.FillMenu(root, ns.bag)
  assertEquals(T.ALTS_TITLE, root.rows[1].title)
  local me, jaina = root.rows[2], root.rows[3]
  assertTrue(me.text:find("UI-CheckBox-Check", 1, true) ~= nil)
  assertEquals(0, #me.rows)
  assertTrue(jaina.text:find("Jaina", 1, true) ~= nil)
  assertTrue(jaina.text:find("42", 1, true) ~= nil)
  assertEquals(T.ALTS_INVENTORY, jaina.rows[1].text)
  assertEquals(T.ALTS_BANK, jaina.rows[2].text)
  assertTrue(jaina.rows[3].divider)
  assertEquals(T.ALTS_FORGET, jaina.rows[4].text)
  jaina.rows[2].fn()
  K.Run(0.1)
  local _, bank = Alts.Windows()
  assertTrue(Shown(bank.frame))
  assertEquals(ALT, bank.char)
end)

test("while the bag searches, the menu says how many each other character has", function()
  local bag = Start()
  Jaina()
  local _, id = FirstItem()
  local name = C_Item.GetItemInfo(id)
  K.Type(bag.searchBox, name)
  K.Run(0.1)
  local root = Recorder()
  Alts.FillMenu(root, bag)
  local jaina = root.rows[3]
  assertTrue(jaina.text:find("Jaina", 1, true) ~= nil)
  assertTrue(jaina.text:find("42", 1, true) == nil)
  assertTrue(jaina.text:match("|cffffffff(%d+)|r") ~= nil)
  K.Type(bag.searchBox, "")
end)

test("a click on the portrait opens the game's menu", function()
  local bag = Start()
  Jaina()
  bag.portraitButton:Click()
  K.Run(0.1)
  local open = Menu.GetManager():GetOpenMenu()
  assertTrue(open ~= nil and open:IsShown())
  Menu.GetManager():CloseMenus()
  K.Run(0.1)
end)

---------------------------------------------------------------- with the key
test("with the key, an item's tooltip says how many each character has", function()
  Start()
  Jaina()
  local _, id = FirstItem()
  local own = 0
  for _, e in ipairs(Snap.Counts(id)) do if e.me then own = e.bags + e.bank end end
  local lines = K.TooltipLines(function() ns.AddItemCounts(GameTooltip, id) end)
  assertEquals(3, #lines)
  assertTrue(lines[1]:find(Snap.FullName(), 1, true) ~= nil)
  assertTrue(lines[2]:find("Jaina", 1, true) ~= nil)
  assertTrue(lines[2]:find(T.F("COUNT_LINE", "", own + 3, 3), 1, true) ~= nil)
  assertEquals(T.F("COUNT_TOTAL", own + own + 3), lines[3])
end)

test("with the key, the money of the footer lists each character's gold and the total", function()
  local bag = Start()
  Jaina()
  local m = bag.goldFrame
  local left = {}
  local own, real = rawget(GameTooltip, "AddDoubleLine"), GameTooltip.AddDoubleLine
  rawset(GameTooltip, "AddDoubleLine", function(tip, a, ...)
    left[#left + 1] = a
    return real(tip, a, ...)
  end)
  m:GetScript("OnEnter")(m)
  local without = #left
  A_Admin.SetAltKeyDown(true)
  m:GetScript("OnEnter")(m)
  A_Admin.SetAltKeyDown(false)
  rawset(GameTooltip, "AddDoubleLine", own)
  GameTooltip:Hide()
  assertEquals(0, without)
  assertEquals(3, #left)
  assertEquals(Snap.FullName(), left[1])
  assertEquals("Jaina", left[2])
  assertEquals(T.GOLD_TOTAL, left[3])
end)
