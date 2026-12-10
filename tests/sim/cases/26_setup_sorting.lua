-- «Сортировка» of the settings window (Settings\Pages\Sorting.lua, Settings\Sorting\Model.lua,
-- Settings\Picker.lua): why a thing lies where it lies, a pick by a click on the bag, by a name and by a
-- type, and the three ways to move it.
local K = SC_KIT
local ns = K.NS()
local T = ns.L
local G = ns.Groups
local Setup = ns.Setup
local Model, Picker = Setup.SortingModel, Setup.Picker

local function Page() return Setup.window:PageOf("sorting") end

local function Open()
  K.Reset()
  K.OpenBag()
  Setup.Open("sorting")
  Page():Pick(nil)
  K.Run(0.1)
  return Page()
end

-- An item of a group of the bag: its id and the cell that shows it.
local function ItemOf(group)
  local holder, _, _, id = K.ItemOf(ns.bag, group)
  assertNotNil(holder, group)
  return id, holder
end

local function Click(widget) widget.frame:GetScript("OnClick")(widget.frame, "LeftButton") end

test("nothing picked: the card invites, «Переложить…» is pale, no step says anything", function()
  local page = Open()
  assertNil(page.answer)
  assertTrue(page:Action().pale)
  assertEquals(T.SET_SORT_PICK, page:Card().name)
  for _, step in ipairs(page:Steps()) do assertEquals("none", step.state) end
  assertFalse(page.panel:IsShown())
end)

test("while the page is open a click on the bag picks the item; the page closed - the bag is itself again", function()
  local page = Open()
  assertTrue(Picker.On(page))
  local id, holder = ItemOf("potions")
  Picker.Pick(Picker.HitOf(ns.bag, holder))
  assertEquals(id, page.pick.item)
  assertEquals("bag", page.answer.where)
  assertEquals("potions", page.answer.group)
  Setup.Open("groups")
  assertFalse(Picker.On())
end)

test("a potion nobody moved: the type decided, the steps above say «нет»", function()
  local page = Open()
  local id = ItemOf("potions")
  page:Pick({ item = id })
  local a = page.answer
  assertEquals(4, a.decided)
  local steps = page:Steps()
  for i = 1, 3 do
    assertEquals("no", steps[i].state)
    assertEquals(T.SET_CATCH_NONE, steps[i].text)
  end
  assertEquals("yes", steps[4].state)
  assertEquals("potions", steps[4].group)
  assertNotNil(steps[4].button)
  assertFalse(page.byHand:IsShown())
end)

test("«Только этот»: the item goes to the chosen group, step 1 decides, «Вернуть» puts it back", function()
  local page = Open()
  local id = ItemOf("potions")
  page:Pick({ item = id })
  Click(page.action)
  assertTrue(page.moving)
  page.panel.opts.onMode("one")
  page.panel.opts.onTarget({ value = "food" })
  assertEquals(1, page.plan.n)
  assertFalse(page.panel.apply.pale)
  Click(page.panel.apply)
  assertFalse(page.moving)
  assertEquals("food", page.answer.group)
  assertEquals(1, page.answer.decided)
  assertEquals("skipped", page:Steps()[4].state)
  assertTrue(page.byHand:IsShown())
  assertTrue(Setup.Changes.Count("sorting") > 0)
  Click(page.byHand.button)
  assertEquals("potions", page.answer.group)
  assertEquals(4, page.answer.decided)
end)

test("without a group chosen nothing can be moved; «Не надо» closes the panel", function()
  local page = Open()
  page:Pick({ item = (ItemOf("potions")) })
  page:Move(true)
  assertTrue(page.panel:IsShown())
  assertTrue(page.panel.apply.pale)
  Click(page.panel.cancel)
  assertFalse(page.moving)
  assertFalse(page.panel:IsShown())
end)

test("«Слово»: a word of the name takes along every item that has it", function()
  local page = Open()
  local id = ItemOf("potions")
  page:Pick({ item = id })
  local words = Model.NameWords(page.answer.name)
  assertTrue(#words > 0)
  page:Move(true)
  page.panel.opts.onMode("word")
  page.panel.opts.onWord(words[1].word)
  page.panel.opts.onTarget({ value = "food" })
  assertTrue(page.plan.n >= 1)
  assertTrue(page.plan.items[id])
  Click(page.panel.apply)
  assertEquals(words[1].word, G.WordsOf("food")[1])
  assertEquals("food", page.answer.group)
  assertEquals(2, page.answer.decided)
  assertEquals(words[1].word, page.answer.steps[2].text)
end)

test("«Весь тип»: every item of the type goes, the type is the other group's now", function()
  local page = Open()
  local id = ItemOf("potions")
  page:Pick({ item = id })
  local key = page.answer.kindId
  page:Move(true)
  page.panel.opts.onMode("kind")
  page.panel.opts.onTarget({ value = "food" })
  assertTrue(page.plan.n > 1)
  Click(page.panel.apply)
  assertEquals("food", G.TypeGroup(key))
  assertEquals(0, Setup.GroupsModel.Count("potions"))
  assertEquals("food", page.answer.group)
end)

test("«Новая группа…» makes a group, moves the item there and opens it to be named", function()
  local page = Open()
  local id = ItemOf("potions")
  page:Pick({ item = id })
  page:Move(true)
  page.panel.opts.onTarget({ value = "new" })
  Click(page.panel.apply)
  assertEquals("groups", Setup.window.tab)
  local made = Setup.window:PageOf("groups").target
  assertTrue(G.IsCustom(made))
  assertEquals(made, ns.db.rules[id])
end)

test("a type picked from the list: only its step speaks, and it moves as a whole", function()
  local page = Open()
  local pick
  for _, row in ipairs(Model.Kinds()) do
    if row.pick and row.pick.type and row.group == "potions" then pick = row.pick break end
  end
  assertNotNil(pick)
  page:Pick(pick)
  assertEquals("potions", page.answer.group)
  local steps = page:Steps()
  assertEquals("none", steps[1].state)
  assertEquals("yes", steps[4].state)
  page:Move(true)
  assertEquals(1, #page.panel.state.modes)
  page.panel.opts.onTarget({ value = "food" })
  Click(page.panel.apply)
  assertEquals("food", G.TypeGroup(pick.type))
end)

test("a name typed in: the items of the bag that have it are offered, Enter takes the first", function()
  local page = Open()
  local id = ItemOf("potions")
  local name = ns.ItemName(id)
  local found = Model.Search(name, 8)
  assertEquals(id, found[1].item)
  K.Type(page.card.field.frame, name)
  assertTrue(#page.found > 0)
  page:Entered(name)
  assertEquals(id, page.pick.item)
  assertEquals("", page.card.field:Text())
  assertEquals(0, #Model.Search("", 8))
  assertEquals(id, Model.Search("|cffffffff|Hitem:" .. id .. "::::::::|h[x]|h|r", 8)[1].item)
end)

test("a hidden group: the item is shown in a broader one, and the page says which group is hidden", function()
  local page = Open()
  local id = ItemOf("potions")
  ns.SetGroupOn("potions", false)
  page:Pick({ item = id })
  local a = page.answer
  assertEquals("potions", a.owner)
  assertNotEquals("potions", a.group)
  assertEquals("potions", a.hidden.group)
  assertTrue(page.hidden:IsShown())
end)
