-- Sell: «Sell all to vendor». What it sells is decided in Logic\Store.lua (S.SellList): the group
-- «For the vendor», never an item without a price, a quest item, a pinned item or a locked slot.
local _, ns = ...
local S, St, Scan, G, T = ns.Store, ns.Style, ns.Scan, ns.Groups, ns.L

ns.atMerchant = false

local selling
local function StopSelling() if selling then selling:Cancel(); selling = nil end end

-- The buttons are there while the setting and the group «For the vendor» are on: only while a vendor is
-- open or, when the player chose so, always (away from a vendor a click only says where selling works).
function ns.SellShown()
  if not (ns.Opt("sellButton") and G.IsOn(G.VENDOR)) then return false end
  return ns.atMerchant or ns.Opt("sellShow") == "always"
end

-- One slot every 0.2 s, each checked again right before it is sold.
function ns.SellAll()
  local bag = ns.bag
  if not ns.atMerchant then ns.Fail(T.ST_SELL_NO_VENDOR); return end
  if not ns.SellShown() or selling then return end
  bag:Scan()
  local list = S.SellList(bag.stacks, {
    groupOf = function(st) return st.group end,
    isPinned = function(id) return bag:IsPinned(id) end,
  })
  if #list == 0 then ns.Fail(T.ST_SELL_NOTHING); return end
  local i, sold, got = 0, 0, 0
  selling = C_Timer.NewTicker(0.2, function()
    if not ns.atMerchant then
      StopSelling()
      ns.Fail(T.F("ST_SELL_CLOSED", sold, #list))
      return
    end
    i = i + 1
    local st = list[i]
    if not st then
      StopSelling()
      ns.Print(T.F("ST_SOLD", sold, St.Money(got)))
      return
    end
    local now = Scan.Slot(st.bag, st.slot)
    if S.StillSellable(st, now) then
      C_Container.UseContainerItem(st.bag, st.slot)
      sold = sold + 1
      got = got + (now.sell or 0) * (now.count or 1)
    end
  end)
end

-- The button in the header of the section that holds «For the vendor» (the bag gives this to its window
-- as decorateHeader). The compact layout's header is only as wide as its name: there the toolbar's round
-- button is the only one.
function ns.DecorateSellHeader(win, hdr, sec)
  local want = sec.id == G.SectionOf(G.VENDOR) and ns.SellShown() and not (win.lay and win.lay.compact)
  if not want then
    if hdr.sellButton then hdr.sellButton:Hide() end
    hdr.line:SetPoint("RIGHT", hdr.arrow, "LEFT", -8, 0)
    return
  end
  if not hdr.sellButton then
    local b = CreateFrame("Button", nil, hdr, "UIPanelButtonTemplate")
    b:SetSize(160, 18)
    b:SetText(T.BTN_SELL)
    b:SetPoint("RIGHT", hdr.arrow, "LEFT", -8, 0)
    b:SetScript("OnClick", function() ns.Safe("sell", ns.SellAll) end)
    hdr.sellButton = b
  end
  hdr.sellButton:Show()
  hdr.line:SetPoint("RIGHT", hdr.sellButton, "LEFT", -8, 0)
end

-- The round button of the toolbar and the one in the header appear and go with the vendor.
function ns.UpdateSellButtons()
  local bag = ns.bag
  if not bag then return end
  bag.sellRound:SetShown(ns.SellShown())
  bag:PlaceButtons()
  for _, hdr in ipairs(bag.headers) do
    if hdr:IsShown() and hdr.sec then ns.DecorateSellHeader(bag, hdr, hdr.sec) end
  end
end

ns.On("MERCHANT_SHOW", function() ns.atMerchant = true; ns.UpdateSellButtons() end)
ns.On("MERCHANT_CLOSED", function() ns.atMerchant = false; StopSelling(); ns.UpdateSellButtons() end)
