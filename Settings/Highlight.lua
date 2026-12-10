-- Highlight: the gold outline on the bag round what a setting changes, while the pointer is on its row.
--   Highlight.Show(part, sub, win)    part: "window" | "layout" | "pins" | "money" | "cells" | "free" | "plus" |
--                                     "special" (sub: one bag type) | "headers" |
--                                     "groups" (sub: { group = id } or { section = id }; nil: every group) |
--                                     "items" (sub: { [itemID] = true })
--   Highlight.Clear()
-- win: "bank" for the bank's window, else the bag. The outline follows the window when it is laid out anew.
local _, ns = ...
local Setup, Kit = ns.Setup, ns.UIKit
local C = Kit.C

local Highlight = {}
Setup.Highlight = Highlight

local PAD = 3     -- a little air between the line and a group it holds

-- A frame's rectangle in screen pixels: left, bottom, right, top.
local function Box(f)
  local l, b = f:GetLeft(), f:GetBottom()
  if not (l and b) then return end
  local s = f:GetEffectiveScale()
  return l * s, b * s, (l + f:GetWidth()) * s, (b + f:GetHeight()) * s
end
Highlight.Box = Box

local function SpecialCell(c) return c.data and c.data.btype ~= nil and ns.Opt("bagTint") end
-- the block of free slots may stand in the row of «Под рукой»: it is still the free slots
local function EmptyCell(c) return c.data and c.data.kind == "empty" end

-- The frames a part covers in a window now.
function Highlight.Frames(part, sub, win)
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
  elseif part == "headers" then
    for _, h in ipairs(win.headers) do if h.sec then Add(h) end end
  elseif part == "cells" then
    for _, h in ipairs(win.pool) do if h.cell then Add(h) end end
  elseif part == "free" then
    for _, c in ipairs(win.cells) do
      if c.data and (c:GetParent() ~= win.pinsFrame or EmptyCell(c)) and not SpecialCell(c) then Add(c) end
    end
    for _, l in ipairs(win.labels) do if not l.group and not l.tag then Add(l) end end
    Add(win.emptyName)
  elseif part == "plus" then
    for _, c in ipairs(win.cells) do
      if c.data and (c.data.kind == "reserve" or c.data.kind == "swap") then Add(c) end
    end
  elseif part == "special" then
    for _, c in ipairs(win.cells) do
      if SpecialCell(c) and (sub == nil or c.data.btype == sub) then Add(c) end
    end
  elseif part == "items" then
    for _, h in ipairs(win.pool) do
      if h.cell and h.cell.itemID and sub and sub[h.cell.itemID] then Add(h) end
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
-- In «Полки» a group runs on from row to row, so there it is a box per row. A section: one box round its
-- header and its groups; in «Полки», where the section is its icon, the icon alone.
function Highlight.GroupBoxes(sub, win)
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
  local frames = Highlight.Frames("groups", sub, win)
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

---------------------------------------------------------------- drawing
-- The sheet the outlines are drawn on: over a window, takes no clicks.
local function Sheet(win)
  local f = win.frame
  local o = f.setupSheet
  if o then return o end
  o = CreateFrame("Frame", nil, f)
  f.setupSheet = o
  o:SetAllPoints(f)
  o:SetFrameLevel(f:GetFrameLevel() + 60)
  o.rings = {}
  function o:RingAt(i)
    local r = self.rings[i]
    if not r then
      r = CreateFrame("Frame", nil, self)
      Kit.Border(r, C.accent, 2, "OVERLAY")
      self.rings[i] = r
    end
    return r
  end
  return o
end

local shown   -- { part, sub, win }

local function Paint()
  for _, win in ipairs(ns.AllWindows()) do
    local o = win.frame.setupSheet
    local mine = shown and shown.win == win and win:IsShown()
    if o or mine then
      o = o or Sheet(win)
      local n = 0
      if mine and shown.part == "groups" then
        local s = o:GetEffectiveScale()
        local l, b = Box(o)
        for _, box in ipairs(l and Highlight.GroupBoxes(shown.sub, win) or {}) do
          n = n + 1
          local r = o:RingAt(n)
          r:ClearAllPoints()
          r:SetPoint("BOTTOMLEFT", o, "BOTTOMLEFT", (box[1] - l) / s - PAD, (box[2] - b) / s - PAD)
          r:SetSize((box[3] - box[1]) / s + 2 * PAD, (box[4] - box[2]) / s + 2 * PAD)
          r:Show()
        end
      elseif mine then
        for _, f in ipairs(Highlight.Frames(shown.part, shown.sub, win)) do
          n = n + 1
          local r = o:RingAt(n)
          r:ClearAllPoints()
          r:SetAllPoints(f)
          r:Show()
        end
      end
      for i = n + 1, #o.rings do o.rings[i]:Hide() end
    end
  end
end

function Highlight.Show(part, sub, win)
  local w = ns.bag
  -- the bank, or with the banker away the bank as it was last seen
  if win == "bank" then w = ns.bank:IsShown() and ns.bank or ns.Alts.BankShown() or ns.bank end
  shown = part and w and { part = part, sub = sub, win = w } or nil
  Paint()
end

function Highlight.Clear()
  if not shown then return end
  shown = nil
  Paint()
end

-- A window was laid out anew (a setting, a new item): the outline goes round what is there now.
ns.OnStart(function()
  for _, win in ipairs(ns.AllWindows()) do
    local draw = win.Draw
    win.Draw = function(self, ...)
      draw(self, ...)
      if shown then ns.Safe("settings", Paint) end
    end
  end
end)
