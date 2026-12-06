-- Bag: the bag window - what it is made of, taking over the game's bag opening, and the game events
-- that every open window follows.
local _, ns = ...
local W, St, Scan, T = ns.Window, ns.Style, ns.Scan, ns.L

ns.bankOpen = false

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
    decorateHeader = ns.DecorateSellHeader,
    buttons = function(win, add, f)
      if Scan.KEYRING then
        local k = add(St.RoundButton(f, "Interface\\Icons\\INV_Misc_Key_14", T.BTN_KEYS))
        k:SetScript("OnClick", function() ns.ToggleKeyring() end)
        win.keysButton = k
      end
      local s = add(St.RoundButton(f, "Interface\\Icons\\INV_Misc_Coin_02", T.BTN_SELL))
      s:SetScript("OnClick", function() ns.Safe("sell", ns.SellAll) end)
      win.sellRound = s
      win.mergeButton = ns.MergeButton(add, f)
      local o = add(St.RoundButton(f, "Interface\\Icons\\Trade_Engineering", T.BTN_SETTINGS))
      o:SetScript("OnClick", function() if ns.OpenSettings then ns.OpenSettings() end end)
    end,
    onLabelClick = function(win, group) ns.MoveGroup(win, group) end,
    labelHint = function() return ns.bankOpen and T.CLICK_TO_BANK or nil end,
    -- also called after a change of settings: the buttons show what is on now
    onOpen = function(win)
      win.sellRound:SetShown(ns.SellShown())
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
local req
local function Resolve()
  local r = req
  req = nil
  if not r then return end
  local bag = ns.bag
  if r.kind == "toggle" then
    bag:Toggle("player")
  elseif r.kind == "open" then
    if not bag:IsShown() then bag:Open(r.who or "player") end
  elseif bag:IsShown() and (r.who == nil or bag.opener == r.who) then
    bag:Close()        -- a window closes the bag it opened; a bag the player opened stays
  end
end
local function Request(kind, who)
  if not req then ns.NextFrame("bag open", Resolve) end
  req = { kind = kind, who = who }
end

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
  Hook("CloseAllBags", function(frame) Request("close", frame) end)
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
end
ns.On("BAG_UPDATE_DELAYED", function() if ns.active and ns.bag then ns.NextFrame("bags", BagsChanged) end end)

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
