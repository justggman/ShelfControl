-- Another character's bags: Jaina's inventory as it was two hours ago, muted, beside the live bag.
local K = SC_KIT
local ns = K.NS()
ns.SetLanguage("enUS")
K.AltJaina(true, true)
K.OpenBag()
ns.Alts.Show(K.JAINA, "bags")
K.Run(0.1)
