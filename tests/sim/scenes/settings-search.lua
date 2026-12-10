-- «Найти настройку»: the word is typed, the tabs count what they have, the found rows are filled.
local ns = SC_KIT.NS()
ns.SetOpt("language", "ruRU")
ns.SetLanguage("ruRU")
SC_KIT.OpenBag()
ns.Setup.Open("general")
ns.Setup.window.header.search:SetText("масштаб")
ns.Setup.window:Searched("масштаб")
