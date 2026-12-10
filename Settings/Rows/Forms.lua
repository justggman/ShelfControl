-- Rows of a page that are not settings of the catalog: a name with a control beside it (a list of
-- profiles, a box with a name), buttons side by side, and a question asked right in the page instead of
-- in a window of its own.
local _, ns = ...
local Kit, Setup = ns.UIKit, ns.Setup
local C, S = Kit.C, Kit.S
local Rows = Setup.Rows
local Setting = Rows.Setting
local X, LW, CX = Setting.LABEL_X, Setting.LABEL_W, Setting.CONTROL_X

local function Value(v, ...)
  if type(v) == "function" then return v(...) end
  return v
end

local function Lines(fs) return math.ceil(fs:GetStringHeight()) end

---------------------------------------------------------------- a name and its control
-- Rows.Labeled:New(parent, { name, control, width, pale(), why() -> text, tip = { title, lines } })
-- control: a widget of the kit made on «parent» (the row takes it); why: a line under the row.
local Labeled = ns.Class(Kit.Widget)
Rows.Labeled = Labeled

function Labeled:Init(parent, opts)
  Kit.Widget.Init(self, parent)
  self.opts, self.control = opts, opts.control
  local f = self.frame
  self.control.frame:SetParent(f)
  self.glow = Kit.Fill(f, C.rowHover, "BACKGROUND")
  self.glow:Hide()
  self.label = Kit.Text(f, 12, C.text)
  self.label:SetText(opts.name)
  self.why = Kit.Text(f, 11, C.soft)
  self.why:SetWordWrap(true)
  local function Hovered() self.glow:SetShown(f:IsVisible() and f:IsMouseOver()) end
  self:OnHover(Hovered)
  self.control:OnHover(Hovered)
  if opts.tip then
    self:Tip(opts.tip.title, opts.tip.lines)
    self.control:Tip(opts.tip.title, opts.tip.lines)
  end
end

function Labeled:Refresh()
  local pale = Value(self.opts.pale) and true or false
  self.label:SetAlpha(pale and S.PALE or 1)
  self.control:SetPale(pale)
  local why = Value(self.opts.why)
  self.why:SetText(why or "")
  self.why:SetShown(why ~= nil)
end

function Labeled:Fit(width, narrow)
  local f = self.frame
  local under = narrow or width < Setting.NARROW_UNDER
  local x, y = CX, 0
  self.label:ClearAllPoints()
  if under then
    self.label:SetPoint("TOPLEFT", f, "TOPLEFT", X, -3)
    self.label:SetWidth(width - X)
    x, y = X, 17
  else
    self.label:SetPoint("TOPLEFT", f, "TOPLEFT", X, -8)
    self.label:SetWidth(LW - 6)
  end
  self.control:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", x, -(y + 3))
  self.control:Size(math.min(self.opts.width or 200, width - x - 4))
  local h = y + S.ROW
  if self.why:IsShown() then
    self.why:ClearAllPoints()
    self.why:SetPoint("TOPLEFT", f, "TOPLEFT", x, -h)
    self.why:SetWidth(width - x - 6)
    h = h + Lines(self.why) + 4
  end
  return h
end

---------------------------------------------------------------- buttons side by side
-- Rows.Buttons:New(parent, { buttons = { { text, onClick, pale(), right } }, why() -> text })
-- text may be a function (a button names what it acts on: «Удалить профиль «Рейд»»). right: the button
-- stands at the right edge while the line has room, else it goes to a line of its own. A pale button
-- stays in its place; why says in one line under the row what it does not work for.
local Buttons = ns.Class(Kit.Widget)
Rows.Buttons = Buttons
local GAP = 6

function Buttons:Init(parent, opts)
  Kit.Widget.Init(self, parent)
  self.opts, self.buttons = opts, {}
  for i, b in ipairs(opts.buttons) do
    self.buttons[i] = Kit.Button:New(self.frame, { text = Value(b.text), onClick = b.onClick })
  end
  self.why = Kit.Text(self.frame, 11, C.soft)
  self.why:SetWordWrap(true)
end

function Buttons:Refresh()
  for i, b in ipairs(self.opts.buttons) do
    self.buttons[i]:SetText(Value(b.text))
    self.buttons[i]:SetPale(Value(b.pale))
  end
  local why = Value(self.opts.why)
  self.why:SetText(why or "")
  self.why:SetShown(why ~= nil)
end

function Buttons:Fit(width)
  local f = self.frame
  local x, y = X, 3
  local right
  for i, b in ipairs(self.opts.buttons) do
    local button = self.buttons[i]
    if b.right then
      right = button
    else
      if x > X and x + button:Width() > width then x, y = X, y + S.CONTROL + GAP end
      button:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", x, -y)
      x = x + button:Width() + GAP
    end
  end
  if right then
    right:ClearPoints()
    if x + right:Width() <= width then
      right:Point("TOPRIGHT", f, "TOPLEFT", width, -y)
    else
      y = y + S.CONTROL + GAP
      right:Point("TOPLEFT", f, "TOPLEFT", X, -y)
    end
  end
  local h = y + S.CONTROL + 3
  local whyY = h -- under the last line, so a wrapped button never stands on the note
  if self.why:IsShown() then
    self.why:ClearAllPoints()
    self.why:SetPoint("TOPLEFT", f, "TOPLEFT", X, -whyY)
    self.why:SetWidth((right and y == 3) and math.max(80, width - X - right:Width() - 10) or width - X)
    h = math.max(h, whyY + Lines(self.why) + 3)
  end
  return h
end

---------------------------------------------------------------- a question in the page
-- Rows.Ask:New(parent, { shown(), text(), field = { hint, start(), max, onTyped(typed) },
--                        yes = { text(typed), onClick(typed) }, no = { text, onClick },
--                        note() -> text, error() -> text })
-- A box with a question and its two answers; with «field» the answer is typed and the button «yes» says
-- what will be made of it: «Создать «Мой»». Enter is «yes», Escape is «no». It is a row like the others:
-- the page stays where it was, nothing is covered. note: a quiet line under the answers (what a word
-- would bring, while it is typed); field.onTyped lets the page draw itself again for it.
local Ask = ns.Class(Kit.Widget)
Rows.Ask = Ask
local PAD = 10

function Ask:Init(parent, opts)
  Kit.Widget.Init(self, parent)
  self.opts = opts
  local f = self.frame
  Kit.Fill(f, C.well)
  Kit.Border(f, C.edge)
  self.text = Kit.Text(f, 12, C.text)
  self.text:SetWordWrap(true)
  self.note = Kit.Text(f, 11, C.soft)
  self.note:SetWordWrap(true)
  self.error = Kit.Text(f, 11, C.picked)
  self.error:SetWordWrap(true)
  if opts.field then
    self.field = Kit.Field:New(f, { hint = opts.field.hint, max = opts.field.max,
      onTyped = function(typed)
        self:Name()
        if opts.field.onTyped then opts.field.onTyped(typed) end
      end })
    -- the box's own Enter and Escape answer the question
    self.field.frame:SetScript("OnEnterPressed", function() self:Answer(true) end)
    self.field.frame:SetScript("OnEscapePressed", function() self:Answer(false) end)
  end
  self.yes = Kit.Button:New(f, { kind = "main", onClick = function() self:Answer(true) end })
  self.no = Kit.Button:New(f, { text = Value(opts.no.text), onClick = function() self:Answer(false) end })
end

function Ask:Typed() return self.field and self.field:Text() or nil end

function Ask:Answer(yes)
  local way = yes and self.opts.yes or self.opts.no
  if way.onClick then ns.Safe("settings", way.onClick, self:Typed()) end
end

-- The button «yes» follows what is typed.
function Ask:Name()
  local before = self.yes:Width()
  self.yes:SetText(Value(self.opts.yes.text, self:Typed()))
  if self.yes:Width() ~= before and self.width then self:Fit(self.width) end
end

function Ask:Refresh()
  local shown = Value(self.opts.shown) and true or false
  local opened = shown and not self.was
  self.was = shown
  self:SetShown(shown)
  if not shown then return end
  local text = Value(self.opts.text)
  self.text:SetText(text or "")
  self.text:SetShown(text ~= nil and text ~= "")
  if self.field and opened then
    -- the name offered stands selected: typing replaces it, Enter takes it
    self.field:SetText(Value(self.opts.field.start) or "")
    self.field.frame:SetFocus()
    self.field.frame:HighlightText()
  end
  self:Name()
  local note = Value(self.opts.note)
  self.note:SetText(note or "")
  self.note:SetShown(note ~= nil and note ~= "")
  local err = Value(self.opts.error)
  self.error:SetText(err or "")
  self.error:SetShown(err ~= nil)
end

function Ask:Fit(width)
  local f = self.frame
  self.width = width
  local inner = width - PAD * 2
  local y = PAD - 2
  if self.text:IsShown() then
    self.text:ClearAllPoints()
    self.text:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
    self.text:SetWidth(inner)
    y = y + Lines(self.text) + 6
  end
  local x = PAD
  if self.field then
    local buttons = self.yes:Width() + GAP + self.no:Width()
    local fieldW = math.min(180, inner)
    self.field:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", PAD, -y)
    self.field:Size(fieldW)
    if fieldW + GAP + buttons <= inner then
      x = PAD + fieldW + GAP
    else
      y = y + S.CONTROL + GAP
    end
  end
  self.yes:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", x, -y)
  if x + self.yes:Width() + GAP + self.no:Width() > width - PAD and x == PAD then
    y = y + S.CONTROL + GAP
    self.no:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", PAD, -y)
  else
    self.no:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", x + self.yes:Width() + GAP, -y)
  end
  y = y + S.CONTROL
  if self.note:IsShown() then
    self.note:ClearAllPoints()
    self.note:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(y + 4))
    self.note:SetWidth(inner)
    y = y + 4 + Lines(self.note)
  end
  if self.error:IsShown() then
    self.error:ClearAllPoints()
    self.error:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(y + 4))
    self.error:SetWidth(inner)
    y = y + 4 + Lines(self.error)
  end
  return y + PAD - 2
end

---------------------------------------------------------------- a tick
-- Rows.Tick:New(parent, { text, indent, get(), set(on), pale() -> true | the reason in words, tip })
-- A box to tick that is not a setting of the catalog («Show on the bag» of one group). A pale one stays
-- in its place; when it has a reason, the reason stands beside it.
local Tick = ns.Class(Kit.Widget)
Rows.Tick = Tick

function Tick:Init(parent, opts)
  Kit.Widget.Init(self, parent)
  self.opts = opts
  local f = self.frame
  self.check = Kit.Check:New(f, { text = Value(opts.text), onChange = function(on)
    opts.set(on)
    Setup.Refresh()
  end })
  self.check:Point("TOPLEFT", f, "TOPLEFT", X + (opts.indent or 0), -3)
  self.why = Kit.Text(f, 11, C.soft)
  self.why:SetWordWrap(true)
  if opts.tip then self.check:Tip(opts.tip.title, opts.tip.lines) end
end

function Tick:Refresh()
  self.check:SetChecked(self.opts.get())
  local pale = Value(self.opts.pale)
  self.check:SetPale(pale)
  local why = type(pale) == "string" and pale or nil
  self.why:SetText(why or "")
  self.why:SetShown(why ~= nil)
end

function Tick:Fit(width)
  if not self.why:IsShown() then return S.ROW - 2 end
  local left = X + (self.opts.indent or 0)
  local x = left + self.check:Width() + 12
  self.why:ClearAllPoints()
  if width - x >= 150 then
    self.why:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -7)
    self.why:SetWidth(width - x)
    return math.max(S.ROW - 2, Lines(self.why) + 12)
  end
  self.why:SetPoint("TOPLEFT", self.frame, "TOPLEFT", left, -(S.ROW - 2))
  self.why:SetWidth(width - left)
  return S.ROW + Lines(self.why) + 2
end
