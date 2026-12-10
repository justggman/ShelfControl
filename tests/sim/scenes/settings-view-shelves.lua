-- The settings window: «Вид сумки» in the view «Полки», a few settings changed.
SC_KIT.OpenBag()
local ns = SC_KIT.NS()
ns.SetOpt("view", "shelves")
ns.SetOpt("cols", 14)
ns.SetOpt("shelfCollapsed", "slim")
ns.Setup.Open("view")
