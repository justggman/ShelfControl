-- Edits: what the player changed about groups and about where things go - one entry per change, for the
-- numbers on the tabs, for «Изменено» and for «Как было изначально» of one group.
--   "groups"   the groups themselves: made, named, hidden, moved to a section, «даже пустую», the order;
--              the sections: made, named, «каждая группа с новой строки»
--   "sorting"  where a thing goes: put by hand, by a word, by a property, by a type
-- An entry is what Changes.Of gives ({ id, tab, name, value, old, Revert }) with «group» or «section»:
-- the one it is about.
local _, ns = ...
local Setup, G, T = ns.Setup, ns.Groups, ns.L

local Edits = {}
Setup.GroupEdits = Edits

local function Map(key)
  local t = ns.db.settings[key]
  return type(t) == "table" and t or {}
end

local function Sorted(map)
  local keys = {}
  for k in pairs(map) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  return keys
end

local function Q(name) return T.QUOTED:format(name) end
local function InGroup(id) return T.SET_EDIT_IN:format(G.GroupName(id)) end

-- Is the saved order another one than the order things come in?
local function Reordered(saved, default)
  if type(saved) ~= "table" then return false end
  local now = G.Order(saved, default)
  for i, id in ipairs(default) do
    if now[i] ~= id then return true end
  end
  return false
end

---------------------------------------------------------------- the groups themselves
function Edits.Groups()
  local list, s = {}, ns.db.settings
  local function Add(e) e.tab = "groups"; list[#list + 1] = e end

  for _, id in ipairs(G.AllSections()) do
    local name = Q(G.SectionName(id))
    if G.IsCustomSection(id) then
      Add({ id = "sec.new." .. id, section = id, made = true, name = T.SET_EDIT_SECTION:format(name), value = T.SET_EDIT_MADE_SECTION,
            old = T.SET_EDIT_NONE, back = T.SET_CHANGED_DELETE_SECTION, Revert = function() ns.DeleteSection(id) end })
    elseif Map("sectionNames")[id] then
      Add({ id = "sec.name." .. id, section = id, name = T.SET_EDIT_SECTION_NAME:format(Q(G.DefaultSectionName(id))),
            value = G.SectionName(id), old = G.DefaultSectionName(id),
            Revert = function() ns.SetSectionName(id, "") end })
    end
    if ns.SectionRows(id) then
      Add({ id = "sec.rows." .. id, section = id, name = T.SET_EDIT_SECTION:format(name), value = T.SET_SECTION_ROWS,
            old = T.SET_EDIT_OFF, Revert = function() ns.SetSectionRows(id, false) end })
    end
  end

  local groups = G.AllGroups()
  groups[#groups + 1] = G.PINNED
  for _, id in ipairs(groups) do
    local name = T.SET_EDIT_GROUP:format(Q(G.GroupName(id)))
    if G.IsCustom(id) then
      Add({ id = "grp.new." .. id, group = id, made = true, name = name, value = T.SET_EDIT_MADE, old = T.SET_EDIT_NONE,
            back = T.SET_CHANGED_DELETE_GROUP,
            Revert = function() Setup.DeletedGroups.Delete(id) end })
    else
      if Map("groupNames")[id] then
        Add({ id = "grp.name." .. id, group = id, name = T.SET_EDIT_GROUP_NAME:format(Q(G.DefaultGroupName(id))),
              value = G.GroupName(id), old = G.DefaultGroupName(id), Revert = function() ns.SetGroupName(id, "") end })
      end
      if Map("groupSections")[id] and G.SectionOf(id) ~= G.SECTION_OF[id] then
        Add({ id = "grp.sec." .. id, group = id, name = name, value = T.SET_EDIT_IN_SECTION:format(G.SectionName(G.SectionOf(id))),
              old = G.SectionName(G.SECTION_OF[id]), Revert = function() ns.SetGroupSection(id, G.SECTION_OF[id]) end })
      end
    end
    if not G.IsOn(id) then
      Add({ id = "grp.off." .. id, group = id, name = name, value = T.SET_EDIT_HIDDEN, old = T.SET_EDIT_SHOWN,
            Revert = function() ns.SetGroupOn(id, true) end })
    end
    local always = Map("groupsAlways")[id]
    if always ~= nil and always ~= G.DefaultAlways(id) then
      Add({ id = "grp.always." .. id, group = id, name = name,
            value = always and T.SET_GROUP_ALWAYS or T.SET_EDIT_NOT_ALWAYS, old = always and T.SET_EDIT_OFF or T.SET_GROUP_ALWAYS,
            Revert = function() ns.SetGroupAlways(id, G.DefaultAlways(id)) end })
    end
  end

  if Reordered(s.groupOrder, G.AllGroups()) or Reordered(s.sectionOrder, G.AllSections()) then
    Add({ id = "order", name = T.SET_EDIT_ORDER, value = T.SET_EDIT_OWN, old = T.SET_EDIT_USUAL,
          back = T.SET_CHANGED_BACK_ORDER,
          Revert = function()
            s.groupOrder, s.sectionOrder = nil, nil
            ns.OnSettingChanged("groups")
          end })
  end
  return list
end

---------------------------------------------------------------- where things go
function Edits.Sorting()
  local list = {}
  local function Add(e) e.tab = "sorting"; list[#list + 1] = e end

  local rules = ns.db.rules
  for _, item in ipairs(Sorted(rules)) do
    local group = rules[item]
    if G.IsGroup(group) then
      Add({ id = "rule." .. item, group = group, item = item, name = ns.ItemName(item), value = InGroup(group),
            old = T.SET_EDIT_BY_RULES, Revert = function() ns.SetItemGroup(item, nil) end })
    end
  end
  local worded = { G.PINNED }
  for _, id in ipairs(G.Listed()) do worded[#worded + 1] = id end
  for _, id in ipairs(worded) do
    for _, word in ipairs(G.WordsOf(id)) do
      Add({ id = "word." .. id .. "." .. word, group = id, name = T.SET_EDIT_WORD:format(Q(word)), value = InGroup(id),
            old = T.SET_EDIT_NONE, back = T.SET_CHANGED_DROP_WORD,
            Revert = function() Setup.GroupsModel.DropWord(id, word) end })
    end
  end
  for _, cond in ipairs(G.CONDITIONS) do
    local group = G.ConditionGroup(cond)
    if group ~= G.CONDITION_GROUP[cond] then
      Add({ id = "cond." .. cond, group = group, name = T["cond." .. cond], value = InGroup(group),
            old = G.GroupName(G.CONDITION_GROUP[cond]), Revert = function() ns.SetConditionGroup(cond, G.CONDITION_GROUP[cond]) end })
    end
  end
  for _, key in ipairs(Sorted(Map("groupTypes"))) do
    local group = G.TypeGroup(key)
    -- a consumable type kept in its own group is a choice too: its items no longer go by their use, and
    -- taken back they do again
    if group ~= G.DefaultTypeGroup(key) or G.ByUse(key) then
      Add({ id = "type." .. key, group = group, name = ns.TypeName(key), value = InGroup(group),
            old = G.ByUse(key) and T.SET_EDIT_BY_USE or G.GroupName(G.DefaultTypeGroup(key)), Revert = function() ns.SetTypeGroup(key, nil) end })
    end
  end
  return list
end

-- Everything changed about one group, on both tabs, with the settings of its page («Pinned»: where the
-- strip stands). A group of the player's own is not «turned back» by deleting it: its «made» entry is
-- left out.
function Edits.OfGroup(group)
  local list = {}
  for _, e in ipairs(Setup.Changes.Of("groups")) do
    if e.group == group and not e.made then list[#list + 1] = e end
  end
  for _, e in ipairs(Edits.Sorting()) do
    if e.group == group then list[#list + 1] = e end
  end
  return list
end

function Edits.OfSection(section)
  local list = {}
  for _, e in ipairs(Edits.Groups()) do
    if e.section == section and not G.IsCustomSection(section) then list[#list + 1] = e end
  end
  return list
end

function Edits.Revert(list)
  for _, e in ipairs(list) do e.Revert() end
end

Setup.Changes.Provide("groups", Edits.Groups)
Setup.Changes.Provide("sorting", Edits.Sorting)
