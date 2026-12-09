-- The settings mode at a banker: the tab «Банк», the list of the bank's parts.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("enUS")
A_Admin.FireEvent("BANKFRAME_OPENED")
K.Run(0.1)
Live.Enter()
Live.SetContext("bank")
