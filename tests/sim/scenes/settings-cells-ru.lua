-- The settings window in Russian: «Ячейки», scrolled to the end.
SC_KIT.NS().SetLanguage("ruRU")
SC_KIT.OpenBag()
local ns = SC_KIT.NS()
ns.Setup.Open("cells")
ns.Setup.window.page.scroll:ScrollTo(999)
