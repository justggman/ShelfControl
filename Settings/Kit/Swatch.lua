-- Swatch: a colour and its name; a click opens the game's own colour picker.
--   Kit.Swatch:New(parent, { text, onChange(r, g, b), onPale })
local _, ns = ...
local Kit = ns.UIKit
local C, S = Kit.C, Kit.S

local Swatch = ns.Class(Kit.Widget)
Kit.Swatch = Swatch

local BOX, GAP = 16, 7

-- The game's colour picker; onChange(r, g, b) at every change, and with the old colour on Cancel.
local function PickColor(r, g, b, onChange)
  local picker = ColorPickerFrame
  if not picker then return end
  local function Changed() onChange(picker:GetColorRGB()) end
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

function Swatch:Init(parent, opts)
  Kit.Widget.Init(self, parent, "Button")
  self.onChange, self.onPale = opts.onChange, opts.onPale
  local f = self.frame
  f:SetHeight(S.CONTROL)
  self.box = CreateFrame("Frame", nil, f)
  self.box:SetSize(BOX, BOX)
  self.box:SetPoint("LEFT", 0, 0)
  self.color = Kit.Fill(self.box, { 1, 1, 1 })
  self.border = Kit.Border(self.box, C.fieldEdge)
  self.label = Kit.Text(f, 12, C.text)
  self.label:SetPoint("LEFT", BOX + GAP, 0)
  self:SetText(opts.text)
  f:SetScript("OnClick", function()
    if self.pale then
      if self.onPale then ns.Safe("settings", self.onPale, self) end
      return
    end
    local c = self.rgb
    PickColor(c[1], c[2], c[3], function(r, g, b)
      if self.onChange then ns.Safe("settings", self.onChange, r, g, b) end
    end)
  end)
  self:OnHover(function() self.border:SetColor(self.over and not self.pale and C.accent or C.fieldEdge) end)
end

function Swatch:SetText(text)
  self.label:SetText(text or "")
  self.frame:SetWidth(BOX + GAP + math.ceil(self.label:GetStringWidth()) + 2)
end

function Swatch:SetColor(c)
  self.rgb = c
  Kit.SetColor(self.color, c)
end
