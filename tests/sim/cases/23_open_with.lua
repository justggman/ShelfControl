-- «Открывать вместе с» (Features\OpenWith.lua): the bag opens with the bank, a vendor, the mailbox, the
-- auction house, a trade, the character's equipment and a profession, as the settings say, and closes with
-- the window that opened it; a bag the player opened stays.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
local PI = Enum.PlayerInteractionType

local function Shown() return ShelfControlBag:IsShown() end

-- As a new player has it, with the bag closed.
local function Closed()
  K.Reset()
  K.CloseBag()
  K.Run(0.1)
  assertFalse(Shown())
end

local INTERACTIONS = {
  { "openVendor", PI.Merchant, "MerchantFrame" },
  { "openMail", PI.MailInfo, "MailFrame" },
  { "openAuction", PI.Auctioneer, "AuctionHouseFrame" },
}

test("the bag opens with a vendor, the mailbox and the auction house, and closes with them", function()
  for _, c in ipairs(INTERACTIONS) do
    Closed()
    A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", c[2])
    K.Run(0.1)
    assertTrue(Shown(), c[3])
    assertEquals(_G[c[3]], ns.bag.opener)
    A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", c[2])
    K.Run(0.1)
    assertFalse(Shown(), c[3])
  end
end)

test("turned off, a vendor, the mailbox and the auction house leave the bag closed", function()
  for _, c in ipairs(INTERACTIONS) do
    Closed()
    ns.SetOpt(c[1], false)
    A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", c[2])
    K.Run(0.1)
    assertTrue(_G[c[3]]:IsShown(), c[3])
    assertFalse(Shown(), c[3])
    A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", c[2])
    K.Run(0.1)
    assertFalse(Shown(), c[3])
  end
end)

-- The mailbox closes every bag when it closes (MailFrame_Hide): before 0.14 it took the player's bag too.
test("a bag the player opened stays when the mailbox closes, walked away from or by its close button", function()
  K.Reset()
  A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", PI.MailInfo)
  K.Run(0.1)
  assertEquals("player", ns.bag.opener)
  A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", PI.MailInfo)
  K.Run(0.1)
  assertTrue(Shown())
  -- the close button: the window hides now, the game closes the bags when the server answers
  A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", PI.MailInfo)
  K.Run(0.1)
  HideUIPanel(MailFrame)
  K.Run(0.1)
  MailFrame_Hide()
  K.Run(0.1)
  assertTrue(Shown())
  -- a bag the mailbox opened closes with its close button
  K.CloseBag()
  A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", PI.MailInfo)
  K.Run(0.1)
  assertTrue(Shown())
  HideUIPanel(MailFrame)
  K.Run(0.1)
  assertFalse(Shown())
  MailFrame_Hide()
  K.Run(0.1)
  -- and the close of every bag after it is anyone's again (Escape)
  K.OpenBag()
  CloseAllBags()
  K.Run(0.1)
  assertFalse(Shown())
end)

test("a trade opens the bag and closes it; turned off it does not", function()
  Closed()
  TradeFrame:Show()
  K.Run(0.1)
  assertTrue(Shown())
  TradeFrame:Hide()
  K.Run(0.1)
  assertFalse(Shown())
  ns.SetOpt("openTrade", false)
  TradeFrame:Show()
  K.Run(0.1)
  assertFalse(Shown())
  TradeFrame:Hide()
end)

test("the character's equipment opens the bag; the reputation tab of the same window does not", function()
  Closed()
  ToggleCharacter("PaperDollFrame")
  K.Run(0.1)
  assertTrue(CharacterFrame:IsShown())
  assertTrue(Shown())
  assertEquals(PaperDollFrame, ns.bag.opener)
  ToggleCharacter("ReputationFrame")
  K.Run(0.1)
  assertTrue(CharacterFrame:IsShown())
  assertFalse(Shown())
  ToggleCharacter("PaperDollFrame")
  K.Run(0.1)
  assertTrue(Shown())
  HideUIPanel(CharacterFrame)
  K.Run(0.1)
  assertFalse(Shown())
  -- the player's bag stays
  K.OpenBag()
  ToggleCharacter("PaperDollFrame")
  K.Run(0.1)
  HideUIPanel(CharacterFrame)
  K.Run(0.1)
  assertTrue(Shown())
  -- turned off
  K.CloseBag()
  ns.SetOpt("openCharacter", false)
  ToggleCharacter("PaperDollFrame")
  K.Run(0.1)
  assertFalse(Shown())
  HideUIPanel(CharacterFrame)
end)

-- The game hides a window to make room for another: the bag goes with the one that opened now.
test("a window opened as the one that opened the bag closes takes the bag over", function()
  Closed()
  ToggleCharacter("PaperDollFrame")
  K.Run(0.1)
  HideUIPanel(CharacterFrame)
  A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", PI.Merchant)
  K.Run(0.1)
  assertTrue(Shown())
  assertEquals(MerchantFrame, ns.bag.opener)
  A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", PI.Merchant)
  K.Run(0.1)
  assertFalse(Shown())
  -- the vendor turned off: the bag closes with the character window
  ns.SetOpt("openVendor", false)
  ToggleCharacter("PaperDollFrame")
  K.Run(0.1)
  HideUIPanel(CharacterFrame)
  A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", PI.Merchant)
  K.Run(0.1)
  assertFalse(Shown())
  A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", PI.Merchant)
end)

test("professions open the bag only when turned on (off at first)", function()
  K.Reset()
  assertFalse(ns.DEFAULTS.openProfessions)
  local f = ProfessionsFrame
  if not f then
    C_AddOns.LoadAddOn("Blizzard_Professions")
    f = ProfessionsFrame
  end
  assertNotNil(f)
  assertTrue(ns.OpensWith(MerchantFrame))
  assertFalse(ns.OpensWith(f))
  ns.SetOpt("openProfessions", true)
  assertTrue(ns.OpensWith(f))
  ns.SetOpt("openProfessions", nil)
end)

async_test("the bank opens the bag beside it; turned off, the bank opens alone", function(done)
  Closed()
  ns.SetOpt("openBank", false)
  A_Admin.FireEvent("BANKFRAME_OPENED")
  K.Soon(function()
    done(function()
      assertTrue(ShelfControlBank:IsShown())
      assertFalse(Shown())
      A_Admin.FireEvent("BANKFRAME_CLOSED")
      K.Run(0.1)
      assertFalse(ShelfControlBank:IsShown())
    end)
  end)
end)

test("«Окно» lists the windows the bag opens with; a switch changes the setting", function()
  K.Reset()
  local gear = ns.bag.settingsButton
  gear:GetScript("OnClick")(gear, "LeftButton")
  K.Run(0.1)
  Live.Pick("window")
  local rows = {}
  for _, row in ipairs(Live.panel.page.rows) do if row.d.label then rows[row.d.label] = row end end
  assertNotNil(rows.OPT_OPEN_WITH)
  for _, key in ipairs(ns.OPEN_WITH) do
    local label = "OPT_OPEN_" .. key:sub(5):upper()
    assertNotNil(rows[label], label)
    assertEquals(ns.DEFAULTS[key], rows[label].d.get(), label)
  end
  local row = rows.OPT_OPEN_PROFESSIONS
  row:GetScript("OnClick")(row, "LeftButton")
  assertTrue(ns.Opt("openProfessions"))
  -- the window part's reset puts them back too
  ns.SetOpt("openMail", false)
  Live.Refresh()
  local reset = Live.panel.page.rows[#Live.panel.page.rows].button
  reset:GetScript("OnClick")(reset, "LeftButton")
  assertFalse(ns.Opt("openProfessions"))
  assertTrue(ns.Opt("openMail"))
  Live.Leave()
end)
