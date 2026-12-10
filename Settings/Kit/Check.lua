-- Check: a small box with a tick and the words beside it; a click anywhere on either flips it.
--   Kit.Check:New(parent, { text, onChange(on), onPale })
--   check:Fit(width) -> height      no wider than width: longer words go on to the next line
local _, ns = ...
local Kit = ns.UIKit
local C, S = Kit.C, Kit.S

local Check = ns.Class(Kit.Widget)
Kit.Check = Check

local BOX, GAP = 14, 7

function Check:Init(parent, opts)
  Kit.Widget.Init(self, parent, "Button")
  opts = opts or {}
  self.onChange, self.onPale = opts.onChange, opts.onPale
  local f = self.frame
  f:SetHeight(S.CONTROL)
  self.box = CreateFrame("Frame", nil, f)
  self.box:SetSize(BOX, BOX)
  self.box:SetPoint("LEFT", 0, 0)
  Kit.Fill(self.box, C.well)
  self.border = Kit.Border(self.box, C.fieldEdge)
  self.tick = self.box:CreateTexture(nil, "OVERLAY")
  self.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
  self.tick:SetPoint("CENTER", 0, 0)
  self.tick:SetSize(BOX + 6, BOX + 6)
  self.tick:SetVertexColor(C.picked[1], C.picked[2], C.picked[3])
  self.label = Kit.Text(f, 12, C.text)
  self.label:SetPoint("LEFT", BOX + GAP, 0)
  f:SetScript("OnClick", function()
    if self.pale then
      if self.onPale then ns.Safe("settings", self.onPale, self) end
      return
    end
    self:SetChecked(not self.on)
    if self.onChange then ns.Safe("settings", self.onChange, self.on) end
  end)
  self:OnHover(function() self:Paint() end)
  self:SetText(opts.text or "")
  self:SetChecked(false)
end

function Check:SetText(text)
  self.label:SetWidth(0)
  self.label:SetText(text or "")
  self.frame:SetSize(BOX + GAP + math.ceil(self.label:GetStringWidth()) + 2, S.CONTROL)
end

function Check:Fit(width)
  self.label:SetWidth(0)
  local w = math.min(math.ceil(self.label:GetStringWidth()), width - BOX - GAP - 2)
  self.label:SetWidth(w)
  self.label:SetWordWrap(true)
  local textH = math.ceil(self.label:GetStringHeight())
  self.label:SetHeight(textH)
  local h = math.max(S.CONTROL, textH)
  self.frame:SetSize(BOX + GAP + w + 2, h)
  return h
end

function Check:SetChecked(on)
  self.on = on and true or false
  self.tick:SetShown(self.on)
  self:Paint()
end

function Check:SetPale(on)
  Kit.Widget.SetPale(self, on)
  self:Paint()
end

function Check:Paint()
  local hot = self.over and not self.pale
  self.border:SetColor(hot and C.accent or C.fieldEdge)
  Kit.SetColor(self.label, hot and C.title or C.text)
end
