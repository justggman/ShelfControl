-- The settings pages as they are told (Settings\Pages.lua), without the window: a builder that only keeps
-- the rows, and the controls used through their own get and set. The window that draws them:
-- 13_settings_window.lua.
local K = SC_KIT
local ns = K.NS()
local G, T = ns.Groups, ns.L

local function PageOf(id)
  for _, page in ipairs(ns.SettingsPages()) do
    if page.id == id then return page end
  end
end

-- A page told to a builder that keeps what it is told.
local function Page(id)
  local rows = { controls = {}, texts = {}, lists = {} }
  local P = {}
  function P:Title(text, sub) rows.title, rows.sub = text, sub end
  function P:Header(text) rows.texts[#rows.texts + 1] = text end
  function P:Note(text) rows.texts[#rows.texts + 1] = text end
  function P:Row(left, right)
    rows.controls[#rows.controls + 1] = left
    if right then rows.controls[#rows.controls + 1] = right end
  end
  function P:Items(list) rows.lists[#rows.lists + 1] = list end
  PageOf(id).build(P)
  return rows
end

local function Find(rows, text, kind)
  for _, h in ipairs(rows.controls) do
    if h.text == text and (not kind or h.kind == kind) then return h end
  end
end
local function Told(rows, text)
  for _, t in ipairs(rows.texts) do
    if t == text then return true end
  end
  return false
end

-- Every control has a text, a kind the window knows, what that kind needs, and a value that fits it.
local NEEDS = {
  toggle = { "get", "set" }, slider = { "get", "set", "min", "max", "step" }, choice = { "get", "set", "values", "order" },
  input = { "get", "set" }, color = { "get", "set" }, button = { "onClick" }, checks = { "items", "get", "set" },
  pick = { "items", "set", "pick" },
}
local function Sound(rows)
  assertTrue(#rows.controls > 0)
  for _, text in ipairs(rows.texts) do assertTrue(type(text) == "string" and text ~= "") end
  for _, h in ipairs(rows.controls) do
    assertTrue(type(h.text) == "string" and h.text ~= "")
    local needs = NEEDS[h.kind]
    assertNotNil(needs, "unknown kind of control: " .. tostring(h.kind))
    for _, field in ipairs(needs) do assertNotNil(h[field], h.text .. ": no " .. field) end
    if h.kind == "toggle" then
      assertEquals("boolean", type(h.get()), h.text)
    elseif h.kind == "slider" then
      assertTrue(h.get() >= h.min and h.get() <= h.max, h.text)
    elseif h.kind == "choice" then
      assertNotNil(h.values[h.get()], h.text .. ": its value is not among the choices")
      for _, key in ipairs(h.order) do assertNotNil(h.values[key], h.text) end
    elseif h.kind == "input" then
      assertEquals("string", type(h.get()), h.text)
    elseif h.kind == "color" then
      local r, g, b = h.get()
      assertTrue(r ~= nil and g ~= nil and b ~= nil, h.text)
    elseif h.kind == "checks" then
      local items = type(h.items) == "function" and h.items() or h.items
      assertEquals("table", type(items), h.text)
    end
    if h.off then
      assertEquals("boolean", type(h.off()), h.text)
      local tip = type(h.offTip) == "function" and h.offTip() or h.offTip
      assertTrue(type(tip) == "string" and tip ~= "", h.text .. ": idle without a reason")
    end
  end
end

-- The page's questions to the player, answered here: Ask is kept for the case to answer, Confirm says yes.
local function WithAnswers(fn)
  local ui = ns.SettingsUI
  local ask, confirm = ui.Ask, ui.Confirm
  local kept = {}
  ui.Ask = function(q) kept.asked = q end
  ui.Confirm = function(q) kept.confirmed = q; q.onYes() end
  local ok, err = pcall(fn, kept)
  ui.Ask, ui.Confirm = ask, confirm
  if not ok then error(err, 0) end
end

-- The player picks a row of the column of «Groups»; the page is then about it.
local function Pick(key)
  PageOf("groups").nav.set(key)
  return Page("groups")
end

-- The row of a list with this key.
local function Row(list, key)
  for _, it in ipairs(list.items()) do
    if it.key == key then return it end
  end
end

test("the pages «Bag», «Bank» and «Profiles» are told to their end, every control whole", function()
  K.Reset()
  Sound(Page("bag"))
  Sound(Page("bank"))
  Sound(Page("profiles"))
  assertEquals(4, #ns.SettingsPages())
end)

test("the column of «Groups» lists every section with its groups; the page is about the picked one and lists what the group takes", function()
  K.Reset()
  local nav = PageOf("groups").nav
  local items = nav.items()
  assertEquals(#G.SECTIONS + #G.GROUPS, #items)
  local sections, groups = 0, 0
  for _, it in ipairs(items) do
    local rows = Pick(it.key)
    Sound(rows)
    assertEquals(it.key, nav.get())
    assertNotNil(rows.title:find(it.text, 1, true))
    local id = it.key:sub(3)
    if it.level == 0 then
      sections = sections + 1
      assertTrue(G.IsSection(id))
    else
      groups = groups + 1
      assertTrue(Told(rows, T.OPT_RULES))
      assertNotNil(rows.sub:find(G.SectionName(G.SectionOf(id)), 1, true))
      assertEquals(2, #rows.lists)                 -- the rules of the group, the single items
      for _, it in ipairs(rows.lists[1].items()) do
        assertTrue(type(it.text) == "string" and it.text ~= "", "a rule without a text: " .. id)
      end
    end
  end
  assertEquals(#G.SECTIONS, sections)
  assertEquals(#G.GROUPS, groups)
end)

test("a row of the column dragged onto another one takes its place: sections among sections, groups within their section; a group dropped on another section goes into it", function()
  local bag = K.Reset()
  local nav = PageOf("groups").nav
  local order = ns.SectionOrder()
  assertTrue(nav.move("s:" .. order[2], "s:" .. order[1]))
  assertEquals(order[2], ns.SectionOrder()[1])
  assertEquals("s:" .. order[2], nav.items()[1].key)
  local groups = ns.SectionGroups("crafting")
  assertTrue(nav.move("g:" .. groups[1], "g:" .. groups[3]))
  assertEquals(groups[1], ns.SectionGroups("crafting")[3])
  assertFalse(nav.move("g:" .. groups[1], "g:potions"))            -- another section's group
  assertFalse(nav.move("g:" .. groups[1], "s:crafting"))            -- its own section
  assertTrue(nav.move("g:" .. groups[1], "s:consumables"))
  assertEquals("consumables", G.SectionOf(groups[1]))
  assertEquals("consumables", ShelfControlDB.settings.groupSections[groups[1]])
  assertNotNil(K.Label(bag, groups[1]))
end)

test("a section and a group are renamed on their page; a taken name is refused and said", function()
  local bag = K.Reset()
  local group = G.GroupName("herbs")
  local name = Find(Pick("g:herbs"), T.OPT_NAME, "input")
  assertEquals(group, name.get())
  name.set("Weeds")
  assertEquals("Weeds", G.GroupName("herbs"))
  assertEquals("Weeds", K.Label(bag, "herbs").text:GetText())
  name = Find(Page("groups"), T.OPT_NAME, "input")
  assertEquals("Weeds", name.get())
  name.set("")                                    -- an empty box: the usual name is back
  assertEquals(group, G.GroupName("herbs"))
  local said = #SC_SIM.errors
  Find(Page("groups"), T.OPT_NAME, "input").set(G.GroupName("metal"))
  assertEquals(said + 1, #SC_SIM.errors)
  assertEquals(T.OPT_NAME_TAKEN, SC_SIM.errors[#SC_SIM.errors])
  assertEquals(group, G.GroupName("herbs"))
  local section = G.SectionName("crafting")
  name = Find(Pick("s:crafting"), T.OPT_NAME, "input")
  assertEquals(section, name.get())
  name.set("Workshop")
  assertEquals("Workshop", G.SectionName("crafting"))
  Find(Page("groups"), T.OPT_NAME, "input").set("")
  assertEquals(section, G.SectionName("crafting"))
end)

test("a group is made in the section the page is about and is the picked one at once; it can be moved and deleted, a built-in one only moved", function()
  local bag = K.Reset()
  WithAnswers(function(kept)
    local nav = PageOf("groups").nav
    local rows = Pick("g:herbs")
    assertNil(Find(rows, T.OPT_GROUP_DELETE, "button"))
    assertNotNil(Find(rows, T.OPT_SECTION, "choice"))
    nav.buttons[1].onClick()
    local asked = kept.asked
    assertNotNil(asked)
    assertNotNil(asked.text:find(G.SectionName("crafting"), 1, true))
    assertEquals(T.OPT_NAME_TAKEN, asked.check(G.GroupName("metal")))
    assertNil(asked.check("For the raid"))
    asked.onDone("For the raid")
    local id = nav.get():sub(3)
    assertTrue(G.IsCustom(id))
    assertEquals("crafting", G.SectionOf(id))
    rows = Page("groups")
    Sound(rows)
    assertEquals("For the raid", Find(rows, T.OPT_NAME, "input").get())
    assertNotNil(K.Label(bag, id))
    assertEquals(0, #rows.lists[1].items())               -- a group of his own came with no rule
    -- moved to another section: it stays the picked one
    Find(rows, T.OPT_SECTION, "choice").set("other")
    assertEquals("other", G.SectionOf(id))
    assertEquals("g:" .. id, nav.get())
    -- deleted (the page asks first, naming the group): the page is about its section
    Find(Page("groups"), T.OPT_GROUP_DELETE, "button").onClick()
    assertNotNil(kept.confirmed.text:find("For the raid", 1, true))
    assertFalse(G.IsGroup(id))
    assertEquals("s:other", nav.get())
    Sound(Page("groups"))
  end)
end)

test("a section of the player's own is made from the column; a group is put into it on the group's page; deleted, it gives the group back", function()
  local bag = K.Reset()
  WithAnswers(function(kept)
    local nav = PageOf("groups").nav
    nav.buttons[2].onClick()
    assertEquals(T.OPT_NAME_TAKEN, kept.asked.check(G.SectionName("crafting")))
    kept.asked.onDone("Raid")
    local sec = nav.get():sub(3)
    assertTrue(G.IsCustomSection(sec))
    local rows = Page("groups")
    Sound(rows)
    assertTrue(Told(rows, T.OPT_SECTION_EMPTY))
    assertNil(K.Header(bag, sec))                         -- an empty section is not drawn
    Find(Pick("g:potions"), T.OPT_SECTION, "choice").set(sec)
    assertEquals(sec, G.SectionOf("potions"))
    assertNotNil(K.Header(bag, sec))
    assertNotNil(K.Header(bag, sec).text:GetText():find("Raid", 1, true))
    Find(Pick("s:" .. sec), T.OPT_SECTION_DELETE, "button").onClick()
    assertNotNil(kept.confirmed.text:find("Raid", 1, true))
    assertFalse(G.IsSection(sec))
    assertEquals("consumables", G.SectionOf("potions"))
    assertNil(ShelfControlDB.settings.customSections)
    assertNil(ShelfControlDB.settings.groupSections)
  end)
end)

test("what sends items to a group is listed on its page: a row goes to another group, comes back, and «Add a rule» brings one", function()
  local bag = K.Reset()
  local _, b, s, cloth = K.ItemOf(bag, "cloth")
  local _, _, _, _, _, _, _, _, _, _, _, cls, sub = C_Item.GetItemInfo(cloth)
  local key = "t:" .. G.TypeKey(cls, sub)
  local function GroupOfCloth() return K.Holders(bag)[b .. ":" .. s].cell.group end
  local rules = Pick("g:cloth").lists[1]
  local row = Row(rules, key)
  assertNotNil(row)
  assertFalse(row.back)                                   -- at home here: nothing to take back
  assertNil(row.note)
  -- the list of its button: every group that is on but this one, under the names of the sections
  local offered, headers = {}, 0
  for _, r in ipairs(rules.move.rows()) do
    if r.header then headers = headers + 1 else offered[r.key] = true end
  end
  assertTrue(headers > 1)
  assertTrue(offered.food)
  assertNil(offered.cloth)
  rules.move.onMove(key, "food")
  assertEquals("food", GroupOfCloth())
  assertNil(Row(Page("groups").lists[1], key))
  rules = Pick("g:food").lists[1]
  row = Row(rules, key)
  assertTrue(row.back)
  assertNotNil(row.note:find(G.GroupName("cloth"), 1, true))
  rules.onRemove(key)
  assertEquals("cloth", GroupOfCloth())
  assertNil(ShelfControlDB.settings.groupTypes)
  -- «Add a rule»: a type of another group, offered with the group it is in now
  local add = Find(Page("groups"), T.OPT_RULE_ADD, "pick")
  local there
  for _, it in ipairs(add.items()) do
    if it.key == key then there = it end
  end
  assertNotNil(there.label:find(G.GroupName("cloth"), 1, true))
  add.set(key)
  assertEquals("food", GroupOfCloth())
  ns.SetTypeGroup(G.TypeKey(cls, sub), nil)
  -- a condition is a row as well
  rules = Pick("g:vendor").lists[1]
  assertNotNil(Row(rules, "c:junk"))
  rules.move.onMove("c:junk", G.MISC)
  assertEquals(G.MISC, G.ConditionGroup("junk"))
  Pick("g:" .. G.MISC).lists[1].onRemove("c:junk")
  assertEquals("vendor", G.ConditionGroup("junk"))
  assertNil(ShelfControlDB.settings.conditionGroups)
  -- the types of a class that are mostly in one group are one row, and it moves them all
  rules = Pick("g:gear").lists[1]
  assertNotNil(Row(rules, "k:4"))
  rules.move.onMove("k:4", G.MISC)
  assertEquals(G.MISC, G.TypeGroup("4:1"))
  assertEquals(G.MISC, G.TypeGroup("4:3"))
  assertNil(Row(Page("groups").lists[1], "k:4"))
  Pick("g:" .. G.MISC).lists[1].onRemove("k:4")
  assertEquals("gear", G.TypeGroup("4:1"))
  assertNil(ShelfControlDB.settings.groupTypes)
end)

test("the page «Profiles»: a copy keeps what was set, a change stays in its profile, a clean one starts anew, a deleted one leaves the character on the standard", function()
  local bag = K.Reset()
  local _, b, s, item = K.ItemOf(bag, "cloth")
  local function GroupOfItem() return K.Holders(bag)[b .. ":" .. s].cell.group end
  WithAnswers(function(kept)
    local rows = Page("profiles")
    assertNotNil(rows.title:find(T.PROFILE_STANDARD, 1, true))
    assertTrue(Find(rows, T.OPT_NAME, "input").off())              -- the standard one keeps its name
    assertTrue(Find(rows, T.OPT_PROFILE_DELETE, "button").off())
    ns.SetOpt("cols", 9)
    Find(rows, T.OPT_PROFILE_COPY, "button").onClick()
    assertEquals(T.OPT_NAME_EMPTY, kept.asked.check(" "))
    assertEquals(T.OPT_NAME_TAKEN, kept.asked.check(T.PROFILE_STANDARD))
    kept.asked.onDone("Raid")
    local id = ns.profile
    assertTrue(id ~= ns.STANDARD)
    assertEquals(id, ShelfControlCharDB.profile)
    assertEquals(9, ns.Opt("cols"))
    ns.SetOpt("cols", 13)
    ns.SetItemGroup(item, "food")
    rows = Page("profiles")
    Sound(rows)
    assertNotNil(rows.title:find("Raid", 1, true))
    assertFalse(Find(rows, T.OPT_NAME, "input").off())
    local used = Find(rows, T.OPT_PROFILE_USED, "choice")
    assertEquals(2, #used.order)
    used.set(ns.STANDARD)
    assertEquals(9, ns.Opt("cols"))
    assertNil(ShelfControlDB.rules[item])
    assertEquals("cloth", GroupOfItem())
    Find(Page("profiles"), T.OPT_PROFILE_USED, "choice").set(id)
    assertEquals(13, ns.Opt("cols"))
    assertEquals("food", GroupOfItem())
    Find(Page("profiles"), T.OPT_NAME, "input").set("Dungeons")
    assertEquals("Dungeons", ns.ProfileName(id))
    -- a clean one: nothing of the profile it was made from
    Find(Page("profiles"), T.OPT_PROFILE_NEW, "button").onClick()
    kept.asked.onDone("Clean")
    local clean = ns.profile
    assertTrue(clean ~= id and clean ~= ns.STANDARD)
    assertEquals(11, ns.Opt("cols"))
    assertEquals("cloth", GroupOfItem())
    Find(Page("profiles"), T.OPT_PROFILE_DELETE, "button").onClick()
    assertNotNil(kept.confirmed.text:find("Clean", 1, true))
    assertEquals(ns.STANDARD, ns.profile)
    assertNil(ShelfControlCharDB.profile)
    assertNil(ShelfControlDB.profiles[clean])
    assertNotNil(ShelfControlDB.profiles[id])
  end)
end)

test("a group's words, its visibility and its folding are set on its page and seen in the bag", function()
  local bag = K.Reset()
  local rows = Pick("g:food")
  local words = Find(rows, T.OPT_WORDS, "input")
  words.set(" Scroll ;bandage, ")
  assertEquals("scroll, bandage", words.get())
  words.set("")
  assertNil(ShelfControlDB.settings.groupFilters)
  local show, folded = Find(rows, T.OPT_SHOW, "toggle"), Find(rows, T.OPT_FOLDED, "toggle")
  folded.set(true)
  assertTrue(ShelfControlDB.folded.bag.food == true)
  assertTrue(K.Label(bag, "food").arrow:IsShown())
  folded.set(false)
  show.set(false)
  assertFalse(G.IsOn("food"))
  assertNil(K.Label(bag, "food"))
  show.set(true)
  assertNotNil(K.Label(bag, "food"))
  -- its section: shown, collapsed, every group on a row of its own
  rows = Pick("s:consumables")
  local collapsed, ownRows = Find(rows, T.OPT_COLLAPSED, "toggle"), Find(rows, T.OPT_OWN_ROWS, "toggle")
  collapsed.set(true)
  assertTrue(ShelfControlDB.collapsed.bag.consumables == true)
  collapsed.set(false)
  ownRows.set(true)
  assertTrue(ownRows.get())
  ownRows.set(false)
  show = Find(rows, T.OPT_SHOW, "toggle")
  show.set(false)
  assertFalse(ns.SectionOn("consumables"))
  show.set(true)
  assertTrue(ns.SectionOn("consumables"))
  -- «Miscellaneous» and its section are always shown: their switches are idle
  assertTrue(Find(Pick("g:" .. G.MISC), T.OPT_SHOW, "toggle").off())
  assertTrue(Find(Pick("s:" .. G.SectionOf(G.MISC)), T.OPT_SHOW, "toggle").off())
end)

test("an item moved by hand is listed on the page of its group; it goes to another group or back from there", function()
  local bag = K.Reset()
  local _, _, _, item = K.ItemOf(bag, "cloth")
  local list = Pick("g:food").lists[2]
  assertEquals(0, #list.items())
  assertTrue(type(list.empty) == "string" and list.empty ~= "")
  ns.SetItemGroup(item, "food")
  list = Page("groups").lists[2]
  local items = list.items()
  assertEquals(1, #items)
  assertEquals(item, items[1].key)
  list.move.onMove(item, "potions")
  assertEquals("potions", ShelfControlDB.rules[item])
  assertEquals(0, #Page("groups").lists[2].items())
  list = Pick("g:potions").lists[2]
  assertEquals(item, list.items()[1].key)
  list.onRemove(item)
  assertNil(ShelfControlDB.rules[item])
  assertEquals(0, #Page("groups").lists[2].items())
end)

test("«Restore the standard sorting» asks first and then forgets every move: of items, of types, of conditions", function()
  local bag = K.Reset()
  local _, _, _, item = K.ItemOf(bag, "cloth")
  WithAnswers(function(kept)
    local reset = PageOf("groups").footer[2]
    assertEquals(T.OPT_RULES_RESET, reset.text)
    reset.onClick()
    assertNil(kept.confirmed)                             -- nothing was moved: nothing to ask
    ns.SetItemGroup(item, "food")
    ns.SetTypeGroup("7:9", "food")
    ns.SetConditionGroup("junk", G.MISC)
    reset.onClick()
    assertNotNil(kept.confirmed)
    assertNil(next(ShelfControlDB.rules))
    assertNil(ShelfControlDB.settings.groupTypes)
    assertNil(ShelfControlDB.settings.conditionGroups)
  end)
end)

test("the sell button's two settings: «show» is idle while the button is off, both while its group is hidden", function()
  K.Reset()
  local rows = Page("bag")
  local sell, show = Find(rows, T.OPT_SELL, "toggle"), Find(rows, T.OPT_SELL_SHOW, "choice")
  assertFalse(sell.off())
  assertFalse(show.off())
  assertEquals("vendor", show.get())
  show.set("always")
  assertEquals("always", ns.Opt("sellShow"))
  sell.set(false)
  assertTrue(show.off())
  assertEquals(T.OPT_SELL_OFF, show.offTip())
  sell.set(true)
  ns.SetGroupOn(G.VENDOR, false)
  assertTrue(sell.off())
  assertTrue(show.off())
  assertEquals(sell.offTip, show.offTip())
  ns.SetGroupOn(G.VENDOR, true)
  assertFalse(sell.off())
end)

test("the bank's own settings are idle while it is in step with the bag, and its own once it is not", function()
  K.Reset()
  local rows = Page("bank")
  local same, cols = Find(rows, T.OPT_BANK_SAME, "toggle"), Find(rows, T.OPT_COLS, "slider")
  assertTrue(same.get())
  assertTrue(cols.off())
  assertEquals(T.OPT_BANK_SYNCED, cols.offTip)
  same.set(false)
  assertFalse(cols.off())
  cols.set(9)
  assertEquals(9, ns.Opt("cols", "bank"))
  assertEquals(11, ns.Opt("cols"))
  same.set(true)
  assertTrue(cols.off())
  assertEquals(11, cols.get())
end)

test("the theme is picked from the registered themes, the first one until the player picks another; the choice is the account's and asks to reload", function()
  K.Reset()
  local other = K.OtherTheme()
  local theme = Find(Page("bag"), T.OPT_THEME, "choice")
  assertEquals("EllesmereUI", theme.values.EllesmereUI)
  assertEquals("EllesmereUI", theme.order[1])
  assertEquals("EllesmereUI", theme.get())
  assertEquals("Plain", theme.values[other])
  local ui, asked = ns.SettingsUI, nil
  local confirm = ui.Confirm
  ui.Confirm = function(q) asked = q end                -- the answer would reload the interface
  local ok, err = pcall(theme.set, other)
  ui.Confirm = confirm
  if not ok then error(err, 0) end
  assertEquals(other, ShelfControlDB.settings.theme)
  assertEquals(other, theme.get())
  assertEquals(T.OPT_THEME_RELOAD, asked.text)
  assertEquals(T.OPT_RELOAD, asked.yes)
  assertEquals("EllesmereUI", ns.theme)                 -- in use until the interface is loaded again
end)

test("the key of the windows' extras is a setting: Alt until the player picks Ctrl", function()
  K.Reset()
  local rows = Page("bag")
  local key = Find(rows, T.OPT_MOD, "choice")
  assertEquals("ALT", key.get())
  A_Admin.SetAltKeyDown(true)
  assertTrue(ns.ModDown())
  key.set("CTRL")
  assertFalse(ns.ModDown())
  A_Admin.SetAltKeyDown(false)
end)
