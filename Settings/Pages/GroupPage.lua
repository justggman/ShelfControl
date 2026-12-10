-- The page of one group in «Группы»: how it looks on the bag (name, section, shown or not) and what it
-- catches - by hand, by a word in the name, by a property, by a type. The only place where the words,
-- properties and types of a group are changed.
local _, ns = ...
local Kit, Setup, G, T = ns.UIKit, ns.Setup, ns.Groups, ns.L
local Rows = Setup.Rows
local Model, Edits, Groups = Setup.GroupsModel, Setup.GroupEdits, Setup.GroupsPage

local Group = ns.Class(Setup.View)
Groups.KINDS.group = Group

local function Q(text) return T.QUOTED:format(text) end

function Group:Valid(id) return id ~= nil and G.IsGroup(id) end

function Group:Opened()
  self.asking, self.nameError, self.probe = nil, nil, nil
end

-- What the page is asking now: nil, "revert", "word" or "delete".
function Group:Ask(what)
  self.asking, self.probe = what, nil
  Setup.Highlight.Clear()
  Setup.Refresh()
end

function Group:Title() return G.GroupName(self.target) end

function Group:Phrase()
  return T.SET_GROUP_PHRASE:format(G.SectionName(G.SectionOf(self.target)), Model.Count(self.target))
end

function Group:Back()
  return { text = T.SET_ALL_GROUPS, onClick = function() self:Go() end }
end

function Group:Action()
  return { text = T.SET_AS_FIRST, pale = #Edits.OfGroup(self.target) == 0,
           onClick = function() self:Ask("revert") end }
end

function Group:Build()
  local body = self:Body()
  self:Add(Groups.RevertAsk(self, function() return Edits.OfGroup(self.target) end), 2)
  self:LookRows(body)
  self:Add(Rows.Heading:New(body, { text = T.SET_CATCHES }), 10)
  self:HandRow(body)
  self:WordRows(body)
  self:RuleRows(body)
  self:DeleteRows(body)
  self:Add(Rows.Action:New(body, { kind = "quiet", text = T.SET_WHY_HERE_LINK,
    onClick = function() Setup.Open("sorting") end }), 8)
end

---------------------------------------------------------------- how it looks on the bag
function Group:LookRows(body)
  self.name = Kit.Field:New(body, { max = ns.NAME_MAX, onCommit = function(text) self:Rename(text) end })
  self:Add(Rows.Labeled:New(body, { name = T.OPT_NAME, control = self.name, width = 170,
    why = function() return self.nameError end }))

  self.section = Kit.Drop:New(body, { width = 170,
    items = function()
      local items, now = {}, G.SectionOf(self.target)
      for _, sec in ipairs(ns.SectionOrder()) do
        items[#items + 1] = { text = G.SectionName(sec), value = sec, current = sec == now }
      end
      return items
    end,
    onPick = function(item) ns.SetGroupSection(self.target, item.value) end })
  self:Add(Rows.Labeled:New(body, { name = T.OPT_SECTION, control = self.section, width = 170 }))

  self:Add(Rows.Tick:New(body, { text = T.SET_GROUP_SHOW,
    get = function() return G.IsOn(self.target) end,
    set = function(on) ns.SetGroupOn(self.target, on) end,
    pale = function() return self.target == G.MISC and T.SET_MISC_STAYS or nil end }), 2)
  self:Add(Rows.Tick:New(body, { text = T.SET_GROUP_ALWAYS, indent = 18,
    get = function() return G.IsAlways(self.target) end,
    set = function(on) ns.SetGroupAlways(self.target, on) end,
    pale = function() return not G.IsOn(self.target) end,
    tip = { title = T.SET_GROUP_ALWAYS, lines = T.SET_GROUP_ALWAYS_TIP } }))
  self:Add(Rows.Tick:New(body, { text = T.SET_GROUP_FOLDED,
    get = function() return ns.Folded("bag")[self.target] == true end,
    set = function(on) ns.SetFolded("bag", self.target, on) end,
    pale = function() return ns.Opt("view") == "shelves" and T.SET_NOT_IN_SHELVES or nil end }))
end

function Group:Rename(text)
  local ok, err = ns.SetGroupName(self.target, text)
  self.nameError = not ok and err or nil
  Setup.Refresh()
end

function Group:Prepare()
  if not self.nameError and not self.name.frame:HasFocus() then self.name:SetText(G.GroupName(self.target)) end
  self.section:SetText(G.SectionName(G.SectionOf(self.target)))
end

-- A group just made: its name stands selected, typing replaces it.
function Group:Drawn()
  if not self.page.naming then return end
  self.page.naming = nil
  self.name:SetText(G.GroupName(self.target))
  self.name.frame:SetFocus()
  self.name.frame:HighlightText()
end

---------------------------------------------------------------- «Всегда здесь»
function Group:HandRow(body)
  self:Add(Rows.Catch:New(body, { name = T.SET_CATCH_HAND, empty = T.SET_CATCH_HAND_EMPTY,
    items = function()
      local chips = {}
      for i, item in ipairs(ns.MovedItems(self.target)) do
        chips[i] = { text = item.text, icon = item.icon, mark = "x", item = item.key, note = T.SET_CHIP_HAND_NOTE }
      end
      return chips
    end,
    onChip = function(chip) ns.SetItemGroup(chip.item.item, nil) end }))
end

---------------------------------------------------------------- a word in the name
-- What the word being typed would do (Model.Word), kept while the same text stands in the box.
function Group:Probe(typed)
  local p = self.probe
  if not p or p.typed ~= typed or p.group ~= self.target then
    p = { typed = typed, group = self.target, res = Model.Word(self.target, typed or "") }
    self.probe = p
  end
  return p.res
end

function Group:WordRows(body)
  self:Add(Rows.Catch:New(body, { number = 1, name = T.SET_CATCH_WORD, empty = T.SET_CATCH_NONE,
    items = function()
      local chips = {}
      for i, word in ipairs(G.WordsOf(self.target)) do chips[i] = { text = word, mark = "x", word = word } end
      return chips
    end,
    onChip = function(chip) Model.DropWord(self.target, chip.item.word) end,
    add = { text = T.SET_WORD_ADD_BUTTON, onClick = function() self:Ask("word") end } }))

  local ask
  local function Typed() return ask:Typed() end
  ask = Rows.Ask:New(body, {
    shown = function() return self.asking == "word" end,
    -- another group has this very word: whose it will be is asked
    text = function()
      local res = self:Probe(Typed())
      if not (res and res.owner) then return nil end
      return (res.above and T.SET_WORD_OWNED_ABOVE or T.SET_WORD_OWNED_BELOW):format(res.word, G.GroupName(res.owner), res.held)
    end,
    field = { hint = T.SET_WORD_HINT, max = 40,
      onTyped = function(typed)
        local res = self:Probe(typed)
        if res and res.n > 0 then Setup.Highlight.Show("items", res.items) else Setup.Highlight.Clear() end
        self.page:Refresh()
      end },
    yes = { text = function(typed)
              local res = self:Probe(typed)
              if not res then return T.SET_WORD_ADD_BUTTON end
              if res.owner then return T.SET_WORD_TAKE:format(res.word, res.held) end
              return T.SET_WORD_ADD:format(res.word)
            end,
            onClick = function(typed) self:AddWord(typed) end },
    no = { text = T.SET_WORD_NO, onClick = function() self:Ask(nil) end },
    note = function()
      local res = self:Probe(Typed())
      if not res or res.owner then return nil end
      return Model.WordLine(res)
    end })
  self.wordAsk = self:Add(ask, 4)
end

function Group:AddWord(typed)
  local res = self:Probe(typed)
  if not res then return end
  self.asking, self.probe = nil, nil
  Setup.Highlight.Clear()
  if res.owner then Model.TakeWord(self.target, res.word) else Model.AddWord(self.target, res.word) end
  Setup.Refresh()
end

---------------------------------------------------------------- properties and types
-- The groups a property or a type can go to, as a list under its chip.
function Group:RuleMenu(chip)
  local rule, items = chip.item.rule, {}
  if rule.back then items[#items + 1] = { text = T.SET_RULE_BACK, value = false } end
  items[#items + 1] = { text = T.SET_RULE_MOVE, heading = true }
  for _, row in ipairs(ns.GroupRows(self.target)) do
    items[#items + 1] = { text = row.text, value = row.key, heading = row.header }
  end
  items[#items + 1] = { text = T.SET_RULE_NEW_GROUP, value = true }
  Kit.Menu.Open(chip.frame, { items = items, width = 220, onPick = function(item)
    local group = self.target
    if item.value == true then
      local c = Model.NewGroup(G.SectionOf(group))
      if not c then return end
      ns.MoveRule(rule.key, group, c.id)
      Groups.Show("group", c.id, true)
    else
      ns.MoveRule(rule.key, group, item.value or nil)
    end
  end })
end

-- What could be brought here, as a list under the button «Добавить ...».
function Group:AddMenu(button, conditions)
  local items = {}
  for _, rule in ipairs(ns.OtherRules(self.target)) do
    if rule.isHeader then
      if not conditions then items[#items + 1] = { text = rule.label, heading = true } end
    elseif (rule.cond == true) == conditions then
      items[#items + 1] = { text = rule.label, value = rule.key }
    end
  end
  Kit.Menu.Open(button.frame, { items = items, width = 280, search = not conditions,
    onPick = function(item) ns.MoveRule(item.value, nil, self.target) end })
end

function Group:RuleRows(body)
  local function Chips(conditions)
    local chips = {}
    for _, rule in ipairs(ns.RuleRows(self.target)) do
      if (rule.key:sub(1, 1) == "c") == conditions then
        chips[#chips + 1] = { text = rule.text, mark = "list", note = rule.note, rule = rule }
      end
    end
    return chips
  end
  local function OnChip(chip) self:RuleMenu(chip) end
  self:Add(Rows.Catch:New(body, { number = 2, name = T.SET_CATCH_COND, empty = T.SET_CATCH_NONE,
    items = function() return Chips(true) end, onChip = OnChip,
    add = { text = T.SET_COND_ADD, onClick = function(button) self:AddMenu(button, true) end } }))
  self:Add(Rows.Catch:New(body, { number = 3, name = T.SET_CATCH_TYPE, empty = T.SET_CATCH_NONE,
    items = function() return Chips(false) end, onChip = OnChip,
    add = { text = T.SET_TYPE_ADD, onClick = function(button) self:AddMenu(button, false) end } }))
end

---------------------------------------------------------------- away with it
function Group:DeleteRows(body)
  local function BuiltIn() return not G.IsCustom(self.target) end
  self:Add(Rows.Buttons:New(body, {
    buttons = { { text = T.OPT_GROUP_DELETE, pale = BuiltIn, onClick = function() self:Ask("delete") end } },
    why = function() return BuiltIn() and T.SET_GROUP_BUILT_IN or nil end }), 8)
  self:Add(Rows.Ask:New(body, {
    shown = function() return self.asking == "delete" and not BuiltIn() end,
    text = function() return T.OPT_GROUP_DELETE_ASK:format(G.GroupName(self.target)) end,
    yes = { text = function() return T.SET_DELETE_YES:format(Q(G.GroupName(self.target))) end,
            onClick = function()
              local id = self.target
              self.asking = nil
              self:Go()
              Setup.DeletedGroups.Delete(id)
            end },
    no = { text = T.SET_KEEP, onClick = function() self:Ask(nil) end } }), 4)
end
