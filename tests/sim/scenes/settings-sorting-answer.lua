-- «Сортировка»: a potion of the bag was picked - where it lies and which step decided.
local ns = SC_KIT.NS()
ns.SetOpt("language", "ruRU")
ns.SetLanguage("ruRU")
SC_KIT.OpenBag()
local holder = SC_KIT.ItemOf(ns.bag, "potions")
ns.Setup.SortingPage.Show({ item = holder.cell.itemID })
