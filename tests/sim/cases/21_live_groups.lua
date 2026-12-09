-- «Группы» in the settings mode (Settings\LiveGroups.lua, LiveGroupRows.lua): the list of sections and
-- groups, the page of a group and of a section, a new group and section, the order by dragging in the
-- panel and on the bag, an item let go over a group's name, the two resets.
local K = SC_KIT
local ns = K.NS()
local T = ns.L
local Live = ns.Live
local G = ns.Groups

local function Enter()
  K.Reset()
  local gear = ns.bag.settingsButton
  gear:GetScript("OnClick")(gear, "LeftButton")
  K.Run(0.1)
  return Live.panel
end

local function Mid(f)
  local l, b, r, t = Live.Box(f)
  return (l + r) / 2, (b + t) / 2
end

local function Click(f, mouse) f:GetScript("OnClick")(f, mouse or "LeftButton") end

-- The row of the open page: by its label, or the n-th of a kind.
local function Row(label)
  for _, row in ipairs(Live.panel.page.rows) do
    if row.d.label == label then return row end
  end
  error("no row " .. label, 2)
end
local function Kind(kind, n)
  local seen = 0
  for _, row in ipairs(Live.panel.page.rows) do
    if row.d.kind == kind then
      seen = seen + 1
      if seen == (n or 1) then return row end
    end
  end
  error("no row of kind " .. kind, 2)
end

-- The line of the list with this key ("g:potions", "s:<section>").
local function Line(list, key)
  for _, f in ipairs(list.lines) do
    if f:IsShown() and f.key == key then return f end
  end
end

local function Order(section) return table.concat(ns.SectionGroups(section), ",") end

-- Two groups shown side by side in one section on the bag: the section, the first and the second.
local function TwoGroups()
  for _, sec in ipairs(ns.SectionOrder()) do
    local shown = {}
    for _, g in ipairs(ns.SectionGroups(sec)) do
      if K.Label(ns.bag, g) then shown[#shown + 1] = g end
    end
    if #shown >= 2 then return sec, shown[1], shown[2] end
  end
  error("no section shows two groups", 2)
end

test("«Группы»: a click on a group's name or a section's header opens its page", function()
  local p = Enter()
  local win, o = ns.bag, ns.bag.frame.liveOverlay
  local sec, g1 = TwoGroups()
  Live.HoverAt(Mid(K.Label(win, g1)))
  Click(o)
  assertEquals("groups", Live.part)
  assertEquals(g1, Live.sub.group)
  assertTrue(K.HasText(p, T.F("OPT_GROUP_TITLE", G.GroupName(g1))))
  assertEquals("/ " .. G.GroupName(g1), p.crumb:GetText())
  Live.HoverAt(Mid(K.Header(win, sec)))
  Click(o)
  assertEquals(sec, Live.sub.section)
  assertTrue(K.HasText(p, T.F("OPT_SECTION_TITLE", G.SectionName(sec))))
end)

test("«Группы»: the list names every section and group; a line opens its page", function()
  Enter()
  Live.Pick("groups")
  local list = Kind("glist")
  for _, sec in ipairs(ns.SectionOrder()) do
    assertNotNil(Line(list, "s:" .. sec), sec)
  end
  local sec, g1 = TwoGroups()
  local f = Line(list, "g:" .. g1)
  assertEquals(G.GroupName(g1), f.text:GetText())
  Click(f)
  assertEquals(g1, Live.sub.group)
  Live.Pick("groups")
  Click(Line(Kind("glist"), "s:" .. sec))
  assertEquals(sec, Live.sub.section)
end)

test("«Группы»: the switch of a line hides the group, and the bag draws no frame for it", function()
  Enter()
  Live.Pick("groups")
  local _, g1 = TwoGroups()
  Click(Line(Kind("glist"), "g:" .. g1).toggle)
  assertFalse(G.IsOn(g1))
  assertNil(K.Label(ns.bag, g1))
  assertEquals(0, #Live.GroupBoxes({ group = g1 }))
  -- its page says where its items are now
  Live.Pick("groups", { group = g1 })
  assertTrue(K.HasText(Live.panel, T.F("LIVE_G_NOW_IN", G.GroupName(G.Resolve(g1)))))
end)

test("«Группы»: a group's page renames it; a taken name is refused; the words count at once", function()
  Enter()
  local _, g1, g2 = TwoGroups()
  Live.Pick("groups", { group = g1 })
  local name = Row("OPT_NAME")
  name.box:SetFocus()
  K.Type(name.box, G.GroupName(g2))
  assertEquals(T.OPT_NAME_TAKEN, name.err:GetText())
  K.Type(name.box, "Банки")
  assertEquals("", name.err:GetText())
  name.box.onCommit("Банки")
  name.box:ClearFocus()
  assertEquals("Банки", G.GroupName(g1))
  -- the words: the counter follows the typing
  local words = Row("OPT_WORDS")
  local counter = Kind("counter")
  local before = counter.now:GetText()
  words.box:SetFocus()
  K.Type(words.box, "zzzz-nothing")
  words.box:ClearFocus()
  K.Run(0.1)
  assertEquals("zzzz-nothing", table.concat(G.WordsOf(g1), ","))
  assertNotNil(before)
  assertNotNil(counter.now:GetText())
end)

test("«Группы»: a rule taken from another group comes back by its cross", function()
  Enter()
  local _, g1, g2 = TwoGroups()
  local key = ns.RuleRows(g2)[1] and ns.RuleRows(g2)[1].key
  assertNotNil(key, "the second group has a rule")
  Live.Pick("groups", { group = g1 })
  ns.MoveRule(key, g2, g1)
  Live.Refresh()
  local rules = Kind("rules")
  local line
  for _, f in ipairs(rules.lines) do if f:IsShown() and f.key == key then line = f end end
  assertNotNil(line)
  assertTrue(line.back:IsShown())
  Click(line.back)
  -- the change lights the open group's items for a moment and dims the rest of the bag
  assertEquals(g1, ns.bag.flashGroup)
  K.Run(2)
  assertNil(ns.bag.flashGroup)
  for _, r in ipairs(ns.RuleRows(g2)) do if r.key == key then line = nil end end
  assertNil(line, "the rule is back in its group")
end)

test("«Группы»: an item moved by hand is listed on its group's page and goes back by its cross", function()
  Enter()
  local _, g1, g2 = TwoGroups()
  local _, _, _, id = K.ItemOf(ns.bag, g2)
  ns.SetItemGroup(id, g1)
  Live.Pick("groups", { group = g1 })
  local items = Kind("items")
  local line
  for _, f in ipairs(items.lines) do if f:IsShown() and f.key == id then line = f end end
  assertNotNil(line)
  Click(line.back)
  assertNil(ns.db.rules[id])
end)

test("«Группы»: a new group: a taken name is refused, a free one opens its page; it can be deleted", function()
  Enter()
  Live.Pick("groups")
  local pair = Kind("pair")
  Click(pair.buttons[2])
  local d = Live.dialog
  assertTrue(d:IsVisible())
  local _, g1 = TwoGroups()
  K.Type(d.box, G.GroupName(g1))
  assertEquals(T.OPT_NAME_TAKEN, d.err:GetText())
  Click(d.yes)
  assertTrue(d:IsVisible())
  K.Type(d.box, "Мои камни")
  Click(d.yes)
  assertFalse(d:IsVisible())
  local id = Live.sub.group
  assertTrue(G.IsCustom(id))
  assertEquals("Мои камни", G.GroupName(id))
  local del = Row("OPT_GROUP_DELETE")
  assertTrue(del:IsShown())
  Click(del.button)
  Click(d.yes)
  assertNil(Live.sub.group)
  assertFalse(G.IsCustom(id) and G.GroupName(id) == "Мои камни")
end)

test("«Группы»: a new section opens its page; «каждая группа с новой строки» waits in «Полки»", function()
  Enter()
  Live.Pick("groups")
  local pair = Kind("pair")
  Click(pair.buttons[1])
  local d = Live.dialog
  K.Type(d.box, "Склад")
  Click(d.yes)
  local sec = Live.sub.section
  assertEquals("Склад", G.SectionName(sec))
  -- an empty section: no switches, only a new group and the delete
  assertTrue(Row("OPT_SECTION_DELETE"):IsShown())
  assertFalse(Row("OPT_SHOW"):IsShown())
  Click(Row("OPT_SECTION_DELETE").button)
  Click(d.yes)
  assertNil(Live.sub)
  -- a built-in section in «Полки»
  local s2 = TwoGroups()
  ns.SetOpt("view", "shelves")
  Live.Pick("groups", { section = s2 })
  local rows = Row("OPT_OWN_ROWS")
  assertTrue(rows:IsShown())
  assertTrue(rows:Off())
  local was = ns.SectionRows(s2)
  Click(rows)
  assertEquals(was, ns.SectionRows(s2))
end)

test("«Группы»: a group dragged in the list goes over the one it is let go on", function()
  Enter()
  Live.Pick("groups")
  local sec, g1, g2 = TwoGroups()
  local list = Kind("glist")
  local a, b = Line(list, "g:" .. g1), Line(list, "g:" .. g2)
  local before = Order(sec)
  a:GetScript("OnDragStart")(a, "LeftButton")
  A_Admin.SetMouseOverFrame(b)
  a:GetScript("OnDragStop")(a)
  A_Admin.SetMouseOverFrame(nil)
  assertNotEquals(before, Order(sec))
end)

test("«Группы»: on the bag in the mode a name dragged onto another moves the group at once", function()
  Enter()
  local win, o = ns.bag, ns.bag.frame.liveOverlay
  local sec, g1, g2 = TwoGroups()
  local before = Order(sec)
  Live.HoverAt(Mid(K.Label(win, g1)))
  o:GetScript("OnDragStart")(o, "LeftButton")
  assertNotNil(win.orderDrag)
  A_Admin.SetMouseOverFrame(K.Label(win, g2))
  o:GetScript("OnDragStop")(o)
  A_Admin.SetMouseOverFrame(nil)
  assertNil(win.orderDrag)
  assertNotEquals(before, Order(sec))
  K.Run(0.1)
  -- the bag is laid anew at once: the moved name now stands after the other
  local l1, l2 = K.Label(win, g1), K.Label(win, g2)
  local x1, y1 = Mid(l1)
  local x2, y2 = Mid(l2)
  assertTrue(y1 < y2 - 1 or (math.abs(y1 - y2) <= 1 and x1 > x2))
end)

test("«Группы»: an item let go over another group's name asks; one moves it, a pinned one is refused", function()
  Enter()
  local win = ns.bag
  local _, g1, g2 = TwoGroups()
  local h, bag, slot, id = K.ItemOf(win, g2)
  local cursor = GetCursorPosition
  local ok, err = pcall(function()
    GetCursorPosition = function() return Mid(K.Label(win, g1)) end
    K.Hold(bag, slot)
    assertTrue(Live.DropItem())
    local d = Live.dialog
    assertTrue(d:IsVisible())
    assertTrue(d.alt:IsVisible())
    assertEquals(T.F("LIVE_G_MOVE_ASK", ns.ItemName(id), G.GroupName(g1)), d.text:GetText())
    Click(d.yes)
    assertEquals(g1, ns.db.rules[id])
    -- a pinned carry is refused
    K.Hold(bag, slot)
    Live.carry = { pinned = true }
    Live.DropItem()
    assertEquals(T.LIVE_G_DROP_PINNED, Live.status)
    assertTrue(K.HasText(Live.panel, T.LIVE_G_DROP_PINNED))
    assertFalse(Live.dialog:IsVisible())
  end)
  GetCursorPosition = cursor
  ClearCursor()
  if not ok then error(err, 0) end
end)

test("«Группы»: the two resets ask first, then bring back the order and the rules; «Отменить» brings back the rules", function()
  Enter()
  local sec, g1, g2 = TwoGroups()
  local before = Order(sec)
  ns.MoveInOrder("group", g2, g1)
  local _, _, _, id = K.ItemOf(ns.bag, g2)
  ns.SetItemGroup(id, g1)
  Live.Pick("groups")
  Click(Row("OPT_ORDER_RESET").button)
  local d = Live.dialog
  assertTrue(d:IsVisible())
  Click(d.yes)
  assertEquals(before, Order(sec))
  Click(Row("OPT_RULES_RESET").button)
  Click(d.yes)
  assertNil(ns.db.rules[id])
  -- the mode's «Отменить» brings back what was before it was entered
  Live.Leave()
  Enter()
  ns.SetItemGroup(id, g1)
  Live.Revert()
  assertNil(ns.db.rules[id])
end)
