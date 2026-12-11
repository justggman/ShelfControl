-- «Группы», «Пустые группы» open: all, none, or the groups one by one; a ticked one is hidden while empty.
local ns = SC_KIT.NS()
ns.SetOpt("language", "ruRU")
ns.SetLanguage("ruRU")
SC_KIT.OpenBag()
ns.Setup.Open("groups")
ns.Setup.window:PageOf("groups"):ViewOf("list").empty.frame:Click()
