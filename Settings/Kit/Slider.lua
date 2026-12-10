-- Slider: a number picked by dragging. A thin track, the part up to the thumb filled, a small tick where
-- «как было изначально» is.
--   Kit.Slider:New(parent, { min, max, step, onChange(value, held) })
-- onChange is told at every step while the thumb is dragged (held = true) and once more when it is let go.
local _, ns = ...
local Kit = ns.UIKit
local C = Kit.C

local Slider = ns.Class(Kit.Widget)
Kit.Slider = Slider

local W, H, TRACK, THUMB_W, THUMB_H = 150, 22, 4, 8, 14

function Slider:Init(parent, opts)
  Kit.Widget.Init(self, parent, "Button")
  self.min, self.max, self.step, self.onChange = opts.min, opts.max, opts.step or 1, opts.onChange
  self.value = self.min
  local f = self.frame
  f:SetSize(W, H)
  self.track = Kit.Rect(f, 0, (H - TRACK) / 2, W, TRACK, C.line, "ARTWORK", 0)
  self.fill = Kit.Rect(f, 0, (H - TRACK) / 2, 1, TRACK, C.slide, "ARTWORK", 1)
  self.tick = Kit.Rect(f, 0, (H - TRACK) / 2 - 3, 2, 6, C.tick, "ARTWORK", 2)
  self.tick:Hide()
  self.thumb = Kit.Rect(f, 0, (H - THUMB_H) / 2, THUMB_W, THUMB_H, C.accent, "OVERLAY", 1)
  self.glow = Kit.Rect(f, 0, (H - THUMB_H) / 2 - 1, THUMB_W + 2, THUMB_H + 2, C.accent, "OVERLAY", 0)
  self.glow:Hide()

  f:SetScript("OnMouseDown", function()
    if self.pale then return end
    self.held = true
    self:Follow()
    f:SetScript("OnUpdate", function() self:Follow() end)
    self:Paint()
  end)
  local function Drop()
    if not self.held then return end
    self.held = false
    f:SetScript("OnUpdate", nil)
    self:Paint()
    if self.onChange then ns.Safe("settings", self.onChange, self.value, false) end
  end
  f:SetScript("OnMouseUp", Drop)
  f:SetScript("OnHide", Drop)
  self:Paint()
end

function Slider:Snap(v)
  v = self.min + math.floor((v - self.min) / self.step + 0.5) * self.step
  return math.max(self.min, math.min(self.max, v))
end

function Slider:XOf(v)
  local span = self.max - self.min
  return span > 0 and (v - self.min) / span * (W - THUMB_W) or 0
end

-- The thumb goes where the pointer is.
function Slider:Follow()
  local f = self.frame
  local x = GetCursorPosition() / f:GetEffectiveScale() - (f:GetLeft() or 0) - THUMB_W / 2
  local v = self:Snap(self.min + x / (W - THUMB_W) * (self.max - self.min))
  if math.abs(v - self.value) > 0.0001 then
    self:SetValue(v)
    if self.onChange then ns.Safe("settings", self.onChange, v, true) end
  end
end

function Slider:SetValue(v)
  self.value = self:Snap(v)
  local x = self:XOf(self.value)
  self.thumb:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -(H - THUMB_H) / 2)
  self.glow:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x - 1, -(H - THUMB_H) / 2 + 1)
  self.fill:SetWidth(math.max(1, x + THUMB_W / 2))
end

-- The tick of «как было изначально» (nil: no tick).
function Slider:SetMark(v)
  self.tick:SetShown(v ~= nil)
  if v then self.tick:SetPoint("TOPLEFT", self.frame, "TOPLEFT", self:XOf(self:Snap(v)) + THUMB_W / 2 - 1, -((H - TRACK) / 2 - 3)) end
end

function Slider:SetPale(on)
  Kit.Widget.SetPale(self, on)
  self:Paint()
end

function Slider:Paint()
  Kit.SetColor(self.fill, self.held and C.slideHeld or C.slide)
  Kit.SetColor(self.thumb, self.held and C.buttonOnText or C.accent)
  self.glow:SetShown(self.held and true or false)
end
