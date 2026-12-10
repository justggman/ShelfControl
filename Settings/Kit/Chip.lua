-- Chip: one thing of a list shown in a line - a word, a property, a type, an item - with a small mark at
-- its right that says what a click does: «×» takes it away, an arrow opens a list.
--   Kit.Chip:New(parent, { onClick(chip) })
--   chip:Set({ text, icon, mark ("x" | "list" | nil: a click does nothing), note, max, ... })
-- What it was given is «chip.item».
local _, ns = ...
local Kit = ns.UIKit
local C = Kit.C

local Chip = ns.Class(Kit.Widget)
Kit.Chip = Chip

local H, PAD, ICON, MARK_W = 20, 6, 14, 12

function Chip:Init(parent, opts)
  Kit.Widget.Init(self, parent, "Button")
  opts = opts or {}
  local f = self.frame
  f:SetHeight(H)
  self.fill = Kit.Fill(f, C.well)
  self.border = Kit.Border(f, C.edge)
  self.icon = f:CreateTexture(nil, "ARTWORK")
  self.icon:SetSize(ICON, ICON)
  self.icon:SetPoint("LEFT", 3, 0)
  self.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  self.label = Kit.Text(f, 12, C.title)
  self.label:SetWordWrap(false)
  self.label:SetJustifyH("LEFT")
  self.cross = Kit.Text(f, 12, C.dim)
  self.cross:SetText("×")
  self.cross:SetPoint("RIGHT", -4, 1)
  self.arrow = Kit.Arrow(f)
  self.arrow:SetPoint("RIGHT", -3, 0)
  f:SetScript("OnClick", function()
    if self.item and self.item.mark and opts.onClick then ns.Safe("settings", opts.onClick, self) end
  end)
  f:SetScript("OnHide", function() if Kit.Menu.IsOpen(f) then Kit.Menu.Close() end end)
  self:OnHover(function() self:Paint() end)
  self:Tip(function() return self.item and self.item.note and self.item.text end,
           function() return self.item and self.item.note end)
end

function Chip:Set(item)
  self.item = item
  local left = PAD
  self.icon:SetShown(item.icon ~= nil)
  if item.icon then
    self.icon:SetTexture(item.icon)
    left = 3 + ICON + 4
  end
  local right = item.mark and MARK_W + 4 or PAD
  self.label:ClearAllPoints()
  self.label:SetPoint("LEFT", left, 0)
  self.label:SetWidth(0)
  self.label:SetText(item.text or "")
  local w = math.min(math.ceil(self.label:GetStringWidth()) + 1, (item.max or 220) - left - right)
  self.label:SetWidth(w)
  self.frame:SetWidth(left + w + right)
  self.cross:SetShown(item.mark == "x")
  self.arrow:SetShown(item.mark == "list")
  self:Paint()
end

function Chip:Paint()
  local hot = self.over and self.item and self.item.mark and true or false
  self.border:SetColor(hot and C.accent or C.edge)
  Kit.SetColor(self.cross, hot and C.picked or C.dim)
end
