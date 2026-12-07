-- The add-on's own settings window (Settings\Window.lua), as the player uses it: opened by the slash
-- command, its tabs, a switch, the column of «Groups», the two questions it asks. What the pages hold is
-- 12_settings_pages.lua; here only that the window shows them and that its controls reach the settings.
local K = SC_KIT
local ns = K.NS()
local G, T = ns.Groups, ns.L

local function Open(id)
  K.Reset()
  ns.OpenSettings(id)
  K.Run()
  return ShelfControlSettings
end

-- The frames of the window that are on screen and pass fn.
local function Frames(win, fn)
  local list = {}
  K.Walk(win, function(f)
    if f:IsVisible() and fn(f) then list[#list + 1] = f end
  end)
  return list
end

-- The row of a control on the page, by the control's text.
local function Half(win, text)
  return Frames(win, function(f) return f.control ~= nil and f.control.text == text end)[1]
end

-- The button of the window with this text on it (a tab, a quiet button, a row of the column).
local function Button(win, text)
  return Frames(win, function(f)
    return f:GetObjectType() == "Button" and f.text ~= nil and f.text.GetText ~= nil and f.text:GetText() == text
  end)[1]
end

test("the slash command opens the settings window on the page «Bag» and closes it; no other add-on is needed for it", function()
  K.Reset()
  assertNil(EllesmereUI)
  assertEquals("/shelf", SLASH_SHELFCONTROL1)
  SlashCmdList.SHELFCONTROL("")
  local win = ShelfControlSettings
  assertNotNil(win)
  assertTrue(win:IsShown())
  assertNotNil(K.HasText(win, T.OPT_ITEMS))
  assertNotNil(K.HasText(win, T.OPT_MERGE))
  assertEquals("Shelf Control", win.title:GetText())
  SlashCmdList.SHELFCONTROL("")
  assertFalse(win:IsShown())
end)

test("a tab shows its page; the column of sections and groups is there only on «Groups»", function()
  local win = Open("bag")
  assertFalse(win.nav:IsShown())
  Button(win, T.PAGE_BANK):Click()
  assertNotNil(K.HasText(win, T.OPT_BANK_OWN))
  assertNil(K.HasText(win, T.OPT_MERGE))
  assertFalse(win.nav:IsShown())
  Button(win, T.PAGE_GROUPS):Click()
  assertTrue(win.nav:IsShown())
  assertNotNil(K.HasText(win.nav, G.SectionName(ns.SectionOrder()[1])))
  assertNotNil(K.HasText(win, T.OPT_GROUP_ADD))
end)

test("a click on a switch changes the setting and the bag at once; an idle control does nothing and says why", function()
  local win = Open("bag")
  local merge = Half(win, T.OPT_MERGE)
  assertTrue(ns.Opt("merge"))
  merge:Click()
  assertFalse(ns.Opt("merge"))
  merge:Click()
  assertTrue(ns.Opt("merge"))
  -- the bank's anchor is idle until the bank has its own settings
  Button(win, T.PAGE_BANK):Click()
  local anchor = Half(win, T.OPT_ANCHOR)
  assertAlmostEquals(0.4, anchor:GetAlpha(), 0.01)
  local lines = K.TooltipLines(function() anchor:GetScript("OnEnter")(anchor) end)
  assertEquals(T.OPT_BANK_SYNCED, lines[1])
  anchor.drop:Click()
  assertNil(ns.SettingsKit.MenuOwner())
  Half(win, T.OPT_BANK_OWN):Click()
  assertFalse(ns.Opt("bankSame"))
  assertAlmostEquals(1, Half(win, T.OPT_ANCHOR):GetAlpha(), 0.01)
end)

test("a list opens under its button, a row of it is the new value, and a click outside closes it", function()
  local win = Open("bag")
  local key = Half(win, T.OPT_MOD)
  assertEquals("Alt", key.drop.text:GetText())
  key.drop:Click()
  assertEquals(key.drop, ns.SettingsKit.MenuOwner())
  local row = Frames(UIParent, function(f)
    return f:GetObjectType() == "Button" and f.row ~= nil and f.row.key == "CTRL"
  end)[1]
  assertNotNil(row)
  row:Click()
  assertNil(ns.SettingsKit.MenuOwner())
  assertEquals("CTRL", ns.Opt("modKey"))
  K.Run()
  assertEquals("Ctrl", Half(win, T.OPT_MOD).drop.text:GetText())
end)

test("a click on a row of the column makes the page about it: a section, then a group with what it takes", function()
  local win = Open("groups")
  local first = ns.SectionOrder()[1]
  assertNotNil(K.HasText(win.content, T.F("OPT_SECTION_TITLE", G.SectionName(first))))
  Button(win.nav, G.GroupName("herbs")):Click()
  K.Run()
  assertNotNil(K.HasText(win.content, T.F("OPT_GROUP_TITLE", G.GroupName("herbs"))))
  assertNotNil(K.HasText(win.content, T.F("OPT_GROUP_IN", G.SectionName(G.SectionOf("herbs")))))
  assertNotNil(K.HasText(win.content, T.OPT_RULES))
  assertNotNil(K.HasText(win.content, ns.TypeName("7:9")))            -- the item type that sends herbs here
  assertNotNil(K.HasText(win.content, T.OPT_MOVED_EMPTY))
  -- the name typed over the old one is the group's name in the column and in the bag
  local name = Half(win, T.OPT_NAME)
  K.Type(name.box, "Weeds")
  name.box:GetScript("OnEnterPressed")(name.box)
  K.Run()
  assertEquals("Weeds", G.GroupName("herbs"))
  assertNotNil(Button(win.nav, "Weeds"))
  assertNotNil(K.HasText(win.content, T.F("OPT_GROUP_TITLE", "Weeds")))
end)

test("«New group» asks for a name, refuses a taken one, and the new group is the picked one; deleting it asks first", function()
  local win = Open("groups")
  Button(win.nav, G.GroupName("potions")):Click()
  K.Run()
  Button(win, T.OPT_GROUP_ADD):Click()
  local d = win.dialog
  assertTrue(d.veil:IsShown())
  assertNotNil(K.HasText(d, T.F("OPT_GROUP_ADD_NAME", G.SectionName(G.SectionOf("potions")))))
  K.Type(d.box, G.GroupName("herbs"))
  assertEquals(T.OPT_NAME_TAKEN, d.err:GetText())
  d.yes:Click()
  assertTrue(d.veil:IsShown())
  K.Type(d.box, "For the raid")
  assertEquals("", d.err:GetText() or "")
  d.yes:Click()
  assertFalse(d.veil:IsShown())
  K.Run()
  assertNotNil(K.HasText(win.content, T.F("OPT_GROUP_TITLE", "For the raid")))
  assertNotNil(Button(win.nav, "For the raid"))
  assertNotNil(K.HasText(win.content, T.OPT_RULES_EMPTY))             -- a new group takes nothing yet
  -- its delete button: «Cancel» keeps the group, the button named by the action deletes it
  local delete = Button(win.content, T.OPT_GROUP_DELETE)
  delete:Click()
  assertTrue(d.veil:IsShown())
  assertNotNil(K.HasText(d, "For the raid"))
  d.no:Click()
  assertFalse(d.veil:IsShown())
  assertNotNil(Button(win.nav, "For the raid"))
  delete:Click()
  d.yes:Click()
  K.Run()
  assertNil(Button(win.nav, "For the raid"))
  assertNotNil(K.HasText(win.content, T.F("OPT_SECTION_TITLE", G.SectionName(G.SectionOf("potions")))))
end)

test("an item moved by hand stands on the page of its group with a button that takes it back", function()
  local win = Open("groups")
  local _, _, _, item = K.ItemOf(ns.bag, "cloth")
  ns.SetItemGroup(item, "food")
  Button(win.nav, G.GroupName("food")):Click()
  K.Run()
  assertNotNil(K.HasText(win.content, ns.ItemName(item)))
  assertNil(K.HasText(win.content, T.OPT_MOVED_EMPTY))
  local row = Frames(win.content, function(f) return f.key == item and f.remove ~= nil end)[1]
  row.remove:Click()
  K.Run()
  assertNil(ShelfControlDB.rules[item])
  assertNotNil(K.HasText(win.content, T.OPT_MOVED_EMPTY))
end)

test("a rule row of a group's page goes to another group from its own button and comes back with its cross", function()
  local win = Open("groups")
  local _, b, s, cloth = K.ItemOf(ns.bag, "cloth")
  local _, _, _, _, _, _, _, _, _, _, _, cls, sub = C_Item.GetItemInfo(cloth)
  local type = G.TypeKey(cls, sub)
  local function Row() return Frames(win.content, function(f) return f.key == "t:" .. type and f.move ~= nil end)[1] end
  Button(win.nav, G.GroupName("cloth")):Click()
  K.Run()
  local row = Row()
  assertNotNil(row)
  assertFalse(row.remove:IsShown())                  -- the type is at home here: nothing to take back
  row.move:Click()
  assertNil(K.MenuRow("cloth"))                      -- every group but this one
  K.MenuRow("food"):Click()
  K.Run()
  assertEquals("food", G.TypeGroup(type))
  assertEquals("food", K.Holders(ns.bag)[b .. ":" .. s].cell.group)
  assertNil(Row())
  Button(win.nav, G.GroupName("food")):Click()
  K.Run()
  row = Row()
  assertNotNil(row.text:GetText():find(G.GroupName("cloth"), 1, true))   -- «usually in Cloth»
  assertTrue(row.remove:IsShown())
  row.remove:Click()
  K.Run()
  assertEquals("cloth", G.TypeGroup(type))
  assertNil(Row())
end)

test("the tab «Profiles»: a copy under a name is the character's profile at once, and the page is about it", function()
  local win = Open("bag")
  Button(win, T.PAGE_PROFILES):Click()
  K.Run()
  assertNotNil(K.HasText(win.content, T.F("OPT_PROFILE_TITLE", T.PROFILE_STANDARD)))
  Button(win.content, T.OPT_PROFILE_COPY):Click()
  local d = win.dialog
  assertTrue(d.veil:IsShown())
  K.Type(d.box, T.PROFILE_STANDARD)
  assertEquals(T.OPT_NAME_TAKEN, d.err:GetText())
  K.Type(d.box, "Raid")
  d.yes:Click()
  K.Run()
  assertFalse(d.veil:IsShown())
  assertTrue(ns.profile ~= ns.STANDARD)
  assertEquals("Raid", ns.ProfileName(ns.profile))
  assertNotNil(K.HasText(win.content, T.F("OPT_PROFILE_TITLE", "Raid")))
end)

test("the quiet button «Reset settings» asks first and then puts every setting back", function()
  local win = Open("bag")
  ns.SetOpt("cols", 9)
  Button(win, T.OPT_RESET):Click()
  assertTrue(win.dialog.veil:IsShown())
  assertEquals(9, ns.Opt("cols"))
  win.dialog.yes:Click()
  K.Run()
  assertEquals(11, ns.Opt("cols"))
  assertFalse(win.dialog.veil:IsShown())
end)

test("a row of the column dragged onto another group of its section takes its place; onto a group of another section nothing moves", function()
  local win = Open("groups")
  local groups = ns.SectionGroups("crafting")
  local from, onto = Button(win.nav, G.GroupName(groups[1])), Button(win.nav, G.GroupName(groups[3]))
  K.DragOnto(from, onto)
  K.Run()
  assertEquals(groups[1], ns.SectionGroups("crafting")[3])
  assertEquals(groups[2], ns.SectionGroups("crafting")[1])
  from = Button(win.nav, G.GroupName(groups[1]))
  K.DragOnto(from, Button(win.nav, G.GroupName("potions")))
  K.Run()
  assertEquals(groups[1], ns.SectionGroups("crafting")[3])
  assertFalse(win.nav.mark:IsShown())
end)

test("the last section taken in the column and let go on the first one after the column scrolled to the top is the one that moves; no group changes its section", function()
  local win = Open("groups")
  local nav = win.nav
  local order = ns.SectionOrder()
  local first, last = order[1], order[#order]
  local sectionOf = {}
  for _, sec in ipairs(order) do
    for _, id in ipairs(ns.SectionGroups(sec)) do sectionOf[id] = sec end
  end
  local wheel = nav:GetScript("OnMouseWheel")
  for _ = 1, #nav.rows do wheel(nav, -1) end
  -- the column does not fit, or the case would check nothing: its frames show other rows after a scroll
  assertTrue(nav.offset > 0)
  local from = Button(nav, G.SectionName(last))
  from:GetScript("OnDragStart")(from, "LeftButton")
  for _ = 1, #nav.rows do wheel(nav, 1) end
  assertEquals(0, nav.offset)
  A_Admin.SetMouseOverFrame(Button(nav, G.SectionName(first)))
  from:GetScript("OnDragStop")(from)
  A_Admin.SetMouseOverFrame(nil)
  K.Run()
  assertEquals(last, ns.SectionOrder()[1])
  for id, sec in pairs(sectionOf) do assertEquals(sec, G.SectionOf(id)) end
  assertFalse(nav.mark:IsShown())
  -- the held row is at 0.4; a row that is switched off stays at its own 0.45
  for _, r in ipairs(nav.rows) do
    if r:IsShown() then assertTrue(math.abs(r:GetAlpha() - 0.4) > 0.01) end
  end
end)

test("a page that does not fit scrolls by the wheel and shows a bar; a page that fits has none", function()
  -- no page of settings is that long now: the page of a group with every item of the bag moved to it is
  local win = Open("groups")
  for _, h in pairs(K.Holders(ns.bag)) do ns.SetItemGroup(h.cell.itemID, "food") end
  Button(win.nav, G.GroupName("food")):Click()
  K.Run()
  assertTrue(win.bar:IsShown())
  assertEquals(0, win.scroll:GetVerticalScroll())
  win.scroll:GetScript("OnMouseWheel")(win.scroll, -1)
  assertTrue(win.scroll:GetVerticalScroll() > 0)
  win.scroll:GetScript("OnMouseWheel")(win.scroll, 1)
  assertEquals(0, win.scroll:GetVerticalScroll())
  Button(win, T.PAGE_BANK):Click()
  assertFalse(win.bar:IsShown())
end)
