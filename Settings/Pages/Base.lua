-- The page of a tab whose rows are settings of the catalog: its button at the right is «Как было
-- изначально» for the whole tab, pale while nothing on it is changed.
local _, ns = ...
local Setup, T = ns.Setup, ns.L
local Rows = Setup.Rows

local Base = ns.Class(Setup.Page)
Setup.SettingsPage = Base
Base.ROW_GAP = 8

function Base:Action()
  local id = self.tab.id
  return { text = T.SET_AS_FIRST, pale = Setup.Changes.Count(id) == 0,
           onClick = function() Setup.Changes.RevertTab(id) end }
end

-- Shorthands for Build: each makes a row on the page's body (Row and Head do not add it).
function Base:Row(id, opts) return Rows.For(self:Body(), id, opts) end

function Base:Set(id, gap, opts) return self:Add(self:Row(id, opts), gap) end

function Base:Head(key, back) return self:Add(Rows.Heading:New(self:Body(), { text = T[key], back = back }), 20) end

function Base:Line(ids, opts)
  opts = opts or {}
  opts.rows = {}
  for i, id in ipairs(ids) do opts.rows[i] = type(id) == "string" and self:Row(id) or id end
  return self:Add(Rows.Line:New(self:Body(), opts), opts.above)
end

-- Every page of settings is two columns of sections (a heading and its rows): Left() and Right() send
-- the rows that follow into a column, Full() puts them under both, across the whole width.
function Base:Add(row, gap)
  if self.into then return self.into:Add(row, gap) end
  return Setup.Page.Add(self, row, gap)
end

function Base:Left()
  self.into = nil
  self.into = self:Add(Rows.Columns:New(self:Body(), { rowGap = Base.ROW_GAP }), 16)
  self.into:Into(1)
end

function Base:Right() self.into:Into(2) end

function Base:Full() self.into = nil end
