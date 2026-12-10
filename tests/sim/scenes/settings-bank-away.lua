-- «Банк» with the banker away: the bank as it was last seen stands by, muted, and shows what is set.
local K = SC_KIT
local ns = K.NS()
ns.SetLanguage("ruRU")
A_Admin.FireEvent("BANKFRAME_OPENED")
K.Run(0.1)
A_Admin.FireEvent("BANKFRAME_CLOSED")
K.Run(0.1)
K.OpenBag()
ns.SetOpt("bankSame", false)
ns.SetOpt("cols", 8, "bank")
ns.Setup.Open("bank")
K.Run(0.15)
