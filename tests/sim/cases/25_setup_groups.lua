-- «Группы» of the settings window (Settings\Pages\Groups.lua, GroupPage.lua, SectionPage.lua and
-- Settings\Groups\*): the list, the page of a group and of a section, a new group, words and whose they
-- are, a deleted group brought back, «Как было изначально» of one group.
local K = SC_KIT
local ns = K.NS()
local T = ns.L
local G = ns.Groups
local Setup = ns.Setup
local Model, Edits, Deleted = Setup.GroupsModel, Setup.GroupEdits, Setup.DeletedGroups

local function Page() return Setup.window:PageOf("groups") end

local function Open(kind, id)
  K.Reset()
  K.OpenBag()
  if kind then Setup.GroupsPage.Show(kind, id) else Setup.Open("groups") end
  K.Run(0.1)
  return Page()
end

local function Click(widget) widget.frame:GetScript("OnClick")(widget.frame, "LeftButton") end

-- The row of the list that shows a group or a section.
local function ListRow(key)
  for _, row in ipairs(Page().rows) do
    if row.entry and row.entry.key == key then return row end
  end
end

test("the list: every section with its groups, each with how many things it holds", function()
  local page = Open()
  assertEquals("list", page.at)
  for _, sec in ipairs(ns.SectionOrder()) do
    assertNotNil(ListRow("s:" .. sec), sec)
    for _, id in ipairs(ns.SectionGroups(sec)) do
      local row = ListRow("g:" .. id)
      assertNotNil(row, id)
      assertEquals(Model.Count(id), row.entry.count)
    end
  end
  assertTrue(Model.Count("potions") > 0)
end)

test("a section closed in the list hides its groups there, not on the bag", function()
  Open()
  ListRow("s:consumables").fold.frame:GetScript("OnClick")()
  assertNil(ListRow("g:potions"))
  assertNotNil(ListRow("s:consumables"))
  assertNotNil(K.Label(ns.bag, "potions"))
  ListRow("s:consumables").fold.frame:GetScript("OnClick")()
  assertNotNil(ListRow("g:potions"))
end)

test("the tick of a row hides the group; «Прочее» cannot be hidden", function()
  Open()
  local row = ListRow("g:potions")
  row.list:Tick(row.entry, false)
  assertFalse(G.IsOn("potions"))
  assertFalse(ListRow("g:potions").entry.on)
  assertNotNil(ListRow("g:" .. G.MISC).entry.locked)
end)

test("a click on a row opens the page of the group; the way back leads to the list", function()
  local page = Open()
  Click(ListRow("g:potions"))
  assertEquals("group", page.at)
  assertEquals("potions", page.target)
  assertEquals(G.GroupName("potions"), page:Title())
  page:Back().onClick()
  assertEquals("list", page.at)
end)

test("«Создать группу» makes one at once and opens it; a second one gets another name", function()
  local page = Open()
  page:Action().onClick()
  assertEquals("group", page.at)
  local first = page.target
  assertTrue(G.IsCustom(first))
  assertEquals(T.SET_GROUP_NEW_NAME, G.GroupName(first))
  page:Go()
  page:Action().onClick()
  assertNotEquals(first, page.target)
  assertNotEquals(G.GroupName(first), G.GroupName(page.target))
end)

test("the name of a group: a taken one is refused with the reason, a free one is taken", function()
  local page = Open("group", "potions")
  local view = page.view
  view:Rename(G.GroupName("food"))
  assertNotNil(view.nameError)
  assertEquals(G.DefaultGroupName("potions"), G.GroupName("potions"))
  view:Rename("Склянки")
  assertNil(view.nameError)
  assertEquals("Склянки", G.GroupName("potions"))
  assertEquals("Склянки", page:Title())
end)

test("a word nobody has: what would come is counted, «Добавить» adds it", function()
  local page = Open("group", "elixirs")
  local view = page.view
  local potions = Model.Count("potions")
  view:Ask("word")
  K.Type(view.wordAsk.field.frame, "зелье")
  local res = view:Probe("зелье")
  assertNil(res.owner)
  assertTrue(res.n > 0)
  view:AddWord("зелье")
  assertNil(view.asking)
  assertEquals("зелье", G.WordsOf("elixirs")[1])
  assertTrue(Model.Count("potions") < potions)
end)

test("a word another group has: it is asked whose it is, «Перенести» takes it away from the other", function()
  K.Reset()
  ns.SetGroupWords("food", "зелье")
  K.OpenBag()
  Setup.GroupsPage.Show("group", "elixirs")
  local view = Page().view
  local res = view:Probe("зелье")
  assertEquals("food", res.owner)
  assertTrue(res.held > 0)
  view:AddWord("зелье")
  assertEquals(0, #G.WordsOf("food"))
  assertEquals("зелье", G.WordsOf("elixirs")[1])
end)

test("a type moved to another group and back", function()
  Open("group", "potions")
  local rule = ns.RuleRows("potions")[1]
  assertNotNil(rule)
  local rows = #ns.RuleRows("potions")                     -- potions and bandages
  ns.MoveRule(rule.key, "potions", "food")
  Setup.Refresh()
  assertEquals(rows - 1, #ns.RuleRows("potions"))
  local edits = Edits.OfGroup("food")
  assertTrue(#edits > 0)
  Edits.Revert(edits)
  assertEquals(rule.key, ns.RuleRows("potions")[1].key)
end)

test("a deleted group of the player's own is remembered and comes back with its words", function()
  local page = Open()
  local c = Model.NewGroup()
  Model.AddWord(c.id, "зелье")
  Setup.GroupsPage.Show("group", c.id)
  assertEquals("group", page.at)
  assertTrue(Deleted.Delete(c.id))
  assertFalse(G.IsGroup(c.id))
  assertEquals("list", page.at)
  assertEquals(1, #Deleted.List())
  Deleted.Restore(1)
  assertEquals(0, #Deleted.List())
  local back
  for _, id in ipairs(G.AllGroups()) do
    if G.IsCustom(id) then back = id end
  end
  assertNotNil(back)
  assertEquals("зелье", G.WordsOf(back)[1])
end)

test("a built-in group is not deleted", function()
  Open("group", "potions")
  assertFalse(Deleted.Delete("potions"))
  assertTrue(G.IsGroup("potions"))
end)

test("«Как было изначально» of one group turns back its edits only", function()
  local page = Open("group", "potions")
  ns.SetGroupName("potions", "Склянки")
  ns.SetGroupOn("food", false)
  Setup.Refresh()
  assertFalse(page:Action().pale)
  Edits.Revert(Edits.OfGroup("potions"))
  Setup.Refresh()
  assertEquals(G.DefaultGroupName("potions"), G.GroupName("potions"))
  assertFalse(G.IsOn("food"))
  assertTrue(page:Action().pale)
end)

test("the page of a section: its groups; a section of the player's own is deleted, a built-in one is not", function()
  local page = Open("section", "consumables")
  assertEquals("section", page.at)
  assertNotNil(ListRow("g:potions"))
  assertNil(ListRow("g:herbs"))
  local c = ns.AddSection("Рыбалка")
  Setup.GroupsPage.Show("section", c.id)
  assertEquals(c.id, page.target)
  ns.DeleteSection(c.id)
  Setup.Refresh()
  assertEquals("list", page.at)
  assertTrue(G.IsSection("consumables"))
end)

test("both languages draw the three pages", function()
  for _, lang in ipairs({ "enUS", "ruRU" }) do
    K.Reset()
    ns.SetOpt("language", lang)
    ns.SetLanguage(lang)
    K.OpenBag()
    Setup.Open("groups")
    Setup.GroupsPage.Show("group", "potions")
    Page().view:Ask("word")
    Page().view:Ask("revert")
    Setup.GroupsPage.Show("section", "consumables")
    assertEquals("section", Page().at)
  end
end)
