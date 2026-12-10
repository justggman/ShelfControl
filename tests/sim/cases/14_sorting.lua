-- The sorting changed from the bag itself: the question after an item is dropped on the label of another
-- group (this one or all like it), and the menu of an item under the player's key.
local K = SC_KIT
local ns = K.NS()
local G, T = ns.Groups, ns.L

local function GroupAt(bag, b, s) return K.Holders(bag)[b .. ":" .. s].cell.group end

-- The text of the question as the game's popup shows it.
local function Asked()
  local d = K.Question()
  return d and d:GetTextFontString():GetText() or nil
end

-- Alt+right click on an item button: its menu.
local function OpenMenu(holder)
  A_Admin.SetAltKeyDown(true)
  holder.button:Click("RightButton")
  A_Admin.SetAltKeyDown(false)
  return K.MenuRows()
end

local function RowOf(rows, key)
  for _, row in ipairs(rows or {}) do
    if row.value == key then return row end
  end
end

test("the question after a drop names the item, the group and what «all like it» is; «Cancel» moves nothing", function()
  local bag = K.Reset()
  local _, b, s, id = K.ItemOf(bag, "cloth")
  local _, _, _, _, _, _, _, _, _, _, _, cls, sub = C_Item.GetItemInfo(id)
  C_Container.PickupContainerItem(b, s)
  K.Label(bag, "food"):Click()
  local text = Asked()
  assertNotNil(text)
  assertNotNil(text:find(ns.ItemName(id), 1, true))
  assertNotNil(text:find(G.GroupName("food"), 1, true))
  assertNotNil(text:find(ns.TypeName(G.TypeKey(cls, sub)), 1, true))
  K.Answer("cancel")
  assertNil(K.Question())
  assertNil(ShelfControlDB.rules[id])
  assertNil(ShelfControlDB.settings.groupTypes)
  assertEquals("cloth", GroupAt(bag, b, s))
end)

test("«All like it» moves the item's type: every item of it is in the new group, and no item has a move of its own", function()
  local bag = K.Reset()
  local _, b, s, id = K.ItemOf(bag, "cloth")
  local _, _, _, _, _, _, _, _, _, _, _, cls, sub = C_Item.GetItemInfo(id)
  local key = G.TypeKey(cls, sub)
  C_Container.PickupContainerItem(b, s)
  K.Label(bag, "food"):Click()
  K.Answer("all")
  assertNil(ShelfControlDB.rules[id])
  assertEquals("food", ShelfControlDB.settings.groupTypes[key])
  assertNil(K.Label(bag, "cloth"))                       -- nothing is left in «Cloth»
  assertEquals("food", GroupAt(bag, b, s))
  C_Container.PickupContainerItem(b, s)
  K.Label(bag, "food"):Click()
  assertNil(K.Question())                                -- on the group it is in: nothing to ask
  assertNil(ShelfControlDB.rules[id])
end)

-- The condition that gives an item its group, if a condition does.
local function ConditionOf(bag, itemID)
  local kind, cond = G.Reason(bag:RuleItemOf(itemID))
  return kind == "cond" and cond or nil
end

test("«All like it» for an item that is in its group by a condition moves the condition", function()
  local bag = K.Reset()
  local b, s, id, cond
  for _, h in pairs(K.Holders(bag)) do
    local c = not h.cell.pinned and h.cell.group ~= G.MISC and ConditionOf(bag, h.cell.itemID)
    if c then b, s, id, cond = h:GetID(), h.button:GetID(), h.cell.itemID, c; break end
  end
  assertNotNil(cond)
  C_Container.PickupContainerItem(b, s)
  K.Label(bag, G.MISC):Click()
  assertNotNil(Asked():find(T["cond." .. cond], 1, true))
  K.Answer("all")
  assertEquals(G.MISC, ShelfControlDB.settings.conditionGroups[cond])
  assertNil(ShelfControlDB.rules[id])
  for _, h in pairs(K.Holders(bag)) do
    if not h.cell.pinned and ConditionOf(bag, h.cell.itemID) == cond then assertEquals(G.MISC, h.cell.group) end
  end
end)

test("Alt+right click on an item opens its menu and does not use the item: every group, the item's own one marked", function()
  local bag = K.Reset()
  local h = K.ItemOf(bag, "potions")
  local rows = OpenMenu(h)
  assertNotNil(rows)
  assertEquals(0, #SC_SIM.used)
  assertEquals("potions", rows[1].configure)            -- «Настроить группу»: the way to its page
  assertTrue(rows[2].heading and rows[2].text == T.ITEM_TO_GROUP)
  assertTrue(RowOf(rows, "potions").current)
  assertFalse(RowOf(rows, "food").current)
  local groups = 0
  for _, row in ipairs(rows) do
    if not row.heading and not row.configure then
      groups = groups + 1
      assertTrue(G.IsGroup(row.value) and G.IsOn(row.value))
    end
  end
  assertEquals(#G.GROUPS, groups)
  -- without the key it is the game's own click
  ns.UIKit.Menu.Close()
  h.button:Click("RightButton")
  assertNil(K.MenuRows())
  assertEquals(1, #SC_SIM.used)
end)

test("a group picked in the item's menu is the move of that item alone; the menu then offers the way back", function()
  local bag = K.Reset()
  local h, b, s, id = K.ItemOf(bag, "cloth")
  local others = 0
  for _, o in pairs(K.Holders(bag)) do
    if o.cell.group == "cloth" and o.cell.itemID ~= id then others = others + 1 end
  end
  OpenMenu(h)
  K.MenuRow("food"):Click()
  assertNil(K.MenuRows())
  assertNil(K.Question())                                -- the menu is about this item: nothing to ask
  assertEquals("food", ShelfControlDB.rules[id])
  assertEquals("food", GroupAt(bag, b, s))
  assertNil(ShelfControlDB.settings.groupTypes)
  local left = 0
  for _, o in pairs(K.Holders(bag)) do
    if o.cell.group == "cloth" then left = left + 1 end
  end
  assertEquals(others, left)
  -- now the menu marks «Food» and has a row that takes the item back to «Cloth»
  local rows = OpenMenu(K.Holders(bag)[b .. ":" .. s])
  assertTrue(RowOf(rows, "food").current)
  local back = RowOf(rows, "cloth")
  assertEquals(T.F("ITEM_BACK", G.GroupName("cloth")), back.text)
  K.MenuRow("cloth"):Click()
  assertNil(ShelfControlDB.rules[id])
  assertEquals("cloth", GroupAt(bag, b, s))
  assertTrue(RowOf(OpenMenu(K.Holders(bag)[b .. ":" .. s]), "cloth").current)
end)

test("the item's menu takes a pinned item off the strip when it is given a group", function()
  local bag = K.Reset()
  local h, b, s, id = K.ItemOf(bag, "potions")
  C_Container.PickupContainerItem(b, s)
  bag.pinsFrame:GetScript("OnReceiveDrag")(bag.pinsFrame)
  h = K.Holders(bag)[b .. ":" .. s]
  assertTrue(h.cell.pinned == true)
  OpenMenu(h)
  K.MenuRow("food"):Click()
  local now = K.Holders(bag)[b .. ":" .. s].cell
  assertFalse(now.pinned == true)
  assertEquals("food", now.group)
  assertEquals("food", ShelfControlDB.rules[id])
end)

-- Seen in the game: on a Russian client with the add-on in English the question's buttons were Russian,
-- read when the file loaded, before the add-on's language was applied.
test("the question's buttons are in the add-on's language, not the game's", function()
  local bag = K.Reset()
  local _, b, s = K.ItemOf(bag, "cloth")
  local was = ns.language
  ns.SetLanguage("ruRU")
  C_Container.PickupContainerItem(b, s)
  K.Label(bag, "food"):Click()
  local d = K.Question()
  local one, all = d.button1:GetText(), d.button3:GetText()
  K.Answer("cancel")
  ns.SetLanguage(was)
  assertEquals(ns.LOCALES.ruRU.MOVE_ONE, one)
  assertEquals(ns.LOCALES.ruRU.MOVE_ALL, all)
end)

-- He asked for it: «в задания только активное». The tail and the key are of the game's type «Quest», but
-- the game marks neither (no gold border): no quest needs them now.
test("only what the game marks for a quest is in «Quest items»", function()
  local bag = K.Reset()
  local group = {}
  for _, h in pairs(K.Holders(bag)) do group[h.cell.itemID] = h.cell.group end
  assertEquals("misc", group[4582])      -- Soft Bushy Tail: the type «Quest», with a vendor price
  assertEquals("misc", group[268520])    -- a key of that type, bound when picked up
  assertEquals("quest", group[3248])     -- bound to a quest
end)

-- Seen in the game: a necklace that starts a quest had no «!», though a click offered the quest.
test("an item that starts a quest not taken yet shows «!», as in the game's own bag", function()
  local item = SC_SIM_BAGDATA.items[5825]
  item.questStart = 1
  local bag = K.Reset()
  local mark
  for _, h in pairs(K.Holders(bag)) do
    local q = h.button.IconQuestTexture
    if h.cell.itemID == 5825 and q:IsShown() then mark = tostring(q:GetTexture()) end
  end
  item.questActive = true
  bag = K.Reset()
  local taken
  for _, h in pairs(K.Holders(bag)) do
    local q = h.button.IconQuestTexture
    if h.cell.itemID == 5825 and q:IsShown() then taken = tostring(q:GetTexture()) end
  end
  item.questStart, item.questActive = nil, nil
  K.Reset()
  -- the textures as the game's own bag sets them
  local probe = UIParent:CreateTexture()
  probe:SetTexture(TEXTURE_ITEM_QUEST_BANG or "Interface\\ContainerFrame\\UI-Icon-QuestBang")
  local bang = tostring(probe:GetTexture())
  probe:SetTexture(TEXTURE_ITEM_QUEST_BORDER or "Interface\\ContainerFrame\\UI-Icon-QuestBorder")
  local border = tostring(probe:GetTexture())
  assertEquals(bang, mark)
  assertEquals(border, taken)
end)

-- The game names no item in a quest's objective, only its text: «Мягкий пушистый хвост: 2/5».
async_test("an item of the type «Quest» goes to «Quest items» while a quest in the log asks for it", function(done)
  SC_SIM.quests = { { id = 1, objectives = { { type = "item", text = "Мягкий пушистый хвост: 2/5" },
                                             { type = "monster", text = "Ключ Ламоры: 0/1" } } } }
  A_Admin.FireEvent("QUEST_LOG_UPDATE")
  local bag = K.Reset()
  local group = {}
  for _, h in pairs(K.Holders(bag)) do group[h.cell.itemID] = h.cell.group end
  SC_SIM.quests = {}
  A_Admin.FireEvent("QUEST_LOG_UPDATE")
  bag = K.Reset()
  local after = {}
  for _, h in pairs(K.Holders(bag)) do after[h.cell.itemID] = h.cell.group end
  done(function()
    assertEquals("quest", group[4582])     -- asked for
    assertEquals("misc", group[268520])    -- named only in an objective that is not an item
    assertEquals("misc", after[4582])      -- the quest is gone from the log
  end)
end)

-- An item a quest needs without naming it in an objective (one to combine with another): only QuestieDB
-- knows it. Its public api, as its srcpi.lua gives it, with one quest in the log.
async_test("with QuestieDB, an item of the type «Quest» that a quest in the log needs goes to «Quest items»", function(done)
  SC_SIM.quests = { { id = 2, objectives = {} } }
  LibQuestieDB = {
    RequireContract = function(v) return v >= 1 and v <= 5 end,
    Quest = {
      Exists = function(id) return id == 2 end,
      Get = function(id, key)
        if key == "requiredSourceItems" then return { 268520 } end
        if key == "objectives" then return { {}, {}, {} } end
      end,
    },
  }
  A_Admin.FireEvent("QUEST_LOG_UPDATE")
  local bag = K.Reset()
  local group = {}
  for _, h in pairs(K.Holders(bag)) do group[h.cell.itemID] = h.cell.group end
  LibQuestieDB.RequireContract = function() return false end     -- a QuestieDB this add-on cannot read
  A_Admin.FireEvent("QUEST_LOG_UPDATE")
  bag = K.Reset()
  local unread = {}
  for _, h in pairs(K.Holders(bag)) do unread[h.cell.itemID] = h.cell.group end
  LibQuestieDB, SC_SIM.quests = nil, {}
  A_Admin.FireEvent("QUEST_LOG_UPDATE")
  K.Reset()
  done(function()
    assertEquals("quest", group[268520])
    assertEquals("misc", group[4582])
    assertEquals("misc", unread[268520])
  end)
end)

-- He asked for it: what is saved in an equipment set lies in a group of its own. The fishing pole is a
-- tool by its type; saved in a set it goes with the set.
test("an item saved in an equipment set is in «Sets»; with that group off it is gear", function()
  local item = SC_SIM_BAGDATA.items[6256]
  local function GroupOf(bag)
    for _, h in pairs(K.Holders(bag)) do
      if h.cell.itemID == 6256 then return h.cell.group end
    end
  end
  local plain = GroupOf(K.Reset())
  item.set = "FISHING"
  local bag = K.Reset()
  local saved = GroupOf(bag)
  ns.SetGroupOn("sets", false)
  local off = GroupOf(bag)
  item.set = nil
  K.Reset()
  assertEquals("tools", plain)
  assertEquals("sets", saved)
  assertEquals("gear", off)
end)

-- He asked for it: each equipment set is a heap of its own in «Sets», named after the set; an item saved in
-- two sets goes with the first of them by name.
test("each equipment set is a heap of its own; an item in two sets goes with the first by name", function()
  local pole, belt = SC_SIM_BAGDATA.items[6256], SC_SIM_BAGDATA.items[9801]
  pole.set, belt.set = "Рыбалка", "Танк, ДД"
  local bag = K.Reset()
  local heapOf = {}
  for _, h in pairs(K.Holders(bag)) do
    local c = h.cell
    if c.itemID == 6256 or c.itemID == 9801 then heapOf[c.itemID] = c.block end
  end
  pole.set, belt.set = nil, nil
  K.Reset()
  assertEquals("sets", heapOf[6256].group)
  assertEquals("sets", heapOf[9801].group)
  assertEquals("Рыбалка", heapOf[6256].part)
  assertEquals("ДД", heapOf[9801].part)
  assertEquals(true, heapOf[6256] ~= heapOf[9801])
end)
