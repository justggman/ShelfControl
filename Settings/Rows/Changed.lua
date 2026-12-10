-- ChangeSection: one section of «Изменено» - a head (the arrow, the tab's picture, its name, how many
-- changes, «Вернуть (N)») and under it a line per change: its name, what it is now (gold) and the button
-- that turns it back. A click on the head folds the section; a click on a line goes where the change was
-- made; the pointer on a line tells the page (it lights the thing on the bag).
--   Rows.ChangeSection:New(parent, {
--     name, picture (a tab's drawing, nil: none), count (false: no number beside the name),
--     edits() -> { { name, value, back (the button's name), ... } }      (none: the section is not there)
--     open() -> bool, onFold(),
--     all = { text(n), onClick() }            the button of the head (nil: none)
--     onRevert(edit), onName(edit), onHover(edit or nil), tip(edit) -> lines of the tooltip })
local _, ns = ...
local Kit, Setup = ns.UIKit, ns.Setup
local C, S = Kit.C, Kit.S
local Rows = Setup.Rows

local HEAD_H, LINE_H, LINE_NARROW_H = 30, 26, 46
local NAME_X, VALUE_X, UNDER = 18, 170, 380
local PICTURE_W, PICTURE_H = 34, 26

---------------------------------------------------------------- one change
local Line = ns.Class(Kit.Widget)

function Line:Init(parent, section)
  Kit.Widget.Init(self, parent, "Button")
  local f, o = self.frame, section.opts
  self.glow = Kit.Fill(f, C.rowHover, "BACKGROUND")
  self.glow:Hide()
  Kit.EdgeLine(f, "BOTTOM", C.line)
  self.name = Kit.Text(f, 12, C.text)
  self.name:SetJustifyH("LEFT")
  self.value = Kit.Text(f, 12, C.picked)
  self.value:SetJustifyH("LEFT")
  self.back = Kit.Button:New(f, { size = 11, onClick = function() o.onRevert(self.edit) end })
  f:SetScript("OnClick", function()
    if o.onName then ns.Safe("settings", o.onName, self.edit) end
  end)
  local function Hovered()
    local over = f:IsVisible() and f:IsMouseOver() and true or false
    self.glow:SetShown(over)
    if over == self.hot then return end
    self.hot = over
    if o.onHover then o.onHover(over and self.edit or nil) end
  end
  self:OnHover(Hovered)
  self.back:OnHover(Hovered)
  self:Tip(function() return self.edit and self.edit.name end,
           function() return o.tip and o.tip(self.edit) end)
end

function Line:Set(edit)
  self.edit = edit
  self.name:SetText(edit.name)
  self.value:SetText(edit.value or "")
  self.back:SetText(edit.back or "")
  self.glow:SetShown(self.frame:IsVisible() and self.frame:IsMouseOver())
end

-- -> the height the line takes at this width.
function Line:Fit(width, under)
  local f = self.frame
  local bw = self.back:Width()
  self.name:ClearAllPoints()
  self.value:ClearAllPoints()
  self.back:ClearPoints()
  if under then
    -- narrow: the name on a line of its own, the value and the button under it
    self.name:SetPoint("TOPLEFT", f, "TOPLEFT", NAME_X, -5)
    self.name:SetWidth(width - NAME_X - 4)
    self.value:SetPoint("TOPLEFT", f, "TOPLEFT", NAME_X, -26)
    self.value:SetWidth(math.max(20, width - NAME_X - bw - 10))
    self.back:Point("TOPRIGHT", f, "TOPLEFT", width - 2, -21)
    return LINE_NARROW_H
  end
  self.name:SetPoint("LEFT", f, "LEFT", NAME_X, 0)
  self.name:SetWidth(VALUE_X - NAME_X - 6)
  self.value:SetPoint("LEFT", f, "LEFT", VALUE_X, 0)
  self.value:SetWidth(math.max(20, width - VALUE_X - bw - 10))
  self.back:Point("RIGHT", f, "LEFT", width - 2, 0)
  return LINE_H
end

---------------------------------------------------------------- the section
local Section = ns.Class(Kit.Widget)
Rows.ChangeSection = Section

function Section:Init(parent, opts)
  Kit.Widget.Init(self, parent)
  self.opts, self.lines, self.edits = opts, {}, {}
  local f = self.frame
  self.head = Kit.Widget:New(f, "Button")
  local h = self.head.frame
  h:SetHeight(HEAD_H)
  h:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
  h:SetPoint("RIGHT", f, "RIGHT", 0, 0)
  Kit.EdgeLine(h, "BOTTOM", C.edge)
  self.arrow = Kit.Arrow(h)
  self.arrow:SetPoint("LEFT", 3, 0)
  if opts.picture then
    self.picture = Kit.Picture:New(h, { w = PICTURE_W, h = PICTURE_H, spec = opts.picture, step = 5 })
  end
  self.name = Kit.Text(h, 13, C.title)
  self.badge = CreateFrame("Frame", nil, h)
  self.badge:SetHeight(16)
  Kit.Border(self.badge, C.plus)
  self.badge.text = Kit.Text(self.badge, 11, C.accent)
  self.badge.text:SetPoint("CENTER")
  self.badge:SetPoint("LEFT", self.name, "RIGHT", 7, 0)
  self.badge:SetShown(opts.count ~= false)
  h:SetScript("OnClick", function() opts.onFold() end)
  self.head:OnHover(function(over) Kit.SetColor(self.name, over and C.picked or C.title) end)
  if opts.all then
    self.all = Kit.Button:New(h, { size = 11, onClick = opts.all.onClick })
    self.all:Point("RIGHT", h, "RIGHT", -2, 0)
  end
end

-- The line that shows the change «id» now (nil: none, or the section is folded).
function Section:LineOf(id)
  for _, line in ipairs(self.lines) do
    if line:IsShown() and line.edit and line.edit.id == id then return line end
  end
end

function Section:Refresh()
  local o = self.opts
  local edits = o.edits() or {}
  self.edits = edits
  self:SetShown(#edits > 0)
  if #edits == 0 then return end
  self.open = o.open() and true or false
  self.arrow:Turn(self.open)
  self.name:SetText(type(o.name) == "function" and o.name() or o.name)
  self.badge.text:SetText(#edits)
  self.badge:SetWidth(math.ceil(self.badge.text:GetStringWidth()) + 10)
  if self.all then self.all:SetText(o.all.text(#edits)) end
  local shown = self.open and #edits or 0
  for i = 1, shown do
    local line = self.lines[i]
    if not line then
      line = Line:New(self.frame, self)
      self.lines[i] = line
    end
    line:SetShown(true)
    line:Set(edits[i])
  end
  for i = shown + 1, #self.lines do self.lines[i]:SetShown(false) end
end

function Section:Fit(width, narrow)
  local f = self.frame
  local under = narrow or width < UNDER
  self.name:ClearAllPoints()
  if self.picture then
    -- the narrow window has no room for the drawings
    self.picture:SetShown(not under)
    self.picture:ClearPoints():Point("LEFT", self.head.frame, "LEFT", NAME_X, 0)
  end
  self.name:SetPoint("LEFT", self.head.frame, "LEFT", (self.picture and not under) and NAME_X + PICTURE_W + 8 or NAME_X, 0)
  local y = HEAD_H
  for _, line in ipairs(self.lines) do
    if line:IsShown() then
      local h = line:Fit(width, under)
      line:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", 0, -y)
      line:Size(width, h)
      y = y + h
    end
  end
  return y
end
