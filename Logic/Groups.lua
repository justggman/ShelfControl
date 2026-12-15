-- Groups: which small group an item belongs to, and which section holds that group.
-- Pure Lua: no game API, checked outside the game (tests\run_test.py, tools\audit_groups.py).
--
-- How an item finds its group, first match wins (G.GroupOf):
--   1. the player moved this very item (dropped it on a group): his rule for the itemID;
--   2. a group that names a word of the item's name: the player's own groups in the order he made
--      them, then the built-in ones;
--   3. a condition (G.CONDITIONS): what the item is besides its type - a quest item, grey, with loot
--      inside, a tool. Each sends the item to a group: the one it came with (G.CONDITION_GROUP) or the
--      one the player moved it to;
--   4. the item's type (the game's class and subclass): every type has one group - the one it came
--      with (G.DefaultTypeGroup) or the one the player moved it to.
-- Steps 3 and 4 are G.BaseGroup. The player changes all of it by dropping an item on a group label: the
-- window asks whether this item moves (step 1) or everything like it (G.Reason: its condition or type).
-- The only item lists are generated from the game's own data: Data\ItemUses.lua (profession tools,
-- gadgets, camp items, items with loot inside) and Data\ProfessionReagents.lua (which profession's
-- recipes use a reagent).
-- Group and section ids are stable keys (saved in the player's rules); names come from the locale, or
-- from the player when he renamed one. G.Configure brings in everything the player set up.
local _, ns = ...
local L = ns.L
local G = {}
ns.Groups = G

G.PERSONAL = "personal"
G.SECTIONS = { G.PERSONAL, "consumables", "quest", "crafting", "class", "sell", "other" }
G.GROUPS = { "potions", "elixirs", "food", "consumables", "quest",
             "herbs", "metal", "leather", "cloth", "cooking", "alchemy", "enchanting", "parts", "elemental",
             "materials", "recipes",
             "reagents", "auction", "vendor", "chests", "gear", "bags", "camp", "tools", "sets", "misc" }
G.SECTION_OF = {
  potions = "consumables", elixirs = "consumables", food = "consumables", consumables = "consumables",
  quest = "quest",
  herbs = "crafting", metal = "crafting", leather = "crafting", cloth = "crafting", cooking = "crafting",
  alchemy = "crafting", enchanting = "crafting", parts = "crafting", elemental = "crafting",
  materials = "crafting", recipes = "crafting",
  reagents = "class",
  auction = "sell", vendor = "sell",
  chests = "other", gear = "other", bags = "other", misc = "other",
  camp = G.PERSONAL, tools = G.PERSONAL, sets = G.PERSONAL,
}
G.VENDOR, G.AUCTION, G.QUEST, G.TOOLS, G.MISC, G.SETS = "vendor", "auction", "quest", "tools", "misc", "sets"
-- «Pinned», the strip on top of a window, is a group too: it has a name, words, conditions and types like
-- any other, and the items the player pinned by hand (per character and window, Logic\Store.lua). It
-- stands in no section and is not in the list of groups (G.AllGroups): the windows draw it as their strip.
-- Its words come before every other group's. Where a window has no strip (switched off, a snapshot) an
-- item it takes goes where it would go without it (the «noPin» of G.BaseGroup and G.GroupOf).
G.PINNED = "pinned"
-- A group that is switched off shows its items in a broader one. Every chain ends in «Miscellaneous»,
-- the one group that is never off: nothing ever disappears from the bag.
G.FALLBACK = {
  potions = "consumables", elixirs = "consumables", food = "consumables",
  herbs = "materials", metal = "materials", leather = "materials", cloth = "materials", cooking = "materials",
  alchemy = "materials", enchanting = "materials", parts = "materials", elemental = "materials",
  camp = "tools", auction = "gear", sets = "gear",
}

local IS_SECTION = {}
for _, id in ipairs(G.SECTIONS) do IS_SECTION[id] = true end

---------------------------------------------------------------- what the player set up
local custom, customByID, off, names, sectionNames, filters, worded = {}, {}, {}, {}, {}, {}, {}
local sections, sectionByID, groupSections, types, condGroup, condNoPin = {}, {}, {}, {}, {}, {}
local always, listed = {}, {}

local function Table(t) return type(t) == "table" and t or {} end

-- A saved order of ids made whole: unknown ids dropped, missing ones appended in default order.
function G.Order(saved, default)
  local known, seen, out = {}, {}, {}
  for _, id in ipairs(default) do known[id] = true end
  for _, id in ipairs(type(saved) == "table" and saved or {}) do
    if known[id] and not seen[id] then table.insert(out, id); seen[id] = true end
  end
  for _, id in ipairs(default) do
    if not seen[id] then table.insert(out, id) end
  end
  return out
end

-- cfg (all optional):
--   custom         the player's own groups { { id, name, section, words } }, words: { "lower-case word", ... }
--   filters        { [built-in group id] = { words } } the words the player gave a built-in group
--   types          { ["<class>:<subclass>"] = group id } the item types the player gave another group
--   conditions     { [condition id] = group id } the conditions (G.CONDITIONS) the player gave another group
--   off            { [group id] = true } groups that are switched off
--   names          { [built-in group id] = the player's name for it }
--   sections       the player's own sections { { id, name } }
--   groupSections  { [built-in group id] = the section the player put it in }
--   sectionNames   { [built-in section id] = the player's name for it }
--   always         { [group id] = true | false } «even when empty» where the player chose it himself
--   sectionOrder, groupOrder   the saved orders of the list (G.Order makes them whole)
function G.Configure(cfg)
  cfg = Table(cfg)
  custom, customByID = {}, {}
  for _, c in ipairs(Table(cfg.custom)) do
    if type(c) == "table" and type(c.id) == "string" and not G.SECTION_OF[c.id] and not customByID[c.id] then
      table.insert(custom, c)
      customByID[c.id] = c
    end
  end
  sections, sectionByID = {}, {}
  for _, c in ipairs(Table(cfg.sections)) do
    if type(c) == "table" and type(c.id) == "string" and not IS_SECTION[c.id] and not sectionByID[c.id] then
      table.insert(sections, c)
      sectionByID[c.id] = c
    end
  end
  off, always = Table(cfg.off), Table(cfg.always)
  filters = Table(cfg.filters)
  names, sectionNames = Table(cfg.names), Table(cfg.sectionNames)
  groupSections, types = Table(cfg.groupSections), Table(cfg.types)
  -- the groups as the list shows them, top to bottom: section by section
  listed = {}
  local groupOrder = G.Order(cfg.groupOrder, G.AllGroups())
  for _, sec in ipairs(G.Order(cfg.sectionOrder, G.AllSections())) do
    for _, id in ipairs(groupOrder) do
      if G.SectionOf(id) == sec then table.insert(listed, id) end
    end
  end
  -- the groups that have words, in that order: of two groups with a word the higher one takes the item
  worded = {}
  if #G.WordsOf(G.PINNED) > 0 then table.insert(worded, { id = G.PINNED, words = G.WordsOf(G.PINNED) }) end
  for _, id in ipairs(listed) do
    local words = G.WordsOf(id)
    if #words > 0 then table.insert(worded, { id = id, words = words }) end
  end
  -- where each condition sends an item now; a group that is gone or a group of the player's own that
  -- is off does not count
  local chosen = Table(cfg.conditions)
  condGroup, condNoPin = {}, {}
  for _, id in ipairs(G.CONDITIONS) do
    local g = chosen[id]
    condGroup[id] = G.IsGroup(g) and not (customByID[g] and off[g]) and g or G.CONDITION_GROUP[id]
    condNoPin[id] = condGroup[id] == G.PINNED and G.CONDITION_GROUP[id] or condGroup[id]
  end
end

-- The words of a group: of the player's own group, or the ones he gave a built-in one.
function G.WordsOf(id)
  local f = customByID[id] or filters[id]
  return type(f) == "table" and type(f.words) == "table" and f.words or {}
end
function G.IsCustom(id) return customByID[id] ~= nil end
function G.IsGroup(id) return G.SECTION_OF[id] ~= nil or customByID[id] ~= nil or id == G.PINNED end
-- «Pinned» is shown or not per window (the setting «pins»), never switched off for the rules.
function G.IsOn(id) return G.IsGroup(id) and (id == G.MISC or id == G.PINNED or not off[id]) end
function G.IsSection(id) return IS_SECTION[id] == true or sectionByID[id] ~= nil end
function G.IsCustomSection(id) return sectionByID[id] ~= nil end

-- Groups drawn even when empty, as places to drop things into. Unless the player chose otherwise:
-- «For the vendor» (what gets sold), the groups of his own (his to fill) and «Pinned» (its «+» is how an
-- item is pinned).
function G.DefaultAlways(id) return id == G.VENDOR or id == G.PINNED or customByID[id] ~= nil end
function G.IsAlways(id)
  if not G.IsOn(id) then return false end
  local chosen = always[id]
  if chosen == nil then return G.DefaultAlways(id) end
  return chosen == true
end

-- Every group as the list shows it, top to bottom.
function G.Listed() return listed end

-- The group that has this very word (not «except»), nil when none has.
function G.WordOwner(word, except)
  for _, f in ipairs(worded) do
    if f.id ~= except then
      for _, w in ipairs(f.words) do
        if w == word then return f.id end
      end
    end
  end
end

-- Is «a» above «b» in the list? «Pinned» is above every group.
function G.IsAbove(a, b)
  if a == G.PINNED or b == G.PINNED then return a == G.PINNED and b ~= G.PINNED end
  for _, id in ipairs(listed) do
    if id == a then return true end
    if id == b then return false end
  end
  return false
end

-- Every group in the default order: the built-in ones, then the player's own, «Miscellaneous» last.
function G.AllGroups()
  local list = {}
  for _, id in ipairs(G.GROUPS) do
    if id ~= G.MISC then table.insert(list, id) end
  end
  for _, c in ipairs(custom) do table.insert(list, c.id) end
  table.insert(list, G.MISC)
  return list
end

-- Every section in the default order: the built-in ones, then the player's own.
function G.AllSections()
  local list = {}
  for _, id in ipairs(G.SECTIONS) do table.insert(list, id) end
  for _, c in ipairs(sections) do table.insert(list, c.id) end
  return list
end

-- Names: the player's own when he gave one, else the locale's.
function G.DefaultGroupName(id) return L["grp." .. id] end
function G.GroupName(id)
  local c = customByID[id]
  if c then return c.name or id end
  return names[id] or L["grp." .. id]
end
function G.DefaultSectionName(id) return L["sec." .. id] end
function G.SectionName(id)
  local c = sectionByID[id]
  if c then return c.name or id end
  return sectionNames[id] or L["sec." .. id]
end

-- The section a group stands in: where the player put it, else the one it came with (a group of his own
-- whose section is gone: Other).
function G.SectionOf(group)
  if group == G.PINNED then return nil end
  local c = customByID[group]
  local sec = c and c.section or groupSections[group]
  if sec and G.IsSection(sec) then return sec end
  return G.SECTION_OF[group] or "other"
end

-- The group whose cells show the items of «group»: itself while it is on, else the broader one.
function G.Resolve(group)
  for _ = 1, 8 do
    if G.IsOn(group) then return group end
    group = G.FALLBACK[group] or G.MISC
  end
  return G.MISC
end

---------------------------------------------------------------- conditions and types
-- The game's item classes (Enum.ItemClass) and bind types (Enum.ItemBind) used below.
local CONSUMABLE, WEAPON, ARMOR, QUESTITEM = 0, 2, 4, 12
local BIND_ON_EQUIP, BIND_QUEST = 2, 4

-- What an item is besides its type, checked before the type in this order (text «cond.<id>»). Each
-- sends the item to the group it came with, until the player moves it to another one:
--   sets                saved in an equipment set (its bag slot says so). First: a piece the player saved
--                       stays with the set, also a grey one (never to the vendor) or a fishing pole
--   camp, tools, open   what the item is for (Data\ItemUses.lua)
--   quest               bound to a quest, marked in its bag slot as a quest item or the start of a quest
--                       (the game's gold border or «!»), or of the type «Quest» and asked for by a quest in
--                       the log (Scan.QuestNeeds). Only these go to «Quest items»: what the game
--                       files under quests and no quest of the log needs (a leftover, a key) goes by its
--                       type to «Miscellaneous»
--   noprice             grey without a vendor price, not a weapon or armor: never junk
--   junk                grey with a vendor price
--   boe                 a weapon or a piece of armor of green quality or better that binds when equipped and
--                       is not bound yet (its bag slot says so): a piece once worn cannot go to the auction
--   cooking, alchemy    a reagent of that profession's recipes whose type has no group of its own
--                       (Data\ProfessionReagents.lua: raw fish, vials)
G.CONDITIONS = { "sets", "camp", "tools", "quest", "open", "noprice", "junk", "boe", "cooking", "alchemy" }
G.CONDITION_GROUP = { sets = "sets", camp = "camp", tools = "tools", quest = "quest", open = "chests", noprice = "misc",
                      junk = "vendor", boe = "auction", cooking = "cooking", alchemy = "alchemy" }
-- The group a condition sends an item to now.
function G.ConditionGroup(id) return condGroup[id] end

-- The group an item type comes with: its own entry, else its class's, else «Miscellaneous».
local TYPE_GROUP = {
  ["0:1"] = "potions", ["0:2"] = "elixirs", ["0:3"] = "elixirs", ["0:5"] = "food",
  ["0:7"] = "potions",                             -- bandages heal in a fight, beside the healing potions
  ["2:14"] = "tools", ["2:20"] = "tools",          -- the game's «miscellaneous» weapons (picks, hammers, skinning knives), fishing poles
  ["7:1"] = "parts", ["7:2"] = "consumables",      -- explosives are thrown, not crafted with
  ["7:5"] = "cloth", ["7:6"] = "leather", ["7:7"] = "metal", ["7:8"] = "cooking", ["7:9"] = "herbs",
  ["7:10"] = "elemental", ["7:12"] = "enchanting",
  ["15:1"] = "reagents",                           -- spell reagents
}
local CLASS_GROUP = { [0] = "consumables", [1] = "bags", [2] = "gear", [4] = "gear", [5] = "reagents", [6] = "reagents",
                      [7] = "materials", [9] = "recipes", [11] = "bags", [12] = "misc" }

-- The key of an item type: "<class>:<subclass>".
function G.TypeKey(cls, sub) return (cls or -1) .. ":" .. (sub or 0) end
function G.DefaultTypeGroup(key)
  return TYPE_GROUP[key] or CLASS_GROUP[tonumber(key:match("^(-?%d+)"))] or G.MISC
end
-- The group of the type now: the one the player chose (a group of his own that is off or deleted does
-- not count), else the one it came with.
function G.TypeGroup(key)
  local g = types[key]
  if g and G.IsGroup(g) and not (customByID[g] and off[g]) then return g end
  return G.DefaultTypeGroup(key)
end

-- The use of a consumable from ns.CONSUMABLE_ORDER (rank * 100000 + amount): its rank (1-5 used in a fight,
-- 6-8 before one, 9-12 provisions) and how much it does, or nil for an item the data does not know.
local USE_STEP = 100000
function G.UseRank(id)
  local v = ns.CONSUMABLE_ORDER and ns.CONSUMABLE_ORDER[id]
  if v then return math.floor(v / USE_STEP), v % USE_STEP end
end
local USE_TIER = { "0:1", "0:1", "0:1", "0:1", "0:1", "0:2", "0:2", "0:2", "0:5", "0:5", "0:5", "0:5" }
local USE_GROUPS = { potions = true, elixirs = true, food = true, consumables = true }
-- Can items of the type go to the group of their use instead of the type's own?
function G.ByUse(key) return USE_GROUPS[G.DefaultTypeGroup(key)] == true end

-- it: { id, cls, sub, q, sell, bind, bound, quest, needed, slotless, set } - class and subclass, quality, vendor
-- price in copper, bind type, whether the bag slot says this copy is already bound, whether the bag slot
-- says it is a quest item, whether a quest in the log asks for
-- it, whether a weapon or a piece of armor has no slot to wear it in, and whether the bag slot says it is
-- saved in an equipment set.
-- Returns the group the item's conditions and type give it, and what decided: "cond" and the
-- condition's id, or "type" and the type's key.
local function Base(it, noPin)
  local c, q = it.cls, it.q or 1
  local sell = it.sell or 0
  local use = ns.ITEM_USE and ns.ITEM_USE[it.id]
  local gear = c == WEAPON or c == ARMOR
  local cg = noPin and condNoPin or condGroup
  if it.set then return cg.sets, "cond", "sets" end
  if use == "camp" then return cg.camp, "cond", "camp" end
  if use == "tools" then return cg.tools, "cond", "tools" end
  if it.bind == BIND_QUEST or it.quest or (it.needed and c == QUESTITEM) then return cg.quest, "cond", "quest" end
  if use == "open" then return cg.open, "cond", "open" end
  if q == 0 and c ~= QUESTITEM then
    if sell > 0 then return cg.junk, "cond", "junk" end
    if not gear then return cg.noprice, "cond", "noprice" end
  end
  -- a stone a class conjures is armor to the game and a poultice a trade good: both are used up
  local key = use == "consumables" and G.TypeKey(CONSUMABLE, 8) or G.TypeKey(c, it.sub)
  local default = G.DefaultTypeGroup(key)
  -- a consumable goes to the group of its use (ns.CONSUMABLE_ORDER, from the game's spell data): a rum that
  -- buffs is a preparation, a drink that only gets one drunk is provisions. Only the group it comes with
  -- changes: its type stays its own (the reason, «everything like it», the player's choice for that type)
  local tier = USE_TIER[G.UseRank(it.id) or 0]
  if tier and USE_GROUPS[default] then default = G.DefaultTypeGroup(tier) end
  if gear and default == "gear" then
    if it.slotless then
      default = G.MISC                               -- a token or a stone the game files under armor
    elseif it.bind == BIND_ON_EQUIP and not it.bound and q >= 2 then
      return cg.boe, "cond", "boe"
    end
  end
  if default == "materials" or default == G.MISC then
    local prof = ns.REAGENT_GROUP and ns.REAGENT_GROUP[it.id]
    if prof then return cg[prof], "cond", prof end
  end
  local g = types[key]
  if g and G.IsGroup(g) and not (customByID[g] and off[g]) and not (noPin and g == G.PINNED) then return g, "type", key end
  return default, "type", key
end

-- noPin: as for a window without «Pinned».
function G.BaseGroup(it, noPin) return (Base(it, noPin)) end
-- What gives the item its group: "cond", condition id - or "type", type key.
function G.Reason(it)
  local _, kind, id = Base(it)
  return kind, id
end

G.Configure()

---------------------------------------------------------------- the player's moves and words
-- Is one of the words in the item's name? c: { words }; it: { name }.
-- (The name in lower case is worked out once and left in it.lower: every group with words asks for it.)
function G.Takes(c, it)
  if type(c.words) == "table" and it.name then
    local name = it.lower
    if not name then
      name = ns.Lower(it.name)
      it.lower = name
    end
    for _, w in ipairs(c.words) do
      if w ~= "" and name:find(w, 1, true) then return true end
    end
  end
  return false
end

-- The first group, from the top of the list, that names a word of the item's name. A group of the
-- player's own that is off takes nothing; a built-in one that is off passes the item on (G.Resolve).
local function WordGroup(it, before, noPin)
  for _, f in ipairs(worded) do
    if f.id == before then return nil end
    if not (customByID[f.id] and off[f.id]) and not (noPin and f.id == G.PINNED) and G.Takes(f, it) then return f.id end
  end
end
function G.WordsFor(it, noPin)
  local id = WordGroup(it, nil, noPin)
  return id and G.Resolve(id)
end

-- The group that takes the item by a word, as it is in the list (shown or not), and that word.
function G.WordHit(it)
  local id = WordGroup(it)
  if not id then return nil end
  for _, w in ipairs(G.WordsOf(id)) do
    if G.Takes({ words = { w } }, it) then return id, w end
  end
  return id
end

-- Does a group above «group» in the list take the item by a word?
function G.TakenAbove(group, it) return WordGroup(it, group) ~= nil end

-- The group an item belongs to, shown or not: a built-in group that is off still owns its items (they
-- are shown in a broader one, G.GroupOf).
function G.OwnerOf(rules, it, base)
  local r = rules and rules[it.id]
  if r and G.IsGroup(r) and not (customByID[r] and off[r]) then return r end
  return WordGroup(it) or base or G.MISC
end

-- The group an item is shown in. it: { id, name }; base: the group its conditions and type give it
-- (G.BaseGroup). A move into a group of the player's own that is off or deleted does not count, and a
-- built-in group that is off passes its items on (G.Resolve).
-- noPin: as for a window without «Pinned» (base then comes from G.BaseGroup(it, true)).
function G.GroupOf(rules, it, base, noPin)
  local r = rules and rules[it.id]
  if r and G.IsGroup(r) and not (customByID[r] and off[r]) and not (noPin and r == G.PINNED) then return G.Resolve(r) end
  return G.WordsFor(it, noPin) or G.Resolve(base or G.MISC)
end

-- Remembers that the player moved itemID to group. Moving it back to where it would be without the
-- rule (home) removes the rule.
function G.SetRule(rules, itemID, group, home)
  if not G.IsGroup(group) then return false end
  if group == home then rules[itemID] = nil else rules[itemID] = group end
  return true
end

-- The words of a group from what the player typed («scroll, bandage»): lower case, no empty ones.
function G.ParseWords(text)
  local words = {}
  for w in (text or ""):gmatch("[^,;]+") do
    w = ns.Lower((w:gsub("^%s+", ""):gsub("%s+$", "")))
    if w ~= "" then table.insert(words, w) end
  end
  return words
end

---------------------------------------------------------------- order inside a group
-- By kind (the name without its first word when that word is only a strength like «Minor», «Greater»,
-- «Слабое», «Сильное»), then strength (item level, higher first), then item number, bigger stack first,
-- then slot.
local STRENGTH = {}
for _, w in ipairs({ "minor", "lesser", "greater", "major", "superior", "elixir", "potion", "flask", "mighty", "strong",
                     "слабое", "слабый", "слабая", "малое", "малый", "малая", "сильное", "сильный", "сильная", "мощное",
                     "мощный", "мощная", "большое", "большой", "большая", "превосходное", "превосходный", "отличное",
                     "отличный", "зелье", "простое", "простой", "простая", "простые" }) do STRENGTH[w] = true end
-- Sorting asks for the kind of the same names again and again (two per comparison, every time a window
-- lays out), so each name is worked out once and kept: a player's bags hold a few hundred names.
local kindOf = {}
function G.KindOf(name)
  name = name or ""
  local kind = kindOf[name]
  if not kind then
    local words = {}
    for w in ns.Lower(name):gmatch("%S+") do
      if not STRENGTH[w] then table.insert(words, w) end
    end
    kind = table.concat(words, " ")
    kindOf[name] = kind
  end
  return kind
end

function G.Less(a, b)
  local ka, kb = G.KindOf(a.name), G.KindOf(b.name)
  if ka ~= kb then return ka < kb end
  if (a.ilvl or 0) ~= (b.ilvl or 0) then return (a.ilvl or 0) > (b.ilvl or 0) end
  if a.itemID ~= b.itemID then return a.itemID < b.itemID end
  if (a.count or 0) ~= (b.count or 0) then return (a.count or 0) > (b.count or 0) end
  return (a.order or 0) < (b.order or 0)
end

function G.CampLess(a, b)
  local order = ns.CAMP_ORDER
  local pa, pb = order[a.itemID] or math.huge, order[b.itemID] or math.huge
  if pa ~= pb then return pa < pb end
  return G.Less(a, b)
end

-- Consumables: by use (healing, bandages, mana, both, a fight's tricks; buffs, utility, gear; food, food
-- with drink, water, alcohol), then weaker first (how much it heals, restores or lasts), then kind and item
-- level, weaker first. What the data does not know comes after, by kind, weaker first.
function G.UseLess(a, b)
  local ra, va = G.UseRank(a.itemID)
  local rb, vb = G.UseRank(b.itemID)
  ra, rb = ra or math.huge, rb or math.huge
  if ra ~= rb then return ra < rb end
  if (va or 0) ~= (vb or 0) then return (va or 0) < (vb or 0) end
  local ka, kb = G.KindOf(a.name), G.KindOf(b.name)
  if ka ~= kb then return ka < kb end
  if (a.ilvl or 0) ~= (b.ilvl or 0) then return (a.ilvl or 0) < (b.ilvl or 0) end
  if a.itemID ~= b.itemID then return a.itemID < b.itemID end
  if (a.count or 0) ~= (b.count or 0) then return (a.count or 0) > (b.count or 0) end
  return (a.order or 0) < (b.order or 0)
end

-- Tools: the others first as G.Less has them, then each tool that has things used on it (a fishing pole)
-- with them right after it (lures, ns.TOOL_KIN: the tool's type and the skill a lure gives), weaker first.
local TOOL_FAMILIES
local function ToolFamily(e)
  if not TOOL_FAMILIES then
    TOOL_FAMILIES = {}
    for _, kin in pairs(ns.TOOL_KIN or {}) do TOOL_FAMILIES[kin[1]] = true end
  end
  local kin = ns.TOOL_KIN and ns.TOOL_KIN[e.itemID]
  if kin then return kin[1], 1, kin[2] or 0 end
  local st = e.stack
  local key = st and st.cls and G.TypeKey(st.cls, st.sub)
  if key and TOOL_FAMILIES[key] then return key, 0, 0 end
end
function G.ToolLess(a, b)
  local fa, pa, va = ToolFamily(a)
  local fb, pb, vb = ToolFamily(b)
  if (fa ~= nil) ~= (fb ~= nil) then return fb ~= nil end
  if not fa then return G.Less(a, b) end
  if fa ~= fb then return fa < fb end
  if pa ~= pb then return pa < pb end
  if va ~= vb then return va < vb end
  if (a.ilvl or 0) ~= (b.ilvl or 0) then return (a.ilvl or 0) < (b.ilvl or 0) end
  return G.Less(a, b)
end

local LESS = { camp = G.CampLess, tools = G.ToolLess, potions = G.UseLess, elixirs = G.UseLess, food = G.UseLess,
               consumables = G.UseLess }
-- How a group's items line up.
function G.LessFor(group) return LESS[group] or G.Less end

-- Lower case for Latin and Russian letters, byte by byte (string.lower depends on the C locale and
-- can break UTF-8).
function ns.Lower(s)
  s = (s or ""):gsub("[A-Z]", function(c) return string.char(c:byte() + 32) end)
  s = s:gsub("\208([\144-\175])", function(c)          -- А..Я
    local b = c:byte()
    if b <= 159 then return "\208" .. string.char(b + 32) end   -- А..П -> а..п
    return "\209" .. string.char(b - 32)                         -- Р..Я -> р..я
  end)
  s = s:gsub("\208\129", "\209\145")                   -- Ё -> ё
  return s
end
