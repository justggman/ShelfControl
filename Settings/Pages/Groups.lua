-- «Группы»: every group by its section with how many things it holds; a click opens the page of a group
-- (Pages\GroupPage.lua) or of a section (Pages\SectionPage.lua). This file is the tab itself and its
-- first view, the list.
local _, ns = ...
local Setup, G, T = ns.Setup, ns.Groups, ns.L
local Kit, Rows = ns.UIKit, Setup.Rows
local Model = Setup.GroupsModel

local Groups = ns.Class(Setup.ViewsPage)
Setup.GroupsPage = Groups
Groups.HOME = "list"
Groups.KINDS = {}
Setup.RegisterPage("groups", Groups)

-- Opens the page of a group or a section from anywhere («Сортировка», the pipette).
-- naming: its name stands selected, ready to be typed over (a group just made).
function Groups.Show(kind, id, naming)
  Setup.Open("groups")
  local page = Setup.window:PageOf("groups")
  page.naming = naming
  page:Go(kind, id)
end

---------------------------------------------------------------- «Как было изначально» of one thing
-- The question a view asks before turning one group or one section back: what will be undone, line by
-- line. The view keeps «asking» ("revert" while this is asked); edits() gives its edits now.
function Groups.RevertAsk(view, edits)
  return Rows.Ask:New(view:Body(), {
    shown = function() return view.asking == "revert" and #edits() > 0 end,
    text = function()
      local lines = {}
      for i, e in ipairs(edits()) do lines[i] = T.SET_EDIT_LINE:format(e.name, e.value) end
      return table.concat(lines, "\n")
    end,
    yes = { text = function() return T.SET_REVERT_N:format(#edits()) end,
            onClick = function()
              view.asking = nil
              Setup.GroupEdits.Revert(edits())
              Setup.Refresh()
            end },
    no = { text = T.SET_KEEP, onClick = function() view:Ask(nil) end } })
end

---------------------------------------------------------------- the list
local List = ns.Class(Setup.View)
Groups.KINDS.list = List

-- Which sections are closed in the list: kept with the window, not with the profile.
local function Closed()
  local ui = ns.db.ui
  ui.groupsClosed = type(ui.groupsClosed) == "table" and ui.groupsClosed or {}
  return ui.groupsClosed
end

function List:Build()
  local body = self:Body()
  self.list = Rows.GroupList:New(body, {
    onOpen = function(entry)
      local kind = entry.kind == "s" and "section" or entry.kind == "p" and "pinned" or "group"
      self:Go(kind, entry.id)
    end,
    onFold = function(entry)
      Closed()[entry.id] = not Closed()[entry.id] or nil
      Setup.Refresh()
    end })
  self:EmptyRow(body)
  self.more = Rows.Action:New(body, { text = T.OPT_SECTION_ADD, onClick = function() self:NewSection() end,
    why = function() return Setup.Combat.On() and "SET_WHY_COMBAT" or nil end })
end

function List:Phrase() return T.SET_GROUPS_PHRASE end

---------------------------------------------------------------- «Пустые группы»
-- The one place where it is chosen which groups stand on the bag with nothing in them: all, none, or
-- one by one. A ticked group is hidden while it is empty.
local function Emptyable()
  local list = { G.PINNED }
  for _, id in ipairs(G.Listed()) do
    if G.IsOn(id) then list[#list + 1] = id end
  end
  return list
end

local function Hidden()
  local n, all = 0, Emptyable()
  for _, id in ipairs(all) do
    if not G.IsAlways(id) then n = n + 1 end
  end
  return n, #all
end

local function SetAll(hide)
  for _, id in ipairs(Emptyable()) do ns.SetGroupAlways(id, not hide) end
end

function List:EmptyRow(body)
  self.empty = Kit.Drop:New(body, { width = 170, checks = true,
    items = function()
      local n, all = Hidden()
      local items = {
        { text = T.SET_EMPTY_HIDE_ALL, value = "hide", checked = n == all },
        { text = T.SET_EMPTY_SHOW_ALL, value = "show", checked = n == 0 },
        { text = T.SET_EMPTY_HIDE_THESE, heading = true },
      }
      for _, id in ipairs(Emptyable()) do
        items[#items + 1] = { text = G.GroupName(id), value = id, checked = not G.IsAlways(id) }
      end
      return items
    end,
    onPick = function(item)
      if item.value == "hide" or item.value == "show" then
        SetAll(item.value == "hide")
      else
        ns.SetGroupAlways(item.value, not G.IsAlways(item.value))
      end
      Setup.Refresh()
    end })
  self.emptyRow = Rows.Labeled:New(body, { name = T.SET_EMPTY_GROUPS, control = self.empty, width = 170,
    tip = { title = T.SET_EMPTY_GROUPS, lines = T.SET_EMPTY_GROUPS_TIP } })
end

function List:EmptyText()
  local n, all = Hidden()
  if n == all then return T.SET_EMPTY_HIDE_ALL end
  if n == 0 then return T.SET_EMPTY_SHOW_ALL end
  return T.SET_EMPTY_HIDE_N:format(n)
end

function List:Action()
  return { text = T.OPT_GROUP_ADD, pale = Setup.Combat.On(), onClick = function() self:NewGroup() end }
end

-- A new group is made at once, with a name nobody typed, and its page opens with the name selected: on
-- the bag it is already there, empty, with its «+».
function List:NewGroup()
  local c = Model.NewGroup()
  if c then Groups.Show("group", c.id, true) end
end

function List:NewSection()
  local c = ns.AddSection(Model.FreeName(T.SET_SECTION_NEW_NAME, ns.CheckSectionName))
  if c then Groups.Show("section", c.id, true) end
end

function List:Prepare()
  local entries, closed = { Rows.GroupList.Pinned() }, Closed()
  for _, sec in ipairs(ns.SectionOrder()) do
    entries[#entries + 1] = Rows.GroupList.Section(sec, closed[sec] == true)
    if not closed[sec] then
      for _, id in ipairs(ns.SectionGroups(sec)) do entries[#entries + 1] = Rows.GroupList.Group(id) end
    end
  end
  self.empty:SetText(self:EmptyText())
  self.emptyRow.gap = 0
  local rows = { self.emptyRow }
  for i, row in ipairs(self.list:Show(entries)) do
    row.gap = (i == 1 and 8) or (row.entry.kind == "s" and 6) or 0
    rows[#rows + 1] = row
  end
  self.more.gap = 10
  rows[#rows + 1] = self.more
  self.rows = rows
end
