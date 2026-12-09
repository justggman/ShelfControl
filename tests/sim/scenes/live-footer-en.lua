-- The part «Деньги и валюты» in English, the list open.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("enUS")
ns.cdb.currencies = { 1792, 3402 }
K.OpenBag()
Live.Enter()
Live.Pick("money")
for _, row in ipairs(ns.Live.panel.page.rows) do
  if row.d.kind == "checks" then row.drop:Click() end
end
