-- Drop: a choice from a list of words - the one in use and an arrow; a click opens the list (Menu).
--   Kit.Drop:New(parent, { width, items (see Menu), onPick(item), checks, search, onPale })
local _, ns = ...
local Kit = ns.UIKit
local C, S = Kit.C, Kit.S

local Drop = ns.Class(Kit.Widget)
Kit.Drop = Drop

-- A small arrow of the game's own, pointing down (or right: «side»).
function Kit.Arrow(frame, side)
  local t = frame:CreateTexture(nil, "OVERLAY")
  t:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
  t:SetSize(10, 10)
  t:SetVertexColor(C.accent[1], C.accent[2], C.accent[3])
  function t:Turn(down) self:SetRotation(down and -math.pi / 2 or 0) end
  t:Turn(not side)
  return t
end

function Drop:Init(parent, opts)
  Kit.Widget.Init(self, parent, "Button")
  self.opts = opts
  local f = self.frame
  f:SetSize(opts.width or 170, S.CONTROL)
  Kit.Fill(f, C.well)
  self.border = Kit.Border(f, C.headerLine)
  self.label = Kit.Text(f, 12, C.text)
  self.label:SetPoint("LEFT", 7, 0)
  self.label:SetWordWrap(false)
  self.label:SetJustifyH("LEFT")
  self.label:SetWidth((opts.width or 170) - 27)
  self.arrow = Kit.Arrow(f)
  self.arrow:SetPoint("RIGHT", -6, 0)
  f:SetScript("OnClick", function()
    if self.pale then
      if opts.onPale then ns.Safe("settings", opts.onPale, self) end
      return
    end
    Kit.Menu.Open(f, { items = opts.items, onPick = opts.onPick, checks = opts.checks, search = opts.search,
                       width = opts.menuWidth, onClose = function() self:Paint() end })
    self:Paint()
  end)
  f:SetScript("OnHide", function() if Kit.Menu.IsOpen(f) then Kit.Menu.Close() end end)
  self:OnHover(function() self:Paint() end)
  self:Paint()
end

function Drop:Size(w, h)
  Kit.Widget.Size(self, w, h)
  if w then self.label:SetWidth(w - 27) end
  return self
end

function Drop:SetText(text) self.label:SetText(text or "") end

function Drop:SetPale(on)
  Kit.Widget.SetPale(self, on)
  self:Paint()
end

function Drop:Paint()
  local open = Kit.Menu.IsOpen(self.frame)
  self.border:SetColor((open or (self.over and not self.pale)) and C.accent or C.headerLine)
end
