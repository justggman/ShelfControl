-- The bank's «Раскладка» set up separately: its own columns.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("ruRU")
ns.SetOpt("bankSame", false)
ns.SetOpt("cols", 8, "bank")
A_Admin.FireEvent("BANKFRAME_OPENED")
K.Run(0.1)
Live.Enter()
Live.SetContext("bank")
Live.Pick("layout")
