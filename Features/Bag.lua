-- Bag: the bag window - what it is made of, taking over the game's bag opening, and the game events
-- that every open window follows. Also the strip of bag slots, which the bank window has too.
local _, ns = ...
local W, St, Scan, T = ns.Window, ns.Style, ns.Scan, ns.L

ns.bankOpen = false

---------------------------------------------------------------- bag slots
-- A strip over a window with the slots its bags sit in (the bag's, the bank's). list() gives each slot as
-- { bought, icon, hasBag, pickup, tooltip, free }. A click, a drag or a drop calls pickup: as on the game's
-- own bag slot, the bag on the cursor goes into the slot (the game swaps it with the one there) or the bag
-- there is picked up.
function ns.BagSlots(win, list)
  local p = CreateFrame("Frame", nil, win.frame)
  p:SetFrameLevel(win.frame:GetFrameLevel() + 60)
  p:EnableMouse(true)
  p:SetClampedToScreen(true)
  local bg = p:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.04, 0.035, 0.03, 0.97)
  p.slots = {}
  p:Hide()
  p:SetPoint("BOTTOMRIGHT", win.frame, "TOPRIGHT", 0, 4)
  function p.Refresh()
    if not p:IsShown() then return end
    local slots = list()
    for i, d in ipairs(slots) do
      local b = p.slots[i]
      if not b then
        b = CreateFrame("Button", nil, p)
        b:SetSize(36, 36)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:RegisterForDrag("LeftButton")
        b.bg = b:CreateTexture(nil, "BACKGROUND")
        b.bg:SetAllPoints()
        St.SlotBackground(b.bg)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        b.count = St.Text(b, "NumberFontNormal")
        b.count:SetPoint("BOTTOMRIGHT", -2, 2)
        local function Pick(self) if self.data and self.data.bought then self.data.pickup() end end
        b:SetScript("OnClick", Pick)
        b:SetScript("OnDragStart", Pick)
        b:SetScript("OnReceiveDrag", Pick)
        -- a bag shows its own tooltip, a slot not bought yet says so, an empty bought one says nothing
        b:SetScript("OnEnter", function(self)
          if self.data.bought and not self.data.hasBag then return end
          GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
          if self.data.hasBag then self.data.tooltip(self) else GameTooltip:SetText(T.NOT_PURCHASED, 0.62, 0.62, 0.62) end
          GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        p.slots[i] = b
      end
      b.data = d
      b.icon:SetTexture(d.icon)
      b.icon:SetShown(d.icon ~= nil)
      b.bg:SetDesaturated(not d.bought)
      b:SetAlpha(d.bought and 1 or 0.4)
      b.count:SetText(d.free or "")
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", p, "TOPLEFT", 10 + (i - 1) * 43, -10)
      b:Show()
    end
    for i = #slots + 1, #p.slots do p.slots[i]:Hide() end
    p:SetSize(math.max(1, #slots) * 43 + 13, 56)
  end
  p:SetScript("OnShow", p.Refresh)
  return p
end

-- A bag slot that is an inventory slot of the character. bag: the container it holds, for its free slots.
function ns.InventoryBagSlot(inv, bought, bag)
  local icon = GetInventoryItemTexture("player", inv)
  return { bought = bought, icon = icon, hasBag = icon ~= nil,
    pickup = function() if CursorHasItem() then PutItemInBag(inv) else PickupBagFromSlot(inv) end end,
    tooltip = function() GameTooltip:SetInventoryItem("player", inv) end,
    free = icon and bag and C_Container.GetContainerNumFreeSlots(bag) or nil }
end

-- The character's bag slots: bags 1-4 and the reagent bag (the backpack has no slot).
local function PlayerBagSlots()
  local list = {}
  for bag = 1, Scan.LAST_BAG do
    table.insert(list, ns.InventoryBagSlot(C_Container.ContainerIDToInventoryID(bag), true, bag))
  end
  return list
end

---------------------------------------------------------------- the window
local function MakeBag()
  local bag = W.New({
    key = "bag",
    name = ns.PREFIX .. "Bag",
    title = T.BAG_TITLE,
    portrait = "Interface\\Icons\\INV_Misc_Bag_08",
    bags = Scan.PlayerBags,
    newItems = true,
    merge = ns.MergeNow,
    defaultPosition = { point = "BOTTOMRIGHT", x = -80, y = 110 },
    buttons = function(win, add, f)
      win.bagSlots = ns.BagSlots(win, PlayerBagSlots)
      local b = add(St.RoundButton(f, "Interface\\Icons\\INV_Misc_Bag_10", T.BTN_BAGS))
      win.bagsButton = b
      b:SetScript("OnClick", function()
        ns.HideKeyring()   -- one strip over the bag at a time: the two would lie over each other
        win.bagSlots:SetShown(not win.bagSlots:IsShown())
      end)
      if Scan.KEYRING then
        local k = add(St.RoundButton(f, "Interface\\Icons\\INV_Misc_Key_14", T.BTN_KEYS))
        k:SetScript("OnClick", function() ns.ToggleKeyring() end)
        win.keysButton = k
      end
      win.mergeButton = ns.MergeButton(add, f)
      local o = add(St.RoundButton(f, "Interface\\Icons\\Trade_Engineering", T.BTN_SETTINGS))
      win.settingsButton = o
      o:SetScript("OnClick", function() ns.Setup.Toggle() end)
    end,
    onLabelClick = function(win, group) ns.MoveGroup(win, group) end,
    labelHint = function() return ns.bankOpen and T.CLICK_TO_BANK or nil end,
    -- also called after a change of settings: the buttons show what is on now
    onOpen = function(win)
      ns.UpdateMergeButton()
    end,
    onClose = function(win)
      -- What the player has seen is not new any more: the game's own bag forgets its new items the same
      -- way when it closes (ContainerFrame.lua, UpdateNewItemList).
      if C_NewItems and C_NewItems.RemoveNewItem then
        for _, b in ipairs(win.opts.bags()) do
          for slot = 1, C_Container.GetContainerNumSlots(b) or 0 do C_NewItems.RemoveNewItem(b, slot) end
        end
      end
      ns.HideKeyring()
      win.bagSlots:Hide()
    end,
  })
  ns.MakeKeyring(bag)
  return bag
end

---------------------------------------------------------------- taking over the game's bag opening
local hidden = CreateFrame("Frame")
hidden:Hide()

local function ParkBlizzardBags()
  for i = 1, 13 do
    local f = _G["ContainerFrame" .. i]
    if f then f:SetParent(hidden) end
  end
  if ContainerFrameCombinedBags then ContainerFrameCombinedBags:SetParent(hidden) end
end

-- The game's bag functions call each other: «toggle all bags» closes or opens every bag, and a window's
-- «open all bags» opens the backpack by toggling it. A hook runs when its function returns, so the hook
-- of the function that was called from outside runs last: of the requests of one frame the last one is
-- acted on, on the next frame. who: the window that asked (a frame), nothing when no window did.
-- Which windows open the bag is the player's choice (ns.OpensWith, Features\OpenWith.lua).
local req
local function Resolve()
  local r = req
  req = nil
  if not r then return end
  local bag = ns.bag
  if r.kind == "toggle" then
    bag:Toggle("player")
  elseif r.kind == "open" then
    local was = bag.opener
    if not bag:IsShown() then
      if ns.OpensWith(r.who) then bag:Open(r.who or "player") end
    elseif r.who and type(was) == "table" and was ~= r.who and not was:IsVisible() then
      -- the window that opened the bag was closed for this one (the game makes room for a window so):
      -- the bag is this one's now, or closes as the other one's
      if ns.OpensWith(r.who) then bag.opener = r.who else bag:Close() end
    end
  elseif bag:IsShown() and (r.who == nil or bag.opener == r.who) then
    bag:Close()        -- a window closes the bag it opened; a bag the player opened stays
  end
end
local function Request(kind, who)
  if not req then ns.NextFrame("bag open", Resolve) end
  req = { kind = kind, who = who }
end
ns.RequestBag = Request

local function Hook(name, fn)
  if type(_G[name]) == "function" then hooksecurefunc(name, function(...) ns.Safe(name, fn, ...) end) end
end

local function TakeOver()
  ParkBlizzardBags()
  Hook("ToggleAllBags", function() Request("toggle") end)
  Hook("ToggleBackpack", function() Request("toggle") end)
  Hook("ToggleBag", function(id)
    if Scan.KEYRING and id == Scan.KEYRING then ns.ToggleKeyring() else Request("toggle") end
  end)
  Hook("OpenAllBags", function(frame) Request("open", frame) end)
  Hook("OpenBackpack", function() Request("open") end)
  -- (the mailbox closes every bag, of no window: ns.ClosingWindow says it is the mailbox's)
  Hook("CloseAllBags", function(frame) Request("close", frame or ns.ClosingWindow()) end)
  Hook("CloseBackpack", function() Request("close") end)
end

-- Item buttons for every bag slot and every key, made while there is no fight (in combat this does nothing).
local function WarmUp()
  local total = 0
  for _, b in ipairs(Scan.PlayerBags()) do total = total + (C_Container.GetContainerNumSlots(b) or 0) end
  ns.bag:WarmPool(total)
  ns.WarmKeyring()
end

ns.OnStart(function()
  ns.bag = MakeBag()
  ns.windows = ns.windows or {}
  table.insert(ns.windows, 1, ns.bag)
  TakeOver()
  WarmUp()
end)

---------------------------------------------------------------- what the game tells
-- The bags changed: the open window takes it in. (The bags fill a moment after login, so the buttons
-- are topped up here too.)
local function BagsChanged()
  WarmUp()
  if ns.bag:IsShown() then ns.bag:Update() end
  if ns.KeyringShown() then ns.RefreshKeyring() end
  ns.bag.bagSlots.Refresh()
end
-- A fight begins. The game sends this while buttons can still be moved: a bag that is not open is laid
-- out now, hidden, so that opened in the fight it shows the items. In a fight no layout can be made
-- (W:Relayout), and a bag not opened since the login stayed empty.
ns.On("PLAYER_REGEN_DISABLED", function()
  if ns.active and ns.bag and not ns.bag:IsShown() then ns.bag:Relayout() end
end)
-- (BAG_CONTAINER_UPDATE: a bag was put into a bag slot or taken out)
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "BAG_CONTAINER_UPDATE" }) do
  ns.On(e, function() if ns.active and ns.bag then ns.NextFrame("bags", BagsChanged) end end)
end

local function LockChanged()
  ns.bag:LockChanged()
  ns.RepaintKeyring()
end
ns.On("ITEM_LOCK_CHANGED", function() if ns.active and ns.bag and ns.bag:IsShown() then ns.NextFrame("bags", LockChanged) end end)

-- Money, currencies, cooldowns and the game's list of new items: every open window shows them again.
local function Repaint()
  if ns.active then ns.RepaintAll() end
end
ns.On("BAG_UPDATE_COOLDOWN", Repaint)
-- (once a frame: forgetting the new items of a closing bag may fire this for every slot)
ns.On("BAG_NEW_ITEMS_UPDATED", function() if ns.active then ns.NextFrame("new items", Repaint) end end)
ns.On("PLAYER_MONEY", Repaint)
ns.On("CURRENCY_DISPLAY_UPDATE", Repaint)
ns.On("GET_ITEM_INFO_RECEIVED", function()
  -- a group may depend on item data that was not loaded yet; only right after opening, later the
  -- layout stays as it is until the next opening
  for _, w in ipairs(ns.windows or {}) do
    if w.pending and w:IsShown() and not w.relayoutQueued and GetTime() - (w.openedAt or 0) < 5 then
      w.relayoutQueued = true
      C_Timer.After(0.3, function() w.relayoutQueued = nil; if w:IsShown() then w:Relayout() end end)
    end
  end
end)
