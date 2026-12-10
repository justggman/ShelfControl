-- «Изменено»: everything the player changed in the profile, in one list - a section per tab, in the
-- order of the tabs, the newest change first. One change is turned back by its button, with no question;
-- a whole section and «Вернуть всё» first say in the page what will go and what will stay. Under them the
-- groups of his own he deleted (the last ten), each with «Вернуть группу».
local _, ns = ...
local Setup, G, T = ns.Setup, ns.Groups, ns.L
local Rows, Changes = Setup.Rows, Setup.Changes

local Changed = ns.Class(Setup.Page)
Setup.RegisterPage("changed", Changed)
Setup.ChangedPage = Changed

local SHOWN_IN_ASK = 6      -- so many changes a question names; the rest are «и ещё 8»

local function Q(text) return T.QUOTED:format(text) end

function Changed:Init(window, tab)
  Setup.Page.Init(self, window, tab)
  self.closed = {}          -- which sections are folded: kept while the window lives
  self.frame:SetScript("OnHide", function()
    self.asking = nil
    Setup.Highlight.Clear()
  end)
end

-- Opens the page with one section open and the others folded («Твоих правок: 3» of «Сортировка»).
function Changed.Show(tab)
  Setup.Open("changed")
  local page = Setup.window:PageOf("changed")
  for _, t in ipairs(Setup.TABS) do page.closed[t.id] = t.id ~= tab end
  page.closed.deleted = true
  page.asking = nil
  Setup.Refresh()
end

---------------------------------------------------------------- the header
function Changed:Phrase() return T.SET_CHANGED_PROFILE:format(Q(ns.ProfileName(ns.profile))) end

function Changed:Action()
  local n = Changes.Total()
  return { text = T.SET_CHANGED_ALL:format(n), kind = "main", pale = n == 0,
           onClick = function() self:Ask(self.asking ~= "all" and "all" or nil) end }
end

-- What the page asks now: nil, "all" or the id of a tab («Вернуть (4)» of its section).
function Changed:Ask(what)
  self.asking = what
  Setup.Refresh()
end

---------------------------------------------------------------- what a question says
-- The groups of his own a list of changes would delete, by name.
local function OwnGroups(edits)
  local names = {}
  for _, e in ipairs(edits) do
    if e.made and e.group then names[#names + 1] = Q(G.GroupName(e.group)) end
  end
  return names
end

local function GroupsGo(edits)
  local names = OwnGroups(edits)
  if #names == 0 then return nil end
  return T.SET_CHANGED_GROUPS_GO:format(table.concat(names, ", "))
end

function Changed:AskAll()
  local settings, all = 0, {}
  for _, tab in ipairs(Setup.TABS) do
    for _, e in ipairs(Changes.Of(tab.id)) do
      all[#all + 1] = e
      if e.setting then settings = settings + 1 end
    end
  end
  local parts = {}
  local function Part(key, n)
    if n > 0 then parts[#parts + 1] = T[key]:format(n) end
  end
  Part("SET_CHANGED_PART_SETTINGS", settings)
  Part("SET_CHANGED_PART_SORTING", #Setup.GroupEdits.Sorting())
  Part("SET_CHANGED_PART_GROUPS", #Setup.GroupEdits.Groups())
  local lines = { T.SET_CHANGED_GOES:format(table.concat(parts, ", ")) }
  lines[#lines + 1] = GroupsGo(all)
  lines[#lines + 1] = T.SET_CHANGED_STAYS
  return table.concat(lines, "\n")
end

function Changed:AskTab(tab)
  local edits = Changes.Sorted(tab)
  local lines = {}
  for i = 1, math.min(#edits, SHOWN_IN_ASK) do
    lines[i] = T.SET_EDIT_LINE:format(edits[i].name, edits[i].value)
  end
  if #edits > SHOWN_IN_ASK then lines[#lines + 1] = T.SET_CHANGED_MORE:format(#edits - SHOWN_IN_ASK) end
  lines[#lines + 1] = GroupsGo(edits)
  lines[#lines + 1] = T.SET_CHANGED_REST_STAYS
  return table.concat(lines, "\n")
end

---------------------------------------------------------------- one change
-- The name of the button that turns a change back: «Вернуть 11», «Вернуть «Разделы»», «Удалить группу».
local function BackName(e)
  if e.back then return e.back end
  local s = e.setting
  return T.SET_BACK:format((s and s.kind == "slider") and e.old or Q(e.old))
end

local function Named(edits)
  for _, e in ipairs(edits) do e.back = BackName(e) end
  return edits
end

local function When(at) return at and date("%d.%m.%Y %H:%M", at) or nil end

local function TipOf(e)
  return { T.SET_CHANGED_WAS:format(e.old, e.value), When(e.at) }
end

-- The pointer on a change: the bag shows what it is about.
local function Outline(e)
  local H = Setup.Highlight
  if not e then return H.Clear() end
  local s = e.setting
  if s then
    if s.part then H.Show(s.part, s.sub, s.win) else H.Clear() end
  elseif e.item then
    H.Show("items", { [e.item] = true })
  elseif e.group and G.IsGroup(e.group) then
    H.Show("groups", { group = e.group })
  elseif e.section then
    H.Show("groups", { section = e.section })
  else
    H.Clear()
  end
end

-- A click on a change: the place it was made at.
local function GoTo(e)
  if e.setting then return Setup.ShowSetting(e.setting) end
  if e.item then return Setup.SortingPage.Show({ item = e.item }) end
  if e.group and G.IsGroup(e.group) then return Setup.GroupsPage.Show("group", e.group) end
  if e.section then return Setup.GroupsPage.Show("section", e.section) end
  Setup.Open(e.tab)
end

function Changed:Revert(e)
  Setup.Highlight.Clear()
  self.asking = nil
  e.Revert()
  Setup.Changed()
end

---------------------------------------------------------------- the groups he deleted
local function DeletedEdits()
  local edits = {}
  for i, rec in ipairs(Setup.DeletedGroups.List()) do
    edits[i] = { id = "deleted." .. i, index = i, name = T.SET_EDIT_GROUP:format(Q(rec.name or "?")),
                 value = T.SET_CHANGED_DELETED_AT:format(When(rec.at) or ""), old = T.SET_EDIT_MADE,
                 back = T.SET_CHANGED_RESTORE }
  end
  return edits
end

---------------------------------------------------------------- the rows
function Changed:Build()
  local body = self:Body()
  self.sections, self.asks = {}, {}

  self.askAll = self:Add(Rows.Ask:New(body, {
    shown = function() return self.asking == "all" and Changes.Total() > 0 end,
    text = function() return self:AskAll() end,
    yes = { text = function() return T.SET_CHANGED_ALL:format(Changes.Total()) end,
            onClick = function()
              self.asking = nil
              Changes.RevertAll()
              Setup.Changed()
            end },
    no = { text = T.SET_KEEP, onClick = function() self:Ask(nil) end } }), 4)

  for _, tab in ipairs(Setup.TABS) do
    local id = tab.id
    if id ~= "changed" then
      self.sections[id] = self:Add(Rows.ChangeSection:New(body, {
        name = T[tab.name], picture = tab.picture,
        edits = function() return Named(Changes.Sorted(id)) end,
        open = function() return not self.closed[id] end,
        onFold = function() self.closed[id] = not self.closed[id]; Setup.Refresh() end,
        all = { text = function(n) return T.SET_REVERT_N:format(n) end,
                onClick = function() self:Ask(self.asking ~= id and id or nil) end },
        onRevert = function(e) self:Revert(e) end,
        onName = GoTo, onHover = Outline, tip = TipOf }), 6)
      self.asks[id] = self:Add(Rows.Ask:New(body, {
        shown = function() return self.asking == id and Changes.Count(id) > 0 end,
        text = function() return self:AskTab(id) end,
        yes = { text = function() return T.SET_REVERT_N:format(Changes.Count(id)) end,
                onClick = function()
                  self.asking = nil
                  Changes.RevertTab(id)
                  Setup.Changed()
                end },
        no = { text = T.SET_KEEP, onClick = function() self:Ask(nil) end } }), 4)
    end
  end

  self.deleted = self:Add(Rows.ChangeSection:New(body, {
    name = T.SET_CHANGED_DELETED, count = false,
    edits = DeletedEdits,
    open = function() return not self.closed.deleted end,
    onFold = function() self.closed.deleted = not self.closed.deleted; Setup.Refresh() end,
    onRevert = function(e)
      local c = Setup.DeletedGroups.Restore(e.index)
      Setup.Changed()
      return c
    end }), 14)

  self.none = self:Add(Rows.Note:New(body, { text = function()
    if Changes.Total() > 0 or #Setup.DeletedGroups.List() > 0 then return nil end
    return T.SET_CHANGED_NONE
  end }))
end
