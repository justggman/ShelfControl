-- Model: what the pages of «Группы» say about the groups and the bag as it is now - how many things a
-- group holds, what it catches in a few words, where the things of a hidden group went, and what a word
-- would bring before the player adds it. It reads; the changes themselves are in Settings\Actions.lua.
local _, ns = ...
local Setup, G, T = ns.Setup, ns.Groups, ns.L

local Model = {}
Setup.GroupsModel = Model

-- The stacks of the bag as it was last read, each with the item the rules look at.
local function Stacks()
  local w = ns.bag
  return w and w.stacks or {}
end

local function Item(st) return ns.Window.RuleItem(st) end

---------------------------------------------------------------- how many
-- The cells a group shows on the bag now. «Pinned» holds what the player pinned by hand too.
function Model.Count(group)
  local hand = {}
  if group == G.PINNED then
    for _, id in ipairs(ns.Store.Pins(ns.cdb, "bag")) do hand[id] = true end
  end
  local n = 0
  for _, st in ipairs(Stacks()) do
    if st.group == group or hand[st.itemID] then n = n + 1 end
  end
  return n
end

function Model.SectionCount(section)
  local n = 0
  for _, st in ipairs(Stacks()) do
    if st.group and G.SectionOf(st.group) == section then n = n + 1 end
  end
  return n
end

-- A hidden group: how many things of the bag are its own, and the group they are shown in instead.
function Model.Away(group)
  if G.IsOn(group) then return 0, nil end
  local n = 0
  for _, st in ipairs(Stacks()) do
    if G.OwnerOf(ns.db.rules, Item(st), st.baseGroup) == group then n = n + 1 end
  end
  return n, G.Resolve(group)
end

---------------------------------------------------------------- what a group catches, in a few words
local function Quoted(key, text) return T[key]:format(text) end

-- -> the ways one by one: { "слово «зелье»", "тип «Зелья»" }; none: one line that says so.
function Model.Parts(group)
  local parts = {}
  local words = G.WordsOf(group)
  if #words > 0 then parts[#parts + 1] = Quoted(#words > 1 and "SET_SUM_WORDS" or "SET_SUM_WORD", table.concat(words, ", ")) end
  for _, row in ipairs(ns.RuleRows(group)) do
    -- «Расходуемые: Зелья» is «Зелья» here: the line is short, the page of the group has the full name
    local cond = row.key:sub(1, 1) == "c"
    parts[#parts + 1] = Quoted(cond and "SET_SUM_COND" or "SET_SUM_TYPE", cond and row.text or (row.text:match("^[^:,]+: (.+)$") or row.text))
  end
  if #parts == 0 then
    if group == G.MISC then return { T.SET_SUM_REST } end
    local hand = group == G.PINNED and ns.Store.Pins(ns.cdb, "bag") or ns.MovedItems(group)
    return { #hand > 0 and T.SET_SUM_HAND or T.SET_SUM_NOTHING }
  end
  return parts
end

function Model.Summary(group) return table.concat(Model.Parts(group), ", ") end

-- The line of a group in the list: where the things of a hidden one went, else what it catches.
function Model.Line(group)
  if not G.IsOn(group) then
    local n, to = Model.Away(group)
    if n > 0 then return T.SET_GROUP_WENT:format(n, G.GroupName(to)) end
    return T.SET_GROUP_HIDDEN
  end
  return Model.Summary(group)
end

---------------------------------------------------------------- a word before it is added
-- What «word» would do in «group»:
--   { word, n (stacks that would come), items = { [itemID] = true }, from = { names of the groups they leave },
--     owner (another group that has this very word), above (the owner is higher in the list),
--     held (stacks the owner holds by this word now) }
-- A thing the player put somewhere by hand stays there; so does one a higher group takes by a word.
function Model.Word(group, text)
  local word = G.ParseWords(text)[1]
  if not word then return nil end
  local res = { word = word, n = 0, items = {}, from = {}, held = 0 }
  res.owner = G.WordOwner(word, group)
  res.above = res.owner ~= nil and G.IsAbove(res.owner, group)
  local probe, seen = { words = { word } }, {}
  local rules = ns.db.rules
  for _, st in ipairs(Stacks()) do
    local it = Item(st)
    if G.Takes(probe, it) then
      local moved = rules[it.id] ~= nil and G.IsGroup(rules[it.id])
      if res.owner and st.group == G.Resolve(res.owner) and not moved then res.held = res.held + 1 end
      if not moved and st.group ~= group and not G.TakenAbove(group, it) then
        res.n = res.n + 1
        res.items[it.id] = true
        if not seen[st.group] then
          seen[st.group] = true
          res.from[#res.from + 1] = G.GroupName(st.group)
        end
      end
    end
  end
  return res
end

-- «Придут 3: из «Рыбалка», «Еда»» - the line under the box while a word is typed.
function Model.WordLine(res)
  if not res then return nil end
  if res.n == 0 then return T.SET_WORD_NONE end
  local names = {}
  for i, name in ipairs(res.from) do names[i] = T.QUOTED:format(name) end
  return T.SET_WORD_COMES:format(res.n, table.concat(names, ", "))
end

---------------------------------------------------------------- words of a group, one by one
function Model.AddWord(group, word)
  local words = {}
  for _, w in ipairs(G.WordsOf(group)) do
    if w == word then return false end
    words[#words + 1] = w
  end
  words[#words + 1] = word
  return ns.SetGroupWords(group, table.concat(words, ","))
end

function Model.DropWord(group, word)
  local words = {}
  for _, w in ipairs(G.WordsOf(group)) do
    if w ~= word then words[#words + 1] = w end
  end
  return ns.SetGroupWords(group, table.concat(words, ","))
end

-- The word goes from the group that has it to this one.
function Model.TakeWord(group, word)
  local owner = G.WordOwner(word, group)
  if owner then Model.DropWord(owner, word) end
  return Model.AddWord(group, word)
end

---------------------------------------------------------------- a new group with a name nobody typed
-- «Новая группа», «Новая группа 2», ...: the first that is free.
function Model.FreeName(base, check)
  for i = 1, 99 do
    local name = i == 1 and base or (base .. " " .. i)
    if check(name) then return name end
  end
  return base
end

function Model.NewGroup(section)
  return ns.AddGroup(Model.FreeName(T.SET_GROUP_NEW_NAME, ns.CheckGroupName), section)
end
