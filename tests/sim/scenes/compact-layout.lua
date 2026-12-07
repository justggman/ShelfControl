-- «Compact layout»: sections go on in the row of the one before them. The cases a player stumbled on: a
-- first group narrower than its section's name and its own label («Other», «Cooking»), and a
-- collapsed section in the middle of a row («Quests»).
local ns = SC_KIT.NS()
ns.SetLanguage("ruRU")
local s = ShelfControlDB.settings
s.compact, s.reserve = true, false
s.groupOrder = { "consumables", "cooking" }
ShelfControlDB.collapsed.bag = { quest = true }
SC_KIT.OpenBag()
-- the window took its title, «Pinned» and «Search» in English when it was built, before the language changed
local russian = {}
for key, text in pairs(ns.LOCALES.enUS) do russian[text] = ns.L[key] end
SC_KIT.Walk(ShelfControlBag, function(f)
  for _, r in ipairs({ f:GetRegions() }) do
    if r.GetText and russian[r:GetText()] then r:SetText(russian[r:GetText()]) end
  end
end)
