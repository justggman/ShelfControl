-- «Сортировка», «Переложить…» by a word of the name: what would go along is listed and outlined.
local ns = SC_KIT.NS()
ns.SetOpt("language", "ruRU")
ns.SetLanguage("ruRU")
SC_KIT.OpenBag()
local holder = SC_KIT.ItemOf(ns.bag, "potions")
ns.Setup.SortingPage.Show({ item = holder.cell.itemID })
local page = ns.Setup.window:PageOf("sorting")
page.moving, page.mode, page.target = true, "word", "food"
ns.Setup.Refresh()
