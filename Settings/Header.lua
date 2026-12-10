-- Header: the top strip of the settings window, the same on every tab - the add-on's name, «Найти
-- настройку», «Что это на сумке?» and the cross. In the narrow window only the name goes away. The strip
-- is also what the window is dragged by.
--   Setup.Header:New(parent, { onSearch(text), onPipette(), onClose() })
local _, ns = ...
local Kit, Setup, T = ns.UIKit, ns.Setup, ns.L
local C, S = Kit.C, Kit.S

local Header = ns.Class(Kit.Widget)
Setup.Header = Header

local SEARCH_W, SEARCH_NARROW = 200, 122

-- The cross: a small square with «×», gold under the pointer.
local function Cross(parent, onClick)
  local b = Kit.Widget:New(parent, "Button")
  b:Size(22, 22)
  Kit.Gradient(b.frame, "VERTICAL"):Set(C.button, 1, C.buttonTop, 1)
  local border = Kit.Border(b.frame, C.closeEdge)
  local x = Kit.Text(b.frame, 16, C.dim)
  x:SetPoint("CENTER", 0, 1)
  x:SetText("\195\151")   -- «×»
  b:OnHover(function(over)
    border:SetColor(over and C.buttonHoverEdge or C.closeEdge)
    Kit.SetColor(x, over and C.title or C.dim)
  end)
  b.frame:SetScript("OnClick", onClick)
  return b
end

function Header:Init(parent, on)
  Kit.Widget.Init(self, parent)
  local f = self.frame
  f:SetHeight(S.HEADER)
  Kit.Gradient(f, "VERTICAL"):Set(C.header, 1, C.headerTop, 1)
  Kit.EdgeLine(f, "BOTTOM", C.headerLine)
  self.title = Kit.Text(f, 17, C.picked)
  self.title:SetText(T.NAME)
  self.close = Cross(f, function() on.onClose() end)
  self.pipette = Kit.Button:New(f, { text = T.SET_PIPETTE, onClick = function() on.onPipette() end })
  self.pipette:Tip(function() return self.pipette.pale and T.SET_AFTER_COMBAT or nil end)
  self.search = Kit.Field:New(f, { hint = T.SET_SEARCH, search = true, max = 40, onTyped = on.onSearch })
  self:SetNarrow(false)
end

function Header:SetNarrow(narrow)
  local f = self.frame
  local pad, gap = narrow and 5 or 8, narrow and 6 or 8
  self.title:SetShown(not narrow)
  self.title:ClearAllPoints()
  self.title:SetPoint("LEFT", f, "LEFT", 14, 0)
  self.close:ClearPoints():Point("RIGHT", f, "RIGHT", -pad, 0)
  self.pipette:ClearPoints():Point("RIGHT", self.close.frame, "LEFT", -gap, 0)
  self.search:ClearPoints()
  if narrow then
    -- the box takes what the two buttons leave, up to its width of the mock-up
    self.search:Point("LEFT", f, "LEFT", pad, 0)
    self.search:Point("RIGHT", self.pipette.frame, "LEFT", -gap, 0)
  else
    self.search:Size(SEARCH_W):Point("RIGHT", self.pipette.frame, "LEFT", -gap, 0)
  end
end

-- «Что это на сумке?» stays pressed while the player is choosing a part of the bag.
function Header:SetPipette(on) self.pipette:SetPressed(on) end

-- In a fight the bag's cells must go on working: nothing may lie over them.
function Header:Refresh() self.pipette:SetPale(Setup.Combat.On()) end

function Header:SearchText() return self.search:Text() end
function Header:ClearSearch() self.search:SetText("") end
