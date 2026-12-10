-- Scroll: a box whose content may be taller than it is. The content is «scroll.body» (a frame as wide as
-- the box): put things on it and say how tall they are (SetContentHeight). The wheel moves it; a thin
-- thumb at the right shows where it stands and can be dragged; both are there only when there is
-- something to scroll.
local _, ns = ...
local Kit = ns.UIKit
local C = Kit.C

local Scroll = ns.Class(Kit.Widget)
Kit.Scroll = Scroll

local STEP, THUMB_W, THUMB_MIN = 56, 4, 24
-- The room the thumb takes at the right when the content is longer than the frame.
Scroll.BAR = THUMB_W + 2

function Scroll:Init(parent)
  Kit.Widget.Init(self, parent, "ScrollFrame")
  local f = self.frame
  self.body = CreateFrame("Frame", nil, f)
  self.body:SetSize(1, 1)
  f:SetScrollChild(self.body)
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(_, delta) self:ScrollTo(self.at - delta * STEP) end)
  f:SetScript("OnSizeChanged", function(_, w)
    self.body:SetWidth(w)
    self:ScrollTo(self.at)
  end)
  self.at, self.content = 0, 1

  local thumb = CreateFrame("Button", nil, f)
  thumb:SetWidth(THUMB_W)
  Kit.Fill(thumb, C.edge)
  thumb:SetScript("OnMouseDown", function()
    local _, y = GetCursorPosition()
    local from, at = y / f:GetEffectiveScale(), self.at
    thumb:SetScript("OnUpdate", function()
      local _, now = GetCursorPosition()
      local track = f:GetHeight() - thumb:GetHeight()
      if track > 0 then self:ScrollTo(at + (from - now / f:GetEffectiveScale()) / track * self:Range()) end
    end)
  end)
  local function Drop() thumb:SetScript("OnUpdate", nil) end
  thumb:SetScript("OnMouseUp", Drop)
  thumb:SetScript("OnHide", Drop)
  self.thumb = thumb
end

-- How far the content can go up.
function Scroll:Range() return math.max(0, self.content - self.frame:GetHeight()) end

function Scroll:SetContentHeight(h)
  self.content = math.max(1, h)
  self.body:SetHeight(self.content)
  self:ScrollTo(self.at)
end

function Scroll:ScrollTo(at)
  local f, range = self.frame, self:Range()
  self.at = math.max(0, math.min(range, at or 0))
  f:SetVerticalScroll(self.at)
  self.thumb:SetShown(range > 0)
  if range > 0 then
    local h = f:GetHeight()
    local size = math.max(THUMB_MIN, h * h / self.content)
    self.thumb:SetHeight(size)
    self.thumb:ClearAllPoints()
    self.thumb:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -(h - size) * self.at / range)
  end
end

-- Brings a part of the content (from «top» down to «bottom», counted from the content's top) into view.
function Scroll:Reveal(top, bottom)
  local h = self.frame:GetHeight()
  if top < self.at then
    self:ScrollTo(top)
  elseif bottom > self.at + h then
    self:ScrollTo(bottom - h)
  end
end
