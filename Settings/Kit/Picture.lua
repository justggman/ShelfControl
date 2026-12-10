-- Picture: a small drawing that shows a choice instead of naming it (a tab of the window, a tile of a
-- picture-choice). A drawing is a line of strokes, the same the mock-ups are drawn with, so a picture of
-- a mock-up goes into the code as it is:
--   "r 2 2 9 2 #e0b050;k 2 7 3 1;t 9 4 18"
-- Each stroke: a letter, x and y from the picture's top left, then its own numbers; "#rrggbb" anywhere
-- among them is its colour.
--   k x y cols rows   cells of items, «step» apart         f x y n    n free cells in a row
--   p x y             the «+» cell                         c x y      a cell picked in gold
--   r x y w h         a filled rectangle                   u x y w h  an outlined one
--   o x y w h         the gold frame (two lines thick)     t x y w    a line of text
--   b x y size text   one large item with its count        x x y w h text   a key of the keyboard
--   n x y w h text ca|cc   the counter of free cells       e x y n    n empty holes in a row
local _, ns = ...
local Kit = ns.UIKit
local C = Kit.C

local Picture = ns.Class(Kit.Widget)
Kit.Picture = Picture

local function Hex(s)
  return { tonumber(s:sub(2, 3), 16) / 255, tonumber(s:sub(4, 5), 16) / 255, tonumber(s:sub(6, 7), 16) / 255 }
end

-- "k 2 7 3 1 #aabbcc" -> letter, numbers, words (what is neither a number nor a colour), colour
local function Read(stroke)
  local letter, color
  local nums, words = {}, {}
  for word in stroke:gmatch("%S+") do
    if not letter then
      letter = word
    elseif word:sub(1, 1) == "#" then
      color = Hex(word)
    elseif tonumber(word) then
      nums[#nums + 1] = tonumber(word)
    else
      words[#words + 1] = word
    end
  end
  return letter, nums, words, color
end

-- opts: { w, h, spec, step (the pitch of the cells: 10 unless said), frame (false: no line round it) }
function Picture:Init(parent, opts)
  Kit.Widget.Init(self, parent)
  self.step = opts.step or 10
  self.frame:SetSize(opts.w, opts.h)
  self.frame:SetClipsChildren(true)
  Kit.Fill(self.frame, C.picture)
  if opts.frame ~= false then self.border = Kit.Border(self.frame, C.line, 1, "OVERLAY", 7) end
  self.strokes = {}
  if opts.spec then self:Draw(opts.spec) end
end

function Picture:Rect(x, y, w, h, color, sub)
  local t = Kit.Rect(self.frame, x + 1, y + 1, w, h, color, "ARTWORK", sub or 0)
  self.strokes[#self.strokes + 1] = t
  return t
end

-- An outlined box: the outline colour, «thick» lines, the inside filled with «fill» (nil: nothing).
function Picture:Box(x, y, w, h, edge, thick, fill)
  thick = thick or 1
  if fill then self:Rect(x, y, w, h, fill, 1) end
  self:Rect(x, y, w, thick, edge, 2)
  self:Rect(x, y + h - thick, w, thick, edge, 2)
  self:Rect(x, y, thick, h, edge, 2)
  self:Rect(x + w - thick, y, thick, h, edge, 2)
end

function Picture:Label(x, y, w, h, text, size, color, corner)
  local fs = Kit.Text(self.frame, size, color)
  if corner then
    fs:SetPoint("BOTTOMRIGHT", self.frame, "TOPLEFT", x + 1 + w - 1, -(y + 1 + h - 1))
  else
    fs:SetPoint("CENTER", self.frame, "TOPLEFT", x + 1 + w / 2, -(y + 1 + h / 2))
  end
  fs:SetText(text)
  self.strokes[#self.strokes + 1] = fs
end

local DRAW = {}

function DRAW.k(p, n, _, color)
  local cell = p.step - 2
  for row = 0, (n[4] or 1) - 1 do
    for col = 0, (n[3] or 1) - 1 do
      p:Rect(n[1] + col * p.step, n[2] + row * p.step, cell, cell, color or C.cell)
    end
  end
end

function DRAW.f(p, n)
  for i = 0, (n[3] or 1) - 1 do
    p:Box(n[1] + i * p.step, n[2], p.step - 2, p.step - 2, C.cellEdge, 1, C.bg)
  end
end

function DRAW.p(p, n)
  local cell = p.step - 2
  p:Box(n[1], n[2], cell, cell, C.cellEdge, 1, C.picture)
  local arm = math.max(3, math.floor(cell * 0.6))
  local mid = math.floor(cell / 2)
  p:Rect(n[1] + math.floor((cell - arm) / 2), n[2] + mid, arm, 1, C.plus, 3)
  p:Rect(n[1] + mid, n[2] + math.floor((cell - arm) / 2), 1, arm, C.plus, 3)
end

function DRAW.c(p, n)
  p:Box(n[1], n[2], p.step - 2, p.step - 2, C.picked, 1, C.cornerFill)
end

function DRAW.r(p, n, _, color) p:Rect(n[1], n[2], n[3], n[4], color or C.cell) end
function DRAW.u(p, n, _, color) p:Box(n[1], n[2], n[3], n[4], color or C.edge, 1) end
function DRAW.o(p, n) p:Box(n[1], n[2], n[3], n[4], C.picked, 2) end
function DRAW.t(p, n, _, color) p:Rect(n[1], n[2], n[3], 2, color or C.soft) end

function DRAW.b(p, n, words)
  -- "b 8 3 16" or "b 27 10 34 80": the count, when there is one, is the number after the size
  local size, count = n[3], n[4] or words[1]
  p:Box(n[1], n[2], size, size, C.cellLight, 1, C.cell)
  if count then p:Label(n[1], n[2], size, size, tostring(count), 11, { 1, 1, 1 }, true) end
end

function DRAW.x(p, n, words)
  p:Box(n[1], n[2], n[3], n[4], C.fieldEdge, 1, C.key)
  if words[1] then p:Label(n[1], n[2], n[3], n[4], words[1], 11, C.text) end
end

function DRAW.n(p, n, words)
  local text, kind = n[5] or words[1], words[#words]
  if kind == "cc" then
    p:Box(n[1], n[2], n[3], n[4], C.buttonOnText, 1, C.accent)
    p:Label(n[1], n[2], n[3], n[4], tostring(text), 11, C.dark)
  else
    p:Box(n[1], n[2], n[3], n[4], C.picked, 2, C.picture)
    p:Label(n[1], n[2], n[3], n[4], tostring(text), 11, C.buttonOnText)
  end
end

function DRAW.e(p, n)
  for i = 0, (n[3] or 1) - 1 do
    p:Box(n[1] + i * p.step, n[2], p.step - 2, p.step - 2, C.hole, 1, C.picture)
  end
end

-- Draws «spec» in place of what was drawn.
function Picture:Draw(spec)
  for _, s in ipairs(self.strokes) do s:Hide() end
  self.strokes = {}
  for stroke in spec:gmatch("[^;]+") do
    local letter, nums, words, color = Read(stroke)
    local draw = letter and DRAW[letter]
    if draw then draw(self, nums, words, color) end
  end
end
