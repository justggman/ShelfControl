-- Pages: what the settings hold - the pages «Bag», «Bank», «Groups» and «Profiles», told row by row to a
-- builder.
-- Nothing here draws: the add-on's settings window (Settings\Window.lua) gives the builder and its
-- services. A page only shows and calls: what a control changes is in Settings\Actions.lua.
--
-- A page is { id, title, build(P), nav, footer }.
-- The builder P of a page:
--   P:Title(text, sub)         what the page is about now («Group "Potions"»), sub: a quieter line under it
--   P:Header(text)             a heading
--   P:Note(text)               a line of explanation
--   P:Row(left, right)         two controls side by side; right left out: that half stays empty
--   P:Items(list)              rows of items, each with a button that takes it out of the list:
--                              list.items() -> { { key, text, icon (false: none), note (a quieter text after
--                              it), back (false: no button) } }, list.empty (the text of an empty list),
--                              list.removeTip (what the button is called), list.onRemove(key);
--                              list.move { text, rows() -> the rows of a list, onMove(key, picked key) }: every
--                              row has a drop-down button too, which sends it elsewhere
-- A control is a table { kind, text, tip, ... }:
--   "toggle"  get() -> on, set(on)
--   "slider"  get(), set(number), min, max, step
--   "choice"  get() -> key, set(key), values { [key] = text }, order { keys }
--   "input"   get() -> text, set(text) when Enter is pressed or the box is left; hint: the grey text of an
--             empty box
--   "color"   get() -> r, g, b, set(r, g, b)
--   "button"  onClick()
--   "checks"  a tick list: items - a list, or a function giving it at every opening - of
--             { key, label, icon } and { isHeader, label }; get(key) -> ticked, set(key, ticked);
--             long: the list scrolls and can be searched
--   "pick"    a list to take one thing from: items as for "checks", pick (the text on its button), set(key)
--   off(), offTip (every kind): the control is idle while off() is true; offTip, a text or a function
--   giving one, says why.
--   wide: alone in its row, the control has the whole width of the row.
-- nav: the column at the left of a page, from which the player picks what the page is about and which he
-- drags into order:
--   nav.items() -> { { key, text, level (0, or 1 under the row of level 0 above it), dim }, ... }
--   nav.get() -> key, nav.set(key), nav.move(key, onto) -> moved (a row dragged onto another one),
--   nav.canMove(key, onto) -> may it go there
--   nav.buttons { { text, onClick }, ... }   the buttons under the column, side by side (two at most)
-- footer: quiet buttons at the bottom of the window while the page is shown, { { text, onClick }, ... }.
-- The window's services, ns.SettingsUI:
--   Refresh()   the values on the page are read again
--   Rebuild()   the page is built again on the next frame (its rows changed: another group, a new name)
--   Confirm{ title, text, yes, onYes }     yes: what the button that does it is called
--   Ask{ title, text, hint, ok, max, check(text) -> why not or nil, onDone(text) }
local _, ns = ...
local G, St, T = ns.Groups, ns.Style, ns.L

local function Refresh() ns.SettingsUI.Refresh() end
local function Rebuild() ns.SettingsUI.Rebuild() end

local function Opt(key, win) return function() return ns.Opt(key, win) end end
local function Set(key, win) return function(v) ns.SetOpt(key, v, win) end end
local function Toggle(text, tip, key, win)
  return { kind = "toggle", text = text, tip = tip, get = Opt(key, win), set = Set(key, win) }
end
local function Slider(text, key, win)
  local lim = ns.LIMITS[key]
  return { kind = "slider", text = text, min = lim[1], max = lim[2], step = lim[3], get = Opt(key, win), set = Set(key, win) }
end

-- What the player gets told when a name is refused.
local function Tell(ok, err)
  if not ok and err then ns.Fail(err) end
end

---------------------------------------------------------------- parts shared by the pages
local function Lock(win)
  return { kind = "toggle", text = T.OPT_LOCK,
           get = function() return ns.IsLocked(win) end, set = function(v) ns.SetLocked(win, v) end }
end

-- The corner the window grows from.
local ANCHORS = { "auto", "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
local function Anchor(win)
  local names = {}
  for _, a in ipairs(ANCHORS) do names[a] = T["OPT_ANCHOR_" .. a:upper()] end
  return { kind = "choice", text = T.OPT_ANCHOR, tip = T.OPT_ANCHOR_TIP, values = names, order = ANCHORS,
           get = Opt("anchor", win), set = Set("anchor", win) }
end

local function PutBack(win)
  return { kind = "button", text = T.OPT_POS_RESET, onClick = function() ns.ResetPosition(win) end }
end

---------------------------------------------------------------- page «Bag»
-- The currencies the game lists for this character (its currency window as it is now), with the ones
-- already shown in the footer first if the list does not have them (a collapsed heading hides its rows).
local function CurrencyItems()
  local items, seen = {}, {}
  local C = C_CurrencyInfo
  if not (C and C.GetCurrencyListSize and C.GetCurrencyListInfo) then return items end
  for i = 1, C.GetCurrencyListSize() or 0 do
    local info = C.GetCurrencyListInfo(i)
    if info and info.isHeader then
      table.insert(items, { isHeader = true, label = info.name or "" })
    elseif info and info.name then
      local link = C.GetCurrencyListLink and C.GetCurrencyListLink(i)
      local id = link and C.GetCurrencyIDFromLink and C.GetCurrencyIDFromLink(link)
      if id and not seen[id] then
        seen[id] = true
        table.insert(items, { key = id, label = info.name, icon = info.iconFileID })
      end
    end
  end
  local n = 0
  for _, id in ipairs(St.CurrencyList()) do
    local info = not seen[id] and C.GetCurrencyInfo and C.GetCurrencyInfo(id)
    if info and info.name then
      n = n + 1
      table.insert(items, n, { key = id, label = info.name, icon = info.iconFileID })
    end
  end
  return items
end

local function CurrencyShown(id)
  for _, v in ipairs(St.CurrencyList()) do
    if v == id then return true end
  end
  return false
end

-- A setting the windows and these pages take when they are built (the language, the theme): the new value
-- shows after the interface is loaded again, so the player is asked at once.
local function SetThenReload(key, title, text)
  return function(v)
    if v == ns.Opt(key) then return end
    ns.SetOpt(key, v)
    ns.SettingsUI.Confirm({ title = title, text = text, yes = T.OPT_RELOAD,
                            onYes = function() (C_UI and C_UI.Reload or ReloadUI)() end })
  end
end

-- The language of the add-on's own texts.
local function Language()
  local values, order = { auto = T.OPT_LANGUAGE_AUTO }, { "auto" }
  for _, code in ipairs(ns.LANGUAGES) do
    values[code] = ns.LANGUAGE_NAMES[code]
    table.insert(order, code)
  end
  return { kind = "choice", text = T.OPT_LANGUAGE, values = values, order = order, get = Opt("language"),
           set = SetThenReload("language", T.OPT_LANGUAGE, T.OPT_LANGUAGE_RELOAD) }
end

-- The look of the windows: one of the themes of Themes\. A saved theme whose file is gone is not in the
-- list: the default one is in use instead.
local function Theme()
  return { kind = "choice", text = T.OPT_THEME, values = ns.THEME_NAMES, order = ns.THEMES,
           get = function()
             local v = ns.Opt("theme")
             return ns.THEME_NAMES[v] and v or ns.DEFAULTS.theme
           end,
           set = SetThenReload("theme", T.OPT_THEME, T.OPT_THEME_RELOAD) }
end

-- The key held for what the windows do and show on top of the usual.
local MOD_NAMES = { ALT = "Alt", CTRL = "Ctrl" }
local function ModKey()
  return { kind = "choice", text = T.OPT_MOD, tip = T.OPT_MOD_TIP, values = MOD_NAMES, order = ns.MOD_KEYS,
           get = Opt("modKey"), set = function(v) ns.SetOpt("modKey", v); Rebuild() end }
end

-- «Sell all to vendor»: the switch and when the button is seen. Both are idle while the group the button
-- sells is hidden: there is nothing for it to sell.
local function SellRow(P)
  local vendor = G.GroupName(G.VENDOR)
  local function NoGroup() return not G.IsOn(G.VENDOR) end
  local noGroupTip = T.F("OPT_SELL_NO_GROUP", vendor)
  P:Row(
    { kind = "toggle", text = T.OPT_SELL, tip = T.F("OPT_SELL_TIP", vendor),
      get = Opt("sellButton"), set = function(v) ns.SetOpt("sellButton", v); Refresh() end,
      off = NoGroup, offTip = noGroupTip },
    { kind = "choice", text = T.OPT_SELL_SHOW,
      values = { vendor = T.OPT_SELL_VENDOR, always = T.OPT_SELL_ALWAYS }, order = { "vendor", "always" },
      get = Opt("sellShow"), set = Set("sellShow"),
      off = function() return NoGroup() or not ns.Opt("sellButton") end,
      offTip = function() return NoGroup() and noGroupTip or T.OPT_SELL_OFF end })
end

-- What the bag does with items, selling, how the window looks, its bottom bar and its place. The bank has
-- all of it too, until the player gives it settings of its own on its page.
local function BuildBag(P)
  local key = MOD_NAMES[ns.Opt("modKey")] or MOD_NAMES.ALT
  P:Header(T.OPT_ITEMS)
  P:Row(Toggle(T.OPT_MERGE, T.OPT_MERGE_TIP, "merge"), Toggle(T.OPT_EMPTY_EACH, nil, "emptyEach"))
  P:Row(Toggle(T.OPT_NEW, nil, "newItems"), Toggle(T.OPT_RESERVE, T.OPT_RESERVE_TIP, "reserve"))
  P:Row(Toggle(T.OPT_NORMS, T.F("OPT_NORMS_TIP", key), "norms"), Toggle(T.OPT_PINS, T.OPT_PINS_TIP, "pins"))
  P:Row(ModKey())

  P:Header(T.OPT_SELLING)
  SellRow(P)

  P:Header(T.OPT_LOOK)
  P:Row(Slider(T.OPT_COLS, "cols"), Slider(T.OPT_CELL, "cell"))
  P:Row(Slider(T.OPT_SCALE, "scale"), Slider(T.OPT_BG_OPACITY, "bgOpacity"))
  P:Row(Slider(T.OPT_GROUP_GAP, "groupGap"), Slider(T.OPT_COUNT_SIZE, "countSize"))
  P:Row(Toggle(T.OPT_COMPACT, T.OPT_COMPACT_TIP, "compact"))
  P:Row(Theme(), Language())

  -- bags that take only some things: the tint, and a colour for every type of them
  P:Header(T.OPT_SPECIAL)
  P:Row({ kind = "toggle", text = T.OPT_TINT, get = Opt("bagTint"),
          set = function(v) ns.SetOpt("bagTint", v); Refresh() end })
  local function NoTint() return not ns.Opt("bagTint") end
  local colors = {}
  for _, btype in ipairs(St.BAG_TYPES) do
    table.insert(colors, { kind = "color", text = T["BAGTYPE_" .. btype:upper()], off = NoTint, offTip = T.OPT_TINT_OFF,
                           get = function() return St.BagColor(btype) end,
                           set = function(r, g, b) ns.SetBagColor(btype, r, g, b) end })
  end
  for i = 1, #colors, 2 do P:Row(colors[i], colors[i + 1]) end

  P:Header(T.OPT_FOOTER)
  P:Row(Toggle(T.OPT_FOOTER_MONEY, nil, "footerMoney"),
        { kind = "checks", text = T.OPT_CURRENCIES, tip = T.OPT_CURRENCIES_TIP, items = CurrencyItems, long = true,
          get = CurrencyShown, set = ns.SetCurrencyShown })

  P:Header(T.OPT_POSITION)
  P:Row(Lock("bag"), Anchor("bag"))
  P:Row(PutBack("bag"))
end

local function ResetAll()
  ns.SettingsUI.Confirm({ title = T.OPT_RESET, text = T.OPT_RESET_ASK, yes = T.OPT_RESET_YES,
                          onYes = function() ns.ResetSettings(); Rebuild() end })
end

---------------------------------------------------------------- page «Bank»
-- The bank is in step with the bag until the switch at the top is turned off. The rows of what it may
-- have of its own are always here: idle and showing the bag's values while in step. Its place on the
-- screen is always its own.
local function BuildBank(P)
  local function Synced() return ns.Opt("bankSame") end
  local function Own(half)
    half.off, half.offTip = Synced, T.OPT_BANK_SYNCED
    return half
  end
  P:Row({ kind = "toggle", text = T.OPT_BANK_SAME, get = Opt("bankSame"),
          set = function(v) ns.SetOpt("bankSame", v); Refresh() end })
  P:Header(T.OPT_LOOK)
  P:Row(Own(Slider(T.OPT_COLS, "cols", "bank")), Own(Slider(T.OPT_SCALE, "scale", "bank")))
  P:Row(Own(Toggle(T.OPT_PINS, T.OPT_PINS_TIP, "pins", "bank")))
  P:Header(T.OPT_POSITION)
  P:Row(Own(Lock("bank")), Own(Anchor("bank")))
  P:Row(PutBack("bank"))
end

---------------------------------------------------------------- page «Groups»
-- The column at the left lists the sections with their groups, in the order the bag shows them. The
-- player picks one there - a section or a group - and the page is about it. A row dragged onto another
-- one of its kind takes its place: sections among sections, groups within their section; a group dropped
-- on the row of another section goes into it.
local picked     -- "s:<section>" or "g:<group>"

local function PickedKind()
  local kind, id = (picked or ""):match("^(%a):(.+)$")
  if kind == "g" and G.IsGroup(id) then return "group", id end
  if kind == "s" and G.IsSection(id) then return "section", id end
  id = ns.SectionOrder()[1]
  picked = "s:" .. id
  return "section", id
end

local function NavItems()
  local items = {}
  for _, sec in ipairs(ns.SectionOrder()) do
    table.insert(items, { key = "s:" .. sec, text = G.SectionName(sec), level = 0, dim = not ns.SectionOn(sec) })
    for _, id in ipairs(ns.SectionGroups(sec)) do
      table.insert(items, { key = "g:" .. id, text = G.GroupName(id), level = 1, dim = not G.IsOn(id) })
    end
  end
  return items
end

-- A row dragged onto another one: a section takes the place of a section, a group the place of a group of
-- its section, and a group dropped on the row of another section goes into that section.
local function NavCanMove(key, onto)
  local kind, id = key:match("^(%a):(.+)$")
  local kind2, to = onto:match("^(%a):(.+)$")
  if not kind or not kind2 then return false end
  if kind == "g" and kind2 == "s" then return G.SectionOf(id) ~= to, "into", id, to end
  if kind ~= kind2 or id == to then return false end
  if kind == "g" and G.SectionOf(id) ~= G.SectionOf(to) then return false end
  return true, kind == "s" and "section" or "group", id, to
end

local function NavMove(key, onto)
  local ok, kind, id, to = NavCanMove(key, onto)
  if not ok then return false end
  if kind == "into" then return ns.SetGroupSection(id, to) end
  return ns.MoveInOrder(kind, id, to)
end

-- A new group is made in the section the page is about (or the section of its group) and becomes the
-- picked one.
local function AddGroup()
  local kind, id = PickedKind()
  local sec = kind == "group" and G.SectionOf(id) or id
  ns.SettingsUI.Ask({
    title = T.OPT_GROUP_ADD, text = T.F("OPT_GROUP_ADD_NAME", G.SectionName(sec)), hint = T.OPT_GROUP_ADD_HINT,
    ok = T.OPT_GROUP_ADD_OK, max = ns.NAME_MAX,
    check = function(text) local _, err = ns.CheckGroupName(text); return err end,
    onDone = function(text)
      local c = ns.AddGroup(text, sec)
      if c then picked = "g:" .. c.id end
      Rebuild()
    end,
  })
end

local function DeleteGroup(id)
  ns.SettingsUI.Confirm({
    title = T.OPT_GROUP_DELETE, text = T.F("OPT_GROUP_DELETE_ASK", G.GroupName(id)), yes = T.OPT_GROUP_DELETE,
    onYes = function()
      picked = "s:" .. G.SectionOf(id)
      ns.DeleteGroup(id)
      Rebuild()
    end,
  })
end

-- A new section is empty and becomes the picked one: its page says how groups get into it.
local function AddSection()
  ns.SettingsUI.Ask({
    title = T.OPT_SECTION_ADD, text = T.OPT_SECTION_ADD_NAME, hint = T.OPT_SECTION_ADD_HINT,
    ok = T.OPT_GROUP_ADD_OK, max = ns.NAME_MAX,
    check = function(text) local _, err = ns.CheckSectionName(text); return err end,
    onDone = function(text)
      local c = ns.AddSection(text)
      if c then picked = "s:" .. c.id end
      Rebuild()
    end,
  })
end

local function DeleteSection(id)
  ns.SettingsUI.Confirm({
    title = T.OPT_SECTION_DELETE, text = T.F("OPT_SECTION_DELETE_ASK", G.SectionName(id)), yes = T.OPT_SECTION_DELETE,
    onYes = function()
      picked = nil
      ns.DeleteSection(id)
      Rebuild()
    end,
  })
end

-- The box with the name of a section or a group: it shows the name as it is now, and a new one is typed
-- over it. (An empty box gives a built-in section or group its usual name back.)
local function NameBox(tip, get, set)
  return { kind = "input", text = T.OPT_NAME, tip = tip, get = get,
           set = function(text)
             if text == get() then return end
             Tell(set(text))
             Rebuild()
           end }
end

local function Names(ids, nameOf)
  local names = {}
  for _, id in ipairs(ids) do names[id] = nameOf(id) end
  return names
end

-- The page about a section: its name, whether it is shown and collapsed, how its groups stand. A section
-- of the player's own can be deleted.
local function SectionPage(P, sec)
  local misc = G.GroupName(G.MISC)
  local holdsMisc = sec == G.SectionOf(G.MISC)
  local own = G.IsCustomSection(sec)
  P:Title(T.F("OPT_SECTION_TITLE", G.SectionName(sec)))
  P:Row(NameBox(not own and T.OPT_NAME_TIP or nil, function() return G.SectionName(sec) end,
                function(text) return ns.SetSectionName(sec, text) end),
        own and { kind = "button", text = T.OPT_SECTION_DELETE, onClick = function() DeleteSection(sec) end } or nil)
  if #ns.SectionGroups(sec) == 0 then return P:Note(T.OPT_SECTION_EMPTY) end
  P:Row(
    { kind = "toggle", text = T.OPT_SHOW, tip = T.F("OPT_SHOW_SECTION_TIP", misc),
      get = function() return ns.SectionOn(sec) end, set = function(v) ns.SetSectionOn(sec, v); Rebuild() end,
      off = function() return holdsMisc end, offTip = T.F("OPT_MISC_ALWAYS", misc) },
    { kind = "toggle", text = T.OPT_COLLAPSED,
      get = function() return ns.Collapsed("bag")[sec] == true end,
      set = function(v) ns.SetCollapsed("bag", sec, v) end })
  P:Row({ kind = "toggle", text = T.OPT_OWN_ROWS,
          get = function() return ns.SectionRows(sec) end, set = function(v) ns.SetSectionRows(sec, v) end })
end

local function ItemIcon(id)
  if C_Item and C_Item.GetItemInfoInstant then return (select(5, C_Item.GetItemInfoInstant(id))) end
  return GetItemIcon and GetItemIcon(id) or nil
end

-- What sends an item to this group, as rows the player can move to another group: the conditions and
-- the item types whose group this is now. The types of one class that are mostly here are one row («Weapon,
-- except: Fishing Pole»). The key of a row says what it is: "c:<condition>", "t:<type>" or "k:<class>".
-- A row that came from another group has «note» (where it usually is) and can be sent back.
local function TypesHere(cls, group)
  local here, away = {}, {}
  for _, sub in ipairs(cls.subs) do
    local key = G.TypeKey(cls.id, sub.id)
    table.insert(G.TypeGroup(key) == group and here or away, key)
  end
  return here, away
end

local function ClassName(cls) return cls[ns.language] or cls.enUS end
local function SubName(key) return (select(2, ns.TypeNames(key))) end

-- Where the types usually are, when it is not this group: the name of that group (several: no name).
local function Usual(keys, group)
  local home, moved
  for _, key in ipairs(keys) do
    local def = G.DefaultTypeGroup(key)
    if def ~= group then
      if moved and home ~= def then home = nil elseif not moved then home = def end
      moved = true
    end
  end
  return moved, home
end

local function RuleRows(group)
  local rows = {}
  local function Add(key, text, moved, home)
    table.insert(rows, { key = key, text = text, icon = false, back = moved or false,
                         note = home and T.F("RULE_USUALLY", G.GroupName(home)) or nil })
  end
  for _, cond in ipairs(G.CONDITIONS) do
    if G.ConditionGroup(cond) == group then
      local home = G.CONDITION_GROUP[cond]
      Add("c:" .. cond, T["cond." .. cond], home ~= group, home ~= group and home or nil)
    end
  end
  for _, cls in ipairs(ns.ITEM_TYPES) do
    local here, away = TypesHere(cls, group)
    if #here > 1 and #away < #here then
      local text = ClassName(cls)
      if #away > 0 then
        local names = {}
        for i, key in ipairs(away) do names[i] = SubName(key) end
        text = T.F("RULE_CLASS_BUT", text, table.concat(names, ", "))
      end
      Add("k:" .. cls.id, text, Usual(here, group))
    else
      for _, key in ipairs(here) do Add("t:" .. key, ns.TypeName(key), Usual({ key }, group)) end
    end
  end
  return rows
end

-- The single items the player moved here by dropping them on the label of the group.
local function MovedItems(group)
  local items = {}
  for id, g in pairs(ns.db.rules) do
    if g == group then table.insert(items, { key = id, text = ns.ItemName(id), icon = ItemIcon(id) }) end
  end
  table.sort(items, function(a, b) return a.text < b.text end)
  return items
end

-- A row of either list goes from «from» to another group (to nil: where it usually is).
local function MoveRule(key, from, to)
  local kind, id = tostring(key):match("^(%a):(.+)$")
  if kind == "c" then
    ns.SetConditionGroup(id, to or G.CONDITION_GROUP[id])
  elseif kind == "t" then
    ns.SetTypeGroup(id, to)
  elseif kind == "k" then
    for _, cls in ipairs(ns.ITEM_TYPES) do
      if tostring(cls.id) == id then ns.SetTypeGroup((TypesHere(cls, from)), to) end
    end
  else
    ns.SetItemGroup(key, to)
  end
end

-- What could be brought here: the conditions and the item types of other groups, each with the group it
-- is in now.
local function OtherRules(group)
  local items = {}
  for _, cond in ipairs(G.CONDITIONS) do
    local now = G.ConditionGroup(cond)
    if now ~= group then
      table.insert(items, { key = "c:" .. cond, label = T.F("RULE_NOW", T["cond." .. cond], G.GroupName(now)) })
    end
  end
  for _, cls in ipairs(ns.ITEM_TYPES) do
    local _, away = TypesHere(cls, group)
    if #away > 0 then table.insert(items, { isHeader = true, label = ClassName(cls) }) end
    for _, key in ipairs(away) do
      table.insert(items, { key = "t:" .. key, label = T.F("RULE_NOW", SubName(key), G.GroupName(G.TypeGroup(key))) })
    end
  end
  return items
end

-- The page about a group: its name and section, whether it is shown, and everything that sends an item
-- here - the words of a name, the conditions and item types (each can be sent to another group, and
-- another group's can be brought here), the single items the player dropped on its label in the bag.
local function GroupPage(P, id)
  local own = G.IsCustom(id)
  local sections = ns.SectionOrder()
  local misc = G.GroupName(G.MISC)
  local function Words() return table.concat(G.WordsOf(id), ", ") end
  P:Title(T.F("OPT_GROUP_TITLE", G.GroupName(id)), T.F("OPT_GROUP_IN", G.SectionName(G.SectionOf(id))))
  P:Row(NameBox(not own and T.OPT_NAME_TIP or nil, function() return G.GroupName(id) end,
                function(text) return ns.SetGroupName(id, text) end),
        { kind = "choice", text = T.OPT_SECTION, values = Names(sections, G.SectionName), order = sections,
          get = function() return G.SectionOf(id) end,
          set = function(v)
            if v ~= G.SectionOf(id) and ns.SetGroupSection(id, v) then Rebuild() end
          end })
  P:Row(
    { kind = "toggle", text = T.OPT_SHOW, tip = T.F("OPT_SHOW_GROUP_TIP", misc),
      get = function() return G.IsOn(id) end, set = function(v) ns.SetGroupOn(id, v); Rebuild() end,
      off = function() return id == G.MISC end, offTip = T.F("OPT_MISC_ALWAYS", misc) },
    { kind = "toggle", text = T.OPT_FOLDED,
      get = function() return ns.Folded("bag")[id] == true end,
      set = function(v) ns.SetFolded("bag", id, v) end })
  if own then
    P:Row({ kind = "button", text = T.OPT_GROUP_DELETE, onClick = function() DeleteGroup(id) end })
  end

  local move = { text = T.OPT_RULE_MOVE, rows = function() return ns.GroupRows(id) end,
                 onMove = function(key, to) MoveRule(key, id, to); Rebuild() end }
  local function Back(key) MoveRule(key, id, nil); Rebuild() end

  P:Header(T.OPT_RULES)
  P:Note(id == G.MISC and T.OPT_RULES_MISC or T.OPT_RULES_ORDER)
  P:Row({ kind = "input", text = T.OPT_WORDS, hint = T.OPT_WORDS_HINT, wide = true, get = Words,
          set = function(text)
            if table.concat(G.ParseWords(text), ", ") ~= Words() then ns.SetGroupWords(id, text) end
          end })
  P:Items({ items = function() return RuleRows(id) end, empty = T.OPT_RULES_EMPTY, move = move,
            removeTip = T.OPT_MOVED_BACK, onRemove = Back })
  P:Row({ kind = "pick", text = T.OPT_RULE_ADD, pick = T.OPT_RULE_ADD_PICK, wide = true,
          items = function() return OtherRules(id) end,
          set = function(key) MoveRule(key, nil, id); Rebuild() end })

  P:Header(T.OPT_RULE_ITEMS)
  P:Items({ items = function() return MovedItems(id) end, empty = T.OPT_MOVED_EMPTY, move = move,
            removeTip = T.OPT_MOVED_BACK, onRemove = Back })
end

local function BuildGroups(P)
  local kind, id = PickedKind()
  if kind == "group" then GroupPage(P, id) else SectionPage(P, id) end
end

local GROUPS_NAV = {
  items = NavItems,
  get = function() PickedKind(); return picked end,
  set = function(key) picked = key; Rebuild() end,
  canMove = function(key, onto) return (NavCanMove(key, onto)) end,
  move = function(key, onto)
    local moved = NavMove(key, onto)
    if moved then Rebuild() end
    return moved
  end,
}

local function ResetOrder()
  ns.SettingsUI.Confirm({ title = T.OPT_ORDER_RESET, text = T.OPT_ORDER_ASK, yes = T.OPT_RESET_YES,
                          onYes = function() ns.ResetOrder(); Rebuild() end })
end

local function ForgetMoves()
  local s = ns.db.settings
  if not (next(ns.db.rules) or s.groupTypes or s.conditionGroups) then return end
  ns.SettingsUI.Confirm({ title = T.OPT_RULES_RESET, text = T.OPT_RULES_CONFIRM, yes = T.OPT_RULES_RESET,
                          onYes = function() ns.ResetRules(); Rebuild() end })
end

---------------------------------------------------------------- page «Profiles»
-- Which profile this character uses, and the profile itself: its name, a copy of it under a new name, a
-- new one with nothing changed, its end. The standard one keeps its name and cannot be deleted.
local function NewProfile(clean)
  ns.SettingsUI.Ask({
    title = clean and T.OPT_PROFILE_NEW or T.OPT_PROFILE_COPY,
    text = clean and T.OPT_PROFILE_NEW_NAME or T.F("OPT_PROFILE_COPY_NAME", ns.ProfileName(ns.profile)),
    hint = T.OPT_PROFILE_HINT, ok = T.OPT_GROUP_ADD_OK, max = ns.NAME_MAX,
    check = function(text) local _, err = ns.CheckProfileName(text); return err end,
    onDone = function(text)
      ns.AddProfile(text, clean)
      Rebuild()
    end,
  })
end

local function BuildProfiles(P)
  local function Standard() return ns.profile == ns.STANDARD end
  local list = ns.ProfileList()
  P:Title(T.F("OPT_PROFILE_TITLE", ns.ProfileName(ns.profile)))
  P:Row({ kind = "choice", text = T.OPT_PROFILE_USED, values = Names(list, ns.ProfileName), order = list,
          get = function() return ns.profile end,
          set = function(v)
            if v ~= ns.profile then ns.SwitchProfile(v); Rebuild() end
          end },
        { kind = "input", text = T.OPT_NAME, off = Standard, offTip = T.OPT_PROFILE_STANDARD_TIP,
          get = function() return ns.ProfileName(ns.profile) end,
          set = function(text)
            if text == ns.ProfileName(ns.profile) then return end
            Tell(ns.RenameProfile(ns.profile, text))
            Rebuild()
          end })
  P:Row({ kind = "button", text = T.OPT_PROFILE_COPY, onClick = function() NewProfile(false) end },
        { kind = "button", text = T.OPT_PROFILE_NEW, onClick = function() NewProfile(true) end })
  P:Row({ kind = "button", text = T.OPT_PROFILE_DELETE, off = Standard, offTip = T.OPT_PROFILE_STANDARD_TIP,
          onClick = function()
            local id = ns.profile
            ns.SettingsUI.Confirm({
              title = T.OPT_PROFILE_DELETE, text = T.F("OPT_PROFILE_DELETE_ASK", ns.ProfileName(id)),
              yes = T.OPT_PROFILE_DELETE,
              onYes = function() ns.DeleteProfile(id); Rebuild() end })
          end })
  P:Note(T.OPT_PROFILE_NOTE)
end

---------------------------------------------------------------- the pages
-- Asked for once the saved settings are loaded: the titles are in the language the player chose.
function ns.SettingsPages()
  GROUPS_NAV.buttons = { { text = T.OPT_GROUP_ADD, onClick = AddGroup }, { text = T.OPT_SECTION_ADD, onClick = AddSection } }
  return {
    { id = "bag", title = T.PAGE_BAG, build = BuildBag, footer = { { text = T.OPT_RESET, onClick = ResetAll } } },
    { id = "bank", title = T.PAGE_BANK, build = BuildBank },
    { id = "groups", title = T.PAGE_GROUPS, build = BuildGroups, nav = GROUPS_NAV,
      footer = { { text = T.OPT_ORDER_RESET, onClick = ResetOrder }, { text = T.OPT_RULES_RESET, onClick = ForgetMoves } } },
    { id = "profiles", title = T.PAGE_PROFILES, build = BuildProfiles },
  }
end
