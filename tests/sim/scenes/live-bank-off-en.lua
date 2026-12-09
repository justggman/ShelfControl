-- The bank's «Окно» while the bank follows the bag: its own rows are idle.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("enUS")
A_Admin.FireEvent("BANKFRAME_OPENED")
K.Run(0.1)
Live.Enter()
Live.SetContext("bank")
Live.Pick("window")
