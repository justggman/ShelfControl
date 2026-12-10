-- Pipette: «Что это на сумке?» of the header. While it is on, every part of the bag has its number, the
-- window lists the same parts (Settings\Pages\Parts.lua), and a click on a part of the bag opens the
-- page where that part is set up - at the row of its setting, outlined in gold for two seconds.
--   Pipette.Toggle(window)   Pipette.Stop(window)   Pipette.On()
--   Pipette.PARTS            the parts, in the order of their numbers
--   Pipette.At(win)          -> the part under the pointer in a bag window, its frame
--   Pipette.Pick(id, frame, win)    the player chose a part (frame: what was clicked on the bag, if anything)
-- A sheet lies over each bag window and takes the clicks, so a fight switches the mode off (the cells
-- must go on working) and it cannot be switched on in one.
local _, ns = ...
local Kit, Setup = ns.UIKit, ns.Setup
local T, G = ns.L, ns.Groups
local C = Kit.C

local Pipette = {}
Setup.Pipette = Pipette

-- tab: where a click leads; setting: the row that is pointed at there; light: what the bag outlines for
-- the part (Settings\Highlight.lua).
Pipette.PARTS = {
  { id = "pins", name = "SET_PINS", tab = "window", setting = "pins", light = "pins" },
  { id = "header", name = "SET_PART_HEADER", tab = "view", setting = "headerStyle", light = "headers" },
  { id = "group", name = "SET_PART_GROUP", tab = "groups", light = "groups" },
  { id = "item", name = "SET_PART_ITEM", tab = "sorting", light = "cells" },
  { id = "plus", name = "SET_PART_PLUS", tab = "cells", setting = "reserve", light = "plus" },
  { id = "free", name = "SET_PART_FREE", tab = "cells", setting = "emptyPlace", light = "free" },
  { id = "money", name = "SET_PART_MONEY", tab = "window", setting = "footerMoney", light = "money" },
  { id = "window", name = "SET_PART_WINDOW", tab = "window", setting = "bgOpacity", light = "window" },
}
local byId = {}
for i, part in ipairs(Pipette.PARTS) do
  part.n = i
  byId[part.id] = part
end

local on              -- the settings window while the mode is on
local sheets = {}     -- bag window -> its sheet
local keys            -- takes Esc while the mode is on
local LEVEL = 70      -- above the cells, the outlines of a setting and the sheets of «Сортировка»
local BADGE = 14
local GLOW = 2        -- seconds the bag stays outlined after a click

---------------------------------------------------------------- what is where
local function Plus(c) return c.data ~= nil and (c.data.kind == "reserve" or c.data.kind == "swap") end

local function First(list, fits)
  for _, f in ipairs(list or {}) do
    if f:IsShown() and (not fits or fits(f)) then return f end
  end
end

local function Under(list, fits)
  return First(list, function(f) return f:IsMouseOver() and (not fits or fits(f)) end)
end

function Pipette.At(win)
  if not win.frame:IsMouseOver() then return nil end
  local pins = win.pinsFrame
  if pins and pins:IsShown() and pins:IsMouseOver() then
    -- the free slots may stand in the row of «Под рукой»: they are still the free slots
    local free = Under(win.cells, function(c) return c.data ~= nil and c.data.kind == "empty" end)
    if free then return "free", free end
    return "pins", pins
  end
  local holder = Under(win.pool, function(h) return h.cell ~= nil end)
  if holder then return "item", holder end
  local cell = Under(win.cells, function(c) return c.data ~= nil end)
  if cell then return Plus(cell) and "plus" or "free", cell end
  local label = Under(win.labels)
  if label then return label.group and "group" or "free", label end
  if win.emptyName and win.emptyName:IsShown() and win.emptyName:IsMouseOver() then return "free", win.emptyName end
  local header = Under(win.headers, function(h) return h.sec ~= nil end)
  if header then return "header", header end
  if win.footer and win.footer:IsShown() and win.footer:IsMouseOver() then return "money", win.footer end
  return "window", win.frame
end

-- Where the number of a part stands in a window: the frame, the badge's point, the frame's point, x, y.
-- The numbers stand beside their parts, in the window's margin where there is one, and never on each other.
local function Places(win)
  local pins = win.pinsFrame
  local function Loose(f) return f:GetParent() ~= pins end
  local label = First(win.labels, function(l) return l.group ~= nil end)
  local name = label and (label.tag and label.tagText or label.text)
  local free = First(win.cells, function(c) return c.data ~= nil and c.data.kind == "empty" end)
  return {
    pins = { First({ pins }), "RIGHT", "LEFT", -3, 0 },
    header = { First(win.headers, function(h) return h.sec ~= nil end), "RIGHT", "LEFT", -1, 0 },
    group = { label, "LEFT", "LEFT", (name and name:GetStringWidth() or 0) + 6, 0 },
    item = { First(win.pool, function(h) return h.cell ~= nil and Loose(h) end), "CENTER", "BOTTOMLEFT", 0, 2 },
    plus = { First(win.cells, function(c) return Plus(c) and Loose(c) end), "CENTER", "TOPLEFT", 0, 0 },
    free = { free or First({ win.emptyName }), "CENTER", "TOPLEFT", 0, 0 },
    money = { First({ win.footer }), "LEFT", "LEFT", 8, 0 },
    window = { win.frame, "RIGHT", "RIGHT", -2, 0 },
  }
end

---------------------------------------------------------------- the sheet over a bag window
local function Badge(sheet, n)
  local b = CreateFrame("Frame", nil, sheet)
  b:SetSize(BADGE, BADGE)
  b:SetFrameLevel(sheet:GetFrameLevel() + 2)
  Kit.Fill(b, C.accent)
  local text = Kit.Text(b, 11, C.dark)
  text:SetPoint("CENTER")
  text:SetText(n)
  return b
end

local function Tooltip(sheet, id, frame, win)
  local part = byId[id]
  local hit = id == "item" and Setup.Picker.HitOf(win, frame) or nil
  if hit then
    GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(hit.stack and hit.stack.link or ("item:" .. hit.itemID))
    GameTooltip:AddLine(T.SET_PIPETTE_ITEM, 0.1, 1, 0.1)
  else
    GameTooltip:SetOwner(sheet, "ANCHOR_CURSOR")
    GameTooltip:SetText(T[part.name], 1, 0.82, 0)
    GameTooltip:AddLine(T.SET_PIPETTE_GO:format(T[Setup.tabById[part.tab].name]), 0.1, 1, 0.1)
  end
  GameTooltip:Show()
end

local function NewSheet(win)
  local f = CreateFrame("Button", nil, win.frame)
  f:SetAllPoints(win.frame)
  f:SetFrameLevel(win.frame:GetFrameLevel() + LEVEL)
  f:RegisterForClicks("LeftButtonUp")
  f.veil = true      -- it covers the window on purpose
  f.badges = {}
  for i in ipairs(Pipette.PARTS) do f.badges[i] = Badge(f, i) end
  f.ring = CreateFrame("Frame", nil, f)
  Kit.Border(f.ring, C.accent, 2, "OVERLAY")
  f.ring:Hide()
  f:SetScript("OnClick", function()
    local id, frame = Pipette.At(win)
    if id then ns.Safe("settings", Pipette.Pick, id, frame, win) end
  end)
  -- the outline and the tooltip follow the pointer from part to part
  f:SetScript("OnUpdate", function(sheet)
    local id, frame
    if sheet:IsMouseOver() then id, frame = Pipette.At(win) end
    if frame == sheet.at then return end
    sheet.at = frame
    sheet.ring:SetShown(frame ~= nil)
    if not frame then return GameTooltip:Hide() end
    sheet.ring:ClearAllPoints()
    sheet.ring:SetAllPoints(frame)
    ns.Safe("settings", Tooltip, sheet, id, frame, win)
  end)
  f:SetScript("OnEnter", function() if SetCursor then SetCursor("INSPECT_CURSOR") end end)
  f:SetScript("OnLeave", function() if ResetCursor then ResetCursor() end end)
  f:SetScript("OnHide", function(sheet)
    if sheet.at then GameTooltip:Hide() end
    sheet.at = nil
    sheet.ring:Hide()
  end)
  f:Hide()
  return f
end

-- Puts the numbers on the parts a window shows now.
local function Mark(win)
  local sheet = sheets[win]
  if not sheet then return end
  local places = Places(win)
  for i, part in ipairs(Pipette.PARTS) do
    local badge, place = sheet.badges[i], places[part.id]
    local frame = place[1]
    badge:SetShown(frame ~= nil)
    if frame then
      badge:ClearAllPoints()
      badge:SetPoint(place[2], frame, place[3], place[4], place[5])
    end
  end
end

local function Lay()
  for _, win in ipairs(ns.AllWindows()) do
    if on and not sheets[win] then sheets[win] = NewSheet(win) end
    local sheet = sheets[win]
    if sheet then
      sheet:SetShown(on ~= nil)
      if on then Mark(win) end
    end
  end
end

-- Esc leaves the mode and nothing else: the window and the bag stay open.
local function Keys()
  if keys then return keys end
  keys = CreateFrame("Frame", nil, UIParent)
  keys:Hide()
  keys:EnableKeyboard(true)
  keys:SetScript("OnKeyDown", function(self, key)
    local mine = key == "ESCAPE"
    if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(not mine) end
    if mine and on then Pipette.Stop(on) end
  end)
  return keys
end

---------------------------------------------------------------- on and off
function Pipette.On() return on ~= nil end

function Pipette.Start(window)
  if on or Setup.Combat.On() then return end
  on = window
  window.header:SetPipette(true)
  window.parts = window.parts or Setup.PartsPage:New(window)
  Lay()
  Keys():Show()
  window:Cover(window.parts)
end

function Pipette.Stop(window)
  if not on or on ~= window then return end
  on = nil
  Lay()
  Keys():Hide()
  Setup.Highlight.Clear()
  window.header:SetPipette(false)
  window:Cover(Setup.Search.Cover(window))
end

function Pipette.Toggle(window)
  if on then Pipette.Stop(window) else Pipette.Start(window) end
end

-- The numbers of a window, by the part's id: the frame of each that is shown (the stand reads it).
function Pipette.Badges(win)
  local list = {}
  local sheet = sheets[win]
  for i, part in ipairs(Pipette.PARTS) do
    if sheet and sheet:IsShown() and sheet.badges[i]:IsShown() then list[part.id] = sheet.badges[i] end
  end
  return list
end

---------------------------------------------------------------- a part was chosen
-- The setting of a part: in the bank's window the bank's own, when the bank has one and it is in use.
local function SettingOf(part, win)
  if not part.setting then return nil end
  local own = win == ns.bank and Setup.Catalog.Get("bank." .. part.setting) or nil
  if own and own:Shown() and not own:Idle() then return own end
  return Setup.Catalog.Get(part.setting)
end

local glowing
-- The bag shows what the setting changes, as it does under the pointer on its row.
local function Glow(s, row)
  if not s.part then return end
  Setup.Highlight.Show(s.part, s.sub, s.win)
  glowing = s
  C_Timer.After(GLOW, function()
    if glowing ~= s then return end
    glowing = nil
    if not (row and row.hot) then Setup.Highlight.Clear() end
  end)
end

function Pipette.Pick(id, frame, win)
  local part = byId[id]
  if not part then return end
  local window = on or Setup.window
  if window then Pipette.Stop(window) end
  win = win or ns.bag
  if id == "item" and frame then
    local hit = Setup.Picker.HitOf(win, frame)
    if hit then
      return Setup.SortingPage.Show({ item = hit.itemID, key = hit.stack and hit.stack.key, bank = win ~= ns.bag })
    end
  elseif id == "group" and frame and frame.group and G.IsGroup(frame.group) then
    return Setup.GroupsPage.Show("group", frame.group)
  end
  local s = SettingOf(part, win)
  if not s then return Setup.Open(part.tab) end
  Glow(s, Setup.ShowSetting(s))
end

ns.On("PLAYER_REGEN_DISABLED", function()
  if on then Pipette.Stop(on) end
end)

-- A window was laid out anew: the numbers go to where the parts are now.
ns.OnStart(function()
  for _, win in ipairs(ns.AllWindows()) do
    local draw = win.Draw
    win.Draw = function(self, ...)
      draw(self, ...)
      if on then ns.Safe("settings", Mark, self) end
    end
  end
end)
