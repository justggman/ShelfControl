-- Bags that take only some things (a herb bag, a quiver...). The stand's fifth bag is the player's herb
-- bag: nine herbs and a candle lie in it and two of its slots are free.
local K = SC_KIT
local ns = K.NS()
local St = ns.Style
local HERB_BAG = Enum.BagIndex.ReagentBag

local function Near(a, b) return math.abs(a - b) < 0.01 end
local function SameColor(tex, r, g, b)
  local tr, tg, tb = tex:GetVertexColor()
  return Near(tr, r) and Near(tg, g) and Near(tb, b)
end

-- The free cells of «Empty»: the one of the ordinary bags, and the ones of other bags by type.
local function EmptyCells(bag)
  local normal, special = nil, {}
  for _, c in ipairs(bag.cells) do
    local d = c.data
    if c:IsShown() and d and d.kind == "empty" then
      if d.btype then special[d.btype] = c else normal = c end
    end
  end
  return normal, special
end

-- What is drawn over an item's icon by the add-on (its overlay), as a list of the shown pieces.
local function OverIcon(h)
  local n = 0
  for _, r in ipairs({ h.overlay:GetRegions() }) do
    if r:IsShown() then n = n + 1 end
  end
  return n
end

-- The pointer comes over a frame and leaves it, as the game tells the frame.
local function Point(frame)
  A_Admin.SetMouseOverFrame(frame)
  frame:GetScript("OnEnter")(frame)
end
local function Leave(frame)
  A_Admin.SetMouseOverFrame(nil)
  frame:GetScript("OnLeave")(frame)
end

local function Dimmed(bag)
  local inHerbBag, elsewhere = 0, 0
  for _, h in pairs(K.Holders(bag)) do
    if h.overlay.dim:IsShown() then
      if h:GetID() == HERB_BAG then inHerbBag = inHerbBag + 1 else elsewhere = elsewhere + 1 end
    end
  end
  return inHerbBag, elsewhere
end

test("an item that lies in a bag of another type is drawn as any other item: nothing over or around its icon", function()
  local bag = K.Reset()
  local inHerbBag, elsewhere = 0, 0
  for _, h in pairs(K.Holders(bag)) do
    if h:GetID() == HERB_BAG then inHerbBag = inHerbBag + 1 else elsewhere = elsewhere + 1 end
    assertEquals(0, OverIcon(h))
    -- the icon fills the button
    assertAlmostEquals(h.button:GetWidth(), h.button.icon:GetWidth(), 0.01)
    assertAlmostEquals(h.button:GetLeft(), h.button.icon:GetLeft(), 0.01)
    assertAlmostEquals(h.button:GetTop(), h.button.icon:GetTop(), 0.01)
    assertAlmostEquals(h:GetWidth(), h.button:GetWidth(), 0.01)
  end
  assertEquals(10, inHerbBag)
  assertTrue(elsewhere > 0)
end)

test("the free cell of a bag of another type is the ordinary slot art, multiplied by the colour of the bag's type", function()
  local bag = K.Reset()
  local normal, special = EmptyCells(bag)
  local herb = special.herb
  assertNotNil(normal)
  assertNotNil(herb)
  assertEquals("2", herb.text:GetText())
  -- the same art, and nothing over it in either cell
  assertEquals(normal.bg:GetAtlas(), herb.bg:GetAtlas())
  assertTrue(herb.bg:IsShown())
  assertFalse(normal.shade:IsShown())
  assertFalse(herb.shade:IsShown())
  assertAlmostEquals(normal.bg:GetAlpha(), herb.bg:GetAlpha(), 0.001)
  assertAlmostEquals(normal:GetWidth(), herb:GetWidth(), 0.01)
  -- the ordinary cell: the art as it is; the herb bag's: the art in the herb colour
  assertTrue(SameColor(normal.bg, 1, 1, 1))
  assertTrue(SameColor(herb.bg, St.BagColor("herb")))
  -- a tint, not a repaint: the colour's own channel stays whole and the others keep at least half
  local r, g, b = herb.bg:GetVertexColor()
  assertAlmostEquals(1, g, 0.001)
  assertTrue(r >= 0.5 and r < 0.9 and b >= 0.5 and b < 0.9)
end)

test("every type of bag has its own colour: a soul bag and an enchanting bag beside the herb bag", function()
  local bag = K.Reset()
  K.CloseBag()
  SC_SIM.families[3] = 4
  SC_SIM.families[4] = 64
  K.OpenBag()
  local _, special = EmptyCells(bag)
  for _, btype in ipairs({ "soul", "enchant", "herb" }) do
    assertNotNil(special[btype])
    assertTrue(SameColor(special[btype].bg, St.BagColor(btype)))
  end
  assertFalse(SameColor(special.soul.bg, St.BagColor("herb")))
  assertFalse(SameColor(special.enchant.bg, St.BagColor("herb")))
  assertFalse(SameColor(special.soul.bg, St.BagColor("enchant")))
  -- every type the settings offer has a colour of its own, none of them plain white
  local seen = {}
  for _, btype in ipairs(St.BAG_TYPES) do
    local r, g, b = St.BagColor(btype)
    local key = string.format("%.2f %.2f %.2f", r, g, b)
    assertNil(seen[key])
    seen[key] = btype
    assertTrue(r < 0.99 or g < 0.99 or b < 0.99)
    assertTrue(r >= 0.5 and g >= 0.5 and b >= 0.5)
  end
end)

test("the player's own colour for a type of bag repaints its cell at once; the default is not kept", function()
  local bag = K.Reset()
  local _, special = EmptyCells(bag)
  local dr, dg, db = St.BagColor("herb")
  assertTrue(ns.SetBagColor("herb", 1, 0.5, 0))
  assertTableEquals({ 1, 0.5, 0 }, ShelfControlDB.settings.bagColors.herb)
  assertTrue(SameColor(special.herb.bg, 1, 0.5, 0))
  assertTrue(ns.SetBagColor("herb", dr, dg, db))
  assertNil(ShelfControlDB.settings.bagColors)
  assertTrue(SameColor(special.herb.bg, dr, dg, db))
  assertFalse(ns.SetBagColor("no such type", 1, 1, 1))
end)

test("with the tint switched off the cell is drawn as the ordinary one and still counts its own bag", function()
  local bag = K.Reset()
  ns.SetOpt("bagTint", false)
  local normal, special = EmptyCells(bag)
  assertNotNil(special.herb)
  assertEquals("2", special.herb.text:GetText())
  assertTrue(SameColor(special.herb.bg, 1, 1, 1))
  ns.SetOpt("bagTint", true)
  normal, special = EmptyCells(bag)
  assertTrue(SameColor(special.herb.bg, St.BagColor("herb")))
  assertTrue(SameColor(normal.bg, 1, 1, 1))
end)

test("with the player's key held, pointing at the free cell of the herb bag dims everything that does not lie in it; leaving brings it back", function()
  local bag = K.Reset()
  local normal, special = EmptyCells(bag)
  assertEquals(0, (Dimmed(bag)))
  -- without the key the pointer changes nothing and says nothing
  Point(special.herb)
  local inHerbBag, elsewhere = Dimmed(bag)
  assertEquals(0, inHerbBag + elsewhere)
  assertFalse(GameTooltip:IsShown())
  -- the key goes down while the pointer is there: the window is told by the game's event
  A_Admin.SetAltKeyDown(true)
  A_Admin.FireEvent("MODIFIER_STATE_CHANGED", "LALT", 1)
  inHerbBag, elsewhere = Dimmed(bag)
  assertEquals(0, inHerbBag)
  local others = 0
  for _, h in pairs(K.Holders(bag)) do
    if h:GetID() ~= HERB_BAG then others = others + 1 end
  end
  assertTrue(others > 0)
  assertEquals(others, elsewhere)
  Leave(special.herb)
  inHerbBag, elsewhere = Dimmed(bag)
  assertEquals(0, inHerbBag + elsewhere)
  -- the cell of the ordinary bags: the other way round
  Point(normal)
  inHerbBag, elsewhere = Dimmed(bag)
  assertEquals(10, inHerbBag)
  assertEquals(0, elsewhere)
  Leave(normal)
  inHerbBag, elsewhere = Dimmed(bag)
  assertEquals(0, inHerbBag + elsewhere)
end)

test("the dimming does not stay when the cell goes from under the pointer without the pointer leaving it", function()
  local bag = K.Reset()
  local _, special = EmptyCells(bag)
  A_Admin.SetAltKeyDown(true)
  Point(special.herb)
  local _, elsewhere = Dimmed(bag)
  assertTrue(elsewhere > 0)
  A_Admin.SetMouseOverFrame(nil)          -- the game told the cell nothing
  A_Admin.FireEvent("BAG_UPDATE_DELAYED")
  K.Run(0.1)
  local inHerbBag
  inHerbBag, elsewhere = Dimmed(bag)
  assertEquals(0, inHerbBag + elsewhere)
end)

test("the search and the pointer dim together: an item is bright only when it passes both", function()
  local bag = K.Reset()
  local _, special = EmptyCells(bag)
  local herbItem
  for _, h in pairs(K.Holders(bag)) do
    if h:GetID() == HERB_BAG then herbItem = herbItem or h end
  end
  local name = bag.byKey[herbItem:GetID() .. ":" .. herbItem.button:GetID()].name
  K.Type(bag.searchBox, name)
  K.Run(0.1)
  assertFalse(herbItem.overlay.dim:IsShown())
  local _, special2 = EmptyCells(bag)
  A_Admin.SetAltKeyDown(true)
  Point(special2.herb or special.herb)
  assertFalse(herbItem.overlay.dim:IsShown())
  local bright = 0
  for _, h in pairs(K.Holders(bag)) do
    if not h.overlay.dim:IsShown() then
      bright = bright + 1
      assertEquals(HERB_BAG, h:GetID())
    end
  end
  assertTrue(bright >= 1 and bright < 10)
  Leave(special2.herb or special.herb)
end)

test("with the key held the tooltip of the free cell names the bag and counts its free slots", function()
  local bag = K.Reset()
  local normal, special = EmptyCells(bag)
  A_Admin.SetAltKeyDown(true)
  local lines = K.TooltipLines(function() Point(special.herb) end)
  assertTrue(GameTooltip:IsShown())
  assertEquals("Herb Pouch", lines[1])
  assertEquals("Free slots: 2", lines[2])
  Leave(special.herb)
  assertFalse(GameTooltip:IsShown())
  lines = K.TooltipLines(function() Point(normal) end)
  assertEquals("Ordinary bags", lines[1])
  assertEquals("Free slots: " .. normal.text:GetText(), lines[2])
  Leave(normal)
end)

test("a window says nothing of its own under the pointer until the key is held: labels, reserve cells; a section header never does, its icon in «Shelves» names the section", function()
  local bag = K.Reset()
  local label, header = K.Label(bag, "herbs"), K.Header(bag, "crafting")
  local reserve = K.Cell(bag, function(d) return d.kind == "reserve" end)
  assertNotNil(reserve)
  for _, frame in ipairs({ label, reserve, header }) do
    local lines = K.TooltipLines(function() Point(frame) end)
    assertEquals(0, #lines)
    assertFalse(GameTooltip:IsShown())
    Leave(frame)
  end
  A_Admin.SetAltKeyDown(true)
  local lines = K.TooltipLines(function() Point(label) end)
  assertEquals(ns.Groups.GroupName("herbs"), lines[1])
  assertEquals(2, #lines)                           -- its name and what it holds; no bank is open
  Leave(label)
  for _, frame in ipairs({ reserve, header }) do
    lines = K.TooltipLines(function() Point(frame) end)
    assertEquals(0, #lines)
    Leave(frame)
  end
  A_Admin.SetAltKeyDown(false)
  ns.SetOpt("view", "shelves")
  header = K.Header(bag, "crafting")
  lines = K.TooltipLines(function() Point(header) end)
  assertEquals(1, #lines)
  assertTrue(lines[1]:find(ns.Groups.SectionName("crafting"), 1, true) == 1)
  Leave(header)
  assertFalse(GameTooltip:IsShown())
end)
