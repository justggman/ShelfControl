-- «Сортировка»: one thing at a time - where it lies, which of the four steps put it there, and a way to
-- move it (alone, by a word of its name, or with its whole type). The thing is picked by a click on the
-- bag (Settings\Picker.lua), by its name or a link, or as a type from a list.
-- What is so is asked from Settings\Sorting\Model.lua; this file only keeps what the player chose here.
local _, ns = ...
local Kit, Setup, G, T = ns.UIKit, ns.Setup, ns.Groups, ns.L
local Rows, Model = Setup.Rows, Setup.SortingModel

local Sorting = ns.Class(Setup.Page)
Setup.SortingPage = Sorting
Setup.RegisterPage("sorting", Sorting)

local FOUND_MAX = 8       -- so many names are offered under the box while typing

local function Q(text) return T.QUOTED:format(text) end
local function Group(id) return Q(G.GroupName(id)) end

function Sorting:Init(window, tab)
  Setup.Page.Init(self, window, tab)
  -- the bag answers clicks only while this page is looked at
  self.frame:SetScript("OnShow", function()
    Setup.Picker.Start(self, { tip = T.SET_SORT_TIP, onPick = function(hit)
      self:Pick({ item = hit.itemID, key = hit.stack and hit.stack.key, bank = hit.win ~= ns.bag })
    end })
  end)
  self.frame:SetScript("OnHide", function()
    Setup.Picker.Stop(self)
    Setup.Highlight.Clear()
  end)
end

-- Opens the page at a thing from anywhere (the pipette, a group's page).
function Sorting.Show(pick)
  Setup.Open("sorting")
  Setup.window:PageOf("sorting"):Pick(pick)
end

-- Opens the page with a word in the box of the item's name, as if the player typed it there.
function Sorting.Ask(word)
  Sorting.Show(nil)
  local page = Setup.window:PageOf("sorting")
  local field = page.card.field
  field:SetText(word)
  page:Typed(word, field)
end

---------------------------------------------------------------- what the player chose here
function Sorting:Pick(pick)
  self.pick, self.moving, self.mode, self.target, self.word = pick, false, nil, nil, nil
  if self.card then self.card.field:SetText("") end
  Kit.Menu.Close()
  Setup.Refresh()
end

function Sorting:Move(on)
  self.moving = on and self.pick ~= nil
  if not self.moving then self.mode, self.target, self.word = nil, nil, nil end
  Setup.Refresh()
end

function Sorting:Phrase()
  return Setup.Combat.On() and T.SET_SORT_PHRASE_COMBAT or T.SET_SORT_PHRASE
end

function Sorting:Action()
  return { text = T.SET_SORT_MOVE, pale = self.pick == nil, kind = self.moving and "main" or nil,
           onClick = function() self:Move(not self.moving) end }
end

---------------------------------------------------------------- the rows
function Sorting:Build()
  local body = self:Body()
  self.card = self:Add(Rows.PickCard:New(body, {
    card = function() return self:Card() end,
    onTyped = function(text, field) self:Typed(text, field) end,
    onEnter = function(text) self:Entered(text) end,
    onKinds = function(button) self:KindsMenu(button) end }), 4)

  self:Add(Rows.Heading:New(body, { text = T.SET_SORT_WHY }), 8)
  self.ladder = self:Add(Rows.Ladder:New(body, {
    steps = function() return self:Steps() end,
    onGroup = function(group) Setup.GroupsPage.Show("group", group) end }), 6)

  -- what the ladder alone does not say
  self.byHand = self:Add(Rows.Note:New(body, {
    text = function()
      local a = self.answer
      return a and a.decided == 1 and a.item and a.home ~= a.owner and T.SET_SORT_BY_HAND or nil
    end,
    button = function() return T.SET_SORT_BACK:format(Group(self.answer.home)) end,
    onClick = function()
      Model.Back(self.answer)
      Setup.Refresh()
    end }))
  self.hidden = self:Add(Rows.Note:New(body, {
    text = function()
      local h = self.answer and self.answer.hidden
      return h and T.SET_SORT_HIDDEN:format(Group(h.group), Group(h.to)) or nil
    end,
    button = function() return T.SET_SORT_TO_GROUP:format(Group(self.answer.hidden.group)) end,
    onClick = function() Setup.GroupsPage.Show("group", self.answer.hidden.group) end }))
  self.twins = self:Add(Rows.Note:New(body, {
    text = function()
      local t = self.answer and self.answer.twins
      return t and T.SET_SORT_TWINS:format(Group(t.group)) or nil
    end,
    button = T.SET_SORT_SHOW_TWINS,
    onClick = function()
      local t = self.answer.twins
      self:Pick({ item = self.pick.item, key = t.key, bank = t.bank })
    end }))

  self.panel = self:Add(Rows.MovePanel:New(body, {
    state = function() return self.moving and self:PanelState() or nil end,
    onMode = function(mode) self.mode = mode; Setup.Refresh() end,
    onTarget = function(item) self.target = item.value; Setup.Refresh() end,
    onWord = function(word) self.word = word; Setup.Refresh() end,
    onApply = function() self:Apply() end,
    onCancel = function() self:Move(false) end }), 10)

  self:Add(Rows.Note:New(body, {
    text = function() return T.SET_SORT_EDITS:format(Setup.Changes.Count("sorting")) end,
    button = T.SET_SORT_TO_CHANGED,
    onClick = function() Setup.ChangedPage.Show("sorting") end }), 12)
  self:Add(Rows.Note:New(body, {
    text = T.SET_ALL_GROUPS, button = T.SET_SORT_TO_GROUPS,
    onClick = function() Setup.Open("groups") end }))
end

function Sorting:Card()
  local a = self.answer
  if not a then
    return { pale = true, name = Setup.Combat.On() and T.SET_SORT_PICK_COMBAT or T.SET_SORT_PICK }
  end
  local group, section = Group(a.group), Q(G.SectionName(G.SectionOf(a.group)))
  local line
  if not a.item then
    line = T.SET_SORT_GOES:format(group, section)
  elseif a.where then
    line = T.SET_SORT_LIES:format(group, section)
  else
    line = T.SET_SORT_WOULD:format(group)
  end
  return { name = a.name, icon = a.icon, line = line }
end

local STEP_NAME = { hand = "SET_CATCH_HAND", word = "SET_CATCH_WORD", cond = "SET_CATCH_COND", type = "SET_CATCH_TYPE" }

function Sorting:Steps()
  local a, steps = self.answer, {}
  for i, kind in ipairs(Model.STEPS) do
    local step = a and a.steps[i] or { state = "none" }
    local text
    if step.state == "yes" then
      text = step.text
    elseif step.state == "no" then
      text = T.SET_CATCH_NONE
    elseif step.state == "skipped" then
      text = T.SET_SORT_SKIPPED
    end
    steps[i] = { name = T[STEP_NAME[kind]], state = step.state, text = text, group = step.group,
                 button = step.group and T.SET_SORT_TO_GROUP:format(Group(step.group)) or nil }
  end
  return steps
end

---------------------------------------------------------------- «Переложить…»
local MODE_TEXT = { one = "SET_SORT_ONE", word = "SET_SORT_WORD_N" }

function Sorting:PanelState()
  local a = self.answer
  local modes = Model.Modes(a)
  local mode = self.mode
  local known = false
  for _, m in ipairs(modes) do known = known or m == mode end
  if not known then mode = modes[1] end
  local words = a.item and Model.NameWords(a.name) or {}
  local word = self.word or (words[1] and words[1].word)
  local kindText = a.kind == "cond" and "SET_SORT_KIND_COND" or "SET_SORT_KIND_TYPE"

  local st = { mode = mode, word = word, modes = {} }
  for i, m in ipairs(modes) do
    local plan = Model.Plan(a, m, self.target, word)
    if m == mode then self.plan = plan end
    st.modes[i] = { id = m, text = T[MODE_TEXT[m] or kindText]:format(plan.n) }
  end
  local plan, target = self.plan, self.target
  st.words = mode == "word" and words or nil
  st.rows = plan.rows
  st.heading = T.SET_SORT_GOING:format(plan.n)
  st.target = target == "new" and T.SET_GROUP_NEW_NAME or (target and G.GroupName(target)) or T.SET_SORT_PICK_GROUP
  st.groups = function()
    local items = {}
    for _, row in ipairs(ns.GroupRows(mode == "one" and a.group or nil)) do
      items[#items + 1] = row.header and { heading = true, text = row.text }
                          or { text = row.text, value = row.key, current = row.key == target }
    end
    items[#items + 1] = { text = T.SET_RULE_NEW_GROUP, value = "new", current = target == "new" }
    return items
  end
  local ready = target ~= nil and plan.n > 0 and (mode ~= "word" or word ~= nil)
  st.apply = { pale = not ready,
               text = target and T.SET_SORT_APPLY:format(plan.n, Q(target == "new" and T.SET_GROUP_NEW_NAME
                                                                     or G.GroupName(target)))
                      or T.SET_SORT_APPLY_NONE }
  return st
end

function Sorting:Apply()
  local plan = self.plan
  if not (self.answer and plan and plan.target) then return end
  local new = plan.target == "new"
  local to = Model.Apply(self.answer, plan)
  if not to then return end
  self:Move(false)
  -- a group just made is named on its own page
  if new then Setup.GroupsPage.Show("group", to, true) end
end

---------------------------------------------------------------- a name, a link, a type
function Sorting:Typed(text, field)
  self.found = Model.Search(text, FOUND_MAX)
  local anchor = field.frame
  if #self.found == 0 then
    if Kit.Menu.IsOpen(anchor) then Kit.Menu.Close() end
    return
  end
  if Kit.Menu.IsOpen(anchor) then
    Kit.Menu.Fill()
    return
  end
  Kit.Menu.Open(anchor, {
    items = function()
      local items = {}
      for i, hit in ipairs(self.found or {}) do items[i] = { text = hit.name, icon = hit.icon, value = hit } end
      return items
    end,
    onPick = function(item) self:Pick({ item = item.value.item, key = item.value.key, bank = item.value.bank }) end })
end

function Sorting:Entered(text)
  local hit = Model.Search(text, 1)[1]
  if hit then self:Pick({ item = hit.item, key = hit.key, bank = hit.bank }) end
end

function Sorting:KindsMenu(button)
  Kit.Menu.Open(button.frame, { search = true, width = 240,
    items = function()
      local items, now = {}, self.pick or {}
      for i, row in ipairs(Model.Kinds()) do
        items[i] = row.heading and { heading = true, text = row.text }
                   or { text = row.text, value = row.pick,
                        current = (row.pick.type ~= nil and row.pick.type == now.type)
                                  or (row.pick.cond ~= nil and row.pick.cond == now.cond) }
      end
      return items
    end,
    onPick = function(item) self:Pick(item.value) end })
end

-- A link clicked in the chat while the box is typed in is taken as the thing to show.
local function Linked(link)
  local page = Setup.IsOpen() and Setup.window.tab == "sorting" and Setup.window.page
  if not (page and page.card and page.card.field.frame:HasFocus()) then return end
  local id = tonumber(tostring(link):match("item:(%d+)"))
  if id then page:Pick({ item = id }) end
end
if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", function(link) ns.Safe("settings", Linked, link) end) end

---------------------------------------------------------------- the page and the bag
-- The gold outline on the bag: what would move, else the thing that is shown, else the group it would
-- lie in.
function Sorting:Outline()
  local a = self.answer
  if not a then return Setup.Highlight.Clear() end
  if self.moving and self.plan and next(self.plan.items) then
    return Setup.Highlight.Show("items", self.plan.items)
  end
  if a.item and a.where then
    return Setup.Highlight.Show("items", { [a.item.id] = true }, a.where == "bank" and "bank" or nil)
  end
  Setup.Highlight.Show("groups", { group = a.group })
end

function Sorting:Refresh()
  self.answer = Model.Answer(self.pick)
  self.plan = nil
  Setup.Page.Refresh(self)
  self:Outline()
end
