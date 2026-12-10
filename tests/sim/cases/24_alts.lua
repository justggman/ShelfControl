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

-- A window's rectangle on screen (screen units) and whether two windows cover each other.
local function Box(f)
  local s = f:GetScale()
  return { l = f:GetLeft() * s, t = f:GetTop() * s, r = f:GetRight() * s, b = f:GetBottom() * s }
end
local function Covers(a, b)
  local x, y = Box(a), Box(b)
  return x.l < y.r - 0.5 and y.l < x.r - 0.5 and x.b < y.t - 0.5 and y.b < x.t - 0.5
end
-- Where the live bag stands when nothing is saved (Features\Bag.lua): the live bank kept there.
local BAG_PLACE = { point = "BOTTOMRIGHT", x = -80, y = 110 }

-- A drag of a window by the mouse to a spot (left and top edge, screen units): the game moves the frame
-- only when the add-on started the move.
local function DragTo(f, l, t)
  f:GetScript("OnDragStart")(f, "LeftButton")
  if (f.window and f.window.moving) or f.moving then
    local s = f:GetScale()
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l / s, t / s)
  end
  f:GetScript("OnDragStop")(f)
end
local function At(f, l, t)
  local b = Box(f)
  return math.abs(b.l - l) < 1 and math.abs(b.t - t) < 1
end

-- The icon of an item in a snapshot: as solid as a live one, darker (St.ShadeIcon).
local function Shaded(icon)
  local r, g, b = icon:GetVertexColor()
  return math.abs(icon:GetAlpha() - 1) < 0.01 and r < 0.75 and g < 0.75 and b < 0.75
end

-- The add-on's own errors written to the chat (ns.Safe) since the n-th line.
local function ChatErrors(n)
  local head, out = T.CHAT_ERROR:match("^(.-)%%s"), {}
  for i = n + 1, #SC_SIM.chat do
    if SC_SIM.chat[i]:find(head, 1, true) then out[#out + 1] = SC_SIM.chat[i] end
  end
  return table.concat(out, " | ")
end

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
test("another character's bags: a muted window of its own beside the live bag, which stays open", function()
  Start()
  Jaina()
  Alts.Show(ALT, "bags")
  K.Run(0.1)
  local win = (Alts.Windows())
  assertTrue(Shown(win.frame))
  assertTrue(Shown(ShelfControlBag))
  assertFalse(Covers(win.frame, ShelfControlBag))
  local f = win.frame
  assertTrue(Text(f.title):find("Jaina", 1, true) ~= nil)
  assertTrue(Text(f.title):find(T.F("ALT_BAG_TITLE", ""), 1, true) ~= nil)
  assertTrue(Text(f.slotCount):find(T.F("AGE_HOURS", 2), 1, true) ~= nil)
  assertTrue(Text(win.footer.money):find("123", 1, true) ~= nil)
  assertEquals(T.F("ALT_SEARCH", "Jaina"), Text(win.searchBox.Instructions))
  -- the items are there, darker than live ones; the window darker than the live bag, not see-through
  local buttons = Items(win)
  assertTrue(#buttons > 0)
  for _, b in ipairs(buttons) do
    if b:IsVisible() and b.icon then assertTrue(Shaded(b.icon)) end
  end
  for _, b in ipairs(Items(ns.bag)) do
    if b:IsVisible() and b.icon then assertFalse(Shaded(b.icon)) end
  end
  local live, muted = ShelfControlBag.bg, f.bg
  assertTrue(select(1, muted:GetVertexColor()) < select(1, live:GetVertexColor()) - 0.1)
  assertEquals(live:GetAlpha(), muted:GetAlpha())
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

test("a snapshot never lies on the live bag: kept where the bag stands, it moves off when the bag opens", function()
  Start()
  ns.db.pos.bank = BAG_PLACE          -- the live bank kept where the bag stands
  Jaina()
  K.CloseBag()
  Alts.Show(ALT, "bags")
  K.Run(0.1)
  local win = (Alts.Windows())
  K.OpenBag()
  K.Run(0.1)
  assertTrue(Shown(ShelfControlBag))
  assertTrue(Shown(win.frame))
  assertFalse(Covers(win.frame, ShelfControlBag))
  -- opened with the bag already there, the same
  win:Close()
  Alts.Show(ALT, "bags")
  K.Run(0.1)
  assertFalse(Covers(win.frame, ShelfControlBag))
end)

test("with the live bank open, a snapshot of a bank stands left of it", function()
  Start()
  ns.db.pos.bank = { point = "TOPRIGHT", x = -500, y = -60 }
  Jaina()
  A_Admin.FireEvent("BANKFRAME_OPENED")
  K.Run(0.1)
  Alts.Show(ALT, "bank")
  K.Run(0.1)
  local _, bank = Alts.Windows()
  assertTrue(Shown(ns.bank.frame))
  assertTrue(Shown(bank.frame))
  assertFalse(Covers(bank.frame, ns.bank.frame))
  assertFalse(Covers(bank.frame, ShelfControlBag))
  assertTrue(Box(bank.frame).r <= Box(ns.bank.frame).l + 0.5)
end)

test("one snapshot at a time: the one asked for takes the place of the one shown", function()
  Start()
  Jaina()
  K.AltBrann()
  Alts.Show(ALT, "bags")
  K.Run(0.1)
  local bags = (Alts.Windows())
  Alts.Show(ALT, "bank")
  K.Run(0.1)
  local _, bank = Alts.Windows()
  assertFalse(Shown(bags.frame))
  assertTrue(Shown(bank.frame))
  Alts.Show(K.BRANN, "bank")            -- his bank never seen
  K.Run(0.1)
  local _, _, unseen = Alts.Windows()
  assertFalse(Shown(bank.frame))
  assertTrue(Shown(unseen))
  assertFalse(Covers(unseen, ShelfControlBag))
  Alts.Show(ALT, "bags")
  K.Run(0.1)
  assertFalse(Shown(unseen))
  assertTrue(Shown(bags.frame))
end)

test("where a snapshot goes: the live bank's place, else beside the live windows", function()
  local bag = { l = 700, t = 300, r = 980, b = 50 }
  local l, t = Alts.PlaceOf(300, 200, 1000, 700, bag, nil, { point = "TOPLEFT", x = 40, y = -100 })
  assertEquals("40 600", l .. " " .. t)
  -- the bank's place is on the bag: left of the bag
  l, t = Alts.PlaceOf(300, 200, 1000, 700, bag, nil, { point = "BOTTOMRIGHT", x = -20, y = 50 })
  assertEquals("392 300", l .. " " .. t)
  -- the live bank open: left of it
  l, t = Alts.PlaceOf(300, 200, 1000, 700, bag, { l = 400, t = 650, r = 690, b = 300 }, { point = "TOPLEFT", x = 400, y = -50 })
  assertEquals("92 650", l .. " " .. t)
end)

test("a snapshot is dragged and keeps its own place; the lock of the live bag does not hold it", function()
  Start()
  Jaina()
  K.OpenBag()
  ns.bag:SetLocked(true)
  Alts.Show(ALT, "bags")
  K.Run(0.1)
  local win = (Alts.Windows())
  assertFalse(ns.IsLocked(win.placeKey))
  assertEquals(1, ns.bag.footer.lock.tex:GetAlpha())       -- the live bag shows its lock closed
  assertTrue(win.footer.lock.tex:GetAlpha() < 1)            -- the snapshot its own, open
  DragTo(win.frame, 200, 1150)
  assertTrue(At(win.frame, 200, 1150))
  assertEquals("altBag", win.placeKey)
  assertTrue(ns.db.pos.altBag ~= nil)
  assertEquals(nil, ns.db.pos.bag)
  assertTrue(ns.IsLocked("bag"))
  -- it stays there when the live bag closes and opens, and opens there again
  K.CloseBag()
  K.OpenBag()
  K.Run(0.1)
  assertTrue(At(win.frame, 200, 1150))
  win:Close()
  Alts.Show(ALT, "bags")
  K.Run(0.1)
  assertTrue(At(win.frame, 200, 1150))
end)

test("a snapshot's lock is its own: locked, it stays; the live bag still moves", function()
  Start()
  Jaina()
  K.OpenBag()
  Alts.Show(ALT, "bags")
  K.Run(0.1)
  local win = (Alts.Windows())
  local before = Box(win.frame)
  win.footer.lock:Click()
  assertTrue(ns.IsLocked("altBag"))
  assertFalse(ns.IsLocked("bag"))
  assertEquals(1, win.footer.lock.tex:GetAlpha())
  assertTrue(ns.bag.footer.lock.tex:GetAlpha() < 1)
  DragTo(win.frame, 100, 600)
  assertFalse(win.moving and true or false)
  assertTrue(At(win.frame, before.l, before.t))
  assertEquals(nil, ns.db.pos.altBag)
  DragTo(ShelfControlBag, 600, 1150)
  assertTrue(ns.db.pos.bag ~= nil)
  assertTrue(At(ShelfControlBag, 600, 1150))
end)

test("banks: the live bank and a bank snapshot have each their own place and lock; the bags' snapshot its own", function()
  Start()
  Jaina()
  A_Admin.FireEvent("BANKFRAME_OPENED")
  K.Run(0.1)
  ns.bank:SetLocked(true)                    -- the bank shares the bag's settings: the bag's lock
  Alts.Show(ALT, "bank")
  K.Run(0.1)
  local _, bank = Alts.Windows()
  assertEquals("altBank", bank.placeKey)
  assertFalse(ns.IsLocked("altBank"))
  local liveAt = Box(ns.bank.frame)
  DragTo(bank.frame, 150, 1100)
  assertTrue(At(bank.frame, 150, 1100))
  assertTrue(ns.db.pos.altBank ~= nil)
  assertTrue(At(ns.bank.frame, liveAt.l, liveAt.t))
  -- the bags' snapshot does not take the bank snapshot's place
  Alts.Show(ALT, "bags")
  K.Run(0.1)
  local bags = (Alts.Windows())
  assertEquals(nil, ns.db.pos.altBag)
  assertFalse(At(bags.frame, 150, 1100))
  -- the bank with settings of its own: its lock apart from the snapshot's
  ns.SetOpt("bankSame", false)
  ns.bank:SetLocked(false)
  bank.footer.lock:Click()
  assertTrue(ns.IsLocked("altBank"))
  assertFalse(ns.IsLocked("bank"))
  -- a bank never seen stands where the bank snapshot was put
  bank:Close()
  Jaina(false)
  Alts.Show(ALT, "bank")
  K.Run(0.1)
  local _, _, unseen = Alts.Windows()
  assertTrue(Shown(unseen))
  assertTrue(At(unseen, 150, 1100))
end)

test("the window of a bank never seen is dragged by the bank snapshot's place and lock", function()
  local bag = Start()
  bag.bankButton:Click()
  K.Run(0.1)
  local _, _, unseen = Alts.Windows()
  DragTo(unseen, 250, 600)
  assertTrue(At(unseen, 250, 600))
  assertTrue(ns.db.pos.altBank ~= nil)
  ns.SetLockedState("altBank", true)
  DragTo(unseen, 50, 500)
  assertTrue(At(unseen, 250, 600))
end)

test("every setting back to its default: the snapshots stand beside the live windows again, unlocked", function()
  Start()
  Jaina()
  K.OpenBag()
  Alts.Show(ALT, "bags")
  K.Run(0.1)
  local win = (Alts.Windows())
  DragTo(win.frame, 200, 1150)
  win.footer.lock:Click()
  ns.ResetSettings()
  K.Run(0.1)
  assertEquals(nil, ns.db.pos.altBag)
  assertFalse(ns.IsLocked("altBag"))
  assertFalse(At(win.frame, 200, 1150))
  assertFalse(Covers(win.frame, ShelfControlBag))
end)

test("asked in a fight, another character's bags open when it ends (cells are made out of combat)", function()
  Start()
  Jaina()
  local win = (Alts.Windows())
  A_Admin.SetInCombat(true)
  Alts.Show(ALT, "bags")
  K.Run(0.1)
  assertFalse(win ~= nil and Shown(win.frame))
  A_Admin.SetInCombat(false)
  A_Admin.FireEvent("PLAYER_REGEN_ENABLED")
  K.Run(0.1)
  win = (Alts.Windows())
  assertTrue(Shown(win.frame))
  assertTrue(#Items(win) > 0)
end)

test("the cells of a snapshot are made of what the game has: bags, keys and bank filled, no error", function()
  -- the stand fails a template the game lacks, as the game does
  local ok, err = pcall(CreateFrame, "Button", nil, UIParent, "ItemButtonTemplate")
  assertFalse(ok)
  assertTrue(tostring(err):find("Couldn't find inherited node", 1, true) ~= nil)
  Start()
  Jaina()
  local n = #SC_SIM.chat
  Alts.Show(ALT, "bags")
  K.Run(0.1)
  local win = (Alts.Windows())
  assertTrue(#Items(win) > 0)
  if win.keysButton then
    win.keysButton:Click()
    K.Run(0.1)
    local _, _, _, keys = Alts.Windows()
    assertTrue(Shown(keys))
    local shown = 0
    for _, h in ipairs(keys.buttons) do
      if h:IsVisible() and h.button:IsVisible() then
        shown = shown + 1
        assertTrue(Shaded(h.button.icon))
      end
    end
    assertEquals(#Snap.Read(ALT, "keys"), shown)
    -- a key says what it is (its own link, not a slot of the live bag)
    local first = keys.buttons[1] and keys.buttons[1].button
    if first and first:IsVisible() then
      first:GetScript("OnEnter")(first)
      assertTrue(GameTooltip:IsShown())
      assertEquals(first, GameTooltip:GetOwner())
      first:UpdateTooltip()
      assertTrue(GameTooltip:IsShown())
      first:GetScript("OnLeave")(first)
    end
  end
  Alts.Show(ALT, "bank")
  K.Run(0.1)
  local _, bank = Alts.Windows()
  assertTrue(#Items(bank) > 0)
  assertEquals("", ChatErrors(n))
end)

test("a bank written with no tab in it is a bank never seen", function()
  Start()
  local c = Jaina()
  c.bank = {}
  Alts.Show(ALT, "bank")
  K.Run(0.1)
  local _, bank, unseen = Alts.Windows()
  assertFalse(bank ~= nil and Shown(bank.frame))
  assertTrue(Shown(unseen))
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
