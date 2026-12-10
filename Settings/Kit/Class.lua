-- Class: the one way the settings window makes its kinds of things (a button, a page, the window).
--   local Button = ns.Class(Widget)        a kind; without a parent kind it starts from nothing
--   function Button:Init(parent, opts)     what a new one does first
--   local b = Button:New(parent, opts)
--   Widget.Init(self, parent)              the parent kind's part, called by its name
local _, ns = ...

local Object = {}
Object.__index = Object

function Object:New(...)
  local o = setmetatable({}, self)
  o:Init(...)
  return o
end

function Object:Init() end

function ns.Class(base)
  local class = setmetatable({}, { __index = base or Object })
  class.__index = class
  return class
end
