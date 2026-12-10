-- «Общее»: the profile of this character (which one, its name, a copy, a new one, away with it), the key
-- of the clicks and the language. A name of a profile and «are you sure» are asked in the page itself.
local _, ns = ...
local Kit, Setup, T = ns.UIKit, ns.Setup, ns.L
local Rows = Setup.Rows
local Catalog = Setup.Catalog

local General = ns.Class(Setup.SettingsPage)
Setup.RegisterPage("general", General)

local function Quoted(key, name) return T[key]:format(name) end
local function Standard() return ns.profile == ns.STANDARD end
local function Current() return ns.ProfileName(ns.profile) end

-- Neither a phrase under the title nor «Как было изначально»: a profile is not turned back with a click.
function General:Action() return nil end

-- What the page is asking now: nil, "copy", "new" (the name of a profile to make) or "delete".
function General:AskFor(what)
  self.asking, self.askError = what, nil
  Setup.Refresh()
end

function General:Build()
  local body = self:Body()
  self:Left()
  self:Head("SET_PROFILE")
  self:ProfileRows(body)
  self:Right()
  self:Head("SET_KEY_AND_LANGUAGE")
  self:Set("modKey")
  self:Set("language")
  self:LanguageRows(body)
  self:Full()
  self:Head("SET_MORE_PROFILE")
  self:Add(Rows.Action:New(body, { kind = "quiet",
    text = function() return T.SET_TO_CHANGED:format(Setup.Changes.Total()) end,
    onClick = function() Setup.Open("changed") end }), 2)
end

---------------------------------------------------------------- the profile
function General:ProfileRows(body)
  -- which profile: going over to another asks nothing, nothing is lost by it
  self.pick = Kit.Drop:New(body, { width = 200,
    items = function()
      local items = {}
      for _, id in ipairs(ns.ProfileList()) do
        items[#items + 1] = { text = ns.ProfileName(id), value = id, current = id == ns.profile }
      end
      return items
    end,
    onPick = function(item)
      self.asking, self.nameError = nil, nil
      ns.SwitchProfile(item.value)
    end })
  self:Add(Rows.Labeled:New(body, { name = T.OPT_PROFILE_USED, control = self.pick,
    tip = { title = T.OPT_PROFILE_USED, lines = T.OPT_PROFILE_NOTE } }))

  -- its name: Enter or leaving the box renames; a name that cannot be is said under the box
  self.name = Kit.Field:New(body, { max = 32, onCommit = function(text) self:Rename(text) end })
  self:Add(Rows.Labeled:New(body, { name = T.SET_PROFILE_NAME, control = self.name, pale = Standard,
    why = function() return self.nameError end }))

  self:Add(Rows.Buttons:New(body, {
    buttons = {
      { text = T.SET_PROFILE_COPY, onClick = function() self:AskFor("copy") end },
      { text = T.SET_PROFILE_NEW, onClick = function() self:AskFor("new") end },
      { text = function() return Standard() and T.OPT_PROFILE_DELETE or Quoted("SET_PROFILE_DELETE", Current()) end,
        right = true, pale = Standard, onClick = function() self:AskFor("delete") end },
    },
    why = function() return Standard() and Quoted("SET_WHY_NOT_FOR", T.PROFILE_STANDARD) or nil end }), 2)

  self:Add(Rows.Ask:New(body, {
    shown = function() return self.asking == "copy" or self.asking == "new" end,
    text = function()
      return self.asking == "copy" and Quoted("OPT_PROFILE_COPY_NAME", Current()) or T.OPT_PROFILE_NEW_NAME
    end,
    field = { max = 32, start = function() return T.OPT_PROFILE_HINT end },
    yes = { text = function(typed) return Quoted("SET_PROFILE_CREATE", strtrim(typed or "")) end,
            onClick = function(typed) self:Create(typed) end },
    no = { text = T.SET_PROFILE_NO_CREATE, onClick = function() self:AskFor(nil) end },
    error = function() return self.askError end }), 4)

  self:Add(Rows.Ask:New(body, {
    shown = function() return self.asking == "delete" and not Standard() end,
    text = function() return Quoted("SET_PROFILE_GOES", T.PROFILE_STANDARD) end,
    yes = { text = function() return Quoted("SET_PROFILE_DELETE", Current()) end,
            onClick = function()
              self.asking = nil
              ns.DeleteProfile(ns.profile)
              Setup.Refresh()
            end },
    no = { text = T.SET_PROFILE_NO_DELETE, onClick = function() self:AskFor(nil) end } }), 4)
end

function General:Rename(text)
  if Standard() then return end
  local ok, err = ns.RenameProfile(ns.profile, text)
  self.nameError = not ok and err or nil
  Setup.Refresh()
end

-- A copy of the profile in use, or a new one with nothing changed; the character goes over to it.
function General:Create(name)
  local id, err = ns.AddProfile(name, self.asking == "new")
  if id then self.asking = nil end
  self.askError = not id and err or nil
  Setup.Refresh()
end

---------------------------------------------------------------- the language
-- The texts are taken when the windows are built: once another language is picked the page asks whether
-- to load the interface again now. «Потом» asks no more until the choice changes again.
function General:LanguageRows(body)
  self:Add(Rows.Ask:New(body, {
    shown = function()
      local wanted = Catalog.LanguageWanted()
      return wanted ~= ns.language and wanted ~= self.later
    end,
    text = function() return T.SET_LANGUAGE_RELOAD end,
    yes = { text = T.SET_RELOAD_NOW, onClick = function() ReloadUI() end },
    no = { text = T.SET_RELOAD_LATER, onClick = function()
      self.later = Catalog.LanguageWanted()
      Setup.Refresh()
    end } }), 4)
end

function General:Refresh()
  if Standard() then self.nameError = nil end
  Setup.SettingsPage.Refresh(self)
  self.pick:SetText(Current())
  -- the box shows the name as it is, unless one that cannot be is being typed in it
  if not self.nameError and not self.name.frame:HasFocus() then self.name:SetText(Current()) end
end
