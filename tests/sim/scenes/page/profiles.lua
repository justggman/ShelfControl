-- For the add-on's page (run with -Demo): the page «Profiles», a character on its own copy of the standard profile.
local K = SC_KIT
local ns = K.NS()
K.OnlyAddOn()
ns.AddProfile("Raid nights")
ns.OpenSettings("profiles")
K.Run(0.2)
