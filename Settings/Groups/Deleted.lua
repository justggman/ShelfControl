-- Deleted: the groups of his own the player deleted. The last ten are kept with the profile
-- (settings.deletedGroups), each with all it had, so that «Изменено» can bring one back:
--   { name, section, words, items = { itemID, ... }, types = { key, ... }, conditions = { id, ... }, at = time() }
local _, ns = ...
local Setup, G = ns.Setup, ns.Groups

local Deleted = {}
Setup.DeletedGroups = Deleted

local KEPT = 10

local function Keys(map, group)
  local keys = {}
  for k, g in pairs(type(map) == "table" and map or {}) do
    if g == group then keys[#keys + 1] = k end
  end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  return keys
end

function Deleted.List()
  local list = ns.db.settings.deletedGroups
  return type(list) == "table" and list or {}
end

-- Deletes a group of the player's own, remembering it first.
function Deleted.Delete(id)
  if not G.IsCustom(id) then return false end
  local s = ns.db.settings
  local words = {}
  for i, w in ipairs(G.WordsOf(id)) do words[i] = w end
  local rec = { name = G.GroupName(id), section = G.SectionOf(id), words = words, items = Keys(ns.db.rules, id),
                types = Keys(s.groupTypes, id), conditions = Keys(s.conditionGroups, id), at = time() }
  if not ns.DeleteGroup(id) then return false end
  local list = type(s.deletedGroups) == "table" and s.deletedGroups or {}
  table.insert(list, 1, rec)
  while #list > KEPT do table.remove(list) end
  s.deletedGroups = list
  if Setup.Refresh then Setup.Refresh() end
  return true
end

-- Brings the i-th deleted group back: a new group with the old name (or the nearest free one) and all it
-- had that nothing else took meanwhile. -> the new group's record.
function Deleted.Restore(i)
  local list = Deleted.List()
  local rec = list[i]
  if type(rec) ~= "table" then return nil end
  local name = Setup.GroupsModel.FreeName(rec.name or "?", function(n) return ns.CheckGroupName(n) ~= nil end)
  local c = ns.AddGroup(name, rec.section)
  if not c then return nil end
  table.remove(list, i)
  if #list == 0 then ns.db.settings.deletedGroups = nil end
  if type(rec.words) == "table" and #rec.words > 0 then ns.SetGroupWords(c.id, table.concat(rec.words, ",")) end
  for _, item in ipairs(type(rec.items) == "table" and rec.items or {}) do
    if ns.db.rules[item] == nil then ns.db.rules[item] = c.id end
  end
  local types = {}
  for _, key in ipairs(type(rec.types) == "table" and rec.types or {}) do
    if G.TypeGroup(key) == G.DefaultTypeGroup(key) then types[#types + 1] = key end
  end
  if #types > 0 then ns.SetTypeGroup(types, c.id) end
  for _, cond in ipairs(type(rec.conditions) == "table" and rec.conditions or {}) do
    if G.ConditionGroup(cond) == G.CONDITION_GROUP[cond] then ns.SetConditionGroup(cond, c.id) end
  end
  ns.OnSettingChanged("groups")
  return c
end
