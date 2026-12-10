-- The settings mode on the bag itself (Settings\Live*.lua): the gear enters and leaves it, the pointer picks
-- a part of the bag, the panel beside the bag shows that part's settings, a setting changes the bag at once.
local K = SC_KIT
local ns = K.NS()
local T = ns.L
local Live = ns.Live

local function Enter()
  K.Reset()
  local gear = ns.bag.settingsButton
  gear:GetScript("OnClick")(gear, "LeftButton")
  K.Run(0.1)
  return Live.panel
end

-- The middle of a frame, as the pointer's place.
local function Mid(f)
  local l, b, r, t = Live.Box(f)
  return (l + r) / 2, (b + t) / 2
end

local function Row(label)
  for _, row in ipairs(Live.panel.page.rows) do
    if row.d.label == label then return row end
  end
  error("no row " .. label, 2)
end

local function Click(f, mouse) f:GetScript("OnClick")(f, mouse or "LeftButton") end

test("the gear enters the mode and leaves it; the bag stays open", function()
  local p = Enter()
  assertTrue(Live.on)
  assertTrue(p:IsShown())
  assertTrue(ns.bag.frame.liveOverlay:IsShown())
  assertNil(Live.part)
  assertTrue(K.HasText(p, T.LIVE_HINT))
  Click(ns.bag.settingsButton)
  assertFalse(Live.on)
  assertFalse(p:IsShown())
  assertFalse(ns.bag.frame.liveOverlay:IsShown())
  assertTrue(ShelfControlBag:IsShown())
end)

-- What a fight does to the mode is in 21_live_bank.lua.
test("closing the bag leaves the mode", function()
  local p = Enter()
  K.CloseBag()
  assertFalse(Live.on)
  assertFalse(p:IsShown())
end)

test("the pointer over the bag names the part under it", function()
  Enter()
  local win = ns.bag
  local function Zone(f) local z = Live.ZoneAt(Mid(f)); return z and z.part end
  assertEquals("window", Zone(win.frame.title))
  assertEquals("money", Zone(win.footer))
  assertEquals("pins", Zone(win.pinsFrame))
  assertEquals("groups", Zone(win.labels[1]))
  local _, holder = next(K.Holders(win))
  assertEquals("cells", Zone(holder))
  assertNil(Live.ZoneAt(-50, -50))
  -- hovering outlines the part and names it at the pointer
  Live.HoverAt(Mid(win.labels[1]))
  local o = win.frame.liveOverlay
  assertTrue(o.tag:IsShown())
  assertTrue(o.rings[1]:IsShown())
  assertEquals(T.F("LIVE_TAG_GROUP", ns.Groups.GroupName(win.labels[1].group)), o.tag.text:GetText())
  Live.HoverAt(nil)
  assertFalse(o.tag:IsShown())
end)

test("a click on a part opens its settings in the panel; the path leads back", function()
  local p = Enter()
  local win = ns.bag
  local o = win.frame.liveOverlay
  Live.HoverAt(Mid(win.frame.title))
  Click(o)
  assertEquals("window", Live.part)
  assertTrue(K.HasText(p, T.OPT_SCALE))
  assertFalse(K.HasText(p, T.LIVE_HINT))
  assertEquals("/ " .. T.LIVE_PART_WINDOW, p.crumb:GetText())
  Click(p.all)
  assertNil(Live.part)
  assertTrue(K.HasText(p, T.LIVE_HINT))
end)

test("the list of the parts: every part is there and opens in the panel", function()
  local p = Enter()
  for _, part in ipairs(Live.PARTS) do assertTrue(K.HasText(p, T[part.name])) end
  for _, part in ipairs(Live.PARTS) do
    Live.Pick(part.id)
    assertEquals(part.id, Live.part)
    assertTrue(Live.on)
  end
  Live.Pick(nil)
end)

test("«Окно»: the scale and the background change the bag at once", function()
  Enter()
  Live.Pick("window")
  local frame = ns.bag.frame
  local was = frame:GetScale()
  local scale = Row("OPT_SCALE")
  scale.slider.onChange(1.2)
  assertEquals(1.2, ns.Opt("scale"))
  assertTrue(frame:GetScale() > was)
  assertEquals("1.20", scale.number:GetText())
  -- a typed number is brought into the limits and to the step
  scale.number.onCommit("0,87")
  assertEquals(0.85, ns.Opt("scale"))
  scale.number.onCommit("abc")
  assertEquals(0.85, ns.Opt("scale"))
  scale.number.onCommit("9")
  assertEquals(1.6, ns.Opt("scale"))
  Row("OPT_BG_OPACITY").slider.onChange(40)
  assertEquals(40, ns.Opt("bgOpacity"))
end)

test("«Окно»: the lock, the corner and the way back to the standard place", function()
  local p = Enter()
  Live.Pick("window")
  Click(Row("OPT_LOCK"))
  assertTrue(ns.IsLocked("bag"))
  -- a locked window is not dragged; the panel says why
  local o = ns.bag.frame.liveOverlay
  Live.HoverAt(Mid(ns.bag.frame.title))
  o:GetScript("OnDragStart")(o)
  assertFalse(ns.bag.moving and true or false)
  assertEquals(T.LIVE_LOCKED, p.status:GetText())
  Click(Row("OPT_LOCK"))
  assertFalse(ns.IsLocked("bag"))
  local anchor = Row("LIVE_ANCHOR")
  Click(anchor.drop)
  K.MenuRow("TOPLEFT"):Click()
  assertEquals("TOPLEFT", ns.Opt("anchor"))
  assertEquals(T.OPT_ANCHOR_TOPLEFT, anchor.drop.text:GetText())
  ns.db.pos.bag = { point = "CENTER", x = 0, y = 0 }
  Click(Row("OPT_POS_RESET").button)
  assertTrue(ns.db.pos.bag == nil or ns.db.pos.bag.point ~= "CENTER")
end)

test("right click on a setting puts its standard value back", function()
  Enter()
  Live.Pick("window")
  local row = Row("OPT_BG_OPACITY")
  Click(row, "RightButton")
  local same = K.MenuRows()[1]
  assertEquals(T.F("LIVE_RMB_ALREADY", tostring(ns.DEFAULTS.bgOpacity)), same.text)
  assertTrue(same.header)
  ns.SettingsKit.CloseMenu()
  row.slider.onChange(40)
  local lines = K.TooltipLines(function() row:GetScript("OnEnter")(row) end)
  assertEquals(T.F("LIVE_RMB_LINE", tostring(ns.DEFAULTS.bgOpacity)), lines[#lines])
  Click(row, "RightButton")
  K.MenuRow("default"):Click()
  assertEquals(ns.DEFAULTS.bgOpacity, ns.Opt("bgOpacity"))
end)

test("«Сбросить настройки окна» asks nothing and is undone by the same button", function()
  Enter()
  Live.Pick("window")
  ns.SetOpt("scale", 1.3)
  ns.SetOpt("bgOpacity", 30)
  Live.Refresh()
  local reset = Live.panel.page.rows[#Live.panel.page.rows].button
  assertEquals(T.LIVE_RESET_WINDOW, reset.text:GetText())
  Click(reset)
  assertEquals(ns.DEFAULTS.scale, ns.Opt("scale"))
  assertEquals(ns.DEFAULTS.bgOpacity, ns.Opt("bgOpacity"))
  assertEquals(T.LIVE_UNDO_RESET, reset.text:GetText())
  Click(reset)
  assertEquals(1.3, ns.Opt("scale"))
  assertEquals(30, ns.Opt("bgOpacity"))
  assertEquals(T.LIVE_RESET_WINDOW, reset.text:GetText())
end)

test("«Отменить изменения» is idle until something changes, asks, and puts everything back", function()
  local p = Enter()
  assertTrue(p.revert.off)
  Live.Pick("window")
  Row("OPT_SCALE").slider.onChange(1.25)
  Click(Row("OPT_LOCK"))
  ns.SetBagColor("herb", 1, 0, 0)
  Live.Refresh()
  assertFalse(p.revert.off)
  Click(p.revert)
  assertTrue(Live.ask:IsShown())
  Click(Live.ask.no)
  assertFalse(Live.ask:IsShown())
  assertEquals(1.25, ns.Opt("scale"))
  Click(p.revert)
  Click(Live.ask.yes)
  assertEquals(ns.DEFAULTS.scale, ns.Opt("scale"))
  assertFalse(ns.IsLocked("bag"))
  local r = ns.Style.BagColor("herb")
  assertEquals(ns.Style.BAG_COLORS.herb[1], r)
  assertTrue(p.revert.off)
  assertTrue(Live.on)
end)

test("«Цвета специальных сумок»: the switch dims the colours, a colour repaints the cells", function()
  K.Reset()
  K.CloseBag()
  SC_SIM.families[3] = 4
  SC_SIM.families[4] = 64
  K.OpenBag()
  Live.Enter()
  local p = Live.panel
  Live.Pick("special")
  assertFalse(K.HasText(p, T.LIVE_SPECIAL_NONE))
  local soul = Row("BAGTYPE_SOUL")
  assertFalse(soul:Off())
  -- hovering a colour outlines the cells of that bag
  soul:GetScript("OnEnter")(soul)
  assertEquals("special", Live.shown.part)
  assertTrue(#Live.shown.frames > 0)
  soul:GetScript("OnLeave")(soul)
  assertNil(Live.shown)
  soul:Set(0.1, 0.2, 0.3)
  local r, g, b = ns.Style.BagColor("soul")
  assertEquals(0.1, r)
  assertEquals(0.3, b)
  assertEquals("#c799ff", soul:DefaultText())
  Click(Row("LIVE_TINT"))
  assertFalse(ns.Opt("bagTint"))
  assertTrue(soul:Off())
  local lines = K.TooltipLines(function() soul:GetScript("OnEnter")(soul) end)
  assertEquals(T.LIVE_TINT_OFF, lines[#lines])
  Live.Pick(nil)
  local badge
  for _, row in ipairs(p.page.rows) do if row.d.part and row.d.part.id == "special" then badge = row.badge:GetText() end end
  assertEquals(T.LIVE_BADGE_OFF, badge)
end)

test("«Цвета специальных сумок» without a special bag says so", function()
  K.Reset()
  K.CloseBag()
  -- the stand's fifth bag is a special one: the bag without it
  local bags = ns.bag.opts.bags
  ns.bag.opts.bags = function() return { 0, 1, 2, 3, 4 } end
  K.OpenBag()
  Live.Enter()
  local p = Live.panel
  local badge
  for _, row in ipairs(p.page.rows) do if row.d.part and row.d.part.id == "special" then badge = row.badge:GetText() end end
  Live.Pick("special")
  local said = K.HasText(p, T.LIVE_SPECIAL_NONE)
  Live.Leave()
  K.CloseBag()
  ns.bag.opts.bags = bags
  assertEquals(T.LIVE_BADGE_NONE, badge)
  assertTrue(said)
end)

test("a click on an item in the mode uses nothing and says why", function()
  Enter()
  local o = ns.bag.frame.liveOverlay
  local _, holder = next(K.Holders(ns.bag))
  Live.HoverAt(Mid(holder))
  local said
  local fail = ns.Fail
  ns.Fail = function(text) said = text end
  Click(o, "RightButton")
  ns.Fail = fail
  assertEquals(T.LIVE_BADGE_TIP, said)
  assertNil(Live.part)
end)

test("Escape closes the list, then the question, then the mode", function()
  local p = Enter()
  Live.Pick("window")
  Row("OPT_SCALE").slider.onChange(1.2)
  Live.Refresh()
  Click(p.revert)
  assertTrue(Live.ask:IsShown())
  Live.Escape()
  assertFalse(Live.ask:IsShown())
  assertTrue(Live.on)
  Live.Escape()
  assertFalse(Live.on)
  assertTrue(ShelfControlBag:IsShown())
end)

test("where the panel stands: beside the fixed corner, else the other side, else over the bag", function()
  -- the bag at the right edge grows from its right corner: no room there, the panel goes left
  local x, y, how = Live.DockPlace(1500, 100, 1900, 800, "BOTTOMRIGHT", 1920, 1080, 360, 600)
  assertEquals("side", how)
  assertEquals(1500 - 16 - 360, x)
  assertEquals(100, y)
  -- room at the fixed corner's side: there
  x, y, how = Live.DockPlace(800, 100, 1200, 800, "BOTTOMRIGHT", 1920, 1080, 360, 600)
  assertEquals(1200 + 16, x)
  -- a top corner: level with the bag's top
  x, y, how = Live.DockPlace(800, 100, 1200, 800, "TOPLEFT", 1920, 1080, 360, 600)
  assertEquals(800 - 16 - 360, x)
  assertEquals(800 - 600, y)
  -- no room at either side: over the bag, at the screen's edge on the growing side
  x, y, how = Live.DockPlace(100, 100, 1900, 800, "BOTTOMRIGHT", 1920, 1080, 360, 600)
  assertEquals("over", how)
  assertEquals(0, x)
  -- never off the screen
  x, y = Live.DockPlace(800, 900, 1200, 1070, "BOTTOMLEFT", 1920, 1080, 360, 600)
  assertTrue(y + 600 <= 1080)
end)

test("a setting of the panel costs one drawing of the bag", function()
  Enter()
  Live.Pick("window")
  local draws = 0
  local draw = ns.bag.Draw
  ns.bag.Draw = function(...) draws = draws + 1; return draw(...) end
  Row("OPT_SCALE").slider.onChange(1.1)
  K.Run(0.1)
  ns.bag.Draw = draw
  assertTrue(draws <= 1)
end)

---------------------------------------------------------------- stage 2: the simple parts
local function ResetButton() return Live.panel.page.rows[#Live.panel.page.rows].button end

local function KeyRow(key)
  for _, row in ipairs(Live.panel.page.rows) do
    if row.d.key == key then return row end
  end
  error("no row " .. key, 2)
end

test("«Раскладка»: the view, the columns and the gap lay the open bag out anew at once; a view shows only its own rows", function()
  Enter()
  Live.Pick("layout")
  local collapsed, density, shelfDensity = KeyRow("shelfCollapsed"), KeyRow("density"), KeyRow("shelfDensity")
  assertFalse(collapsed:IsShown())
  assertTrue(density:IsShown())
  assertFalse(shelfDensity:IsShown())
  local view = Row("OPT_VIEW")
  assertEquals(T.OPT_VIEW_HEADERS, view.drop.text:GetText())
  Click(view.drop)
  K.MenuRow("shelves"):Click()
  assertEquals("shelves", ns.Opt("view"))
  assertEquals(T.OPT_VIEW_SHELVES, view.drop.text:GetText())
  assertTrue(collapsed:IsShown() and shelfDensity:IsShown())
  assertFalse(density:IsShown())
  Click(collapsed.drop)
  K.MenuRow("stay"):Click()
  assertEquals("stay", ns.Opt("shelfCollapsed"))
  Click(view.drop)
  K.MenuRow("headers"):Click()
  local wide = ns.bag.frame:GetWidth()
  Row("OPT_COLS").slider.onChange(8)
  assertEquals(8, ns.Opt("cols"))
  assertTrue(ns.bag.frame:GetWidth() < wide)
  local gap = KeyRow("groupGap")
  assertFalse(gap:IsShown())
  local spacing = KeyRow("groupSpacing")
  Click(spacing.drop)
  K.MenuRow("free"):Click()
  assertTrue(gap:IsShown())
  gap.slider.onChange(30)
  assertEquals(30, ns.Opt("groupGap"))
  assertTrue(Live.on)
end)

test("«Все числа» opens the numbers of the view; a number set by hand goes back to the density's own", function()
  Enter()
  Live.Pick("layout")
  local rowGap = KeyRow("rowGap")
  assertFalse(rowGap:IsShown())
  Click(Row("OPT_NUMBERS"))
  assertTrue(rowGap:IsShown())
  assertEquals(8, rowGap.d.get())
  local h = ns.bag.content:GetHeight()
  rowGap.slider.onChange(12)
  assertEquals(12, ns.Opt("rowGap"))
  assertTrue(ns.bag.content:GetHeight() > h)
  rowGap:Set(rowGap:Default())
  assertNil(ns.Opt("rowGap"))
  ns.SetOpt("density", "compact")
  Live.Refresh()
  assertEquals(6, rowGap.d.get())
  ns.SetOpt("density", "normal")
  Click(Row("OPT_NUMBERS"))
  assertFalse(rowGap:IsShown())
end)

test("«Сбросить настройки раскладки» puts them back and is undone by the same button", function()
  Enter()
  Live.Pick("layout")
  ns.SetOpt("view", "shelves")
  ns.SetOpt("shelfCollapsed", "stay")
  ns.SetOpt("cols", 9)
  ns.SetOpt("groupGap", 22)
  Live.Refresh()
  local reset = ResetButton()
  assertEquals(T.LIVE_RESET_LAYOUT, reset.text:GetText())
  Click(reset)
  for _, k in ipairs({ "view", "shelfCollapsed", "cols", "groupGap" }) do assertEquals(ns.DEFAULTS[k], ns.Opt(k)) end
  Click(reset)
  assertEquals("shelves", ns.Opt("view"))
  assertEquals("stay", ns.Opt("shelfCollapsed"))
  assertEquals(9, ns.Opt("cols"))
  assertEquals(22, ns.Opt("groupGap"))
end)

local function PartRow(id)
  for _, row in ipairs(Live.panel.page.rows) do if row.d.part and row.d.part.id == id then return row end end
end

test("«Закреплённое»: the switch takes the strip away; the list says it is off and the bag has no such part", function()
  Enter()
  local x, y = Mid(ns.bag.pinsFrame)
  assertEquals("pins", Live.ZoneAt(x, y).part)
  assertEquals("", PartRow("pins").badge:GetText() or "")
  Live.Pick("pins")
  Click(Row("OPT_PINS"))
  assertFalse(ns.Opt("pins"))
  assertFalse(ns.bag.pinsFrame:IsShown())
  assertEquals(0, #Live.PartFrames("pins"))
  local reset = ResetButton()
  assertEquals(T.LIVE_RESET_PINS, reset.text:GetText())
  Live.Pick(nil)
  assertEquals(T.LIVE_BADGE_OFF, PartRow("pins").badge:GetText())
  Live.Pick("pins")
  Click(ResetButton())
  assertTrue(ns.Opt("pins"))
  assertTrue(ns.bag.pinsFrame:IsShown())
  Click(ResetButton())
  assertFalse(ns.Opt("pins"))
end)

-- The first shown item of the bag that stands in a group (pinned: on the strip «Закреплённое»).
local function Holder(pinned)
  for _, h in ipairs(ns.bag.pool) do
    if h:IsShown() and h.cell and (h.cell.pinned and true or false) == pinned and (pinned or h.cell.group) then return h end
  end
end

test("«Ячейки»: a click on an item offers the way to its group; a pinned item and the list do not", function()
  Enter()
  local o = ns.bag.frame.liveOverlay
  local h = Holder(false)
  Live.HoverAt(Mid(h))
  Click(o)
  assertEquals("cells", Live.part)
  local open = Row("LIVE_OPEN_GROUP")
  assertTrue(open:IsShown())
  assertEquals(T.F("LIVE_OPEN_GROUP", ns.Groups.GroupName(h.cell.group)), open.button.text:GetText())
  Click(open.button)
  assertEquals("groups", Live.part)
  assertEquals(h.cell.group, Live.sub.group)
  Live.HoverAt(Mid(Holder(true)))
  Click(o)
  assertEquals("cells", Live.part)
  assertFalse(Row("LIVE_OPEN_GROUP"):IsShown())
  Live.Pick(nil)
  Live.Pick("cells")
  assertFalse(Row("LIVE_OPEN_GROUP"):IsShown())
end)

test("«Ячейки»: the sizes change the bag at once, the sample cell glows while new items do", function()
  Enter()
  Live.Pick("cells")
  local was = Holder(false):GetWidth()
  Row("OPT_CELL").slider.onChange(44)
  assertEquals(44, ns.Opt("cell"))
  assertTrue(Holder(false):GetWidth() > was)
  Row("OPT_COUNT_SIZE").slider.onChange(18)
  assertEquals(18, ns.Opt("countSize"))
  Click(Row("OPT_MERGE"))
  assertFalse(ns.Opt("merge"))
  local new = Row("OPT_NEW")
  assertTrue(new.sample.glow:IsShown())
  Click(new)
  assertFalse(ns.Opt("newItems"))
  assertFalse(new.sample.glow:IsShown())
  local reset = ResetButton()
  assertEquals(T.LIVE_RESET_CELLS, reset.text:GetText())
  Click(reset)
  for _, k in ipairs({ "cell", "countSize", "merge", "newItems" }) do assertEquals(ns.DEFAULTS[k], ns.Opt(k)) end
  Click(reset)
  assertEquals(44, ns.Opt("cell"))
  assertFalse(ns.Opt("newItems"))
end)

-- The cells of the free slots that «Свободные ячейки» covers now.
local function FreeCells()
  local n = 0
  for _, f in ipairs(Live.PartFrames("free")) do if f.data then n = n + 1 end end
  return n
end

test("«Свободные ячейки»: every free slot as a cell, the «+» of the groups, the reset", function()
  Enter()
  Live.Pick("free")
  local few = FreeCells()
  assertTrue(few > 0)
  Click(Row("OPT_EMPTY_EACH"))
  assertTrue(ns.Opt("emptyEach"))
  assertTrue(FreeCells() > few)
  Click(Row("OPT_RESERVE"))
  assertFalse(ns.Opt("reserve"))
  local reset = ResetButton()
  assertEquals(T.LIVE_RESET_FREE, reset.text:GetText())
  Click(reset)
  assertFalse(ns.Opt("emptyEach"))
  assertTrue(ns.Opt("reserve"))
  assertEquals(few, FreeCells())
  Click(reset)
  assertTrue(ns.Opt("emptyEach"))
  assertFalse(ns.Opt("reserve"))
end)

-- A cell of the block «Empty» and the frame it stands in: the strip «Pinned» or the bag's body.
local function EmptyCell()
  for _, f in ipairs(Live.PartFrames("free")) do
    if f.data and f.data.kind == "empty" then return f end
  end
end

test("«Свободные ячейки»: «Где» puts the block into «Pinned» or the body; with every slot shown it is off", function()
  Enter()
  Live.Pick("free")
  local where = Row("OPT_EMPTY_CORNER")
  assertEquals("TOPRIGHT", ns.Opt("emptyCorner"))
  local cell = EmptyCell()
  assertEquals(ns.bag.pinsFrame, cell:GetParent())
  assertEquals("free", Live.ZoneAt(Mid(cell)).part)
  Click(where.box.squares.BOTTOMLEFT)
  assertEquals("BOTTOMLEFT", ns.Opt("emptyCorner"))
  cell = EmptyCell()
  assertTrue(cell:GetParent() ~= ns.bag.pinsFrame)
  assertEquals("free", Live.ZoneAt(Mid(cell)).part)
  Click(Row("OPT_EMPTY_INLINE"))
  assertFalse(ns.Opt("emptyInline"))
  Click(Row("OPT_EMPTY_EACH"))
  assertTrue(where:Off())
  assertTrue(Row("OPT_EMPTY_INLINE"):Off())
  Click(where.box.squares.TOPLEFT)
  assertEquals("BOTTOMLEFT", ns.Opt("emptyCorner"))
  Click(ResetButton())
  assertEquals("TOPRIGHT", ns.Opt("emptyCorner"))
  assertTrue(ns.Opt("emptyInline"))
  assertFalse(ns.Opt("emptyEach"))
  assertEquals(ns.bag.pinsFrame, EmptyCell():GetParent())
end)

test("a full bag keeps the cell of the free slots, and it still leads to «Свободные ячейки»", function()
  K.Reset()
  local id = SC_SIM_BAGDATA.slots[1].id
  for bag = 0, Enum.BagIndex.ReagentBag do
    for slot = 1, SC_SIM.sizes[bag] or 0 do
      if not SC_SIM.content[bag][slot] then SC_SIM.content[bag][slot] = { id = id, count = 1 } end
    end
  end
  K.CloseBag()
  K.OpenBag()
  Live.Enter()
  local cell
  for _, f in ipairs(Live.PartFrames("free")) do if f.data then cell = cell or f end end
  assertNotNil(cell)
  assertEquals("free", Live.ZoneAt(Mid(cell)).part)
  SC_SIM.Restore()
  K.Reset()
end)

test("«Деньги и валюты»: the list ticks currencies and stays open, the button counts them, the reset", function()
  Enter()
  ns.cdb.currencies = { 1792, 3402 }
  ns.OnSettingChanged("currencies")
  local x, y = Mid(ns.bag.footer)
  assertEquals("money", Live.ZoneAt(x, y).part)
  Live.Pick("money")
  Click(Row("OPT_FOOTER_MONEY"))
  assertFalse(ns.Opt("footerMoney"))
  local curr = Row("OPT_CURRENCIES")
  local was = #ns.Style.CurrencyList()
  assertTrue(was > 0)
  assertEquals(T.F("LIVE_CURR_CHOSEN", was), curr.drop.text:GetText())
  Click(curr.drop)
  local rows = K.MenuRows()
  assertTrue(rows[1].header)
  assertTrue(rows[2].ticked)
  local id = rows[2].key
  K.MenuRow(id):Click()
  assertNotNil(K.MenuRows())
  assertFalse(ns.CurrencyShown(id))
  assertEquals(T.F("LIVE_CURR_CHOSEN", was - 1), curr.drop.text:GetText())
  for _, r in ipairs(K.MenuRows()) do if r.key and r.ticked then K.MenuRow(r.key):Click() end end
  assertEquals(T.LIVE_CURR_NONE, curr.drop.text:GetText())
  Click(curr.drop)
  assertNil(K.MenuRows())
  assertEquals("money", Live.ZoneAt(Mid(ns.bag.footer)).part)
  local reset = ResetButton()
  assertEquals(T.LIVE_RESET_MONEY, reset.text:GetText())
  Click(reset)
  assertTrue(ns.Opt("footerMoney"))
  assertNil(ns.cdb.currencies)
  Click(reset)
  assertFalse(ns.Opt("footerMoney"))
  assertEquals(0, #ns.cdb.currencies)
  ns.cdb.currencies = nil
end)

test("«Отменить изменения» puts the character's currencies back too", function()
  Enter()
  Live.Leave()
  ns.cdb.currencies = { 1792, 3402 }
  Live.Enter()
  Live.Pick("money")
  ns.SetCurrencyShown(1792, false)
  assertTrue(Live.Changed())
  Live.Revert()
  assertEquals(2, #ns.cdb.currencies)
  assertFalse(Live.Changed())
  ns.cdb.currencies = nil
end)
