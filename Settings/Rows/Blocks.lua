-- What a page is built of besides settings: a heading of a section, a line of rows side by side, a fold
-- of rarely needed rows, a button with the reason it is pale, a line of words.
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
      x, lineH, n = x + w + gap, math.max(lineH, h), n + 1
    end
  end
  return y + lineH
end

---------------------------------------------------------------- fold
-- Rows.Fold:New(parent, { text, rows, cols })   «▸ Ещё числа»: a click opens the rows under it
local Fold = ns.Class(Kit.Widget)
Rows.Fold = Fold

function Fold:Init(parent, opts)
  Kit.Widget.Init(self, parent)
  local f = self.frame
  self.toggle = Kit.Widget:New(f, "Button")
  local t = self.toggle.frame
  t:SetHeight(S.CONTROL)
  t:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -2)
  self.arrow = Kit.Arrow(t, true)
  self.arrow:SetPoint("LEFT", 0, 0)
  self.text = Kit.Text(t, 12, C.dim)
  self.text:SetPoint("LEFT", 14, 0)
  self.text:SetText(opts.text)
  t:SetWidth(18 + math.ceil(self.text:GetStringWidth()))
  t:SetScript("OnClick", function()
    self.open = not self.open
    Setup.Refresh()
  end)
  self.toggle:OnHover(function(over) Kit.SetColor(self.text, over and C.title or C.dim) end)
  self.line = Rows.Line:New(f, { rows = opts.rows, cols = opts.cols or 2, narrowCols = 1, gap = 16 })
end

function Fold:Refresh()
  self.line:Refresh()
  -- nothing to open: no fold
  self:SetShown(self.line:IsShown())
  self.arrow:Turn(self.open)
  self.line:SetShown(self.open and self.line:IsShown())
end

function Fold:Fit(width, narrow)
  local h = S.CONTROL + 4
  if self.line:IsShown() then
    local lh = self.line:Fit(width, true)
    self.line:ClearPoints():Point("TOPLEFT", self.frame, "TOPLEFT", 0, -h)
    self.line:Size(width, lh)
    h = h + lh
  end
  return h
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
