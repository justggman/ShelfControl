-- The layout of every window on screen (SC_KIT.Lint): buttons that overlap, a frame out of its parent, cut
-- or too wide text, something off screen, a mouse-catching frame over a button. What a layout does on purpose
-- is in SC_KIT.LINT_ALLOW with its reason. The same lint over the pictures' scenes: tools\sim-lint.ps1.
local K = SC_KIT
local ns = K.NS()

-- The findings on every window of the add-on on screen, as one line for the failure.
local function Findings()
  K.Run(0.2)
  local all, names = {}, {}
  for _, win in ipairs(K.ShownWindows()) do
    names[#names + 1] = win:GetName()
    for _, line in ipairs(K.Lint(win, K.LINT_ALLOW)) do all[#all + 1] = line end
  end
  assertTrue(#names > 0)
  if #all > 0 then
    local more = #all > 3 and ("; ... " .. (#all - 3) .. " more: sim-lint.ps1") or ""
    error(#all .. " in " .. table.concat(names, ", ") .. ": " .. table.concat(all, "; ", 1, math.min(3, #all)) .. more, 0)
  end
end

test("the bag as it opens", function()
  K.Reset()
  Findings()
end)

test("the bag in the view «Shelves», a section collapsed", function()
  K.Reset()
  K.CloseBag()
  ShelfControlDB.settings.view = "shelves"
  ShelfControlDB.collapsed.bag = { quest = true }
  K.OpenBag()
  Findings()
end)

test("the bank with the bag beside it", function()
  K.Reset()
  A_Admin.FireEvent("BANKFRAME_OPENED")
  Findings()
  A_Admin.FireEvent("BANKFRAME_CLOSED")
end)

test("the bag opened by the mailbox", function()
  K.Reset()
  K.CloseBag()
  A_Admin.OpenMailbox()
  K.Run(0.1)
  assertTrue(ShelfControlBag:IsShown())
  Findings()
  A_Admin.CloseMailbox()
end)

for _, page in ipairs({ "look", "bag", "bank", "groups", "profiles" }) do
  test("the settings window on the page «" .. page .. "»", function()
    K.Reset()
    ns.OpenSettings(page)
    Findings()
  end)
end

-- The settings on the bag itself: the panel is 336 wide inside. The other language (a window takes its texts
-- when it is built) is linted over the scenes live-*-en.
for _, part in ipairs({ "", "window", "special", "layout" }) do
  test("the bag's own settings, " .. (part == "" and "the list of parts" or "the part «" .. part .. "»"), function()
    K.Reset()
    ns.Live.Enter()
    if part ~= "" then ns.Live.Pick(part) end
    local ok, err = pcall(Findings)
    ns.Live.Leave()
    if not ok then error(err, 0) end
  end)
end
