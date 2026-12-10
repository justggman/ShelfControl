-- «Группы», the page of «Pinned»: shown or not, where it stands, folded, what it catches.
local ns = SC_KIT.NS()
ns.SetOpt("language", "ruRU")
ns.SetLanguage("ruRU")
SC_KIT.OpenBag()
ns.Store.Pin(ns.Store.Pins(ns.cdb, "bag"), ns.bag.stacks[1].itemID)
ns.RelayoutAll()
ns.Setup.GroupsPage.Show("pinned", ns.Groups.PINNED)
