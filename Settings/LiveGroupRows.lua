-- LiveGroupRows: the kinds of rows only the part «Группы» of the settings mode has (its pages are in
-- Settings\LiveGroups.lua): the list of sections and groups, a page's title, a text field, the lists of a
-- group's rules and items. They join the kinds of Settings\LivePanel.lua.
local _, ns = ...
local St, T, Kit, G = ns.Style, ns.L, ns.SettingsKit, ns.Groups
local Live = ns.Live
local LOOK, W, Rows = Live.LOOK, Live.ROW_W, Live.Rows

local LINE = 24          -- a line of the list of groups
local RULE = 26          -- a rule or an item of a group
local MOVE_W = 124       -- «В другую группу»
local RED = { 1, 0.3, 0.2 }

local function Color(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end
local function Changed()
  Live.status = nil
  Live.Refresh()
end

-- Right after a rule of the open group changed: its items stay bright and the rest of the bag goes dim
-- for a moment, so what the change took in is seen at once.
local FLASH = 1.5
function Live.Flash(group)
  local win = ns.bag
  if not (win and group) then return end
  local token = {}
  Live.flash = token
  win.flashGroup = group
  win:Paint()
  C_Timer.After(FLASH, function()
    if Live.flash ~= token then return end
    Live.flash, win.flashGroup = nil, nil
    win:Paint()
  end)
end

local function RuleChanged()
  Changed()
  Live.Flash(Live.sub and Live.sub.group)
end

-- A pool of the lines of a row whose length changes: Line(i) makes the i-th, Use(n) hides the rest.
local function Pool(row, make)
  row.lines = {}
  function row:Line(i)
    if not self.lines[i] then self.lines[i] = make(self, i) end
    self.lines[i]:Show()
    return self.lines[i]
  end
  function row:Use(n)
    for i = n + 1, #self.lines do self.lines[i]:Hide() end
  end
end

-- The small cross that takes a rule or an item back.
local function BackButton(parent, onClick)
  local x = CreateFrame("Button", nil, parent)
  x:SetSize(16, 16)
  x:SetNormalTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
  x:SetHighlightTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Highlight", "ADD")
  x:SetScript("OnClick", onClick)
  St.Tooltip(x, T.OPT_MOVED_BACK)
  return x
end

---------------------------------------------------------------- what the bag holds
-- How many items each group shows in the bag now.
function Live.GroupCounts()
  local n = {}
  for _, cell in ipairs(ns.bag and ns.bag.lay and ns.bag.lay.cells or {}) do
    if cell.state == "item" then n[cell.group] = (n[cell.group] or 0) + 1 end
  end
  return n
end

-- The items of the bag that the group's rules name but another place shows, each with that place and why:
-- { id, text, icon, where, why }.
function Live.OtherMatches(group)
  local win, list, seen = ns.bag, {}, {}
  if not win then return list end
  local words = { words = G.WordsOf(group) }
  for _, st in ipairs(win.stacks or {}) do
    local id = st.itemID
    if id and not seen[id] then
      seen[id] = true
      local it = win:RuleItemOf(id)
      local base = G.BaseGroup(it)
      local rule = ns.db.rules[id]
      if base == group or rule == group or G.Takes(words, it) then
        local now = G.GroupOf(ns.db.rules, it, base)
        local where, why
        if win:IsPinned(id) then
          where, why = Live.PartName("pins"), T.LIVE_G_WHY_PINNED
        elseif now ~= group then
          where = G.GroupName(now)
          why = (not G.IsOn(group) and T.LIVE_G_WHY_HIDDEN) or (rule and rule ~= group and T.LIVE_G_WHY_SINGLE)
                or T.LIVE_G_WHY_EARLIER
        end
        if where then
          list[#list + 1] = { id = id, text = ns.ItemName(id), icon = ns.ItemIcon(id), where = where, why = why }
        end
      end
    end
  end
  table.sort(list, function(a, b) return a.text < b.text end)
  return list
end

---------------------------------------------------------------- a page's title
-- d.text() and, under it, d.sub() (may be absent).
function Rows.title(page, d)
  local row = CreateFrame("Frame", nil, page)
  row.d = d
  row.label = St.Text(row, "GameFontNormal", St.GOLD)
  row.label:SetPoint("TOPLEFT", 0, -4)
  row.label:SetWidth(W)
  row.label:SetJustifyH("LEFT")
  row.label:SetWordWrap(false)
  row.sub = St.Text(row, St.FONT_SMALL, St.UI.dim)
  row.sub:SetPoint("TOPLEFT", 0, -22)
  row.sub:SetWidth(W)
  row.sub:SetJustifyH("LEFT")
  row.sub:SetWordWrap(false)
  function row:Refresh()
    self.label:SetText(self.d.text())
    local sub = self.d.sub and self.d.sub() or nil
    self.sub:SetText(sub or "")
    self.h = sub and 40 or 26
    self:SetSize(W, self.h)
  end
  row:Refresh()
  return row
end

---------------------------------------------------------------- a text field
-- A name over a field. d.get() -> text, d.set(text), d.check(text) -> what is wrong with it (shown under the
-- field while typing; such a text is not taken), d.hint, d.max. d.live: every keystroke is taken at once.
function Rows.field(page, d)
  local row = CreateFrame("Frame", nil, page)
  row.d, row.part = d, page.part
  row.label = St.Text(row, St.FONT, St.UI.text)
  row.label:SetPoint("TOPLEFT", 0, -4)
  row.label:SetText(T[d.label])
  local box = Kit.Input(row)
  row.box = box
  box:SetPoint("TOPLEFT", 0, -22)
  box:SetPoint("TOPRIGHT", 0, -22)
  box:SetMaxLetters(d.max or 0)
  box.hint:SetText(d.hint and T[d.hint] or "")
  row.err = St.Text(row, St.FONT_SMALL, RED)
  row.err:SetPoint("TOPLEFT", 0, -(22 + Kit.CONTROL_H + 3))
  row.err:SetWidth(W)
  row.err:SetJustifyH("LEFT")
  local function Size(err)
    row.err:SetText(err or "")
    local h = LOOK.drop + (err and math.ceil(row.err:GetStringHeight()) + 4 or 0)
    if h == row.h then return end
    row.h = h
    row:SetSize(W, h)
    if page.Refresh and row.built then page:Refresh() end
  end
  box.onTyped = function(text)
    if row.filling or not box:HasFocus() then return end
    if d.live then
      if text ~= d.get() then
        d.set(text)
        page.undo = nil
        box.kept = text
        RuleChanged()
      end
      return
    end
    Size(d.check and text ~= d.get() and d.check(text) or nil)
  end
  box.onCommit = function(text)
    if not d.live and not (d.check and d.check(text)) and text ~= d.get() then
      d.set(text)
      page.undo = nil
    end
    Changed()
  end
  function row:Refresh()
    if self.box:HasFocus() then return end
    self.filling = true
    self.box:SetValue(self.d.get())
    self.filling = false
    Size(nil)
  end
  Size(nil)
  row.built = true
  return row
end

---------------------------------------------------------------- two buttons side by side
-- d.left, d.right: { label, click }.
function Rows.pair(page, d)
  local row = CreateFrame("Frame", nil, page)
  row.d, row.h = d, LOOK.button + 6
  row:SetSize(W, row.h)
  row.buttons = {}
  for i, side in ipairs({ d.left, d.right }) do
    local b = Live.WideButton(row)
    b:SetWidth((W - 8) / 2)
    b:SetPoint(i == 1 and "TOPLEFT" or "TOPRIGHT", 0, -3)
    b:SetLabel(T[side.label])
    b:SetScript("OnClick", function() side.click() end)
    row.buttons[i] = b
  end
  function row:Refresh() end
  return row
end

---------------------------------------------------------------- a heading that says more when pointed at
function Rows.tiphead(page, d)
  local row = Rows.heading(page, d)
  row:EnableMouse(true)
  St.Tooltip(row, T[d.label], { T[d.tip] })
  return row
end

---------------------------------------------------------------- the list of sections and groups
-- Every section with its groups, or (d.section() gives one) the groups of that section. A line: the grip,
-- the name, how many items the group shows now, the switch that shows or hides it. A click opens the page
-- of the group or section; a line dragged onto another one takes its place, a group dragged onto a section
-- goes into it (ns.MoveRow). The triangle of a section folds its groups in this list only.
Live.listFolded = {}

local function ListTip(line)
  GameTooltip:SetOwner(line, "ANCHOR_RIGHT")
  GameTooltip:SetText(line.name, 1, 0.82, 0)
  GameTooltip:AddLine(line.idle and line:IsMouseOver() and line.toggle:IsMouseOver() and line.idle or T.LIVE_G_DRAG,
                      0.85, 0.85, 0.85, true)
  GameTooltip:Show()
end

local function ListEnter(line)
  Live.Show("groups", line.sub)
  ListTip(line)
end
local function ListLeave()
  Live.Show(nil)
  GameTooltip:Hide()
end

-- The line under the pointer, other than the held one.
local function LineUnder(row)
  for _, line in ipairs(row.lines) do
    if line:IsShown() and line.key ~= row.drag and line:IsMouseOver() then return line end
  end
end

-- While a line is held, a gold line shows where it would go: above the line under the pointer when that
-- one is higher up, below it when it is lower down; a group over a section it would go into: under it.
local function ListMark(row)
  local onto = LineUnder(row)
  local ok, kind = false, nil
  if onto then ok, kind = ns.CanMoveRow(row.drag, onto.key, true) end
  if not ok then row.mark:Hide(); return end
  local edge = (kind == "into" or onto.index > row.dragAt) and "BOTTOM" or "TOP"
  row.mark:ClearAllPoints()
  row.mark:SetPoint("LEFT", onto, edge .. "LEFT", 0, 0)
  row.mark:SetPoint("RIGHT", onto, edge .. "RIGHT", 0, 0)
  row.mark:Show()
end

local function ListLine(row, i)
  local f = CreateFrame("Button", nil, row)
  f.index = i
  f:SetSize(W, LINE)
  f:SetPoint("TOPLEFT", 0, -(i - 1) * LINE)
  local hl = f:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(St.UI.hover[1], St.UI.hover[2], St.UI.hover[3], St.UI.hover[4])
  -- the grip: always there, gold under the pointer
  for col = 0, 1 do
    for line = -1, 1 do
      for _, layer in ipairs({ "ARTWORK", "HIGHLIGHT" }) do
        local dot = f:CreateTexture(nil, layer)
        local c = layer == "ARTWORK" and St.UI.dim or St.GOLD
        dot:SetColorTexture(c[1], c[2], c[3], 1)
        dot:SetSize(2, 2)
        dot:SetPoint("LEFT", 3 + col * 4, line * 4)
      end
    end
  end
  f.fold = CreateFrame("Button", nil, f)
  f.fold:SetSize(16, LINE)
  f.fold:SetPoint("LEFT", 14, 0)
  f.fold.arrow = f.fold:CreateTexture(nil, "ARTWORK")
  f.fold.arrow:SetTexture(St.ARROW)
  f.fold.arrow:SetSize(10, 10)
  f.fold.arrow:SetPoint("CENTER")
  f.fold.arrow:SetVertexColor(St.UI.accent[1], St.UI.accent[2], St.UI.accent[3])
  f.fold:SetScript("OnClick", function()
    Live.listFolded[f.section] = not Live.listFolded[f.section] or nil
    Live.Refresh()
  end)
  f.fold:SetScript("OnEnter", function() ListEnter(f) end)
  f.fold:SetScript("OnLeave", ListLeave)
  f.go = f:CreateTexture(nil, "ARTWORK")
  f.go:SetTexture(St.ARROW)
  f.go:SetSize(8, 8)
  f.go:SetPoint("RIGHT", -1, 0)
  f.go:SetVertexColor(St.UI.dim[1], St.UI.dim[2], St.UI.dim[3])
  f.switch = Kit.Switch(f)
  f.switch:SetPoint("RIGHT", -14, 0)
  f.toggle = CreateFrame("Button", nil, f)
  f.toggle:SetPoint("TOPLEFT", f.switch, "TOPLEFT", -4, 4)
  f.toggle:SetPoint("BOTTOMRIGHT", f.switch, "BOTTOMRIGHT", 4, -4)
  f.toggle:SetScript("OnClick", function()
    if f.idle then return end
    if f.group then ns.SetGroupOn(f.group, not G.IsOn(f.group)) else ns.SetSectionOn(f.section, not ns.SectionOn(f.section)) end
    row.page.undo = nil
    Changed()
  end)
  f.toggle:SetScript("OnEnter", function() ListEnter(f) end)
  f.toggle:SetScript("OnLeave", ListLeave)
  f.badge = St.Text(f, St.FONT_SMALL, St.UI.dim)
  f.badge:SetPoint("RIGHT", f.switch, "LEFT", -8, 0)
  f.text = St.Text(f, St.FONT, St.UI.text)
  f.text:SetJustifyH("LEFT")
  f.text:SetWordWrap(false)
  f:RegisterForClicks("LeftButtonUp")
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnClick", function(self) Live.Pick("groups", self.sub) end)
  f:SetScript("OnEnter", ListEnter)
  f:SetScript("OnLeave", ListLeave)
  f:SetScript("OnDragStart", function(self)
    row.drag, row.dragAt = self.key, self.index
    self:SetAlpha(0.4)
    row:SetScript("OnUpdate", ListMark)
  end)
  f:SetScript("OnDragStop", function(self)
    row:SetScript("OnUpdate", nil)
    row.mark:Hide()
    self:SetAlpha(1)
    local key, onto = row.drag, LineUnder(row)
    row.drag = nil
    if key and onto and ns.MoveRow(key, onto.key, true) then
      row.page.undo = nil
      Changed()
    end
  end)
  return f
end

function Rows.glist(page, d)
  local row = CreateFrame("Frame", nil, page)
  row.d, row.page, row.h = d, page, 1
  row:SetSize(W, 1)
  Pool(row, ListLine)
  row.mark = row:CreateTexture(nil, "OVERLAY")
  row.mark:SetColorTexture(St.GOLD[1], St.GOLD[2], St.GOLD[3], 1)
  row.mark:SetHeight(2)
  row.mark:Hide()
  function row:Refresh()
    local only = self.d.section and self.d.section() or nil
    local count = Live.GroupCounts()
    local misc = G.SectionOf(G.MISC)
    local n = 0
    local function Add(section, group)
      n = n + 1
      local f = self:Line(n)
      f.section, f.group = section, group
      f.key = group and ("g:" .. group) or ("s:" .. section)
      f.sub = group and { group = group } or { section = section }
      f.name = group and G.GroupName(group) or G.SectionName(section)
      local on
      if group then on = G.IsOn(group) else on = ns.SectionOn(section) end
      f.idle = ((group == G.MISC) or (not group and section == misc)) and T.F("OPT_MISC_ALWAYS", G.GroupName(G.MISC)) or nil
      f.fold:SetShown(not group)
      f.fold.arrow:SetRotation(Live.listFolded[section] and 0 or -math.pi / 2)
      f.text:ClearAllPoints()
      f.text:SetPoint("LEFT", (group and not only) and 30 or (group and 14 or 32), 0)
      f.text:SetPoint("RIGHT", f.badge, "LEFT", -6, 0)
      f.text:SetText(f.name)
      Color(f.text, (not on and St.UI.dim) or (group and St.UI.text or St.UI.accent))
      f.badge:SetText(group and ((not on and T.LIVE_G_HIDDEN) or (count[group] and tostring(count[group])) or T.LIVE_G_EMPTY) or "")
      f.switch:Set(on)
      f.switch:SetAlpha(f.idle and LOOK.idle or 1)
      f:SetAlpha(1)
    end
    for _, section in ipairs(only and { only } or ns.SectionOrder()) do
      if not only then Add(section) end
      if only or not Live.listFolded[section] then
        for _, group in ipairs(ns.SectionGroups(section)) do Add(section, group) end
      end
    end
    self:Use(n)
    self.h = math.max(1, n * LINE)
    self:SetHeight(self.h)
  end
  return row
end

---------------------------------------------------------------- what the group holds, and what it does not
-- «Сейчас в группе: N», and when the bag has items the group's rules name but another place shows: «В
-- других группах: N» with a link that opens their list (the item, where it is, why).
function Rows.counter(page, d)
  local row = CreateFrame("Frame", nil, page)
  row.d, row.h = d, 20
  row:SetSize(W, row.h)
  row.now = St.Text(row, St.FONT, St.UI.text)
  row.now:SetPoint("TOPLEFT", 0, -3)
  row.other = St.Text(row, St.FONT_SMALL, St.UI.text)
  row.other:SetPoint("TOPLEFT", 0, -23)
  local link = CreateFrame("Button", nil, row)
  row.link = link
  link:SetPoint("LEFT", row.other, "RIGHT", 6, 0)
  link.text = St.Text(link, St.FONT_SMALL, St.GOLD)
  link.text:SetPoint("LEFT")
  link.line = link:CreateTexture(nil, "ARTWORK")
  link.line:SetColorTexture(St.GOLD[1], St.GOLD[2], St.GOLD[3], 1)
  link.line:SetHeight(1)
  link.line:SetPoint("BOTTOMLEFT", 0, 1)
  link.line:SetPoint("BOTTOMRIGHT", 0, 1)
  link:SetScript("OnClick", function()
    Live.othersOpen = not Live.othersOpen or nil
    Live.Refresh()
  end)
  Pool(row, function(self)
    local f = CreateFrame("Frame", nil, self)
    f:SetSize(W, 32)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(16, 16)
    f.icon:SetPoint("TOPLEFT", 2, -2)
    f.text = St.Text(f, "GameFontHighlightSmall", St.UI.text)
    f.text:SetPoint("TOPLEFT", 24, -2)
    f.text:SetPoint("RIGHT", 0, 0)
    f.text:SetJustifyH("LEFT")
    f.text:SetWordWrap(false)
    f.where = St.Text(f, St.FONT_SMALL, St.UI.dim)
    f.where:SetPoint("TOPLEFT", 24, -16)
    f.where:SetPoint("RIGHT", 0, 0)
    f.where:SetJustifyH("LEFT")
    f.where:SetWordWrap(false)
    return f
  end)
  function row:Refresh()
    local group = self.d.group()
    self.now:SetText(T.F("LIVE_G_NOW", Live.GroupCounts()[group] or 0))
    local others = Live.OtherMatches(group)
    local h = 22
    self.other:SetShown(#others > 0)
    self.link:SetShown(#others > 0)
    local n = 0
    if #others > 0 then
      self.other:SetText(T.F("LIVE_G_OTHER", #others))
      self.link.text:SetText(Live.othersOpen and T.LIVE_G_LESS or T.LIVE_G_MORE)
      self.link:SetSize(self.link.text:GetStringWidth(), 14)
      h = h + 20
      if Live.othersOpen then
        for _, it in ipairs(others) do
          n = n + 1
          local f = self:Line(n)
          f:ClearAllPoints()
          f:SetPoint("TOPLEFT", 0, -h)
          f.icon:SetTexture(it.icon)
          f.text:SetText(it.text)
          f.where:SetText("«" .. it.where .. "» (" .. it.why .. ")")
          h = h + 32
        end
      end
    end
    self:Use(n)
    self.h = h + 2
    self:SetHeight(self.h)
  end
  return row
end

---------------------------------------------------------------- the rules of a group
-- The conditions and item types the group takes (ns.RuleRows): the rule, where it usually is when it came
-- from another group, «В другую группу» and the cross that takes it back.
function Rows.rules(page, d)
  local row = CreateFrame("Frame", nil, page)
  row.d, row.h = d, 1
  row:SetSize(W, 1)
  Pool(row, function(self)
    local f = CreateFrame("Frame", nil, self)
    f:SetWidth(W)
    f.text = St.Text(f, "GameFontHighlightSmall", St.UI.text)
    f.text:SetPoint("TOPLEFT", 0, -6)
    f.text:SetWidth(W - MOVE_W - 30)
    f.text:SetJustifyH("LEFT")
    f.note = St.Text(f, St.FONT_SMALL, St.UI.dim)
    f.note:SetPoint("TOPLEFT", f.text, "BOTTOMLEFT", 0, -2)
    f.note:SetWidth(W - MOVE_W - 30)
    f.note:SetJustifyH("LEFT")
    f.move = Kit.Drop(f)
    f.move:SetSize(MOVE_W, 20)
    f.move:SetPoint("TOPRIGHT", -22, -3)
    f.move.text:SetText(T.OPT_RULE_MOVE)
    f.move:SetScript("OnClick", function(button)
      if Kit.MenuOwner() == button then return Kit.CloseMenu() end
      local group = self.d.group()
      Kit.OpenMenu(button, { search = true, max = 12, width = 220, right = true,
        rows = function() return ns.GroupRows(group) end,
        onPick = function(picked)
          ns.MoveRule(f.key, group, picked.key)
          page.undo = nil
          RuleChanged()
        end })
    end)
    f.back = BackButton(f, function()
      ns.MoveRule(f.key, self.d.group(), nil)
      page.undo = nil
      RuleChanged()
    end)
    f.back:SetPoint("TOPRIGHT", -1, -5)
    return f
  end)
  function row:Refresh()
    local y, n = 0, 0
    for _, rule in ipairs(ns.RuleRows(self.d.group())) do
      n = n + 1
      local f = self:Line(n)
      f.key = rule.key
      f.text:SetText(rule.text)
      f.note:SetText(rule.note or "")
      f.back:SetShown(rule.back)
      local h = math.max(RULE, math.ceil(f.text:GetStringHeight()) + (rule.note and math.ceil(f.note:GetStringHeight()) + 2 or 0) + 12)
      f:SetHeight(h)
      f:ClearAllPoints()
      f:SetPoint("TOPLEFT", 0, -y)
      y = y + h
    end
    self:Use(n)
    self.h = math.max(1, y)
    self:SetHeight(self.h)
  end
  return row
end

---------------------------------------------------------------- a rule brought from another group
-- A name over a list button; the list: the conditions and the item types of other groups, each with the
-- group it is in now (d.items()), with a search box. d.pick(key).
function Rows.pick(page, d)
  local row = CreateFrame("Frame", nil, page)
  row.d, row.h = d, LOOK.drop
  row:SetSize(W, row.h)
  row.label = St.Text(row, St.FONT, St.UI.text)
  row.label:SetPoint("TOPLEFT", 0, -4)
  row.label:SetText(T[d.label])
  local b = Kit.Drop(row)
  row.drop = b
  b:SetPoint("BOTTOMLEFT", 0, 4)
  b:SetPoint("BOTTOMRIGHT", 0, 4)
  b.text:SetText(T[d.button])
  b:SetScript("OnClick", function(self)
    if Kit.MenuOwner() == self then return Kit.CloseMenu() end
    Kit.OpenMenu(self, { search = true, max = 12,
      rows = d.items,
      onPick = function(picked)
        d.pick(picked.key)
        page.undo = nil
        RuleChanged()
      end })
  end)
  function row:Refresh() end
  return row
end

---------------------------------------------------------------- the single items of a group
-- The items the player put into the group by hand (ns.MovedItems), each with the cross that takes it back.
function Rows.items(page, d)
  local row = CreateFrame("Frame", nil, page)
  row.d, row.h = d, 1
  row:SetSize(W, 1)
  Pool(row, function(self, i)
    local f = CreateFrame("Frame", nil, self)
    f:SetSize(W, RULE)
    f:SetPoint("TOPLEFT", 0, -(i - 1) * RULE)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(16, 16)
    f.icon:SetPoint("LEFT", 2, 0)
    f.text = St.Text(f, "GameFontHighlightSmall", St.UI.text)
    f.text:SetPoint("LEFT", 24, 0)
    f.text:SetPoint("RIGHT", -24, 0)
    f.text:SetJustifyH("LEFT")
    f.text:SetWordWrap(false)
    f.back = BackButton(f, function()
      ns.SetItemGroup(f.key, nil)
      page.undo = nil
      RuleChanged()
    end)
    f.back:SetPoint("RIGHT", -1, 0)
    return f
  end)
  function row:Refresh()
    local n = 0
    for _, it in ipairs(ns.MovedItems(self.d.group())) do
      n = n + 1
      local f = self:Line(n)
      f.key = it.key
      f.icon:SetTexture(it.icon)
      f.text:SetText(it.text)
    end
    self:Use(n)
    self.h = math.max(1, n * RULE)
    self:SetHeight(self.h)
  end
  return row
end
