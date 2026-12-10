-- Theme «EllesmereUI»: the windows in WoW Forever's own style (the game's art and fonts, the browns of its
-- bags), made for players of EllesmereUI. For a player who has EllesmereUI installed it takes two things of
-- it; without it the theme is the same, with the game's number font:
--   the font picked there, for the numbers on items (its public function GetFontPath)
--   the currencies he ticked in its bag, as the footer's currencies until he picks his own (its saved
--   data, read only: EllesmereUIDB.chars[character].bagCurrency = { [currency id] = place })
-- No code or media of EllesmereUI is used, and no other file of the add-on reads it.
--
-- Adding a theme: a file in this folder that calls ns.RegisterTheme(id, theme) with the members below, and
-- its line in ShelfControl.toc after the themes already there - the game loads only the files the .toc
-- lists. The settings page «Bag» then offers it under «Theme»; the first theme the .toc lists is the
-- default. The id is kept in the players' saved settings: never rename it. NumberFontFile and
-- TrackedCurrencies may be left out.
local _, ns = ...

local function FontPath()
  local eui = EllesmereUI
  if type(eui) ~= "table" or type(eui.GetFontPath) ~= "function" then return nil end
  local ok, path = pcall(eui.GetFontPath)
  return ok and type(path) == "string" and path ~= "" and path or nil
end

-- Currency ids in the order of that bag; nothing when there is no such data.
local function Currencies()
  local ids = {}
  local db = EllesmereUIDB
  local guid = UnitGUID and UnitGUID("player")
  local char = type(db) == "table" and type(db.chars) == "table" and guid and db.chars[guid]
  local tracked = type(char) == "table" and char.bagCurrency
  if type(tracked) ~= "table" then return ids end
  local list = {}
  for id, place in pairs(tracked) do
    if type(id) == "number" and place then table.insert(list, { id = id, place = tonumber(place) or 0 }) end
  end
  table.sort(list, function(a, b)
    if a.place ~= b.place then return a.place < b.place end
    return a.id < b.id
  end)
  for _, e in ipairs(list) do table.insert(ids, e.id) end
  return ids
end

-- "1f1a12" -> { r, g, b } in 0..1: the settings window's colours are kept as the mock-ups give them.
local function Hex(s)
  return { tonumber(s:sub(1, 2), 16) / 255, tonumber(s:sub(3, 4), 16) / 255, tonumber(s:sub(5, 6), 16) / 255 }
end

ns.RegisterTheme("EllesmereUI", {
  name = "EllesmereUI",                   -- what the settings list shows
  FONT = "GameFontNormal",
  FONT_SMALL = "GameFontNormalSmall",
  GOLD = { 1, 0.82, 0 },
  LABEL = { 0.89, 0.78, 0.58 },           -- section and group labels
  LABEL_SMALL = { 0.78, 0.68, 0.52 },
  LINE = { 0.32, 0.24, 0.15 },
  FAINT = { 0.52, 0.48, 0.41 },
  -- The settings window: plain dark surfaces and thin lines in the bag's own browns, gold for what is on
  -- or picked.
  UI = {
    panel = { 0.05, 0.04, 0.035, 0.6 },   -- a surface on the window's background (the column of a page)
    menu = { 0.07, 0.06, 0.05, 1 },       -- a surface over the window (a list, a dialog)
    field = { 0.1, 0.085, 0.07, 1 },      -- a control's own background
    on = { 0.36, 0.27, 0.07 },            -- the background of a switch that is on
    edge = { 0.32, 0.24, 0.15, 1 },
    hover = { 1, 0.82, 0, 0.08 },
    picked = { 1, 0.82, 0, 0.13 },
    accent = { 1, 0.82, 0 },
    text = { 0.93, 0.89, 0.8 },
    dim = { 0.6, 0.55, 0.47 },
  },
  -- The settings window (Settings\Kit\Look.lua reads it): flat dark surfaces, thin brown lines, gold for
  -- what is picked or changed. One colour has one meaning in the whole window.
  SETTINGS = {
    bg = Hex("1d1711"), bgDeep = Hex("15110c"),     -- the page: lighter at its top
    header = Hex("1c1610"), headerTop = Hex("33281a"), headerLine = Hex("6b5630"), rail = Hex("15110c"),
    glow = Hex("7a5a1e"),                 -- the open tab, a heading of a section: gold that fades to the right
    well = Hex("0c0a07"),                 -- a field to type in, the inside of a picture
    line = Hex("3a3226"), edge = Hex("6b5630"),
    title = Hex("f0d890"), picked = Hex("ffd76a"), accent = Hex("e0b050"),
    text = Hex("e6dcc8"), soft = Hex("cfc4ae"), dim = Hex("a89878"), mute = Hex("6f6656"),
    found = Hex("3a2e12"),                -- a row the search found
    active = Hex("2f8f46"),               -- the plate «in effect»
    rowHover = Hex("2a2117"), tabHover = Hex("221b13"),
    button = Hex("241c12"), buttonTop = Hex("3b2e1c"), buttonHover = Hex("4a3a20"), buttonHoverEdge = Hex("a08040"),
    buttonOn = Hex("5a4214"), buttonOnTop = Hex("7a5a1e"), buttonOnText = Hex("fff0c0"),
    closeEdge = Hex("4a3e2a"), fieldEdge = Hex("8a7a5a"),
    picture = Hex("0e0c09"), cell = Hex("8c7651"), cellEdge = Hex("6b5f48"), cellLight = Hex("b09a70"),
    plus = Hex("c8a050"), cornerFill = Hex("3a2c10"), key = Hex("2a2620"), hole = Hex("a89878"),
    dark = Hex("1a140a"),                 -- text on a gold plate
    slide = Hex("a07a30"), slideHeld = Hex("d0a040"), tick = Hex("9a8a6a"),
    menu = Hex("080b16"), menuEdge = Hex("6b6b7a"), menuHover = Hex("24304a"),
    tileText = Hex("b8ac94"), tileHover = Hex("17130d"), activeText = Hex("eaffea"),
  },
  EMPTY_SLOT = "Interface\\PaperDoll\\UI-Backpack-EmptySlot",
  ROCK = "Interface\\FrameGeneral\\UI-Background-Rock",
  ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask",
  LOCK_ATLAS = "UI-CharacterCreate-PadLock",
  NumberFontFile = FontPath,              -- the font file of the numbers on items; nil: the game's number font
  TrackedCurrencies = Currencies,         -- currency ids the footer starts with, before the game's own
})
