-- «Найти настройку» found nothing: one line and the way on to «Сортировка».
local ns = SC_KIT.NS()
ns.SetOpt("language", "ruRU")
ns.SetLanguage("ruRU")
SC_KIT.OpenBag()
ns.Setup.Open("view")
ns.Setup.window.header.search:SetText("ткань")
ns.Setup.window:Searched("ткань")
