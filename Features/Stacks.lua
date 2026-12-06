-- Stacks: when the bag shows all the stacks of an item as one cell.
-- The rule: they are one cell while the setting «merge» is on, except while a window is open in which
-- things are handed over by the stack - the bank, a trade, the mailbox, the auction house. There every
-- stack has its own cell, so a part can be given away or a stack split. The bank window never merges.
local _, ns = ...
local St, T = ns.Style, ns.L

local handing = {}     -- the hand-over windows open now; the bank is ns.bankOpen (Features\Bank.lua)

function ns.HandingOver() return ns.bankOpen or next(handing) ~= nil end
function ns.MergeNow() return ns.Opt("merge") and not ns.HandingOver() end

-- A hand-over window opened or closed: the bag merges or parts its stacks at once.
function ns.HandingChanged()
  if not ns.active then return end
  if ns.Opt("merge") and ns.bag and ns.bag:IsShown() then ns.bag:Relayout() end
  ns.UpdateMergeButton()
end

local function Set(what, open)
  open = open and true or nil
  if handing[what] == open then return end
  handing[what] = open
  ns.HandingChanged()
end

for what, events in pairs({ trade = { "TRADE_SHOW", "TRADE_CLOSED" }, mail = { "MAIL_SHOW", "MAIL_CLOSED" },
                            auction = { "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" } }) do
  ns.On(events[1], function() Set(what, true) end)
  ns.On(events[2], function() Set(what, false) end)
end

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
