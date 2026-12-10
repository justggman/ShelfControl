-- What a page is built of besides settings: a heading of a section, a line of rows side by side, a button
-- with the reason it is pale, a line of words.
local _, ns = ...
local Kit, Setup, T = ns.UIKit, ns.Setup, ns.L
local C, S = Kit.C, Kit.S
local Rows = Setup.Rows

---------------------------------------------------------------- heading
-- Rows.Heading:New(parent, { text, back = { text, shown(), onClick } })   back: a quiet button at the right
local Heading = ns.Class(Kit.Widget)
Rows.Heading = Heading

function Heading:Init(parent, opts)
  Kit.Widget.Init(self, parent)
  self.opts = opts
  local f = self.frame
  f:SetHeight(24)
  local bar = Kit.Gradient(f, "HORIZONTAL")
  bar:ClearAllPoints()
  bar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
  bar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
  bar:SetHeight(21)
  bar:Set(C.glow, 0.3, C.glow, 0)
  self.text = Kit.Text(f, 13, C.picked)
  self.text:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 8, 5)
  self.text:SetText(opts.text)
  Kit.EdgeLine(f, "BOTTOM", C.line)
  if opts.back then
    self.back = Kit.Button:New(f, { kind = "quiet", size = 11, height = 18, text = opts.back.text,
                                    onClick = opts.back.onClick })
    self.back:Point("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 3)
  end
end

function Heading:Refresh()
  if self.back then self.back:SetShown(self.opts.back.shown == nil or self.opts.back.shown()) end
end

---------------------------------------------------------------- rows side by side
-- Rows.Line:New(parent, { rows, cols, narrowCols, gap, rowGap })
-- cols: so many columns of one width (narrowCols in the narrow window); without it each row takes the
-- width it wants and the line wraps when they do not fit. Hidden rows take no place.
local Line = ns.Class(Kit.Widget)
Rows.Line = Line

function Line:Init(parent, opts)
  Kit.Widget.Init(self, parent)
  self.rows, self.opts = opts.rows, opts
  for _, row in ipairs(self.rows) do row.frame:SetParent(self.frame) end
end

function Line:Refresh()
  local any = false
  for _, row in ipairs(self.rows) do
    if row.Refresh then row:Refresh() end
    any = any or row:IsShown()
  end
  self:SetShown(any)
end

function Line:Fit(width, narrow)
  local o = self.opts
  local gap, rowGap = o.gap or 12, o.rowGap or 0
  local cols = narrow and (o.narrowCols or (o.cols and 1)) or o.cols
  local colW = cols and math.floor((width - gap * (cols - 1)) / cols)
  local x, y, lineH, n = 0, 0, 0, 0
  for _, row in ipairs(self.rows) do
    if row:IsShown() then
      local w = colW or math.min(width, row.Natural and row:Natural() or width)
      if n > 0 and ((cols and n % cols == 0) or (not cols and x + w > width)) then
        x, y, lineH = 0, y + lineH + rowGap, 0
      end
      local h = row.Fit and row:Fit(w, narrow) or row:Height()
      row:ClearPoints():Point("TOPLEFT", self.frame, "TOPLEFT", x, -y)
      row:Size(w, h)
      row.y = y
      x, lineH, n = x + w + gap, math.max(lineH, h), n + 1
    end
  end
  return y + lineH
end

---------------------------------------------------------------- two columns
-- Rows.Columns:New(parent, { rowGap })   two columns of rows; in the narrow window the right one goes
-- under the left. columns:Into(1 or 2) says where Add puts the rows that follow. Hidden rows take no place.
local Columns = ns.Class(Kit.Widget)
Rows.Columns = Columns
Columns.GAP = 22

function Columns:Init(parent, opts)
  Kit.Widget.Init(self, parent)
  self.opts, self.cols, self.rows, self.at = opts, { {}, {} }, {}, 1
end

function Columns:Into(n) self.at = n end

function Columns:Add(row, gap)
  row.gap = gap or 0
  row.frame:SetParent(self.frame)
  table.insert(self.cols[self.at], row)
  self.rows[#self.rows + 1] = row
  return row
end

Columns.Refresh = Line.Refresh

-- The rows of a column one under another from y; the gap of a row counts only after another row.
function Columns:Stack(rows, x, width, y, narrow)
  for _, row in ipairs(rows) do
    if row:IsShown() then
      if y > 0 then y = y + row.gap + (self.opts.rowGap or 0) end
      local h = row.Fit and row:Fit(width, narrow) or row:Height()
      row:ClearPoints():Point("TOPLEFT", self.frame, "TOPLEFT", x, -y)
      row:Size(width, h)
      row.y = y
      y = y + h
    end
  end
  return y
end

function Columns:Fit(width, narrow)
  local left, right = self.cols[1], self.cols[2]
  if narrow then return self:Stack(right, 0, width, self:Stack(left, 0, width, 0, true), true) end
  local colW = math.floor((width - Columns.GAP) / 2)
  return math.max(self:Stack(left, 0, colW, 0), self:Stack(right, colW + Columns.GAP, colW, 0))
end

---------------------------------------------------------------- button
-- Rows.Action:New(parent, { text, onClick, why() })   why: the key of the reason it does nothing now;
-- text may be a function: a link that counts («Твоих правок в профиле: 3»)
local Action = ns.Class(Kit.Widget)
Rows.Action = Action

function Action:Init(parent, opts)
  Kit.Widget.Init(self, parent)
  self.opts = opts
  local f = self.frame
  self.button = Kit.Button:New(f, { text = type(opts.text) ~= "function" and opts.text or "", onClick = opts.onClick,
                                    kind = opts.kind })
  self.button:Point("TOPLEFT", f, "TOPLEFT", 10, -3)
  self.why = Kit.Text(f, 11, C.soft)
  self.why:SetJustifyH("LEFT")
  self.why:SetWordWrap(true)
end

function Action:Refresh()
  if type(self.opts.text) == "function" then self.button:SetText(self.opts.text()) end
  local why = self.opts.why and self.opts.why() or nil
  self.button:SetPale(why ~= nil)
  self.why:SetText(why and T[why] or "")
  self.why:SetShown(why ~= nil)
end

function Action:Natural() return 10 + self.button:Width() + 8 end

function Action:Fit(width)
  if not self.why:IsShown() then return S.ROW end
  local x = 10 + self.button:Width() + 10
  self.why:ClearAllPoints()
  if width - x >= 160 then
    self.why:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -8)
    self.why:SetWidth(width - x)
    return math.max(S.ROW, math.ceil(self.why:GetStringHeight()) + 12)
  end
  self.why:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 10, -S.ROW)
  self.why:SetWidth(width - 10)
  return S.ROW + math.ceil(self.why:GetStringHeight()) + 4
end

---------------------------------------------------------------- words
-- Rows.Words:New(parent, { text })   a line of quiet words (what an empty page says)
local Words = ns.Class(Kit.Widget)
Rows.Words = Words

function Words:Init(parent, opts)
  Kit.Widget.Init(self, parent)
  self.opts = opts
  self.text = Kit.Text(self.frame, 12, C.dim)
  self.text:SetJustifyH("LEFT")
  self.text:SetWordWrap(true)
  self.text:SetPoint("TOPLEFT", 10, -6)
end

function Words:Refresh()
  local t = self.opts.text
  self.text:SetText(type(t) == "function" and t() or t)
end

function Words:Fit(width)
  self.text:SetWidth(width - 10)
  return math.ceil(self.text:GetStringHeight()) + 12
end
