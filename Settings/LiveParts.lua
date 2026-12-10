-- LiveParts: what the panel of the settings mode shows, as data. A part is a list of rows; the panel
-- (Settings\LivePanel.lua) draws a row by its kind and knows nothing about a setting. To change a text,
-- the order or the look of a part, change it here (the texts themselves are in Locales\).
--
-- A part:  id, name (key of its text), list ("bag" or "other": which heading of the list it stands under),
--          rows, badge() -> text beside its name in the list, reset { label, state(), restore(state),
--          defaults() } for its «Сбросить ...» button.
-- A row:   kind "switch" | "slider" | "drop" | "corner" | "color" | "button" | "heading" | "note" | "reset",
--          label (key), tip (key: the body of its tooltip), indent (stands under the row above it),
--          shown() -> false hides it, off() -> why it cannot be used now (text of its tooltip) or nil,
--          get(), set(value), default (the value «по умолчанию»), text(value) -> how a value is written,
--          slider: min, max, step;  drop: choices() -> { { key, text } };  corner: one of ns.CORNERS;
--          color: get() -> r, g, b,
--          set(r, g, b), default { r, g, b }, show (what its hover outlines on the bag);
--          switch: sample(frame) draws a small picture beside it and gives the frame Set(on);
--          button: click(), text() -> its text when that changes;
--          checks: items() -> the list (Actions: ns.CurrencyItems), has(key), toggle(key, on), text().
local _, ns = ...
local St, T, Kit, G = ns.Style, ns.L, ns.SettingsKit, ns.Groups
local Live = ns.Live

local function OnOff(v) return v and T.LIVE_ON or T.LIVE_OFF end

-- A row bound to one setting of the bag (ns.Opt).
local function Opt(kind, key, row)
  row = row or {}
  row.kind, row.key = kind, key
  row.get = function() return ns.Opt(key) end
  row.set = function(v) ns.SetOpt(key, v) end
  row.default = ns.DEFAULTS[key]
  if kind == "switch" then row.text = OnOff end
  if kind == "slider" then
    local lim = ns.LIMITS[key]
    row.min, row.max, row.step = lim[1], lim[2], lim[3]
    row.text = function(v) return lim[3] < 1 and string.format("%.2f", v) or tostring(v) end
  end
  return row
end

-- The state of some settings, to undo a part's reset.
local function OptState(keys)
  return {
    state = function()
      local s = {}
      for _, k in ipairs(keys) do s[k] = ns.Opt(k) end
      return s
    end,
    restore = function(s) for _, k in ipairs(keys) do if ns.Opt(k) ~= s[k] then ns.SetOpt(k, s[k]) end end end,
    defaults = function() for _, k in ipairs(keys) do if ns.Opt(k) ~= ns.DEFAULTS[k] then ns.SetOpt(k, ns.DEFAULTS[k]) end end end,
  }
end

---------------------------------------------------------------- «Окно»
local function Corners()
  local list = { { key = "auto", text = T.OPT_ANCHOR_AUTO } }
  for _, c in ipairs(ns.CORNERS) do list[#list + 1] = { key = c, text = T["OPT_ANCHOR_" .. c] } end
  return list
end
local function CornerName(v)
  for _, c in ipairs(Corners()) do if c.key == v then return c.text end end
  return tostring(v)
end

local windowReset = OptState({ "scale", "bgOpacity", "anchor", unpack(ns.OPEN_WITH) })
do
  -- the lock is the window's too; where the window stands is not a setting and is never reset
  local state, restore, defaults = windowReset.state, windowReset.restore, windowReset.defaults
  windowReset.state = function() local s = state(); s.locked = ns.IsLocked("bag"); return s end
  windowReset.restore = function(s) restore(s); ns.bag:SetLocked(s.locked) end
  windowReset.defaults = function() defaults(); ns.bag:SetLocked(false) end
  windowReset.label = "LIVE_RESET_WINDOW"
end

local window = {
  id = "window", name = "LIVE_PART_WINDOW", list = "bag", reset = windowReset,
  rows = {
    Opt("slider", "scale", { label = "OPT_SCALE" }),
    Opt("slider", "bgOpacity", { label = "OPT_BG_OPACITY" }),
    { kind = "heading", label = "OPT_POSITION" },
    { kind = "switch", label = "OPT_LOCK", default = false, text = OnOff,
      get = function() return ns.IsLocked("bag") end, set = function(v) ns.bag:SetLocked(v) end },
    Opt("drop", "anchor", { label = "LIVE_ANCHOR", tip = "OPT_ANCHOR_TIP", choices = Corners, text = CornerName }),
    { kind = "button", label = "OPT_POS_RESET", click = function() ns.ResetPosition("bag"); Live.Dock() end },
    { kind = "heading", label = "OPT_OPEN_WITH" },
    Opt("switch", "openBank", { label = "OPT_OPEN_BANK" }),
    Opt("switch", "openVendor", { label = "OPT_OPEN_VENDOR" }),
    Opt("switch", "openMail", { label = "OPT_OPEN_MAIL" }),
    Opt("switch", "openAuction", { label = "OPT_OPEN_AUCTION" }),
    Opt("switch", "openTrade", { label = "OPT_OPEN_TRADE" }),
    Opt("switch", "openCharacter", { label = "OPT_OPEN_CHARACTER" }),
    Opt("switch", "openProfessions", { label = "OPT_OPEN_PROFESSIONS" }),
    { kind = "reset" },
  },
}

---------------------------------------------------------------- «Цвета специальных сумок»
local function HasSpecialBag()
  local Scan = ns.Scan
  local reagent = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
  for _, bag in ipairs(ns.bag.opts.bags()) do
    if (C_Container.GetContainerNumSlots(bag) or 0) > 0 then
      local _, family = C_Container.GetContainerNumFreeSlots(bag)
      if Scan.BagType(family, reagent ~= nil and bag == reagent) then return true end
    end
  end
  return false
end

local function Hex(c) return string.format("#%02x%02x%02x", c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5) end
local function TintOff() return not ns.Opt("bagTint") and T.LIVE_TINT_OFF or nil end

local special = {
  id = "special", name = "LIVE_PART_SPECIAL", list = "bag",
  badge = function()
    if not ns.Opt("bagTint") then return T.LIVE_BADGE_OFF end
    if not HasSpecialBag() then return T.LIVE_BADGE_NONE end
  end,
  reset = {
    label = "LIVE_RESET_SPECIAL",
    state = function()
      local s = { tint = ns.Opt("bagTint"), colors = {} }
      for _, b in ipairs(St.BAG_TYPES) do s.colors[b] = { St.BagColor(b) } end
      return s
    end,
    restore = function(s)
      if ns.Opt("bagTint") ~= s.tint then ns.SetOpt("bagTint", s.tint) end
      for _, b in ipairs(St.BAG_TYPES) do ns.SetBagColor(b, s.colors[b][1], s.colors[b][2], s.colors[b][3]) end
    end,
    defaults = function()
      if ns.Opt("bagTint") ~= ns.DEFAULTS.bagTint then ns.SetOpt("bagTint", ns.DEFAULTS.bagTint) end
      for _, b in ipairs(St.BAG_TYPES) do local c = St.BAG_COLORS[b]; ns.SetBagColor(b, c[1], c[2], c[3]) end
    end,
  },
  rows = {
    { kind = "note", label = "LIVE_SPECIAL_NONE", shown = function() return not HasSpecialBag() end },
    Opt("switch", "bagTint", { label = "LIVE_TINT" }),
  },
}
for _, btype in ipairs(St.BAG_TYPES) do
  special.rows[#special.rows + 1] = {
    kind = "color", label = "BAGTYPE_" .. btype:upper(), indent = true, off = TintOff, show = btype,
    get = function() return St.BagColor(btype) end,
    set = function(r, g, b) ns.SetBagColor(btype, r, g, b) end,
    default = St.BAG_COLORS[btype], text = Hex,
  }
end
special.rows[#special.rows + 1] = { kind = "reset" }

---------------------------------------------------------------- «Раскладка»
-- The reset of a part that is only settings: its keys and the text of its button.
local function Reset(label, keys)
  local r = OptState(keys)
  r.label = label
  return r
end

local function Views()
  return { { key = "headers", text = T.OPT_VIEW_HEADERS }, { key = "shelves", text = T.OPT_VIEW_SHELVES } }
end
local function ViewName(v) return v == "shelves" and T.OPT_VIEW_SHELVES or T.OPT_VIEW_HEADERS end
local function Shelves() return ns.Opt("view") == "shelves" end
local function Sections() return ns.Opt("view") ~= "shelves" end

-- A drop of named choices: the key of each text is prefix .. the choice in capitals.
local function Choices(prefix, keys)
  local function name(v) return T[prefix .. v:upper()] end
  return function()
    local list = {}
    for _, k in ipairs(keys) do list[#list + 1] = { key = k, text = name(k) } end
    return list
  end, name
end
local function Drop(key, label, keys, row)
  row = row or {}
  row.label = label
  row.choices, row.text = Choices(label .. "_", keys)
  return Opt("drop", key, row)
end

-- A number the density sets unless the player set it himself: the slider shows the number in use, and
-- the density's own number is its «по умолчанию» (setting it back clears the player's one).
local function Number(key, label, shelves, shown)
  local row = Opt("slider", key, { label = label, indent = true, fold = "numbers", shown = shown })
  local function Base()
    local L = ns.Layout
    local d = shelves and (L.SHELF_DENSITY[ns.Opt("shelfDensity")] or L.SHELF_DENSITY.normal)
      or (L.DENSITY[ns.Opt("density")] or L.DENSITY.normal)
    return d[key == "shelfRowGap" and "rowGap" or key]
  end
  row.default = Base
  row.get = function() return ns.Opt(key) or Base() end
  row.set = function(v) ns.SetOpt(key, v ~= Base() and v or nil) end
  return row
end

local NUMBERS = { "rowGap", "sectionGap", "shelfRowGap", "shelfGap", "nameH", "tagH" }
local LAYOUT_KEYS = { "view", "cols", "density", "shelfDensity", "groupSpacing", "groupGap", "groupMarks", "shelfMarks",
                      "headerStyle", "shelfNames", "altTags", "shelfCollapsed", "hideVendor" }
for _, k in ipairs(NUMBERS) do LAYOUT_KEYS[#LAYOUT_KEYS + 1] = k end

local layout = {
  id = "layout", name = "LIVE_PART_LAYOUT", list = "bag",
  reset = Reset("LIVE_RESET_LAYOUT", LAYOUT_KEYS),
  rows = {
    Opt("drop", "view", { label = "OPT_VIEW", tip = "OPT_VIEW_TIP", choices = Views, text = ViewName }),
    Drop("density", "OPT_DENSITY", { "compact", "normal", "spacious" }, { shown = Sections }),
    Drop("shelfDensity", "OPT_DENSITY", { "compact", "normal", "spacious" }, { shown = Shelves }),
    Opt("slider", "cols", { label = "OPT_COLS" }),
    Drop("groupSpacing", "OPT_SPACING", { "aligned", "free" }, { tip = "OPT_SPACING_TIP" }),
    Opt("slider", "groupGap", { label = "OPT_GROUP_GAP", indent = true,
      shown = function() return ns.Opt("groupSpacing") == "free" end }),
    Drop("groupMarks", "OPT_MARKS", { "off", "line", "tint" }, { shown = Sections }),
    Drop("shelfMarks", "OPT_MARKS", { "off", "line", "tint", "both" }, { shown = Shelves }),
    Drop("headerStyle", "OPT_HEADER", { "full", "slim", "thin" }, { shown = Sections }),
    Drop("shelfNames", "OPT_NAMES", { "hold", "need", "always" }, { shown = Shelves, tip = "OPT_NAMES_TIP" }),
    Drop("altTags", "OPT_ALT_TAGS", { "room", "overlay" }, { tip = "OPT_ALT_TAGS_TIP",
      shown = function() return Shelves() and ns.Opt("shelfNames") ~= "always" end }),
    Drop("shelfCollapsed", "OPT_COLLAPSED", { "bottom", "stay", "slim" }, { shown = Shelves }),
    Opt("switch", "hideVendor", { label = "OPT_HIDE_VENDOR", tip = "OPT_HIDE_VENDOR_TIP" }),
    { kind = "fold", id = "numbers", label = "OPT_NUMBERS" },
    Number("rowGap", "OPT_NUM_ROW_GAP", false, Sections),
    Number("sectionGap", "OPT_NUM_SECTION_GAP", false, Sections),
    Number("shelfRowGap", "OPT_NUM_ROW_GAP", true, Shelves),
    Number("shelfGap", "OPT_NUM_SHELF_GAP", true, Shelves),
    Number("nameH", "OPT_NUM_NAME_H", true, Shelves),
    Number("tagH", "OPT_NUM_TAG_H", true, Shelves),
    { kind = "reset" },
  },
}

---------------------------------------------------------------- «Закреплённое»
local pins = {
  id = "pins", name = "PINNED", list = "bag", reset = Reset("LIVE_RESET_PINS", { "pins" }),
  badge = function() if not ns.Opt("pins") then return T.LIVE_BADGE_OFF end end,
  rows = {
    Opt("switch", "pins", { label = "OPT_PINS", tip = "OPT_PINS_TIP" }),
    { kind = "reset" },
  },
}

---------------------------------------------------------------- «Ячейки»
-- The group of the item that was clicked on the bag (nil: the part was picked from the list, or the item
-- is a pinned one).
local function ClickedGroup() return Live.part == "cells" and Live.sub and Live.sub.group or nil end

-- A cell with the game's glow of a new item, lit while the setting is on.
local function NewItemSample(f)
  Kit.Fill(f, St.UI.field)
  local icon = f:CreateTexture(nil, "ARTWORK")
  icon:SetPoint("TOPLEFT", 1, -1)
  icon:SetPoint("BOTTOMRIGHT", -1, 1)
  icon:SetTexture("Interface\\Icons\\INV_Potion_54")
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local glow = f:CreateTexture(nil, "OVERLAY")
  glow:SetPoint("TOPLEFT", -1, 1)
  glow:SetPoint("BOTTOMRIGHT", 1, -1)
  if glow.SetAtlas then glow:SetAtlas(NEW_ITEM_ATLAS_BY_QUALITY and NEW_ITEM_ATLAS_BY_QUALITY[2] or "bags-glow-green") end
  glow:SetBlendMode("ADD")
  f.glow = glow
  function f:Set(on) self.glow:SetShown(on) end
end

local cells = {
  id = "cells", name = "LIVE_PART_CELLS", list = "bag",
  reset = Reset("LIVE_RESET_CELLS", { "cell", "countSize", "merge", "newItems" }),
  rows = {
    { kind = "button", label = "LIVE_OPEN_GROUP", shown = function() return ClickedGroup() ~= nil end,
      text = function() return T.F("LIVE_OPEN_GROUP", G.GroupName(ClickedGroup())) end,
      click = function() Live.Pick("groups", { group = ClickedGroup() }) end },
    Opt("slider", "cell", { label = "OPT_CELL" }),
    Opt("slider", "countSize", { label = "OPT_COUNT_SIZE" }),
    Opt("switch", "merge", { label = "OPT_MERGE", tip = "OPT_MERGE_TIP" }),
    Opt("switch", "newItems", { label = "OPT_NEW", sample = NewItemSample }),
    { kind = "reset" },
  },
}

---------------------------------------------------------------- «Свободные ячейки»
local function EachShown() return ns.Opt("emptyEach") and T.OPT_EMPTY_EACH_ON or nil end

local free = {
  id = "free", name = "LIVE_PART_FREE", list = "bag",
  reset = Reset("LIVE_RESET_FREE", { "emptyCorner", "emptyInline", "emptyEach", "reserve", "swapCell" }),
  rows = {
    -- where the block stands; every free slot one by one is always under everything
    Opt("corner", "emptyCorner", { label = "OPT_EMPTY_CORNER", off = EachShown,
      text = function(v) return T["OPT_ANCHOR_" .. tostring(v)] or tostring(v) end }),
    Opt("switch", "emptyInline", { label = "OPT_EMPTY_INLINE", off = EachShown }),
    Opt("switch", "emptyEach", { label = "OPT_EMPTY_EACH", tip = "OPT_EMPTY_EACH_TIP" }),
    Opt("switch", "reserve", { label = "OPT_RESERVE", tip = "OPT_RESERVE_TIP" }),
    Opt("switch", "swapCell", { label = "OPT_SWAP_CELL", tip = "OPT_SWAP_CELL_TIP" }),
    { kind = "reset" },
  },
}

---------------------------------------------------------------- «Деньги и валюты»
-- The currency list is the character's own (nil: the game's tracked ones), so its reset is written out.
local moneyReset = {
  label = "LIVE_RESET_MONEY",
  state = function() return { money = ns.Opt("footerMoney"), list = Live.Copy(ns.cdb.currencies) } end,
  restore = function(s)
    if ns.Opt("footerMoney") ~= s.money then ns.SetOpt("footerMoney", s.money) end
    ns.cdb.currencies = Live.Copy(s.list)
    ns.OnSettingChanged("currencies")
  end,
  defaults = function()
    if ns.Opt("footerMoney") ~= ns.DEFAULTS.footerMoney then ns.SetOpt("footerMoney", ns.DEFAULTS.footerMoney) end
    ns.cdb.currencies = nil
    ns.OnSettingChanged("currencies")
  end,
}

local money = {
  id = "money", name = "LIVE_PART_MONEY", list = "bag", reset = moneyReset,
  rows = {
    Opt("switch", "footerMoney", { label = "OPT_FOOTER_MONEY" }),
    { kind = "checks", label = "OPT_CURRENCIES", tip = "OPT_CURRENCIES_TIP",
      items = ns.CurrencyItems, has = ns.CurrencyShown, toggle = ns.SetCurrencyShown,
      text = function()
        local n = #St.CurrencyList()
        return n > 0 and T.F("LIVE_CURR_CHOSEN", n) or T.LIVE_CURR_NONE
      end },
    { kind = "reset" },
  },
}

---------------------------------------------------------------- the parts
Live.PARTS = {
  window,
  layout,
  pins,
  { id = "groups", name = "PAGE_GROUPS", list = "bag" },   -- its pages: Settings\LiveGroups.lua
  cells,
  free,
  special,
  money,
  { id = "profiles", name = "PAGE_PROFILES", list = "other" },      -- its rows: Settings\LiveOther.lua
  { id = "general", name = "LIVE_PART_GENERAL", list = "other" },
}
-- The headings of the list, in order.
Live.LISTS = { { id = "bag", label = "LIVE_HEAD_PARTS" }, { id = "other", label = "LIVE_HEAD_OTHER" } }

local byId = {}
for _, p in ipairs(Live.PARTS) do byId[p.id] = p end
function Live.Part(id) return byId[id] end
function Live.PartName(id) return byId[id] and T[byId[id].name] or id end
