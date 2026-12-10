-- Rail: the column of tabs at the left of the settings window. A tab is a picture and a name; the open one
-- has a gold bar at its left and a gold glow that fades to the right. A number at its right: the player's
-- own changes on that page, or, while a search goes on, how many settings it found there (on a gold plate; a tab with none
-- goes pale). In the narrow window only the pictures stay, and a tab says its name under the pointer.
local _, ns = ...
local Kit, Setup, T = ns.UIKit, ns.Setup, ns.L
local C, S = Kit.C, Kit.S

---------------------------------------------------------------- one tab
local Tab = ns.Class(Kit.Widget)

local PICTURE_W, PICTURE_H = 32, 24

function Tab:Init(parent, tab, onPick)
  Kit.Widget.Init(self, parent, "Button")
  self.tab = tab
  local f = self.frame
  f:SetHeight(S.TAB)
  self.fill = Kit.Gradient(f, "HORIZONTAL")
  self.bar = Kit.Rect(f, 0, 0, 3, S.TAB, C.picked)
  self.picture = Kit.Picture:New(f, { w = PICTURE_W + 2, h = PICTURE_H + 2, spec = tab.picture, step = 5 })
  self.name = Kit.Text(f, 14, C.soft)
  self.name:SetText(T[tab.name])
  self.badge = CreateFrame("Frame", nil, f)
  self.badge:SetFrameLevel(f:GetFrameLevel() + 3)
  self.badge.fill = Kit.Fill(self.badge, C.accent)
  self.badge.text = Kit.Text(self.badge, 12, C.accent)
  self.badge.text:SetPoint("CENTER")
  f:SetScript("OnClick", function() onPick(tab.id) end)
  self:OnHover(function() self:Paint() end)
  self:Tip(function() return self.narrow and T[tab.name] or nil end)
  self:SetNarrow(false)
end

function Tab:SetNarrow(narrow)
  self.narrow = narrow
  local f = self.frame
  self.name:SetShown(not narrow)
  self.picture:ClearPoints()
  self.badge:ClearAllPoints()
  if narrow then
    self.picture:Point("CENTER", f, "CENTER", 1, 0)
    self.badge:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
  else
    self.picture:Point("LEFT", f, "LEFT", 9, 0)
    self.name:SetPoint("LEFT", self.picture.frame, "RIGHT", 8, 0)
    self.badge:SetPoint("RIGHT", f, "RIGHT", -8, 0)
  end
  self:Paint()
end

-- current: this is the open page; count: the player's changes here; hits: nil (no search), else how many
-- settings the search found here.
function Tab:Set(current, count, hits)
  self.current, self.count, self.hits = current, count or 0, hits
  self:Paint()
end

function Tab:Paint()
  local searching = self.hits ~= nil
  local none = searching and self.hits == 0
  self.frame:SetAlpha(none and S.PALE or 1)
  self.bar:SetShown(self.current)
  self.fill:SetShown(self.current or self.over)
  if self.current then
    self.fill:Set(C.glow, 0.75, C.glow, 0.06)
  else
    self.fill:Set(C.tabHover, 1, C.tabHover, 1)
  end
  Kit.SetColor(self.name, self.current and C.picked or C.soft)
  local n = searching and self.hits or self.count or 0
  local badge = self.badge
  badge:SetShown(n > 0)
  if n > 0 then
    badge.text:SetText(n)
    badge.fill:SetShown(searching)
    Kit.SetColor(badge.text, searching and C.dark or C.accent)
    badge:SetSize(math.ceil(badge.text:GetStringWidth()) + (self.narrow and 4 or 8), self.narrow and 14 or 15)
  end
end

---------------------------------------------------------------- the column
local Rail = ns.Class(Kit.Widget)
Setup.Rail = Rail

-- onPick(id): the player clicked a tab.
function Rail:Init(parent, onPick)
  Kit.Widget.Init(self, parent)
  Kit.Fill(self.frame, C.rail)
  Kit.EdgeLine(self.frame, "RIGHT", C.line)
  self.tabs = {}
  for i, tab in ipairs(Setup.TABS) do
    local t = Tab:New(self.frame, tab, onPick)
    t:Point("TOPLEFT", self.frame, "TOPLEFT", 0, -(6 + (i - 1) * S.TAB))
    t:Point("RIGHT", self.frame, "RIGHT", -1, 0)
    self.tabs[tab.id] = t
  end
end

function Rail:SetNarrow(narrow)
  self.frame:SetWidth(narrow and S.RAIL_NARROW or S.RAIL)
  for _, t in pairs(self.tabs) do t:SetNarrow(narrow) end
end

-- state: { current = id, counts = { id = n }, hits = nil or { id = n } }
function Rail:Show(state)
  for id, t in pairs(self.tabs) do
    t:Set(id == state.current, state.counts and state.counts[id], state.hits and (state.hits[id] or 0) or nil)
  end
end
