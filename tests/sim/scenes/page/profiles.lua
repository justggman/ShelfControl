-- For the add-on's page (run with -Demo): the part «Profiles» of the settings mode, a character on its own copy of the standard profile.
local K = SC_KIT
local ns = K.NS()
K.OnlyAddOn()
ns.AddProfile("Raid nights")
K.OpenBag()
ns.Live.Enter()
ns.Live.Pick("profiles")
K.Run(0.2)
