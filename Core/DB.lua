-- DB: the saved data and the settings. Everything else reads a setting through ns.Opt and changes it
-- through ns.SetOpt (or an action of Settings\Actions.lua); nothing else writes ShelfControlDB.
--
-- ShelfControlDB (the account):
--   rules            itemID -> group id the player moved the item to
--   pos              window -> { point (a corner), x, y } in screen units; the windows of snapshots
--                    (Features\Alts.lua) as "altBag" and "altBank", absent while they stand by the live ones
--   locked           window -> true while it may not be dragged ("bag", "bank", "altBag", "altBank")
--   collapsed        window -> { section id -> true }
--   folded           window -> { group id -> true } groups shown as their label only
--   settings         the values below that differ from ns.DEFAULTS, plus: bank (the bank's own values),
--                    customGroups, customSeq, groupsOff, groupNames, sectionNames, groupOrder,
--                    sectionOrder, groupFilters (the words the player gave built-in groups), groupTypes
--                    (item type -> the group the player chose for it), conditionGroups (condition -> the group
--                    the player chose for it), customSections,
--                    sectionSeq, groupSections (built-in group -> the section the player put it in),
--                    sectionRows (sections whose groups each start a new row), bagColors
--   profiles         id ("p<n>") -> { name, settings, rules }: the profiles the player made; profileSeq
--   chars            "Name-Realm" -> what each character of the account had when last seen (Game\Snapshot.lua):
--                    { name, class, faction, level, money, bagsAt, bankAt (time() of the last look),
--                      bags = { [bag] = bag }, keys = bag, bank = { [tab] = bag } }; a bag is
--                    { size, family, name?, [slot] = { id, n, link?, q?, bound? } or false }
-- ShelfControlCharDB (the character): pins (window -> itemIDs), currencies,
--                    profile (the id of the profile this character uses; nil: the standard one).
--
-- A profile is one set of «settings» and «rules». The standard one is the account's own two tables above
-- and is always there; the others are copies the player made and changed. ns.db is the saved data with
-- the «settings» and «rules» of the profile in use (ns.UseProfile), so nothing else knows about profiles.
-- The language and the theme are the account's, whatever the profile.
local _, ns = ...

ns.DEFAULTS = {
  pins = true,          -- strip «Pinned»
  pinsAt = "top",       -- where it stands: "top" (over the groups) | "bottom" (under them, over the footer)
  reserve = true,       -- one reserve cell per group
  swapCell = true,      -- while the bank is open, a cell after each group that holds an item: a click on it
                        -- moves the group to the other window (Features\MoveGroup.lua)
  newItems = true,      -- the game's glow on new items
  bagTint = true,       -- free slots of a bag of another type (herb bag, quiver...) are tinted in its colour
  footerMoney = true,   -- money in the footer
  merge = true,         -- stacks of one item are one cell (never while things are handed over: Features\Stacks.lua)
  mergeSingles = { "chests", "recipes", "bags", "shards", "other" }, -- the kinds of things lying one per slot
                        -- that «merge» puts together too (exact copies only, never what is worn:
                        -- Logic\Store.lua, S.SINGLE_KINDS and S.MergeKey)
  emptyEach = false,    -- every free slot is a cell of its own instead of one cell with their number
  emptyCorner = "TOPRIGHT", -- the corner of the block of free slots (ns.CORNERS): in the row of «Pinned» or of
                        -- the items there when it fits whole, else in a row of its own (Logic\Layout.lua)
  emptyInline = true,   -- false: the block always has a row of its own in its corner
  view = "shelves",     -- "shelves": a section is a shelf behind its icon, with no rows of text; "headers"
                        -- («Sections»): a header row per section, a label per group (Logic\Layout.lua)
  density = "normal",   -- «Sections»: "compact" | "normal" | "spacious": every vertical distance (Logic\Layout.lua)
  shelfDensity = "normal", -- «Shelves»: the same
  groupSpacing = "aligned", -- "aligned": one cell step between two groups, on the cell columns; "free": groupGap
  groupMarks = "tint",  -- «Sections»: where one group ends: "off" | "line" (in the gap) | "tint" (behind it)
  shelfMarks = "both",  -- «Shelves»: "off" | "line" | "tint" | "both"
  headerStyle = "slim", -- «Sections»: the section header row: "full" | "slim" | "thin"
  shelfNames = "hold",  -- «Shelves»: group names "hold" (while the key is held) | "need" (2+ groups) | "always"
  altTags = "room",     -- «Shelves»: while the key is held "room" (the rows open) | "overlay" (nothing moves)
  shelfCollapsed = "bottom", -- «Shelves»: a collapsed section "bottom" (its icon in the bottom row) | "stay"
                        -- (keeps its place, one cell high) | "slim" (a thin bar in its place)
  -- rowGap, sectionGap («Sections»), shelfRowGap, shelfGap, nameH, tagH («Shelves»): no default, the
  -- density decides unless the player set one
  bankSame = true,      -- the bank has the bag's settings; off: its own (ns.PER_WINDOW)
  cols = 11,
  scale = 1,            -- the game's own scale: this bag shows everything at once, and enlarged it may be
                        -- taller than the screen
  cell = 37,            -- the game's own item button size
  groupGap = 14,        -- «free» spacing: px between two groups that stand in one row
  countSize = 14,       -- the game's own size of the numbers on items
  anchor = "auto",      -- the corner that stays put when the window grows: "auto" or a corner
  bgOpacity = 100,      -- how solid the window background is, %
  language = "auto",    -- "auto" (the game's language) or a locale of Locales\
  -- theme: the first theme the .toc lists (set by ns.RegisterTheme, UI\Style.lua)
  modKey = "ALT",       -- the key held for what a window does or shows on top of the usual (ns.ModDown)
  -- the bag opens with these windows and closes with them (Features\OpenWith.lua)
  openBank = true,
  openVendor = true,
  openMail = true,
  openAuction = true,
  openTrade = true,
  openCharacter = true,
  openProfessions = false,
}
-- The settings of the windows the bag opens with, in the order the settings list them; also a set:
-- ns.OPEN_WITH[key] is true for each of them.
ns.OPEN_WITH = { "openBank", "openVendor", "openMail", "openAuction", "openTrade", "openCharacter", "openProfessions" }
for _, k in ipairs(ns.OPEN_WITH) do ns.OPEN_WITH[k] = true end
-- The keys «modKey» may be. Shift is not one of them: the game's own Shift+click on an item splits its
-- stack or opens its sockets, and both would happen at once.
ns.MOD_KEYS = { "ALT", "CTRL" }
ns.LIMITS = { cols = { 6, 20, 1 }, scale = { 0.6, 1.6, 0.05 }, cell = { 28, 48, 1 }, countSize = { 8, 20, 1 },
              groupGap = { 10, 36, 1 }, bgOpacity = { 0, 100, 5 }, rowGap = { 6, 14, 1 }, shelfRowGap = { 6, 14, 1 }, shelfGap = { 9, 20, 1 },
              nameH = { 13, 18, 1 }, tagH = { 10, 15, 1 }, sectionGap = { 4, 20, 1 } }
-- Settings the bank may have a value of its own for, while «bankSame» is off (else it has the bag's).
ns.PER_WINDOW = { cols = true, scale = true, pins = true, anchor = true }
ns.CORNERS = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }

-- The settings of the account, whatever the profile.
local ACCOUNT = { language = true, theme = true }

local DB_VERSION = 9

local function MoveDefaultPersonal(s)
  local order = s.sectionOrder
  if type(order) ~= "table" then return end
  local G = ns.Groups
  local known = {}
  for _, id in ipairs(G.SECTIONS) do known[id] = true end
  for _, c in ipairs(type(s.customSections) == "table" and s.customSections or {}) do
    if type(c) == "table" and type(c.id) == "string" then known[c.id] = true end
  end
  local personal, last
  for i, id in ipairs(order) do
    if known[id] then last = i end
    if id == G.PERSONAL then personal = i end
  end
  -- The old default put Personal last. An earlier saved position reflects a manual order.
  if personal and personal ~= last then return end
  if personal then table.remove(order, personal) end
  table.insert(order, 1, G.PERSONAL)
end

function ns.InitDB()
  local db = ShelfControlDB
  local fresh = type(db) ~= "table"
  if fresh then db = {} end
  local was = tonumber(db.version) or 1
  -- 0.2.0 kept a window's place as the game left it after a drag (any point, window units): not what
  -- is kept now, and those windows could hardly be moved anyway
  if was < 2 then db.pos = nil end
  db.version = DB_VERSION
  db.rules = type(db.rules) == "table" and db.rules or {}
  db.pos = type(db.pos) == "table" and db.pos or {}
  db.locked = type(db.locked) == "table" and db.locked or {}
  db.unlocked = nil                                               -- 0.2.0: windows were locked unless listed here
  db.collapsed = type(db.collapsed) == "table" and db.collapsed or {}
  db.folded = type(db.folded) == "table" and db.folded or {}
  db.ui = type(db.ui) == "table" and db.ui or {}                 -- the settings window: the tab it was left on
  db.settings = type(db.settings) == "table" and db.settings or {}
  -- until 0.10.0 the second view was the switch «compact»
  local function MigrateSettings(s)
    if s.compact then s.view = "shelves" end
    s.compact = nil
    -- until 0.13.0 a collapsed shelf kept its place under the switch «shelfStays»
    if s.shelfStays and s.shelfCollapsed == nil then s.shelfCollapsed = "stay" end
    s.shelfStays = nil
    -- until 0.18.0 a bag nobody chose a view for was «Sections»: whoever played with it keeps it
    if not fresh and was < 7 and s.view == nil then s.view = "headers" end
    -- until 0.19.0 «For the vendor» had a switch of its own for being drawn empty: whether a group is drawn
    -- empty is one list now (groupsAlways)
    if s.hideVendor then
      s.groupsAlways = type(s.groupsAlways) == "table" and s.groupsAlways or {}
      if s.groupsAlways.vendor == nil then s.groupsAlways.vendor = false end
    end
    s.hideVendor = nil
    if was < 9 then MoveDefaultPersonal(s) end
  end
  MigrateSettings(db.settings)
  -- 0.2.0 called the tint of bags of another type «profTint»
  if db.settings.profTint ~= nil then db.settings.bagTint, db.settings.profTint = db.settings.profTint, nil end
  -- 0.3.0 had a switch «collapse»: off, nothing was shown folded whatever was kept. A click folds always
  -- now, so what was kept under a switch that was off is dropped and the bag looks as it did.
  if db.settings.collapse == false then db.collapsed, db.folded = {}, {} end
  db.settings.collapse = nil
  -- until 0.5.0 a group kept the item types ticked in it, and one type could be ticked in several
  -- groups. A type has one group now (settings.groupTypes): the first that had it, the player's own first.
  if was < 4 then
    local s, types = db.settings, {}
    local function Take(f, id)
      if type(f) ~= "table" then return end
      for key in pairs(type(f.types) == "table" and f.types or {}) do types[key] = types[key] or id end
      f.types = nil
    end
    for _, c in ipairs(type(s.customGroups) == "table" and s.customGroups or {}) do Take(c, c.id) end
    if type(s.groupFilters) == "table" then
      for _, id in ipairs(ns.Groups.GROUPS) do
        Take(s.groupFilters[id], id)
        if type(s.groupFilters[id]) == "table" and s.groupFilters[id].words == nil then s.groupFilters[id] = nil end
      end
      if not next(s.groupFilters) then s.groupFilters = nil end
    end
    if next(types) then s.groupTypes = types end
  end
  db.profiles = type(db.profiles) == "table" and db.profiles or {}
  for id, p in pairs(db.profiles) do
    if type(p) ~= "table" or type(p.name) ~= "string" then
      db.profiles[id] = nil
    else
      p.settings = type(p.settings) == "table" and p.settings or {}
      MigrateSettings(p.settings)
      p.rules = type(p.rules) == "table" and p.rules or {}
    end
  end
  -- 6: what the other characters of the account had. A record that is not one is dropped: the character
  -- comes back the next time the player logs in with it.
  db.chars = type(db.chars) == "table" and db.chars or {}
  for key, c in pairs(db.chars) do
    if type(key) ~= "string" or type(c) ~= "table" or type(c.name) ~= "string" then db.chars[key] = nil end
  end
  ShelfControlDB = db

  local cdb = ShelfControlCharDB
  if type(cdb) ~= "table" then cdb = {} end
  cdb.version = DB_VERSION
  cdb.pins = type(cdb.pins) == "table" and cdb.pins or {}         -- window -> ordered list of itemIDs
  -- cdb.currencies: ordered currency ids shown in the footer (nil until the first look seeds it)
  if type(cdb.currencies) ~= "table" then cdb.currencies = nil end
  ShelfControlCharDB = cdb
  ns.cdb = cdb
  ns.SetLanguage(db.settings.language)
  ns.UseProfile(cdb.profile)
end

-- The profile in use becomes «id» (one that is gone: the standard one). Open windows are not told here:
-- Settings\Actions.lua does that when the player switches.
ns.STANDARD = "standard"
function ns.UseProfile(id)
  local saved = ShelfControlDB
  local p = id ~= ns.STANDARD and saved.profiles[id] or nil
  ns.profile = p and id or ns.STANDARD
  ns.cdb.profile = p and id or nil
  ns.db = p and setmetatable({ settings = p.settings, rules = p.rules }, { __index = saved }) or saved
  ns.ApplyGroupSettings()
  -- what this profile has changed is listed by the settings window; nobody knows when it was
  if ns.Setup and ns.Setup.Changes then ns.Setup.Changes.Sync(true) end
end

-- What the player set up about groups and sections (his own ones, words, item types, conditions, the
-- ones switched off, the names) reaches the group rules from here.
function ns.ApplyGroupSettings()
  local s = ns.db.settings
  ns.Groups.Configure({ custom = s.customGroups, filters = s.groupFilters, types = s.groupTypes,
                        conditions = s.conditionGroups, off = s.groupsOff, names = s.groupNames,
                        sections = s.customSections, groupSections = s.groupSections, sectionNames = s.sectionNames,
                        always = s.groupsAlways, sectionOrder = s.sectionOrder, groupOrder = s.groupOrder })
end

-- The window whose settings a window has: the bank has the bag's until the player gives it its own.
-- (The windows' places are never shared: ns.db.pos.)
function ns.SettingsOf(win)
  if win == "bank" and not ns.Opt("bankSame") then return "bank" end
  return "bag"
end

-- A setting: the player's value, else the default (within its limits for numbers).
-- win "bank": the bank's own value when it has one (see ns.SettingsOf), else the bag's.
function ns.Opt(key, win)
  local s = ns.db and ns.db.settings
  if ACCOUNT[key] then s = ShelfControlDB and ShelfControlDB.settings end
  local v
  if s and win == "bank" and ns.PER_WINDOW[key] and type(s.bank) == "table" and ns.SettingsOf(win) == "bank" then
    v = s.bank[key]
  end
  if v == nil and s then v = s[key] end
  if v == nil then v = ns.DEFAULTS[key] end
  local lim = ns.LIMITS[key]
  if lim and type(v) == "number" then v = math.max(lim[1], math.min(lim[2], v)) end
  return v
end

function ns.SetOpt(key, value, win)
  local s = ACCOUNT[key] and ShelfControlDB.settings or ns.db.settings
  if win == "bank" and ns.PER_WINDOW[key] then
    s.bank = type(s.bank) == "table" and s.bank or {}
    s.bank[key] = value
  else
    if value == ns.DEFAULTS[key] then value = nil end
    s[key] = value
  end
  if ns.OnSettingChanged then ns.OnSettingChanged(key) end
end

-- Is the player's key held now? With it a right click on an item opens its menu, a click on a group
-- label moves the whole group between the bags and the bank, and the tooltips tell more.
function ns.ModDown()
  if ns.Opt("modKey") == "CTRL" then return IsControlKeyDown() and true or false end
  return IsAltKeyDown() and true or false
end

-- The sections collapsed and the groups folded in a window (shared with the bag like its settings).
function ns.Collapsed(win)
  local key = ns.SettingsOf(win)
  ns.db.collapsed[key] = ns.db.collapsed[key] or {}
  return ns.db.collapsed[key]
end
function ns.Folded(win)
  local key = ns.SettingsOf(win)
  ns.db.folded[key] = ns.db.folded[key] or {}
  return ns.db.folded[key]
end

-- The lock of the live bank is the bag's while the bank shares its settings; a snapshot has its own.
local function LockKey(win)
  if win == "bag" or win == "bank" then return ns.SettingsOf(win) end
  return win
end

function ns.IsLocked(win) return ns.db.locked[LockKey(win)] and true or false end
function ns.SetLockedState(win, locked) ns.db.locked[LockKey(win)] = locked and true or nil end
