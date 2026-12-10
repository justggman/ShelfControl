-- Page: what a tab of the settings window shows. The plain page is a title, a phrase under it (when the
-- page has something to say) and one button at the right (when the page has a main action); under them
-- its rows, one under another, which scroll when they are taller than the window.
-- A page of its own (Settings\Pages) is a child of this kind:
--   local Cells = ns.Class(Setup.Page);  Setup.RegisterPage("cells", Cells)
--   function Cells:Build()   self:Add(row) for each row, once, when the page is first opened
--   function Cells:Phrase()  the phrase under the title now, nil for none
--   function Cells:Action()  { text, kind, pale, onClick, onPale } of the button at the right, nil for none
--   function Cells:Back()    { text, onClick } of the way back above the title («‹ Все группы»), nil for none
-- A row is a widget; it may have Fit(width, narrow) -> its height at that width, and Refresh().
local _, ns = ...
local Kit, Setup, T = ns.UIKit, ns.Setup, ns.L
local C, S = Kit.C, Kit.S

local Page = ns.Class(Kit.Widget)
Setup.Page = Page

local TOP, TITLE_H, PHRASE_H, HEAD_GAP, BACK_H = 14, 26, 16, 10, 28

function Page:Init(window, tab)
  Kit.Widget.Init(self, window.host)
  self.window, self.tab, self.rows = window, tab, {}
  local f = self.frame
  f:SetAllPoints(window.host)
  f:Hide()
  self.title = Kit.Text(f, 20, C.title)
  self.phrase = Kit.Text(f, 12, C.dim)
  self.phrase:SetWordWrap(true)
  self.action = Kit.Button:New(f, {
    onClick = function() local a = self:Action(); if a and a.onClick then a.onClick() end end,
    onPale = function() local a = self:Action(); if a and a.onPale then a.onPale() end end,
  })
  self.back = Kit.Button:New(f, {
    onClick = function() local b = self:Back(); if b and b.onClick then b.onClick() end end })
  self.scroll = Kit.Scroll:New(f)
end

-- A page that is no tab's (Window:Cover) has no tab and says its own title.
function Page:Title() return T[self.tab.name] end
function Page:Phrase() return nil end
function Page:Action() return nil end
function Page:Back() return nil end
function Page:Build() end
Page.ROW_GAP = 0            -- air between two rows; a page of settings has some (Settings\Pages\Base.lua)

-- The frame rows are made on.
function Page:Body() return self.scroll.body end

-- gap: the space above the row (nil: none).
function Page:Add(row, gap)
  row.gap = gap or 0
  self.rows[#self.rows + 1] = row
  return row
end

-- The page was opened, or something it shows changed.
function Page:Refresh()
  if not self.built then
    self.built = true
    self:Build()
  end
  self.title:SetText(self:Title())
  local phrase, action, back = self:Phrase(), self:Action(), self:Back()
  self.phrase:SetText(phrase or "")
  self.back:SetShown(back ~= nil)
  if back then self.back:SetText(back.text) end
  self.action:SetShown(action ~= nil)
  if action then
    self.action.kind = action.kind
    self.action:SetText(action.text)
    self.action:SetPale(action.pale)
  end
  for _, row in ipairs(self.rows) do
    if row.Refresh then row:Refresh() end
  end
  self:Layout()
end

-- Puts the header and the rows in their places for the width the window has now.
function Page:Layout()
  local f, narrow = self.frame, self.window.narrow
  local pad = narrow and S.PAD_NARROW or S.PAD
  local width = self.window.host:GetWidth() - pad * 2
  local hasPhrase, hasAction = self.phrase:GetText() ~= nil and self.phrase:GetText() ~= "", self.action:IsShown()

  local top = TOP
  if self.back:IsShown() then
    self.back:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", pad, -(TOP - 2))
    top = TOP + BACK_H
  end
  self.title:ClearAllPoints()
  self.title:SetPoint("TOPLEFT", f, "TOPLEFT", pad, -top)
  local y = top + TITLE_H
  -- wide: the button stands at the right of the title; narrow: under the title and the phrase
  local textW = (hasAction and not narrow) and width - self.action:Width() - 10 or width
  self.title:SetWidth(textW)
  if hasPhrase then
    self.phrase:ClearAllPoints()
    self.phrase:SetPoint("TOPLEFT", f, "TOPLEFT", pad, -(y + 2))
    self.phrase:SetWidth(textW)
    y = y + 2 + math.max(PHRASE_H, math.ceil(self.phrase:GetStringHeight()))
  end
  if hasAction then
    self.action:ClearPoints()
    if narrow then
      self.action:Point("TOPLEFT", f, "TOPLEFT", pad, -(y + 4))
      y = y + 4 + S.CONTROL
    else
      self.action:Point("TOPRIGHT", f, "TOPRIGHT", -pad, -top)
    end
  end
  y = y + HEAD_GAP

  self.scroll:ClearPoints()
  self.scroll:Point("TOPLEFT", f, "TOPLEFT", pad, -y)
  -- the scroll's thumb stands in the page's margin, not on the rows
  self.scroll:Point("BOTTOMRIGHT", f, "BOTTOMRIGHT", -pad + 8, 8)
  local at = 0
  for _, row in ipairs(self.rows) do
    if row:IsShown() then
      at = at + row.gap + (at > 0 and self.ROW_GAP or 0)
      local h = row.Fit and row:Fit(width, narrow) or row:Height()
      row:ClearPoints()
      row:Point("TOPLEFT", self.scroll.body, "TOPLEFT", 0, -at)
      row:Size(width, h)
      row.top, row.bottom = at, at + h
      at = at + h
    end
  end
  self.scroll:SetContentHeight(at)
end

-- The row of a setting on the page and the row of the page it stands in (itself, a line or a fold).
local function Find(rows, id)
  for _, row in ipairs(rows) do
    if row.setting and row.setting.id == id then return row, row end
    local inner = row.rows or (row.line and row.line.rows)
    if inner then
      local hit = Find(inner, id)
      if hit then return hit, row end
    end
  end
end

function Page:RowOf(id) return Find(self.rows, id) end

-- Opens the fold the row of a setting is folded away in. -> the row, the row of the page it stands in.
function Page:Unfold(id)
  if not self.built then self:Refresh() end
  local row, outer = self:RowOf(id)
  if row and outer ~= row and outer.line and not outer.open then
    outer.open = true
    self:Refresh()
  end
  return row, outer
end

local FLASH = 2
-- Shows the row of a setting: opens the fold it is in, brings it into view and outlines it in gold for
-- two seconds. -> the row (nil: the page has no row for it).
function Page:PointAt(id)
  local row, outer = self:Unfold(id)
  if not row then return nil end
  self:Reveal(outer)
  row.flash = row.flash or Kit.Border(row.frame, C.picked, 1, "OVERLAY")
  row.flash:SetShown(true)
  row.flashed = (row.flashed or 0) + 1
  local n = row.flashed
  C_Timer.After(FLASH, function()
    if row.flashed == n then row.flash:SetShown(false) end
  end)
  return row
end

-- Brings a row into view (the search and «Что это на сумке?» open a page at a row).
function Page:Reveal(row)
  if row.top then self.scroll:Reveal(row.top, row.bottom) end
end
