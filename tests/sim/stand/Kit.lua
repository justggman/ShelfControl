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
-- command of the add-on holds it. Another add-on may have hooked that command (the probe does): then
-- a method of the bag's window holds it.
local function NsOf(fn)
  for i = 1, 60 do
    local name, value = debug.getupvalue(fn, i)
    if not name then return nil end
    if name == "ns" then return value end
  end
end
function K.NS()
  local ns = NsOf(SlashCmdList.SHELFCONTROL)
  local win = not ns and ShelfControlBag and ShelfControlBag.window
  return ns or (win and (NsOf(win.Open) or NsOf(win.Paint))) or nil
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
-- pointer, no question and no list open, no EllesmereUI, the settings window closed, no other character
-- and this one's bank never seen; the bag open (opened
-- anew, so laid out anew).
function K.Reset()
  local ns = K.NS()
  A_Admin.SetInCombat(false)
  A_Admin.SetAltKeyDown(false)
  A_Admin.SetShiftKeyDown(false)
  A_Admin.SetControlKeyDown(false)
  SC_SIM.EllesmereUI(false)
  ns.UseTheme(ns.DEFAULTS.theme)
  A_Admin.SetMouseOverFrame(nil)
  GameTooltip:Hide()
  if ns.Live and ns.Live.on then ns.Live.Leave() end
  if ns.bankOpen then A_Admin.FireEvent("BANKFRAME_CLOSED") end
  A_Admin.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", Enum.PlayerInteractionType.Merchant)
  for _, f in ipairs({ TradeFrame, MailFrame, AuctionHouseFrame, CharacterFrame, ProfessionsFrame }) do
    if f and f:IsShown() then
      if HideUIPanel then HideUIPanel(f) end
      f:Hide()
    end
  end
  K.CloseBag()
  StaticPopup_Hide("SHELFCONTROL_MOVE")
  StaticPopup_Hide("SHELFCONTROL_FORGET")
  -- the windows of other characters, the bank away, the game's menu (the portrait's)
  if ns.Alts then
    local altBag, altBank, unseen = ns.Alts.Windows()
    if altBag then altBag:Close() end
    if altBank then altBank:Close() end
    if unseen then unseen:Hide() end
  end
  if Menu and Menu.GetManager then
    local m = Menu.GetManager()
    if m and m.CloseMenus then m:CloseMenus() end
  end
  ns.SettingsKit.CloseMenu()
  if ns.bag and ns.bag.searchBox:GetText() ~= "" then K.Type(ns.bag.searchBox, "") end
  K.Run()                 -- what the case before left for the next frame is done with
  SC_SIM.Restore()
  local db, cdb = ShelfControlDB, ShelfControlCharDB
  for _, t in ipairs({ db.rules, db.pos, db.locked, db.collapsed, db.folded, db.settings, db.profiles, cdb.pins }) do Wipe(t) end
  db.profileSeq, cdb.currencies = nil, nil
  -- no other character, this one's bank never seen
  local Snap = ns.Snapshot
  for key in pairs(db.chars or {}) do Snap.Forget(key) end
  local me = Snap.Get(Snap.Me())
  if me then me.bank, me.bankAt = {}, nil end
  ns.UseProfile(ns.STANDARD)
  K.OpenBag()
  return ns.bag
end

-- Other characters of the account, as the add-on wrote them when the player was last on them
-- (Game\Snapshot.lua): Jaina, a mage of level 42 seen two hours ago, with this character's bags (every
-- third slot empty with «sparse») and three of its first item in her bank three days ago (bank = false: a
-- bank never seen); Brann, a hunter of level 60 seen yesterday, his bank never seen. Their keys.
K.JAINA, K.BRANN = "Jaina-SimulatedRealm", "Brann-SimulatedRealm"
local function Copy(t)
  if type(t) ~= "table" then return t end
  local c = {}
  for k, v in pairs(t) do c[k] = Copy(v) end
  return c
end
-- The first item of this character's backpack as written, and its id.
function K.FirstItem()
  local Snap = K.NS().Snapshot
  local b = Snap.Get(Snap.Me()).bags[0]
  for slot = 1, b.size do
    if type(b[slot]) == "table" then return b[slot], b[slot].id end
  end
end
function K.AltJaina(bank, sparse)
  local Snap = K.NS().Snapshot
  local mine = Snap.Get(Snap.Me())
  local _, id = K.FirstItem()
  local c = { name = "Jaina", class = "MAGE", faction = "Alliance", level = 42, money = 1234500,
              bags = Copy(mine.bags), keys = Copy(mine.keys), bagsAt = time() - 2 * 3600 - 60 }
  if sparse then
    for _, b in pairs(c.bags) do
      for slot = 3, b.size, 3 do b[slot] = false end
    end
  end
  if bank ~= false then
    c.bank = { [5] = { size = 4, family = 0, [1] = { id = id, n = 3 }, [2] = false, [3] = false, [4] = false } }
    c.bankAt = time() - 3 * 86400 - 60
  end
  Snap.Forget(K.JAINA)        -- (drops what was counted of the one before)
  ShelfControlDB.chars[K.JAINA] = c
  return c
end
function K.AltBrann()
  local Snap = K.NS().Snapshot
  Snap.Forget(K.BRANN)
  local c = { name = "Brann", class = "HUNTER", faction = "Alliance", level = 60, money = 98765432,
              bags = { [0] = { size = 16, family = 0 } }, bagsAt = time() - 26 * 3600 }
  for slot = 1, 16 do c.bags[0][slot] = false end
  ShelfControlDB.chars[K.BRANN] = c
  return c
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

-- A plain cell of a window (a gap, a reserve) that fn(data) picks.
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

-- An item (or, with part, that many of its stack - the game's Shift-click) taken onto the cursor from a
-- slot, and the frames after it: the game tells that the slot is locked, the windows show it.
function K.Hold(bag, slot, part)
  if part then C_Container.SplitContainerItem(bag, slot, part) else C_Container.PickupContainerItem(bag, slot) end
  A_Admin.FireEvent("ITEM_LOCK_CHANGED", bag, slot)
  K.Run(2 * FRAME)
end

-- The mouse let go over a frame of a window with an item on the cursor, as the game would take it: the
-- frame of the window that lies above everything while an item of the other window is carried gets the
-- drop if it is shown; else the frame itself - an item button does what the game's does (puts the item
-- into its slot), anything else runs its own drop. Then the game's events of a move and the frames after.
function K.DropOn(win, frame)
  local catcher = win.catcher
  A_Admin.SetMouseOverFrame(frame)
  if catcher and catcher:IsVisible() and catcher:IsMouseEnabled() then
    catcher:GetScript("OnReceiveDrag")(catcher)
  elseif IsItemButton(frame) then
    C_Container.PickupContainerItem(frame:GetParent():GetID(), frame:GetID())
  else
    frame:GetScript("OnReceiveDrag")(frame)
  end
  A_Admin.SetMouseOverFrame(nil)
  for _, e in ipairs({ "ITEM_LOCK_CHANGED", "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED" }) do A_Admin.FireEvent(e) end
  K.Run(3 * FRAME)
end

-- Layout lint: what a player would see as broken in a window, found from the frames themselves (the
-- simulator measures text for real). K.Lint(root, allow) gives a list of lines "<kind> <where>: <detail>":
--   overlap   two buttons of the window cover each other (not one inside the other)
--   outside   a frame sticks out of its parent by more than a pixel
--   truncated a text is cut ("...") by its box (IsTruncated) by more than a pixel
--   wide      a one-line text is wider than its box
--   textout   a text sticks out of the frame it belongs to
--   offscreen a frame or a text is (partly) off the screen
--   covered   a frame that takes the mouse lies above the middle of a button (a click would not reach it)
--   textunder a shown frame that is not the text's own (nor an ancestor of it) and stands higher (strata,
--             level) draws a texture or a text of its own over the middle of a text
-- A frame over the whole window (the veil behind a question) is left out of overlap, covered and textunder.
-- <where> is the path of keys from the root (Bag.searchBox, Bag.labels[3].text); allow = a list of Lua
-- patterns of whole lines that are as designed.
local function Rect(r)
  local l, b, w, h = r:GetRect()
  if not l or not w then return nil end
  local s = (r.GetEffectiveScale and r:GetEffectiveScale()) or r:GetParent():GetEffectiveScale()
  return { l * s, b * s, (l + w) * s, (b + h) * s }
end
local function Overlap(a, b)
  return math.min(a[3], b[3]) - math.max(a[1], b[1]) > 1 and math.min(a[4], b[4]) - math.max(a[2], b[2]) > 1
end
local function Sticks(inner, outer)
  return inner[1] < outer[1] - 1 or inner[3] > outer[3] + 1 or inner[2] < outer[2] - 1 or inner[4] > outer[4] + 1
end
local function IsAncestor(a, f)
  local p = f:GetParent()
  while p do
    if p == a then return true end
    p = p:GetParent()
  end
  return false
end
local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local function Depth(f) return (STRATA[f:GetFrameStrata()] or 0) * 100000 + f:GetFrameLevel() end

-- The name of one step: the key of the parent's table that holds the object, or of an array in it.
local function Step(obj, parent)
  if type(parent) == "table" then
    for k, v in pairs(parent) do
      if v == obj and type(k) == "string" then return "." .. k end
    end
    for k, v in pairs(parent) do
      if type(k) == "string" and type(v) == "table" and v ~= obj and not v.GetObjectType then
        for i, x in ipairs(v) do
          if x == obj then return "." .. k .. "[" .. i .. "]" end
        end
      end
    end
  end
  local name = obj.GetName and obj:GetName()
  if name then return nil, name end
  local kind = obj:GetObjectType()
  if parent and kind ~= "FontString" and kind ~= "Texture" then
    for i, c in ipairs({ parent:GetChildren() }) do
      if c == obj then return "[" .. kind .. " " .. i .. "]" end
    end
  end
  return "[" .. kind .. "]"
end
-- The window object (ns.windows) whose frame is root: the frames it keeps (self.pinsFrame) get its key.
local function Owner(root)
  local ns = K.NS()
  for _, w in ipairs(ns and ns.windows or {}) do
    if w.frame == root then return w end
  end
end
function K.Path(obj, root, owner)
  local parts, cur = {}, obj
  while cur and cur ~= root do
    local key
    for k, v in pairs(owner or {}) do
      if type(k) == "string" then
        if v == cur then key = "." .. k break end
        if type(v) == "table" and not v.GetObjectType then
          for i, x in ipairs(v) do
            if x == cur then key = "." .. k .. "[" .. i .. "]" break end
          end
          if key then break end
        end
      end
    end
    if key then
      table.insert(parts, 1, key)
      cur = root
      break
    end
    local parent = cur:GetParent()
    local step, name = Step(cur, parent)
    if name then
      table.insert(parts, 1, (name:gsub("^ShelfControl", "")))
      break
    end
    table.insert(parts, 1, step)
    cur = parent
  end
  if cur == root then table.insert(parts, 1, ((root:GetName() or "root"):gsub("^ShelfControl", ""))) end
  return table.concat(parts)
end

local function Short(text)
  text = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n", " ")
  if #text > 40 then text = text:sub(1, 37) .. "..." end
  return text
end

function K.Lint(root, allow)
  local found, seen = {}, {}
  local owner = Owner(root)
  local function Note(kind, obj, detail)
    local where = K.Path(obj, root, owner)
    local key = kind .. " " .. where
    local line = key .. ": " .. detail
    for _, p in ipairs(allow or {}) do
      if line:find(p) then return end
    end
    if seen[key] then return end
    seen[key] = true
    found[#found + 1] = line
  end
  local screen = Rect(UIParent)
  local whole = Rect(root)
  local frames, buttons, mice, veils, texts = {}, {}, {}, {}, {}
  -- a scroll frame clips what it holds: a frame not wholly in view there is not checked
  local function Clipped(f)
    local r, p = nil, f:GetParent()
    while p do
      if p:IsObjectType("ScrollFrame") then
        r = r or Rect(f)
        local pr = Rect(p)
        if r and pr and Sticks(r, pr) then return true end
      end
      p = p:GetParent()
    end
  end
  K.Walk(root, function(f)
    if f:IsVisible() and not Clipped(f) then
      frames[#frames + 1] = f
      -- a veil (a frame over the whole window that takes the mouse, as behind a question) shuts the window on purpose
      local r = Rect(f)
      -- so does a sheet over a part of it that says so itself (Settings\Picker.lua: a click picks, not uses)
      local veil = f ~= root and f:IsMouseEnabled() and r and whole and (f.veil or not Sticks(whole, r))
      if veil then veils[#veils + 1] = f end
      if f:IsObjectType("Button") and not veil then buttons[#buttons + 1] = f end
      if f:IsMouseEnabled() and not veil then mice[#mice + 1] = f end
    end
  end)
  for _, f in ipairs(frames) do
    local r = Rect(f)
    if r then
      if Sticks(r, screen) then Note("offscreen", f, "frame off the screen") end
      local p = f:GetParent()
      if f ~= root and p and p ~= UIParent then
        local pr = Rect(p)
        if pr and Sticks(r, pr) then
          Note("outside", f, string.format("sticks out of its parent by %.0f/%.0f/%.0f/%.0f (left/right/bottom/top)",
            math.max(0, pr[1] - r[1]), math.max(0, r[3] - pr[3]), math.max(0, pr[2] - r[2]), math.max(0, r[4] - pr[4])))
        end
      end
      for _, t in ipairs({ f:GetRegions() }) do
        if t:IsObjectType("FontString") and t:IsVisible() and (t:GetText() or "") ~= "" then
          local text = Short(t:GetText())
          local tr = Rect(t)
          local w, sw = t:GetWidth(), t:GetStringWidth()
          -- a text with one anchor follows its text in the game; the simulator's box may lag it by a part of a pixel
          local said = true
          -- the simulator calls every text it wrapped cut; wrapped onto lines its box holds is not cut
          local wrapped = t.CanWordWrap and t:CanWordWrap() and (t:GetNumLines() or 1) > 1
            and t:GetStringHeight() <= t:GetHeight() + 1
          if t.IsTruncated and t:IsTruncated() and sw > w + 1 and not wrapped then
            Note("truncated", t, string.format("'%s' cut (text %.0f, box %.0f)", text, sw, w))
          elseif w > 0 and sw > w + 1 and not (t.CanWordWrap and t:CanWordWrap() and (t:GetNumLines() or 1) > 1) then
            Note("wide", t, string.format("'%s' %.0f wider than its box %.0f", text, sw, w))
          else
            said = false
          end
          if tr then
            if Sticks(tr, screen) then Note("offscreen", t, "'" .. text .. "' off the screen") end
            if not said and Sticks(tr, r) then Note("textout", t, "'" .. text .. "' sticks out of its frame") end
            texts[#texts + 1] = { t = t, f = f, r = tr, text = text }
          end
        end
      end
    end
  end
  for i = 1, #buttons do
    local a = buttons[i]
    local ra = Rect(a)
    for j = i + 1, #buttons do
      local b = buttons[j]
      local rb = Rect(b)
      if ra and rb and Overlap(ra, rb) and not IsAncestor(a, b) and not IsAncestor(b, a) then
        Note("overlap", a, "covers " .. K.Path(b, root, owner))
      end
    end
  end
  local function Shut(b)
    for _, v in ipairs(veils) do
      if Depth(v) > Depth(b) and not IsAncestor(v, b) then return true end
    end
  end
  for _, b in ipairs(buttons) do
    local rb = Rect(b)
    if rb and not Shut(b) then
      local x, y = (rb[1] + rb[3]) / 2, (rb[2] + rb[4]) / 2
      local depth = Depth(b)
      for _, m in ipairs(mice) do
        if m ~= b and not IsAncestor(m, b) and not IsAncestor(b, m) and Depth(m) > depth then
          local rm = Rect(m)
          if rm and x > rm[1] and x < rm[3] and y > rm[2] and y < rm[4] then
            Note("covered", b, "under " .. K.Path(m, root, owner))
            break
          end
        end
      end
    end
  end
  local function Inside(x, y, r) return x > r[1] and x < r[3] and y > r[2] and y < r[4] end
  -- a frame hides what is under it only where it draws: a border round the window draws only its edges
  local function Draws(m, x, y)
    for _, g in ipairs({ m:GetRegions() }) do
      if g:IsVisible() and (g:GetAlpha() or 1) > 0 then
        local gr = Rect(g)
        if gr and Inside(x, y, gr) then return true end
      end
    end
  end
  for _, x in ipairs(texts) do
    local cx, cy = (x.r[1] + x.r[3]) / 2, (x.r[2] + x.r[4]) / 2
    local depth = Depth(x.f)
    for _, m in ipairs(frames) do
      if m ~= x.f and not IsAncestor(m, x.f) and not Shut(x.f) and Depth(m) > depth then
        local rm = Rect(m)
        if rm and Inside(cx, cy, rm) and Draws(m, cx, cy) then
          Note("textunder", x.t, "'" .. x.text .. "' under " .. K.Path(m, root, owner))
          break
        end
      end
    end
  end
  return found
end

-- The add-on's windows on screen now (named ShelfControl*, children of UIParent).
function K.ShownWindows()
  local list = {}
  for _, f in ipairs({ UIParent:GetChildren() }) do
    local name = f:GetName()
    if name and name:find("^ShelfControl") and f:IsVisible() then list[#list + 1] = f end
  end
  table.sort(list, function(a, b) return a:GetName() < b:GetName() end)
  return list
end

-- What a layout is allowed to do on purpose ("<kind> <where>" patterns for K.Lint), for the case
-- 15_layout.lua and tools\sim-lint.ps1 alike. Each line says why.
K.LINT_ALLOW = {
  -- the game's held-bag border hangs below the window (UI/Style.lua St.Window: BOTTOMRIGHT -1, -4)
  "^outside %a+%.border:",
  -- «Pinned» is written in the rail left of its strip, the pin's ring of «Shelves» stands there too
  -- (UI/Window.lua: pinLabel at -PIN_LABEL_W, pinIcon TOPRIGHT to the strip's TOPLEFT)
  "^textout %a+%.pinLabel:",
  "^outside %a+%.pinIcon:",
  -- the buttons of a settings column stand under the column (Settings/Pages.lua: nav.buttons)
  "^outside Settings%.nav%.buttons%[%d+%]:",
  -- a slider's value is written to the right of the slider
  "^textout Settings%..-%.slider%.value:",
  -- a scroll child is as tall as what it holds, the scroll frame shows a part of it
  "^outside Settings%.scroll%.ScrollChild:",
  -- «Shelves» with the key held: the name tag of a group lies over its first items and is cut to their
  -- width (UI/WindowDraw.lua PlaceLabel)
  "^overlap .*: covers %a+%.labels%[%d+%]$",
  "^overlap %a+%.labels%[%d+%]: covers",
  "^truncated %a+%.labels%[%d+%]%.tagText:",
  -- the strip of bag slots and the strip of keys stand above the window on purpose (Features/Bag.lua
  -- bagSlots: BOTTOMRIGHT to the window's TOPRIGHT; Features/Keyring.lua: TOPLEFT of the keys button);
  -- what such a strip covers is caught by overlap, covered and textunder
  "^outside Bag%.bagSlots:",
  "^outside Keys:",
  -- the window's border (NineSlice HeldBagLayout, UI/Style.lua) draws big edge textures that are clear
  -- but for the rim: the lint sees their boxes, not their pixels
  "^textunder .* under %a+%.border$",
  -- the same for the rim of a panel (UI/Style.lua St.Panel: a backdrop with an edge and no middle)
  "^textunder Live%.crumb: .* under Live%.edge$",
  "^textunder Live%.status: .* under Live%.edge$",   -- the status line, like the path: the panel's border runs round it
  -- the question «Отменить изменения» stands over the dimmed rows of the panel, its veil takes their clicks
  -- (Settings/LivePanel.lua: ask)
  "^overlap Live%.scroll%..* covers Live%.ask%.box",
  -- hovering a bag kind dims the other items with a see-through veil (UI/Window.lua overlay.dim,
  -- black at 0.72), their counts stay readable
  "^textunder .* under %a+%.pool%[%d+%]%.overlay$",
  -- the player accepted it on 2026-12-08: the strip of keys covers the bag's title, nobody uses the keyring
  "^textunder Bag%.top%[FontString%]: 'Inventory' under Keys$",
  "^textunder Bag%.top%[FontString%]: 'Инвентарь' under Keys$",
}

-- Where the scenes put the bag: as the player keeps it in the game, away from the top of the screen, so
-- the strip of bag slots (56 high, 4 above the window) fits above it. The add-on's default place
-- (BOTTOMRIGHT -80, 110) with the full stand bag (1052 high on the 1200 high screen of the simulator and of
-- the player's game) puts its top at 1162, and the strip is pressed down onto the title bar; that is
-- the case 16_top_edge.lua.
K.SCENE_BAG_POS = { point = "BOTTOMRIGHT", x = -80, y = 40 }

-- The start of a scene run by the tools (before the scene's own lines).
function K.SceneStart()
  local p = K.SCENE_BAG_POS
  ShelfControlDB.pos.bag = { point = p.point, x = p.x, y = p.y }
  local ns = K.NS()
  if ns.bag and ns.bag.frame:IsShown() then ns.bag:RestorePosition() end
end

-- The end of a scene run by tools\sim.ps1 -Shot, sim-lint.ps1 and sim-errors.ps1: everything the tool
-- reads back, as one error (the simulator keeps errors and drops print), one "SC| " line each:
-- "scene ok" or "scene error <message>", the add-ons loaded, the rectangle of each window on screen (from
-- the top left, in parts of the screen), and with opts.lint what K.Lint finds in each window.
function K.SceneEnd(ok, err, opts)
  opts = opts or {}
  local out = {}
  out[#out + 1] = ok and "SC| scene ok" or ("SC| scene error " .. tostring(err):gsub("\n", " | "))
  local loaded = {}
  for _, n in ipairs(opts.addons or {}) do loaded[#loaded + 1] = n .. "=" .. tostring(C_AddOns.IsAddOnLoaded(n)) end
  out[#out + 1] = "SC| loaded " .. table.concat(loaded, " ")
  -- the add-on's own errors: ns.Safe (Core/Core.lua) catches them and only writes them to chat
  local ns = SlashCmdList.SHELFCONTROL and K.NS()
  local pats = {}
  for _, loc in pairs(ns and ns.LOCALES or {}) do
    if loc.CHAT_ERROR then
      pats[#pats + 1] = loc.CHAT_ERROR:gsub("[%(%)%.%%%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%%%s", "(.-)") .. "$"
    end
  end
  for _, text in ipairs(SC_SIM.chat or {}) do
    for _, p in ipairs(pats) do
      local label, err = text:match(p)
      if label then
        out[#out + 1] = "SC| adderr " .. (err:gsub("\n", " | ")) .. " [ns.Safe: " .. label .. "]"
        break
      end
    end
  end
  if opts.lint then K.Run(0.1) end
  local uw, uh, us = UIParent:GetWidth(), UIParent:GetHeight(), UIParent:GetEffectiveScale()
  local shown = K.ShownWindows()
  local extra = {}
  for i = 1, 4 do
    local p = _G["StaticPopup" .. i]
    if p and p:IsVisible() then extra[#extra + 1] = p end
  end
  if GameTooltip:IsVisible() then extra[#extra + 1] = GameTooltip end
  -- the game's own menu (the characters of the portrait)
  local menus = _G.Menu and _G.Menu.GetManager and _G.Menu.GetManager()
  local open = menus and menus:GetOpenMenu()
  if open and open:IsVisible() then extra[#extra + 1] = open end
  for _, catcher in ipairs({ UIParent:GetChildren() }) do
    for _, f in ipairs({ catcher:GetChildren() }) do
      if f.catcher == catcher and f.rows and f:IsVisible() then extra[#extra + 1] = f end
    end
  end
  for _, f in ipairs(shown) do extra[#extra + 1] = f end
  for _, f in ipairs(extra) do
    -- the window with what of it is shown outside it (the strip of bag slots above the bag)
    local x0, y0, x1, y1
    K.Walk(f, function(c)
      local l, b, w, h = c:GetRect()
      if l and w > 0 and h > 0 and c:IsVisible() then
        local s = c:GetEffectiveScale() / us
        x0, y0 = math.min(x0 or 1e9, l * s), math.min(y0 or 1e9, b * s)
        x1, y1 = math.max(x1 or -1e9, (l + w) * s), math.max(y1 or -1e9, (b + h) * s)
      end
    end)
    if x0 then
      out[#out + 1] = string.format("SC| rect %s %.4f %.4f %.4f %.4f", f:GetName() or "menu",
        x0 / uw, 1 - y1 / uh, x1 / uw, 1 - y0 / uh)
    end
  end
  if opts.lint then
    for _, f in ipairs(shown) do
      for _, line in ipairs(K.Lint(f, K.LINT_ALLOW)) do out[#out + 1] = "SC| lint " .. line end
    end
  end
  error(table.concat(out, "\n"), 0)
end
