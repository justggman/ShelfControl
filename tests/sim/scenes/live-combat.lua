-- A fight in the settings mode: the strip, and «после боя» on what waits for its end.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("ruRU")
K.OpenBag()
Live.Enter()
Live.Pick("layout")
A_Admin.SetInCombat(true)
A_Admin.FireEvent("PLAYER_REGEN_DISABLED")
for _, row in ipairs(Live.panel.page.rows) do
  if row.d.key == "cols" then row:Set(12) end
  if row.d.key == "groupSpacing" then row:Set("free") end
  if row.d.key == "groupGap" then row:Set(26) end
end
Live.Refresh()
