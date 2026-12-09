-- No money and no currencies: the footer is still a part of the bag.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("ruRU")
ns.SetOpt("footerMoney", false)
ns.cdb.currencies = {}
ns.OnSettingChanged("currencies")
K.OpenBag()
Live.Enter()
Live.Pick("money")
Live.Show("money")
