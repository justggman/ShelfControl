-- Helpers of the simulator cases and scenes: finding the add-on's frames the way a player sees them (by
-- walking the frame tree from the windows' global names) and, where a case needs a part of a window by
-- name (a group's label, a section's header), through the add-on's own table (K.NS).
SC_KIT = {}
local K = SC_KIT

function K.Walk(frame, fn, skip)
  if frame == skip then return end
  fn(frame)
  for _, child in ipairs({ frame:GetChildren() }) do K.Walk(child, fn, skip) end
end

local function IsItemButton(f) return f.BattlepayItemTexture ~= nil and f.UpdateNewItem ~= nil end

-- The game's item buttons under a frame that are on screen (all = hidden ones too).
function K.ItemButtons(root, all, skip)
  local list = {}
  K.Walk(root, function(f)
    if IsItemButton(f) and (all or f:IsVisible()) then list[#list + 1] = f end
  end, skip)
  return list
end

-- The bag window's item buttons without the keyring strip (the strip is a part of the bag window).
function K.BagButtons() return K.ItemButtons(ShelfControlBag, false, ShelfControlKeys) end

function K.ButtonAt(list, bag, slot)
  for _, b in ipairs(list) do
    if b:GetParent():GetID() == bag and b:GetID() == slot then return b end
  end
end

function K.Glows(btn)
  return btn.NewItemTexture:IsShown() or btn.BattlepayItemTexture:IsShown()
end

-- Every text on screen under a frame.
function K.Texts(root)
  local list = {}
  K.Walk(root, function(f)
    if not f:IsVisible() then return end
    for _, r in ipairs({ f:GetRegions() }) do
      if r.GetObjectType and r:GetObjectType() == "FontString" and r:IsVisible() then
        local t = r:GetText()
        if t and t ~= "" then list[#list + 1] = t end
      end
    end
  end)
  return list
end

function K.HasText(root, part)
  for _, t in ipairs(K.Texts(root)) do
    if t:find(part, 1, true) then return t end
  end
  return nil
end

-- Pictures for the add-on's page: the game's own frames off the screen (the simulator's made-up party,
-- quests and action bars), only the add-on's windows and what opens later (menus, questions) stay.
function K.OnlyAddOn()
  for _, f in ipairs({ UIParent:GetChildren() }) do
    if not (f:GetName() or ""):find("^ShelfControl") then f:Hide() end
  end
end

function K.OpenBag() if not ShelfControlBag:IsShown() then SlashCmdList.SHELFCONTROL("bag") end end
function K.CloseBag() if ShelfControlBag:IsShown() then SlashCmdList.SHELFCONTROL("bag") end end

-- Slots of the player's bags that hold an item, as { bag, slot }.
function K.FilledSlots()
  local list = {}
  for bag = 0, Enum.BagIndex.ReagentBag do
    for slot = 1, SC_SIM.sizes[bag] or 0 do
      if SC_SIM.content[bag][slot] then list[#list + 1] = { bag, slot } end
    end
  end
  return list
end

-- A drag of a frame by the mouse: what the game calls on the frame under the pointer.
function K.Drag(frame)
  frame:GetScript("OnDragStart")(frame, "LeftButton")
  frame:GetScript("OnDragStop")(frame)
end

-- The window's rectangle on the screen, in screen units.
function K.Rect(f)
  local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
  return f:GetLeft() * s, f:GetTop() * s, f:GetWidth() * s, f:GetHeight() * s
end

-- The add-on's own table: the simulator lets a test read the upvalues of a function, and the slash
-- command of the add-on holds it.
function K.NS()
  for i = 1, 30 do
    local name, value = debug.getupvalue(SlashCmdList.SHELFCONTROL, i)
    if not name then return nil end
    if name == "ns" then return value end
  end
end

-- Time in the cases. The test runner's own frames come as fast as the machine makes them (five hundred
-- of them, the limit of a case, take a third of a second), so nothing that waits for game time would
-- ever happen. The cases therefore keep the simulator's clock themselves: one call of A_Admin.AdvanceTime
-- is one frame of the game (that much time passes, the timers that are due fire, every OnUpdate runs).
-- The clock cannot be given back, so from the first frame asked for here the whole run is on it.
local FRAME = 0.05
local manual = false
function K.Run(seconds)
  if not manual then
    manual = true
    A_Admin.SetManualClock(GetTime())
  end
  for _ = 1, math.max(1, math.floor((seconds or FRAME) / FRAME + 0.5)) do A_Admin.AdvanceTime(FRAME) end
end

-- Runs fn after the frames that the add-on's «next frame» work needs.
function K.Soon(fn)
  K.Run(2 * FRAME)
  fn()
end

-- Text typed into an edit box: the simulator's SetText tells the box's handlers nothing, the game's does.
function K.Type(box, text)
  box:SetText(text)
  local handler = box:GetScript("OnTextChanged")
  if handler then handler(box, true) end
end

-- The lines an action gives the game's tooltip, in order. The simulator leaves the tooltip's first line
-- out of GameTooltipTextLeft1 (the game fills it), so the calls themselves are listened to.
function K.TooltipLines(action)
  local lines = {}
  local own = { SetText = rawget(GameTooltip, "SetText"), AddLine = rawget(GameTooltip, "AddLine") }
  for name in pairs({ SetText = true, AddLine = true }) do
    local real = GameTooltip[name]
    rawset(GameTooltip, name, function(tip, text, ...)
      lines[#lines + 1] = text
      return real(tip, text, ...)
    end)
  end
  local ok, err = pcall(action)
  rawset(GameTooltip, "SetText", own.SetText)
  rawset(GameTooltip, "AddLine", own.AddLine)
  if not ok then error(err, 0) end
  return lines
end

local function Wipe(t)
  if type(t) ~= "table" then return end
  for k in pairs(t) do t[k] = nil end
end

-- Everything as a new player has it, with the bags as they were at the start: nothing saved, the standard
-- profile and no other, the default theme, no fight, no vendor, no bank, no key held, nothing under the
-- pointer, no question and no list open, no EllesmereUI, the settings window closed; the bag open (opened
-- anew, so laid out anew).
function K.Reset()
  local ns = K.NS()
  A_Admin.SetInCombat(false)
  A_Admin.SetAltKeyDown(false)
  A_Admin.SetShiftKeyDown(false)
  SC_SIM.EllesmereUI(false)
  ns.UseTheme(ns.DEFAULTS.theme)
  A_Admin.SetMouseOverFrame(nil)
  GameTooltip:Hide()
  if ShelfControlSettings and ShelfControlSettings:IsShown() then ShelfControlSettings:Hide() end
  if ns.atMerchant then A_Admin.FireEvent("MERCHANT_CLOSED") end
  if ns.bankOpen then A_Admin.FireEvent("BANKFRAME_CLOSED") end
  for _, f in ipairs({ TradeFrame, MailFrame, AuctionHouseFrame }) do
    if f and f:IsShown() then
      if HideUIPanel then HideUIPanel(f) end
      f:Hide()
    end
  end
  K.CloseBag()
  if ShelfControlNorm then ShelfControlNorm:Hide() end
  StaticPopup_Hide("SHELFCONTROL_MOVE")
  ns.SettingsKit.CloseMenu()
  if ns.bag and ns.bag.searchBox:GetText() ~= "" then K.Type(ns.bag.searchBox, "") end
  K.Run()                 -- what the case before left for the next frame is done with
  SC_SIM.Restore()
  local db, cdb = ShelfControlDB, ShelfControlCharDB
  for _, t in ipairs({ db.rules, db.pos, db.locked, db.collapsed, db.folded, db.settings, db.profiles, cdb.pins, cdb.norms }) do Wipe(t) end
  db.profileSeq, cdb.currencies = nil, nil
  ns.UseProfile(ns.STANDARD)
  K.OpenBag()
  return ns.bag
end

-- A second theme beside the add-on's own, for the cases about the choice of a theme: a name and nothing
-- else, so it takes nothing from any add-on. Registered at the first call; its id.
function K.OtherTheme()
  local ns = K.NS()
  if not ns.THEME_NAMES.Plain then ns.RegisterTheme("Plain", { name = "Plain" }) end
  return "Plain"
end

-- The item buttons a window shows now, by slot: ["bag:slot"] = the cell's frame (its .button is the game's
-- item button, its .cell what the layout put there).
function K.Holders(win)
  local map = {}
  for _, h in ipairs(win.pool) do
    if h:IsVisible() and h.cell then map[h:GetID() .. ":" .. h.button:GetID()] = h end
  end
  return map
end

-- The first shown item of a group in a window: its cell's frame, bag, slot and item id.
function K.ItemOf(win, group)
  local best
  for key, h in pairs(K.Holders(win)) do
    if h.cell.group == group and not h.cell.pinned and (not best or key < best.key) then best = { key = key, h = h } end
  end
  if not best then return nil end
  local h = best.h
  return h, h:GetID(), h.button:GetID(), h.cell.itemID
end

-- The label of a group and the header of a section, as shown now.
function K.Label(win, group)
  for _, l in ipairs(win.labels) do
    if l:IsVisible() and l.group == group then return l end
  end
end
function K.Header(win, section)
  for _, h in ipairs(win.headers) do
    if h:IsVisible() and h.sec and h.sec.id == section then return h end
  end
end

-- A plain cell of a window (a ghost, a gap, a reserve) that fn(data) picks.
function K.Cell(win, fn)
  for _, c in ipairs(win.cells) do
    if c:IsVisible() and c.data and fn(c.data) then return c end
  end
end

-- The question the bag asks after an item was dropped on the label of another group (the game's own
-- popup), and the player's answer: "one" (this item only), "all" (everything like it), "cancel".
function K.Question() return StaticPopup_FindVisible("SHELFCONTROL_MOVE") end
function K.Answer(which)
  local d = K.Question()
  if not d then error("no question is asked", 2) end
  local button = (which == "one" and d.button1) or (which == "all" and d.button3) or d.button2
  button:Click()
end

-- The open list (of the settings window, of an item in the bag): its rows as told, and the row frame
-- with this key, scrolled into view. nil when no list is open.
local function Menu()
  if not K.NS().SettingsKit.MenuOwner() then return nil end
  for _, catcher in ipairs({ UIParent:GetChildren() }) do
    for _, m in ipairs({ catcher:GetChildren() }) do
      if m.catcher == catcher and m.rows then return m end
    end
  end
end
function K.MenuRows()
  local m = Menu()
  return m and m.all or nil
end
function K.MenuRow(key)
  local m = Menu()
  if not m then return nil end
  for i, row in ipairs(m.all) do
    if row.key == key then
      m.offset = i - 1
      m:Paint()
      for _, r in ipairs(m.rows) do
        if r:IsShown() and r.row == row then return r end
      end
    end
  end
end

-- A drag of «from» that is let go over «onto» (a label or a header onto another one).
function K.DragOnto(from, onto)
  from:GetScript("OnDragStart")(from, "LeftButton")
  A_Admin.SetMouseOverFrame(onto)
  from:GetScript("OnDragStop")(from)
  A_Admin.SetMouseOverFrame(nil)
end
