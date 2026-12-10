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
  if self.snapshot then return end     -- a snapshot is put beside the live windows (opts.place), not dragged
  if ns.IsLocked(self.key) or self:CursorItem() then return end
  if InCombatLockdown() then ns.Fail(T.ST_COMBAT_MOVE); return end
  self.moving = true
  self.frame:StartMoving()
end

function W:StopMove()
  if not self.moving then return end
  self.moving = nil
  self.frame:StopMovingOrSizing()
  ns.AfterCombat("position", function() self:SavePosition() end)
end

-- The lock is one of the settings the bank shares with the bag (ns.SettingsOf), so every window shows it.
function W:SetLocked(locked)
  ns.SetLockedState(self.key, locked)
  for _, w in ipairs(ns.AllWindows()) do
    local on = ns.IsLocked(w.key)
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

-- Where the window is now -> saved, and the window is held by that corner from now on.
function W:SavePosition()
  if self.opts.place then self.reanchor = nil; return self:RestorePosition() end   -- nothing of it is kept
  local f = self.frame
  local left, top = f:GetLeft(), f:GetTop()
  if not (left and top and UIParent) then return end
  local s = f:GetScale() or 1
  local corner, x, y = ns.CornerOf(left * s, top * s, f:GetWidth() * s, f:GetHeight() * s,
                                   UIParent:GetWidth(), UIParent:GetHeight(), self:Opt("anchor"))
  ns.db.pos[self.key] = { point = corner, x = x, y = y }
  self.reanchor = nil
  self:RestorePosition()
end

-- opts.place(win): a window that has no place of its own (a snapshot) is put by it.
function W:RestorePosition()
  if self.opts.place then return self.opts.place(self) end
  local f = self.frame
  local p = ns.db.pos[self.key]
  if not (type(p) == "table" and IS_CORNER[p.point]) then p = self.opts.defaultPosition end
  if not p then return end
  local s = f:GetScale() or 1
  if s <= 0 then s = 1 end
  f:ClearAllPoints()
  f:SetPoint(p.point, UIParent, p.point, (p.x or 0) / s, (p.y or 0) / s)
end

-- The corner named in the settings changed, or the place was reset: an open window takes the corner at
-- once, a closed one when it opens next (its size is not known before).
function W:Reanchor(reset)
  if reset then ns.db.pos[self.key] = nil end
  self:RestorePosition()
  if self:Opt("anchor") == "auto" and reset then self.reanchor = nil; return end
  if self:IsShown() and not InCombatLockdown() then self:SavePosition() else self.reanchor = true end
end
