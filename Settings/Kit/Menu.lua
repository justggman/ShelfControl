-- Menu: the list that opens under a control. One for the whole window: opening it again closes the one
-- that was open; a click anywhere else closes it, and so does its control when it is hidden.
--   Kit.Menu.Open(anchor, { items, onPick(item), width, checks, search, hint })
-- items: { { text, value, current (the dot of the one in use), checked, heading, pale } } or a function
-- that gives them (asked again after every pick, so a list of checks shows what is ticked now).
-- checks: every row has a box and the list stays open; search: a box to type in above the rows.
local _, ns = ...
local Kit = ns.UIKit
local C = Kit.C

local Menu = {}
Kit.Menu = Menu

local ROW, PAD_L, MAX_ROWS = 20, 22, 12
local frame, scroll, field, rows, state

local function Row(i)
  local r = rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, scroll.body)
  r:SetHeight(ROW)
  r.fill = Kit.Fill(r, C.menuHover)
  r.fill:Hide()
  r.dot = Kit.Rect(r, 8, (ROW - 7) / 2, 7, 7, C.picked)
  r.box = CreateFrame("Frame", nil, r)
  r.box:SetSize(12, 12)
  r.box:SetPoint("LEFT", 5, 0)
  Kit.Fill(r.box, C.well)
  Kit.Border(r.box, C.fieldEdge)
  r.tick = r.box:CreateTexture(nil, "OVERLAY")
  r.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
  r.tick:SetPoint("CENTER")
  r.tick:SetSize(18, 18)
  r.tick:SetVertexColor(C.picked[1], C.picked[2], C.picked[3])
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(14, 14)
  r.text = Kit.Text(r, 12, C.text)
  r.text:SetPoint("RIGHT", -8, 0)
  r:SetScript("OnEnter", function() r.fill:SetShown(not r.item.heading and not r.item.pale) end)
  r:SetScript("OnLeave", function() r.fill:Hide() end)
  r:SetScript("OnClick", function()
    local item = r.item
    if item.heading or item.pale then return end
    local s = state
    if not s.checks then Menu.Close() end
    if s.onPick then ns.Safe("settings", s.onPick, item) end
    if s.checks and state == s then Menu.Fill() end
  end)
  rows[i] = r
  return r
end

local function Build()
  frame = CreateFrame("Frame", ns.PREFIX .. "SettingsMenu", UIParent)
  frame:SetFrameStrata("FULLSCREEN_DIALOG")
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:Hide()
  Kit.Fill(frame, C.menu)
  Kit.Border(frame, C.menuEdge)
  scroll = Kit.Scroll:New(frame)
  field = Kit.Field:New(frame, { search = true, onTyped = function() Menu.Fill() end })
  field:Point("TOPLEFT", frame, "TOPLEFT", 4, -4)
  field:Point("TOPRIGHT", frame, "TOPRIGHT", -4, -4)
  rows = {}
  frame:SetScript("OnHide", function() state = nil end)
  ns.On("GLOBAL_MOUSE_DOWN", function()
    if not frame:IsShown() or frame:IsMouseOver() then return end
    if state and state.anchor and state.anchor:IsMouseOver() then return end   -- the control closes its own list
    Menu.Close()
  end)
end

-- Draws the rows again: what is ticked, what the search leaves.
function Menu.Fill()
  local s = state
  if not s then return end
  local items = type(s.items) == "function" and s.items() or s.items
  local want = s.search and field:Text():lower() or ""
  local n = 0
  for _, item in ipairs(items) do
    if want == "" or (not item.heading and (item.text or ""):lower():find(want, 1, true)) then
      n = n + 1
      local r = Row(n)
      r.item = item
      r:SetPoint("TOPLEFT", scroll.body, "TOPLEFT", 0, -(n - 1) * ROW)
      r.dot:SetShown(not s.checks and item.current and true or false)
      r.box:SetShown(s.checks and not item.heading and true or false)
      r.tick:SetShown(item.checked and true or false)
      local left = item.heading and 8 or PAD_L
      r.icon:SetShown(item.icon ~= nil)
      if item.icon then
        r.icon:SetTexture(item.icon)
        r.icon:SetPoint("LEFT", left, 0)
        left = left + 18
      end
      r.text:SetPoint("LEFT", left, 0)
      r.text:SetText(item.text or "")
      Kit.SetColor(r.text, item.heading and C.dim or (item.current and C.picked or C.text), item.pale and 0.42 or 1)
      r.fill:Hide()
      r:Show()
    end
  end
  for i = n + 1, #rows do rows[i]:Hide() end
  local top = s.search and 30 or 3
  local shown = math.max(1, math.min(n, s.maxRows or MAX_ROWS))
  -- a list longer than the menu: its rows end where the scroll's thumb begins
  local bar = n > shown and Kit.Scroll.BAR or 0
  for i = 1, n do rows[i]:SetPoint("RIGHT", scroll.body, "RIGHT", -bar, 0) end
  frame:SetHeight(top + shown * ROW + 3)
  scroll:ClearPoints()
  scroll:Point("TOPLEFT", frame, "TOPLEFT", 1, -top)
  scroll:Point("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 3)
  scroll:SetContentHeight(n * ROW)
end

function Menu.Open(anchor, opts)
  if not frame then Build() end
  if frame:IsShown() and state and state.anchor == anchor then return Menu.Close() end
  state = { anchor = anchor, items = opts.items, onPick = opts.onPick, checks = opts.checks, search = opts.search,
            maxRows = opts.maxRows, onClose = opts.onClose }
  field:SetShown(opts.search)
  field:SetText("")
  frame:SetScale(anchor:GetEffectiveScale() / UIParent:GetEffectiveScale())
  frame:SetWidth(opts.width or anchor:GetWidth())
  frame:ClearAllPoints()
  frame:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -1)
  frame:Show()
  scroll:ScrollTo(0)
  Menu.Fill()
end

function Menu.Close()
  if not (frame and frame:IsShown()) then return end
  local s = state
  frame:Hide()
  if s and s.onClose then ns.Safe("settings", s.onClose) end
end

-- What the open list offers now (nil when none is open), and the row of the item with this value.
function Menu.Items()
  if not Menu.IsOpen() then return nil end
  local items = {}
  for _, r in ipairs(rows) do
    if r:IsShown() then items[#items + 1] = r.item end
  end
  return items
end
function Menu.RowOf(value)
  if not Menu.IsOpen() then return nil end
  for i, r in ipairs(rows) do
    if r:IsShown() and r.item.value == value then
      scroll:ScrollTo((i - 1) * ROW)
      return r
    end
  end
end

function Menu.IsOpen(anchor) return frame ~= nil and frame:IsShown() and state ~= nil and (anchor == nil or state.anchor == anchor) end
