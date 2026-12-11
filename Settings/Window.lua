-- Window: the settings window itself - the header, the column of tabs and the page of the current tab.
-- It stands beside the bag (Settings\Dock.lua says where and how wide), opens the bag when it is closed
-- and closes with it. One window: Setup.window, made when first opened.
--   Setup.Open(tabId)   open (on that tab; nil: where the player left it)
--   Setup.Close()  Setup.Toggle()  Setup.IsOpen()
local _, ns = ...
local Kit, Setup = ns.UIKit, ns.Setup
local C, S = Kit.C, Kit.S

local Window = ns.Class(Kit.Widget)
Setup.Window = Window

local NAME = "ShelfControlSettings"

-- A frame's rectangle in the units of UIParent, as Dock.Place takes it.
local function RectOf(frame)
  local left, bottom, w, h = frame:GetRect()
  if not left then return nil end
  local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
  return { left * k, bottom * k, (left + w) * k, (bottom + h) * k }
end

function Window:Init()
  self.frame = CreateFrame("Frame", NAME, UIParent)
  local f = self.frame
  f.widget = self
  f:Hide()
  f:SetFrameStrata("HIGH")
  f:SetToplevel(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  if UISpecialFrames then table.insert(UISpecialFrames, NAME) end
  Kit.Gradient(f, "VERTICAL"):Set(C.bgDeep, 1, C.bg, 1)
  Kit.Border(f, C.edge)

  self.header = Setup.Header:New(f, {
    onSearch = function(text) self:Searched(text) end,
    onPipette = function() self:Pipette() end,
    onClose = function() self:Close() end,
  })
  self.header:Point("TOPLEFT", f, "TOPLEFT", 1, -1):Point("TOPRIGHT", f, "TOPRIGHT", -1, -1)
  -- the window is dragged by its header; it comes back beside the bag the next time it is opened
  local h = self.header.frame
  h:EnableMouse(true)
  h:RegisterForDrag("LeftButton")
  h:SetScript("OnDragStart", function() self.moved = true; f:StartMoving() end)
  h:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)

  self.rail = Setup.Rail:New(f, function(id) self:Picked(id) end)
  self.rail:Point("TOPLEFT", h, "BOTTOMLEFT", 0, 0):Point("BOTTOM", f, "BOTTOM", 0, 1)

  self.host = CreateFrame("Frame", nil, f)
  self.host:SetPoint("TOPLEFT", self.rail.frame, "TOPRIGHT", 0, 0)
  self.host:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)

  self.pages = {}
  f:SetScript("OnHide", function() self:Closed() end)
  self:Watch()
end

-- The bag closes - so does the window; the bank opens or closes - the window finds its place again.
function Window:Watch()
  local function Again() if self:IsShown() then self.moved = nil; self:Dock() end end
  for _, win in ipairs(ns.AllWindows()) do
    if win == ns.bag then
      win.frame:HookScript("OnHide", function() self:Close() end)
    elseif win == ns.bank then
      win.frame:HookScript("OnShow", Again)
      win.frame:HookScript("OnHide", Again)
    end
  end
end

---------------------------------------------------------------- where it stands
function Window:Dock()
  if self.moved then return end
  local bag = ns.bag and RectOf(ns.bag.frame)
  if not bag then return end
  local bank = ns.bank and ns.bank:IsShown() and RectOf(ns.bank.frame) or nil
  local at = ns.SetupDock.Place(bag, bank, UIParent:GetWidth(), UIParent:GetHeight())
  local f = self.frame
  f:ClearAllPoints()
  -- larger than its own units, so that it reads as easily as the game's own windows
  local k = ns.SetupDock.SCALE
  f:SetScale(k)
  f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at.x / k, at.top / k)
  f:SetSize(at.width / k, at.height / k)
  if self.narrow ~= at.narrow then
    self.narrow = at.narrow
    self.header:SetNarrow(at.narrow)
    self.rail:SetNarrow(at.narrow)
  end
  local page = self.cover or self.page
  if page then page:Layout() end
end

---------------------------------------------------------------- tabs
function Window:PageOf(id)
  local page = self.pages[id]
  if not page then
    page = (Setup.pageKinds[id] or Setup.Page):New(self, Setup.tabById[id])
    self.pages[id] = page
  end
  return page
end

function Window:Select(id)
  if not Setup.tabById[id] then id = Setup.FIRST_TAB end
  if self.cover then
    self.cover:SetShown(false)
    self.cover = nil
  end
  if self.page then self.page:SetShown(false) end
  self.tab, self.page = id, self:PageOf(id)
  ns.db.ui.tab = id
  self.page:SetShown(true)
  self:Refresh()
  Setup.Search.Opened(self.page)
end

-- The player clicked a tab.
function Window:Picked(id)
  Setup.Pipette.Stop(self)
  self:Select(id)
end

-- A page that is no tab's stands in place of the tab's page (the list of «Что это на сумке?», what the
-- search says when it found nothing). nil: the tab's page is back.
function Window:Cover(page)
  if self.cover and self.cover ~= page then self.cover:SetShown(false) end
  self.cover = page
  if self.page then self.page:SetShown(page == nil) end
  if page then page:SetShown(true) end
  self:Refresh()
end

-- Something the window shows changed: the page in view and the numbers on the tabs.
function Window:Refresh()
  if not self:IsShown() or not self.page then return end
  self.header:Refresh()
  local page = self.cover or self.page
  page:Refresh()
  self.rail:Show({ current = not self.cover and self.tab or nil, counts = self:Counts(), hits = self.hits })
end

-- The number on each tab; filled in by what keeps the count (Settings\Changes.lua and the like).
function Window:Counts()
  local counts = {}
  for id, fn in pairs(Setup.counters) do counts[id] = fn() end
  return counts
end

---------------------------------------------------------------- the header's buttons
function Window:Searched(text) Setup.Search.Typed(self, text) end

function Window:Pipette() Setup.Pipette.Toggle(self) end

---------------------------------------------------------------- open and close
function Window:Open(id)
  local bag = ns.bag
  if not bag then return end
  if not bag:IsShown() then bag:Open() end
  if not bag:IsShown() then return end
  self.moved = nil
  self.frame:Show()
  self:Dock()
  self:Select(id or self.tab or ns.db.ui.tab or Setup.FIRST_TAB)
end

function Window:Close() self.frame:Hide() end

function Window:Closed()
  Setup.Pipette.Stop(self)
  Setup.Search.Clear(self)
end

---------------------------------------------------------------- the one window
function Setup.IsOpen() return Setup.window ~= nil and Setup.window:IsShown() end

function Setup.Open(id)
  Setup.window = Setup.window or Window:New()
  Setup.window:Open(id)
end

function Setup.Close()
  if Setup.IsOpen() then Setup.window:Close() end
end

function Setup.Toggle()
  if Setup.IsOpen() then Setup.Close() else Setup.Open() end
end

-- Opens the tab of a setting of the catalog at its row. -> the row.
function Setup.ShowSetting(s)
  if s.group then
    Setup.GroupsPage.Show(s.group == ns.Groups.PINNED and "pinned" or "group", s.group)
  else
    Setup.Open(s.tab)
  end
  return Setup.window.page:PointAt(s.id)
end

-- A setting changed, wherever it was changed from.
function Setup.Refresh()
  if Setup.IsOpen() then Setup.window:Refresh() end
end
