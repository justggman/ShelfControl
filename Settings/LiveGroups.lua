-- LiveGroups: the part «Группы» of the settings mode. Three pages: the list of sections and groups, the
-- page of a group and the page of a section (Live.sub says which one is open). The kinds of rows only
-- these pages have are in Settings\LiveGroupRows.lua; what a change does is in Settings\Actions.lua and
-- Settings\GroupRules.lua.
local _, ns = ...
local T, Kit, G = ns.L, ns.SettingsKit, ns.Groups
local Live = ns.Live

local function Group() return Live.sub and Live.sub.group or nil end
local function Section() return Live.sub and Live.sub.section or nil end
local function Misc() return G.GroupName(G.MISC) end
local function Shelves() return ns.Opt("view") == "shelves" end

local function Dialog()
  Live.dialog = Live.dialog or Kit.Dialog(UIParent, true)
  return Live.dialog
end

local function Done()
  if Live.panel and Live.panel.page then Live.panel.page.undo = nil end
  Live.status = nil
  Live.Refresh()
end

---------------------------------------------------------------- create and delete
local function NewGroup(section)
  Dialog():Open({ title = T.OPT_GROUP_ADD, text = T.F("OPT_GROUP_ADD_NAME", G.SectionName(section)),
    ok = T.OPT_GROUP_ADD_OK, input = true, hint = T.OPT_GROUP_ADD_HINT, max = ns.NAME_MAX,
    check = function(text) local _, err = ns.CheckGroupName(text); return err end,
    onDone = function(text)
      local id = ns.AddGroup(text, section)
      if id then Live.Pick("groups", { group = id }) end
    end })
end

local function NewSection()
  Dialog():Open({ title = T.OPT_SECTION_ADD, text = T.OPT_SECTION_ADD_NAME, ok = T.OPT_GROUP_ADD_OK, input = true,
    hint = T.OPT_SECTION_ADD_HINT, max = ns.NAME_MAX,
    check = function(text) local _, err = ns.CheckSectionName(text); return err end,
    onDone = function(text)
      local id = ns.AddSection(text)
      if id then Live.Pick("groups", { section = id }) end
    end })
end

local function DeleteGroup()
  local id = Group()
  local section = G.SectionOf(id)
  Dialog():Open({ title = T.LIVE_G_DELETE_GROUP, text = T.F("OPT_GROUP_DELETE_ASK", G.GroupName(id)),
    yes = T.OPT_GROUP_DELETE,
    onYes = function()
      if ns.DeleteGroup(id) then Live.Pick("groups", { section = section }) end
    end })
end

local function DeleteSection()
  local id = Section()
  Dialog():Open({ title = T.LIVE_G_DELETE_SECTION, text = T.F("OPT_SECTION_DELETE_ASK", G.SectionName(id)),
    yes = T.OPT_SECTION_DELETE,
    onYes = function()
      if ns.DeleteSection(id) then Live.Pick("groups") end
    end })
end

local function ResetOrder()
  Dialog():Open({ title = T.LIVE_G_ORDER_TITLE, text = T.OPT_ORDER_ASK, yes = T.LIVE_G_RESTORE,
    onYes = function() ns.ResetOrder(); Done() end })
end

local function ResetRules()
  Dialog():Open({ title = T.LIVE_G_RULES_TITLE, text = T.OPT_RULES_CONFIRM, yes = T.LIVE_G_RESTORE,
    onYes = function() ns.ResetRules(); Done() end })
end

---------------------------------------------------------------- the list
local LIST = {
  { kind = "pair", fixed = true,
    left = { label = "OPT_SECTION_ADD", click = NewSection },
    right = { label = "OPT_GROUP_ADD", click = function() NewGroup(ns.SectionOrder()[1]) end } },
  { kind = "glist" },
  { kind = "button", label = "OPT_ORDER_RESET", click = ResetOrder },
  { kind = "button", label = "OPT_RULES_RESET", click = ResetRules },
}

---------------------------------------------------------------- a group
local function Words() return table.concat(G.WordsOf(Group()), ", ") end

-- The conditions and item types of other groups as the rows of a menu.
local function OtherRules()
  local rows, conds = {}, false
  for _, it in ipairs(ns.OtherRules(Group())) do
    if it.cond and not conds then
      conds = true
      rows[#rows + 1] = { header = true, text = T.LIVE_G_CONDITIONS }
    end
    rows[#rows + 1] = it.isHeader and { header = true, text = it.label } or { key = it.key, text = it.label }
  end
  return rows
end

local GROUP = {
  { kind = "title", text = function() return T.F("OPT_GROUP_TITLE", G.GroupName(Group())) end,
    sub = function() return T.F("OPT_GROUP_IN", G.SectionName(G.SectionOf(Group()))) end },
  { kind = "field", label = "OPT_NAME", max = ns.NAME_MAX,
    get = function() return G.GroupName(Group()) end,
    set = function(text) ns.SetGroupName(Group(), text) end,
    check = function(text)
      if text == "" and not G.IsCustom(Group()) then return nil end   -- a built-in group takes its own name back
      local _, err = ns.CheckGroupName(text, Group())
      return err
    end },
  { kind = "drop", label = "OPT_SECTION", plain = true,
    get = function() return G.SectionOf(Group()) end,
    set = function(v) ns.SetGroupSection(Group(), v) end,
    choices = function()
      local list = {}
      for _, sec in ipairs(ns.SectionOrder()) do list[#list + 1] = { key = sec, text = G.SectionName(sec) } end
      return list
    end,
    text = function(v) return G.SectionName(v) end },
  { kind = "switch", label = "OPT_SHOW", plain = true,
    get = function() return G.IsOn(Group()) end,
    set = function(v) ns.SetGroupOn(Group(), v) end,
    off = function() return Group() == G.MISC and T.F("OPT_MISC_ALWAYS", Misc()) or nil end },
  { kind = "note", shown = function() return not G.IsOn(Group()) end,
    text = function() return T.F("LIVE_G_NOW_IN", G.GroupName(G.Resolve(Group()))) end },
  { kind = "button",
    text = function() return ns.Folded(ns.bag)[Group()] and T.LIVE_G_UNFOLD or T.LIVE_G_FOLD end,
    click = function() ns.SetFolded(ns.bag, Group(), not ns.Folded(ns.bag)[Group()]) end,
    shown = function() return G.IsOn(Group()) end,
    off = function() return Shelves() and T.LIVE_G_FOLD_SHELVES or nil end },
  { kind = "heading", label = "OPT_RULES" },
  { kind = "counter", group = Group },
  { kind = "field", label = "OPT_WORDS", hint = "OPT_WORDS_HINT", live = true, get = Words,
    set = function(text)
      if table.concat(G.ParseWords(text), ", ") ~= Words() then ns.SetGroupWords(Group(), text) end
    end },
  { kind = "rules", group = Group },
  { kind = "pick", label = "OPT_RULE_ADD", button = "OPT_RULE_ADD_PICK", items = OtherRules,
    pick = function(key) ns.MoveRule(key, nil, Group()) end },
  { kind = "tiphead", label = "OPT_RULE_ITEMS", tip = "LIVE_G_ITEMS_TIP" },
  { kind = "items", group = Group },
  { kind = "button", label = "OPT_GROUP_DELETE", click = DeleteGroup, shown = function() return G.IsCustom(Group()) end },
}

---------------------------------------------------------------- a section
local function HasGroups() return #ns.SectionGroups(Section()) > 0 end

local SECTION = {
  { kind = "title", text = function() return T.F("OPT_SECTION_TITLE", G.SectionName(Section())) end },
  { kind = "field", label = "OPT_NAME", max = ns.NAME_MAX,
    get = function() return G.SectionName(Section()) end,
    set = function(text) ns.SetSectionName(Section(), text) end,
    check = function(text)
      if text == "" and not G.IsCustomSection(Section()) then return nil end
      local _, err = ns.CheckSectionName(text, Section())
      return err
    end },
  { kind = "switch", label = "OPT_SHOW", plain = true, shown = HasGroups,
    get = function() return ns.SectionOn(Section()) end,
    set = function(v) ns.SetSectionOn(Section(), v) end,
    off = function() return Section() == G.SectionOf(G.MISC) and T.F("OPT_MISC_ALWAYS", Misc()) or nil end },
  { kind = "switch", label = "OPT_OWN_ROWS", plain = true, shown = HasGroups,
    get = function() return ns.SectionRows(Section()) end,
    set = function(v) ns.SetSectionRows(Section(), v) end,
    off = function() return Shelves() and T.LIVE_G_ROWS_SHELVES or nil end },
  { kind = "button", shown = function() return HasGroups() and ns.SectionOn(Section()) end,
    text = function() return ns.Collapsed(ns.bag)[Section()] and T.LIVE_G_EXPAND or T.LIVE_G_COLLAPSE end,
    click = function() ns.SetCollapsed(ns.bag, Section(), not ns.Collapsed(ns.bag)[Section()]) end },
  { kind = "heading", label = "LIVE_G_SECTION_GROUPS", shown = HasGroups },
  { kind = "glist", section = Section, shown = HasGroups },
  { kind = "button", label = "OPT_GROUP_ADD", click = function() NewGroup(Section()) end },
  { kind = "button", label = "OPT_SECTION_DELETE", click = DeleteSection,
    shown = function() return G.IsCustomSection(Section()) end },
}

---------------------------------------------------------------- the part
local part = Live.Part("groups")

function part.pages()
  if Group() then return "groups:g", GROUP end
  if Section() then return "groups:s", SECTION end
  return "groups", LIST
end

function part.leaf()
  if Group() then return G.GroupName(Group()) end
  if Section() then return G.SectionName(Section()) end
  return nil
end
