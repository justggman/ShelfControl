-- The settings window at the open bank: narrow, between the bank and the bag; the bank has its own window.
local ns = SC_KIT.NS()
A_Admin.FireEvent("BANKFRAME_OPENED")
SC_KIT.Run(0.15)
ns.SetOpt("bankSame", false)
ns.SetOpt("cols", 8, "bank")
SC_KIT.Run(0.15)
ns.Setup.Open("bank")
SC_KIT.Run(0.15)
