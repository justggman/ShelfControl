-- Changes: what the player changed in the profile in use - the list «Изменено» shows and the numbers on
-- the tabs. A tab's changes come from providers: the catalog's settings here, the groups and the sorting
-- from their own files (Changes.Provide).
--   Changes.Of(tab) -> { { id, tab, name, value, old, at (time() of the change, nil: not known),
--                          setting (the catalog's one, if it is one), Revert() } }
-- A setting is changed while its value differs from «как было изначально». When it was changed is kept
-- with the profile: settings.stamps[id] = { v = the value as text, t = time() }.
local _, ns = ...
local Setup = ns.Setup
local Catalog = Setup.Catalog

local Changes = { providers = {} }
Setup.Changes = Changes

function Changes.Provide(tab, fn)
  Changes.providers[tab] = Changes.providers[tab] or {}
  table.insert(Changes.providers[tab], fn)
end

local function Text(v)
  if type(v) == "table" then
    local parts = {}
    for i, x in ipairs(v) do parts[i] = type(x) == "number" and string.format("%.3f", x) or tostring(x) end
    return table.concat(parts, " ")
  end
  if type(v) == "number" then return string.format("%.3f", v) end
  return tostring(v)
end

local function Stamps(make)
  local s = ns.db.settings
  if type(s.stamps) ~= "table" then
    if not make then return {} end
    s.stamps = {}
  end
  return s.stamps
end

-- Brings the dates up to what is changed now. quiet: what is found changed with no date gets none (the
-- profile was only just read: nobody knows when).
function Changes.Sync(quiet)
  if not ns.db then return end
  local stamps = Stamps(true)
  for _, s in ipairs(Catalog.list) do
    if s.journal ~= false then
      local was = stamps[s.id]
      if not s:Changed() then
        stamps[s.id] = nil
      else
        local v = Text(s:Get())
        if type(was) ~= "table" or was.v ~= v then
          stamps[s.id] = { v = v, t = (not quiet) and time() or nil }
        end
      end
    end
  end
  if not next(stamps) then ns.db.settings.stamps = nil end
end

Changes.Provide("*", function(tab)
  local list, stamps = {}, Stamps()
  for _, s in ipairs(Catalog.list) do
    if s.tab == tab and s.journal ~= false and s:Changed() then
      local stamp = stamps[s.id]
      list[#list + 1] = { id = s.id, tab = tab, name = s:Name(), value = s:Say(), old = s:Say(s:Default()),
                          at = type(stamp) == "table" and stamp.t or nil, setting = s, group = s.group,
                          Revert = function() s:Reset() end }
    end
  end
  return list
end)

function Changes.Of(tab)
  local list = {}
  for _, key in ipairs({ "*", tab }) do
    for _, fn in ipairs(Changes.providers[key] or {}) do
      for _, c in ipairs(fn(tab) or {}) do list[#list + 1] = c end
    end
  end
  return list
end

-- The same, the newest change first; what has no date keeps its order under the dated.
function Changes.Sorted(tab)
  local list = Changes.Of(tab)
  for i, c in ipairs(list) do c.nth = i end
  table.sort(list, function(a, b)
    if (a.at or 0) ~= (b.at or 0) then return (a.at or 0) > (b.at or 0) end
    return a.nth < b.nth
  end)
  return list
end

function Changes.Count(tab) return #Changes.Of(tab) end

function Changes.Total()
  local n = 0
  for _, tab in ipairs(Setup.TABS) do
    if tab.id ~= "changed" then n = n + Changes.Count(tab.id) end
  end
  return n
end

function Changes.RevertTab(tab)
  for _, c in ipairs(Changes.Of(tab)) do c.Revert() end
end

function Changes.RevertAll()
  for _, tab in ipairs(Setup.TABS) do
    if tab.id ~= "changed" then Changes.RevertTab(tab.id) end
  end
end

-- The numbers on the tabs: how much is changed on each, and in all on «Изменено».
for _, tab in ipairs(Setup.TABS) do
  local id = tab.id
  Setup.counters[id] = function()
    local n = id == "changed" and Changes.Total() or Changes.Count(id)
    return n > 0 and n or nil
  end
end

-- A setting changed, whoever changed it (ns.OnSettingChanged tells).
function Setup.Changed()
  Changes.Sync()
  if Setup.Refresh then Setup.Refresh() end
end
