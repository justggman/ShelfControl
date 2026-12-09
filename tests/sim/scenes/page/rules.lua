-- For the add-on's page (run with -Demo): the page of the group of class reagents in the settings mode, what goes there and why.
local K = SC_KIT
local ns = K.NS()
K.OnlyAddOn()
K.OpenBag()
ns.Live.Enter()
ns.Live.Pick("groups", { group = "reagents" })
K.Run(0.2)
