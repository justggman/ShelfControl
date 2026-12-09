-- Open with: the bag opens with the bank, a vendor, the mailbox, the auction house, a trade, the character
-- window and a profession, as the player chose (the settings' «Window»), and closes with the window that
-- opened it. A bag the player opened stays when that window closes.
-- The game opens the bags itself only with a vendor, the mailbox, the auction house and the bank; the other
-- windows ask for the bag here. Every request goes the way of the game's own (ns.RequestBag,
-- Features\Bag.lua), and the setting is checked where the bag opens (ns.OpensWith).
local _, ns = ...

-- window (its global name) -> its setting. The auction house and the professions are loaded when first
-- opened (ADDON_LOADED). The character window: its tab with the equipment, not the reputation, skills or
-- currency tabs of the same window.
local WINDOWS = {
  MerchantFrame = "openVendor",
  MailFrame = "openMail",
  AuctionHouseFrame = "openAuction",
  TradeFrame = "openTrade",
  PaperDollFrame = "openCharacter",
  ProfessionsFrame = "openProfessions",
}

-- May this window open the bag? who: a window (a frame), "bank", or nothing (the player, any other window).
function ns.OpensWith(who)
  if who == "bank" then return ns.Opt("openBank") end
  local key = type(who) == "table" and who.GetName and WINDOWS[who:GetName() or ""]
  if key then return ns.Opt(key) end
  return true
end

-- The mailbox closes every bag, of no window, when it has closed (MailFrame_Hide: at once when the player
-- walks away, after the server's answer when its close button is pressed). That close is the mailbox's, so
-- a bag the player opened before stays. Once: the next close of no window is anyone's again.
local mailClosed
function ns.ClosingWindow()
  local w = mailClosed
  mailClosed = nil
  return w
end

local hooked = {}
local function HookWindows()
  for name in pairs(WINDOWS) do
    local f = _G[name]
    if type(f) == "table" and f.HookScript and not hooked[f] then
      hooked[f] = true
      f:HookScript("OnShow", function()
        if f == MailFrame then mailClosed = nil end
        ns.RequestBag("open", f)
      end)
      f:HookScript("OnHide", function()
        if f == MailFrame then mailClosed = f end
        ns.RequestBag("close", f)
      end)
    end
  end
end
ns.OnStart(HookWindows)
ns.On("ADDON_LOADED", function() if ns.active then HookWindows() end end)
