-- Button: a button with its name on it, lighter at its top. Its name says what it does and to what.
--   Kit.Button:New(parent, { text, kind, onClick, size })
-- kind: nil - an ordinary one; "main" - the main action of a page; "quiet" - «Вернуть 37» beside a
-- setting (a faint fill, grey). SetPressed(true): it is held down while its mode is on («Что это на сумке?»).
-- A pale button stays in its place and takes the click only to say why it does nothing (opts.onPale).
local _, ns = ...
local Kit = ns.UIKit
local C, S = Kit.C, Kit.S

local Button = ns.Class(Kit.Widget)
Kit.Button = Button

local PAD = 9

function Button:Init(parent, opts)
  Kit.Widget.Init(self, parent, "Button")
  opts = opts or {}
  self.kind, self.onClick, self.onPale = opts.kind, opts.onClick, opts.onPale
  local f = self.frame
  f:SetHeight(opts.height or S.CONTROL)
  self.fill = Kit.Gradient(f, "VERTICAL")
  self.border = Kit.Border(f, C.edge)
  self.label = Kit.Text(f, opts.size or 12, C.title)
  self.label:SetPoint("CENTER")
  f:SetScript("OnClick", function()
    if self.pale then
      if self.onPale then ns.Safe("settings", self.onPale, self) end
      return
    end
    if self.onClick then ns.Safe("settings", self.onClick, self) end
  end)
  self:OnHover(function() self:Paint() end)
  self:SetText(opts.text or "")
  self:Paint()
end

-- The button is as wide as its name; «width» keeps it from being narrower.
function Button:SetText(text, width)
  self.label:SetText(text or "")
  self.frame:SetWidth(math.max(width or 0, math.ceil(self.label:GetStringWidth()) + PAD * 2))
end

function Button:SetPressed(on)
  self.pressed = on and true or false
  self:Paint()
end

function Button:SetPale(on)
  Kit.Widget.SetPale(self, on)
  self:Paint()
end

function Button:Paint()
  local hot = self.over and not self.pale
  if self.kind == "quiet" then
    self.fill:Set(C.button, hot and 1 or 0.55, hot and C.buttonHover or C.buttonTop, hot and 1 or 0.55)
    self.border:SetColor(hot and C.buttonHoverEdge or C.line)
    Kit.SetColor(self.label, hot and C.title or C.soft)
  elseif self.pressed or self.kind == "main" then
    self.fill:Set(C.buttonOn, 1, C.buttonOnTop, 1)
    self.border:SetColor(hot and C.picked or C.accent)
    Kit.SetColor(self.label, C.buttonOnText)
  else
    self.fill:Set(C.button, 1, hot and C.buttonHover or C.buttonTop, 1)
    self.border:SetColor(hot and C.buttonHoverEdge or C.edge)
    Kit.SetColor(self.label, C.title)
  end
end
