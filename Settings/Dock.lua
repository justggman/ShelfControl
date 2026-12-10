-- Dock: where the settings window stands and how wide it is. The bag and the bank never move for it: the
-- window takes the place that is left. Pure: rectangles in the screen's units, nothing of the game.
--   Place(bag, bank, screenW, screenH) -> { x, top, width, height, narrow, over }
-- The window is drawn SCALE times larger than its own units: its sizes here are what it takes on screen.
-- bag, bank: { left, bottom, right, top } (bank: nil while it is closed).
-- Wide beside the bag when it fits there (left of it first: the bag is usually at the right of the screen);
-- narrow when it does not, and always while the bank is open; when even the narrow one has no room at
-- either side, it stands over the bag's far edge (over = true). Its top is level with the bag's top.
local _, ns = ...

local Dock = { SCALE = 1.15, WIDE = 816, NARROW = 348, HEIGHT = 740, GAP = 8, GAP_NARROW = 6 }
ns.SetupDock = Dock

local function Overlaps(x, top, w, h, r)
  return r ~= nil and x < r[3] and r[1] < x + w and top - h < r[4] and r[2] < top
end

function Dock.Place(bag, bank, screenW, screenH)
  local height = math.min(Dock.HEIGHT, screenH)
  local top = math.max(height, math.min(screenH, bag[4]))
  local function Try(width, gap)
    for _, x in ipairs({ bag[1] - gap - width, bag[3] + gap }) do
      if x >= 0 and x + width <= screenW and not Overlaps(x, top, width, height, bank) then return x end
    end
  end
  local x = not bank and Try(Dock.WIDE, Dock.GAP) or nil
  if x then return { x = x, top = top, width = Dock.WIDE, height = height, narrow = false, over = false } end
  x = Try(Dock.NARROW, Dock.GAP_NARROW)
  local over = x == nil
  if over then
    -- no room beside: over the bag, at its edge that is farther from the middle of the screen
    local atRight = (bag[1] + bag[3]) / 2 >= screenW / 2
    x = atRight and bag[3] - Dock.NARROW or bag[1]
    x = math.max(0, math.min(screenW - Dock.NARROW, x))
  end
  return { x = x, top = top, width = Dock.NARROW, height = height, narrow = true, over = over }
end
