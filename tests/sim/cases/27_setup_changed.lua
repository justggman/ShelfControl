-- «Изменено» of the settings window (Settings\Pages\Changed.lua, Settings\Rows\Changed.lua): the list of
-- what was changed by tab, one change turned back with no question, a section and «Вернуть всё» after
-- one, the groups deleted and brought back.
local K = SC_KIT
local ns = K.NS()
local T = ns.L
local G = ns.Groups
local Setup = ns.Setup
local Changes = Setup.Changes

local function Page() return Setup.window:PageOf("changed") end
local function Click(widget) widget.frame:GetScript("OnClick")(widget.frame, "LeftButton") end

local function Open()
  K.Reset()
  ns.SetOpt("view", ns.DEFAULTS.view)     -- nothing changed at all: the stand's «Sections» is a change too
  K.OpenBag()
  Setup.Open("changed")
  local page = Page()
  page.asking, page.closed = nil, {}
  Setup.Refresh()
  return page
end

-- A setting of «Окно», a group hidden, a group made, an item put into it by hand.
local function Edit()
  ns.SetOpt("scale", 1.1)
  ns.SetGroupOn("food", false)
  local made = ns.AddGroup("Runes", "consumables")
  local _, _, _, item = K.ItemOf(ns.bag, "potions")
  ns.SetItemGroup(item, made.id)
  Setup.Changed()
  return made, item
end

test("nothing changed: the page says so, «Вернуть всё» is pale, no section stands", function()
  local page = Open()
  assertEquals(0, Changes.Total())
  assertTrue(page:Action().pale)
  assertTrue(page.none:IsShown())
  for _, section in pairs(page.sections) do assertFalse(section:IsShown()) end
  assertFalse(page.deleted:IsShown())
end)

test("changes stand in the sections of their tabs, each with the button that turns it back", function()
  local page = Open()
  local made = Edit()
  assertEquals(4, Changes.Total())
  assertFalse(page.none:IsShown())
  assertTrue(page.sections.window:IsShown())
  assertFalse(page.sections.cells:IsShown())
  assertEquals(1, #page.sections.window.edits)
  assertEquals(2, #page.sections.groups.edits)
  assertEquals(1, #page.sections.sorting.edits)
  assertNotNil(page.sections.window:LineOf("scale"))
  assertEquals(T.SET_CHANGED_DELETE_GROUP, page.sections.groups:LineOf("grp.new." .. made.id).edit.back)
end)

test("one change is turned back by its button, with no question", function()
  local page = Open()
  Edit()
  Click(page.sections.window:LineOf("scale").back)
  assertNil(page.asking)
  assertEquals(1, ns.Opt("scale"))
  assertFalse(page.sections.window:IsShown())
  assertEquals(3, Changes.Total())
end)

test("a folded section keeps its head and number and shows no lines", function()
  local page = Open()
  Edit()
  Click(page.sections.groups.head)
  assertTrue(page.closed.groups)
  assertTrue(page.sections.groups:IsShown())
  assertNil(page.sections.groups:LineOf("grp.off.food"))
  Click(page.sections.groups.head)
  assertNotNil(page.sections.groups:LineOf("grp.off.food"))
end)

test("«Вернуть (N)» of a section asks first; «Оставить» changes nothing, the answer turns the section back", function()
  local page = Open()
  local made = Edit()
  Click(page.sections.groups.all)
  assertEquals("groups", page.asking)
  assertTrue(page.asks.groups:IsShown())
  assertEquals(2, Changes.Count("groups"))
  Click(page.asks.groups.no)
  assertNil(page.asking)
  assertEquals(2, Changes.Count("groups"))
  Click(page.sections.groups.all)
  Click(page.asks.groups.yes)
  assertEquals(0, Changes.Count("groups"))
  assertTrue(G.IsOn("food"))
  assertFalse(G.IsGroup(made.id))
  assertEquals(1.1, ns.Opt("scale"))
end)

test("«Вернуть всё» asks, then nothing is left changed; the group of his own goes to the deleted ones", function()
  local page = Open()
  local made, item = Edit()
  Click(page.action)
  assertEquals("all", page.asking)
  assertTrue(page.askAll:IsShown())
  Click(page.askAll.yes)
  assertEquals(0, Changes.Total())
  assertEquals(1, ns.Opt("scale"))
  assertFalse(G.IsGroup(made.id))
  assertNil(ns.db.rules[item])
  assertTrue(page.deleted:IsShown())
  assertEquals(1, #Setup.DeletedGroups.List())
end)

test("a deleted group is brought back with what it had", function()
  local page = Open()
  local made, item = Edit()
  Setup.DeletedGroups.Delete(made.id)
  Setup.Refresh()
  assertEquals(1, #page.deleted.edits)
  Click(page.deleted.lines[1].back)
  assertEquals(0, #Setup.DeletedGroups.List())
  assertFalse(page.deleted:IsShown())
  local back = ns.db.rules[item]
  assertTrue(G.IsCustom(back))
  assertEquals("Runes", G.GroupName(back))
end)

test("a click on a setting's change opens its tab at its row; on an item's - «Сортировка» with it picked", function()
  local page = Open()
  local _, item = Edit()
  Click(page.sections.window:LineOf("scale"))
  assertEquals("window", Setup.window.tab)
  local row = Setup.window.page:RowOf("scale")
  assertNotNil(row)
  assertTrue(row.flash ~= nil)
  Setup.Open("changed")
  Click(page.sections.sorting:LineOf("rule." .. item))
  assertEquals("sorting", Setup.window.tab)
  assertEquals(item, Setup.window.page.pick.item)
  Setup.window.page:Pick(nil)
end)

test("the link of «Сортировка» opens the page with only its section open", function()
  local page = Open()
  Edit()
  Setup.ChangedPage.Show("sorting")
  assertEquals("changed", Setup.window.tab)
  assertNotNil(page.sections.sorting.lines[1])
  assertTrue(page.sections.sorting.lines[1]:IsShown())
  assertTrue(page.closed.groups)
  assertNil(page.sections.groups:LineOf("grp.off.food"))
end)

test("the narrow window: a change takes two lines, the name above its value", function()
  local page = Open()
  Edit()
  local section = page.sections.window
  local wide = section:Fit(500, false)
  local narrow = section:Fit(270, true)
  assertTrue(narrow > wide)
  Setup.Refresh()
end)
