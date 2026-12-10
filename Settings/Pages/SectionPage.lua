-- The page of one section in «Группы»: its name, whether it is shown on the bag and how its groups stand
-- in it, and the groups themselves (the same rows as in the list of all groups).
local _, ns = ...
local Kit, Setup, G, T = ns.UIKit, ns.Setup, ns.Groups, ns.L
local Rows = Setup.Rows
local Model, Edits, Groups = Setup.GroupsModel, Setup.GroupEdits, Setup.GroupsPage

local Section = ns.Class(Setup.View)
Groups.KINDS.section = Section

function Section:Valid(id) return id ~= nil and G.IsSection(id) end

function Section:Opened()
  self.asking, self.nameError = nil, nil
end

-- What the page is asking now: nil, "revert" or "delete".
function Section:Ask(what)
  self.asking = what
  Setup.Refresh()
end

function Section:Title() return G.SectionName(self.target) end

function Section:Phrase()
  return T.SET_SECTION_PHRASE:format(#ns.SectionGroups(self.target), Model.SectionCount(self.target))
end

function Section:Back()
  return { text = T.SET_ALL_GROUPS, onClick = function() self:Go() end }
end

function Section:Action()
  return { text = T.SET_AS_FIRST, pale = #Edits.OfSection(self.target) == 0,
           onClick = function() self:Ask("revert") end }
end

-- The section «Прочее» lives in cannot be hidden: whatever no group took goes there.
function Section:Locked() return self.target == G.SectionOf(G.MISC) end

function Section:Build()
  local body = self:Body()
  self.head = {}
  local function Head(row, gap)
    row.gap = gap or 0
    self.head[#self.head + 1] = row
  end
  Head(Groups.RevertAsk(self, function() return Edits.OfSection(self.target) end), 2)

  self.name = Kit.Field:New(body, { max = ns.NAME_MAX, onCommit = function(text) self:Rename(text) end })
  Head(Rows.Labeled:New(body, { name = T.OPT_NAME, control = self.name, width = 170,
    why = function() return self.nameError end }))
  Head(Rows.Tick:New(body, { text = T.SET_SECTION_SHOW,
    get = function() return ns.SectionOn(self.target) end,
    set = function(on) ns.SetSectionOn(self.target, on) end,
    pale = function() return self:Locked() and T.SET_MISC_STAYS or nil end }), 2)
  Head(Rows.Tick:New(body, { text = T.SET_SECTION_ROWS,
    get = function() return ns.SectionRows(self.target) end,
    set = function(on) ns.SetSectionRows(self.target, on) end,
    pale = function() return ns.Opt("view") == "shelves" and T.SET_NOT_IN_SHELVES or nil end }))
  Head(Rows.Tick:New(body, { text = T.SET_SECTION_FOLDED,
    get = function() return ns.Collapsed("bag")[self.target] == true end,
    set = function(on) ns.SetCollapsed("bag", self.target, on) end,
    pale = function() return ns.Opt("view") == "shelves" and T.SET_NOT_IN_SHELVES or nil end }))
  Head(Rows.Heading:New(body, { text = T.SET_SECTION_GROUPS }), 10)

  self.list = Rows.GroupList:New(body, { onOpen = function(entry) self:Go("group", entry.id) end })
  self.none = Rows.Words:New(body, { text = T.SET_SECTION_EMPTY })
  self.none.gap = 0

  local function BuiltIn() return not G.IsCustomSection(self.target) end
  local delete = Rows.Buttons:New(body, {
    buttons = { { text = T.OPT_SECTION_DELETE, pale = BuiltIn, onClick = function() self:Ask("delete") end } },
    why = function() return BuiltIn() and T.SET_SECTION_BUILT_IN or nil end })
  delete.gap = 10
  local ask = Rows.Ask:New(body, {
    shown = function() return self.asking == "delete" and not BuiltIn() end,
    text = function() return T.OPT_SECTION_DELETE_ASK:format(G.SectionName(self.target)) end,
    yes = { text = function() return T.SET_DELETE_YES:format(T.QUOTED:format(G.SectionName(self.target))) end,
            onClick = function()
              local id = self.target
              self.asking = nil
              self:Go()
              ns.DeleteSection(id)
              Setup.Refresh()
            end },
    no = { text = T.SET_KEEP, onClick = function() self:Ask(nil) end } })
  ask.gap = 4
  self.tail = { delete, ask }
end

function Section:Rename(text)
  local ok, err = ns.SetSectionName(self.target, text)
  self.nameError = not ok and err or nil
  Setup.Refresh()
end

function Section:Prepare()
  if not self.nameError and not self.name.frame:HasFocus() then self.name:SetText(G.SectionName(self.target)) end
  local entries = {}
  for i, id in ipairs(ns.SectionGroups(self.target)) do entries[i] = Rows.GroupList.Group(id) end
  local rows = {}
  for _, row in ipairs(self.head) do rows[#rows + 1] = row end
  for _, row in ipairs(self.list:Show(entries)) do
    row.gap = 0
    rows[#rows + 1] = row
  end
  if #entries == 0 then rows[#rows + 1] = self.none end
  for _, row in ipairs(self.tail) do rows[#rows + 1] = row end
  self.rows = rows
end

function Section:Drawn()
  if not self.page.naming then return end
  self.page.naming = nil
  self.name:SetText(G.SectionName(self.target))
  self.name.frame:SetFocus()
  self.name.frame:HighlightText()
end
