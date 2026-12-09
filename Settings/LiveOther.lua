-- LiveOther: the parts of the settings mode that are about no place on the bag - «Профили» and «Общее» -
-- and the question they ask before what cannot be taken back with one click (a new profile's name,
-- deleting a profile, reloading the interface, resetting everything).
local _, ns = ...
local St, T, Kit = ns.Style, ns.L, ns.SettingsKit
local Live = ns.Live
local Rows, LOOK, W = Live.Rows, Live.LOOK, Live.ROW_W

local RED = { 0.95, 0.35, 0.3 }

---------------------------------------------------------------- the question
-- One question at a time, above the panel and the bag: a title, a line of text, a name to type when
-- q.input is given, the action and the way out.
--   q = { title, text, yes, no, onYes(name), input = { hint, max, check(text) -> name | nil, why }, reload }
-- A question with a name to type has no text: its title says what the name is of.
-- q.reload: the action reloads the interface. WoW Forever lets an add-on reload only when it asks first
-- thing in the click: asked after the question had closed, the reload was refused ("Interface action
-- failed because of an AddOn", 2026-12-09, 0.13.0). The client reloads once the click's code has
-- finished, so onYes still runs and what it saves is kept.
local ASK_W = Kit.ASK_W

local function BuildAsk()
  local a = CreateFrame("Frame", ns.PREFIX .. "LiveAsk", UIParent)
  a:SetFrameStrata("DIALOG")
  a:SetFrameLevel(200)
  a:SetWidth(ASK_W)
  a:SetPoint("TOP", UIParent, "TOP", 0, -140)
  a:EnableMouse(true)
  Kit.Fill(a, St.UI.menu)
  Kit.Edge(a, St.UI.accent)
  a.title = St.Text(a, Kit.ASK_TITLE, St.GOLD)
  a.title:SetPoint("TOP", 0, -14)
  a.text = St.Text(a, St.FONT, St.UI.text)
  a.text:SetJustifyH("LEFT")
  a.text:SetWidth(ASK_W - 36)
  a.text:SetPoint("TOPLEFT", 18, -40)
  a.input = Kit.Input(a)
  a.input:SetPoint("TOPLEFT", 18, -40)
  a.input:SetPoint("RIGHT", a, "RIGHT", -18, 0)
  a.why = St.Text(a, St.FONT_SMALL, RED)
  a.why:SetJustifyH("LEFT")
  a.why:SetPoint("TOPLEFT", a.input, "BOTTOMLEFT", 0, -4)
  a.no = Kit.AskButton(a)
  a.no:SetPoint("BOTTOMRIGHT", -18, 14)
  a.yes = Kit.AskButton(a)
  a.yes:SetPoint("RIGHT", a.no, "LEFT", -8, 0)
  Kit.Edge(a.yes, St.UI.accent)

  function a:Answer()
    local q, name = self.q, nil
    if q.reload then ReloadUI() end
    if q.input then
      local why
      name, why = q.input.check(self.input:GetText() or "")
      if not name then
        self.refused = self.input:GetText() or ""
        self.why:SetText(why or "")
        return
      end
    end
    self:Hide()
    q.onYes(name)
  end
  a.yes:SetScript("OnClick", function() a:Answer() end)
  a.no:SetScript("OnClick", function() a:Hide() end)
  a.input:SetScript("OnEnterPressed", function() a:Answer() end)
  a.input:SetScript("OnEscapePressed", function() a:Hide() end)
  a.input.onTyped = function(text) if text ~= a.refused then a.why:SetText("") end end
  if a.SetPropagateKeyboardInput then
    a:EnableKeyboard(true)
    a:SetScript("OnKeyDown", function(self, key)
      local mine = key == "ESCAPE"
      self:SetPropagateKeyboardInput(not mine)
      if mine then self:Hide() end
    end)
  end
  a:SetScript("OnHide", function(self) self.q = nil end)
  a:Hide()
  return a
end

function Live.Ask(q)
  Live.ask = Live.ask or BuildAsk()
  local a = Live.ask
  Kit.CloseMenu()
  a.q = q
  a.title:SetText(q.title)
  a.text:SetText(q.text or "")
  a.refused = nil
  a.yes:SetLabel(q.yes)
  a.no:SetLabel(q.no or T.CANCEL)
  a.why:SetText("")
  a.input:SetShown(q.input ~= nil)
  a.why:SetShown(q.input ~= nil)
  local h = 40 + (q.text and math.ceil(a.text:GetStringHeight()) or 0)
  if q.input then
    a.input:SetMaxLetters(q.input.max or 0)
    a.input.hint:SetText(q.input.hint or "")
    a.input:SetValue("")
    h = 40 + a.input:GetHeight() + 18
  end
  a:SetHeight(h + 14 + a.yes:GetHeight() + 14)
  a:Show()
  if q.input then a.input:SetFocus() end
end

-- Escape closes the question first; leaving the mode or turning to another window closes it too.
local escape = Live.Escape
function Live.Escape()
  if Live.ask and Live.ask:IsShown() and not Kit.MenuOwner() then return Live.ask:Hide() end
  return escape()
end

local build = Live.BuildPanel
function Live.BuildPanel()
  local p = build()
  p:HookScript("OnHide", function() if Live.ask then Live.ask:Hide() end end)
  local open = p.Open
  function p:Open(id)
    if Live.ask then Live.ask:Hide() end
    return open(self, id)
  end
  return p
end

---------------------------------------------------------------- rows
-- The name of what the page is about, in gold.
function Rows.title(page, d)
  local row = CreateFrame("Frame", nil, page)
  row.d, row.h = d, 26
  row:SetSize(W, row.h)
  row.label = St.Text(row, St.FONT, St.GOLD)
  row.label:SetJustifyH("LEFT")
  row.label:SetWidth(W)
  row.label:SetWordWrap(false)
  row.label:SetPoint("LEFT", 0, 0)
  function row:Refresh() self.label:SetText(self.d.text()) end
  return row
end

-- A name to type. d.set(text) -> ok, why: a refused name is put back and the reason is said below.
function Rows.input(page, d)
  local row = Live.SettingRow(page, d, LOOK.drop)
  row.label:ClearAllPoints()
  row.label:SetPoint("TOPLEFT", 0, -4)
  local box = Kit.Input(row)
  row.input = box
  box:SetPoint("BOTTOMLEFT", 0, 4)
  box:SetPoint("BOTTOMRIGHT", 0, 4)
  if d.max then box:SetMaxLetters(d.max) end
  box.onCommit = function(text)
    local ok, why = d.set(text)
    Live.status = not ok and why or nil
    Live.Refresh()
  end
  box:HookScript("OnEnter", function() row:GetScript("OnEnter")(row) end)
  box:HookScript("OnLeave", function() row:GetScript("OnLeave")(row) end)
  function row:Refresh()
    local off = self:Off()
    if not self.input:HasFocus() then self.input:SetValue(self.d.get()) end
    self.input:EnableMouse(not off)
    self:SetAlpha(off and LOOK.idle or 1)
  end
  return row
end

-- A button that says why it is idle.
function Rows.act(page, d)
  local row = Rows.button(page, d)
  row:EnableMouse(true)
  row:SetScript("OnEnter", function(self)
    local why = self.d.off and self.d.off()
    if not why then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(T[self.d.label], 1, 0.82, 0)
    GameTooltip:AddLine(why, 0.85, 0.85, 0.85, true)
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return row
end

---------------------------------------------------------------- «Профили»
-- The character went over to another profile: its settings are another table, so «Отменить изменения»
-- counts from here.
local function ProfileChanged()
  Live.status = nil
  Live.Restart()
  Live.Dock()
  Live.Refresh()
end

local function Standard() return ns.profile == ns.STANDARD and T.OPT_PROFILE_STANDARD_TIP or nil end

local function NewProfile(title, clean)
  Live.Ask({
    title = title, yes = T.LIVE_PROFILE_CREATE,
    input = { hint = T.OPT_PROFILE_HINT, max = ns.NAME_MAX, check = function(text) return ns.CheckProfileName(text) end },
    onYes = function(name)
      local id, why = ns.AddProfile(name, clean)
      if not id then Live.status = why; return Live.Refresh() end
      ProfileChanged()
    end,
  })
end

local PROFILES = {
  { kind = "title", text = function() return T.F("OPT_PROFILE_TITLE", ns.ProfileName(ns.profile)) end },
  { kind = "drop", label = "OPT_PROFILE_USED", tip = "OPT_PROFILE_NOTE", plain = true,
    get = function() return ns.profile end,
    text = function(id) return ns.ProfileName(id) end,
    choices = function()
      local list = {}
      for _, id in ipairs(ns.ProfileList()) do list[#list + 1] = { key = id, text = ns.ProfileName(id) } end
      return list
    end,
    set = function(id)
      if id == ns.profile then return end
      ns.SwitchProfile(id)
      ProfileChanged()
    end },
  { kind = "input", label = "OPT_NAME", plain = true, max = ns.NAME_MAX, off = Standard,
    get = function() return ns.ProfileName(ns.profile) end,
    set = function(text) return ns.RenameProfile(ns.profile, text) end },
  { kind = "button", label = "OPT_PROFILE_COPY", click = function()
    NewProfile(T.F("OPT_PROFILE_COPY_NAME", ns.ProfileName(ns.profile)), false)
  end },
  { kind = "button", label = "OPT_PROFILE_NEW", click = function() NewProfile(T.OPT_PROFILE_NEW_NAME, true) end },
  { kind = "act", label = "OPT_PROFILE_DELETE", off = Standard, click = function()
    local id = ns.profile
    Live.Ask({
      title = T.LIVE_PROFILE_DELETE_TITLE, text = T.F("OPT_PROFILE_DELETE_ASK", ns.ProfileName(id)),
      yes = T.OPT_PROFILE_DELETE,
      onYes = function()
        ns.DeleteProfile(id)
        ProfileChanged()
      end,
    })
  end },
}

---------------------------------------------------------------- «Общее»
local MOD_NAMES = { ALT = "Alt", CTRL = "Ctrl", SHIFT = "Shift" }

local function Choices(order, names)
  return function()
    local list = {}
    for _, key in ipairs(order) do list[#list + 1] = { key = key, text = names[key] or key } end
    return list
  end
end

-- The theme and the language are taken when the windows are built: the new value is saved and the
-- interface reloaded, or nothing changes.
local function ThenReload(key)
  return function(v)
    Live.Ask({
      title = T.LIVE_RELOAD_TITLE, text = T.LIVE_RELOAD_TEXT, yes = T.OPT_RELOAD, reload = true,
      onYes = function() ns.SetOpt(key, v) end,
    })
  end
end

local function Theme()
  local v = ns.Opt("theme")
  return ns.THEME_NAMES[v] and v or ns.DEFAULTS.theme
end

local function LanguageChoices()
  local list = { { key = "auto", text = T.OPT_LANGUAGE_AUTO } }
  for _, code in ipairs(ns.LANGUAGES) do list[#list + 1] = { key = code, text = ns.LANGUAGE_NAMES[code] or code } end
  return list
end

local GENERAL = {
  { kind = "drop", label = "OPT_MOD", tip = "LIVE_MOD_TIP", key = "modKey", default = ns.DEFAULTS.modKey,
    get = function() return ns.Opt("modKey") end, set = function(v) ns.SetOpt("modKey", v) end,
    text = function(v) return MOD_NAMES[v] or v end, choices = Choices(ns.MOD_KEYS, MOD_NAMES) },
  { kind = "heading", label = "OPT_STYLE" },
  { kind = "drop", label = "OPT_THEME", key = "theme", plain = true, get = Theme, set = ThenReload("theme"),
    text = function(v) return ns.THEME_NAMES[v] or v end,
    choices = function() return Choices(ns.THEMES, ns.THEME_NAMES)() end },
  { kind = "drop", label = "OPT_LANGUAGE", key = "language", plain = true,
    get = function() return ns.Opt("language") end, set = ThenReload("language"),
    text = function(v) return v == "auto" and T.OPT_LANGUAGE_AUTO or ns.LANGUAGE_NAMES[v] or v end,
    choices = LanguageChoices },
  { kind = "button", label = "LIVE_RESET_ALL", click = function()
    Live.Ask({
      title = T.LIVE_RESET_ALL_TITLE, text = T.LIVE_RESET_ALL_ASK, yes = T.LIVE_RESET_ALL, no = T.LIVE_RESET_ALL_NO,
      onYes = function()
        ns.ResetSettings()
        Live.status = nil
        Live.Dock()
        Live.Refresh()
      end,
    })
  end },
}

Live.Part("profiles").rows, Live.Part("general").rows = PROFILES, GENERAL
