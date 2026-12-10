-- The settings window: «Ячейки», a few settings changed, free slots each on its own.
SC_KIT.OpenBag()
local ns = SC_KIT.NS()
ns.SetOpt("cell", 40)
ns.SetOpt("emptyEach", true)
ns.SetBagColor("herb", 1, 0.2, 0.2)
ns.Setup.Open("cells")
