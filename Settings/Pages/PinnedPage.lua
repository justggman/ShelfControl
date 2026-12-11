-- The page of «Pinned» in «Группы»: the strip above (or below) the groups is a group like any other - a
-- name, shown or not, folded or not, what it catches by a word, a property or a type - and also what the
-- player pinned by hand and where the strip stands. It has no section and cannot be deleted.
local _, ns = ...
local Kit, Setup, G, T = ns.UIKit, ns.Setup, ns.Groups, ns.L
local Rows, S = Setup.Rows, ns.Store
local Model, Groups = Setup.GroupsModel, Setup.GroupsPage

local Pinned = ns.Class(Groups.KINDS.group)
Groups.KINDS.pinned = Pinned

function Pinned:Valid() return true end

function Pinned:Opened()
  Groups.KINDS.group.Opened(self)
  self.target = G.PINNED
end

function Pinned:Phrase()
  local at = T["SET_PINS_AT_" .. tostring(ns.Opt("pinsAt")):upper()] or T.SET_PINS_AT_TOP
  return T.SET_GROUP_PHRASE:format(at, Model.Count(G.PINNED))
end

function Pinned:Build()
  local body = self:Body()
  self:Add(Groups.RevertAsk(self, function() return Setup.GroupEdits.OfGroup(G.PINNED) end), 2)
  self:LookRows(body)
  self:Add(Rows.Heading:New(body, { text = T.SET_CATCHES }), 10)
  self:HandRow(body)
  self:WordRows(body)
  self:RuleRows(body)
end

function Pinned:LookRows(body)
  self.name = Kit.Field:New(body, { max = ns.NAME_MAX, onCommit = function(text) self:Rename(text) end })
  self:Add(Rows.Labeled:New(body, { name = T.OPT_NAME, control = self.name, width = 170,
    why = function() return self.nameError end }))
  self:Add(Rows.For(body, "pins"), 2)
  self:Add(Rows.For(body, "pinsAt"))
  self:Add(Rows.Tick:New(body, { text = T.SET_GROUP_FOLDED,
    get = function() return ns.Folded("bag")[G.PINNED] == true end,
    set = function(on) ns.SetFolded("bag", G.PINNED, on) end }))
end

function Pinned:Prepare()
  self.target = G.PINNED
  if not self.nameError and not self.name.frame:HasFocus() then self.name:SetText(G.GroupName(G.PINNED)) end
end

-- What the player pinned by hand, in the bag's order; a cross unpins it.
function Pinned:HandRow(body)
  self:Add(Rows.Catch:New(body, { name = T.SET_CATCH_HAND, empty = T.SET_PINS_HAND_EMPTY,
    items = function()
      local chips = {}
      for i, id in ipairs(S.Pins(ns.cdb, "bag")) do
        chips[i] = { text = ns.ItemName(id), icon = ns.ItemIcon(id), mark = "x", id = id, note = T.SET_PINS_HAND_NOTE }
      end
      return chips
    end,
    onChip = function(chip)
      S.Unpin(S.Pins(ns.cdb, "bag"), chip.item.id)
      ns.RelayoutAll()
      Setup.Refresh()
    end }))
end
