-- Tabs: the eight pages of the settings window, in the order of the rail. A tab is data: its id (the
-- page's file in Settings\Pages registers itself under it), the key of its name and its picture
-- (Settings\Kit\Picture.lua tells how a picture is written).
local _, ns = ...

local Setup = {}
ns.Setup = Setup

Setup.TABS = {
  { id = "view", name = "SET_TAB_VIEW",
    picture = "r 2 2 9 2 #e0b050;r 13 3 16 1 #6b5630;k 2 7 3 1;k 18 7 2 1;r 2 12 9 2 #e0b050;r 13 13 16 1 #6b5630;k 2 17 5 1" },
  { id = "cells", name = "SET_TAB_CELLS", picture = "b 8 3 16" },
  { id = "window", name = "SET_TAB_WINDOW",
    picture = "u 3 2 26 19 #c8a050;r 3 2 26 3 #c8a050;k 6 8 4 2;r 19 17 8 2 #e0b050" },
  { id = "groups", name = "SET_TAB_GROUPS",
    picture = "k 3 3 1 1;t 9 4 18;k 3 10 1 1;t 9 11 14;k 3 17 1 1;t 9 18 16" },
  { id = "sorting", name = "SET_TAB_SORTING",
    picture = "b 2 7 10;r 14 12 5 2 #e0b050;u 20 3 10 17 #c8a050;k 22 6 1 3" },
  { id = "bank", name = "SET_TAB_BANK",
    picture = "u 2 4 13 15 #8a7a5a;k 4 7 2 2;u 17 4 13 15 #c8a050;k 19 7 2 2" },
  { id = "general", name = "SET_TAB_GENERAL", picture = "x 4 5 24 13 Alt" },
  { id = "changed", name = "SET_TAB_CHANGED",
    picture = "t 3 5 8;r 13 4 4 3 #e0b050;t 19 5 10 #f0d890;t 3 11 8;r 13 10 4 3 #e0b050;t 19 11 10 #f0d890;"
      .. "t 3 17 8;r 13 16 4 3 #e0b050;t 19 17 10 #f0d890" },
}
Setup.FIRST_TAB = "view"

Setup.tabById = {}
for _, tab in ipairs(Setup.TABS) do Setup.tabById[tab.id] = tab end

-- The kind of page a tab shows (Settings\Page.lua and its children). A page's file calls this while it
-- loads; a tab nobody registered shows the plain page: its title and nothing under it.
Setup.pageKinds = {}
-- What keeps a tab's number: id -> function() -> n (nil: no number on the tab).
Setup.counters = {}
function Setup.RegisterPage(id, kind) Setup.pageKinds[id] = kind end
