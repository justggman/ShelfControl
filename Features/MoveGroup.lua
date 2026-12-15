-- MoveGroup: the player's key (ns.ModDown) + a click on a group label (or a one-group section header, or
-- the exchange button that the key puts in place of the group's «+») while the bank is open - every stack of that
-- group in this window goes to the other one. One stack at a time: pick it up, put it into a free slot
-- that can take it, wait until both slots are unlocked. A stack that is locked or has no slot to go to is
-- left and the rest goes on; one line in chat at the end says how many moved when not all did.
local _, ns = ...
local S, Scan, G, T = ns.Store, ns.Scan, ns.Groups, ns.L

local mover
function ns.MovingGroup() return mover ~= nil end

-- The move ends here: done, or the bank closed under it (the caller gives no text then).
function ns.StopMoveGroup(text)
  local m = mover
  if not m then return end
  mover = nil
  m.ticker:Cancel()
  ns.QueueStackCollection(0.2)
  if m.moved < m.total then ns.Print(T.F(text or "ST_MOVE_BANK_CLOSED", m.moved, m.total)) end
end

local function Locked(bag, slot)
  local info = C_Container.GetContainerItemInfo(bag, slot)
  return info and info.isLocked
end

local function Step()
  local m = mover
  if not ns.bankOpen then return ns.StopMoveGroup() end
  local last = m.last
  if last and (Locked(last[1], last[2]) or Locked(last[3], last[4])) then return end
  if GetCursorInfo and GetCursorInfo() then return end
  while true do
    m.i = m.i + 1
    local st = m.list[m.i]
    if not st then return ns.StopMoveGroup(m.full and "ST_MOVE_FULL" or "ST_MOVE_PART") end
    local now = Scan.Slot(st.bag, st.slot)
    if now and now.itemID == st.itemID and not now.locked then
      local _, _, freeSlots = Scan.Read(m.to.opts.bags())
      local family = C_Item.GetItemFamily and C_Item.GetItemFamily(st.itemID) or 0
      local dest = S.FreeSlotFor(family, freeSlots)
      if dest then
        C_Container.PickupContainerItem(st.bag, st.slot)
        C_Container.PickupContainerItem(dest.bag, dest.slot)
        if GetCursorInfo and GetCursorInfo() then    -- the game did not take it there: back to its slot
          ClearCursor()
          m.last = { st.bag, st.slot, st.bag, st.slot }
        else
          m.moved = m.moved + 1
          m.last = { st.bag, st.slot, dest.bag, dest.slot }
        end
        return
      end
      m.full = true     -- no slot for this one; a later stack may still fit a profession bag
    end
  end
end

function ns.MoveGroup(from, group)
  if not ns.bankOpen then ns.Fail(T.ST_MOVE_NEED_BANK); return end
  if mover then return end
  if GetCursorInfo and GetCursorInfo() then ns.Fail(T.ST_MOVE_CURSOR); return end
  from:Scan()
  local list = {}
  for _, st in ipairs(from.stacks) do
    if st.group == group and not from:IsPinned(st.itemID) then table.insert(list, st) end
  end
  if #list == 0 then ns.Fail(T.F("ST_MOVE_NOTHING", G.GroupName(group))); return end
  mover = { list = list, total = #list, i = 0, moved = 0, to = ns.OtherWindow(from) }
  mover.ticker = C_Timer.NewTicker(0.15, function() ns.Safe("move group", Step) end)
end
