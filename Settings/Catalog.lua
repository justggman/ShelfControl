-- Catalog: every setting the window shows, as data. A page takes its settings from here and only says
-- where each stands; «Изменено», the search and «Что это на сумке?» read the same list, so a setting is
-- described once.
--   Catalog.Get(id) -> a Setting         Catalog.Of(tab) -> the settings of a tab, in the page's order
-- A Setting: { id, tab, key (the saved key), kind ("slider" | "check" | "tiles" | "drop" | "checks" | "color"),
--   name (the key of its name), unit, choices = { { value, name, picture } }, step / picH (the pitch of the
--   cells of its pictures and their height, when not 8 and 50),
--   win ("bank": the bank's own value), part / sub (what it changes on the bag: Settings\Highlight.lua),
--   journal (false: not the profile's, «Изменено» does not list it),
--   shown() (false: the page has no such row now), idle() -> the key of why it does nothing now,
--   forced() -> the value in effect whatever is chosen, the key of why,
--   tip = { keys }: what the pointer on the row tells besides the name }
-- and what it can do: Get, Set, Default, Changed, Reset, Say (a value in the player's words).
local _, ns = ...
local T = ns.L

local Catalog = { list = {}, byId = {} }
ns.Setup.Catalog = Catalog

local Setting = ns.Class()
Catalog.Setting = Setting

function Setting:Init(d)
  for k, v in pairs(d) do self[k] = v end
  self.id = self.id or self.key
end

function Setting:Get()
  if self.get then return self.get() end
  return ns.Opt(self.key, self.win)
end

function Setting:Default()
  if self.default then return self.default() end
  return ns.DEFAULTS[self.key]
end

function Setting:Set(value)
  if self.set then return self.set(value) end
  ns.SetOpt(self.key, value, self.win)
end

local function Same(a, b)
  if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 0.0005 end
  if type(a) == "table" and type(b) == "table" then
    for i = 1, math.max(#a, #b) do
      if not Same(a[i], b[i]) then return false end
    end
    return true
  end
  return a == b
end
Catalog.Same = Same

function Setting:Changed() return not Same(self:Get(), self:Default()) end
function Setting:Reset() self:Set(self:Default()) end
function Setting:Shown() return self.shown == nil or self.shown() end
function Setting:Idle() return self.idle and self.idle() or nil end
function Setting:Forced() if self.forced then return self.forced() end end
-- min, max, step
function Setting:Limits()
  local l = ns.LIMITS[self.key]
  return l[1], l[2], l[3]
end
function Setting:Name() return T[self.name] end

function Setting:Choice(value)
  for _, c in ipairs(self.choices or {}) do
    if c.value == value then return c end
  end
end

-- A value as the player reads it: «37 px», «120 %», «вкл.», the name of a choice.
function Setting:Say(value)
  if value == nil then value = self:Get() end
  if self.kind == "check" then return value and T.SET_ON or T.SET_OFF end
  if self.kind == "slider" then
    if self.percent then value = math.floor(value * 100 + 0.5) end
    return self.unit and (value .. " " .. self.unit) or tostring(value)
  end
  if self.kind == "color" then return "" end
  if self.kind == "checks" then   -- a list of the ticked values, in the order of the choices
    if #value == 0 then return T.SET_CHECKS_NONE end
    if #value == #self.choices then return T.SET_CHECKS_ALL end
    return T.SET_CHOSEN:format(#value)
  end
  local c = self:Choice(value)
  return c and Catalog.ChoiceText(c) or tostring(value)
end

-- The name of a choice: a key of the texts, or (text) the word itself - «Alt» is «Alt» in any language.
function Catalog.ChoiceText(c)
  if c.text == nil then return T[c.name] end
  return type(c.text) == "function" and c.text() or c.text
end

---------------------------------------------------------------- the list
local function Add(d)
  local s = Setting:New(d)
  Catalog.list[#Catalog.list + 1] = s
  Catalog.byId[s.id] = s
  return s
end

function Catalog.Get(id) return Catalog.byId[id] end

function Catalog.Of(tab)
  local list = {}
  for _, s in ipairs(Catalog.list) do
    if s.tab == tab then list[#list + 1] = s end
  end
  return list
end

local function Shelves() return ns.Opt("view") == "shelves" end
local function Sections() return ns.Opt("view") ~= "shelves" end
local function Choices(prefix, values, pictures)
  local list = {}
  for i, v in ipairs(values) do
    list[i] = { value = v, name = prefix .. tostring(v):upper(), picture = pictures and pictures[i] }
  end
  return list
end

---------------------------------------------------------------- «Вид сумки»
local BL, GD, GDA, NL = "#6a8a9a", "#e0b050", "#74602f", "#6b5630"
local function P(spec) return (spec:gsub("BL", BL):gsub("GDA", GDA):gsub("GD", GD):gsub("NL", NL)) end

Add({ key = "view", tab = "view", kind = "tiles", step = 14, picH = 56, name = "OPT_VIEW", part = "layout", choices = {
  { value = "headers", name = "OPT_VIEW_HEADERS", picture = P("r 3 3 80 8 GD;k 4 14 3 1;k 50 14 2 1 BL;r 3 29 80 8 GD;k 4 40 3 1") },
  { value = "shelves", name = "OPT_VIEW_SHELVES", picture = P("r 3 4 11 11 GD;k 18 3 3 1;k 62 3 1 1 BL;r 3 18 80 1 NL;"
    .. "r 3 21 11 11 GD;k 18 20 4 1;r 3 35 80 1 NL;r 3 38 11 11 GD;k 18 37 2 1 BL") },
} })

local DENSITY = Choices("OPT_DENSITY_", { "compact", "normal", "spacious" }, {
  P("r 43 4 3 43 GD;k 3 4 3 1;k 46 4 2 1 BL;k 3 19 3 1;k 46 19 2 1 BL;k 3 34 3 1;k 46 34 2 1 BL"),
  P("r 44 3 9 48 GD;k 4 3 3 1;k 53 3 2 1 BL;k 4 21 3 1;k 53 21 2 1 BL;k 4 39 2 1;k 53 39 2 1 BL"),
  P("r 30 4 20 38 GD;k 4 4 2 1;k 50 4 2 1 BL;k 4 30 2 1;k 50 30 2 1 BL"),
})
Add({ key = "density", tab = "view", kind = "tiles", step = 14, picH = 56, name = "OPT_DENSITY", part = "layout", choices = DENSITY, shown = Sections })
Add({ key = "shelfDensity", tab = "view", kind = "tiles", step = 14, picH = 56, name = "OPT_DENSITY", part = "layout", choices = DENSITY, shown = Shelves })

-- A number the density sets unless the player set his own: the density's number is its «как было».
local function Number(key, name, shelves)
  local function Base()
    local L = ns.Layout
    local d = shelves and (L.SHELF_DENSITY[ns.Opt("shelfDensity")] or L.SHELF_DENSITY.normal)
      or (L.DENSITY[ns.Opt("density")] or L.DENSITY.normal)
    return d[key == "shelfRowGap" and "rowGap" or key]
  end
  Add({ key = key, tab = "view", kind = "slider", name = name, unit = "px", part = "layout",
        shown = shelves and Shelves or Sections, default = Base,
        get = function() return ns.Opt(key) or Base() end,
        set = function(v) ns.SetOpt(key, v ~= Base() and v or nil) end })
end
Number("rowGap", "OPT_NUM_ROW_GAP", false)
Number("sectionGap", "OPT_NUM_SECTION_GAP", false)
Number("shelfRowGap", "OPT_NUM_ROW_GAP", true)
Number("shelfGap", "OPT_NUM_SHELF_GAP", true)
Number("nameH", "SET_NUM_NAME_H", true)
Number("tagH", "SET_NUM_TAG_H", true)

Add({ key = "cols", tab = "view", kind = "slider", name = "OPT_COLS", part = "layout" })

Add({ key = "groupSpacing", tab = "view", kind = "tiles", step = 14, picH = 56, name = "SET_SPACING", part = "groups", choices = {
  { value = "aligned", name = "SET_SPACING_ALIGNED",
    picture = P("k 4 8 3 1;u 46 8 12 12 GD;k 60 8 1 1 BL;k 4 32 2 1;u 32 32 12 12 GD;k 46 32 2 1 BL") },
  { value = "free", name = "SET_SPACING_FREE",
    picture = P("k 4 8 3 1;r 44 8 20 12 GD;k 64 8 1 1 BL;k 4 32 2 1;r 30 32 20 12 GD;k 50 32 2 1 BL") },
} })

Add({ key = "headerStyle", tab = "view", kind = "tiles", step = 14, picH = 56, name = "OPT_HEADER", part = "headers", shown = Sections,
      choices = Choices("OPT_HEADER_", { "full", "slim", "thin" }, {
  P("r 3 3 80 16 GD;r 8 9 30 4 #0e0c09;k 4 23 4 1;k 62 23 1 1 BL;k 4 37 3 1"),
  P("r 3 3 80 8 GD;r 8 5 24 3 #0e0c09;k 4 15 4 1;k 62 15 1 1 BL;k 4 29 3 1"),
  P("r 3 3 80 2 GD;k 4 9 4 1;k 62 9 1 1 BL;k 4 23 3 1;k 4 37 2 1 BL"),
}) })

Add({ key = "shelfNames", tab = "view", kind = "tiles", step = 14, picH = 56, name = "OPT_NAMES", part = "groups", shown = Shelves,
      choices = Choices("SET_NAMES_", { "hold", "need", "always" }, {
  P("k 4 6 3 1;k 50 6 2 1 BL;r 3 23 80 1 NL;k 4 29 3 1;u 51 31 32 20 GD;x 53 33 28 16 Alt"),
  P("r 4 3 26 5 GD;r 50 3 26 5 GD;k 4 11 3 1;k 50 11 2 1 BL;r 3 28 80 1 NL;k 4 34 4 1"),
  P("r 4 3 26 5 GD;r 50 3 26 5 GD;k 4 11 3 1;k 50 11 2 1 BL;r 3 28 80 1 NL;r 4 32 26 5 GD;k 4 40 4 1"),
}) })

-- saved as a word ("room" | "overlay"), shown as a switch
Add({ key = "altTags", tab = "view", kind = "check", name = "SET_ALT_ROOM", part = "groups", shown = Shelves,
      default = function() return ns.DEFAULTS.altTags == "room" end,
      get = function() return ns.Opt("altTags") == "room" end,
      set = function(on) ns.SetOpt("altTags", on and "room" or "overlay") end,
      idle = function() return ns.Opt("shelfNames") == "always" and "SET_WHY_NAMES_ALWAYS" or nil end })

Add({ key = "groupGap", tab = "view", kind = "slider", name = "SET_GROUP_GAP", unit = "px", part = "groups",
      idle = function() return ns.Opt("groupSpacing") ~= "free" and "SET_WHY_ALIGNED" or nil end })

local ET, EB, EL = "r 3 4 32 18 GDA;r 41 4 32 18 GDA;r 2 30 46 18 GDA;r 53 30 32 18 GDA;",
  "k 6 7 2 1;k 44 7 2 1 BL;k 5 33 3 1;k 56 33 2 1 BL", ";r 37 5 3 16 GD;r 49 31 3 16 GD"
local MARKS = Choices("SET_MARKS_", { "off", "line", "tint", "both" }, { P(EB), P(EB .. EL), P(ET .. EB), P(ET .. EB .. EL) })
Add({ key = "groupMarks", tab = "view", kind = "tiles", step = 14, picH = 56, name = "SET_MARKS", part = "groups", shown = Sections,
      choices = { MARKS[1], MARKS[2], MARKS[3] } })
Add({ key = "shelfMarks", tab = "view", kind = "tiles", step = 14, picH = 56, name = "SET_MARKS", part = "groups", shown = Shelves, choices = MARKS })

Add({ key = "shelfCollapsed", tab = "view", kind = "drop", name = "OPT_COLLAPSED", part = "layout", shown = Shelves,
      choices = Choices("SET_COLLAPSED_", { "bottom", "stay", "slim" }) })

---------------------------------------------------------------- «Ячейки»
Add({ key = "cell", tab = "cells", kind = "slider", name = "OPT_CELL", unit = "px", part = "cells" })
Add({ key = "countSize", tab = "cells", kind = "slider", name = "SET_COUNT_SIZE", part = "cells" })

-- While things are handed over the stacks lie apart whatever is chosen (Features\Stacks.lua).
Add({ key = "merge", tab = "cells", kind = "tiles", name = "SET_SAME_ITEMS", part = "cells", choices = {
  { value = true, name = "SET_MERGE_ON", picture = "b 27 10 34 80" },
  { value = false, name = "SET_MERGE_OFF", picture = "b 3 15 18 20;b 24 15 18 20;b 45 15 18 20;b 66 15 18 20" },
}, forced = function()
  if ns.HandingOver and ns.HandingOver() then return false, "SET_WHY_MERGE" end
end })
-- Which kinds of things lying one per slot «merge» puts into one cell too (Logic\Store.lua).
Add({ key = "mergeSingles", tab = "cells", kind = "checks", name = "SET_SINGLES", part = "cells",
      tip = { "SET_SINGLES_TIP" },
      choices = Choices("SET_SINGLES_", { "chests", "recipes", "bags", "shards", "other" }),   -- S.SINGLE_KINDS
      idle = function() return not ns.Opt("merge") and "SET_WHY_MERGE_OFF" or nil end })
Add({ key = "newItems", tab = "cells", kind = "check", name = "OPT_NEW", part = "cells" })

-- Two saved keys, one choice: the corner of the block of free slots, or every free slot a cell of its own.
local EACH = "EACH"
Catalog.EACH = EACH
Add({ id = "emptyPlace", key = "emptyCorner", tab = "cells", kind = "tiles", name = "SET_FREE", part = "free", step = 10,
      default = function() return ns.DEFAULTS.emptyCorner end,
      get = function() return ns.Opt("emptyEach") and EACH or ns.Opt("emptyCorner") end,
      set = function(v)
        if v == EACH then return ns.SetOpt("emptyEach", true) end
        ns.db.settings.emptyEach = nil
        ns.db.settings.emptyCorner = v ~= ns.DEFAULTS.emptyCorner and v or nil
        ns.OnSettingChanged("emptyCorner")
      end,
      choices = {
  { value = "TOPRIGHT", name = "SET_FREE_TOPRIGHT", picture = "k 3 4 6 2 #7a4a3e;k 3 24 8 2 #4a6e4a;n 63 4 18 18 14 cc" },
  { value = "TOPLEFT", name = "SET_FREE_TOPLEFT", picture = "k 23 4 6 2 #7a4a3e;k 3 24 8 2 #4a6e4a;n 3 4 18 18 14 cc" },
  { value = "BOTTOMRIGHT", name = "SET_FREE_BOTTOMRIGHT", picture = "k 3 4 8 2 #7a4a3e;k 3 24 6 2 #4a6e4a;n 63 24 18 18 14 cc" },
  { value = "BOTTOMLEFT", name = "SET_FREE_BOTTOMLEFT", picture = "k 3 4 8 2 #7a4a3e;k 23 24 6 2 #4a6e4a;n 3 24 18 18 14 cc" },
  { value = EACH, name = "SET_FREE_EACH", picture = "k 3 4 8 1 #7a4a3e;k 3 14 5 1 #4a6e4a;r 3 26 80 1 #6b5630;e 3 30 8" },
} })
Add({ key = "emptyInline", tab = "cells", kind = "check", name = "SET_FREE_INLINE", part = "free",
      idle = function() return ns.Opt("emptyEach") and "SET_WHY_EACH" or nil end })
Add({ key = "reserve", tab = "cells", kind = "check", name = "SET_RESERVE", part = "cells" })
Add({ key = "swapCell", tab = "cells", kind = "check", name = "SET_SWAP_CELL", part = "cells", note = "SET_NOTE_BANK_OPEN" })

Add({ key = "bagTint", tab = "cells", kind = "check", name = "SET_BAG_TINT", part = "special" })
-- the colour of each type of special bag: { r, g, b }
for _, btype in ipairs(ns.Style and ns.Style.BAG_TYPES or {}) do
  Add({ id = "bagColor." .. btype, key = "bagColors", tab = "cells", kind = "color", name = "SET_BAG_" .. btype:upper(),
        part = "special", sub = btype,
        default = function() return ns.Style.BAG_COLORS[btype] end,
        get = function() return { ns.Style.BagColor(btype) } end,
        set = function(c) ns.SetBagColor(btype, c[1], c[2], c[3]) end,
        idle = function() return not ns.Opt("bagTint") or nil end })
end

---------------------------------------------------------------- «Окно»
local ANCHORS = {
  { value = "auto", name = "SET_ANCHOR_AUTO", picture = "u 4 4 30 22 #6b5630;r 2 2 4 4 #e0b050;u 50 20 30 22 #6b5630;r 78 40 4 4 #e0b050" },
  { value = "TOPLEFT", name = "OPT_ANCHOR_TOPLEFT", picture = "u 10 6 68 38 #5a4a2c;u 10 6 40 22 #8a7a5a;r 8 4 5 5 #e0b050" },
  { value = "TOPRIGHT", name = "OPT_ANCHOR_TOPRIGHT", picture = "u 10 6 68 38 #5a4a2c;u 38 6 40 22 #8a7a5a;r 75 4 5 5 #e0b050" },
  { value = "BOTTOMLEFT", name = "OPT_ANCHOR_BOTTOMLEFT", picture = "u 10 6 68 38 #5a4a2c;u 10 22 40 22 #8a7a5a;r 8 41 5 5 #e0b050" },
  { value = "BOTTOMRIGHT", name = "OPT_ANCHOR_BOTTOMRIGHT", picture = "u 10 6 68 38 #5a4a2c;u 38 22 40 22 #8a7a5a;r 75 41 5 5 #e0b050" },
}
Catalog.ANCHORS = ANCHORS

Add({ key = "scale", tab = "window", kind = "slider", name = "OPT_SCALE", unit = "%", percent = true, part = "window" })
Add({ key = "bgOpacity", tab = "window", kind = "slider", name = "SET_BG", unit = "%", part = "window" })
-- the lock is the account's, like the window's place
Add({ id = "lock", tab = "window", kind = "check", name = "SET_LOCK", part = "window", journal = false,
      default = function() return false end,
      get = function() return ns.IsLocked("bag") end,
      set = function(on)
        ns.SetLockedState("bag", on)
        ns.OnSettingChanged("lock")
      end })
Add({ key = "anchor", tab = "window", kind = "tiles", name = "SET_ANCHOR", part = "window", choices = ANCHORS })
for _, key in ipairs(ns.OPEN_WITH) do
  Add({ key = key, tab = "window", kind = "check", name = "OPT_OPEN_" .. key:sub(5):upper() })
end
Add({ key = "footerMoney", tab = "window", kind = "check", name = "OPT_FOOTER_MONEY", part = "money" })

---------------------------------------------------------------- «Группы»: the page of «Pinned»
-- group: the group whose page holds the row (Pages\PinnedPage.lua).
Add({ key = "pins", tab = "groups", group = ns.Groups.PINNED, kind = "check", name = "SET_PINS", part = "pins" })
Add({ key = "pinsAt", tab = "groups", group = ns.Groups.PINNED, kind = "drop", name = "SET_PINS_AT", part = "pins",
      choices = Choices("SET_PINS_AT_", { "top", "bottom" }), shown = function() return ns.Opt("pins") end })

---------------------------------------------------------------- «Банк»
-- The bank has the bag's window until the player gives it its own («Своё»). Its own values start as the
-- bag's: «как было» of each is the bag's value, and a value put back to it is forgotten, so it follows
-- the bag again. While the bank is «Как у сумки» its own values sleep: the rows are pale and show the bag's.
local function BankSame() return ns.Opt("bankSame") end
local function BankSleeps() return BankSame() or nil end
local BANK_PICTURES = {
  "u 6 10 34 30 #8a7a5a;k 10 14 3 2 #8a7a5a;u 48 10 34 30 #8a7a5a;k 52 14 3 2 #8a7a5a",
  "u 10 4 24 42 #e0b050;k 14 8 2 4 #e0b050;u 48 10 34 30 #8a7a5a;k 52 14 3 2 #8a7a5a",
}
Add({ key = "bankSame", tab = "bank", kind = "tiles", name = "SET_BANK_WINDOW", part = "window", win = "bank", choices = {
  { value = true, name = "SET_BANK_SAME", picture = BANK_PICTURES[1] },
  { value = false, name = "SET_BANK_OWN", picture = BANK_PICTURES[2] },
} })

local function OfBank(key, d)
  d.id, d.key, d.tab, d.win = "bank." .. key, key, "bank", "bank"
  d.idle = d.idle or BankSleeps
  d.default = function() return ns.Opt(key) end
  d.set = function(value)
    if Same(value, ns.Opt(key)) then value = nil end
    ns.SetOpt(key, value, "bank")
  end
  return Add(d)
end
OfBank("cols", { kind = "slider", name = "OPT_COLS", part = "window" })
OfBank("scale", { kind = "slider", name = "OPT_SCALE", unit = "%", percent = true, part = "window" })
OfBank("pins", { kind = "check", name = "SET_PINS", part = "pins" })
Add({ id = "bank.lock", tab = "bank", kind = "check", name = "SET_LOCK", part = "window", win = "bank",
      journal = false, idle = BankSleeps,
      default = function() return false end,
      get = function() return ns.IsLocked("bank") end,
      set = function(on)
        ns.SetLockedState("bank", on)
        ns.OnSettingChanged("lock")
      end })
OfBank("anchor", { kind = "tiles", name = "SET_BANK_ANCHOR", part = "window", choices = ANCHORS,
                   idle = function() return BankSame() and "SET_WHY_AS_BAG" or nil end })

-- Every value the bank has of its own, the sleeping ones too, is forgotten («Как было изначально»).
function Catalog.ForgetBank()
  ns.db.settings.bank = nil
  ns.SetOpt("bankSame", true)
end
function Catalog.BankHasOwn()
  return not BankSame() or next(type(ns.db.settings.bank) == "table" and ns.db.settings.bank or {}) ~= nil
end

---------------------------------------------------------------- «Общее»
-- The key held for what a click does on top of the usual (ns.ModDown).
Add({ key = "modKey", tab = "general", kind = "drop", name = "SET_MOD_CLICK",
      tip = { "SET_MOD_TIP_MENU", "SET_MOD_TIP_GROUP", "SET_MOD_TIP_ROWS" },
      choices = { { value = "ALT", text = "Alt" }, { value = "CTRL", text = "Ctrl" } } })

-- The language is the account's, not the profile's: no gold mark and no line in «Изменено». The texts
-- are taken when the windows are built, so a new language is complete after the interface is loaded again.
local function GameLanguage()
  local code = GetLocale and GetLocale() or "enUS"
  return ns.LOCALES[code] and code or "enUS"
end
local LANGUAGES = { { value = "auto", text = function() return T.SET_LANGUAGE_AUTO:format(ns.LANGUAGE_NAMES[GameLanguage()]) end } }
for _, code in ipairs(ns.LANGUAGES) do
  LANGUAGES[#LANGUAGES + 1] = { value = code, text = ns.LANGUAGE_NAMES[code] }
end
Add({ key = "language", tab = "general", kind = "drop", name = "OPT_LANGUAGE", journal = false,
      choices = LANGUAGES })

-- The language the saved choice asks for; it differs from ns.language until the interface is loaded again.
function Catalog.LanguageWanted()
  local code = ns.Opt("language")
  return ns.LOCALES[code] and code or GameLanguage()
end
