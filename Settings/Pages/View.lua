-- «Вид сумки»: how the items are laid out - by sections or by shelves, how tight, how many columns,
-- how groups are told apart.
local _, ns = ...
local Setup = ns.Setup

local View = ns.Class(Setup.SettingsPage)
Setup.RegisterPage("view", View)

function View:Build()
  self:Left()
  self:Head("SET_SEC_LAYOUT")
  for _, id in ipairs({ "view", "cols", "rowGap", "sectionGap", "shelfRowGap", "shelfGap", "shelfCollapsed" }) do
    self:Set(id)
  end
  self:Head("SET_SEC_NAMES")
  for _, id in ipairs({ "headerStyle", "shelfNames", "altTags", "nameH", "tagH" }) do self:Set(id) end
  self:Right()
  self:Head("OPT_DENSITY")
  self:Set("density", nil, { noName = true })
  self:Set("shelfDensity", nil, { noName = true })
  self:Head("SET_SEC_GROUPS")
  for _, id in ipairs({ "groupSpacing", "groupGap", "groupMarks", "shelfMarks" }) do self:Set(id) end
end
