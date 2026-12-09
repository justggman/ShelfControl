-- The bank open, as a new player has it: every group that holds something has the swap cell after its «+»,
-- in the bag and in the bank (a click on it moves the whole group to the other window).
local ns = SC_KIT.NS()
ns.SetLanguage("ruRU")
A_Admin.FireEvent("BANKFRAME_OPENED")
SC_KIT.Run(0.15)
