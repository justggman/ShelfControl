-- The menu of the portrait in English: this character ticked, then Brann and Jaina with their levels.
local K = SC_KIT
local ns = K.NS()
ns.SetLanguage("enUS")
K.AltJaina(true, true)
K.AltBrann()
K.OpenBag()
ns.bag.portraitButton:Click()
K.Run(0.1)
-- the game opens it at the pointer, which is on the portrait (the simulator has no pointer: it is put there)
local open = Menu.GetManager():GetOpenMenu()
open:ClearAllPoints()
open:SetPoint("TOPLEFT", ns.bag.portraitButton, "CENTER", 0, 0)
K.Run(0.1)
