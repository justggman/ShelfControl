-- MoveGroup: the player's key (ns.ModDown) + a click on a group label (or a one-group section header)
-- while the bank is open - every stack of that group in this window goes to the other one. One stack at
-- a time: pick it up, put it into a free slot that can take it, wait until both slots are unlocked.
local _, ns = ...
local S, Scan, G, T = ns.Store, ns.Scan, ns.Groups, ns.L

local mover

-- why: the reason the move stopped short (nil: it is done, or nobody needs to be told)
function ns.StopMoveGroup(why)
  if mover then mover.ticker:Cancel(); mover = nil end
  if why then ns.Fail(why) end
end

local function Locked(bag, slot)
  local info = C_Container.GetContainerItemInfo(bag, slot)
  return info and info.isLocked
end

function ns.MoveGroup(from, group)
  if not ns.bankOpen then ns.Fail(T.ST_MOVE_NEED_BANK); return end
  if mover then return end
  if GetCursorInfo and GetCursorInfo() then ns.Fail(T.ST_MOVE_CURSOR); return end
  local to = ns.OtherWindow(from)
  from:Scan()
  local list = {}
  for _, st in ipairs(from.stacks) do
    if st.group == group and not st.locked and not from:IsPinned(st.itemID) then table.insert(list, st) end
  end
  if #list == 0 then ns.Fail(T.F("ST_MOVE_NOTHING", G.GroupName(group))); return end
  local i, moved, last = 0, 0, nil
  mover = { ticker = C_Timer.NewTicker(0.15, function()
    if not ns.bankOpen then return ns.StopMoveGroup(T.F("ST_MOVE_BANK_CLOSED", moved, #list)) end
    if last and (Locked(last[1], last[2]) or Locked(last[3], last[4])) then return end
    if GetCursorInfo and GetCursorInfo() then return end
    i = i + 1
    local st = list[i]
    if not st then return ns.StopMoveGroup() end
    local now = Scan.Slot(st.bag, st.slot)
    if not now or now.itemID ~= st.itemID or now.locked then return end
    local _, _, freeSlots = Scan.Read(to.opts.bags())
    local family = C_Item.GetItemFamily and C_Item.GetItemFamily(st.itemID) or 0
    local dest = S.FreeSlotFor(family, freeSlots)
    if not dest then return ns.StopMoveGroup(T.F("ST_MOVE_FULL", moved, #list)) end
    C_Container.PickupContainerItem(st.bag, st.slot)
    C_Container.PickupContainerItem(dest.bag, dest.slot)
    if GetCursorInfo and GetCursorInfo() then
      ClearCursor()
      return ns.StopMoveGroup(T.F("ST_MOVE_REFUSED", st.name or "?", moved))
    end
    moved = moved + 1
    last = { st.bag, st.slot, dest.bag, dest.slot }
  end) }
end
