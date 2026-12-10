-- Rows of «Сортировка»: the card of the thing that was picked with the ways to pick another, the ladder
-- «Почему здесь», and a line of words with a button beside it.
local _, ns = ...
local Kit, Setup, T = ns.UIKit, ns.Setup, ns.L
local C, S = Kit.C, Kit.S
local Rows = Setup.Rows

local function Value(v, ...)
  if type(v) == "function" then return v(...) end
  return v
end

---------------------------------------------------------------- the card of a pick
-- Rows.PickCard:New(parent, { card() -> { name, icon, line, pale } , onTyped(text, field),
--                             onEnter(text, field), onKinds(button) })
-- card: what stands in the card now; pale: nothing is picked, the name is an invitation.
local PickCard = ns.Class(Kit.Widget)
Rows.PickCard = PickCard

local ICON, SIDE_W, CARD_H = 32, 190, 50
local WIDE = 430      -- narrower than this the box to type in goes under the card

function PickCard:Init(parent, opts)
  Kit.Widget.Init(self, parent)
  self.opts = opts
  local f = self.frame
  self.card = CreateFrame("Frame", nil, f)
  self.card:SetHeight(CARD_H)
  Kit.Fill(self.card, C.well)
  Kit.Border(self.card, C.edge)
  self.slot = CreateFrame("Frame", nil, self.card)
  self.slot:SetSize(ICON, ICON)
  self.slot:SetPoint("LEFT", 9, 0)
  Kit.Fill(self.slot, C.button)
  Kit.Border(self.slot, C.edge)
  self.icon = self.slot:CreateTexture(nil, "ARTWORK")
  self.icon:SetAllPoints()
  self.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  self.name = Kit.Text(self.card, 14, C.title)
  self.name:SetWordWrap(false)
  self.name:SetPoint("TOPLEFT", ICON + 18, -9)
  self.line = Kit.Text(self.card, 12, C.dim)
  self.line:SetWordWrap(false)
  self.line:SetPoint("TOPLEFT", ICON + 18, -28)

  self.field = Kit.Field:New(f, { hint = T.SET_SORT_FIELD,
    onTyped = function(text) opts.onTyped(text, self.field) end,
    onEnter = function(text) opts.onEnter(text, self.field) end })
  self.kinds = Kit.Button:New(f, { text = T.SET_SORT_BY_KIND, onClick = function(b) opts.onKinds(b) end })
end

function PickCard:Refresh()
  local card = self.opts.card()
  self.icon:SetShown(card.icon ~= nil)
  if card.icon then self.icon:SetTexture(card.icon) end
  self.name:SetText(card.name or "")
  Kit.SetColor(self.name, card.pale and C.dim or C.title)
  self.line:SetText(card.line or "")
end

function PickCard:Fit(width)
  local f = self.frame
  local wide = width >= WIDE
  local cardW = wide and (width - SIDE_W - 10) or width
  self.card:ClearAllPoints()
  self.card:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
  self.card:SetWidth(cardW)
  self.name:SetWidth(cardW - ICON - 26)
  self.line:SetWidth(cardW - ICON - 26)
  self.field:ClearPoints()
  self.kinds:ClearPoints()
  if wide then
    self.field:Point("TOPLEFT", f, "TOPLEFT", width - SIDE_W, 0):Size(SIDE_W)
    self.kinds:Point("TOPLEFT", f, "TOPLEFT", width - SIDE_W, -(S.CONTROL + 6))
    self.kinds:SetText(T.SET_SORT_BY_KIND, SIDE_W)
    return CARD_H
  end
  local fieldW = width - self.kinds:Width() - 8
  self.kinds:SetText(T.SET_SORT_BY_KIND)
  self.field:Point("TOPLEFT", f, "TOPLEFT", 0, -(CARD_H + 6)):Size(fieldW)
  self.kinds:Point("TOPLEFT", f, "TOPLEFT", fieldW + 8, -(CARD_H + 6))
  return CARD_H + 6 + S.CONTROL
end

---------------------------------------------------------------- «Почему здесь»
-- Rows.Ladder:New(parent, { steps() -> { { name, state, text, group, button } x 4 }, onGroup(group) })
-- state: "yes" (this step decided: gold, what was caught and a button to the group), "no" («нет»),
-- "skipped" («не дошло», pale), "none" (the step is not asked for such a pick: pale and empty).
local Ladder = ns.Class(Kit.Widget)
Rows.Ladder = Ladder

local STEP_H, NUM, NAME_X, NAME_W = 28, 16, 32, 128

function Ladder:Init(parent, opts)
  Kit.Widget.Init(self, parent)
  self.opts, self.steps = opts, {}
  local f = self.frame
  Kit.Fill(f, C.well)
  Kit.Border(f, C.edge)
  for i = 1, 4 do
    local row = CreateFrame("Frame", nil, f)
    row:SetHeight(STEP_H)
    row:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -(1 + (i - 1) * STEP_H))
    row:SetPoint("RIGHT", f, "RIGHT", -1, 0)
    row.ring = Kit.Border(row, C.accent)
    row.box = CreateFrame("Frame", nil, row)
    row.box:SetSize(NUM, NUM)
    row.box:SetPoint("LEFT", 7, 0)
    row.boxEdge = Kit.Border(row.box, C.edge)
    row.num = Kit.Text(row.box, 11, C.dim)
    row.num:SetPoint("CENTER", 0, 0)
    row.num:SetText(i)
    row.name = Kit.Text(row, 12, C.text)
    row.name:SetPoint("LEFT", NAME_X, 0)
    row.what = Kit.Text(row, 12, C.mute)
    row.what:SetWordWrap(false)
    row.what:SetPoint("LEFT", NAME_X + NAME_W, 0)
    row.go = Kit.Button:New(row, { onClick = function() opts.onGroup(row.step.group) end })
    row.go:Point("RIGHT", row, "RIGHT", -5, 0)
    self.steps[i] = row
  end
  f:SetHeight(2 + 4 * STEP_H)
end

function Ladder:Refresh()
  local steps = self.opts.steps()
  for i, row in ipairs(self.steps) do
    local step = steps[i]
    local yes = step.state == "yes"
    row.step = step
    row.name:SetText(step.name)
    row.ring:SetColor(C.accent, yes and 1 or 0)
    row.boxEdge:SetColor(yes and C.accent or C.edge)
    Kit.SetColor(row.num, yes and C.picked or C.dim)
    Kit.SetColor(row.name, yes and C.title or C.text)
    Kit.SetColor(row.what, yes and C.picked or C.mute)
    row.what:SetText(step.text or "")
    row.go:SetShown(yes and step.button ~= nil)
    if yes and step.button then row.go:SetText(step.button) end
    row:SetAlpha((step.state == "skipped" or step.state == "none") and S.PALE or 1)
  end
end

function Ladder:Fit(width)
  for _, row in ipairs(self.steps) do
    local right = row.go:IsShown() and row.go:Width() + 12 or 8
    row.what:SetWidth(math.max(20, width - 2 - NAME_X - NAME_W - right))
  end
  return 2 + 4 * STEP_H
end

---------------------------------------------------------------- words and a button
-- Rows.Note:New(parent, { text() -> words (nil: no row), button() -> its name (nil: no button),
--                         onClick(), kind })
local Note = ns.Class(Kit.Widget)
Rows.Note = Note

function Note:Init(parent, opts)
  Kit.Widget.Init(self, parent)
  self.opts = opts
  self.text = Kit.Text(self.frame, 12, C.dim)
  self.text:SetWordWrap(true)
  self.text:SetJustifyH("LEFT")
  self.button = Kit.Button:New(self.frame, { kind = opts.kind or "quiet", onClick = opts.onClick })
end

function Note:Refresh()
  local text = Value(self.opts.text)
  self:SetShown(text ~= nil)
  if not text then return end
  self.text:SetText(text)
  local name = Value(self.opts.button)
  self.button:SetShown(name ~= nil)
  if name then self.button:SetText(name) end
end

function Note:Fit(width)
  local f = self.frame
  local bw = self.button:IsShown() and self.button:Width() or 0
  self.text:ClearAllPoints()
  self.button:ClearPoints()
  -- the button beside the words while both fit in a line, else under them
  self.text:SetWidth(0)
  local beside = bw == 0 or 10 + self.text:GetStringWidth() + 12 + bw <= width
  if beside then
    self.text:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -8)
    self.text:SetWidth(width - 10 - (bw > 0 and bw + 12 or 0))
    if bw > 0 then self.button:Point("TOPRIGHT", f, "TOPLEFT", width, -3) end
    return math.max(S.ROW, math.ceil(self.text:GetStringHeight()) + 14)
  end
  self.text:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -6)
  self.text:SetWidth(width - 10)
  local h = math.ceil(self.text:GetStringHeight()) + 10
  self.button:Point("TOPLEFT", f, "TOPLEFT", 10, -h)
  return h + S.CONTROL + 4
end
