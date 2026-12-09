-- A part with nothing of the bank's own: the bag's rows under «Общее с сумкой».
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("enUS")
A_Admin.FireEvent("BANKFRAME_OPENED")
K.Run(0.1)
Live.Enter()
Live.SetContext("bank")
Live.Pick("cells")
