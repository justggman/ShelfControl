-- GroupRules: what the settings show about a group's rules, and the moves of a rule, a group or a section.
-- Both the old window (Settings\Pages.lua) and the panel of the settings mode (Settings\LiveParts.lua)
-- read these; the changes themselves are in Settings\Actions.lua.
local _, ns = ...
local G, T = ns.Groups, ns.L

function ns.ItemIcon(id)
  if C_Item and C_Item.GetItemInfoInstant then return (select(5, C_Item.GetItemInfoInstant(id))) end
  return GetItemIcon and GetItemIcon(id) or nil
end

---------------------------------------------------------------- the order of sections and groups
-- A row dragged onto another one ("s:<section>" or "g:<group>"): a section takes the place of a section, a
-- group the place of a group of its section, and a group dropped on the row of another section goes into
-- that section. across: a group dropped on a group of another section goes there too, to that group's place.
function ns.CanMoveRow(key, onto, across)
  local kind, id = key:match("^(%a):(.+)$")
  local kind2, to = onto:match("^(%a):(.+)$")
  if not kind or not kind2 then return false end
  if kind == "g" and kind2 == "s" then return G.SectionOf(id) ~= to, "into", id, to end
  if kind ~= kind2 or id == to then return false end
  if kind == "g" and G.SectionOf(id) ~= G.SectionOf(to) then
    if not across then return false end
    return true, "across", id, to
  end
  return true, kind == "s" and "section" or "group", id, to
end

function ns.MoveRow(key, onto, across)
  local ok, kind, id, to = ns.CanMoveRow(key, onto, across)
  if not ok then return false end
  if kind == "into" then return ns.SetGroupSection(id, to) end
  if kind == "across" then
    if not ns.SetGroupSection(id, G.SectionOf(to)) then return false end
    kind = "group"
  end
  return ns.MoveInOrder(kind, id, to)
end

---------------------------------------------------------------- what sends an item to a group
-- The conditions and the item types whose group this is now, as rows the player can move to another group.
-- The types of one class that are mostly here are one row («Weapon, except: Fishing Pole»). The key of a
-- row says what it is: "c:<condition>", "t:<type>" or "k:<class>". A row that came from another group has
-- «note» (where it usually is) and can be sent back.
local function TypesHere(cls, group)
  local here, away = {}, {}
  for _, sub in ipairs(cls.subs) do
    local key = G.TypeKey(cls.id, sub.id)
    table.insert(G.TypeGroup(key) == group and here or away, key)
  end
  return here, away
end

local function ClassName(cls) return cls[ns.language] or cls.enUS end
local function SubName(key) return (select(2, ns.TypeNames(key))) end

-- Where the types usually are, when it is not this group: the name of that group (several: no name).
local function Usual(keys, group)
  local home, moved
  for _, key in ipairs(keys) do
    local def = G.DefaultTypeGroup(key)
    if def ~= group then
      if moved and home ~= def then home = nil elseif not moved then home = def end
      moved = true
    end
  end
  return moved, home
end

function ns.RuleRows(group)
  local rows = {}
  local function Add(key, text, moved, home)
    table.insert(rows, { key = key, text = text, icon = false, back = moved or false,
                         note = home and T.F("RULE_USUALLY", G.GroupName(home)) or nil })
  end
  for _, cond in ipairs(G.CONDITIONS) do
    if G.ConditionGroup(cond) == group then
      local home = G.CONDITION_GROUP[cond]
      Add("c:" .. cond, T["cond." .. cond], home ~= group, home ~= group and home or nil)
    end
  end
  for _, cls in ipairs(ns.ITEM_TYPES) do
    local here, away = TypesHere(cls, group)
    if #here > 1 and #away < #here then
      local text = ClassName(cls)
      if #away > 0 then
        local names = {}
        for i, key in ipairs(away) do names[i] = SubName(key) end
        text = T.F("RULE_CLASS_BUT", text, table.concat(names, ", "))
      end
      Add("k:" .. cls.id, text, Usual(here, group))
    else
      for _, key in ipairs(here) do Add("t:" .. key, ns.TypeName(key), Usual({ key }, group)) end
    end
  end
  return rows
end

-- The single items the player moved here by dropping them on the label of the group.
function ns.MovedItems(group)
  local items = {}
  for id, g in pairs(ns.db.rules) do
    if g == group then table.insert(items, { key = id, text = ns.ItemName(id), icon = ns.ItemIcon(id) }) end
  end
  table.sort(items, function(a, b) return a.text < b.text end)
  return items
end

-- A row of either list goes from «from» to another group (to nil: where it usually is).
function ns.MoveRule(key, from, to)
  local kind, id = tostring(key):match("^(%a):(.+)$")
  if kind == "c" then
    ns.SetConditionGroup(id, to or G.CONDITION_GROUP[id])
  elseif kind == "t" then
    ns.SetTypeGroup(id, to)
  elseif kind == "k" then
    for _, cls in ipairs(ns.ITEM_TYPES) do
      if tostring(cls.id) == id then ns.SetTypeGroup((TypesHere(cls, from)), to) end
    end
  else
    ns.SetItemGroup(key, to)
  end
end

-- What could be brought here: the conditions and the item types of other groups, each with the group it
-- is in now. A condition has cond = true (the panel lists the two kinds under their own headings).
function ns.OtherRules(group)
  local items = {}
  for _, cond in ipairs(G.CONDITIONS) do
    local now = G.ConditionGroup(cond)
    if now ~= group then
      table.insert(items, { key = "c:" .. cond, cond = true, label = T.F("RULE_NOW", T["cond." .. cond], G.GroupName(now)) })
    end
  end
  for _, cls in ipairs(ns.ITEM_TYPES) do
    local _, away = TypesHere(cls, group)
    if #away > 0 then table.insert(items, { isHeader = true, label = ClassName(cls) }) end
    for _, key in ipairs(away) do
      table.insert(items, { key = "t:" .. key, label = T.F("RULE_NOW", SubName(key), G.GroupName(G.TypeGroup(key))) })
    end
  end
  return items
end
