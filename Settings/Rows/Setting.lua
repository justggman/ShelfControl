-- Setting row: one setting on a page - its name, its control, and what every setting shows the same way:
-- the gold mark when it is not as it was at first, «Вернуть 37» beside it, the line of why it does
-- nothing now, «после боя» while a fight holds it back, the gold outline on the bag under the pointer.
-- A kind of control is a child (Settings\Rows\Controls.lua) with:
--   :Control(frame)                 makes self.control (once)
--   :Show(chosen, active, late)     paints the value (active: what the bag has now, when it differs)
--   :Place(width, narrow) -> h      puts the name and the control, returns the height they take
--   :Natural() -> width             the width it wants in a line with others
local _, ns = ...
local Kit, Setup, T = ns.UIKit, ns.Setup, ns.L
local C, S = Kit.C, Kit.S

local Rows = {}
Setup.Rows = Rows

local Setting = ns.Class(Kit.Widget)
Rows.Setting = Setting

Setting.LABEL_X, Setting.LABEL_W, Setting.CONTROL_X = 10, 160, 170
Setting.NARROW_UNDER = 380      -- narrower than this, the name goes above the control
local WHY_H = 14

function Setting:Init(parent, id, opts)
  Kit.Widget.Init(self, parent)
  self.setting = Setup.Catalog.Get(id)
  self.opts = opts or {}
  local f = self.frame
  self.glow = Kit.Fill(f, C.rowHover, "BACKGROUND")
  self.glow:Hide()
  self.mark = Kit.Rect(f, 1, 11, 6, 6, C.accent, "ARTWORK")
  self.label = Kit.Text(f, 12, C.text)
  self.label:SetJustifyH("LEFT")
  self.why = Kit.Text(f, 11, C.soft)
  self.why:SetJustifyH("LEFT")
  self.why:SetWordWrap(true)
  self.late = Kit.Text(f, 10, C.dim)
  self.late:SetText(T.SET_AFTER_COMBAT)
  self.back = Kit.Button:New(f, { kind = "quiet", size = 11, onClick = function() self.setting:Reset() end })
  self:Control(f)
  self:OnHover(function() self:Hovered() end)
  self:Watch(self.back)
  if self.control then self:Watch(self.control) end
  local s = self.setting
  if s.tip then
    local function Title() return s:Name() end
    local function Lines()
      local lines = {}
      for i, key in ipairs(s.tip) do lines[i] = T[key] end
      return lines
    end
    self:Tip(Title, Lines)
    if self.control then self.control:Tip(Title, Lines) end
  end
end

function Setting:Control() end
function Setting:Show() end
function Setting:Natural() return 300 end
-- «Вернуть 37» stands beside sliders, tiles and lists; a tick is turned back by a click on it.
function Setting:HasBack() return true end

-- The pointer on the row or on anything in it.
function Setting:Watch(widget)
  widget:OnHover(function() self:Hovered() end)
end

function Setting:Hovered()
  local over = self.frame:IsVisible() and self.frame:IsMouseOver() and true or false
  if over == self.hot then return end
  self.hot = over
  self:Paint()
  local s = self.setting
  if over and s.part then
    Setup.Highlight.Show(s.part, s.sub, s.win)
  elseif not over then
    Setup.Highlight.Clear()
  end
end

function Setting:Paint()
  self.glow:SetShown(self.hot or self.found)
  Kit.SetColor(self.glow, self.found and C.found or C.rowHover)
end

function Setting:Set(value)
  if self.idle then return end
  self.setting:Set(value)
end

function Setting:Refresh()
  local s = self.setting
  self:SetShown(s:Shown())
  if not self:IsShown() then return end
  local chosen = s:Get()
  local active, reason = Setup.Combat.Active(s)
  local late = reason == "SET_AFTER_COMBAT"
  self.idle = s:Idle() or nil
  -- idle = true: pale without a line of why (what switches it off stands right above it)
  local why = type(self.idle) == "string" and self.idle or (not late and reason) or nil
  -- the search found this row: it is filled, the word in its name is gold
  self.found = Setup.Search.Found(s)
  self.label:SetText(self.found and Setup.Search.Gold(s:Name()) or s:Name())
  self:Paint()
  self.label:SetAlpha(self.idle and S.PALE or 1)
  if self.control then self.control:SetPale(self.idle ~= nil) end
  self.why:SetText(why and T[why] or "")
  self.why:SetShown(why ~= nil)
  self.late:SetShown(late)
  local changed = s.journal ~= false and s:Changed()
  self.mark:SetShown(changed)
  self.back:SetShown(changed and self:HasBack() and not self.idle)
  if self.back:IsShown() then
    local was = s:Say(s:Default())
    self.back:SetText(T.SET_BACK:format(s.kind == "slider" and was or "«" .. was .. "»"))
  end
  self:Show(chosen, reason and active or nil, late)
end

function Setting:Fit(width, narrow)
  local under = narrow or width < Setting.NARROW_UNDER
  local h = self:Place(width, under)
  if self.why:IsShown() then
    self.why:ClearAllPoints()
    self.why:SetPoint("TOPLEFT", self.frame, "TOPLEFT", Setting.LABEL_X, -h)
    self.why:SetWidth(width - Setting.LABEL_X - 6)
    h = h + math.max(WHY_H, math.ceil(self.why:GetStringHeight()) + 2)
  end
  return h
end
