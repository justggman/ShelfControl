-- This character's bank away from the banker: the chest of the bag shows it as it was at the last visit.
local K = SC_KIT
local ns = K.NS()
ns.SetLanguage("enUS")
A_Admin.FireEvent("BANKFRAME_OPENED")
K.Run(0.1)
A_Admin.FireEvent("BANKFRAME_CLOSED")
K.Run(0.1)
K.OpenBag()
ns.bag.bankButton:Click()
K.Run(0.1)
