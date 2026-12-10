-- What the window shows while «Что это на сумке?» is on: the parts of the bag under the numbers they
-- have on the bag, each with the tab it is set up on. A line under the pointer outlines its part on the
-- bag; a click on it goes where a click on the part would.
local _, ns = ...
local Kit, Setup, T = ns.UIKit, ns.Setup, ns.L
local C, S = Kit.C, Kit.S

---------------------------------------------------------------- one part
local Line = ns.Class(Kit.Widget)

local BADGE, NAME_X = 14, 34

function Line:Init(parent, part)
  Kit.Widget.Init(self, parent, "Button")
  self.part = part
  local f = self.frame
  f:SetHeight(S.ROW)
  self.glow = Kit.Fill(f, C.rowHover, "BACKGROUND")
  self.glow:Hide()
  Kit.EdgeLine(f, "BOTTOM", C.line)
  Kit.Rect(f, 8, (S.ROW - BADGE) / 2, BADGE, BADGE, C.accent, "ARTWORK")
  self.number = Kit.Text(f, 11, C.dark, "OVERLAY")
  self.number:SetPoint("CENTER", f, "TOPLEFT", 8 + BADGE / 2, -S.ROW / 2)
  self.number:SetText(part.n)
  self.name = Kit.Text(f, 12, C.text)
  self.name:SetPoint("LEFT", f, "LEFT", NAME_X, 0)
  self.tab = Kit.Text(f, 12, C.dim)
  self.tab:SetPoint("RIGHT", f, "RIGHT", -6, 0)
  f:SetScript("OnClick", function() ns.Safe("settings", Setup.Pipette.Pick, part.id) end)
  self:OnHover(function(over)
    self.glow:SetShown(over)
    Kit.SetColor(self.tab, over and C.picked or C.dim)
    if over then Setup.Highlight.Show(part.light) else Setup.Highlight.Clear() end
  end)
end

function Line:Refresh()
  self.name:SetText(T[self.part.name])
  self.tab:SetText(T.SET_PART_TAB:format(T[Setup.tabById[self.part.tab].name]))
end

---------------------------------------------------------------- the page
local Parts = ns.Class(Setup.Page)
Setup.PartsPage = Parts

function Parts:Title() return T.SET_PIPETTE end

function Parts:Action()
  return { text = T.SET_PIPETTE_EXIT, onClick = function() Setup.Pipette.Stop(self.window) end }
end

function Parts:Build()
  self.lines = {}
  for i, part in ipairs(Setup.Pipette.PARTS) do
    self.lines[i] = self:Add(Line:New(self:Body(), part))
  end
end
