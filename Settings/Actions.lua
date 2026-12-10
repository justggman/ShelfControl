-- Actions: everything that changes a setting or one of the player's lists (groups, sections, names,
-- words, item types, conditions, moves), and what the open windows do about it. The panel of the settings mode (Settings\Live*.lua) and the windows
-- themselves (a click on a header, a drag of a label) call these; nothing else writes those parts of the
-- saved data.
local _, ns = ...
local G, St, T = ns.Groups, ns.Style, ns.L

local function Wipe(t) for k in pairs(t) do t[k] = nil end end
local function Trim(s) return ((s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

---------------------------------------------------------------- applying a change
-- Open windows take the settings in: scale, background, buttons, the keys, a new layout (the layout
-- itself waits for the end of a fight, see Window:Relayout).
local function ApplyToWindows()
  for _, w in ipairs(ns.AllWindows()) do
    if w:IsShown() then
      w:ApplyScale()
      St.ApplyBackground(w.frame)
      if w.opts.onOpen then w.opts.onOpen(w) end
    end
  end
  if ns.RefreshKeyring then ns.RefreshKeyring() end
  if ns.RelayoutAll then ns.RelayoutAll() end
end

-- A setting changed (key: which one, nil: any of them). ns.SetOpt calls this.
function ns.OnSettingChanged(key)
  if ns.Setup and ns.Setup.Changed then ns.Setup.Changed() end   -- the settings window and its dates
  -- the texts and the look change when the interface is loaded again
  if key == "language" or key == "theme" then return end
  if ns.OPEN_WITH[key] then return end   -- read when a window opens (Features\OpenWith.lua)
  if key == "bagColors" or key == "bgOpacity" then   -- changes many times while it is being picked: no new layout
    for _, w in ipairs(ns.AllWindows()) do
      if w:IsShown() then
        St.ApplyBackground(w.frame)
        w:Paint()
      end
    end
    return
  end
  ns.ApplyGroupSettings()
  if key == "anchor" or key == "bankSame" then
    for _, w in ipairs(ns.AllWindows()) do w:Reanchor() end
  end
  ApplyToWindows()
  if InCombatLockdown() then ns.AfterCombat("settings", ApplyToWindows) end
end

---------------------------------------------------------------- groups: visibility and order
local function GroupOrder() return G.Order(ns.db.settings.groupOrder, G.AllGroups()) end
function ns.SectionOrder() return G.Order(ns.db.settings.sectionOrder, G.AllSections()) end

-- The groups of a section, in their order.
function ns.SectionGroups(section)
  local list = {}
  for _, id in ipairs(GroupOrder()) do
    if G.SectionOf(id) == section then table.insert(list, id) end
  end
  return list
end

-- The rows of a menu of groups: the groups that are on, under the names of their sections. except: the
-- group that is not offered.
function ns.GroupRows(except)
  local rows = {}
  for _, sec in ipairs(ns.SectionOrder()) do
    local first = true
    for _, id in ipairs(ns.SectionGroups(sec)) do
      if id ~= except and G.IsOn(id) then
        if first then table.insert(rows, { header = true, text = G.SectionName(sec) }) end
        first = false
        table.insert(rows, { key = id, text = G.GroupName(id) })
      end
    end
  end
  return rows
end

-- A group that is off shows its items in a broader one (Logic\Groups.lua). «Miscellaneous» is never off.
function ns.SetGroupOn(id, on)
  if id == G.MISC or not G.IsGroup(id) then return false end
  local s = ns.db.settings
  local off = type(s.groupsOff) == "table" and s.groupsOff or {}
  off[id] = (not on) or nil
  s.groupsOff = next(off) and off or nil
  ns.OnSettingChanged("groups")
  return true
end

-- «Even when empty»: the group is drawn with nothing in it, as a place to drop things into. Kept only
-- where it differs from what the group came with (G.DefaultAlways).
function ns.SetGroupAlways(id, on)
  if not G.IsGroup(id) then return false end
  local s = ns.db.settings
  local map = type(s.groupsAlways) == "table" and s.groupsAlways or {}
  on = on and true or false
  if on == G.DefaultAlways(id) then map[id] = nil else map[id] = on end
  s.groupsAlways = next(map) and map or nil
  ns.OnSettingChanged("groups")
  return true
end

-- A section is shown while any of its groups is on. Switching it off switches all its groups off;
-- the section of «Miscellaneous» stays.
function ns.SectionOn(section)
  for _, id in ipairs(ns.SectionGroups(section)) do
    if G.IsOn(id) then return true end
  end
  return false
end

function ns.SetSectionOn(section, on)
  if not G.IsSection(section) or (not on and section == G.SectionOf(G.MISC)) then return false end
  local s = ns.db.settings
  local off = type(s.groupsOff) == "table" and s.groupsOff or {}
  for _, id in ipairs(ns.SectionGroups(section)) do
    if id ~= G.MISC then off[id] = (not on) or nil end
  end
  s.groupsOff = next(off) and off or nil
  ns.OnSettingChanged("groups")
  return true
end

-- Moves id to the place of «to» in the saved order (after it when moving down, before it when moving
-- up): a section header or a group label dragged onto another one in a window.
function ns.MoveInOrder(kind, id, to)
  if InCombatLockdown() or id == to then return false end
  local key = kind == "section" and "sectionOrder" or "groupOrder"
  local order = G.Order(ns.db.settings[key], kind == "section" and G.AllSections() or G.AllGroups())
  local from, at
  for i, v in ipairs(order) do
    if v == id then from = i end
    if v == to then at = i end
  end
  if not from or not at then return false end
  table.remove(order, from)
  table.insert(order, at, id)
  ns.db.settings[key] = order
  ns.OnSettingChanged("groups")     -- the order also says which of two groups with a word takes an item
  return true
end

function ns.ResetOrder()
  local s = ns.db.settings
  s.sectionOrder, s.groupOrder, s.groupsOff = nil, nil, nil
  ns.OnSettingChanged("groups")
end

-- Every group of the section starts a new row (off: they stand side by side while the width lasts).
function ns.SectionRows(section)
  local rows = ns.db.settings.sectionRows
  return type(rows) == "table" and rows[section] == true
end

function ns.SetSectionRows(section, on)
  if not G.IsSection(section) then return false end
  local s = ns.db.settings
  local rows = type(s.sectionRows) == "table" and s.sectionRows or {}
  rows[section] = on and true or nil
  s.sectionRows = next(rows) and rows or nil
  ns.OnSettingChanged("groups")
  return true
end

---------------------------------------------------------------- names
-- The name as it will be kept, or nil and why not. A name is one line of at most ns.NAME_MAX letters
-- without colour codes; no two groups (or two sections) may have the same one. except: the group or
-- section being named.
ns.NAME_MAX = 24

-- The first n letters of a UTF-8 string (a Russian letter is two bytes).
local function Letters(s, n)
  local i, count = 1, 0
  while i <= #s do
    if count == n then return s:sub(1, i - 1) end
    local b = s:byte(i)
    i = i + (b >= 240 and 4 or b >= 224 and 3 or b >= 192 and 2 or 1)
    count = count + 1
  end
  return s
end

ns.Letters = Letters

local function CleanName(name)
  return Trim(Letters(Trim((name or ""):gsub("|", ""):gsub("[\r\n]", " ")), ns.NAME_MAX))
end

function ns.CheckGroupName(name, except)
  name = CleanName(name)
  if name == "" then return nil, T.OPT_NAME_EMPTY end
  local low = ns.Lower(name)
  for _, id in ipairs(G.AllGroups()) do
    if id ~= except and ns.Lower(G.GroupName(id)) == low then return nil, T.OPT_NAME_TAKEN end
  end
  return name
end

-- The player's name for a built-in group or («u...») his own group. An empty name: the built-in group
-- gets its usual name back; a group of his own keeps the one it has.
function ns.SetGroupName(id, name)
  if not G.IsGroup(id) then return false end
  local s = ns.db.settings
  if CleanName(name) == "" and not G.IsCustom(id) then
    if type(s.groupNames) == "table" then
      s.groupNames[id] = nil
      if not next(s.groupNames) then s.groupNames = nil end
    end
    ns.OnSettingChanged("groups")
    return true
  end
  local clean, err = ns.CheckGroupName(name, id)
  if not clean then return false, err end
  if G.IsCustom(id) then
    for _, c in ipairs(s.customGroups) do
      if c.id == id then c.name = clean end
    end
  elseif clean == G.DefaultGroupName(id) then
    if type(s.groupNames) == "table" then s.groupNames[id] = nil end
  else
    s.groupNames = type(s.groupNames) == "table" and s.groupNames or {}
    s.groupNames[id] = clean
  end
  ns.OnSettingChanged("groups")
  return true
end

function ns.CheckSectionName(name, except)
  name = CleanName(name)
  if name == "" then return nil, T.OPT_NAME_EMPTY end
  local low = ns.Lower(name)
  for _, id in ipairs(G.AllSections()) do
    if id ~= except and ns.Lower(G.SectionName(id)) == low then return nil, T.OPT_NAME_TAKEN end
  end
  return name
end

-- An empty name: a built-in section gets its usual name back; one of the player's own keeps the one it has.
function ns.SetSectionName(id, name)
  if not G.IsSection(id) then return false end
  local s = ns.db.settings
  local clean = CleanName(name)
  if clean ~= "" then
    local err
    clean, err = ns.CheckSectionName(clean, id)
    if not clean then return false, err end
  end
  if G.IsCustomSection(id) then
    for _, c in ipairs(s.customSections) do
      if c.id == id and clean ~= "" then c.name = clean end
    end
    ns.OnSettingChanged("groups")
    return true
  end
  local names = type(s.sectionNames) == "table" and s.sectionNames or {}
  names[id] = (clean ~= "" and clean ~= G.DefaultSectionName(id)) and clean or nil
  s.sectionNames = next(names) and names or nil
  ns.OnSettingChanged("groups")
  return true
end

---------------------------------------------------------------- groups of the player's own, and filters
-- A group of his own: { id = "u<number>", name, section, words }. Like a built-in one it takes what he
-- drops on its label (the moves below), the items whose name has one of its words, and the item types
-- and conditions he gave it. Deleting it sends everything back to where it was.
-- The words of a built-in group: settings.groupFilters[group] = { words }.
-- Item types: settings.groupTypes["<class>:<subclass>"] = the group the player chose for the type.
-- Conditions (G.CONDITIONS): settings.conditionGroups[condition] = the group he chose.
-- Both keep only what differs from the group the type or the condition came with.
local function CustomList()
  local s = ns.db.settings
  s.customGroups = type(s.customGroups) == "table" and s.customGroups or {}
  return s.customGroups
end

local function FindCustom(id)
  for i, c in ipairs(CustomList()) do
    if c.id == id then return c, i end
  end
end

-- section: where the new group stands (default: the section of «Miscellaneous»).
function ns.AddGroup(name, section)
  local clean, err = ns.CheckGroupName(name)
  if not clean then return nil, err end
  local s = ns.db.settings
  s.customSeq = (tonumber(s.customSeq) or 0) + 1     -- an id is never given twice: old moves cannot find a new group
  local c = { id = "u" .. s.customSeq, name = clean, section = G.IsSection(section) and section or G.SectionOf(G.MISC) }
  table.insert(CustomList(), c)
  ns.OnSettingChanged("groups")
  return c
end

-- A group goes to another section: one of the player's own keeps it in its record, a built-in one in
-- settings.groupSections (not kept while it is the section the group came with).
function ns.SetGroupSection(id, section)
  if not G.IsGroup(id) or not G.IsSection(section) then return false end
  local c = FindCustom(id)
  if c then
    c.section = section
  else
    local s = ns.db.settings
    local map = type(s.groupSections) == "table" and s.groupSections or {}
    map[id] = section ~= G.SECTION_OF[id] and section or nil
    s.groupSections = next(map) and map or nil
  end
  ns.OnSettingChanged("groups")
  return true
end

-- A section of his own: { id = "s<number>", name }. It holds the groups he puts in it.
function ns.AddSection(name)
  local clean, err = ns.CheckSectionName(name)
  if not clean then return nil, err end
  local s = ns.db.settings
  s.sectionSeq = (tonumber(s.sectionSeq) or 0) + 1
  local c = { id = "s" .. s.sectionSeq, name = clean }
  s.customSections = type(s.customSections) == "table" and s.customSections or {}
  table.insert(s.customSections, c)
  ns.OnSettingChanged("groups")
  return c
end

-- His section is deleted: its built-in groups go back to the sections they came with, his own groups to
-- the section of «Miscellaneous».
function ns.DeleteSection(id)
  if not G.IsCustomSection(id) then return false end
  local s = ns.db.settings
  for i, c in ipairs(s.customSections) do
    if c.id == id then table.remove(s.customSections, i); break end
  end
  if #s.customSections == 0 then s.customSections = nil end
  for _, c in ipairs(CustomList()) do
    if c.section == id then c.section = G.SECTION_OF[G.MISC] end
  end
  for _, key in ipairs({ "groupSections", "sectionRows" }) do
    local map = s[key]
    if type(map) == "table" then
      for k, v in pairs(map) do
        if k == id or v == id then map[k] = nil end
      end
      if not next(map) then s[key] = nil end
    end
  end
  for _, collapsed in pairs(ns.db.collapsed) do collapsed[id] = nil end
  ns.OnSettingChanged("groups")
  return true
end

-- The group of an item type. key: G.TypeKey(class, subclass), or a list of such keys.
-- group nil: the group each type came with.
function ns.SetTypeGroup(key, group)
  local keys = type(key) == "table" and key or { key }
  if type(keys[1]) ~= "string" or (group ~= nil and not G.IsGroup(group)) then return false end
  local s = ns.db.settings
  local types = type(s.groupTypes) == "table" and s.groupTypes or {}
  for _, k in ipairs(keys) do
    types[k] = group ~= G.DefaultTypeGroup(k) and group or nil
  end
  s.groupTypes = next(types) and types or nil
  ns.OnSettingChanged("groups")
  return true
end

-- The group of a condition (G.CONDITIONS).
function ns.SetConditionGroup(cond, group)
  if not G.CONDITION_GROUP[cond] or not G.IsGroup(group) then return false end
  local s = ns.db.settings
  local map = type(s.conditionGroups) == "table" and s.conditionGroups or {}
  map[cond] = group ~= G.CONDITION_GROUP[cond] and group or nil
  s.conditionGroups = next(map) and map or nil
  ns.OnSettingChanged("groups")
  return true
end

-- The words of a group as the player typed them («scroll, bandage»). A built-in group keeps them in
-- settings.groupFilters, and no entry there when it has none.
function ns.SetGroupWords(id, text)
  local words = G.ParseWords(text)
  words = #words > 0 and words or nil
  local c = FindCustom(id)
  if c then
    c.words = words
  elseif G.SECTION_OF[id] then
    local s = ns.db.settings
    local filters = type(s.groupFilters) == "table" and s.groupFilters or {}
    filters[id] = words and { words = words } or nil
    s.groupFilters = next(filters) and filters or nil
  else
    return false
  end
  ns.OnSettingChanged("groups")
  return true
end

function ns.DeleteGroup(id)
  local c, i = FindCustom(id)
  if not c then return false end
  table.remove(CustomList(), i)
  for item, group in pairs(ns.db.rules) do
    if group == id then ns.db.rules[item] = nil end
  end
  local s = ns.db.settings
  for _, key in ipairs({ "groupTypes", "conditionGroups" }) do
    local map = s[key]
    if type(map) == "table" then
      for k, group in pairs(map) do
        if group == id then map[k] = nil end
      end
      if not next(map) then s[key] = nil end
    end
  end
  for _, key in ipairs({ "groupsOff", "groupsAlways" }) do
    if type(s[key]) == "table" then
      s[key][id] = nil
      if not next(s[key]) then s[key] = nil end
    end
  end
  for _, folded in pairs(ns.db.folded) do folded[id] = nil end
  ns.OnSettingChanged("groups")
  return true
end

---------------------------------------------------------------- the player's moves
-- ns.db.rules: itemID -> the group he dropped the item on (UI\WindowInput.lua, W:DropOnGroup).
-- group nil: the move is forgotten and the item goes back to where the rules put it.
function ns.SetItemGroup(itemID, group)
  if group ~= nil and not G.IsGroup(group) then return false end
  ns.db.rules[itemID] = group
  ns.RelayoutAll()
  return true
end

-- Every move is forgotten: of single items, and of whole types and conditions.
function ns.ResetRules()
  Wipe(ns.db.rules)
  ns.db.settings.groupTypes, ns.db.settings.conditionGroups = nil, nil
  ns.OnSettingChanged("groups")
end

---------------------------------------------------------------- profiles
-- A profile is a set of settings and moves (Core\DB.lua). The standard one is always there and cannot be
-- renamed or deleted; the others are copies the player made. Each character uses one of them.
local function Copy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = Copy(x) end
  return t
end

function ns.ProfileName(id)
  local p = ShelfControlDB.profiles[id]
  return p and p.name or T.PROFILE_STANDARD
end

-- Every profile: the standard one, then the player's by name.
function ns.ProfileList()
  local list = {}
  for id in pairs(ShelfControlDB.profiles) do table.insert(list, id) end
  table.sort(list, function(a, b) return ns.Lower(ns.ProfileName(a)) < ns.Lower(ns.ProfileName(b)) end)
  table.insert(list, 1, ns.STANDARD)
  return list
end

function ns.CheckProfileName(name, except)
  name = CleanName(name)
  if name == "" then return nil, T.OPT_NAME_EMPTY end
  local low = ns.Lower(name)
  for _, id in ipairs(ns.ProfileList()) do
    if id ~= except and ns.Lower(ns.ProfileName(id)) == low then return nil, T.OPT_NAME_TAKEN end
  end
  return name
end

-- The character goes over to the profile and the open windows show it.
function ns.SwitchProfile(id)
  ns.UseProfile(id)
  for _, w in ipairs(ns.AllWindows()) do w:Reanchor() end
  ns.OnSettingChanged()
end

-- A new profile under «name»: a copy of the one in use, or (clean) one with nothing changed. The
-- character goes over to it.
function ns.AddProfile(name, clean)
  local ok, err = ns.CheckProfileName(name)
  if not ok then return nil, err end
  local saved = ShelfControlDB
  saved.profileSeq = (tonumber(saved.profileSeq) or 0) + 1
  local id = "p" .. saved.profileSeq
  local p = { name = ok, settings = clean and {} or Copy(ns.db.settings), rules = clean and {} or Copy(ns.db.rules) }
  p.settings.language, p.settings.theme = nil, nil
  saved.profiles[id] = p
  ns.SwitchProfile(id)
  return id
end

function ns.RenameProfile(id, name)
  local p = ShelfControlDB.profiles[id]
  if not p then return false end
  local ok, err = ns.CheckProfileName(name, id)
  if not ok then return false, err end
  p.name = ok
  return true
end

-- The profile is gone; this character goes over to the standard one, and so does any other character
-- that used it, at its next login (ns.UseProfile).
function ns.DeleteProfile(id)
  if not ShelfControlDB.profiles[id] then return false end
  ShelfControlDB.profiles[id] = nil
  if ns.profile == id then ns.SwitchProfile(ns.STANDARD) end
  return true
end

---------------------------------------------------------------- the footer, the colours
-- The currencies the game lists for this character (its currency window as it is now), with the ones
-- already shown in the footer first if the list does not have them (a collapsed heading hides its rows).
function ns.CurrencyItems()
  local items, seen = {}, {}
  local C = C_CurrencyInfo
  if not (C and C.GetCurrencyListSize and C.GetCurrencyListInfo) then return items end
  for i = 1, C.GetCurrencyListSize() or 0 do
    local info = C.GetCurrencyListInfo(i)
    if info and info.isHeader then
      table.insert(items, { isHeader = true, label = info.name or "" })
    elseif info and info.name then
      local link = C.GetCurrencyListLink and C.GetCurrencyListLink(i)
      local id = link and C.GetCurrencyIDFromLink and C.GetCurrencyIDFromLink(link)
      if id and not seen[id] then
        seen[id] = true
        table.insert(items, { key = id, label = info.name, icon = info.iconFileID })
      end
    end
  end
  local n = 0
  for _, id in ipairs(St.CurrencyList()) do
    local info = not seen[id] and C.GetCurrencyInfo and C.GetCurrencyInfo(id)
    if info and info.name then
      n = n + 1
      table.insert(items, n, { key = id, label = info.name, icon = info.iconFileID })
    end
  end
  return items
end

function ns.CurrencyShown(id)
  for _, v in ipairs(St.CurrencyList()) do
    if v == id then return true end
  end
  return false
end

-- The footer's currencies become the player's own list with his first click: what was shown until then
-- (Style.DefaultCurrencies) plus or minus the one he clicked, new ones at the end.
function ns.SetCurrencyShown(id, shown)
  local list = {}
  for _, v in ipairs(St.CurrencyList()) do
    if v ~= id then table.insert(list, v) end
  end
  if shown then table.insert(list, id) end
  ns.cdb.currencies = list
  ns.OnSettingChanged("currencies")
end

-- The colour of a bag type (Style.BAG_TYPES). The player's own is kept only while it differs from the
-- default, so a default that changes later reaches him.
function ns.SetBagColor(btype, r, g, b)
  local def = St.BAG_COLORS[btype]
  if not def or not (r and g and b) then return false end
  local s = ns.db.settings
  local own = type(s.bagColors) == "table" and s.bagColors or {}
  local same = math.abs(r - def[1]) < 0.004 and math.abs(g - def[2]) < 0.004 and math.abs(b - def[3]) < 0.004
  own[btype] = (not same) and { r, g, b } or nil
  s.bagColors = next(own) and own or nil
  ns.OnSettingChanged("bagColors")
  return true
end

---------------------------------------------------------------- the windows
-- A section collapsed or opened (a click on its header, or the settings list): the bodies move as a
-- whole in every open window that shares the state, nothing is sorted again.
function ns.SetCollapsed(win, section, collapsed)
  ns.Collapsed(win)[section] = collapsed and true or nil
  for _, w in ipairs(ns.AllWindows()) do
    if w:IsShown() and not InCombatLockdown() then w:Reflow() end
  end
end

-- A group folded to its label or unfolded (a click on its label, or the settings list): a new layout.
function ns.SetFolded(win, group, folded)
  ns.Folded(win)[group] = folded and true or nil
  ns.RelayoutAll()
end

local function WindowOf(key) return key == "bank" and ns.bank or ns.bag end

function ns.ResetPosition(key)
  local w = WindowOf(key)
  if w then w:Reanchor(true) else ns.db.pos[key] = nil end
end

-- Every setting back to its default (the panel's Reset button): the switches and sizes, the order and
-- visibility of groups, the footer, what is folded, the places and locks of the windows. What the player
-- made stays: his groups and sections, their words, item types, conditions and names, his moves and
-- pins - and the language and the theme.
function ns.ResetSettings()
  local s = ns.db.settings
  local keep = { customGroups = s.customGroups, customSeq = s.customSeq, groupFilters = s.groupFilters,
                 groupTypes = s.groupTypes, conditionGroups = s.conditionGroups, customSections = s.customSections,
                 sectionSeq = s.sectionSeq, groupSections = s.groupSections,
                 groupNames = s.groupNames, sectionNames = s.sectionNames, language = s.language, theme = s.theme }
  Wipe(s)
  for k, v in pairs(keep) do s[k] = v end
  Wipe(ns.db.locked)
  Wipe(ns.db.collapsed)
  Wipe(ns.db.folded)
  Wipe(ns.db.pos)
  ns.cdb.currencies = nil
  for _, w in ipairs(ns.AllWindows()) do w:Reanchor(true) end
  ns.OnSettingChanged()
end
