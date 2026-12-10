-- LivePanel: the panel of the settings mode (Settings\Live.lua), beside the bag. It draws the list of the
-- parts and the rows of the chosen part from Settings\LiveParts.lua. Sizes of everything are in LOOK.
local _, ns = ...
local St, T, Kit = ns.Style, ns.L, ns.SettingsKit
local Live = ns.Live

local LOOK = {
  pad = 12,            -- from the panel's edge to what it holds; the rows are PANEL_W - 2 * pad wide
  indent = 16,         -- a row that depends on the row above it
  head = 94,           -- the title, the switch «Сумка | Банк», the path
  foot = 48,           -- the two buttons
  listRow = 25, switch = 28, switchTall = 42, slider = 48, drop = 50, color = 28, button = 30, heading = 26, corner = 50,
  buttonH = 24, number = { 44, 20 },
  sample = 20,         -- the picture beside a switch
  idle = 0.4,          -- how faint a row that cannot be used is
}
local W = Live.PANEL_W - 2 * LOOK.pad
Live.LOOK, Live.ROW_W = LOOK, W

local function Color(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end

---------------------------------------------------------------- a row's tooltip and its right click
-- The tooltip: the row's name, why it is idle or what it does, and how to get the standard value back.
-- A row whose name says it all has none.
local function RowTip(row)
  local d = row.d
  local why = d.off and d.off() or nil
  local body = why or (d.tip and T[d.tip]) or nil
  local back = d.get and not d.plain and not why and not row:IsDefault() and T.F("LIVE_RMB_LINE", row:DefaultText()) or nil
  if not (body or back) then return end
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  GameTooltip:SetText(T[d.label], 1, 0.82, 0)
  if body then GameTooltip:AddLine(body, 0.85, 0.85, 0.85, true) end
  if back then GameTooltip:AddLine(back, 0.6, 0.6, 0.6, true) end
  GameTooltip:Show()
end

local function RowEnter(row)
  if row.d.show then Live.Show(row.part.id, row.d.show) end
  RowTip(row)
end
local function RowLeave(row)
  if row.d.show then Live.Show(nil) end
  GameTooltip:Hide()
end

-- Right click on a setting: one line that puts its standard value back.
local function RowMenu(row)
  local d = row.d
  if not d.get or d.plain or (d.off and d.off()) then return end
  local same = row:IsDefault()
  Kit.OpenMenu(row, {
    rows = function()
      return { { key = "default", header = same, text = T.F(same and "LIVE_RMB_ALREADY" or "LIVE_RMB_DEFAULT", row:DefaultText()) } }
    end,
    onPick = function() row:Set(row:Default()) end,
  })
end

-- A control inside a row passes the row's hover and right click on.
local function Bind(row, ctl)
  ctl:SetScript("OnEnter", function() RowEnter(row) end)
  ctl:SetScript("OnLeave", function() RowLeave(row) end)
  ctl:HookScript("OnMouseUp", function(_, mouse) if mouse == "RightButton" then RowMenu(row) end end)
end

---------------------------------------------------------------- rows
local Rows = {}

-- What every row of a setting has: a name at the left, the hover, the right click.
local function SettingRow(page, d, height)
  local row = CreateFrame("Button", nil, page)
  row.d, row.part = d, page.part
  row:SetSize(W, height)
  row.h = height
  local x = d.indent and LOOK.indent or 0
  local hl = row:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(St.UI.hover[1], St.UI.hover[2], St.UI.hover[3], St.UI.hover[4])
  row.label = St.Text(row, St.FONT, St.UI.text)
  row.label:SetJustifyH("LEFT")
  row.label:SetPoint("TOPLEFT", x, -(math.min(height, LOOK.switch) - 12) / 2)
  row.label:SetText(T[d.label])
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:SetScript("OnEnter", RowEnter)
  row:SetScript("OnLeave", RowLeave)
  function row:Off() return self.d.off and self.d.off() and true or false end
  -- the standard value as d.default holds it (a colour's is a table); a function when another setting decides it
  local function Base(r)
    if type(r.d.default) == "function" then return r.d.default() end
    return r.d.default
  end
  function row:Default() return Base(self) end
  function row:IsDefault() return self.d.get() == Base(self) end
  function row:DefaultText() return self.d.text and self.d.text(Base(self)) or tostring(Base(self)) end
  function row:Set(...)
    self.d.set(...)
    page.undo = nil
    Live.status = nil
    Live.Refresh()
  end
  return row
end

function Rows.switch(page, d)
  local labelW = W - 34 - 12 - (d.indent and LOOK.indent or 0) - (d.sample and LOOK.sample + 8 or 0)
  local probe = St.Text(page, St.FONT, St.UI.text)
  probe:SetText(T[d.label])
  local tall = probe:GetStringWidth() > labelW
  probe:Hide()
  local row = SettingRow(page, d, tall and LOOK.switchTall or LOOK.switch)
  row.label:SetWidth(labelW)
  row.label:SetWordWrap(tall)
  row.switch = Kit.Switch(row)
  row.switch:SetPoint("RIGHT", 0, 0)
  if d.sample then   -- a small picture of what the switch changes, as it is now
    row.sample = CreateFrame("Frame", nil, row)
    row.sample:SetSize(LOOK.sample, LOOK.sample)
    row.sample:SetPoint("RIGHT", row.switch, "LEFT", -8, 0)
    d.sample(row.sample)
  end
  row:SetScript("OnClick", function(self, mouse)
    if mouse == "RightButton" then return RowMenu(self) end
    if not self:Off() then self:Set(not self.d.get()) end
  end)
  function row:Refresh()
    self.switch:Set(self.d.get() and true or false)
    if self.sample then self.sample:Set(self.d.get() and true or false) end
    self:SetAlpha(self:Off() and LOOK.idle or 1)
  end
  return row
end

function Rows.slider(page, d)
  local row = SettingRow(page, d, LOOK.slider)
  row.label:ClearAllPoints()
  row.label:SetPoint("TOPLEFT", d.indent and LOOK.indent or 0, -4)
  local box = Kit.Input(row)
  row.number = box
  box:SetSize(LOOK.number[1], LOOK.number[2])
  box:SetJustifyH("CENTER")
  box:SetTextInsets(2, 2, 0, 0)
  box:SetPoint("TOPRIGHT", 0, 0)
  local s = Kit.Slider(row)
  row.slider = s
  s.value:Hide()
  s:SetPoint("BOTTOMLEFT", d.indent and LOOK.indent or 0, 2)
  s:SetPoint("BOTTOMRIGHT", 0, 2)
  s:Setup(d.min, d.max, d.step, function(v) row:Set(v) end)
  -- a typed number is brought to the nearest step within the limits; anything else puts the old one back
  box.onCommit = function(text)
    local n = tonumber((text:gsub(",", ".")))
    if n then
      n = math.max(d.min, math.min(d.max, n))
      n = tonumber(string.format("%.4f", d.min + math.floor((n - d.min) / d.step + 0.5) * d.step))
      if n ~= d.get() then return row:Set(n) end
    end
    row:Refresh()
  end
  row:SetScript("OnClick", function(self, mouse) if mouse == "RightButton" then RowMenu(self) end end)
  Bind(row, s)
  function row:Refresh()
    local v = self.d.get()
    self.slider:Set(v)
    if not self.number:HasFocus() then self.number:SetValue(self.d.text(v)) end
    self.slider.off = self:Off()
    self:SetAlpha(self:Off() and LOOK.idle or 1)
  end
  return row
end

function Rows.drop(page, d)
  local row = SettingRow(page, d, LOOK.drop)
  row.label:ClearAllPoints()
  row.label:SetPoint("TOPLEFT", d.indent and LOOK.indent or 0, -4)
  local b = Kit.Drop(row)
  row.drop = b
  b:SetPoint("BOTTOMLEFT", d.indent and LOOK.indent or 0, 4)
  b:SetPoint("BOTTOMRIGHT", 0, 4)
  b:RegisterForClicks("LeftButtonUp")
  b:SetScript("OnClick", function(self)
    if row:Off() then return end
    if Kit.MenuOwner() == self then return Kit.CloseMenu() end
    Kit.OpenMenu(self, {
      rows = function()
        local list, now = {}, d.get()
        for _, c in ipairs(d.choices()) do list[#list + 1] = { key = c.key, text = c.text, picked = c.key == now } end
        return list
      end,
      onPick = function(picked) row:Set(picked.key) end,
    })
  end)
  row:SetScript("OnClick", function(self, mouse) if mouse == "RightButton" then RowMenu(self) end end)
  Bind(row, b)
  function row:Refresh()
    self.drop.text:SetText(self.d.text(self.d.get()))
    self:SetAlpha(self:Off() and LOOK.idle or 1)
  end
  return row
end

-- A list to tick several things in: the button says what is ticked, the list stays open while ticking.
function Rows.checks(page, d)
  local row = SettingRow(page, d, LOOK.drop)
  row.label:ClearAllPoints()
  row.label:SetPoint("TOPLEFT", 0, -4)
  local b = Kit.Drop(row)
  row.drop = b
  b:SetPoint("BOTTOMLEFT", 0, 4)
  b:SetPoint("BOTTOMRIGHT", 0, 4)
  b:RegisterForClicks("LeftButtonUp")
  b:SetScript("OnClick", function(self)
    if Kit.MenuOwner() == self then return Kit.CloseMenu() end
    Kit.OpenMenu(self, {
      search = true, max = 10,
      rows = function()
        local list = {}
        for _, it in ipairs(d.items()) do
          if it.isHeader then
            list[#list + 1] = { header = true, text = it.label }
          else
            list[#list + 1] = { key = it.key, text = it.label, icon = it.icon, ticked = d.has(it.key) and true or false }
          end
        end
        return list
      end,
      onPick = function(picked)
        d.toggle(picked.key, not picked.ticked)
        page.undo = nil
        Live.status = nil
        Live.Refresh()
        return true
      end,
    })
  end)
  Bind(row, b)
  function row:Refresh() self.drop.text:SetText(self.d.text()) end
  return row
end

function Rows.color(page, d)
  local row = SettingRow(page, d, LOOK.color)
  local sw = Kit.Swatch(row)
  row.swatch = sw
  sw:SetPoint("RIGHT", 0, 0)
  function row:IsDefault()
    local r, g, b = self.d.get()
    local c = self.d.default
    return math.abs(r - c[1]) < 0.002 and math.abs(g - c[2]) < 0.002 and math.abs(b - c[3]) < 0.002
  end
  function row:Default() return self.d.default[1], self.d.default[2], self.d.default[3] end
  local function Pick(self, mouse)
    if mouse == "RightButton" then return RowMenu(row) end
    if row:Off() then return end
    local r, g, b = d.get()
    Kit.PickColor(r, g, b, function(nr, ng, nb) row:Set(nr, ng, nb) end)
  end
  sw:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  sw:SetScript("OnClick", Pick)
  row:SetScript("OnClick", Pick)
  sw:SetScript("OnEnter", function() RowEnter(row) end)
  sw:SetScript("OnLeave", function() RowLeave(row) end)
  function row:Refresh()
    self.swatch:Set(self.d.get())
    self:SetAlpha(self:Off() and LOOK.idle or 1)
  end
  return row
end

-- A corner: four squares in a small box at the right; the hover on a square names its corner.
function Rows.corner(page, d)
  local row = SettingRow(page, d, LOOK.corner)
  row.label:ClearAllPoints()
  row.label:SetPoint("LEFT", d.indent and LOOK.indent or 0, 0)
  row.box = Kit.Corners(row, function(c) if not row:Off() then row:Set(c) end end)
  row.box:SetPoint("RIGHT", 0, 0)
  for c, sq in pairs(row.box.squares) do
    sq:SetScript("OnEnter", function()
      GameTooltip:SetOwner(sq, "ANCHOR_RIGHT")
      GameTooltip:SetText(d.text(c), 1, 0.82, 0)
      local why = d.off and d.off() or nil
      if why then GameTooltip:AddLine(why, 0.85, 0.85, 0.85, true) end
      GameTooltip:Show()
    end)
    sq:SetScript("OnLeave", function() GameTooltip:Hide() end)
    sq:HookScript("OnMouseUp", function(_, mouse) if mouse == "RightButton" then RowMenu(row) end end)
  end
  row:SetScript("OnClick", function(self, mouse) if mouse == "RightButton" then RowMenu(self) end end)
  function row:Refresh()
    self.box:Set(self.d.get())
    self:SetAlpha(self:Off() and LOOK.idle or 1)
  end
  return row
end

local function WideButton(parent)
  local b = Kit.Button(parent)
  b:SetHeight(LOOK.buttonH)
  function b:SetLabel(text) self.text:SetText(text) end
  function b:SetOff(off)
    self.off = off
    self:EnableMouse(not off)
    self:SetAlpha(off and LOOK.idle or 1)
  end
  return b
end

function Rows.button(page, d)
  local row = CreateFrame("Frame", nil, page)
  row.d, row.h = d, LOOK.button
  row:SetSize(W, row.h)
  local b = WideButton(row)
  row.button = b
  b:SetPoint("TOPLEFT", 0, -3)
  b:SetPoint("TOPRIGHT", 0, -3)
  b:SetLabel(d.label and T[d.label] or "")
  b:SetScript("OnClick", function()
    d.click()
    page.undo = nil
    Live.Refresh()
  end)
  -- an idle button takes no mouse: the row under it says why
  row:EnableMouse(true)
  row:SetScript("OnEnter", function(self)
    local why = self.d.off and self.d.off()
    if type(why) ~= "string" then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.button.text:GetText(), 1, 0.82, 0)
    GameTooltip:AddLine(why, 0.85, 0.85, 0.85, true)
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  function row:Refresh()
    if self.d.text then self.button:SetLabel(self.d.text()) end
    self.button:SetOff(self.d.off and self.d.off() and true or false)
  end
  return row
end

-- «Сбросить ...» of a part. It asks nothing: until the part is left or changed, the same button undoes it.
function Rows.reset(page, d)
  local reset = page.part.reset
  local row = CreateFrame("Frame", nil, page)
  row.d, row.h = d, LOOK.button
  row:SetSize(W, row.h)
  local b = WideButton(row)
  row.button = b
  b:SetPoint("TOPLEFT", 0, -3)
  b:SetPoint("TOPRIGHT", 0, -3)
  b:SetScript("OnClick", function()
    if page.undo then
      local was = page.undo
      reset.restore(was)
      page.undo = nil
    else
      local was = reset.state()
      reset.defaults()
      page.undo = was
    end
    Live.status = nil
    Live.Refresh()
  end)
  function row:Refresh() self.button:SetLabel(page.undo and T.LIVE_UNDO_RESET or T[reset.label]) end
  return row
end

function Rows.heading(page, d)
  local row = CreateFrame("Frame", nil, page)
  row.d, row.h = d, LOOK.heading
  row:SetSize(W, row.h)
  row.label = St.Text(row, St.FONT_SMALL, St.UI.accent)
  row.label:SetPoint("BOTTOMLEFT", 0, 7)
  row.label:SetText(T[d.label])
  local line = row:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(St.UI.edge[1], St.UI.edge[2], St.UI.edge[3], 1)
  line:SetHeight(1)
  line:SetPoint("BOTTOMLEFT", 0, 2)
  line:SetPoint("BOTTOMRIGHT", 0, 2)
  function row:Refresh() end
  return row
end

function Rows.note(page, d)
  local row = CreateFrame("Frame", nil, page)
  row.d = d
  row.label = St.Text(row, St.FONT_SMALL, d.bright and St.UI.text or St.UI.dim)
  row.label:SetJustifyH("LEFT")
  row.label:SetWidth(W)
  row.label:SetPoint("TOPLEFT", 0, -5)
  row.label:SetText(d.label and T[d.label] or "")
  row.h = math.ceil(row.label:GetStringHeight()) + 10
  row:SetSize(W, row.h)
  function row:Refresh()
    if not self.d.text then return end
    self.label:SetText(self.d.text())
    self.h = math.ceil(self.label:GetStringHeight()) + 10
    self:SetHeight(self.h)
  end
  return row
end

-- A fold: a heading that opens and closes the rows under it (the rows with fold = its id). It starts closed
-- whenever the interface is loaded.
Live.folds = Live.folds or {}
function Rows.fold(page, d)
  local row = CreateFrame("Button", nil, page)
  row.d, row.h = d, LOOK.heading
  row:SetSize(W, row.h)
  local hl = row:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(St.UI.hover[1], St.UI.hover[2], St.UI.hover[3], St.UI.hover[4])
  row.arrow = row:CreateTexture(nil, "ARTWORK")
  row.arrow:SetSize(12, 12)
  row.arrow:SetPoint("BOTTOMLEFT", 0, 6)
  row.arrow:SetTexture(St.ARROW)
  row.label = St.Text(row, St.FONT_SMALL, St.UI.accent)
  row.label:SetPoint("LEFT", row.arrow, "RIGHT", 4, 0)
  row.label:SetText(T[d.label])
  local line = row:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(St.UI.edge[1], St.UI.edge[2], St.UI.edge[3], 1)
  line:SetHeight(1)
  line:SetPoint("BOTTOMLEFT", 0, 2)
  line:SetPoint("BOTTOMRIGHT", 0, 2)
  row:SetScript("OnClick", function()
    Live.folds[d.id] = not Live.folds[d.id]
    Live.Refresh()
  end)
  function row:Refresh()
    self.arrow:SetRotation(Live.folds[self.d.id] and -math.pi / 2 or 0)   -- the arrow points down when open
  end
  return row
end

-- A row of the list of the parts: its name, and at the right what is off or absent now.
function Rows.part(page, d)
  local part = d.part
  local row = CreateFrame("Button", nil, page)
  row.d, row.h = d, LOOK.listRow
  row:SetSize(W, row.h)
  local hl = row:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(St.UI.hover[1], St.UI.hover[2], St.UI.hover[3], St.UI.hover[4])
  local line = row:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(St.UI.edge[1], St.UI.edge[2], St.UI.edge[3], 0.45)
  line:SetHeight(1)
  line:SetPoint("BOTTOMLEFT")
  line:SetPoint("BOTTOMRIGHT")
  row.label = St.Text(row, St.FONT, St.UI.text)
  row.label:SetPoint("LEFT", 6, 0)
  row.label:SetText(T[part.name])
  row.badge = St.Text(row, St.FONT_SMALL, St.UI.dim)
  row.badge:SetPoint("RIGHT", -6, 0)
  row:SetScript("OnEnter", function() Live.Show(part.id) end)
  row:SetScript("OnLeave", function() Live.Show(nil) end)
  row:SetScript("OnClick", function() Live.Pick(part.id) end)
  function row:Refresh()
    self.badge:SetText(part.badge and part.badge() or "")
  end
  return row
end

-- The kinds of rows of «Группы» are in Settings\LiveGroupRows.lua.
Live.Rows, Live.SettingRow, Live.WideButton, Live.Bind = Rows, SettingRow, WideButton, Bind

---------------------------------------------------------------- pages
-- A page: the rows of one part, built once. Its rows are placed anew at every refresh (a row may hide).
-- A row with fixed = true stands above the rows that scroll.
local function BuildPage(panel, part, rows)
  local page = CreateFrame("Frame", nil, panel.body)
  page.part, page.rows = part, {}
  page:SetPoint("TOPLEFT")
  page:SetWidth(W)
  for _, d in ipairs(rows) do
    local row = Rows[d.kind](page, d)
    if d.fixed then row:SetParent(panel.top) end
    page.rows[#page.rows + 1] = row
  end
  function page:Refresh()
    local y, top = 0, 0
    for _, row in ipairs(self.rows) do
      local on = (not row.d.shown or row.d.shown()) and (not row.d.fold or Live.folds[row.d.fold])
      row:SetShown(on)
      if on then
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -(row.d.fixed and top or y))
        row:Refresh()
        if row.d.fixed then top = top + row.h else y = y + row.h end
      end
    end
    self.fixed = top
    self:SetHeight(math.max(1, y))
  end
  page:Hide()
  return page
end

local function RootRows()
  local rows = { { kind = "note", label = "LIVE_HINT", bright = true } }
  for _, list in ipairs(Live.LISTS) do
    rows[#rows + 1] = { kind = "heading", label = list.label }
    for _, part in ipairs(Live.PARTS) do
      if part.list == list.id then rows[#rows + 1] = { kind = "part", part = part } end
    end
  end
  return rows
end

---------------------------------------------------------------- the panel
function Live.BuildPanel()
  local p = CreateFrame("Frame", ns.PREFIX .. "Live", UIParent)
  p:SetSize(Live.PANEL_W, 600)
  p:SetFrameStrata("HIGH")
  p:SetToplevel(true)
  p:EnableMouse(true)
  p:SetMovable(true)
  p:SetClampedToScreen(true)
  St.Panel(p)
  p:Hide()
  local pad = LOOK.pad

  -- the header: the panel is dragged by it, and stays where it was put until the mode is left
  local head = CreateFrame("Frame", nil, p)
  p.head = head
  head:SetPoint("TOPLEFT")
  head:SetPoint("TOPRIGHT")
  head:SetHeight(34)
  head:EnableMouse(true)
  head:RegisterForDrag("LeftButton")
  head:SetScript("OnDragStart", function() p:StartMoving() end)
  head:SetScript("OnDragStop", function() p:StopMovingOrSizing(); Live.docked = "hand" end)
  p.title = St.Text(head, St.FONT, St.GOLD)
  p.title:SetPoint("TOPLEFT", pad, -12)
  p.title:SetText(T.LIVE_TITLE)
  p.close = St.CloseButton(head)
  p.close:SetPoint("TOPRIGHT", -5, -5)
  p.close:SetScript("OnClick", function() Live.Leave() end)
  St.Tooltip(p.close, T.LIVE_CLOSE_TIP)

  -- «Сумка | Банк»: the bank's half comes with the bank's settings
  local tabs = CreateFrame("Frame", nil, p)
  p.tabs = tabs
  tabs:SetPoint("TOPLEFT", pad, -36)
  tabs:SetSize(W, 22)
  local function Tab(text, on)
    local t = CreateFrame("Frame", nil, tabs)
    t:SetSize(W / 2, 22)
    Kit.Fill(t, on and St.UI.on or St.UI.field)
    Kit.Edge(t)
    t.text = St.Text(t, St.FONT_SMALL, on and St.UI.accent or St.UI.dim)
    t.text:SetPoint("CENTER")
    t.text:SetText(text)
    return t
  end
  tabs.bag = Tab(T.LIVE_TAB_BAG, true)
  tabs.bag:SetPoint("LEFT")
  tabs.bank = Tab(T.LIVE_TAB_BANK, false)
  tabs.bank:SetPoint("RIGHT")
  tabs.bank:SetAlpha(0.6)
  tabs.bank:EnableMouse(true)
  St.Tooltip(tabs.bank, T.LIVE_TAB_BANK, { T.LIVE_BANK_TIP })

  -- the path: «Все части / Окно»
  local all = CreateFrame("Button", nil, p)
  p.all = all
  all:SetPoint("TOPLEFT", pad, -66)
  all.text = St.Text(all, St.FONT_SMALL, St.UI.text)
  all.text:SetPoint("LEFT")
  all.text:SetText(T.LIVE_ALL)
  all:SetSize(all.text:GetStringWidth() + 2, 16)
  all:SetScript("OnClick", function() Live.Pick(nil) end)
  all:SetScript("OnEnter", function(self) if Live.part then Color(self.text, St.UI.accent) end end)
  all:SetScript("OnLeave", function(self) Color(self.text, Live.part and St.UI.text or St.UI.accent) end)
  p.crumb = St.Text(p, St.FONT_SMALL, St.UI.accent)
  p.crumb:SetPoint("LEFT", all, "RIGHT", 2, 0)
  p.crumb:SetPoint("RIGHT", p, "RIGHT", -pad, 0)
  p.crumb:SetJustifyH("LEFT")
  p.crumb:SetWordWrap(false)
  -- «/ Группы» in the path of a group or a section: the way back to their list
  local mid = CreateFrame("Button", nil, p)
  p.mid = mid
  mid:SetPoint("LEFT", all, "RIGHT", 2, 0)
  mid.text = St.Text(mid, St.FONT_SMALL, St.UI.text)
  mid.text:SetPoint("LEFT")
  mid:SetScript("OnClick", function() Live.Pick(Live.part) end)
  mid:SetScript("OnEnter", function(self) Color(self.text, St.UI.accent) end)
  mid:SetScript("OnLeave", function(self) Color(self.text, St.UI.text) end)
  mid:Hide()
  local function Rule(y, fromTop)
    local t = p:CreateTexture(nil, "ARTWORK")
    t:SetColorTexture(St.UI.edge[1], St.UI.edge[2], St.UI.edge[3], 1)
    t:SetHeight(1)
    t:SetPoint(fromTop and "TOPLEFT" or "BOTTOMLEFT", 4, y)
    t:SetPoint(fromTop and "TOPRIGHT" or "BOTTOMRIGHT", -4, y)
  end
  Rule(-(LOOK.head - 8), true)
  Rule(LOOK.foot, false)

  -- the middle scrolls when a part has more rows than fit
  local scroll = CreateFrame("ScrollFrame", nil, p)
  p.scroll = scroll
  scroll:SetPoint("TOPLEFT", pad, -LOOK.head)
  scroll:SetPoint("BOTTOMRIGHT", -pad, LOOK.foot + 26)
  local body = CreateFrame("Frame", nil, scroll)
  p.body = body
  body:SetSize(W, 1)
  scroll:SetScrollChild(body)
  -- the rows of a page that do not scroll
  p.top = CreateFrame("Frame", nil, p)
  p.top:SetPoint("TOPLEFT", pad, -LOOK.head)
  p.top:SetSize(W, 1)
  p.bar = Kit.ScrollBar(p)
  p.bar:SetPoint("TOPRIGHT", p, "TOPRIGHT", -3, -LOOK.head)
  local function ScrollTo(at)
    local max = math.max(0, body:GetHeight() - scroll:GetHeight())
    at = math.max(0, math.min(max, at))
    scroll:SetVerticalScroll(at)
    p.bar:Set(scroll:GetHeight(), scroll:GetHeight(), body:GetHeight(), at)
  end
  p.bar.onScroll = ScrollTo
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(self, delta) ScrollTo(self:GetVerticalScroll() - delta * 40) end)

  -- the foot: what the mode has to say, «Отменить изменения», «Готово»
  p.status = St.Text(p, St.FONT_SMALL, St.UI.text)
  p.status:SetPoint("BOTTOMLEFT", pad, LOOK.foot + 6)
  p.status:SetWidth(W)
  p.status:SetJustifyH("LEFT")
  p.revert = WideButton(p)
  p.revert:SetPoint("BOTTOMLEFT", pad, pad)
  p.revert:SetWidth((W - 8) / 2)
  p.revert:SetLabel(T.LIVE_REVERT)
  -- asked as the other questions of the mode (Settings\LiveOther.lua): over the screen, not inside the panel
  p.revert:SetScript("OnClick", function()
    Live.Ask({ title = T.LIVE_REVERT_TITLE, text = T.LIVE_REVERT_ASK, yes = T.LIVE_REVERT, no = T.LIVE_KEEP,
               onYes = function() Live.Revert() end })
  end)
  p.done = WideButton(p)
  p.done:SetPoint("BOTTOMRIGHT", -pad, pad)
  p.done:SetWidth((W - 8) / 2)
  p.done:SetLabel(T.LIVE_DONE)
  Kit.Edge(p.done, St.UI.accent)
  p.done:SetScript("OnClick", function() Live.Leave() end)

  -- Escape: the list, the question, then the mode; the bag stays open
  if p.SetPropagateKeyboardInput then
    p:EnableKeyboard(true)
    p:SetScript("OnKeyDown", function(self, key)
      local mine = key == "ESCAPE"
      self:SetPropagateKeyboardInput(not mine)
      if mine then Live.Escape() end
    end)
  end
  p:SetScript("OnUpdate", function() Live.StepAside() end)
  p:SetScript("OnHide", function(self)
    if Live.dialog then Live.dialog.veil:Hide() end
  end)

  -- A part with pages() has several: it says which one is open now (its key and its rows).
  local pages = {}
  function p:Page(id)
    local part = id and Live.Part(id) or nil
    local key, rows = id or "root", nil
    if part and part.pages then key, rows = part.pages() end
    if not pages[key] then
      pages[key] = BuildPage(self, part, rows or (part and part.rows) or RootRows())
    end
    return pages[key]
  end

  -- Show a part's page (nil: the list of the parts).
  function p:Open(id)
    if self.page then
      self.page.undo = nil
      self.page:Hide()
      for _, row in ipairs(self.page.rows) do if row.d.fixed then row:Hide() end end
    end
    self.page = self:Page(id)
    self.page:Show()
    scroll:SetVerticalScroll(0)
    self:Refresh()
  end

  function p:Refresh()
    local id = Live.part
    Color(self.all.text, id and St.UI.text or St.UI.accent)
    self.all:EnableMouse(id ~= nil)
    local part = id and Live.Part(id) or nil
    local leaf = part and part.leaf and part.leaf() or nil
    self.mid:SetShown(leaf ~= nil)
    if leaf then
      self.mid.text:SetText("/ " .. Live.PartName(id))
      self.mid:SetSize(self.mid.text:GetStringWidth() + 2, 16)
    end
    self.crumb:SetPoint("LEFT", leaf and self.mid or self.all, "RIGHT", 2, 0)
    self.crumb:SetText(id and ("/ " .. (leaf or Live.PartName(id))) or "")
    self.page:Refresh()
    -- headTop: where the rows start; the bank's switch and the fight's banner stand above them
    local head = self.headTop or LOOK.head
    self.top:SetHeight(math.max(1, self.page.fixed))
    self.top:SetPoint("TOPLEFT", pad, -head)
    scroll:SetPoint("TOPLEFT", pad, -(head + self.page.fixed))
    self.bar:SetPoint("TOPRIGHT", self, "TOPRIGHT", -3, -(head + self.page.fixed))
    body:SetHeight(self.page:GetHeight())
    ScrollTo(scroll:GetVerticalScroll())
    self.status:SetText(Live.status or "")
    self.revert:SetOff(not Live.Changed())
  end
  return p
end

function Live.Escape()
  if Kit.MenuOwner() then Kit.CloseMenu()
  elseif Live.dialog and Live.dialog.veil:IsShown() then Live.dialog.veil:Hide()
  else Live.Leave() end
end

---------------------------------------------------------------- for Settings\LiveBank.lua, LiveOther.lua
-- The bank's pages, «Профили» and «Общее» are built from the same rows.
Live.Rows, Live.LOOK, Live.ROW_W = Rows, LOOK, W
Live.SettingRow, Live.WideButton, Live.BuildPage = SettingRow, WideButton, BuildPage
