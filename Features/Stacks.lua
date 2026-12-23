-- Stacks: when the bag shows all the stacks of an item as one cell.
-- The rule: they are one cell while the setting «merge» is on, except while a window is open in which
-- things are handed over by the stack - the bank, a trade, the mailbox, the auction house. There every
-- stack has its own cell, so a part can be given away or a stack split. The bank window never merges.
-- With grouping on, compatible partial stacks also collect inside the currently accessible window, and what
-- lies in an ordinary bag goes to the bag made for it (herbs, reagents, ammo...) once that one has room.
local _, ns = ...
local St, T, S, Scan = ns.Style, ns.L, ns.Store, ns.Scan

-- The game's hand-over windows (the bank is ns.bank, Features\Bank.lua). Checked on the frames themselves,
-- never kept as an event flag: in WoW Forever closing the mailbox or the auction house (or walking away)
-- goes through PlayerInteractionFrameManager and does not always send MAIL_CLOSED or AUCTION_HOUSE_CLOSED.
local HAND_FRAMES = {
  { "trade",   "TradeFrame" },
  { "mail",    "MailFrame" },
  { "auction", "AuctionHouseFrame" },
}

local function HandFrame()
  for _, h in ipairs(HAND_FRAMES) do
    local f = _G[h[2]]
    if type(f) == "table" and f.IsVisible and f:IsVisible() then return h[1] end
  end
end

function ns.HandingBy()
  if ns.bank and ns.bank:IsShown() then return "bank" end
  return HandFrame()
end

function ns.HandingOver() return ns.HandingBy() ~= nil end
function ns.MergeNow() return ns.Opt("merge") and not ns.HandingOver() end

local C = C_Container
local STEP, PATIENCE = 0.2, 1
local queued, pending, taking
local misfits = {}   -- items the game would not put into a bag made for them: not tried again this session

local function Target()
  if not ns.active or not ns.Opt("merge") or HandFrame() then return end
  local win = ns.bag
  if ns.bankOpen then win = ns.bank end
  if win and win:IsShown() then return win end
end

local function SlotCount(st)
  local info = C.GetContainerItemInfo(st.bag, st.slot)
  if info and info.isLocked then return nil end
  if not info then return 0 end
  if info.hyperlink == st.link and info.isBound == st.bound then return info.stackCount end
end

-- The bags of the window, the ones that take only some things first: stacks collect there, not out of them.
-- Second: the free slots of those bags (S.HomeSlotFor); third: the ordinary bags.
local function SortedBags(win)
  local bags, free, ordinary = {}, {}, {}
  for _, bag in ipairs(win.opts.bags()) do
    local _, family = C.GetContainerNumFreeSlots(bag)
    family = family or 0
    local fifth = Enum.BagIndex ~= nil and bag == Enum.BagIndex.ReagentBag
    if Scan.BagType(family, fifth) then
      table.insert(bags, bag)
      for slot = 1, C.GetContainerNumSlots(bag) or 0 do
        if not C.GetContainerItemInfo(bag, slot) then
          table.insert(free, { bag = bag, slot = slot, family = family, reagent = fifth and family == 0 })
        end
      end
    else
      table.insert(ordinary, bag)
    end
  end
  for _, bag in ipairs(ordinary) do table.insert(bags, bag) end
  return bags, free, ordinary
end

-- May this slot's stack be moved by the add-on: not locked, not a part the player split off.
local function Movable(win, bag, slot, info)
  local id = info and info.itemID
  return id and info.hyperlink and info.stackCount and not info.isLocked
    and not (win.splitItems and win.splitItems[id])
    and not (win.fresh and win.fresh[bag .. ":" .. slot] == id)
end

-- A stack in an ordinary bag whose own bag has a free slot. A bag's family is what it holds, not where
-- it goes, so bags and quivers (item classes 1 and 11) stay.
local function FindHome(win, free, ordinary)
  if #free == 0 then return end
  for _, bag in ipairs(ordinary) do
    for slot = 1, C.GetContainerNumSlots(bag) or 0 do
      local info = C.GetContainerItemInfo(bag, slot)
      if Movable(win, bag, slot, info) and not misfits[info.itemID] then
        local link, bound, count = info.hyperlink, info.isBound, info.stackCount
        local kind = "home:" .. link .. (bound and ":bound" or ":unbound")
        local cls, _, _, _, _, reagent = select(12, C_Item.GetItemInfo(link))
        if cls and cls ~= 1 and cls ~= 11 and not win.stackRefused[kind] then
          local family = C_Item.GetItemFamily and C_Item.GetItemFamily(info.itemID)
          local home = S.HomeSlotFor(family, reagent, free)
          if home then
            return { bag = bag, slot = slot, link = link, bound = bound, count = count, id = info.itemID },
              { bag = home.bag, slot = home.slot, link = link, bound = bound, count = 0 }, count, kind
          end
        end
      end
    end
  end
end

local function FindPair(win, bags)
  local destinations, limits = {}, {}
  for _, bag in ipairs(bags) do
    for slot = 1, C.GetContainerNumSlots(bag) or 0 do
      local info = C.GetContainerItemInfo(bag, slot)
      if Movable(win, bag, slot, info) and not info.hasLoot then
        local link = info.hyperlink
        if limits[link] == nil then
          local _, _, _, _, _, _, _, maxStack = C_Item.GetItemInfo(link)
          limits[link] = maxStack or 0
        end
        local limit, count = limits[link], info.stackCount
        if count > 0 and count < limit then
          local kind = link .. (info.isBound and ":bound" or ":unbound")
          if not win.stackRefused[kind] then
            local src = { bag = bag, slot = slot, link = link, bound = info.isBound, count = count }
            local dst = destinations[kind]
            if dst then return src, dst, math.min(count, limit - dst.count), kind end
            destinations[kind] = src
          end
        end
      end
    end
  end
end

local function Place(src, dst, amount)
  if amount == src.count then C.PickupContainerItem(src.bag, src.slot)
  else C.SplitContainerItem(src.bag, src.slot, amount) end
  if GetCursorInfo() ~= "item" then return false end
  C.PickupContainerItem(dst.bag, dst.slot)
  return not GetCursorInfo()
end

local function Collect()
  if pending then
    local p = pending
    -- Closing the bank makes its slots inaccessible. Never apply a pending bank move to the bags.
    if p.win == ns.bank and not ns.bankOpen then pending = nil
    elseif SlotCount(p.src) == p.src.count - p.amount and SlotCount(p.dst) == p.dst.count + p.amount then
      pending = nil
      if p.win:IsShown() then p.win:Update() end
    elseif GetTime() < p.deadline then
      ns.QueueStackCollection(STEP)
      return
    else
      -- A refusal, including a client that requires hardware input, must not feed its own events back.
      p.refused[p.kind] = true
      pending = nil
    end
  end
  local win = Target()
  if not win or GetCursorInfo() or InCombatLockdown()
      or IsAltKeyDown() or IsControlKeyDown() or IsShiftKeyDown()
      or (MerchantFrame and MerchantFrame:IsVisible()) or ns.MovingGroup() then return end
  win.stackRefused = win.stackRefused or {}
  local bags, free, ordinary = SortedBags(win)
  local src, dst, amount, kind = FindPair(win, bags)
  if not src then src, dst, amount, kind = FindHome(win, free, ordinary) end
  if not src then return end
  pending = { win = win, src = src, dst = dst, amount = amount, kind = kind,
              refused = win.stackRefused, deadline = GetTime() + PATIENCE }
  taking = true
  local placed
  ns.Safe("collect stacks", function() placed = Place(src, dst, amount) end)
  -- The cursor was empty on entry. If the destination refused the drop, return our own item.
  if GetCursorInfo() == "item" then
    ClearCursor()
    if src.id then misfits[src.id] = true end
  end
  taking = nil
  if not placed then
    win.stackRefused[kind] = true
    pending = nil
  end
  ns.QueueStackCollection(STEP)
end

function ns.QueueStackCollection(delay)
  if not pending and not Target() then return end
  delay = delay or 0
  if queued and queued.due <= GetTime() + delay then return end
  local request = { due = GetTime() + delay }
  queued = request
  C_Timer.After(delay, function()
    if queued ~= request then return end
    queued = nil
    ns.Safe("collect stacks", Collect)
  end)
end

for _, event in ipairs({ "BAG_UPDATE_DELAYED", "BAG_CONTAINER_UPDATE", "PLAYERBANKSLOTS_CHANGED",
                         "PLAYERBANKBAGSLOTS_CHANGED", "BANK_TABS_CHANGED", "ITEM_LOCK_CHANGED",
                         "GET_ITEM_INFO_RECEIVED", "CURSOR_CHANGED", "PLAYER_REGEN_ENABLED",
                         "MODIFIER_STATE_CHANGED", "MERCHANT_CLOSED" }) do
  ns.On(event, function() ns.QueueStackCollection(STEP) end)
end

-- A hand-over window opened or closed: the bag merges or parts its stacks at once.
function ns.HandingChanged()
  if not ns.active then return end
  if ns.Opt("merge") and ns.bag and ns.bag:IsShown() then ns.bag:Relayout() end
  ns.UpdateMergeButton()
  ns.QueueStackCollection()
end

-- A part of a stack on the cursor (the game's Shift-click, C_Container.SplitContainerItem): where it was
-- split from, ns.split = { bag, slot, id }. Dropped on a «+», a name, a header or the ground of its window it
-- goes into a free slot (W:SplitHere), and where it lands it keeps a cell of its own until the window closes
-- (W:Scan). Forgotten once a new item is taken onto the cursor, or a moment after the part was let go.
if C_Container and C_Container.SplitContainerItem then
  hooksecurefunc(C_Container, "SplitContainerItem", function(bag, slot)
    if taking or GetCursorInfo() ~= "item" then return end
    local info = C_Container.GetContainerItemInfo(bag, slot)
    ns.split = info and info.itemID and { bag = bag, slot = slot, id = info.itemID } or nil
    if not ns.split then return end
    for _, win in ipairs(ns.windows or {}) do
      if win:IsShown() and win.byKey and win.byKey[bag .. ":" .. slot] then
        win.splitItems = win.splitItems or {}
        win.splitItems[info.itemID] = true
      end
    end
  end)
end
ns.On("CURSOR_CHANGED", function()
  local sp = ns.split
  if not sp then return end
  if GetCursorInfo and GetCursorInfo() then
    if sp.landed then ns.split = nil end       -- another item taken after the part was let go
  elseif not sp.landed then
    sp.landed = GetTime()
  end
end)
-- The part let go a while ago: no new slot of it will come now (it went back onto its stack).
function ns.SplitLanding()
  local sp = ns.split
  if sp and sp.landed and GetTime() - sp.landed > 2 then ns.split = nil end
  return ns.split
end

local hooked = {}
local function Changed() ns.Safe("stacks", ns.HandingChanged) end
local function HookHandFrames()
  for _, h in ipairs(HAND_FRAMES) do
    local f = _G[h[2]]
    if type(f) == "table" and not hooked[f] and f.HookScript then
      hooked[f] = true
      f:HookScript("OnShow", Changed)
      f:HookScript("OnHide", Changed)
    end
  end
end
ns.OnStart(HookHandFrames)
ns.On("ADDON_LOADED", HookHandFrames)
ns.On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(_, kind)
  if Enum.PlayerInteractionType.Merchant == kind then ns.QueueStackCollection(STEP) end
end)

---------------------------------------------------------------- the round button of the bag
local button

-- The button says only why it seems not to work: the setting is on and the stacks are apart all the same.
local function Tip()
  if ns.Opt("merge") and ns.HandingOver() then return T.BTN_MERGE_FORCED end
end

-- Bright while stacks are merged now, grey while every stack is shown.
function ns.UpdateMergeButton()
  if button then button.icon:SetDesaturated(not ns.MergeNow()) end
end

-- add: the toolbar's own way to take a button (UI\Window.lua, W.New).
function ns.MergeButton(add, frame)
  button = add(St.RoundButton(frame, "Interface\\Icons\\INV_Crate_01", T.BTN_MERGE, Tip))
  button:SetScript("OnClick", function(b)
    ns.SetOpt("merge", not ns.Opt("merge"))
    if GameTooltip:IsOwned(b) then b:GetScript("OnEnter")(b) end
  end)
  return button
end
