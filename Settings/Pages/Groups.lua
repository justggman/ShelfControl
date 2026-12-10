-- «Группы»: every group by its section with how many things it holds; a click opens the page of a group
-- (Pages\GroupPage.lua) or of a section (Pages\SectionPage.lua). This file is the tab itself and its
-- first view, the list.
local _, ns = ...
local Setup, G, T = ns.Setup, ns.Groups, ns.L
local Rows = Setup.Rows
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
    onOpen = function(entry) self:Go(entry.kind == "s" and "section" or "group", entry.id) end,
    onFold = function(entry)
      Closed()[entry.id] = not Closed()[entry.id] or nil
      Setup.Refresh()
    end })
  self.more = Rows.Action:New(body, { text = T.OPT_SECTION_ADD, onClick = function() self:NewSection() end,
    why = function() return Setup.Combat.On() and "SET_WHY_COMBAT" or nil end })
end

function List:Phrase() return T.SET_GROUPS_PHRASE end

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
  local entries, closed = {}, Closed()
  for _, sec in ipairs(ns.SectionOrder()) do
    entries[#entries + 1] = Rows.GroupList.Section(sec, closed[sec] == true)
    if not closed[sec] then
      for _, id in ipairs(ns.SectionGroups(sec)) do entries[#entries + 1] = Rows.GroupList.Group(id) end
    end
  end
  local rows = {}
  for i, row in ipairs(self.list:Show(entries)) do
    row.gap = (i > 1 and row.entry.kind == "s") and 6 or 0
    rows[i] = row
  end
  self.more.gap = 10
  rows[#rows + 1] = self.more
  self.rows = rows
end
