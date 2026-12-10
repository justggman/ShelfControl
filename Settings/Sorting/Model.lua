-- Model of «Сортировка»: why a thing lies where it lies, and what a move would take along.
-- A pick is what the page asks about:
--   { item = itemID, key = "bag:slot" of the very stack that was clicked (optional), bank = it is the bank's }
--   { type = "<class>:<subclass>" }      a whole type, chosen from the list
--   { cond = "<condition>" }             a whole property, chosen from the list
-- It reads; the changes themselves are in Settings\Actions.lua (Model.Apply only calls them).
local _, ns = ...
local Setup, G, T = ns.Setup, ns.Groups, ns.L

local Model = {}
Setup.SortingModel = Model

Model.STEPS = { "hand", "word", "cond", "type" }      -- the order the rules are tried in

---------------------------------------------------------------- the things the player has
local function Item(st) return ns.Window.RuleItem(st) end

-- Every stack of the bag and of the bank (the bank as it was last seen while the banker is away), each
-- with where it is: { st, where = "bag" | "bank" }.
function Model.Stacks()
  local list = {}
  for _, st in ipairs(ns.bag and ns.bag.stacks or {}) do list[#list + 1] = { st = st, where = "bag" } end
  local bank
  if ns.bankOpen then
    bank = ns.bank.stacks
  else
    bank = ns.Snapshot.Read(ns.Snapshot.Me(), "bank")
    for _, st in ipairs(bank) do
      if not st.group then
        local it = Item(st)
        st.baseGroup = G.BaseGroup(it)
        st.group = G.GroupOf(ns.db.rules, it, st.baseGroup)
      end
    end
  end
  for _, st in ipairs(bank or {}) do list[#list + 1] = { st = st, where = "bank" } end
  return list
end

-- The stack a pick of an item stands for: the very one that was clicked while it is still there, else
-- the first of that item - in the bag before the bank.
local function StackOf(pick, stacks)
  local first
  for _, e in ipairs(stacks) do
    if e.st.itemID == pick.item then
      if pick.key and e.st.key == pick.key and (e.where == "bank") == (pick.bank == true) then return e end
      first = first or e
    end
  end
  return first
end

local function TypeLabel(key)
  local class, name, alone = ns.TypeNames(key)
  return alone and class or T.SET_SORT_PATH:format(class, name)
end
Model.TypeLabel = TypeLabel

---------------------------------------------------------------- why here
local function Step(kind, state, group, text)
  return { kind = kind, state = state, group = group, text = text }
end

-- A group that is hidden shows its things in a broader one: both are said.
local function Hidden(group)
  local shown = G.Resolve(group)
  return shown ~= group and { group = group, to = shown } or nil
end

-- The answer for a type or a property chosen from the list: only its own step says something.
local function AnswerOfKind(pick)
  local a = { pick = pick, steps = {} }
  local group
  if pick.type then
    group = G.TypeGroup(pick.type)
    a.name, a.kind, a.decided = TypeLabel(pick.type), "type", 4
  else
    group = G.ConditionGroup(pick.cond)
    a.name, a.kind, a.decided = T["cond." .. pick.cond], "cond", 3
  end
  for i, kind in ipairs(Model.STEPS) do
    a.steps[i] = i == a.decided and Step(kind, "yes", group, a.name) or Step(kind, "none")
  end
  a.owner, a.group, a.hidden = group, G.Resolve(group), Hidden(group)
  return a
end

-- answer: { pick, name, icon, where ("bag" | "bank" | nil: the player has none), group (where it is
--           shown), owner (the group it belongs to, hidden or not), hidden = { group, to }, decided (the
--           number of the step that decided), home (where it would be without the player's own move),
--           steps = { { kind, state = "no" | "yes" | "skipped" | "none", group, text } x 4 },
--           twins = { key, bank, group } (a stack of the same item that lies in another group) }
function Model.Answer(pick)
  if not pick then return nil end
  if not pick.item then return AnswerOfKind(pick) end
  local stacks = Model.Stacks()
  local e = StackOf(pick, stacks)
  local it = e and Item(e.st) or ns.bag:RuleItemOf(pick.item)
  local a = { pick = pick, item = it, where = e and e.where or nil, steps = {} }
  a.name = it.name or ns.ItemName(pick.item)
  a.icon = e and e.st.icon or ns.ItemIcon(pick.item)

  local rules = ns.db.rules
  local base = G.BaseGroup(it)
  local kind, id = G.Reason(it)
  local hand = rules[it.id]
  if hand and G.OwnerOf(rules, it, base) ~= hand then hand = nil end   -- a move into a group that is gone
  local wordGroup, word = G.WordHit(it)

  local found = { hand = hand, word = wordGroup, cond = kind == "cond" and base or nil,
                  type = kind == "type" and base or nil }
  local text = { word = word, cond = kind == "cond" and T["cond." .. id] or nil,
                 type = TypeLabel(G.TypeKey(it.cls, it.sub)) }
  for i, step in ipairs(Model.STEPS) do
    local group = found[step]
    local state
    if a.decided then
      state = "skipped"
    elseif group then
      state, a.decided, a.owner = "yes", i, group
    else
      state = "no"
    end
    a.steps[i] = Step(step, state, group, (group or step == "type") and text[step] or nil)
  end
  -- a property decided: the type was never asked, but which type it is can be said
  a.kind, a.kindId = kind, id
  a.group, a.hidden = G.Resolve(a.owner), Hidden(a.owner)
  a.home = G.GroupOf(nil, it, base)

  for _, other in ipairs(stacks) do
    local st = other.st
    if st.itemID == it.id and st.group and st.group ~= a.group and (not e or st ~= e.st) then
      a.twins = { key = st.key, bank = other.where == "bank", group = st.group }
      break
    end
  end
  return a
end

---------------------------------------------------------------- the words of a name
local function Letters(s) return #(s:gsub("[\128-\191]", "")) end

-- The words of an item's name a group could catch it by: { { text (as in the name), word (as a group
-- keeps it) } }, short ones («of», «и») left out.
function Model.NameWords(name)
  local list, seen = {}, {}
  for text in (name or ""):gmatch("[^%s%p]+") do
    local word = G.ParseWords(text)[1]
    if word and Letters(word) >= 3 and not seen[word] then
      seen[word] = true
      list[#list + 1] = { text = text, word = word }
    end
  end
  return list
end

---------------------------------------------------------------- a move before it is made
-- The ways a pick can be moved: "one" (this item, by hand), "word" (a word of its name), "kind" (the
-- type or the property that gives it its group).
function Model.Modes(answer)
  if not answer.item then return { "kind" } end
  return { "one", "word", "kind" }
end

-- Would this stack go along?
local function Goes(answer, mode, word, target, e)
  local st, pick = e.st, answer.pick
  if mode == "one" then return st.itemID == pick.item end
  local it = Item(st)
  local mine = st.itemID == pick.item
  -- what the player put somewhere by hand stays there; the picked thing itself is let go
  if not mine and G.IsGroup(ns.db.rules[it.id]) then return false end
  if mode == "word" then
    if not word or not G.Takes({ words = { word } }, it) then return false end
    return not (target and G.TakenAbove(target, it))
  end
  if G.WordHit(it) then return false end
  local kind, id = G.Reason(it)
  if pick.type then return kind == "type" and id == pick.type end
  if pick.cond then return kind == "cond" and id == pick.cond end
  return kind == answer.kind and id == answer.kindId
end

-- plan: { mode, target, word, n, rows = { { name, icon, where, from, to } }, items = { [itemID] = true } }
-- target: a group, "new" (one that will be made) or nil (not chosen yet: everything the way would take).
-- A row is an item in one place; n is how many rows there are.
function Model.Plan(answer, mode, target, word)
  local plan = { mode = mode, target = target, word = word, n = 0, rows = {}, items = {} }
  local group = target ~= "new" and target or nil
  local to = group and G.GroupName(group) or (target == "new" and T.SET_GROUP_NEW_NAME or nil)
  local seen = {}
  for _, e in ipairs(Model.Stacks()) do
    local st = e.st
    local id = st.itemID .. e.where
    if not seen[id] and st.group ~= group and Goes(answer, mode, word, group, e) then
      seen[id] = true
      plan.n = plan.n + 1
      plan.items[st.itemID] = true
      plan.rows[plan.n] = { name = st.name or ns.ItemName(st.itemID), icon = st.icon, where = e.where,
                            from = G.GroupName(st.group), to = to }
    end
  end
  table.sort(plan.rows, function(a, b)
    if a.where ~= b.where then return a.where == "bag" end
    return a.name < b.name
  end)
  return plan
end

-- Makes the move. -> the group the things went to (a new one when the target was "new"), nil when
-- nothing was done.
function Model.Apply(answer, plan)
  local pick, target = answer.pick, plan.target
  if not target or (plan.mode == "word" and not plan.word) then return nil end
  if target == "new" then
    local c = Setup.GroupsModel.NewGroup(G.SectionOf(answer.group))
    if not c then return nil end
    target = c.id
  end
  if plan.mode == "one" then
    ns.SetItemGroup(pick.item, target ~= answer.home and target or nil)
  else
    if pick.item then ns.db.rules[pick.item] = nil end
    if plan.mode == "word" then
      Setup.GroupsModel.TakeWord(target, plan.word)
    elseif pick.type or (pick.item and answer.kind == "type") then
      ns.SetTypeGroup(pick.type or answer.kindId, target)
    else
      ns.SetConditionGroup(pick.cond or answer.kindId, target)
    end
  end
  return target
end

-- The player's own move of an item is forgotten: it goes back where the rules put it.
function Model.Back(answer)
  if answer.pick.item then ns.SetItemGroup(answer.pick.item, nil) end
end

---------------------------------------------------------------- an item by its name
-- What a typed text may mean: a link, or a part of a name of something in the bag or the bank; with
-- nothing of the player's - the item of exactly that name, when the game knows it.
-- -> { { item, key, bank, name, icon, where } }, the best first, «limit» at most.
function Model.Search(text, limit)
  local list = {}
  local link = tonumber((text or ""):match("item:(%d+)"))
  if link then
    return { { item = link, name = ns.ItemName(link), icon = ns.ItemIcon(link) } }
  end
  local want = ns.Lower(strtrim(text or ""))
  if want == "" then return list end
  local seen = {}
  for _, e in ipairs(Model.Stacks()) do
    local st = e.st
    if not seen[st.itemID] and st.name and ns.Lower(st.name):find(want, 1, true) then
      seen[st.itemID] = true
      list[#list + 1] = { item = st.itemID, key = st.key, bank = e.where == "bank", name = st.name, icon = st.icon,
                          where = e.where }
    end
  end
  table.sort(list, function(a, b)
    local ea, eb = ns.Lower(a.name) == want, ns.Lower(b.name) == want
    if ea ~= eb then return ea end
    if a.where ~= b.where then return a.where == "bag" end
    return a.name < b.name
  end)
  for i = #list, (limit or #list) + 1, -1 do list[i] = nil end
  if #list == 0 and C_Item.GetItemInfoInstant then
    local id = C_Item.GetItemInfoInstant(strtrim(text))
    if id then list[1] = { item = id, name = ns.ItemName(id), icon = ns.ItemIcon(id) } end
  end
  return list
end

---------------------------------------------------------------- types and properties as a list
-- -> { { heading, text } | { text, pick = { type } | { cond }, group } }
function Model.Kinds()
  local rows = {}
  for _, cls in ipairs(ns.ITEM_TYPES or {}) do
    rows[#rows + 1] = { heading = true, text = cls[ns.language] or cls.enUS }
    for _, sub in ipairs(cls.subs) do
      local key = G.TypeKey(cls.id, sub.id)
      local _, name = ns.TypeNames(key)
      rows[#rows + 1] = { text = name, pick = { type = key }, group = G.TypeGroup(key) }
    end
  end
  rows[#rows + 1] = { heading = true, text = T.SET_CATCH_COND }
  for _, cond in ipairs(G.CONDITIONS) do
    rows[#rows + 1] = { text = T["cond." .. cond], pick = { cond = cond }, group = G.ConditionGroup(cond) }
  end
  return rows
end
