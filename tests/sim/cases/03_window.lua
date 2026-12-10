-- The windows: moving them, the lock, the place on the screen, the scale, the footer, the portrait, and
-- that nothing is written under the groups. 0.2.0 windows did not move: they were locked until
-- unlocked, and only a strip of the title took the drag.
local K = SC_KIT
local ns = K.NS()

local CORNER = { TOPLEFT = true, TOPRIGHT = true, BOTTOMLEFT = true, BOTTOMRIGHT = true }

-- The frame the groups are drawn on (the space between them belongs to it).
local function Content(win)
  for _, c in ipairs({ win:GetChildren() }) do
    if c:GetObjectType() == "ScrollFrame" then return c:GetScrollChild() end
  end
end

-- The bag as a new player has it: no saved place, not locked, every setting at its default.
-- small: at a scale at which the bag is well lower than the screen, for the cases about its place (a
-- window nearly as high as the screen has little room to be put anywhere).
local function Fresh(small)
  K.CloseBag()
  local s = ShelfControlDB.settings
  s.scale, s.anchor, s.footerMoney, s.newItems = small and 0.8 or nil, nil, nil, nil
  s.view = "headers"     -- «Sections», the taller view: at a larger scale it is higher than the screen
  ShelfControlDB.pos.bag, ShelfControlDB.locked.bag = nil, nil
  ShelfControlCharDB.currencies = nil
  K.OpenBag()
  return ShelfControlBag
end

-- The simulator's screen is as high as the player's (1200 units: his UI scale of 0.64), and the bag holds
-- what his bags held. Enlarged by 1.25, this bag, which shows everything at once, would be higher than
-- the screen.
test("a new bag is at the game's own scale and shows everything at once: nothing to scroll", function()
  local f = Fresh()
  assertAlmostEquals(1, f:GetScale(), 0.001)
  local content = Content(f)
  local scroll = content:GetParent()
  assertTrue(content:GetHeight() > 300)
  assertTrue(content:GetHeight() <= scroll:GetHeight() + 0.5)
  local left, top, w, h = K.Rect(f)
  assertTrue(top <= UIParent:GetHeight())
  assertTrue(top - h >= 0)
  assertTrue(left >= 0 and left + w <= UIParent:GetWidth())
end)

test("the scale is the player's to change; a bag higher than the screen scrolls", function()
  local f = Fresh()
  ns.SetOpt("scale", 1.25)
  assertAlmostEquals(1.25, f:GetScale(), 0.001)
  local content = Content(f)
  local scroll = content:GetParent()
  assertTrue(content:GetHeight() > scroll:GetHeight())
  local _, top, _, h = K.Rect(f)
  assertTrue(h <= UIParent:GetHeight())
  ns.SetOpt("scale", 1)
  assertAlmostEquals(1, f:GetScale(), 0.001)
  assertNil(ShelfControlDB.settings.scale)
end)

test("a new window is free, and stays where it is let go", function()
  local f = Fresh(true)
  local left, top = K.Rect(f)
  K.Drag(f)
  local p = ShelfControlDB.pos.bag
  assertNotNil(p)
  assertTrue(CORNER[p.point] == true)
  local left2, top2 = K.Rect(f)
  assertAlmostEquals(left, left2, 0.5)
  assertAlmostEquals(top, top2, 0.5)
end)

test("the window is dragged by the space between the groups too", function()
  local f = Fresh()
  K.Drag(Content(f))
  assertNotNil(ShelfControlDB.pos.bag)
end)

test("the lock in the footer keeps the window in place", function()
  local f = Fresh()
  local lock = f.footer.lock
  assertEquals("UI-CharacterCreate-PadLock", lock.tex:GetAtlas())
  assertAlmostEquals(0.4, lock.tex:GetAlpha(), 0.01)
  lock:Click()
  assertTrue(ShelfControlDB.locked.bag == true)
  assertAlmostEquals(1, lock.tex:GetAlpha(), 0.01)
  local r, g, b = lock.tex:GetVertexColor()
  assertTrue(r > 0.9 and g > 0.7 and b < 0.2)
  K.Drag(f)
  K.Drag(Content(f))
  assertNil(ShelfControlDB.pos.bag)
  lock:Click()
  assertNil(ShelfControlDB.locked.bag)
  K.Drag(f)
  assertNotNil(ShelfControlDB.pos.bag)
end)

test("the window does not move in a fight, and says why", function()
  local f = Fresh()
  local said = #SC_SIM.errors
  A_Admin.SetInCombat(true)
  K.Drag(f)
  A_Admin.SetInCombat(false)
  assertNil(ShelfControlDB.pos.bag)
  assertEquals(said + 1, #SC_SIM.errors)
end)

test("a new window opens by the bottom right of the screen", function()
  local f = Fresh(true)
  local left, top, w, h = K.Rect(f)
  assertAlmostEquals(UIParent:GetWidth() - 80, left + w, 0.5)
  assertAlmostEquals(110, top - h, 0.5)
end)

test("the window opens at its saved place; a reset returns it to the place of a new window", function()
  Fresh(true)
  K.CloseBag()
  ShelfControlDB.pos.bag = { point = "TOPLEFT", x = 100, y = -100 }
  K.OpenBag()
  local f = ShelfControlBag
  local left, top, w, h = K.Rect(f)
  assertAlmostEquals(100, left, 0.5)
  assertAlmostEquals(UIParent:GetHeight() - 100, top, 0.5)
  ns.bag:Reanchor(true)
  assertNil(ShelfControlDB.pos.bag)
  left, top, w, h = K.Rect(f)
  assertAlmostEquals(UIParent:GetWidth() - 80, left + w, 0.5)
  assertAlmostEquals(110, top - h, 0.5)
end)

test("the window holds the corner named in the settings, whatever its scale", function()
  local f = Fresh(true)
  ns.SetOpt("anchor", "TOPLEFT")
  local p = ShelfControlDB.pos.bag
  assertEquals("TOPLEFT", p.point)
  local left, top = K.Rect(f)
  assertAlmostEquals(left, p.x, 0.5)
  assertAlmostEquals(top - UIParent:GetHeight(), p.y, 0.5)
  ns.SetOpt("scale", 0.6)
  assertAlmostEquals(0.6, f:GetScale(), 0.001)
  local left2, top2 = K.Rect(f)
  assertAlmostEquals(left, left2, 0.5)
  assertAlmostEquals(top, top2, 0.5)
  -- and the opposite corner: the bottom right stays put while the window grows
  ns.SetOpt("anchor", "BOTTOMRIGHT")
  local l, t, w, h = K.Rect(f)
  ns.SetOpt("scale", 0.8)
  local l2, t2, w2, h2 = K.Rect(f)
  assertTrue(w2 > w)
  assertAlmostEquals(l + w, l2 + w2, 0.5)
  assertAlmostEquals(t - h, t2 - h2, 0.5)
end)

test("nothing is written under the groups: no line of hints", function()
  local f = Fresh()
  for _, part in ipairs({ "ight click", "Alt+", "Shift+", "Drop an item" }) do
    assertNil(K.HasText(f, part))
  end
end)

test("the footer: in the EllesmereUI theme, for a player who has EllesmereUI, the currencies ticked in its bag, then the money, then the lock", function()
  local f = Fresh()
  local footer = f.footer
  assertEquals("", footer.currencies:GetText() or "")     -- without EllesmereUI: the game's own tracked ones, none here
  SC_SIM.EllesmereUI(true)
  ns.UseTheme(K.OtherTheme())
  assertEquals(0, #ns.Style.DefaultCurrencies())          -- another theme takes nothing of EllesmereUI
  ns.UseTheme("EllesmereUI")
  ns.RepaintAll()
  local cur = footer.currencies:GetText() or ""
  local honor, tokens = cur:find("6722", 1, true), cur:find("140", 1, true)
  assertNotNil(honor)
  assertNotNil(tokens)
  assertTrue(honor < tokens)
  assertTrue(footer.money:IsVisible())
  assertTrue(footer.lock:IsVisible())
  assertTrue(footer.currencies:GetLeft() < footer.money:GetLeft())
  assertTrue(footer.money:GetRight() <= footer.lock:GetLeft())
  SC_SIM.EllesmereUI(false)
end)

test("the numbers on items are in EllesmereUI's font only in the theme made for it, and only while EllesmereUI is installed", function()
  Fresh()
  local function Count()
    local _, h = next(K.Holders(ns.bag))
    return h.button.Count
  end
  local game = (NumberFontNormal:GetFont())
  assertTrue(game ~= SC_SIM.EUI_FONT)
  assertEquals(game, (Count():GetFont()))
  SC_SIM.EllesmereUI(true)
  Fresh()                                                 -- the cells take the font when they are laid out
  assertEquals(SC_SIM.EUI_FONT, (Count():GetFont()))
  ns.UseTheme(K.OtherTheme())
  ns.Style.NumberFont(Count(), 14)
  assertEquals(game, (Count():GetFont()))
  ns.UseTheme("EllesmereUI")
  SC_SIM.EllesmereUI(false)
  Fresh()
  assertEquals(game, (Count():GetFont()))
end)

test("the money can be taken off the footer", function()
  local f = Fresh()
  ns.SetOpt("footerMoney", false)
  assertFalse(f.footer.money:IsShown())
  ns.SetOpt("footerMoney", true)
  assertTrue(f.footer.money:IsShown())
end)

test("the player's own choice of currencies replaces the one read from EllesmereUI", function()
  local f = Fresh()
  SC_SIM.EllesmereUI(true)
  ns.SetCurrencyShown(1792, false)
  local cur = f.footer.currencies:GetText() or ""
  assertNil(cur:find("6722", 1, true))
  assertNotNil(cur:find("140", 1, true))
  ns.SetCurrencyShown(1792, true)
  cur = f.footer.currencies:GetText() or ""
  assertTrue(cur:find("140", 1, true) < cur:find("6722", 1, true))   -- a new one goes to the end
  ShelfControlCharDB.currencies = nil
  SC_SIM.EllesmereUI(false)
end)

test("the portrait has the size, the place and the round mask the game gives its own bag's portrait", function()
  local f = Fresh()
  local game = ContainerFrame1
  -- the game's bag: the same border layout, laid over the whole frame, the portrait anchored to that frame
  assertEquals("HeldBagLayout", game.layoutType or game.NineSlice.layoutType)
  for i = 1, 2 do
    local _, rel, _, x, y = game.NineSlice:GetPoint(i)
    assertEquals(game, rel)
    assertEquals(0, x)
    assertEquals(0, y)
  end
  local theirs, mask = game.PortraitContainer.portrait, game.PortraitContainer.CircleMask
  local gw, gh = theirs:GetSize()
  local w, h = f.portrait:GetSize()
  assertAlmostEquals(gw, w, 0.01)
  assertAlmostEquals(gh, h, 0.01)
  local gp, grel, _, gx, gy = theirs:GetPoint(1)
  local p, rel, relPoint, x, y = f.portrait:GetPoint(1)
  assertEquals(game, grel)
  assertEquals(f.border, rel)
  assertEquals(gp, p)
  assertEquals(gp, relPoint)
  assertAlmostEquals(gx, x, 0.01)
  assertAlmostEquals(gy, y, 0.01)
  assertEquals(mask:GetNumPoints(), f.portraitMask:GetNumPoints())
  for i = 1, mask:GetNumPoints() do
    local mp, mrel, _, mx, my = mask:GetPoint(i)
    local op, orel, _, ox, oy = f.portraitMask:GetPoint(i)
    assertEquals(theirs, mrel)
    assertEquals(f.portrait, orel)
    assertEquals(mp, op)
    assertAlmostEquals(mx, ox, 0.01)
    assertAlmostEquals(my, oy, 0.01)
  end
end)
