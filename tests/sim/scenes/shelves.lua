-- The view «Shelves»: every section is a shelf of items behind its icon, with no rows of text. A collapsed
-- section («Quests») is its icon with the number of its items in the bottom row; the free slots stand at the
-- right end of «Pinned».
local ns = SC_KIT.NS()
ns.SetLanguage("ruRU")
ShelfControlDB.settings.view = "shelves"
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
