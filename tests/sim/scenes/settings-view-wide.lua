-- The settings window wide beside a narrow bag, in Russian: «Вид сумки» in the view «Полки», a few numbers changed.
SC_KIT.NS().SetLanguage("ruRU")
SC_KIT.OpenBag()
local ns = SC_KIT.NS()
ns.SetOpt("view", "shelves")
ns.SetOpt("cols", 6)
ns.SetOpt("shelfGap", 15)
ns.SetOpt("nameH", 16)
ns.Setup.Open("view")
