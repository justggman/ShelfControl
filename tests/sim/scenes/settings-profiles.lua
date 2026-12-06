-- The settings window on the page «Profiles», in Russian: the character uses a copy of the standard profile.
local K = SC_KIT
local ns = K.NS()
ns.SetLanguage("ruRU")
ns.AddProfile("Для рейда")
ns.OpenSettings("profiles")
K.Run(0.2)
