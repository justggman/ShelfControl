## Checking a change

Two stands, fastest first. They need Windows PowerShell and Python with
[lupa](https://pypi.org/project/lupa/) (`-Python <python.exe>` if it is not in `..\..\.venv`).

```powershell
powershell -ExecutionPolicy Bypass -File tools\test.ps1
```

The rules in `Logic\`, `Core\DB.lua` and `Game\Scan.lua` in real Lua 5.1, no game (`tests\run_test.py`,
`tests\harness.lua`). Also checks the texts: every key in both languages, every key used.

```powershell
powershell -ExecutionPolicy Bypass -File tools\sim.ps1
```

The windows on the game's own templates in [wow-ui-sim](https://github.com/Osso/wow-ui-sim) (its
Forever build), with a fixed bag content and no other add-on (`tests\sim\cases`, the stand
`tests\sim\stand`; a case about what a theme takes from another add-on puts that add-on in place with a
helper of `tests\sim\stand\Stub.lua`). The settings are checked twice: what the pages hold, told to a
builder that only keeps the rows (`12_settings_pages.lua`), and the window itself, used as a player uses
it (`13_settings_window.lua`). Skipped when the simulator is not installed.

The simulator has templates the game has not (its UI is a newer client's). The stand makes a frame from
one of those fail as the game does (`SC_SIM.GAME_LACKS` in `Stub.lua`); when the game reports
«Couldn't find inherited node», add that template there. An item cell is always
`ContainerFrameItemButtonTemplate` (`ns.ItemButton`; `ns.DisplayItemButton` for a cell that only shows).

A temporary `.lua` written for `wow-sim` by hand must be UTF-8 without a BOM.
`lua-errors` swallows `print`; to see text a script prints, run it through `run-tests`.

A picture of a scene (`tests\sim\scenes\<scene>.lua`), to look at a change of the look; `-Wide` gives
the whole screen:

```powershell
powershell -ExecutionPolicy Bypass -File tools\sim.ps1 -Shot bag -Out C:\some\bag.png
powershell -ExecutionPolicy Bypass -File tools\sim.ps1 -Shot live-groups -Out C:\some\groups.png
```

The group rules over every item of the game, after any change of `G.ClassGroup` or the data files:

```powershell
python tools\audit_groups.py <tables dir> --lang ruRU --cache <items.db>
```

It prints, for every item class and subclass, the groups its items go to, with counts and example names
(`--group misc` lists everything that reaches one group; `--cache` adds the items the server sends and
the tables do not hold). Read the lines that changed, and ask of each: would a player look for this item
in this group?

**The stands are not the game.** The simulator draws the title band and the bottom corners of the
window border differently (the corners stand inside the window there; in the game the border is whole),
its stand has no icons for an item named by id, and a case "in combat" checks what the add-on holds
back, not what the game would refuse. In a report say what passed on which stand and state plainly that
the change was not tried in the game until someone did. Add a case when you add behaviour; do not grow
the stands for their own sake.

`tools\deploy.ps1` copies the add-on into a local WoW Forever after both stands pass. It refuses
while the game runs, and removes from the add-on's folder in the game every file the `.toc` does not list.

### Performance and checks

Opening a bag and updating items are latency-sensitive. The design avoids tooltip
scans, waiting for server responses and repeated work proportional to the number of
settings on these paths. `/shelf perf` reports the latest layout cost. The benchmark
in `tests/run_test.py` measures grouping and layout separately from in-game rendering.

`tools/check.ps1` combines the stand, simulator cases, layout lint and scene error checks.
`tools/sim-lint.ps1` reports overlap, clipping and layout bounds. Its intentional
exceptions are in `SC_KIT.LINT_ALLOW`. `tools/sim-errors.ps1` compares errors against
`tests/sim/errors-baseline.txt`. Both accept `-Scene` to narrow the check.
`tools/sim.ps1 -Case 07` selects a case file. `-With` adds installed add-ons to a run,
and `-WithFrom` selects a separate copy.
