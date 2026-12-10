-- Widgets: the controls of the settings mode's panel (Settings\Live*.lua), drawn with plain textures in the colours of the
-- look (Style.UI): a switch, a slider, a drop-down button and its list, a text box, a colour swatch, a
-- button, a scroll bar and the dialog. None of them knows a setting: the panel (Settings\LivePanel.lua) binds them.
local _, ns = ...
local St, T = ns.Style, ns.L
local Kit = {}
ns.SettingsKit = Kit

Kit.CONTROL_W, Kit.CONTROL_H = 170, 22
local MENU_ROW = 20

local function Clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

function Kit.Fill(f, c, layer)
  local t = f:CreateTexture(nil, layer or "BACKGROUND")
  t:SetAllPoints()
  t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
  return t
end

-- A thin line around a frame.
function Kit.Edge(f, c)
  c = c or St.UI.edge
  for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" },
                          { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = f:CreateTexture(nil, "BORDER")
    t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
    t:SetPoint(side[1])
    t:SetPoint(side[2])
    if i <= 2 then t:SetHeight(1) else t:SetWidth(1) end
  end
end

local function Hover(f)
  local hl = f:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(St.UI.hover[1], St.UI.hover[2], St.UI.hover[3], St.UI.hover[4])
  return hl
end

---------------------------------------------------------------- button
-- quiet: no box around it, the text alone (the reset buttons at the bottom of the window).
function Kit.Button(parent, quiet)
  local b = CreateFrame("Button", nil, parent)
  b:SetHeight(Kit.CONTROL_H)
  b.text = St.Text(b, "GameFontHighlightSmall", quiet and St.UI.dim or St.UI.text)
  b.text:SetPoint("CENTER")
  if quiet then
    b:SetScript("OnEnter", function(self) self.text:SetTextColor(St.UI.accent[1], St.UI.accent[2], St.UI.accent[3]) end)
    b:SetScript("OnLeave", function(self) self.text:SetTextColor(St.UI.dim[1], St.UI.dim[2], St.UI.dim[3]) end)
  else
    Kit.Fill(b, St.UI.field)
    Kit.Edge(b)
    Hover(b)
  end
  function b:SetLabel(text)
    self.text:SetText(text)
    self:SetWidth(math.max(quiet and 10 or 90, (self.text:GetStringWidth() or 60) + (quiet and 6 or 28)))
  end
  return b
end

---------------------------------------------------------------- switch
function Kit.Switch(parent)
  local s = CreateFrame("Frame", nil, parent)
  s:SetSize(34, 16)
  s.bg = Kit.Fill(s, St.UI.field)
  Kit.Edge(s)
  s.knob = s:CreateTexture(nil, "ARTWORK")
  s.knob:SetSize(13, 10)
  function s:Set(on)
    self.knob:ClearAllPoints()
    if on then
      self.knob:SetPoint("RIGHT", -3, 0)
      self.knob:SetColorTexture(St.UI.accent[1], St.UI.accent[2], St.UI.accent[3], 1)
      self.bg:SetColorTexture(St.UI.on[1], St.UI.on[2], St.UI.on[3], 1)
    else
      self.knob:SetPoint("LEFT", 3, 0)
      self.knob:SetColorTexture(St.UI.dim[1], St.UI.dim[2], St.UI.dim[3], 1)
      self.bg:SetColorTexture(St.UI.field[1], St.UI.field[2], St.UI.field[3], 1)
    end
  end
  return s
end

---------------------------------------------------------------- slider
-- A track with a knob that follows the pointer while the button is held; the value is written to its
-- right. Every step on the way is told to onChange, so the windows show the change as it is made.
local function SliderDrag(s)
  local x = GetCursorPosition() / s:GetEffectiveScale()
  local t = Clamp((x - s:GetLeft() - 4) / (s:GetWidth() - 8), 0, 1)
  local steps = math.floor(t * (s.max - s.min) / s.step + 0.5)
  local v = tonumber(string.format("%.4f", s.min + steps * s.step))
  if v ~= s.v then
    s.v = v
    s:Paint()
    s.onChange(v)
  end
end

function Kit.Slider(parent)
  local s = CreateFrame("Button", nil, parent)
  s:SetSize(120, 18)
  local track = s:CreateTexture(nil, "BACKGROUND")
  track:SetHeight(4)
  track:SetPoint("LEFT")
  track:SetPoint("RIGHT")
  track:SetColorTexture(St.UI.edge[1], St.UI.edge[2], St.UI.edge[3], 1)
  s.fill = s:CreateTexture(nil, "BORDER")
  s.fill:SetHeight(4)
  s.fill:SetPoint("LEFT")
  s.fill:SetColorTexture(St.UI.accent[1], St.UI.accent[2], St.UI.accent[3], 0.7)
  s.knob = s:CreateTexture(nil, "ARTWORK")
  s.knob:SetSize(8, 16)
  s.knob:SetColorTexture(St.UI.accent[1], St.UI.accent[2], St.UI.accent[3], 1)
  s.value = St.Text(s, "GameFontHighlightSmall", St.UI.text)
  s.value:SetPoint("LEFT", s, "RIGHT", 8, 0)
  function s:Setup(min, max, step, onChange)
    self.min, self.max, self.step, self.onChange = min, max, step, onChange
  end
  function s:Paint()
    local t = Clamp((self.v - self.min) / (self.max - self.min), 0, 1)
    local at = 4 + (self:GetWidth() - 8) * t
    self.knob:ClearAllPoints()
    self.knob:SetPoint("CENTER", self, "LEFT", at, 0)
    self.fill:SetWidth(math.max(0.01, at))
    self.value:SetText(self.step < 1 and string.format("%.2f", self.v) or tostring(self.v))
  end
  function s:Set(v)
    self.v = v
    self:Paint()
  end
  s:SetScript("OnMouseDown", function(self)
    if self.off then return end
    self:SetScript("OnUpdate", SliderDrag)
    SliderDrag(self)
  end)
  s:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
  s:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
  return s
end

---------------------------------------------------------------- scroll bar
-- A thin bar beside what scrolls, there only while not everything fits. The thumb is dragged (a press
-- beside it brings it under the pointer); onScroll(at) says how far it now is.
local function BarDrag(bar)
  local _, y = GetCursorPosition()
  y = y / bar:GetEffectiveScale()
  local room = bar.h - bar.thumb:GetHeight()
  local t = room > 0 and Clamp((bar:GetTop() - y - bar.grab) / room, 0, 1) or 0
  bar.onScroll(t * bar.range)
end

function Kit.ScrollBar(parent)
  local bar = CreateFrame("Button", nil, parent)
  bar:SetWidth(5)
  local track = bar:CreateTexture(nil, "BACKGROUND")
  track:SetAllPoints()
  track:SetColorTexture(St.UI.edge[1], St.UI.edge[2], St.UI.edge[3], 0.3)
  bar.thumb = bar:CreateTexture(nil, "ARTWORK")
  bar.thumb:SetColorTexture(St.UI.dim[1], St.UI.dim[2], St.UI.dim[3], 0.75)
  bar.range, bar.h = 0, 1
  -- height: of the bar itself; view: how much is seen, all: how much there is, at: how far it is scrolled
  function bar:Set(height, view, all, at)
    self.h, self.range = height, math.max(0, all - view)
    self:SetHeight(height)
    self:SetShown(self.range > 0)
    if self.range <= 0 then return end
    local th = math.max(18, height * view / all)
    local off = (height - th) * Clamp(at / self.range, 0, 1)
    self.thumb:SetHeight(th)
    self.thumb:ClearAllPoints()
    self.thumb:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -off)
    self.thumb:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, -off)
  end
  bar:SetScript("OnMouseDown", function(self)
    local _, y = GetCursorPosition()
    y = y / self:GetEffectiveScale()
    local top, bottom = self.thumb:GetTop(), self.thumb:GetBottom()
    local onThumb = top and bottom and y <= top and y >= bottom
    self.grab = onThumb and (top - y) or self.thumb:GetHeight() / 2
    self:SetScript("OnUpdate", BarDrag)
    BarDrag(self)
  end)
  bar:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
  bar:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
  return bar
end

---------------------------------------------------------------- text box
-- The game leaves the keyboard in a text box until Enter or Escape: a click anywhere else would not give
-- it back, and the player's keys would go on being typed into the box. So a click outside the box that
-- has the keyboard takes it away.
local focused
ns.On("GLOBAL_MOUSE_DOWN", function()
  if focused and not focused:IsMouseOver() then focused:ClearFocus() end
end)

-- onCommit(text) when Enter is pressed or the box is left; Escape puts the old text back.
function Kit.Input(parent)
  local box = CreateFrame("EditBox", nil, parent)
  box:SetSize(Kit.CONTROL_W, Kit.CONTROL_H)
  box:SetAutoFocus(false)
  box:SetFontObject("GameFontHighlightSmall")
  box:SetJustifyH("LEFT")
  box:SetTextInsets(7, 7, 0, 0)
  Kit.Fill(box, St.UI.field)
  Kit.Edge(box)
  box.hint = St.Text(box, "GameFontDisableSmall")
  box.hint:SetPoint("LEFT", 7, 0)
  local function ShowHint(self) self.hint:SetShown(self:GetText() == "" and not self:HasFocus()) end
  function box:SetValue(text)
    self.kept = text or ""
    self:SetText(self.kept)
    self:SetCursorPosition(0)
    ShowHint(self)
  end
  local function Commit(self)
    local text = self:GetText() or ""
    if text == self.kept then return end
    self.kept = text
    if self.onCommit then ns.Safe("settings", self.onCommit, text) end
  end
  box:SetScript("OnEnterPressed", function(self) Commit(self); self:ClearFocus() end)
  box:SetScript("OnEscapePressed", function(self) self:SetText(self.kept or ""); self:ClearFocus() end)
  box:SetScript("OnEditFocusLost", function(self)
    if focused == self then focused = nil end
    Commit(self)
    ShowHint(self)
  end)
  box:SetScript("OnEditFocusGained", function(self)
    focused = self
    ShowHint(self)
  end)
  box:SetScript("OnTextChanged", function(self)
    ShowHint(self)
    if self.onTyped then self.onTyped(self:GetText() or "") end
  end)
  return box
end

---------------------------------------------------------------- colour swatch
function Kit.Swatch(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(34, 16)
  b.color = b:CreateTexture(nil, "ARTWORK")
  b.color:SetPoint("TOPLEFT", 1, -1)
  b.color:SetPoint("BOTTOMRIGHT", -1, 1)
  Kit.Edge(b)
  function b:Set(r, g, bl) self.color:SetColorTexture(r, g, bl, 1) end
  return b
end

---------------------------------------------------------------- corner
-- A small box with a square in each corner; a click on one picks that corner (ns.CORNERS). onPick(corner),
-- f.squares[corner] for the hover, f:Set(corner) marks the picked one.
function Kit.Corners(parent, onPick)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(64, 44)
  Kit.Fill(f, St.UI.menu)
  Kit.Edge(f)
  f.squares = {}
  for _, c in ipairs(ns.CORNERS) do
    local b = CreateFrame("Button", nil, f)
    b:SetSize(18, 12)
    b:SetPoint(c, c:find("LEFT") and 3 or -3, c:find("TOP") and -3 or 3)
    b.bg = Kit.Fill(b, St.UI.field, "ARTWORK")
    b.edge = {}
    for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" },
                            { "TOPRIGHT", "BOTTOMRIGHT" } }) do
      local t = b:CreateTexture(nil, "OVERLAY")
      t:SetPoint(side[1])
      t:SetPoint(side[2])
      if i <= 2 then t:SetHeight(1) else t:SetWidth(1) end
      b.edge[i] = t
    end
    Hover(b)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(_, mouse) if mouse == "LeftButton" then onPick(c) end end)
    f.squares[c] = b
  end
  function f:Set(picked)
    for c, b in pairs(self.squares) do
      local fill, edge = St.UI.field, St.UI.edge
      if c == picked then fill, edge = St.UI.on, St.UI.accent end
      b.bg:SetColorTexture(fill[1], fill[2], fill[3], 1)
      for _, t in ipairs(b.edge) do t:SetColorTexture(edge[1], edge[2], edge[3], 1) end
    end
  end
  return f
end

-- The game's own colour picker; onChange(r, g, b) at every change, and with the old colour on Cancel.
function Kit.PickColor(r, g, b, onChange)
  local picker = ColorPickerFrame
  if not picker then return end
  local function Changed()
    local nr, ng, nb = picker:GetColorRGB()
    onChange(nr, ng, nb)
  end
  local function Cancelled() onChange(r, g, b) end
  if picker.SetupColorPickerAndShow then
    picker:SetupColorPickerAndShow({ r = r, g = g, b = b, hasOpacity = false, swatchFunc = Changed, cancelFunc = Cancelled })
  else
    picker.func, picker.cancelFunc, picker.hasOpacity = Changed, Cancelled, false
    picker:SetColorRGB(r, g, b)
    picker:Show()
  end
  picker:Raise()
end

---------------------------------------------------------------- drop-down button and its list
function Kit.Drop(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(Kit.CONTROL_W, Kit.CONTROL_H)
  Kit.Fill(b, St.UI.field)
  Kit.Edge(b)
  Hover(b)
  b.text = St.Text(b, "GameFontHighlightSmall", St.UI.text)
  b.text:SetPoint("LEFT", 8, 0)
  b.text:SetPoint("RIGHT", -20, 0)
  b.text:SetJustifyH("LEFT")
  b.text:SetWordWrap(false)
  b.arrow = b:CreateTexture(nil, "ARTWORK")
  b.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
  b.arrow:SetSize(10, 10)
  b.arrow:SetPoint("RIGHT", -6, 0)
  b.arrow:SetRotation(-math.pi / 2)
  b.arrow:SetVertexColor(St.UI.dim[1], St.UI.dim[2], St.UI.dim[3])
  return b
end

-- The one list of the window: it opens under a drop-down button and closes at a click anywhere else.
-- spec: rows() -> { { key, text, icon, header, ticked (true/false: the row has a tick box), picked } },
--       onPick(row) -> true to stay open, search (a box that filters the rows), max (rows shown at once),
--       width (at least that wide), right (a list wider than its button grows to the left of it)
local menu

local function MenuRow(m, i)
  local r = m.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, m)
  r:SetHeight(MENU_ROW)
  Hover(r)
  r.box = CreateFrame("Frame", nil, r)
  r.box:SetSize(12, 12)
  r.box:SetPoint("LEFT", 8, 0)
  Kit.Fill(r.box, St.UI.field)
  Kit.Edge(r.box)
  r.tick = r.box:CreateTexture(nil, "ARTWORK")
  r.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
  r.tick:SetSize(16, 16)
  r.tick:SetPoint("CENTER")
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(14, 14)
  r.text = St.Text(r, "GameFontHighlightSmall", St.UI.text)
  r.text:SetJustifyH("LEFT")
  r.text:SetWordWrap(false)
  r.text:SetPoint("RIGHT", -8, 0)
  r:SetScript("OnClick", function(self)
    local row = self.row
    if not row or row.header then return end
    local stay = m.spec.onPick(row)
    if stay then m:Fill() else Kit.CloseMenu() end
  end)
  m.rows[i] = r
  return r
end

local function MakeMenu()
  local catcher = CreateFrame("Button", nil, UIParent)
  catcher:SetAllPoints(UIParent)
  catcher:SetFrameStrata("FULLSCREEN_DIALOG")
  catcher:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  catcher:SetScript("OnClick", function() Kit.CloseMenu() end)
  catcher:Hide()
  local m = CreateFrame("Frame", nil, catcher)
  m:SetFrameLevel(catcher:GetFrameLevel() + 5)
  m:EnableMouse(true)
  m:EnableMouseWheel(true)
  Kit.Fill(m, St.UI.menu)
  Kit.Edge(m)
  m.catcher, m.rows, m.offset, m.query = catcher, {}, 0, ""
  m.search = Kit.Input(m)
  m.search:SetPoint("TOPLEFT", 6, -6)
  m.search:SetPoint("TOPRIGHT", -6, -6)
  m.search.hint:SetText(T.SEARCH_LIST)
  m.search.onTyped = function(text)
    m.query = ns.Lower(text)
    m.offset = 0
    if m.all then m:Paint() end
  end
  m.bar = Kit.ScrollBar(m)
  m.bar.onScroll = function(at)
    m.offset = math.floor(at + 0.5)
    m:Paint()
  end
  -- the rows as the spec gives them now, and the ones the search leaves
  function m:Fill()
    self.all = self.spec.rows()
    self:Paint()
  end
  function m:Paint()
    local shown = self.all
    if self.query ~= "" then
      shown = {}
      for _, row in ipairs(self.all) do
        if not row.header and ns.Lower(row.text or ""):find(self.query, 1, true) then table.insert(shown, row) end
      end
    end
    local top = self.spec.search and 34 or 4
    local visible = math.max(1, math.min(#shown, self.spec.max or 14))
    self.offset = Clamp(self.offset, 0, math.max(0, #shown - visible))
    self.bar:ClearAllPoints()
    self.bar:SetPoint("TOPRIGHT", self, "TOPRIGHT", -1, -top)
    self.bar:Set(visible * MENU_ROW, visible, #shown, self.offset)
    for i = 1, visible do
      local row, r = shown[i + self.offset], MenuRow(self, i)
      r.row = row
      r:SetShown(row ~= nil)
      if row then
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 1, -(top + (i - 1) * MENU_ROW))
        r:SetPoint("RIGHT", -8, 0)
        local x = 8
        r.box:SetShown(row.ticked ~= nil)
        if row.ticked ~= nil then
          r.tick:SetShown(row.ticked)
          x = x + 18
        end
        r.icon:SetShown(row.icon ~= nil)
        if row.icon then
          r.icon:SetTexture(row.icon)
          r.icon:ClearAllPoints()
          r.icon:SetPoint("LEFT", x, 0)
          x = x + 18
        end
        r.text:ClearAllPoints()
        r.text:SetPoint("LEFT", x, 0)
        r.text:SetPoint("RIGHT", -8, 0)
        r.text:SetText(row.text or "")
        local c = (row.header and St.UI.dim) or (row.picked and St.UI.accent) or St.UI.text
        r.text:SetTextColor(c[1], c[2], c[3])
        r:EnableMouse(not row.header)
      end
    end
    for i = visible + 1, #self.rows do self.rows[i]:Hide() end
    self:SetHeight(top + visible * MENU_ROW + 4)
  end
  m:SetScript("OnMouseWheel", function(self, delta)
    self.offset = self.offset - delta * 3
    self:Paint()
  end)
  return m
end

function Kit.CloseMenu()
  if menu and menu.catcher:IsShown() then
    menu.catcher:Hide()
    menu.search:ClearFocus()
    menu.owner = nil
  end
end

function Kit.MenuOwner() return menu and menu.catcher:IsShown() and menu.owner or nil end

function Kit.OpenMenu(anchor, spec)
  menu = menu or MakeMenu()
  local m = menu
  m.spec, m.owner, m.offset, m.query = spec, anchor, 0, ""
  m.search:SetShown(spec.search and true or false)
  m.search:SetValue("")
  m:SetWidth(math.max(anchor:GetWidth(), spec.width or 0))
  m.catcher:Show()
  m:Fill()
  -- under the button; over it when the list would leave the screen
  local scale = anchor:GetEffectiveScale() / UIParent:GetEffectiveScale()
  m:SetScale(scale)
  m:ClearAllPoints()
  local side = spec.right and "RIGHT" or "LEFT"
  if ((anchor:GetBottom() or 0) - m:GetHeight()) * scale < 8 then
    m:SetPoint("BOTTOM" .. side, anchor, "TOP" .. side, 0, 2)
  else
    m:SetPoint("TOP" .. side, anchor, "BOTTOM" .. side, 0, -2)
  end
end

---------------------------------------------------------------- dialog
-- A question over a frame, which waits behind a veil: Confirm (two buttons) and Ask (a text
-- box too). The button that does the thing is named by what it does. The type of a question (Kit.ASK_*):
-- a gold title in the middle, the question in the panel's font, the answers at the right.
-- bare (the settings mode, owner the whole screen): nothing is dimmed and the box stands in the upper
-- third; clicks elsewhere still do nothing until the question is answered.
Kit.ASK_W, Kit.ASK_TITLE, Kit.ASK_BUTTON = 400, "GameFontNormalLarge", "GameFontHighlight"

-- A button of a question: the type a little larger than the panel's buttons.
function Kit.AskButton(parent)
  local b = Kit.Button(parent)
  b.text:SetFontObject(Kit.ASK_BUTTON)
  return b
end

function Kit.Dialog(owner, bare)
  local veil = CreateFrame("Button", nil, owner)
  veil:SetAllPoints(owner)
  veil:SetFrameLevel(owner:GetFrameLevel() + 100)
  if bare then veil:SetFrameStrata("DIALOG") else Kit.Fill(veil, { 0, 0, 0, 0.6 }) end
  veil:Hide()
  local d = CreateFrame("Frame", nil, veil)
  d:SetWidth(Kit.ASK_W)
  if bare then d:SetPoint("TOP", 0, -math.floor(owner:GetHeight() / 6)) else d:SetPoint("CENTER") end
  d:EnableMouse(true)
  Kit.Fill(d, St.UI.menu)
  Kit.Edge(d)
  d.title = St.Text(d, Kit.ASK_TITLE, St.GOLD)
  d.title:SetPoint("TOP", 0, -14)
  d.text = St.Text(d, St.FONT, St.UI.text)
  d.text:SetPoint("TOPLEFT", 16, -40)
  d.text:SetWidth(Kit.ASK_W - 32)
  d.text:SetJustifyH("LEFT")
  d.box = Kit.Input(d)
  d.box:SetWidth(368)
  d.err = St.Text(d, "GameFontHighlightSmall", { 1, 0.3, 0.2 })
  d.no = Kit.AskButton(d)
  d.no:SetPoint("BOTTOMRIGHT", -16, 14)
  d.no:SetLabel(T.CANCEL)
  d.yes = Kit.AskButton(d)
  d.yes:SetPoint("RIGHT", d.no, "LEFT", -8, 0)
  -- a second way to do it (q.alt, q.onAlt), between the two
  d.alt = Kit.AskButton(d)
  d.alt:SetPoint("RIGHT", d.no, "LEFT", -8, 0)
  d.alt:Hide()

  local function Close() veil:Hide() end
  -- may the answer be given: the box (if any) holds a text the question takes
  local function Problem()
    if not d.q.check then return nil end
    return d.q.check(d.box:GetText() or "")
  end
  local function Check()
    local err = d.q.input and Problem()
    d.err:SetText(err and (d.box:GetText() or "") ~= "" and err or "")
    d.yes:SetAlpha(err and 0.4 or 1)
  end
  local function Yes()
    local q = d.q
    if q.input then
      if Problem() then return end
      local text = d.box:GetText() or ""
      Close()
      if q.onDone then ns.Safe("settings", q.onDone, text) end
    else
      Close()
      if q.onYes then ns.Safe("settings", q.onYes) end
    end
  end
  d.yes:SetScript("OnClick", Yes)
  d.alt:SetScript("OnClick", function()
    local q = d.q
    Close()
    if q.onAlt then ns.Safe("settings", q.onAlt) end
  end)
  d.no:SetScript("OnClick", Close)
  d.box:SetScript("OnEnterPressed", Yes)
  d.box:SetScript("OnEscapePressed", Close)
  d.box.onTyped = function() if d.q then Check() end end

  function d:Open(q)
    self.q = q
    self.title:SetText(q.title or "")
    self.text:SetText(q.text or "")
    self.yes:SetLabel(q.yes or q.ok or q.title or "")
    self.alt:SetShown(q.alt ~= nil)
    self.yes:ClearAllPoints()
    if q.alt then
      self.alt:SetLabel(q.alt)
      self.yes:SetPoint("RIGHT", self.alt, "LEFT", -8, 0)
    else
      self.yes:SetPoint("RIGHT", self.no, "LEFT", -8, 0)
    end
    -- the answers stand in one row at the right; the box grows when they do not fit its width
    local row = self.yes:GetWidth() + self.no:GetWidth() + 8 + (q.alt and self.alt:GetWidth() + 8 or 0)
    self:SetWidth(math.max(Kit.ASK_W, math.ceil(row) + 32))
    local y = 40 + math.max(14, self.text:GetStringHeight() or 14) + 12
    self.box:SetShown(q.input and true or false)
    self.err:SetText("")
    if q.input then
      self.box.hint:SetText(q.hint or "")
      self.box:SetMaxLetters(q.max or 0)
      self.box:SetValue("")
      self.box:ClearAllPoints()
      self.box:SetPoint("TOPLEFT", 16, -y)
      self.err:ClearAllPoints()
      self.err:SetPoint("TOPLEFT", 16, -(y + Kit.CONTROL_H + 6))
      y = y + Kit.CONTROL_H + 24
    end
    self:SetHeight(y + Kit.CONTROL_H + 28)
    veil:Show()
    Check()
    if q.input then self.box:SetFocus() end
  end
  d.veil = veil
  return d
end
