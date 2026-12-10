-- Widget: what every control of the settings window is - a frame of the game («self.frame») with the
-- few things all of them do: stand somewhere, go pale, tell who listens that the pointer came or left.
local _, ns = ...
local Kit = ns.UIKit

local Widget = ns.Class()
Kit.Widget = Widget

function Widget:Init(parent, kind, template)
  self.frame = CreateFrame(kind or "Frame", nil, parent, template)
  self.frame.widget = self
end

function Widget:Point(...)
  self.frame:SetPoint(...)
  return self
end

function Widget:ClearPoints()
  self.frame:ClearAllPoints()
  return self
end

function Widget:Size(w, h)
  if w then self.frame:SetWidth(w) end
  if h then self.frame:SetHeight(h) end
  return self
end

function Widget:Width() return self.frame:GetWidth() end
function Widget:Height() return self.frame:GetHeight() end

function Widget:SetShown(on) self.frame:SetShown(on and true or false) end
function Widget:IsShown() return self.frame:IsShown() end

-- Pale: it is there and in its place, but does nothing now.
function Widget:SetPale(on)
  self.pale = on and true or false
  self.frame:SetAlpha(self.pale and Kit.S.PALE or 1)
end

-- Several parts may want to know of the pointer (the control's own look, a tooltip, the gold frame on the
-- bag): each adds itself, none takes the frame's script from another.
function Widget:OnHover(fn)
  if not self.hoverFns then
    self.hoverFns = {}
    local function Tell(over)
      self.over = over
      for _, f in ipairs(self.hoverFns) do ns.Safe("settings", f, over, self) end
    end
    self.frame:EnableMouse(true)
    self.frame:SetScript("OnEnter", function() Tell(true) end)
    self.frame:SetScript("OnLeave", function() Tell(false) end)
  end
  table.insert(self.hoverFns, fn)
  return self
end

-- The game's tooltip beside the control: a title and grey lines (either may be a function, asked when
-- the tooltip opens; no title - no tooltip).
function Widget:Tip(title, lines)
  return self:OnHover(function(over)
    if not over then return GameTooltip:Hide() end
    local t = type(title) == "function" and title(self) or title
    if not t or t == "" then return end
    GameTooltip:SetOwner(self.frame, "ANCHOR_RIGHT")
    GameTooltip:SetText(t, 1, 0.82, 0)
    local l = type(lines) == "function" and lines(self) or lines
    if type(l) == "string" then l = { l } end
    for _, s in ipairs(l or {}) do GameTooltip:AddLine(s, 0.85, 0.85, 0.85, true) end
    GameTooltip:Show()
  end)
end
