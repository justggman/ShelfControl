-- Live: the settings mode on the bag itself. While it is on, a plain frame over the bag takes every hover
-- and click and only picks a part of the bag; the panel beside the bag (Settings\LivePanel.lua) shows that
-- part's settings (Settings\LiveParts.lua). Items do nothing in the mode.
-- At a banker the bank is set up the same way: the window being set up is Live.Win() («the bag» below
-- reads as that window), the other one only takes the click that goes over to it.
-- In a fight the mode stays; what cannot be done to the windows then is done when the fight ends.
local _, ns = ...
local St, T, Kit = ns.Style, ns.L, ns.SettingsKit
local G, Scan = ns.Groups, ns.Scan

local Live = { PANEL_W = 360, GAP = 16 }
ns.Live = Live

local GOLD = St.UI.accent

---------------------------------------------------------------- small tools
local function Copy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = Copy(x) end
  return t
end
local function Same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end
local function Refill(t, from)
  for k in pairs(t) do t[k] = nil end
  for k, v in pairs(from) do t[k] = Copy(v) end
end
Live.Copy, Live.Same = Copy, Same

-- A frame's rectangle in screen pixels (the units of GetCursorPosition): left, bottom, right, top.
local function Box(f)
  local l, b = f:GetLeft(), f:GetBottom()
  if not (l and b) then return end
  local s = f:GetEffectiveScale()
  return l * s, b * s, (l + f:GetWidth()) * s, (b + f:GetHeight()) * s
end
local Paint       -- the outline of the part under the pointer; defined below the overlay that calls it

local function In(f, x, y)
  local l, b, r, t = Box(f)
  return l ~= nil and x >= l and x <= r and y >= b and y <= t
end
Live.Box = Box

---------------------------------------------------------------- the parts on the bag
-- A zone: what lies under a point of the bag. { part (the page it opens), name (its tag), frames (what
-- the outline goes round), strong (the one frame drawn brighter than the rest) }.
local function SpecialCell(c) return c.data and c.data.btype ~= nil and ns.Opt("bagTint") end
-- «Empty» may stand in the row of «Pinned» (Logic\Layout.lua, L.PlaceEmpties): it is still the free slots
local function EmptyCell(c) return c.data and c.data.kind == "empty" end

-- The frames a part covers on the bag now. sub: one bag type («special»), one group or section («groups»);
-- «cells» is every item whatever the one that was clicked.
function Live.PartFrames(part, sub, win)
  win = win or Live.Win()
  local list = {}
  local function Add(f) if f and f:IsShown() then list[#list + 1] = f end end
  if part == "window" then
    Add(win.frame)
  elseif part == "layout" then
    Add(win.scroll)
  elseif part == "pins" then
    Add(win.pinsFrame)
  elseif part == "money" then
    Add(win.footer)
  elseif part == "cells" then
    for _, h in ipairs(win.pool) do if h.cell then Add(h) end end
  elseif part == "free" then
    for _, c in ipairs(win.cells) do
      if c.data and (c:GetParent() ~= win.pinsFrame or EmptyCell(c)) and not SpecialCell(c) then Add(c) end
    end
    for _, l in ipairs(win.labels) do if not l.group and not l.tag then Add(l) end end
    Add(win.emptyName)
  elseif part == "special" then
    for _, c in ipairs(win.cells) do
      if SpecialCell(c) and (sub == nil or c.data.btype == sub) then Add(c) end
    end
  elseif part == "groups" then
    -- a group: its label and its items; a section: its header and its groups; neither: every group
    local inSection = {}
    for _, blk in ipairs(win.lay and win.lay.blocks or {}) do inSection[blk.group] = blk.section and blk.section.id end
    local function Mine(group)
      if not group then return false end
      if not sub then return true end
      if sub.group then return group == sub.group end
      return inSection[group] == sub.section
    end
    for _, h in ipairs(win.headers) do if sub and sub.section and h.sec and h.sec.id == sub.section then Add(h) end end
    for _, l in ipairs(win.labels) do if Mine(l.group) then Add(l) end end
    for _, h in ipairs(win.pool) do
      if h.cell and not h.cell.pinned and h:GetParent() ~= win.pinsFrame and Mine(h.cell.group) then Add(h) end
    end
  end
  return list
end

-- A group is outlined as a whole, not cell by cell: one box (screen pixels) round its label and its items.
-- In «Shelves» a group runs on from row to row, so there it is one box per row. A section: one box round its
-- header and its groups; in «Shelves», where the section is its icon, the icon alone.
function Live.GroupBoxes(sub, win)
  local shelves = ns.Opt("view") == "shelves"
  local boxes, at = {}, {}
  local function Grow(key, f, right)
    local l, b, r, t = Box(f)
    if not l then return end
    if right then r = math.min(r, l + right) end
    local box = at[key]
    if not box then
      box = { l, b, r, t }
      at[key], boxes[#boxes + 1] = box, box
    else
      box[1], box[2], box[3], box[4] = math.min(box[1], l), math.min(box[2], b), math.max(box[3], r), math.max(box[4], t)
    end
  end
  local frames = Live.PartFrames("groups", sub, win)
  for _, f in ipairs(frames) do
    if f.sec then
      Grow(f, f)
    elseif f.cell then
      local _, _, _, top = Box(f)
      Grow(f.cell.group .. (shelves and top and (":" .. math.floor(top + 0.5)) or ""), f)
    end
  end
  for _, f in ipairs(frames) do
    if not f.sec and not f.cell then
      local key = f.group
      if shelves then   -- the name tag belongs to the row it stands in
        local _, b, _, t = Box(f)
        key = f
        for k, box in pairs(at) do
          if type(k) == "string" and k:sub(1, #f.group + 1) == f.group .. ":" and b and (b + t) / 2 >= box[2] and (b + t) / 2 <= box[4] then key = k end
        end
      end
      -- a label is as wide as its group with the «+» cell; the box takes only its name
      local fs = f.tag and f.tagText or f.text
      Grow(key, f, fs and (fs:GetStringWidth() + 4) * f:GetEffectiveScale() or nil)
    end
  end
  if sub and sub.section and #boxes > 1 then
    local one
    for _, f in ipairs(frames) do if f.sec then one = at[f] end end
    if not shelves then
      one = { boxes[1][1], boxes[1][2], boxes[1][3], boxes[1][4] }
      for _, box in ipairs(boxes) do
        one[1], one[2], one[3], one[4] = math.min(one[1], box[1]), math.min(one[2], box[2]), math.max(one[3], box[3]), math.max(one[4], box[4])
      end
    end
    boxes = { one }
  end
  return boxes
end

local function GoodSub(sub)
  return sub == nil or (sub.group ~= nil and G.IsGroup(sub.group)) or (sub.section ~= nil and G.IsSection(sub.section))
end

-- What is under the point (screen pixels); nil outside the bag. The deepest part wins.
function Live.ZoneAt(x, y, win)
  win = win or Live.Win()
  if not (win and win:IsShown() and In(win.frame, x, y)) then return nil end
  local inScroll = In(win.scroll, x, y)
  local function Zone(part, name, sub, strong, line)
    return { part = part, name = name or Live.PartName(part), sub = sub, strong = strong, line = line, win = win,
             frames = Live.PartFrames(part, sub, win) }
  end
  if inScroll then
    for _, l in ipairs(win.labels) do
      if l:IsShown() and In(l, x, y) then
        if l.group then return Zone("groups", T.F("LIVE_TAG_GROUP", G.GroupName(l.group)), { group = l.group }, nil, l) end
        return Zone("free")
      end
    end
    for _, h in ipairs(win.headers) do
      if h:IsShown() and h.sec and In(h, x, y) then
        return Zone("groups", T.F("LIVE_TAG_SECTION", G.SectionName(h.sec.id)), { section = h.sec.id }, nil, h)
      end
    end
  end
  for _, c in ipairs(win.cells) do
    if c:IsShown() and c.data and In(c, x, y) then
      if c:GetParent() == win.pinsFrame and not EmptyCell(c) then return Zone("pins") end
      if inScroll or EmptyCell(c) then return Zone(SpecialCell(c) and "special" or "free") end
    end
  end
  for _, h in ipairs(win.pool) do
    if h:IsShown() and h.cell and In(h, x, y) and (inScroll or h:GetParent() == win.pinsFrame) then
      local c = h.cell
      return Zone("cells", nil, c.group and not c.pinned and { group = c.group } or nil, h)
    end
  end
  if win.pinsFrame:IsShown() and In(win.pinsFrame, x, y) then return Zone("pins") end
  if In(win.footer, x, y) then return Zone("money") end
  if inScroll then return Zone("layout") end
  return Zone("window")
end

---------------------------------------------------------------- what the mode draws on the bag
local function Line(parent, layer)
  local t = parent:CreateTexture(nil, layer or "OVERLAY")
  t:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
  return t
end

-- A gold line of the given thickness along the inside of a frame's edges.
local function Ring(f, thick)
  local top, bottom, left, right = Line(f), Line(f), Line(f), Line(f)
  top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(thick)
  bottom:SetPoint("BOTTOMLEFT"); bottom:SetPoint("BOTTOMRIGHT"); bottom:SetHeight(thick)
  left:SetPoint("TOPLEFT"); left:SetPoint("BOTTOMLEFT"); left:SetWidth(thick)
  right:SetPoint("TOPRIGHT"); right:SetPoint("BOTTOMRIGHT"); right:SetWidth(thick)
end

local function Build(win)
  local f = win.frame
  local o = CreateFrame("Button", nil, f)
  f.liveOverlay = o
  o:SetAllPoints(f)
  o:SetFrameLevel(f:GetFrameLevel() + 60)
  o:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  o:RegisterForDrag("LeftButton")
  o.win = win
  -- the gold edge and «Настройка» are on the window being set up only (Mark)
  o.edge = CreateFrame("Frame", nil, o)
  o.edge:SetAllPoints(o)
  Ring(o.edge, 1)

  -- «Настройка» beside the window's title
  local badge = CreateFrame("Frame", nil, o)
  o.badge = badge
  badge:SetFrameLevel(o:GetFrameLevel() + 3)
  badge:EnableMouse(true)
  Kit.Fill(badge, St.UI.on)
  Kit.Edge(badge, GOLD)
  badge.text = St.Text(badge, St.FONT_SMALL, GOLD)
  badge.text:SetPoint("CENTER")
  badge.text:SetText(T.LIVE_BADGE)
  badge:SetSize(badge.text:GetStringWidth() + 12, 16)
  badge:SetPoint("LEFT", f.title, "RIGHT", 8, 0)
  St.Tooltip(badge, T.LIVE_BADGE, { T.LIVE_BADGE_TIP })

  -- the gear is drawn pressed
  if win.settingsButton then
    local gear = CreateFrame("Frame", nil, o)
    o.gear = gear
    gear:SetPoint("TOPLEFT", win.settingsButton, "TOPLEFT", -2, 2)
    gear:SetPoint("BOTTOMRIGHT", win.settingsButton, "BOTTOMRIGHT", 2, -2)
    Ring(gear, 1)
  end

  -- the corner of the window that stays put (shown with the part «Окно»)
  o.corner = { Line(o), Line(o) }

  -- the outlines of the part under the pointer
  o.rings = {}
  function o:RingAt(i)
    local r = self.rings[i]
    if not r then
      r = CreateFrame("Frame", nil, self)
      r:SetFrameLevel(self:GetFrameLevel() + 1)
      Ring(r, 2)
      self.rings[i] = r
    end
    return r
  end

  -- the name of that part, at the pointer
  local tag = CreateFrame("Frame", nil, o)
  o.tag = tag
  tag:SetFrameLevel(o:GetFrameLevel() + 5)
  Kit.Fill(tag, St.UI.menu)
  Kit.Edge(tag, GOLD)
  tag.text = St.Text(tag, St.FONT_SMALL, GOLD)
  tag.text:SetPoint("CENTER")
  tag:Hide()

  o:SetScript("OnClick", function(_, mouse)
    if Live.DropItem() then return end
    local zone = Live.hover
    if not zone then return end
    if mouse == "RightButton" then
      if zone.part == "cells" then ns.Fail(T.LIVE_BADGE_TIP) end
      return
    end
    Live.SetContext(win.key)
    Live.Pick(zone.part, zone.sub)
  end)
  -- Dragged: the window by its frame; a group label or a section header to a new place (the bag's own
  -- W:StartOrderDrag, as without the mode); an item onto a group's name (Live.DropItem).
  o:SetScript("OnDragStart", function()
    local zone = Live.hover
    -- only the window being set up is dragged; over the other one a click goes across to it
    if not (zone and win == Live.Win()) then return end
    if zone.part == "groups" and zone.line then
      win:StartOrderDrag(zone.sub.section and "section" or "group", zone.line)
      return Paint()
    end
    local h = zone.part == "cells" and zone.strong
    if h and h.cell and h.button and not InCombatLockdown() then
      Live.carry = { pinned = h.cell.pinned and true or false }
      C_Container.PickupContainerItem(h:GetID(), h.button:GetID())
      return Paint()
    end
    if zone.part ~= "window" then return end
    if ns.IsLocked(win.placeKey) then Live.Say(T.LIVE_LOCKED); return end
    win:StartMove()
  end)
  o:SetScript("OnDragStop", function()
    if win.orderDrag then
      win:StopOrderDrag()
      return Live.Refresh()
    end
    if not win.moving then return end
    win:StopMove()
    Live.Dock()
    Live.Refresh()
  end)
  o:SetScript("OnReceiveDrag", function() Live.DropItem() end)
  o:SetScript("OnLeave", function() Live.HoverAt(nil) end)
  -- the pointer is followed only while it moves, so a part shown by the list stays shown
  o:SetScript("OnUpdate", function(self)
    for _, l in ipairs(win.labels) do
      if l.tag and not l:IsShown() and l.block then l:Show() end   -- «Shelves»: the groups' name tags are the groups
    end
    local x, y = GetCursorPosition()
    if x == self.lastX and y == self.lastY then return end
    self.lastX, self.lastY = x, y
    if self:IsMouseOver() and not win.moving then Live.HoverAt(x, y, win)
    elseif Live.hover and Live.hover.win == win then Live.HoverAt(nil) end
  end)
  o:Hide()
  return o
end

local CORNER_AT = { TOPLEFT = { -1, 1 }, TOPRIGHT = { 1, 1 }, BOTTOMLEFT = { -1, -1 }, BOTTOMRIGHT = { 1, -1 } }
function Live.FixedCorner(win)
  win = win or Live.Win()
  local p = ns.db.pos[win.key]
  local corner = type(p) == "table" and p.point or nil
  if not CORNER_AT[corner] then corner = win.opts.defaultPosition.point end
  return corner
end

-- The outlines, the name tag and the corner mark as they are now, on one window.
-- While a group label or a section header (W:StartOrderDrag) or an item is carried over the window being
-- set up: the line it would go onto (nil where it cannot go), and true.
local function DragTarget(hover, win)
  local d = win.orderDrag
  if not (d or win:CursorItem()) then return nil, false end
  if not (hover and hover.part == "groups" and hover.line) then return nil, true end
  local line = hover.line
  if d then
    if line == d.frame or (d.kind == "section") ~= (hover.sub.section ~= nil) then return nil, true end
    if d.kind == "group" and G.SectionOf(line.group) ~= G.SectionOf(d.id) then return nil, true end
  elseif not hover.sub.group then
    return nil, true
  end
  return { part = "drag", frames = { line } }, true
end

local BOX_PAD = 3
local function PaintOn(o)
  local mine = o.win == Live.Win()
  local target, dragging = nil, false
  if mine then target, dragging = DragTarget(Live.hover, o.win) end
  local zone = Live.hover or Live.shown
  if zone and (zone.win or Live.Win()) ~= o.win then zone = nil end
  if dragging then zone = target end
  -- the group or section whose page is open stays outlined
  if not zone and not dragging and mine and Live.part == "groups" and Live.sub then
    zone = { part = "groups", sub = Live.sub, frames = Live.PartFrames("groups", Live.sub) }
  end
  local frames = zone and zone.frames or {}
  local boxes = zone and zone.part == "groups" and Live.GroupBoxes(zone.sub, o.win) or nil
  if boxes then
    local s = o:GetEffectiveScale()
    local l, b = Box(o)
    for i, box in ipairs(boxes) do
      local r = o:RingAt(i)
      r:ClearAllPoints()
      -- a little air between the line and what it holds, as the mock-up's outline-offset
      r:SetPoint("BOTTOMLEFT", o, "BOTTOMLEFT", (box[1] - l) / s - BOX_PAD, (box[2] - b) / s - BOX_PAD)
      r:SetSize((box[3] - box[1]) / s + 2 * BOX_PAD, (box[4] - box[2]) / s + 2 * BOX_PAD)
      r:SetAlpha(1)
      r:Show()
    end
  else
    for i, f in ipairs(frames) do
      local r = o:RingAt(i)
      r:ClearAllPoints()
      r:SetAllPoints(f)
      r:SetAlpha((zone.strong and f ~= zone.strong) and 0.35 or 1)
      r:Show()
    end
  end
  for i = #(boxes or frames) + 1, #o.rings do o.rings[i]:Hide() end

  local hover = Live.hover
  if hover and (hover.win or Live.Win()) ~= o.win then hover = nil end
  if not dragging and zone ~= hover then hover = nil end
  local carried = mine and o.win.orderDrag or nil
  if dragging and not carried then hover = nil end   -- an item: the game's cursor shows it
  if hover and hover.x then
    -- a carried label or header: its name goes with the pointer
    o.tag.text:SetText(carried and (carried.kind == "section" and G.SectionName(carried.id) or G.GroupName(carried.id)) or hover.name)
    o.tag:SetSize(o.tag.text:GetStringWidth() + 14, 20)
    local s = o:GetEffectiveScale()
    local l, b, r = Box(o)
    -- right of the pointer; left of it where it would leave the window
    local x = hover.x + 16 * s
    if x + o.tag:GetWidth() * s > r then x = math.max(l, hover.x - 8 * s - o.tag:GetWidth() * s) end
    o.tag:ClearAllPoints()
    -- above the pointer; the tag of a group or a section on the line of its name, so it covers no other name
    local y = (hover.y - b) / s + 6
    if hover.line and not carried then
      local _, lb, _, lt = Box(hover.line)
      if lb then y = ((lb + lt) / 2 - b) / s - 10 end
    end
    o.tag:SetPoint("BOTTOMLEFT", o, "BOTTOMLEFT", (x - l) / s, y)
    o.tag:Show()
  else
    o.tag:Hide()
  end

  local corner = mine and Live.part == "window" and Live.FixedCorner() or nil
  local at = corner and CORNER_AT[corner]
  for _, t in ipairs(o.corner) do t:SetShown(at ~= nil) end
  if at then
    local a, b = o.corner[1], o.corner[2]
    a:ClearAllPoints(); b:ClearAllPoints()
    a:SetSize(18, 3); b:SetSize(3, 18)
    a:SetPoint(corner, o, corner, at[1] * 5, at[2] * 5)
    b:SetPoint(corner, o, corner, at[1] * 5, at[2] * 5)
  end
end

-- The question box of the mode (over the whole screen, Kit.Dialog).
function Live.Dialog()
  Live.dialog = Live.dialog or Kit.Dialog(UIParent, true)
  return Live.dialog
end

-- An item on the cursor let go over the window being set up: onto a group's name it asks what moves there
-- (this one item or everything like it, W:MoveOf); from the pinned strip it is refused; anywhere else it
-- goes back. false when no item is on the cursor.
function Live.DropItem()
  local win = Live.Win()
  local id = Live.on and win:CursorItem()
  if not id then return false end
  local carry = Live.carry
  Live.carry = nil
  local zone = Live.ZoneAt(GetCursorPosition())
  local group = zone and zone.part == "groups" and zone.line and zone.sub.group
  ClearCursor()
  if not group then return true end
  if carry and carry.pinned then
    Live.Say(T.LIVE_G_DROP_PINNED)
    return true
  end
  local d = win:MoveOf(id, group)
  if not d then
    Live.Refresh()
    return true
  end
  Live.Dialog():Open({ title = T.LIVE_G_MOVE_TITLE, text = T.F("LIVE_G_MOVE_ASK", ns.ItemName(id), G.GroupName(group)),
    yes = T.MOVE_ONE, alt = T.F("LIVE_G_MOVE_ALL", d.what),
    onYes = function() ns.MoveOne(d); Live.Refresh() end,
    onAlt = function() ns.MoveAll(d); Live.Refresh() end })
  return true
end

function Paint()
  for _, o in pairs(Live.overlays or {}) do
    if o:IsShown() then PaintOn(o) end
  end
end

-- The pointer is over this point of the bag (screen pixels); nil: over none. win: the window it is over
-- (the one being set up when not told).
function Live.HoverAt(x, y, win)
  if not Live.on then return end
  local zone = x and Live.ZoneAt(x, y, win) or nil
  if zone then zone.x, zone.y = x, y end
  Live.hover = zone
  Paint()
  return zone
end

-- The panel points at a part (a row of its list is under the pointer); nil: at none.
function Live.Show(part, sub)
  if not Live.on then return end
  Live.shown = part and { part = part, sub = sub, frames = Live.PartFrames(part, sub) } or nil
  Paint()
end

---------------------------------------------------------------- the mode
-- Everything «Отменить изменения» puts back: the settings, the lock, the windows' places.
local function Snapshot()
  local account = ShelfControlDB.settings
  return {
    settings = Copy(ns.db.settings), account = account ~= ns.db.settings and Copy(account) or nil,
    locked = Copy(ns.db.locked), pos = Copy(ns.db.pos), currencies = Copy(ns.cdb.currencies),
    rules = Copy(ns.db.rules),
  }
end

function Live.Changed()
  return Live.on and not Same(Live.snapshot, Snapshot())
end

function Live.Revert()
  local s = Live.snapshot
  if not s then return end
  Refill(ns.db.settings, s.settings)
  if s.account then Refill(ShelfControlDB.settings, s.account) end
  Refill(ns.db.locked, s.locked)
  Refill(ns.db.pos, s.pos)
  Refill(ns.db.rules, s.rules)
  ns.cdb.currencies = Copy(s.currencies)
  for _, w in ipairs(ns.AllWindows()) do St.SetLock(w.footer.lock, ns.IsLocked(w.placeKey)) end
  ns.OnSettingChanged()
  Live.Dock()
  Live.Refresh()
end

function Live.Say(text)
  Live.status = text
  if Live.panel then Live.panel:Refresh() end
end

-- A setting was changed from the panel, or the bag was drawn anew: the panel and the marks follow.
function Live.Refresh()
  if not Live.on then return end
  -- the group or section of the open page is no more (deleted, or the changes were undone): its list
  if Live.part == "groups" and not GoodSub(Live.sub) then return Live.Pick("groups") end
  if Live.shown then Live.shown.frames = Live.PartFrames(Live.shown.part, Live.shown.sub) end
  Live.hover = nil
  Paint()
  Live.panel:Refresh()
end

-- Open a part's page; nil: the list of the parts. sub: the group or section that was clicked (its page
-- comes with «Группы»), or the group of the item that was clicked («Ячейки» offers the way to it).
function Live.Pick(part, sub)
  if not Live.on then return end
  Kit.CloseMenu()
  if part == "groups" and not GoodSub(sub) then sub = nil end
  Live.part, Live.sub, Live.status = part, sub, nil
  Live.shown = nil
  Live.panel:Open(part)
  Paint()
end

-- The frame over each open window, as the mode is now: shown while the mode is on, with the gold edge and
-- «Настройка» on the window being set up. The close button and the gear stay in reach over it.
local function Mark()
  Live.overlays = Live.overlays or {}
  for _, win in ipairs(ns.windows or {}) do
    local o = Live.overlays[win.key]
    local on = Live.on and win:IsShown()
    if on and not o then
      o = Build(win)
      Live.overlays[win.key] = o
      if win == ns.bag then Live.overlay = o end
    end
    if o and on and not o:IsShown() then
      o.levels = { [win.frame.closeButton] = win.frame.closeButton:GetFrameLevel() }
      if win.settingsButton then o.levels[win.settingsButton] = win.settingsButton:GetFrameLevel() end
      for b in pairs(o.levels) do b:SetFrameLevel(o:GetFrameLevel() + 2) end
      o.lastX, o.lastY = GetCursorPosition()
      o:Show()
    elseif o and not on and o:IsShown() then
      if win.moving then win:StopMove() end
      for b, level in pairs(o.levels or {}) do b:SetFrameLevel(level) end
      o:Hide()
    end
    if o then
      local mine = win == Live.Win()
      o.edge:SetShown(mine)
      o.badge:SetShown(mine)
      if o.gear then o.gear:SetShown(mine) end
    end
  end
end

function Live.Enter()
  local win = ns.bag
  if Live.on or not win then return end
  if not win:IsShown() then win:Open() end
  if not win:IsShown() then return end
  Live.panel = Live.panel or Live.BuildPanel()
  Live.on, Live.part, Live.sub, Live.hover, Live.shown, Live.status = true, nil, nil, nil, nil, nil
  Live.ctx, Live.late = "bag", {}
  Live.snapshot = Snapshot()
  Mark()
  Live.panel:Show()
  Live.panel:Open(nil)
  Live.Dock()
  Paint()
end

function Live.Leave()
  if not Live.on then return end
  Live.on = false
  Kit.CloseMenu()
  Mark()
  Live.panel:Hide()
  Live.hover, Live.shown, Live.snapshot = nil, nil, nil
  Live.ctx = "bag"
  for _, win in ipairs(ns.windows or {}) do
    if win:IsShown() then win:PaintSpare() end
  end
end

function Live.Toggle()
  if Live.on then Live.Leave() else Live.Enter() end
end

---------------------------------------------------------------- where the panel stands
-- Beside the bag: on the side of the bag's fixed corner when 376 px of the screen are free there (the bag
-- grows away from it), else on the other side, else over the bag at the screen's edge on the growing
-- side. In height it is level with the bag's fixed edge. Pure: rectangles in UIParent units.
function Live.DockPlace(bagL, bagB, bagR, bagT, corner, screenW, screenH, panelW, panelH)
  local need = panelW + Live.GAP
  local right = corner:find("RIGHT") ~= nil
  local roomRight, roomLeft = screenW - bagR >= need, bagL >= need
  local x, how
  if right and roomRight or (not right and not roomLeft and roomRight) then
    x, how = bagR + Live.GAP, "side"
  elseif roomLeft then
    x, how = bagL - need, "side"
  else
    x, how = right and 0 or screenW - panelW, "over"
  end
  local y = corner:find("TOP") and bagT - panelH or bagB
  y = math.max(0, math.min(screenH - panelH, y))
  return x, y, how
end

function Live.Dock()
  local p, win = Live.panel, Live.Win()
  if not (Live.on and p) then return end
  local us = UIParent:GetEffectiveScale()
  local l, b, r, t = Box(win.frame)
  if not l then return end
  if win.bagSlots and win.bagSlots:IsShown() then
    local _, _, _, top = Box(win.bagSlots)
    t = math.max(t, top or t)
  end
  local screenW, screenH = UIParent:GetWidth(), UIParent:GetHeight()
  p:SetHeight(math.min(600, screenH - 80))
  local x, y, how = Live.DockPlace(l / us, b / us, r / us, t / us, Live.FixedCorner(), screenW, screenH, p:GetWidth(), p:GetHeight())
  p:ClearAllPoints()
  p:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
  Live.docked = how
end

-- The bag grew under the panel: once no mouse button is held, the panel steps aside.
function Live.StepAside()
  if Live.docked ~= "side" or (IsMouseButtonDown and IsMouseButtonDown()) then return end
  local l, b, r, t = Box(Live.Win().frame)
  local pl, pb, pr, pt = Box(Live.panel)
  if l and pl and l < pr and pl < r and b < pt and pb < t then Live.Dock() end
end

---------------------------------------------------------------- the bank
-- Which window is being set up: the bag, or (at a banker, once the player went over to it) the bank.
function Live.Win() return Live.ctx == "bank" and ns.bank or ns.bag end
function Live.BankOpen() return ns.bank ~= nil and ns.bank:IsShown() end

-- Go over to the other window: the same part stays open, the panel stands beside that window unless the
-- player put it somewhere that is clear of it.
function Live.SetContext(ctx)
  if ctx ~= "bank" or not Live.BankOpen() then ctx = "bag" end
  if not Live.on or Live.ctx == ctx then return end
  Kit.CloseMenu()
  Live.ctx = ctx
  Live.hover, Live.shown, Live.status = nil, nil, nil
  Mark()
  Live.panel:Open(Live.part)
  local l, b, r, t = Box(Live.Win().frame)
  local pl, pb, pr, pt = Box(Live.panel)
  local clear = l and pl and not (l < pr and pl < r and b < pt and pb < t)
  if not (Live.docked == "hand" and clear) then Live.Dock() end
  Paint()
end

-- The bank was opened or closed while the mode is on.
function Live.BankChanged()
  if not Live.on then return end
  if Live.ctx == "bank" and not Live.BankOpen() then
    Live.SetContext("bag")
    Live.Dock()
  else
    Mark()
    Live.Refresh()
  end
end

---------------------------------------------------------------- a fight
-- In a fight the game lets nothing in a window move or change size, so those changes wait for its end
-- (ns.OnSettingChanged). The rows changed meanwhile say «после боя»; these are shown at once.
local NOW = { bgOpacity = true, footerMoney = true, newItems = true, bagTint = true, modKey = true,
              language = true, theme = true }
-- Live.fight: the game tells of a fight a moment before it locks the windows.
function Live.InCombat() return (Live.fight or InCombatLockdown()) and true or false end

-- A row of the panel set its value (d: the row as LiveParts tells it).
function Live.Late(d)
  if d and d.key and not NOW[d.key] and Live.InCombat() then Live.late[d.key] = true end
end
function Live.IsLate(d)
  return d and d.key and Live.late and Live.late[d.key] and Live.InCombat() or false
end

---------------------------------------------------------------- start
ns.OnStart(function()
  local bag = ns.bag
  if not bag then return end
  bag.frame:HookScript("OnHide", function() Live.Leave() end)
  for _, win in ipairs(ns.windows or { bag }) do
    if win ~= bag then
      win.frame:HookScript("OnShow", function() Live.BankChanged() end)
      win.frame:HookScript("OnHide", function() Live.BankChanged() end)
    end
    local draw = win.Draw
    -- the window was laid out anew (a setting, a new item): the marks go round what is there now
    win.Draw = function(self, ...)
      draw(self, ...)
      if Live.on then Live.hover = nil; if Live.shown then Live.shown.frames = Live.PartFrames(Live.shown.part, Live.shown.sub) end; Paint() end
    end
  end
end)
ns.On("PLAYER_REGEN_DISABLED", function()
  Live.fight = true
  if Live.on then Live.Refresh() end
end)
ns.On("PLAYER_REGEN_ENABLED", function()
  Live.fight = nil
  if not Live.on then return end
  Live.late = {}
  -- the windows are laid out by the same event: the panel finds its place once that is done
  ns.NextFrame("live", function() if Live.on then Live.StepAside(); Live.Refresh() end end)
end)

-- «Отменить изменения» counts from now: the character went over to another profile, whose settings are
-- another table.
function Live.Restart() if Live.on then Live.snapshot = Snapshot() end end
