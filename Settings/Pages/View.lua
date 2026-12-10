-- «Вид сумки»: how the items are laid out - by sections or by shelves, how tight, how many columns,
-- how groups are told apart.
local _, ns = ...
local Setup = ns.Setup

local View = ns.Class(Setup.SettingsPage)
Setup.RegisterPage("view", View)

function View:Build()
  self:Line({ "view", "density", "shelfDensity" })
  self:Fold({ "rowGap", "sectionGap", "shelfRowGap", "shelfGap", "nameH", "tagH" })
  self:Set("cols", 4)
  self:Line({ "groupSpacing", "headerStyle", "shelfNames" }, { above = 6 })
  self:Set("altTags")
  self:Set("groupGap")
  self:Set("groupMarks", 6)
  self:Set("shelfMarks", 6)
  self:Set("shelfCollapsed", 4)
end
