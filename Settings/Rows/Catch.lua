-- Catch: one way a group catches things, as a row of the table «Что ловит» - its number (the order the
-- ways are tried in), its name, what is caught this way as chips in a line, and a button that adds one.
--   Rows.Catch:New(parent, { number, name, items() -> { chip items (Kit.Chip) }, empty (words when there
--                            are none), onChip(chip), add = { text, onClick(button) } })
local _, ns = ...
local Kit, Setup = ns.UIKit, ns.Setup
local C, S = Kit.C, Kit.S
local Rows = Setup.Rows

local Catch = ns.Class(Kit.Widget)
Rows.Catch = Catch

local PAD, NUM, NAME_X, NAME_W, GAP, LINE = 6, 16, 30, 122, 4, 24
local WIDE = 430      -- narrower than this the chips go under the name

function Catch:Init(parent, opts)
  Kit.Widget.Init(self, parent)
  self.opts, self.chips = opts, {}
  local f = self.frame
  Kit.EdgeLine(f, "BOTTOM", C.line)
  if opts.number then
    self.box = CreateFrame("Frame", nil, f)
    self.box:SetSize(NUM, NUM)
    self.box:SetPoint("TOPLEFT", PAD, -7)
    Kit.Border(self.box, C.accent)
    local n = Kit.Text(self.box, 11, C.picked)
    n:SetPoint("CENTER", 0, 0)
    n:SetText(opts.number)
  end
  self.name = Kit.Text(f, 12, C.text)
  self.name:SetPoint("TOPLEFT", NAME_X, -9)
  self.name:SetText(opts.name)
  self.empty = Kit.Text(f, 12, C.mute)
  self.empty:SetWordWrap(true)
  self.empty:SetText(opts.empty or "")
  if opts.add then
    self.add = Kit.Button:New(f, { text = opts.add.text, onClick = function(button) opts.add.onClick(button) end })
  end
end

function Catch:Chip(i)
  local chip = self.chips[i]
  if not chip then
    chip = Kit.Chip:New(self.frame, { onClick = self.opts.onChip })
    self.chips[i] = chip
  end
  return chip
end

function Catch:Refresh()
  local items = self.opts.items()
  self.count = #items
  for i, item in ipairs(items) do
    local chip = self:Chip(i)
    chip:Set(item)
    chip:SetShown(true)
  end
  for i = #items + 1, #self.chips do self.chips[i]:SetShown(false) end
  self.empty:SetShown(#items == 0)
end

function Catch:Fit(width)
  local f = self.frame
  local wide = width >= WIDE
  local addW = self.add and self.add:Width() or 0
  if self.add then self.add:ClearPoints():Point("TOPRIGHT", f, "TOPLEFT", width - PAD, -4) end
  -- the chips: beside the name up to the button, or under the name across the row
  local left = wide and (NAME_X + NAME_W) or NAME_X
  local right = wide and (width - PAD - addW - (self.add and 8 or 0)) or (width - PAD)
  local top = wide and 5 or (LINE + 6)
  local x, y = left, top
  if self.count == 0 then
    self.empty:ClearAllPoints()
    self.empty:SetPoint("TOPLEFT", f, "TOPLEFT", left, -(top + 4))
    self.empty:SetWidth(right - left)
    return math.max(S.ROW + 2, top + 4 + math.ceil(self.empty:GetStringHeight()) + 8)
  end
  for i = 1, self.count do
    local chip = self.chips[i]
    local w = chip:Width()
    if x > left and x + w > right then x, y = left, y + LINE end
    chip:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", x, -y)
    x = x + w + GAP
  end
  return y + LINE + 6
end
