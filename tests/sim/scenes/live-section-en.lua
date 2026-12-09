-- The part «Группы» of the settings mode: the page of a section, English.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
local G = ns.Groups
ns.SetLanguage("enUS")
K.OpenBag()
Live.Enter()
Live.Pick("groups", { section = ns.SectionOrder()[1] })
