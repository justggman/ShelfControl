-- Bank: the bank window (same groups, look, «Pinned», search and «Empty» as the bag) and its own
-- buttons: buy a bank slot, bank bags.
local _, ns = ...
local W, St, Scan, T = ns.Window, ns.Style, ns.Scan, ns.L

local CHAR_BANK = Enum and Enum.BankType and Enum.BankType.Character
local BANK_BAG_CONTAINER = Enum and Enum.BagIndex and (Enum.BagIndex.Characterbanktab or Enum.BagIndex.CharacterBankTab)

---------------------------------------------------------------- buying a bank slot
-- WoW Forever: a bank slot (character bank tab) is bought by the game's own purchase button
-- (the purchase is protected); its confirmation does the buying. An older client: PurchaseSlot
-- behind the game's confirmation dialog.
local function NextSlotCost()
  if C_Bank and CHAR_BANK and C_Bank.CanPurchaseBankTab then
    if not C_Bank.CanPurchaseBankTab(CHAR_BANK) then return nil end
    local data = C_Bank.FetchNextPurchasableBankTabData and C_Bank.FetchNextPurchasableBankTabData(CHAR_BANK)
    return data and data.tabCost, data and data.canAfford
  end
  if GetNumBankSlots and GetBankSlotCost then
    local n, full = GetNumBankSlots()
    if full then return nil end
    local cost = GetBankSlotCost(n)
    return cost, (GetMoney() >= cost)
  end
end

local function BuyTooltip(self)
  local cost, canAfford = NextSlotCost()
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetText(T.BTN_BUY_SLOT, 1, 0.82, 0)
  if cost then
    local money = St.Money(cost)
    if canAfford == false then GameTooltip:AddLine(T.F("BUY_NO_MONEY", money), 1, 0.3, 0.2)
    else GameTooltip:AddLine(T.F("BUY_PRICE", money), 1, 1, 1) end
  else
    GameTooltip:AddLine(T.BUY_ALL, 0.62, 0.62, 0.62)
  end
  GameTooltip:Show()
end

local function MakeBuyButton(win, add, f)
  local b = add(St.RoundButton(f, "Interface\\Icons\\INV_Misc_Coin_01", T.BTN_BUY_SLOT))
  b:SetScript("OnEnter", BuyTooltip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local overlay
  if CHAR_BANK then
    local ok, o = pcall(CreateFrame, "Button", nil, b, "BankPanelPurchaseButtonScriptTemplate")
    if ok and o then
      overlay = o
      o:SetAttribute("overrideBankType", CHAR_BANK)
      o:SetAllPoints(b)
      o:SetFrameLevel(b:GetFrameLevel() + 5)
      o:SetScript("OnEnter", function() BuyTooltip(b) end)
      o:SetScript("OnLeave", function() GameTooltip:Hide() end)
      for _, region in ipairs({ o:GetRegions() }) do if region.SetAlpha then region:SetAlpha(0) end end
    end
  end
  if not overlay then
    b:SetScript("OnClick", function()
      if not NextSlotCost() then ns.Fail(T.BUY_ALL); return end
      if StaticPopup_Show then StaticPopup_Show("CONFIRM_BUY_BANK_SLOT") end
    end)
  end
  win.buyButton, win.buyOverlay = b, overlay
end

---------------------------------------------------------------- bank bags
-- Slots for bags in the bank: WoW Forever keeps them in a container (slot 1 is the bank itself);
-- an older client has inventory slots per bank bag.
local function BankBagSlots()
  local list = {}
  if BANK_BAG_CONTAINER and C_Bank and C_Bank.FetchMaxNumBankTabs and CHAR_BANK then
    local max = C_Bank.FetchMaxNumBankTabs(CHAR_BANK) or 0
    local bought = C_Bank.FetchPurchasedBankTabData and C_Bank.FetchPurchasedBankTabData(CHAR_BANK) or {}
    for slot = 2, max do
      local info = bought[slot] and C_Container.GetContainerItemInfo(BANK_BAG_CONTAINER, slot)
      table.insert(list, { bought = bought[slot] ~= nil, icon = info and info.iconFileID, hasBag = info ~= nil,
        pickup = function() C_Container.PickupContainerItem(BANK_BAG_CONTAINER, slot) end,
        tooltip = function() GameTooltip:SetBagItem(BANK_BAG_CONTAINER, slot) end,
        free = info and C_Container.GetContainerNumFreeSlots(Enum.BagIndex.CharacterBankTab_1 + slot - 1) })
    end
  elseif BankButtonIDToInvSlotID and NUM_BANKBAGSLOTS then
    local owned = GetNumBankSlots and GetNumBankSlots() or 0
    for i = 1, NUM_BANKBAGSLOTS do
      local inv = BankButtonIDToInvSlotID(i, 1)
      local icon = GetInventoryItemTexture("player", inv)
      table.insert(list, { bought = i <= owned, icon = icon, hasBag = icon ~= nil,
        pickup = function() if CursorHasItem() then PutItemInBag(inv) else PickupBagFromSlot(inv) end end,
        tooltip = function() GameTooltip:SetInventoryItem("player", inv) end })
    end
  end
  return list
end

local bagsPopup
local function RefreshBankBags()
  local p = bagsPopup
  if not p or not p:IsShown() then return end
  local list = BankBagSlots()
  for i, d in ipairs(list) do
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
  for i = #list + 1, #p.slots do p.slots[i]:Hide() end
  p:SetSize(math.max(1, #list) * 43 + 13, 56)
end

local function ToggleBankBags(win)
  if not bagsPopup then
    local p = CreateFrame("Frame", nil, win.frame)
    p:SetFrameLevel(win.frame:GetFrameLevel() + 60)
    p:EnableMouse(true)
    local bg = p:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.04, 0.035, 0.03, 0.97)
    p.slots = {}
    p:Hide()
    p:SetScript("OnShow", RefreshBankBags)
    bagsPopup = p
  end
  if bagsPopup:IsShown() then bagsPopup:Hide(); return end
  bagsPopup:ClearAllPoints()
  bagsPopup:SetPoint("BOTTOMRIGHT", win.frame, "TOPRIGHT", 0, 4)
  bagsPopup:Show()
end

---------------------------------------------------------------- the window
local function MakeBank()
  return W.New({
    key = "bank",
    name = ns.PREFIX .. "Bank",
    title = T.BANK_TITLE,
    portrait = "Interface\\Icons\\INV_Misc_Bag_10",
    bags = Scan.BankBags,
    defaultPosition = { point = "TOPLEFT", x = 40, y = -100 },
    buttons = function(win, add, f)
      MakeBuyButton(win, add, f)
      local bb = add(St.RoundButton(f, "Interface\\Icons\\INV_Misc_Bag_10", T.BTN_BANK_BAGS))
      bb:SetScript("OnClick", function() ToggleBankBags(win) end)
    end,
    onLabelClick = function(win, group) ns.MoveGroup(win, group) end,
    labelHint = function() return T.CLICK_TO_BAGS end,
    onClose = function()
      ns.StopMoveGroup()
      if bagsPopup then bagsPopup:Hide() end
      if ns.bankOpen then
        if C_Bank and C_Bank.CloseBankFrame then C_Bank.CloseBankFrame() elseif CloseBankFrame then CloseBankFrame() end
      end
    end,
  })
end

-- The game's bank window is moved under a hidden parent instead of being hidden: hiding it would
-- close the bank interaction.
local hidden = CreateFrame("Frame")
hidden:Hide()

ns.OnStart(function()
  ns.bank = MakeBank()
  ns.windows = ns.windows or {}
  table.insert(ns.windows, ns.bank)
  if BankFrame then BankFrame:SetParent(hidden) end
end)

ns.On("BANKFRAME_OPENED", function()
  if not ns.active then return end
  ns.bankOpen = true
  ns.HandingChanged()
  if BankFrame then BankFrame:SetParent(hidden) end
  -- bank data arrives a moment after the event
  ns.NextFrame("bank", function()
    if not ns.bankOpen then return end
    ns.bank:Open("bank")
    if not ns.bag:IsShown() then ns.bag:Open("bank") end
  end)
end)

local function BankClosed()
  if not ns.active or not ns.bankOpen then return end
  ns.bankOpen = false
  ns.StopMoveGroup()
  if ns.bank:IsShown() then ns.bank:Close() end
  if ns.bag:IsShown() and ns.bag.opener == "bank" then ns.bag:Close() end
  ns.HandingChanged()
end
ns.On("BANKFRAME_CLOSED", BankClosed)

-- The player walked away from the banker: the game ends the interaction with this event and hides its
-- bank window, whose OnHide then closes the bank (C_Bank.CloseBankFrame, and BANKFRAME_CLOSED with it).
-- That window is under a hidden parent here and gets no OnHide, so the add-on closes the bank itself.
-- Without this the bank stayed open for the add-on, and the bag kept every stack in its own cell.
local BANKERS = {}
for _, name in ipairs({ "Banker", "CharacterBanker", "AccountBanker" }) do
  local t = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType[name]
  if t then BANKERS[t] = true end
end
ns.On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(_, kind)
  if not BANKERS[kind] or not ns.bankOpen then return end
  BankClosed()
  if C_Bank and C_Bank.CloseBankFrame then C_Bank.CloseBankFrame() elseif CloseBankFrame then CloseBankFrame() end
end)

local function UpdateBank()
  if ns.bank:IsShown() then ns.bank:Update(); RefreshBankBags() end
end
local function BankChanged()
  if ns.active and ns.bank and ns.bank:IsShown() then ns.NextFrame("bank", UpdateBank) end
end
local function BankLock() ns.bank:LockChanged() end
ns.On("ITEM_LOCK_CHANGED", function()
  if ns.active and ns.bank and ns.bank:IsShown() then ns.NextFrame("bank", BankLock) end
end)
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED", "PLAYERBANKBAGSLOTS_CHANGED",
                     "BANK_TABS_CHANGED", "BAG_CONTAINER_UPDATE" }) do
  ns.On(e, BankChanged)
end
