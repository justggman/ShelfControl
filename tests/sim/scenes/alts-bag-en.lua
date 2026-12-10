-- Another character's bags: Jaina's inventory as it was two hours ago, muted.
local K = SC_KIT
local ns = K.NS()
ns.SetLanguage("enUS")
K.AltJaina(true, true)
ns.Alts.Show(K.JAINA, "bags")
K.Run(0.1)
