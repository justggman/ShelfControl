-- WindowPlace: moving a window, its lock, and where it stands on the screen.
local _, ns = ...
local St, T = ns.Style, ns.L
local W = ns.Window

---------------------------------------------------------------- moving the window
-- The window is dragged by any free spot of it: the title bar, the space between the groups, the strip,
-- the footer. The lock in the footer (and in the settings) keeps it in place.
function W:Draggable(frame)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function() self:StartMove() end)
  frame:SetScript("OnDragStop", function() self:StopMove() end)
end

function W:StartMove()
  if ns.IsLocked(self.placeKey) or self:CursorItem() then return end
  if InCombatLockdown() then ns.Fail(T.ST_COMBAT_MOVE); return end
  self.moving = true
  self.frame:StartMoving()
end

function W:StopMove()
  if not self.moving then return end
  self.moving = nil
  self.frame:StopMovingOrSizing()
  ns.AfterCombat("position", function() self:SavePosition(true) end)
end

-- The live bank's lock is the bag's while it shares the bag's settings (ns.SettingsOf), so every window
-- shows its own lock again. A snapshot's lock is its own (placeKey).
function W:SetLocked(locked)
  ns.SetLockedState(self.placeKey, locked)
  for _, w in ipairs(ns.AllWindows()) do
    local on = ns.IsLocked(w.placeKey)
    if on then w:StopMove() end
    St.SetLock(w.footer.lock, on)
  end
end

---------------------------------------------------------------- position
-- A window is kept by one of its corners: how far that corner is from the same corner of the screen, in
-- screen units (so a change of the window's scale leaves the corner where it is). The corner stays put
-- when the window grows or shrinks. It is the one the settings name, or («auto») the corner nearest to
-- a corner of the screen at the moment the window was put down.
local IS_CORNER = {}
for _, c in ipairs(ns.CORNERS) do IS_CORNER[c] = true end

-- Pure: the window's rectangle (left and top edge from the screen's left and bottom, width, height, all
-- in screen units) as a corner and its offsets. want: a corner or "auto".
function ns.CornerOf(left, top, w, h, screenW, screenH, want)
  local corner = want
  if not IS_CORNER[corner] then
    corner = ((top - h / 2) >= screenH / 2 and "TOP" or "BOTTOM") .. ((left + w / 2) >= screenW / 2 and "RIGHT" or "LEFT")
  end
  local x = corner:find("LEFT") and left or (left + w - screenW)
  local y = corner:find("TOP") and (top - screenH) or (top - h)
  return corner, x, y
end

-- A frame's place kept under key: where it is now, by the corner want names (or the nearest one).
function ns.KeepPlace(f, key, want)
  local left, top = f:GetLeft(), f:GetTop()
  if not (left and top and UIParent) then return false end
  local s = f:GetScale() or 1
  local corner, x, y = ns.CornerOf(left * s, top * s, f:GetWidth() * s, f:GetHeight() * s,
                                   UIParent:GetWidth(), UIParent:GetHeight(), want)
  ns.db.pos[key] = { point = corner, x = x, y = y }
  return true
end

-- The place kept under key, nil when there is none.
function ns.KeptPlace(key)
  local p = ns.db.pos[key]
  return type(p) == "table" and IS_CORNER[p.point] and p or nil
end

-- Puts a frame by a kept place ({ point, x, y }).
function ns.PutAt(f, p)
  local s = f:GetScale() or 1
  if s <= 0 then s = 1 end
  f:ClearAllPoints()
  f:SetPoint(p.point, UIParent, p.point, (p.x or 0) / s, (p.y or 0) / s)
end

-- Where the window is now -> saved, and the window is held by that corner from now on. A window put by
-- opts.place (a snapshot) keeps a place only once the player has dragged it (dropped).
function W:SavePosition(dropped)
  if self.opts.place and not (dropped or ns.KeptPlace(self.placeKey)) then
    self.reanchor = nil
    return self:RestorePosition()
  end
  if not ns.KeepPlace(self.frame, self.placeKey, self:Opt("anchor")) then return end
  self.reanchor = nil
  self:RestorePosition()
end

-- The kept place; without one, opts.place(win) puts the window (a snapshot: beside the live windows),
-- else opts.defaultPosition.
function W:RestorePosition()
  local p = ns.KeptPlace(self.placeKey)
  if not p and self.opts.place then return self.opts.place(self) end
  p = p or self.opts.defaultPosition
  if not p then return end
  ns.PutAt(self.frame, p)
end

-- The corner named in the settings changed, or the place was reset: an open window takes the corner at
-- once, a closed one when it opens next (its size is not known before).
function W:Reanchor(reset)
  if reset then ns.db.pos[self.placeKey] = nil end
  self:RestorePosition()
  if self:Opt("anchor") == "auto" and reset then self.reanchor = nil; return end
  if self:IsShown() and not InCombatLockdown() then self:SavePosition() else self.reanchor = true end
end
