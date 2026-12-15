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

-- A part of a stack on the cursor (the game's Shift-click, C_Container.SplitContainerItem): where it was
-- split from, ns.split = { bag, slot, id }. Dropped on a «+», a name, a header or the ground of its window it
-- goes into a free slot (W:SplitHere), and where it lands it keeps a cell of its own until the window closes
-- (W:Scan). Forgotten once a new item is taken onto the cursor, or a moment after the part was let go.
if C_Container and C_Container.SplitContainerItem then
  hooksecurefunc(C_Container, "SplitContainerItem", function(bag, slot)
    local info = C_Container.GetContainerItemInfo(bag, slot)
    ns.split = info and info.itemID and { bag = bag, slot = slot, id = info.itemID } or nil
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
