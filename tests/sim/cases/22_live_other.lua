-- The settings mode's «Профили» and «Общее» (Settings\LiveOther.lua) and the question they ask.
local K = SC_KIT
local ns = K.NS()
local T = ns.L
local Live = ns.Live

local function Enter(part)
  K.Reset()
  local gear = ns.bag.settingsButton
  gear:GetScript("OnClick")(gear, "LeftButton")
  K.Run(0.1)
  if part then Live.Pick(part) end
  return Live.panel
end

local function Row(label)
  for _, row in ipairs(Live.panel.page.rows) do
    if row.d.label == label then return row end
  end
  error("no row " .. label, 2)
end

local function Click(f, mouse) f:GetScript("OnClick")(f, mouse or "LeftButton") end
local function Press(label) Click(Row(label).button) end
local function Shown(f) return f ~= nil and f:IsShown() end

test("«Профили» and «Общее» are set in the panel, not in the old window", function()
  local p = Enter("profiles")
  assertNil(K.HasText(p, T.LIVE_OLD_NOTE))
  assertTrue(K.HasText(p, T.F("OPT_PROFILE_TITLE", ns.ProfileName(ns.STANDARD))))
  Live.Pick("general")
  assertNil(K.HasText(p, T.LIVE_OLD_NOTE))
  assertTrue(K.HasText(p, T.OPT_MOD))
  assertTrue(K.HasText(p, T.LIVE_RESET_ALL))
end)

test("the standard profile cannot be renamed or deleted, and says why", function()
  Enter("profiles")
  local name, del = Row("OPT_NAME"), Row("OPT_PROFILE_DELETE")
  assertEquals(T.OPT_PROFILE_STANDARD_TIP, name.d.off())
  assertTrue(name:GetAlpha() < 1)
  assertTrue(del.button.off)
  local lines = K.TooltipLines(function() del:GetScript("OnEnter")(del) end)
  assertEquals(T.OPT_PROFILE_DELETE, lines[1])
  assertEquals(T.OPT_PROFILE_STANDARD_TIP, lines[2])
end)

test("a new profile: the name is asked for, a bad one is refused, a good one makes the profile", function()
  local p = Enter("profiles")
  ns.SetOpt("cols", 12)
  Live.Refresh()
  Press("OPT_PROFILE_NEW")
  local a = Live.ask
  assertTrue(a:IsShown())
  assertTrue(K.HasText(a, T.OPT_PROFILE_NEW_NAME))
  assertTrue(K.HasText(a, T.LIVE_PROFILE_CREATE))
  Click(a.yes)
  assertTrue(a:IsShown())
  assertEquals(T.OPT_NAME_EMPTY, a.why:GetText())
  K.Type(a.input, "Raid")
  Click(a.yes)
  assertFalse(a:IsShown())
  assertEquals("Raid", ns.ProfileName(ns.profile))
  assertTrue(ns.profile ~= ns.STANDARD)
  assertEquals(ns.DEFAULTS.cols, ns.Opt("cols"))            -- made anew: nothing of the old profile
  assertTrue(K.HasText(p, T.F("OPT_PROFILE_TITLE", "Raid")))
  assertFalse(Live.Changed())                               -- «Отменить изменения» counts from the new profile
  assertNil(Row("OPT_NAME").d.off())
  -- the same name again is taken
  Press("OPT_PROFILE_NEW")
  K.Type(a.input, "Raid")
  Click(a.yes)
  assertTrue(a:IsShown())
  assertEquals(T.OPT_NAME_TAKEN, a.why:GetText())
  Click(a.no)
  assertFalse(a:IsShown())
  assertEquals(2, #ns.ProfileList())
end)

test("a copy of a profile takes its settings", function()
  Enter("profiles")
  ns.SetOpt("cols", 12)
  Press("OPT_PROFILE_COPY")
  local a = Live.ask
  assertTrue(K.HasText(a, T.F("OPT_PROFILE_COPY_NAME", ns.ProfileName(ns.STANDARD))))
  K.Type(a.input, "Copy")
  a.input:GetScript("OnEnterPressed")(a.input)
  assertFalse(a:IsShown())
  assertEquals("Copy", ns.ProfileName(ns.profile))
  assertEquals(12, ns.Opt("cols"))
end)

test("a profile is renamed in its row; a name that is taken is refused and said", function()
  local p = Enter("profiles")
  ns.AddProfile("One", true)
  ns.AddProfile("Two", true)
  Live.Refresh()
  local box = Row("OPT_NAME").input
  assertEquals("Two", box:GetText())
  K.Type(box, "Three")
  box:GetScript("OnEnterPressed")(box)
  assertEquals("Three", ns.ProfileName(ns.profile))
  assertTrue(K.HasText(p, T.F("OPT_PROFILE_TITLE", "Three")))
  K.Type(box, "One")
  box:GetScript("OnEnterPressed")(box)
  assertEquals("Three", ns.ProfileName(ns.profile))
  assertEquals("Three", box:GetText())
  assertTrue(K.HasText(p, T.OPT_NAME_TAKEN))
end)

test("the character goes over to another profile from the list", function()
  Enter("profiles")
  ns.AddProfile("One", true)
  Live.Refresh()
  local row = Row("OPT_PROFILE_USED")
  Click(row.drop)
  assertEquals(2, #K.MenuRows())
  ns.SettingsKit.CloseMenu()
  row:Set(ns.STANDARD)
  assertEquals(ns.STANDARD, ns.profile)
  assertFalse(Live.Changed())
  assertTrue(Row("OPT_PROFILE_DELETE").button.off)
end)

test("deleting a profile is asked about; the character goes back to the standard one", function()
  Enter("profiles")
  ns.AddProfile("One", true)
  Live.Refresh()
  Press("OPT_PROFILE_DELETE")
  local a = Live.ask
  assertTrue(a:IsShown())
  assertFalse(a.input:IsShown())
  assertTrue(K.HasText(a, T.LIVE_PROFILE_DELETE_TITLE))
  assertTrue(K.HasText(a, T.F("OPT_PROFILE_DELETE_ASK", "One")))
  Click(a.no)
  assertEquals(2, #ns.ProfileList())
  Press("OPT_PROFILE_DELETE")
  Click(a.yes)
  assertFalse(a:IsShown())
  assertEquals(1, #ns.ProfileList())
  assertEquals(ns.STANDARD, ns.profile)
end)

test("Escape closes the question first; leaving the part or the mode closes it too", function()
  local p = Enter("profiles")
  Press("OPT_PROFILE_NEW")
  Live.Escape()
  assertFalse(Live.ask:IsShown())
  assertTrue(Live.on)
  Press("OPT_PROFILE_NEW")
  Live.Pick("general")
  assertFalse(Live.ask:IsShown())
  Press("LIVE_RESET_ALL")
  assertTrue(Live.ask:IsShown())
  Live.Leave()
  assertFalse(Live.ask:IsShown())
  assertFalse(p:IsShown())
end)

test("«Общее»: the modifier key is set at once and goes back by the right click", function()
  Enter("general")
  local row = Row("OPT_MOD")
  row:Set("CTRL")
  assertEquals("CTRL", ns.Opt("modKey"))
  assertEquals("Ctrl", row.drop.text:GetText())
  local lines = K.TooltipLines(function() row:GetScript("OnEnter")(row) end)
  assertEquals(T.OPT_MOD, lines[1])
  assertEquals(T.LIVE_MOD_TIP, lines[2])
  Click(row, "RightButton")
  assertNotNil(K.MenuRow("default"))
  ns.SettingsKit.CloseMenu()
end)

test("«Общее»: a new language or theme is saved only with the reload", function()
  Enter("general")
  -- the reload is asked for first thing in the click, while the question is still open and nothing is
  -- saved yet: WoW Forever refused it asked later (Settings\LiveOther.lua, q.reload)
  local reload, reloads, askOpen, langThen = ReloadUI, 0, nil, nil
  ReloadUI = function()
    reloads = reloads + 1
    askOpen, langThen = Live.ask:IsShown(), ns.Opt("language")
  end
  local row = Row("OPT_LANGUAGE")
  Click(row.drop)
  assertEquals(1 + #ns.LANGUAGES, #K.MenuRows())
  ns.SettingsKit.CloseMenu()
  row:Set("enUS")
  local a = Live.ask
  assertTrue(a:IsShown())
  assertTrue(K.HasText(a, T.LIVE_RELOAD_TITLE))
  assertTrue(K.HasText(a, T.LIVE_RELOAD_TEXT))
  assertEquals("auto", ns.Opt("language"))
  Click(a.no)
  assertEquals("auto", ns.Opt("language"))
  assertEquals(0, reloads)
  row:Set("enUS")
  Click(a.yes)
  assertEquals("enUS", ns.Opt("language"))
  assertEquals(1, reloads)
  assertTrue(askOpen)
  assertEquals("auto", langThen)
  ns.SetOpt("language", nil)
  local other = K.OtherTheme()
  Row("OPT_THEME"):Set(other)
  assertTrue(a:IsShown())
  assertTrue(ns.Opt("theme") ~= other)
  Click(a.no)
  ReloadUI = reload
  -- neither has a standard value to go back to by the right click
  Click(row, "RightButton")
  assertNil(ns.SettingsKit.MenuOwner())
end)

test("«Общее»: the reset of everything is asked about", function()
  Enter("general")
  ns.SetOpt("cols", 12)
  ns.SetOpt("bankSame", false)
  Live.Refresh()
  Press("LIVE_RESET_ALL")
  local a = Live.ask
  assertTrue(K.HasText(a, T.LIVE_RESET_ALL_TITLE))
  assertTrue(K.HasText(a, T.LIVE_RESET_ALL_ASK))
  assertEquals(T.LIVE_RESET_ALL_NO, a.no.text:GetText())
  Click(a.no)
  assertEquals(12, ns.Opt("cols"))
  Press("LIVE_RESET_ALL")
  Click(a.yes)
  assertEquals(ns.DEFAULTS.cols, ns.Opt("cols"))
  assertTrue(ns.Opt("bankSame"))
  assertTrue(Live.on)
  assertFalse(Live.Changed())      -- all is as it was when the mode was entered: nothing to take back
end)

test("the game's Options lead to the settings on the bag", function()
  K.Reset()
  local page = ShelfControlOptions
  local note
  for _, r in ipairs({ page:GetRegions() }) do
    if r.GetText and r:GetText() == T.LIVE_OPTIONS_NOTE then note = r end
  end
  assertNotNil(note)
  local open
  for _, f in ipairs({ page:GetChildren() }) do
    if f.GetText and f:GetText() == T.LIVE_OPTIONS_OPEN then open = f end
  end
  assertNotNil(open)
  K.CloseBag()
  Click(open)
  assertTrue(Live.on)
  assertTrue(ShelfControlBag:IsShown())
end)
