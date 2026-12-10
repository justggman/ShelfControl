-- Tile: one choice of a picture-choice - a small drawing of what the bag will look like and its name
-- under it. The chosen one has a gold frame. In a fight a choice waits: the chosen tile keeps its frame
-- and the tile whose look the bag still has wears the plate «действует».
--   Kit.Tile:New(parent, { picture, step, picH, text, plate, onClick })
--   tile.nameH                    how tall its name is (one line or two)
--   tile:SetState(on, plate)      on: it is the chosen one; plate: it wears the plate
local _, ns = ...
local Kit = ns.UIKit
local C = Kit.C

local Tile = ns.Class(Kit.Widget)
Kit.Tile = Tile

Tile.W, Tile.PIC_W = 92, 88

function Tile:Init(parent, opts)
  Kit.Widget.Init(self, parent, "Button")
  self.onClick, self.onPale = opts.onClick, opts.onPale
  local f = self.frame
  local picH = opts.picH or 50
  self.picture = Kit.Picture:New(f, { w = Tile.PIC_W, h = picH, spec = opts.picture, step = opts.step or 8 })
  self.picture:Point("TOP", f, "TOP", 0, -1)
  self.picture.frame:EnableMouse(false)
  self.ring = Kit.Border(self.picture.frame, C.accent, 2, "OVERLAY", 6)
  self.label = Kit.Text(f, 11, C.tileText)
  self.label:SetWordWrap(true)
  self.label:SetJustifyH("CENTER")
  self.label:SetJustifyV("TOP")
  self.label:SetWidth(Tile.W)
  self.label:SetPoint("TOP", f, "TOP", 0, -(picH + 4))
  self.label:SetText(opts.text or "")
  self.nameH = math.ceil(self.label:GetStringHeight())
  f:SetSize(Tile.W, picH + 4 + self.nameH)

  -- the plate stands on the picture's top edge
  local plate = CreateFrame("Frame", nil, f)
  plate:SetFrameLevel(f:GetFrameLevel() + 3)
  plate:SetHeight(12)
  plate:SetPoint("CENTER", f, "TOP", 0, -1)
  Kit.Fill(plate, C.active)
  local text = Kit.Text(plate, 11, C.activeText)
  text:SetPoint("CENTER", 0, 0)
  text:SetText(opts.plate or "")
  plate:SetWidth(math.ceil(text:GetStringWidth()) + 10)
  plate:Hide()
  self.plate = plate

  f:SetScript("OnClick", function()
    if self.pale then
      if self.onPale then ns.Safe("settings", self.onPale, self) end
      return
    end
    if self.onClick then ns.Safe("settings", self.onClick, self) end
  end)
  self:OnHover(function() self:Paint() end)
  self:Paint()
end

-- Rows of tiles are level when every tile is as tall as the tallest name.
function Tile:SetNameHeight(h)
  self.frame:SetHeight(self.picture:Height() + 4 + h)
end

function Tile:SetState(on, plate)
  self.on = on and true or false
  self.plate:SetShown(plate and true or false)
  self:Paint()
end

function Tile:SetPale(on)
  Kit.Widget.SetPale(self, on)
  self:Paint()
end

function Tile:Paint()
  local hot = self.over and not self.pale
  self.ring:SetShown(self.on)
  if self.picture.border then self.picture.border:SetColor(hot and C.buttonHoverEdge or C.line) end
  Kit.SetColor(self.label, self.on and C.picked or (hot and C.title or C.tileText))
end
