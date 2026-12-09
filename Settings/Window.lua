-- Window: the add-on's own settings window. It shows the pages that Settings\Pages.lua tells - tabs at the
-- top, a page's column (the sections and groups of «Groups») at the left, the rows of the page, quiet
-- buttons at the bottom - and gives the pages their services (ns.SettingsUI). The frame is the look's own
-- window (Style.Window), the controls are Settings\Widgets.lua. /shelf, the bag's round button and the
-- page in the game's Options open it.
local _, ns = ...
local St, T, Kit = ns.Style, ns.L, ns.SettingsKit

local WIDTH, HEIGHT = 820, 700
local PAD, TOP, TABS_H, FOOT_H = 22, 34, 30, 36
local NAV_W, NAV_ROW = 216, 20
local ROW_H, GAP = 32, 28
local ITEM_H = 22

local win               -- the frame, made at the first opening
local pages, current    -- ns.SettingsPages() and the page shown
local BuildPage

-- How high the view of the page and its column are: the window's own height less what stands above and
-- below them (counted, so nothing waits for the game to lay the frames out).
local function ViewHeight() return win:GetHeight() - (TOP + TABS_H + 12) - (FOOT_H + 6) end
local function NavHeight() return ViewHeight() - Kit.CONTROL_H - 8 end

---------------------------------------------------------------- frames of a page, used again at every build
local pools = {}
local function Acquire(kind, make)
  local p = pools[kind]
  if not p then
    p = { free = {}, used = {} }
    pools[kind] = p
  end
  local f = table.remove(p.free) or make()
  table.insert(p.used, f)
  f:Show()
  return f
end

local function ReleaseAll()
  for _, p in pairs(pools) do
    for i = #p.used, 1, -1 do
      local f = p.used[i]
      p.used[i] = nil
      f.control = nil
      f:Hide()
      f:ClearAllPoints()
      table.insert(p.free, f)
    end
  end
end

---------------------------------------------------------------- one control with its label
local function IsOff(c) return c.off ~= nil and c.off() and true or false end

-- What a control says under the pointer: why it is idle, else its tip (most have none).
local function ShowTip(h)
  local c = h.control
  if not c then return end
  local tip = c.tip
  if IsOff(c) then tip = type(c.offTip) == "function" and c.offTip() or c.offTip end
  if not tip then return end
  GameTooltip:SetOwner(h, "ANCHOR_TOPLEFT")
  GameTooltip:SetText(tip, 0.9, 0.9, 0.9, 1, true)
  GameTooltip:Show()
end
local function HideTip() GameTooltip:Hide() end

-- The pointer over the control itself says what the pointer over its label says.
local function Under(h, child)
  child:HookScript("OnEnter", function() ShowTip(h) end)
  child:HookScript("OnLeave", HideTip)
  return child
end

local function CheckRows(c)
  local items = type(c.items) == "function" and c.items() or c.items or {}
  local rows, n = {}, 0
  for _, it in ipairs(items) do
    if it.isHeader then
      table.insert(rows, { header = true, text = it.label })
    else
      local ticked
      if c.kind == "checks" then ticked = c.get(it.key) and true or false end
      if ticked then n = n + 1 end
      table.insert(rows, { key = it.key, text = it.label, icon = it.icon, ticked = ticked })
    end
  end
  return rows, n
end

local MAKE = {}

function MAKE.toggle(h)
  h.switch = Kit.Switch(h)
  h.switch:SetPoint("RIGHT", 0, 0)
  h.controlW = 34
  h:SetScript("OnClick", function(self)
    local c = self.control
    if not c or IsOff(c) then return end
    c.set(not c.get())
    if self.control == c then self:Sync() end
  end)
  function h:Sync() self.switch:Set(self.control.get() and true or false) end
end

function MAKE.slider(h)
  h.slider = Under(h, Kit.Slider(h))
  h.slider:SetPoint("RIGHT", -50, 0)
  h.controlW = 170
  function h:Bind(c) self.slider:Setup(c.min, c.max, c.step, function(v) c.set(v) end) end
  function h:Sync()
    self.slider.off = IsOff(self.control)
    self.slider:Set(self.control.get())
  end
end

function MAKE.drop(h)
  h.drop = Under(h, Kit.Drop(h))
  h.drop:SetPoint("RIGHT", 0, 0)
  function h:Bind(c, width)
    self.controlW = c.wide and math.min(300, width - 140) or Kit.CONTROL_W
    self.drop:SetWidth(self.controlW)
  end
  h.drop:SetScript("OnClick", function()
    local c = h.control
    if not c or IsOff(c) then return end
    if c.kind == "pick" then
      Kit.OpenMenu(h.drop, {
        rows = function() return (CheckRows(c)) end, search = true, max = 14, width = 500, right = true,
        onPick = function(row) c.set(row.key) end })
    elseif c.kind == "choice" then
      Kit.OpenMenu(h.drop, {
        rows = function()
          local now, rows = c.get(), {}
          for _, key in ipairs(c.order) do table.insert(rows, { key = key, text = c.values[key], picked = key == now }) end
          return rows
        end,
        onPick = function(row)
          c.set(row.key)
          if h.control == c then h:Sync() end
        end })
    else
      Kit.OpenMenu(h.drop, {
        rows = function() return (CheckRows(c)) end, search = c.long, max = 12, width = 240,
        onPick = function(row)
          c.set(row.key, not row.ticked)
          if h.control == c then h:Sync() end
          return true
        end })
    end
  end)
  function h:Sync()
    local c = self.control
    if c.kind == "pick" then
      self.drop.text:SetText(c.pick or "")
    elseif c.kind == "choice" then
      self.drop.text:SetText(c.values[c.get()] or "")
    else
      local _, n = CheckRows(c)
      self.drop.text:SetText(n > 0 and T.F("OPT_CHECKS_N", n) or T.OPT_CHECKS_NONE)
    end
  end
end

function MAKE.input(h)
  h.box = Under(h, Kit.Input(h))
  h.box:SetPoint("RIGHT", 0, 0)
  h.box.onCommit = function(text)
    local c = h.control
    if c then c.set(text) end
  end
  function h:Bind(c, width)
    self.controlW = c.wide and math.min(300, width - 140) or Kit.CONTROL_W
    self.box:SetWidth(self.controlW)
    self.box.hint:SetText(c.hint or "")
  end
  function h:Sync()
    if self.box.SetEnabled then self.box:SetEnabled(not IsOff(self.control)) end
    if not self.box:HasFocus() then self.box:SetValue(self.control.get() or "") end
  end
end

function MAKE.color(h)
  h.swatch = Under(h, Kit.Swatch(h))
  h.swatch:SetPoint("RIGHT", 0, 0)
  h.controlW = 34
  h.swatch:SetScript("OnClick", function()
    local c = h.control
    if not c or IsOff(c) then return end
    local r, g, b = c.get()
    Kit.PickColor(r, g, b, function(nr, ng, nb)
      c.set(nr, ng, nb)
      if h.control == c then h:Sync() end
    end)
  end)
  function h:Sync() self.swatch:Set(self.control.get()) end
end

function MAKE.button(h)
  h.button = Under(h, Kit.Button(h))
  h.button:SetPoint("LEFT", 0, 0)
  h.noLabel = true
  h.button:SetScript("OnClick", function()
    local c = h.control
    if c and not IsOff(c) and c.onClick then ns.Safe("settings", c.onClick) end
  end)
  function h:Sync() self.button:SetLabel(self.control.text or "") end
end

local function MakeHalf(kind)
  local h = CreateFrame(kind == "toggle" and "Button" or "Frame", nil, win.content)
  h:SetHeight(ROW_H)
  h:EnableMouse(true)
  h.label = St.Text(h, "GameFontHighlight", St.UI.text)
  h.label:SetPoint("LEFT", 0, 0)
  h.label:SetJustifyH("LEFT")
  h:SetScript("OnEnter", ShowTip)
  h:SetScript("OnLeave", HideTip)
  MAKE[kind](h)
  return h
end

local function KindOf(c) return (c.kind == "choice" or c.kind == "checks" or c.kind == "pick") and "drop" or c.kind end

---------------------------------------------------------------- the builder a page is told to
local function MakeTitle()
  local f = CreateFrame("Frame", nil, win.content)
  f.text = St.Text(f, "GameFontNormalLarge", St.GOLD)
  f.text:SetPoint("TOPLEFT", 0, 0)
  f.sub = St.Text(f, "GameFontHighlightSmall", St.UI.dim)
  f.sub:SetPoint("TOPLEFT", 0, -22)
  return f
end

-- A heading as the bag writes its sections: the name and a line to the right edge.
local function MakeHeader()
  local f = CreateFrame("Frame", nil, win.content)
  f:SetHeight(18)
  f.text = St.Text(f, St.FONT, St.LABEL)
  f.text:SetPoint("LEFT", 0, 0)
  local line = f:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(St.LINE[1], St.LINE[2], St.LINE[3], 1)
  line:SetHeight(1.5)
  line:SetPoint("LEFT", f.text, "RIGHT", 12, 0)
  line:SetPoint("RIGHT", 0, 0)
  return f
end

local function MakeNote()
  local f = CreateFrame("Frame", nil, win.content)
  f.text = St.Text(f, "GameFontHighlightSmall", St.UI.dim)
  f.text:SetPoint("TOPLEFT", 0, 0)
  f.text:SetJustifyH("LEFT")
  f.text:SetSpacing(2)
  return f
end

local function Dim()
  local c = St.UI.dim
  return string.format("|cff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255)
end

local function MakeItem()
  local f = CreateFrame("Frame", nil, win.content)
  f:SetHeight(ITEM_H)
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(16, 16)
  f.icon:SetPoint("LEFT", 0, 0)
  f.text = St.Text(f, "GameFontHighlightSmall", St.UI.text)
  f.text:SetJustifyH("LEFT")
  f.text:SetWordWrap(false)
  f.move = Kit.Drop(f)
  f.move:SetSize(150, ITEM_H - 4)
  f.move:SetPoint("RIGHT", -24, 0)
  f.move:SetScript("OnClick", function(self)
    local list = f.list
    Kit.OpenMenu(self, { rows = list.move.rows, search = true, max = 14, width = 220, right = true,
                         onPick = function(row) ns.Safe("settings", list.move.onMove, f.key, row.key) end })
  end)
  local x = CreateFrame("Button", nil, f)
  x:SetSize(16, 16)
  x:SetPoint("RIGHT", -2, 0)
  x:SetNormalTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
  x:SetHighlightTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Highlight", "ADD")
  x:SetScript("OnClick", function() if f.onRemove then ns.Safe("settings", f.onRemove, f.key) end end)
  f.remove = x
  return f
end

local function Builder(width)
  local P = { y = 0, w = width, halves = {} }
  local content = win.content
  local function Put(f, x) f:SetPoint("TOPLEFT", content, "TOPLEFT", x or 0, -P.y) end

  function P:Title(text, sub)
    local f = Acquire("title", MakeTitle)
    Put(f)
    f:SetSize(self.w, sub and 38 or 22)
    f.text:SetText(text)
    f.sub:SetText(sub or "")
    self.y = self.y + f:GetHeight() + 8
  end
  function P:Header(text)
    if self.y > 0 then self.y = self.y + 12 end
    local f = Acquire("header", MakeHeader)
    Put(f)
    f:SetWidth(self.w)
    f.text:SetText(text)
    self.y = self.y + 24
  end
  function P:Note(text)
    local f = Acquire("note", MakeNote)
    Put(f)
    f.text:SetWidth(self.w)
    f.text:SetText(text)
    local h = math.max(12, f.text:GetStringHeight() or 12)
    f:SetSize(self.w, h)
    self.y = self.y + h + 8
  end
  local function Half(c, x, w)
    local kind = KindOf(c)
    local h = Acquire("half:" .. kind, function() return MakeHalf(kind) end)
    h.control = c
    Put(h, x)
    h:SetWidth(w)
    if h.Bind then h:Bind(c, w) end
    h.label:SetShown(not h.noLabel)
    h.label:SetText(c.text or "")
    h.label:SetWidth(math.max(40, w - (h.controlW or 0) - 12))
    h:SetAlpha(IsOff(c) and 0.4 or 1)
    h:Sync()
    table.insert(P.halves, h)
  end
  function P:Row(left, right)
    local half = (self.w - GAP) / 2
    if left then Half(left, 0, (left.wide and not right) and self.w or half) end
    if right then Half(right, half + GAP, half) end
    self.y = self.y + ROW_H
  end
  function P:Items(list)
    local items = list.items() or {}
    if #items == 0 then return self:Note(list.empty or "") end
    for _, it in ipairs(items) do
      local f = Acquire("item", MakeItem)
      Put(f)
      f:SetWidth(list.move and self.w or math.min(self.w, 300))
      f.key, f.onRemove, f.list = it.key, list.onRemove, list
      f.icon:SetShown(it.icon ~= false)
      f.icon:SetTexture(it.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
      f.move:SetShown(list.move ~= nil)
      if list.move then f.move.text:SetText(list.move.text) end
      f.remove:SetShown(it.back ~= false)
      f.text:ClearAllPoints()
      f.text:SetPoint("LEFT", it.icon ~= false and 24 or 0, 0)
      f.text:SetPoint("RIGHT", list.move and -182 or -24, 0)
      f.text:SetText(it.note and (it.text .. " — " .. Dim() .. it.note .. "|r") or it.text or "")
      St.Tooltip(f.remove, list.removeTip)
      self.y = self.y + ITEM_H
    end
    self.y = self.y + 6
  end
  return P
end

---------------------------------------------------------------- the column of a page
local PaintNav          -- the drag below scrolls the column, which is painted further down

-- The row of the column under the pointer, other than the held one. The frames show other things once the
-- column scrolls, so the held row is known by its key (nav.drag), not by its frame.
local function RowUnder()
  for _, r in ipairs(win.nav.rows) do
    if r.key ~= win.nav.drag and r:IsShown() and r:IsMouseOver() then return r end
  end
end

-- While a row is dragged a line shows where it would go: above the row under the pointer when that row is
-- higher up, below it when it is lower down. No line: the page would not take the row there. Held within
-- a row of the column's top or bottom (or past it), the list goes that way by itself, a row at a time.
-- Runs on the column, not on the row: a frame the scroll hides would get no OnUpdate.
local function DragMark(self, elapsed)
  local _, y = GetCursorPosition()
  y = y / self:GetEffectiveScale()
  local step = y > self:GetTop() - NAV_ROW and -1 or y < self:GetBottom() + NAV_ROW and 1
  self.wait = self.wait - elapsed
  if step and self.wait <= 0 then
    self.wait = 0.06
    self.offset = self.offset + step
    PaintNav()
  end
  local mark = win.nav.mark
  local onto = RowUnder()
  local nav = current.nav
  if not (onto and nav.canMove and nav.canMove(self.drag, onto.key)) then
    mark:Hide()
    return
  end
  -- by the places in the list: the frames' own numbers say nothing once it has scrolled
  local edge = onto.index + self.offset < self.dragAt and "TOP" or "BOTTOM"
  mark:ClearAllPoints()
  mark:SetPoint("LEFT", onto, edge .. "LEFT", 0, 0)
  mark:SetPoint("RIGHT", onto, edge .. "RIGHT", 0, 0)
  mark:Show()
end

local function NavRow(i)
  local nav = win.nav
  local r = nav.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, nav)
  r.index = i
  r:SetHeight(NAV_ROW)
  r.picked = r:CreateTexture(nil, "BACKGROUND")
  r.picked:SetAllPoints()
  r.picked:SetColorTexture(St.UI.picked[1], St.UI.picked[2], St.UI.picked[3], St.UI.picked[4])
  r.bar = r:CreateTexture(nil, "ARTWORK")
  r.bar:SetColorTexture(St.UI.accent[1], St.UI.accent[2], St.UI.accent[3], 1)
  r.bar:SetPoint("TOPLEFT")
  r.bar:SetPoint("BOTTOMLEFT")
  r.bar:SetWidth(2)
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(St.UI.hover[1], St.UI.hover[2], St.UI.hover[3], St.UI.hover[4])
  -- under the pointer a row shows a grip at its right: it can be dragged
  for line = -1, 1 do
    local grip = r:CreateTexture(nil, "HIGHLIGHT")
    grip:SetColorTexture(St.UI.dim[1], St.UI.dim[2], St.UI.dim[3], 1)
    grip:SetSize(8, 1)
    grip:SetPoint("RIGHT", -6, line * 3)
  end
  r.text = St.Text(r, "GameFontHighlightSmall")
  r.text:SetJustifyH("LEFT")
  r.text:SetWordWrap(false)
  r:RegisterForClicks("LeftButtonUp")
  r:RegisterForDrag("LeftButton")
  r:SetScript("OnClick", function(self) if self.key then current.nav.set(self.key) end end)
  -- a row let go over another one takes its place, if the page lets it
  r:SetScript("OnDragStart", function(self)
    nav.drag, nav.dragAt, nav.wait = self.key, self.index + nav.offset, 0
    self:SetAlpha(0.4)
    nav:SetScript("OnUpdate", DragMark)
  end)
  r:SetScript("OnDragStop", function()
    nav:SetScript("OnUpdate", nil)
    nav.mark:Hide()
    local key, onto = nav.drag, RowUnder()
    nav.drag = nil
    -- the held row may stand in another frame by now: every row gets its own look back
    PaintNav()
    if key and onto and current.nav.move then current.nav.move(key, onto.key) end
  end)
  nav.rows[i] = r
  return r
end

function PaintNav()
  local nav = win.nav
  local items = current.nav.items()
  local now = current.nav.get()
  local height = NavHeight()
  local visible = math.max(1, math.floor((height - 8) / NAV_ROW))
  nav.offset = nav.offset or 0
  -- a row that became the picked one out of sight (a section just made stands last) is scrolled into view
  if now ~= nav.shown then
    nav.shown = now
    for i, it in ipairs(items) do
      if it.key == now then
        if i <= nav.offset then nav.offset = i - 1 elseif i > nav.offset + visible then nav.offset = i - visible end
      end
    end
  end
  nav.offset = math.max(0, math.min(nav.offset, #items - visible))
  nav.bar:Set(height - 2, visible, #items, nav.offset)
  for i = 1, visible do
    local it, r = items[i + nav.offset], NavRow(i)
    r:SetShown(it ~= nil)
    if it then
      r.key, r.dim = it.key, it.dim
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 1, -(4 + (i - 1) * NAV_ROW))
      r:SetPoint("RIGHT", -8, 0)
      r.text:ClearAllPoints()
      r.text:SetPoint("LEFT", 10 + (it.level or 0) * 14, 0)
      r.text:SetPoint("RIGHT", -20, 0)
      r.text:SetText(it.text or "")
      local c = it.level == 0 and St.LABEL or St.UI.text
      r.text:SetTextColor(c[1], c[2], c[3])
      r.picked:SetShown(it.key == now)
      r.bar:SetShown(it.key == now)
      r:SetAlpha(it.key == nav.drag and 0.4 or it.dim and 0.45 or 1)
    end
  end
  for i = visible + 1, #nav.rows do nav.rows[i]:Hide() end
  local buttons = current.nav.buttons or {}
  for i, button in ipairs(nav.buttons) do
    local b = buttons[i]
    button:SetShown(b ~= nil)
    if b then
      button:SetLabel(b.text)
      button:SetWidth((NAV_W - (#buttons - 1) * 6) / #buttons)
    end
  end
end

---------------------------------------------------------------- tabs, the bottom bar
local function PaintTabs()
  for i, page in ipairs(pages) do
    local tab = win.tabs[i]
    local on = page == current
    local c = on and St.GOLD or St.UI.dim
    tab.text:SetTextColor(c[1], c[2], c[3])
    tab.line:SetShown(on)
  end
end

local function PaintFooter()
  local list = current.footer or {}
  local x = -PAD
  for i = #win.footButtons, 1, -1 do win.footButtons[i]:Hide() end
  for i = #list, 1, -1 do
    local b = win.footButtons[i]
    if not b then
      b = Kit.Button(win, true)
      win.footButtons[i] = b
    end
    local item = list[i]
    b:SetLabel(item.text)
    b:SetScript("OnClick", function() ns.Safe("settings", item.onClick) end)
    b:ClearAllPoints()
    b:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", x, 9)
    b:Show()
    x = x - b:GetWidth() - 18
  end
end

---------------------------------------------------------------- the page
local function ScrollTo(y)
  local view, all = ViewHeight(), win.content:GetHeight()
  y = math.max(0, math.min(math.max(0, all - view), y))
  win.scroll:SetVerticalScroll(y)
  win.bar:Set(view, view, all, y)
end

function BuildPage()
  if not (win and win:IsShown()) then return end
  Kit.CloseMenu()
  ReleaseAll()
  local nav = current.nav
  win.nav:SetShown(nav ~= nil)
  local x = PAD + (nav and NAV_W + 18 or 0)
  local w = WIDTH - x - PAD
  win.scroll:ClearAllPoints()
  win.scroll:SetPoint("TOPLEFT", win, "TOPLEFT", x, -(TOP + TABS_H + 12))
  win.scroll:SetSize(w, ViewHeight())
  win.content:SetWidth(w)
  local P = Builder(w)
  current.build(P)
  win.halves = P.halves
  win.content:SetHeight(math.max(1, P.y))
  -- another page, or the page about another thing, starts at its top
  local about = current.id .. ":" .. tostring(nav and nav.get() or "")
  ScrollTo(about == win.about and win.scroll:GetVerticalScroll() or 0)
  win.about = about
  if nav then PaintNav() end
  PaintTabs()
  PaintFooter()
end

local function SetPage(id)
  for _, page in ipairs(pages) do
    if page.id == id then current = page end
  end
  BuildPage()
end

local function Refresh()
  if not (win and win:IsShown()) then return end
  for _, h in ipairs(win.halves or {}) do
    local c = h.control
    if c then
      h:SetAlpha(IsOff(c) and 0.4 or 1)
      h:Sync()
    end
  end
end

---------------------------------------------------------------- the window
local function Make()
  local f = CreateFrame("Frame", ns.PREFIX .. "Settings", UIParent)
  win = f
  f:SetSize(WIDTH, math.min(HEIGHT, (UIParent:GetHeight() or 768) - 60))
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, f:GetName()) end
  St.Window(f, T.NAME, "Interface\\Icons\\Trade_Engineering")
  St.ApplyBackground(f, true)
  f.closeButton:SetScript("OnClick", function() f:Hide() end)
  f:SetScript("OnHide", function()
    Kit.CloseMenu()
    f.dialog.veil:Hide()
    -- closed with a row held, the game may never say that the drag ended: nothing of it waits for the
    -- next opening
    f.nav.drag = nil
    f.nav:SetScript("OnUpdate", nil)
    f.nav.mark:Hide()
  end)

  pages = ns.SettingsPages()
  current = pages[1]
  f.tabs = {}
  local x = 56
  for i, page in ipairs(pages) do
    local tab = CreateFrame("Button", nil, f)
    tab.text = St.Text(tab, St.FONT, St.UI.dim)
    tab.text:SetPoint("CENTER")
    tab.text:SetText(page.title)
    tab:SetSize((tab.text:GetStringWidth() or 60) + 24, TABS_H - 4)
    tab:SetPoint("TOPLEFT", f, "TOPLEFT", x, -(TOP + 2))
    tab.line = tab:CreateTexture(nil, "ARTWORK")
    tab.line:SetColorTexture(St.UI.accent[1], St.UI.accent[2], St.UI.accent[3], 1)
    tab.line:SetHeight(2)
    tab.line:SetPoint("BOTTOMLEFT", 8, 0)
    tab.line:SetPoint("BOTTOMRIGHT", -8, 0)
    local hl = tab:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(St.UI.hover[1], St.UI.hover[2], St.UI.hover[3], St.UI.hover[4])
    tab:SetScript("OnClick", function() SetPage(page.id) end)
    f.tabs[i] = tab
    x = x + tab:GetWidth() + 4
  end
  local under = f:CreateTexture(nil, "ARTWORK")
  under:SetColorTexture(St.LINE[1], St.LINE[2], St.LINE[3], 1)
  under:SetHeight(1)
  under:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(TOP + TABS_H))
  under:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -(TOP + TABS_H))

  -- the column of a page (hidden on a page without one): its rows, the button under them
  local nav = CreateFrame("Frame", nil, f)
  f.nav = nav
  nav:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(TOP + TABS_H + 12))
  nav:SetSize(NAV_W, NavHeight())
  Kit.Fill(nav, St.UI.panel)
  Kit.Edge(nav)
  nav.rows, nav.offset = {}, 0
  nav:EnableMouseWheel(true)
  nav:SetScript("OnMouseWheel", function(self, delta)
    self.offset = (self.offset or 0) - delta * 3
    PaintNav()
  end)
  nav.bar = Kit.ScrollBar(nav)
  nav.bar:SetPoint("TOPRIGHT", -1, -1)
  nav.bar.onScroll = function(at)
    nav.offset = math.floor(at + 0.5)
    PaintNav()
  end
  nav.mark = nav:CreateTexture(nil, "OVERLAY")
  nav.mark:SetColorTexture(St.UI.accent[1], St.UI.accent[2], St.UI.accent[3], 1)
  nav.mark:SetHeight(2)
  nav.mark:Hide()
  nav.buttons = {}
  for i = 1, 2 do
    local button = Kit.Button(nav)
    if i == 1 then
      button:SetPoint("TOPLEFT", nav, "BOTTOMLEFT", 0, -8)
    else
      button:SetPoint("LEFT", nav.buttons[i - 1], "RIGHT", 6, 0)
    end
    button:SetScript("OnClick", function()
      local b = current.nav and current.nav.buttons and current.nav.buttons[i]
      if b then ns.Safe("settings", b.onClick) end
    end)
    nav.buttons[i] = button
  end

  -- the rows of the page scroll when they do not fit
  local scroll = CreateFrame("ScrollFrame", nil, f)
  f.scroll = scroll
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(100, 100)
  scroll:SetScrollChild(content)
  f.content = content
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(self, delta) ScrollTo(self:GetVerticalScroll() - delta * 48) end)
  f.bar = Kit.ScrollBar(f)
  f.bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 8, 0)
  f.bar.onScroll = ScrollTo

  -- the bottom bar: the page's quiet buttons
  local foot = f:CreateTexture(nil, "ARTWORK")
  foot:SetColorTexture(St.LINE[1], St.LINE[2], St.LINE[3], 1)
  foot:SetHeight(1)
  foot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, FOOT_H)
  foot:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, FOOT_H)
  f.footButtons = {}

  f.dialog = Kit.Dialog(f)
  return f
end

---------------------------------------------------------------- what the pages and the rest of the add-on call
ns.SettingsUI = {
  Refresh = Refresh,
  -- a control never rebuilds the page from inside its own click
  Rebuild = function() ns.NextFrame("settings", BuildPage) end,
  Confirm = function(q)
    if win then win.dialog:Open({ title = q.title, text = q.text, yes = q.yes, onYes = q.onYes }) end
  end,
  Ask = function(q)
    if win then
      win.dialog:Open({ title = q.title, text = q.text, yes = q.ok, input = true, hint = q.hint, max = q.max,
                        check = q.check, onDone = q.onDone })
    end
  end,
}

-- Opens the window (on the page «id» when one is named), or closes it when it is open and no page is named.
function ns.OpenSettings(id)
  if not ns.db then return end
  if not win then Make() end
  if win:IsShown() and not id then
    win:Hide()
    return
  end
  win:Show()
  win:Raise()
  if id then SetPage(id) else BuildPage() end
end

-- The game's Options (Esc - Options - AddOns) get a page that only leads to the settings on the bag.
local function RegisterGamePage()
  if not (type(Settings) == "table" and type(Settings.RegisterCanvasLayoutCategory) == "function"
          and type(Settings.RegisterAddOnCategory) == "function") then return end
  local panel = CreateFrame("Frame", ns.PREFIX .. "Options")
  panel.name = T.NAME
  local title = St.Text(panel, "GameFontHighlightHuge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText(T.NAME)
  local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  open:SetSize(220, 26)
  open:SetPoint("TOPLEFT", 16, -72)
  open:SetText(T.LIVE_OPTIONS_OPEN)
  local note = St.Text(panel, "GameFontDisable")
  note:SetPoint("TOPLEFT", 16, -48)
  note:SetText(T.LIVE_OPTIONS_NOTE)
  -- the settings are set on the bag itself; with the bag kept off by another add-on, in the window
  open:SetScript("OnClick", function()
    if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then pcall(HideUIPanel, SettingsPanel) end
    if ns.bag and ns.Live then ns.Live.Enter() else ns.OpenSettings("bag") end
  end)
  local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, panel, panel.name)
  if ok and type(cat) == "table" then pcall(Settings.RegisterAddOnCategory, cat) end
end

-- The game's page exists even when another bag add-on keeps this one off: its settings can still be set.
ns.On("PLAYER_LOGIN", function() ns.Safe("settings", RegisterGamePage) end)
