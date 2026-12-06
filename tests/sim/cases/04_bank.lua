-- The bank window: the same window as the bag, with what it has of its own.
local K = SC_KIT
local ns = K.NS()
local BANK = Enum.BagIndex.CharacterBankTab_1

local function BankItems()
  local n = 0
  for slot = 1, SC_SIM.sizes[BANK] do
    if SC_SIM.content[BANK][slot] then n = n + 1 end
  end
  return n
end

-- The bank opened anew by the game's event, as a new player has it; check runs once it is open.
local function WithBank(done, check)
  A_Admin.FireEvent("BANKFRAME_CLOSED")
  K.CloseBag()
  SC_SIM.Restore()
  ShelfControlDB.settings.bank, ShelfControlDB.settings.bankSame = nil, nil
  ShelfControlDB.pos.bank, ShelfControlDB.locked.bank = nil, nil
  ShelfControlDB.pos.bag, ShelfControlDB.locked.bag = nil, nil
  A_Admin.FireEvent("BANKFRAME_OPENED")
  K.Soon(function() done(check) end)
end

async_test("the bank opens with its items shown, and the bag beside it", function(done)
  SC_SIM.new[BANK .. ":1"] = true
  WithBank(done, function()
    SC_SIM.new[BANK .. ":1"] = nil
    assertTrue(ShelfControlBank:IsShown())
    assertTrue(ShelfControlBag:IsShown())
    local buttons = K.ItemButtons(ShelfControlBank)
    assertEquals(BankItems(), #buttons)
    for _, b in ipairs(buttons) do
      assertTrue(b:IsShown())
      assertFalse(K.Glows(b))        -- the bank has no news, as the game's bank has none
    end
    for _, part in ipairs({ "ight click", "Shift+" }) do
      assertNil(K.HasText(ShelfControlBank, part))
    end
  end)
end)

async_test("the bank is moved apart from the bag; one lock for both while the bank has the bag's settings", function(done)
  WithBank(done, function()
    K.Drag(ShelfControlBank)
    assertNotNil(ShelfControlDB.pos.bank)
    assertNil(ShelfControlDB.pos.bag)
    ShelfControlDB.pos.bank = nil
    ShelfControlBank.footer.lock:Click()
    assertTrue(ShelfControlDB.locked.bag == true)
    K.Drag(ShelfControlBank)
    assertNil(ShelfControlDB.pos.bank)
    K.Drag(ShelfControlBag)
    assertNil(ShelfControlDB.pos.bag)
    ShelfControlBank.footer.lock:Click()
    assertNil(ShelfControlDB.locked.bag)
    -- with settings of its own the bank is locked apart
    ns.SetOpt("bankSame", false)
    ShelfControlDB.pos.bank, ShelfControlDB.pos.bag = nil, nil
    ShelfControlBank.footer.lock:Click()
    assertTrue(ShelfControlDB.locked.bank == true)
    assertNil(ShelfControlDB.locked.bag)
    K.Drag(ShelfControlBank)
    assertNil(ShelfControlDB.pos.bank)
    K.Drag(ShelfControlBag)
    assertNotNil(ShelfControlDB.pos.bag)
    ShelfControlBank.footer.lock:Click()
    assertNil(ShelfControlDB.locked.bank)
  end)
end)

async_test("with settings of its own the bank has its own columns and scale; the bag keeps its own", function(done)
  WithBank(done, function()
    local bagW = ShelfControlBag:GetWidth()
    local bankW = ShelfControlBank:GetWidth()
    assertAlmostEquals(bagW, bankW, 0.01)
    -- while it has the bag's settings a value of its own is not looked at
    ns.SetOpt("cols", 8, "bank")
    assertAlmostEquals(bankW, ShelfControlBank:GetWidth(), 0.01)
    ns.SetOpt("bankSame", false)
    ns.SetOpt("scale", 0.8, "bank")
    assertTrue(ShelfControlBank:GetWidth() < bankW)
    assertAlmostEquals(bagW, ShelfControlBag:GetWidth(), 0.01)
    assertAlmostEquals(0.8, ShelfControlBank:GetScale(), 0.001)
    assertAlmostEquals(1, ShelfControlBag:GetScale(), 0.001)
    assertEquals(BankItems(), #K.ItemButtons(ShelfControlBank))
    ShelfControlDB.settings.bank = nil
    ns.OnSettingChanged()
    assertAlmostEquals(bagW, ShelfControlBank:GetWidth(), 0.01)
  end)
end)

-- Not tried in the game before 0.3.0: the bank's round buttons and the move of a whole group.
async_test("the bank's buttons: buy a slot by the game's own purchase button, bank bags", function(done)
  WithBank(done, function()
    local bank = ns.bank
    assertEquals(2, #bank.buttons)
    for _, b in ipairs(bank.buttons) do assertTrue(b:IsVisible()) end
    -- the purchase is the game's protected one: its button lies over ours and takes the click
    assertNotNil(bank.buyOverlay)
    assertEquals(bank.buyButton, bank.buyOverlay:GetParent())
    assertTrue(bank.buyOverlay:GetFrameLevel() > bank.buyButton:GetFrameLevel())
    assertTrue(bank.buyOverlay:IsVisible())
    -- «bank bags» shows a strip of the bank's bag slots and hides it again
    local function Shown()
      local n = 0
      for _, c in ipairs({ ShelfControlBank:GetChildren() }) do
        if c:IsShown() then n = n + 1 end
      end
      return n
    end
    local before = Shown()
    bank.buttons[2]:Click()
    assertEquals(before + 1, Shown())
    bank.buttons[2]:Click()
    assertEquals(before, Shown())
  end)
end)

async_test("a click on a group's label in the bag with the player's key held moves the whole group into the bank", function(done)
  A_Admin.FireEvent("BANKFRAME_CLOSED")
  local bag = K.Reset()
  A_Admin.FireEvent("BANKFRAME_OPENED")
  K.Soon(function()
    local ids, n = {}, 0
    for _, h in pairs(K.Holders(bag)) do
      if h.cell.group == "cloth" then ids[h.cell.itemID] = true; n = n + 1 end
    end
    local inBank = BankItems()
    A_Admin.SetAltKeyDown(true)
    K.Label(bag, "cloth"):Click()
    A_Admin.SetAltKeyDown(false)
    K.Run(0.15 * (n + 3) + 0.5)          -- the mover takes one stack every 0.15 s
    do
      done(function()
        assertTrue(n > 0)
        local left = 0
        for b = 0, Enum.BagIndex.ReagentBag do
          for _, item in pairs(SC_SIM.content[b] or {}) do
            if ids[item.id] then left = left + 1 end
          end
        end
        assertEquals(0, left)
        assertEquals(inBank + n, BankItems())
        assertNil(GetCursorInfo())
        A_Admin.FireEvent("BANKFRAME_CLOSED")
      end)
    end
  end)
end)

async_test("the bank closing closes the bag it opened, and not a bag the player opened", function(done)
  WithBank(done, function()
    A_Admin.FireEvent("BANKFRAME_CLOSED")
    assertFalse(ShelfControlBank:IsShown())
    assertFalse(ShelfControlBag:IsShown())
    K.OpenBag()
    A_Admin.FireEvent("BANKFRAME_OPENED")
    A_Admin.FireEvent("BANKFRAME_CLOSED")
    assertTrue(ShelfControlBag:IsShown())
    K.CloseBag()
  end)
end)
