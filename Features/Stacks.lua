-- Stacks: when the bag shows all the stacks of an item as one cell.
-- The rule: they are one cell while the setting «merge» is on, except while a window is open in which
-- things are handed over by the stack - the bank, a trade, the mailbox, the auction house. There every
-- stack has its own cell, so a part can be given away or a stack split. The bank window never merges.
local _, ns = ...
local St, T = ns.Style, ns.L

-- The game's hand-over windows (the bank is ns.bank, Features\Bank.lua). Checked on the frames themselves,
-- never kept as an event flag: in WoW Forever closing the mailbox or the auction house (or walking away)
-- goes through PlayerInteractionFrameManager and does not always send MAIL_CLOSED or AUCTION_HOUSE_CLOSED.
local HAND_FRAMES = {
  { "trade",   "TradeFrame" },
  { "mail",    "MailFrame" },
  { "auction", "AuctionHouseFrame" },
}

function ns.HandingBy()
  if ns.bank and ns.bank:IsShown() then return "bank" end
  for _, h in ipairs(HAND_FRAMES) do
    local f = _G[h[2]]
    if type(f) == "table" and f.IsVisible and f:IsVisible() then return h[1] end
  end
end

function ns.HandingOver() return ns.HandingBy() ~= nil end
function ns.MergeNow() return ns.Opt("merge") and not ns.HandingOver() end

-- A hand-over window opened or closed: the bag merges or parts its stacks at once.
function ns.HandingChanged()
  if not ns.active then return end
  if ns.Opt("merge") and ns.bag and ns.bag:IsShown() then ns.bag:Relayout() end
  ns.UpdateMergeButton()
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
