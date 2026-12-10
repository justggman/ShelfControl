-- WholeCell: a right click on a cell that stands for several stacks does to all of them what the game's
-- click did to one. The cell's button is the game's own and is bound to one slot (UI\Window.lua,
-- W:MakeUnits), so the game's click takes that one stack; the cell shows their sum, and the player who
-- sells «25» has sold 20. Here the other stacks follow, at a vendor only: PLACES names where, and a place
-- added there needs nothing else.
--
-- One stack at a time, the next only when the one before has left its slot and the place says it was
-- taken (at a vendor: the money grew). The server drops sales that come too many at once, and this way
-- none is asked for twice or lost. Right before every stack the place is asked again whether it is
-- still open: the same call away from a vendor would eat, wear or use the item. A stack that does not
-- leave in PATIENCE seconds (no price after all, the game asks to confirm, the buyback tab) ends the
-- work; it never waits for ever. Never in a fight: the game's own click still works there.
--
-- Relies on: Game\Scan.lua (Scan.Slot), the stacks of a window (win.stacks), C_Container.UseContainerItem.
local _, ns = ...
local Scan, T = ns.Scan, ns.L

local STEP, PATIENCE = 0.1, 3

-- The vendor is open while the game's own window is on screen and the game has not said the talk ended
-- (the window may still be there for a moment after that).
local away = false
local function AtVendor()
  local f = MerchantFrame
  return not away and type(f) == "table" and f.IsVisible ~= nil and f:IsVisible() and true or false
end

-- A place: open() is the player there now; fits(slot) may this stack go (Scan.Slot's record); limit()
-- how many stacks one click may take, the game's own included; taken(since) did the place take the last
-- stack (since: the money before it was asked for); CLOSED, PART, LIMIT the texts of a work cut short.
local PLACES = {
  { id = "vendor",
    open = AtVendor,
    fits = function(now) return (now.sell or 0) > 0 and not now.noValue end,
    -- what is sold can be bought back while it is among the last sales the vendor keeps: one click never
    -- sells more than that, so all of it can be taken back
    limit = function() return BUYBACK_ITEMS_PER_PAGE or 12 end,
    taken = function(since) return GetMoney() > since end,
    CLOSED = "ST_CELL_CLOSED", PART = "ST_CELL_PART", LIMIT = "ST_CELL_LIMIT" },
}

local job

-- why: the text of a work cut short (nil: done, or nothing of ours was started)
function ns.StopWholeCell(why)
  if not job then return end
  local j = job
  job = nil
  j.ticker:Cancel()
  if why and j.done > 0 then ns.Fail(T.F(j.place[why], j.done, j.total, j.place.limit())) end
end

local function Step()
  local j = job
  if not j.place.open() then return ns.StopWholeCell("CLOSED") end
  if InCombatLockdown() then return ns.StopWholeCell("PART") end
  local last = j.last
  local now = Scan.Slot(last.bag, last.slot)
  if (now and now.itemID == last.itemID) or not j.place.taken(j.since) then
    if GetTime() > j.deadline then ns.StopWholeCell("PART") end
    return
  end
  j.done = j.done + 1
  while true do
    j.i = j.i + 1
    local st = j.list[j.i]
    if not st then return ns.StopWholeCell(j.left > 0 and "LIMIT" or nil) end
    now = Scan.Slot(st.bag, st.slot)
    if now and now.itemID == st.itemID and not now.locked and j.place.fits(now) then
      j.last, j.since, j.deadline = st, GetMoney(), GetTime() + PATIENCE
      C_Container.UseContainerItem(st.bag, st.slot)
      return
    end
  end
end

-- After the game's own right click on a cell (UI\Window.lua, the button's PostClick). st: the stack the
-- cell stands for; since: the money before the click. A cell of one stack, a click with a key held, a
-- place that is not open, an item the place does not take: nothing, the click was the game's alone.
function ns.WholeCell(win, st, since)
  if job or not st or not st.merged or InCombatLockdown() then return end
  if IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown() then return end
  local place
  for _, p in ipairs(PLACES) do
    if p.open() then place = p; break end
  end
  if not place or not place.fits(st) then return end
  local list = {}
  for _, other in ipairs(win.stacks) do
    if other.mergeKey == st.mergeKey and other.key ~= st.key then table.insert(list, other) end
  end
  if #list == 0 then return end
  local total, room = #list + 1, place.limit() - 1
  for i = #list, room + 1, -1 do list[i] = nil end
  job = { place = place, list = list, i = 0, done = 0, total = total, left = total - 1 - #list,
          last = st, since = since or GetMoney(), deadline = GetTime() + PATIENCE }
  job.ticker = C_Timer.NewTicker(STEP, function() ns.Safe("whole cell", Step) end)
end

ns.On("MERCHANT_SHOW", function() away = false end)
ns.On("MERCHANT_CLOSED", function() away = true; ns.StopWholeCell("CLOSED") end)
ns.On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(_, kind)
  if kind == Enum.PlayerInteractionType.Merchant then away = false end
end)
ns.On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(_, kind)
  if kind == Enum.PlayerInteractionType.Merchant then away = true; ns.StopWholeCell("CLOSED") end
end)
