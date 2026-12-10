-- «Группы», the page of one section.
local ns = SC_KIT.NS()
ns.SetOpt("language", "ruRU")
ns.SetLanguage("ruRU")
SC_KIT.OpenBag()
ns.Setup.GroupsPage.Show("section", ns.Groups.SectionOf("potions"))
