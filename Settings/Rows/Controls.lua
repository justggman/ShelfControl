-- The kinds of setting rows: a slider, a tick, a choice of pictures, a list of words, a colour.
--   Rows.For(parent, id, opts)   the row of the right kind for a setting of the catalog
local _, ns = ...
local Kit, Setup, T = ns.UIKit, ns.Setup, ns.L
local C, S = Kit.C, Kit.S
local Rows = Setup.Rows
local Setting = Rows.Setting
local X, LW, CX = Setting.LABEL_X, Setting.LABEL_W, Setting.CONTROL_X

local function At(region, frame, x, y)
  region:ClearAllPoints()
  region:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
end

---------------------------------------------------------------- slider
local Slider = ns.Class(Setting)
Rows.Slider = Slider
local VALUE_W = 56

function Slider:Control(f)
  local s = self.setting
  local min, max, step = s:Limits()
  self.control = Kit.Slider:New(f, { min = min, max = max, step = step,
    onChange = function(value) self:Set(value) end })
  self.value = Kit.Text(f, 12, C.title)
  self.value:SetJustifyH("LEFT")
end

function Slider:Show(chosen)
  local s = self.setting
  self.control:SetValue(chosen)
  local was = s:Default()
  self.control:SetMark(s:Changed() and was or nil)
  self.value:SetText(s:Say(chosen))
end

function Slider:Natural() return X + 150 + 8 + VALUE_W + 70 end

function Slider:Place(width, under)
  local f = self.frame
  local y, x = 0, CX
  self.label:SetWidth(under and width - X or LW - 6)
  if under then
    -- two units lower than the other kinds: «Вернуть» stands in the line of the name and is taller than it
    At(self.label, f, X, 5)
    y, x = 19, X
  else
    At(self.label, f, X, 8)
  end
  self.control:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", x, -(y + 3))
  At(self.value, f, x + 150 + 8, y + (self.late:IsShown() and 2 or 8))
  At(self.late, f, x + 150 + 8, y + 15)
  if under then
    -- no room after the number: «Вернуть» stands in the line of the name
    local nameW = math.ceil(self.label:GetStringWidth())
    self.label:SetWidth(nameW + 2)
    self.back:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", X + nameW + 10, 0)
  else
    self.back:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", x + 150 + 8 + VALUE_W, -(y + 3))
  end
  return y + S.ROW
end

---------------------------------------------------------------- tick
local Check = ns.Class(Setting)
Rows.Check = Check

function Check:Control(f)
  self.control = Kit.Check:New(f, { onChange = function(on) self:Set(on) end })
  self.label:Hide()
  -- a few pale words after the name: when the tick shows on the bag («у открытого банка»)
  local note = self.setting.note
  if note then
    self.note = Kit.Text(f, 11, C.mute)
    self.note:SetText(T[note])
    self.note:SetPoint("LEFT", self.control.frame, "RIGHT", 6, 0)
  end
end

function Check:HasBack() return false end

function Check:Show(chosen)
  self.control:SetText(self.setting:Name())
  self.control:SetChecked(chosen)
end

function Check:Natural() return X + self.control:Width() + 8 end

function Check:Place(width)
  local f = self.frame
  local noteW = self.note and 6 + math.ceil(self.note:GetStringWidth()) or 0
  local h = self.control:Fit(width - X - noteW - 4)
  self.control:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", X, -3)
  self.late:ClearAllPoints()
  self.late:SetPoint("LEFT", self.note or self.control.frame, "RIGHT", 8, 0)
  return S.ROW - S.CONTROL + h
end

---------------------------------------------------------------- choice of pictures
local Tiles = ns.Class(Setting)
Rows.Tiles = Tiles
local TILE_GAP, NAME_H = 8, 24

function Tiles:Control(f)
  local s = self.setting
  self.tiles = {}
  local nameH = 0
  for i, choice in ipairs(s.choices) do
    local tile = Kit.Tile:New(f, { picture = choice.picture, step = s.step, picH = s.picH, text = T[choice.name],
      plate = T.SET_ACTIVE, onClick = function() self:Set(choice.value) end })
    tile.value = choice.value
    self.tiles[i] = tile
    self:Watch(tile)
    nameH = math.max(nameH, tile.nameH)
  end
  for _, tile in ipairs(self.tiles) do tile:SetNameHeight(nameH) end
end

function Tiles:Show(chosen, active)
  for _, tile in ipairs(self.tiles) do
    tile:SetState(tile.value == chosen, active ~= nil and tile.value == active)
    tile:SetPale(self.idle ~= nil)
  end
end

function Tiles:Natural() return X + #self.tiles * Kit.Tile.W + (#self.tiles - 1) * TILE_GAP end

function Tiles:Place(width)
  local f = self.frame
  local named = not self.opts.noName
  self.label:SetShown(named)
  local y = 2
  if named then
    At(self.label, f, X, 3)
    self.label:SetWidth(width - X)
    local nameW = math.ceil(self.label:GetStringWidth())
    self.label:SetWidth(nameW + 2)
    self.back:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", X + nameW + 10, 0)
    At(self.late, f, X + nameW + 8, 5)
    y = NAME_H + 4
  end
  -- the pictures that do not fit in one line go in lines of the same length (2 and 2, not 3 and 1)
  local fit = math.max(1, math.floor((width - X + TILE_GAP) / (Kit.Tile.W + TILE_GAP)))
  local per = math.ceil(#self.tiles / math.ceil(#self.tiles / fit))
  local x, rowH = X, 0
  for i, tile in ipairs(self.tiles) do
    if i > 1 and (i - 1) % per == 0 then x, y, rowH = X, y + rowH + 8, 0 end
    tile:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", x, -y)
    x, rowH = x + Kit.Tile.W + TILE_GAP, math.max(rowH, tile:Height())
  end
  y = y + rowH + 4
  -- the heading above names it: «Вернуть» and «после боя» stand under the pictures
  if not named and (self.back:IsShown() or self.late:IsShown()) then
    self.back:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", X, -y)
    At(self.late, f, X + (self.back:IsShown() and self.back:Width() + 8 or 0), y + 5)
    y = y + S.CONTROL + 2
  end
  return y
end

---------------------------------------------------------------- list of words
local Drop = ns.Class(Setting)
Rows.Drop = Drop
local DROP_W = 200

function Drop:Control(f)
  local s = self.setting
  self.control = Kit.Drop:New(f, { width = DROP_W,
    items = function()
      local items, now = {}, s:Get()
      for _, choice in ipairs(s.choices) do
        items[#items + 1] = { text = Setup.Catalog.ChoiceText(choice), value = choice.value, current = choice.value == now }
      end
      return items
    end,
    onPick = function(item) self:Set(item.value) end })
end

function Drop:Show(chosen) self.control:SetText(self.setting:Say(chosen)) end

function Drop:Natural() return CX + DROP_W + 8 end

function Drop:Place(width, under)
  local f = self.frame
  local y, x = 0, CX
  self.label:SetWidth(under and width - X or LW - 6)
  if under then
    At(self.label, f, X, 3)
    y, x = 17, X
  else
    At(self.label, f, X, 8)
  end
  self.control:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", x, -(y + 3))
  local dropW = math.min(DROP_W, width - x - 4)
  self.control:Size(dropW)
  self.late:ClearAllPoints()
  self.late:SetPoint("LEFT", self.control.frame, "RIGHT", 8, 0)
  -- beside the list when there is room, else under it
  if x + dropW + 8 + self.back:Width() <= width or not self.back:IsShown() then
    self.back:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", x + dropW + 8, -(y + 3))
    return y + S.ROW
  end
  self.back:ClearPoints():Point("TOPLEFT", f, "TOPLEFT", x, -(y + S.ROW))
  return y + S.ROW + S.CONTROL + 3
end

---------------------------------------------------------------- list of ticks
-- A list of words where any number is ticked; the value is the ticked ones, in the order of the choices.
local Checks = ns.Class(Drop)
Rows.Checks = Checks

function Checks:Control(f)
  local s = self.setting
  local function Ticked()
    local on = {}
    for _, v in ipairs(s:Get() or {}) do on[v] = true end
    return on
  end
  self.control = Kit.Drop:New(f, { width = DROP_W, checks = true,
    items = function()
      local items, on = {}, Ticked()
      for _, choice in ipairs(s.choices) do
        items[#items + 1] = { text = Setup.Catalog.ChoiceText(choice), value = choice.value, checked = on[choice.value] }
      end
      return items
    end,
    onPick = function(item)
      local on, list = Ticked(), {}
      on[item.value] = not on[item.value]
      for _, choice in ipairs(s.choices) do
        if on[choice.value] then list[#list + 1] = choice.value end
      end
      self:Set(list)
    end })
end

---------------------------------------------------------------- colour
local Color = ns.Class(Setting)
Rows.Color = Color

function Color:Control(f)
  self.control = Kit.Swatch:New(f, { onChange = function(r, g, b) self:Set({ r, g, b }) end })
  self.label:Hide()
end

function Color:HasBack() return false end

function Color:Show(chosen)
  self.control:SetText(self.setting:Name())
  self.control:SetColor(chosen)
end

function Color:Natural() return X + self.control:Width() + 8 end

function Color:Place()
  self.control:ClearPoints():Point("TOPLEFT", self.frame, "TOPLEFT", X, -3)
  return S.ROW
end

---------------------------------------------------------------- the row for a setting
local KINDS = { slider = Slider, check = Check, tiles = Tiles, drop = Drop, checks = Checks, color = Color }

function Rows.For(parent, id, opts)
  local s = Setup.Catalog.Get(id)
  return KINDS[s.kind]:New(parent, id, opts)
end
