-- MovePanel: «Переложить…» of «Сортировка» - which way to move (this one, a word of its name, the whole
-- type), into which group, and the list of what would go along, shown before anything is done.
--   Rows.MovePanel:New(parent, {
--     state() -> nil (no panel) | { modes = { { id, text } }, mode, target = words in the list of groups,
--                                   groups() -> items of that list, words = { { text, word } } (nil: the
--                                   way is not «a word»), word, rows = { { name, icon, where, from, to } },
--                                   heading, apply = { text, pale } },
--     onMode(id), onTarget(item), onWord(word), onApply(), onCancel() })
local _, ns = ...
local Kit, Setup, T = ns.UIKit, ns.Setup, ns.L
local C, S = Kit.C, Kit.S
local Rows = Setup.Rows

local MovePanel = ns.Class(Kit.Widget)
Rows.MovePanel = MovePanel

local PAD, GAP, LINE, ITEM_H, MAX_ITEMS, DROP_W = 8, 4, 28, 20, 8, 170

function MovePanel:Init(parent, opts)
  Kit.Widget.Init(self, parent)
  self.opts = opts
  self.modes, self.words, self.items = {}, {}, {}
  local f = self.frame
  Kit.Fill(f, C.well)
  Kit.Border(f, C.accent)
  self.into = Kit.Text(f, 12, C.dim)
  self.into:SetText(T.SET_SORT_INTO)
  self.drop = Kit.Drop:New(f, { width = DROP_W, items = function() return self.state.groups() end,
                                onPick = function(item) opts.onTarget(item) end })
  self.wordName = Kit.Text(f, 12, C.dim)
  self.wordName:SetText(T.SET_SORT_WORD)
  self.heading = Kit.Text(f, 12, C.title)
  self.more = Kit.Text(f, 12, C.mute)
  self.apply = Kit.Button:New(f, { kind = "main", onClick = function() opts.onApply() end })
  self.cancel = Kit.Button:New(f, { text = T.SET_SORT_CANCEL, onClick = function() opts.onCancel() end })
end

-- A button of a line of choices: the one in use is held down.
local function Choice(list, i, parent, onClick)
  local b = list[i]
  if not b then
    b = Kit.Button:New(parent, { onClick = function(self) onClick(self.value) end })
    list[i] = b
  end
  return b
end

function MovePanel:Item(i)
  local row = self.items[i]
  if row then return row end
  local f = self.frame
  row = CreateFrame("Frame", nil, f)
  row:SetHeight(ITEM_H)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(14, 14)
  row.icon:SetPoint("LEFT", 0, 0)
  row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  row.name = Kit.Text(row, 12, C.text)
  row.name:SetWordWrap(false)
  row.name:SetPoint("LEFT", 19, 0)
  row.where = Kit.Text(row, 11, C.mute)
  row.where:SetWordWrap(false)
  row.path = Kit.Text(row, 12, C.dim)
  row.path:SetWordWrap(false)
  row.path:SetJustifyH("RIGHT")
  row.path:SetPoint("RIGHT", 0, 0)
  self.items[i] = row
  return row
end

function MovePanel:Refresh()
  local st = self.opts.state()
  self.state = st
  self:SetShown(st ~= nil)
  if not st then return end
  for i, mode in ipairs(st.modes) do
    local b = Choice(self.modes, i, self.frame, self.opts.onMode)
    b.value = mode.id
    b:SetText(mode.text)
    b:SetPressed(mode.id == st.mode)
    b:SetShown(true)
  end
  for i = #st.modes + 1, #self.modes do self.modes[i]:SetShown(false) end
  self.drop:SetText(st.target)

  local words = st.words or {}
  self.wordName:SetShown(st.words ~= nil)
  for i, w in ipairs(words) do
    local b = Choice(self.words, i, self.frame, self.opts.onWord)
    b.value = w.word
    b:SetText(w.text)
    b:SetPressed(w.word == st.word)
    b:SetShown(true)
  end
  for i = #words + 1, #self.words do self.words[i]:SetShown(false) end

  self.heading:SetText(st.heading)
  self.shown = math.min(#st.rows, MAX_ITEMS)
  for i = 1, self.shown do
    local row, item = self:Item(i), st.rows[i]
    row.icon:SetTexture(item.icon)
    row.name:SetText(item.name)
    row.where:SetText(item.where == "bank" and T.SET_SORT_IN_BANK or T.SET_SORT_IN_BAG)
    row.path:SetText(item.to and T.SET_SORT_PATH:format(item.from, item.to) or item.from)
    row:Show()
  end
  for i = self.shown + 1, #self.items do self.items[i]:Hide() end
  local rest = #st.rows - self.shown
  self.more:SetShown(rest > 0)
  if rest > 0 then self.more:SetText(T.SET_SORT_MORE:format(rest)) end
  self.apply:SetText(st.apply.text)
  self.apply:SetPale(st.apply.pale)
end

-- Puts buttons in a line from x, wrapping at the right edge. -> x after the last, y of the last line.
local function Flow(frame, list, n, x0, x, y, right, step)
  for i = 1, n do
    local b = list[i]
    local w = b:Width()
    if x > x0 and x + w > right then x, y = x0, y + step end
    b:ClearPoints():Point("TOPLEFT", frame, "TOPLEFT", x, -y)
    x = x + w + GAP
  end
  return x, y
end

function MovePanel:Fit(width)
  local st, f = self.state, self.frame
  if not st then return 0 end
  local right = width - PAD
  -- the ways, then «в» and the group: beside them while there is room
  local x, y = Flow(f, self.modes, #st.modes, PAD, PAD, PAD, right, LINE)
  local intoW = math.ceil(self.into:GetStringWidth())
  if x + 8 + intoW + 6 + DROP_W > right then x, y = PAD, y + LINE else x = x + 8 end
  self.into:ClearAllPoints()
  self.into:SetPoint("TOPLEFT", f, "TOPLEFT", x, -(y + 5))
  self.drop:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", x + intoW + 6, -y)
  y = y + LINE

  if st.words then
    self.wordName:ClearAllPoints()
    self.wordName:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(y + 5))
    local left = PAD + math.ceil(self.wordName:GetStringWidth()) + 8
    local _, last = Flow(f, self.words, #st.words, left, left, y, right, LINE - 2)
    y = last + LINE
  end

  self.heading:ClearAllPoints()
  self.heading:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(y + 4))
  y = y + 22
  local inner = width - PAD * 2
  for i = 1, self.shown do
    local row = self.items[i]
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
    row:SetWidth(inner)
    -- the name takes what it needs up to a half, «в сумке» after it, the way at the right
    row.name:SetWidth(0)
    local nameW = math.min(math.ceil(row.name:GetStringWidth()) + 1, math.floor(inner * 0.45))
    row.name:SetWidth(nameW)
    local whereW = math.ceil(row.where:GetStringWidth())
    row.where:ClearAllPoints()
    row.where:SetPoint("LEFT", 19 + nameW + 8, 0)
    row.path:SetWidth(math.max(40, inner - 19 - nameW - 8 - whereW - 10))
    y = y + ITEM_H
  end
  if self.more:IsShown() then
    self.more:ClearAllPoints()
    self.more:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 19, -(y + 2))
    y = y + ITEM_H
  end

  y = y + 6
  self.apply:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", PAD, -y)
  self.cancel:ClearPoints()
  if PAD + self.apply:Width() + GAP + self.cancel:Width() <= right then
    self.cancel:Point("TOPLEFT", f, "TOPLEFT", PAD + self.apply:Width() + GAP + 2, -y)
  else
    y = y + LINE
    self.cancel:Point("TOPLEFT", f, "TOPLEFT", PAD, -y)
  end
  return y + S.CONTROL + PAD
end
