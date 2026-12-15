local K = SC_KIT
local ns = K.NS()
local BANK = Enum.BagIndex.CharacterBankTab_1
local ID = SC_SIM.content[0][1].id

local function Fill(bag, ...)
  local slots = SC_SIM.content[bag]
  for slot in pairs(slots) do slots[slot] = nil end
  for slot, count in ipairs({ ... }) do slots[slot] = { id = ID, count = count } end
end

local function Count(bag, slot)
  local item = SC_SIM.content[bag][slot]
  return item and item.count or 0
end

local function Setup(...)
  local bag = K.Reset()
  ns.SetOpt("merge", false)
  for b = 0, ns.Scan.LAST_BAG do
    if SC_SIM.content[b] then Fill(b) end
  end
  Fill(0, ...)
  A_Admin.FireEvent("BAG_UPDATE_DELAYED")
  K.Run(0.3)
  return bag
end

test("enabling grouping collects 2+2+2 without another click", function()
  local bag = Setup(2, 2, 2)
  bag.mergeButton:GetScript("OnClick")(bag.mergeButton)
  K.Run(0.8)
  assertEquals(6, Count(0, 1))
  assertEquals(0, Count(0, 2))
  assertEquals(0, Count(0, 3))
  assertNil(GetCursorInfo())
end)

test("opening collects up to the item limit and keeps the remainder", function()
  Setup(18, 5)
  K.CloseBag()
  ns.SetOpt("merge", true)
  K.Run(0.4)
  assertEquals(18, Count(0, 1))
  K.OpenBag()
  K.Run(0.8)
  assertEquals(20, Count(0, 1))
  assertEquals(3, Count(0, 2))
  assertNil(ns.split)
end)

test("inventory updates collect after a delay and disabling cancels further transfers", function()
  Setup(2)
  ns.SetOpt("merge", true)
  K.Run(0.3)
  Fill(0, 2, 2, 2)
  A_Admin.FireEvent("BAG_UPDATE_DELAYED")
  K.Run(0.1)
  assertEquals(2, Count(0, 1))
  K.Run(0.15)
  assertEquals(4, Count(0, 1))
  ns.SetOpt("merge", false)
  K.Run(0.8)
  assertEquals(4, Count(0, 1))
  assertEquals(2, Count(0, 3))
end)

test("personal bank collects separately and the already open bag resumes after bank close", function()
  Setup(2, 2)
  Fill(BANK, 3, 3)
  A_Admin.FireEvent("BANKFRAME_OPENED")
  K.Run(0.15)
  ns.SetOpt("merge", true)
  K.Run(0.8)
  assertEquals(6, Count(BANK, 1))
  assertEquals(0, Count(BANK, 2))
  assertEquals(2, Count(0, 1))
  assertEquals(2, Count(0, 2))
  A_Admin.FireEvent("BANKFRAME_CLOSED")
  K.Run(0.8)
  assertEquals(4, Count(0, 1))
  assertEquals(0, Count(0, 2))
  assertEquals(6, Count(BANK, 1))
end)

test("the bank keeps a manually split part until the bank closes", function()
  Setup()
  Fill(BANK, 10)
  A_Admin.FireEvent("BANKFRAME_OPENED")
  K.Run(0.15)
  ns.SetOpt("merge", true)
  K.Run(0.3)
  K.Hold(BANK, 1, 3)
  K.DropOn(ns.bank, ns.bank.content)
  K.Run(0.8)
  assertEquals(7, Count(BANK, 1))
  assertEquals(3, Count(BANK, 2))
  assertNil(GetCursorInfo())
  A_Admin.FireEvent("BANKFRAME_CLOSED")
  A_Admin.FireEvent("BANKFRAME_OPENED")
  K.Run(0.8)
  assertEquals(10, Count(BANK, 1))
  assertEquals(0, Count(BANK, 2))
end)

test("hand-over windows pause collection until they hide", function()
  for _, frame in ipairs({ TradeFrame, MailFrame, AuctionHouseFrame }) do
    Setup(2, 2)
    frame:Show()
    K.OpenBag()
    ns.SetOpt("merge", true)
    K.Run(0.5)
    assertEquals(2, Count(0, 1))
    frame:Hide()
    K.OpenBag()
    K.Run(0.8)
    assertEquals(4, Count(0, 1))
  end
end)

test("combat and a held item defer collection until the player is free", function()
  Setup(2, 2)
  K.Hold(0, 2)
  A_Admin.SetInCombat(true)
  ns.SetOpt("merge", true)
  K.Run(0.5)
  assertNotNil(GetCursorInfo())
  assertEquals(2, Count(0, 1))
  ClearCursor()
  A_Admin.FireEvent("CURSOR_CHANGED")
  K.Run(0.5)
  assertEquals(2, Count(0, 1))
  A_Admin.SetInCombat(false)
  A_Admin.FireEvent("PLAYER_REGEN_ENABLED")
  K.Run(0.8)
  assertEquals(4, Count(0, 1))
end)

test("collection waits for locked slots and respects binding and links", function()
  Setup(2, 2, 2, 2)
  SC_SIM.content[0][2].locked = true
  SC_SIM.content[0][3].bound = true
  SC_SIM.content[0][4].link = C_Container.GetContainerItemInfo(0, 1).hyperlink .. " variant"
  ns.SetOpt("merge", true)
  K.Run(0.5)
  assertEquals(2, Count(0, 1))
  SC_SIM.content[0][2].locked = nil
  A_Admin.FireEvent("ITEM_LOCK_CHANGED", 0, 2)
  K.Run(0.8)
  assertEquals(4, Count(0, 1))
  assertEquals(2, Count(0, 3))
  assertEquals(2, Count(0, 4))
end)

test("a refused drop returns the cursor and does not retry on its own events", function()
  Setup(2, 2)
  SC_SIM.content[0][1].refuse = true
  ns.SetOpt("merge", true)
  K.Run(0.8)
  assertEquals(2, Count(0, 1))
  assertEquals(2, Count(0, 2))
  assertNil(GetCursorInfo())
  SC_SIM.content[0][1].refuse = nil
  A_Admin.FireEvent("BAG_UPDATE_DELAYED")
  K.Run(0.8)
  assertEquals(2, Count(0, 1))
  K.CloseBag()
  K.OpenBag()
  K.Run(0.8)
  assertEquals(4, Count(0, 1))
end)
