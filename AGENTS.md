# Working on this add-on

Release — `tools\release.ps1`, only after the maintainer said yes to the version ([Releases](docs/agents/08-releases.md)).

For people and coding agents who change Shelf Control. This file is the index: read it before the first
edit, then only the part of `docs/agents/` you need (search the folder with `rg`, do not open
everything). What the player sees is described in [README.md](README.md). New material goes into its own
file in `docs/agents/` with one line here; keep this file short.

## What it is

A bag and bank window for **WoW Forever** (interface 16001). It needs no other add-on. Plain Lua 5.1,
no libraries. One window shows everything at once in small labelled groups; while it is open nothing
changes its place.

## Tools

Run from this folder; a `.ps1` as `powershell -ExecutionPolicy Bypass -File <script>`. Command → what it
does → what it prints.

- `tools\release.ps1` → checks, deploy, tag, push of `main` and the tag, waits for the Release run → last
  line `RESULT <word>: ...` with an exit code. `-DryRun` only checks and builds a test package;
  `-Status [-Version X.Y.Z]` where a release stands; `-ManualUpload` only on the maintainer's word while
  Actions is down.
- `tools\test.ps1` → the rules and texts in real Lua 5.1 → failed checks and the totals (`-All` every check).
- `tools\check.ps1` → everything at once: rules, cases, lint and errors of every scene → only what failed
  (≤40 lines) and one `check ok|FAILED: ...` line, exit 1 on any failure; `-With <add-ons>` as below.
- `tools\sim.ps1` → the windows in wow-ui-sim → failed cases and the totals; `-Case 07` some cases;
  `-With EllesmereUI,ForeverPlusPlus [-WithFrom <copy>]` beside the player's add-ons (not read while the
  game runs); `-Shot <scene> [-Wide] [-Out <png>]` a picture cut to the windows, exit 1 on a broken
  scene or an error not in `tests\sim\errors-baseline.txt`.
- `tools\sim-lint.ps1 [-Scene <name>]` → layout lint of the scenes' windows (overlaps, out of parent, cut
  text, off screen, text under a frame) → findings by scene; allowed on purpose: `SC_KIT.LINT_ALLOW` in `tests\sim\stand\Kit.lua`. Scenes put the bag
  lower, as the player keeps it (`SC_KIT.SCENE_BAG_POS`); the bag at the top of the screen: case 16.
- `tools\sim-errors.ps1 [-Scene <name>] [-With ...]` → Lua errors of the scenes (ns.Safe's caught ones too)
  → new errors by add-on, known ones counted against `tests\sim\errors-baseline.txt`.
- `tools\deploy.ps1` → both stands, then a copy into the game (refuses while it runs) → `deployed ...
  (N files, mismatches: M)`.
- `python tools\audit_groups.py <tables dir> --lang ruRU --cache <items.db>` → the group rules over every
  item → per item class and subclass: groups, counts, example names.
- `python tools\build_item_types.py`, `build_item_uses.py`, `build_profession_reagents.py` → the `Data\`
  files again from the game's tables ([Where to change what](docs/agents/05-where-to-change-what.md)).
- `tools\release_pack.py` → the package and the CurseForge upload for `release.ps1 -ManualUpload`; not
  run by hand.

## Parts

- [Rules that do not bend](docs/agents/01-rules-that-do-not-bend.md) - 4 KB
- [Texts and what the windows show](docs/agents/02-texts-and-what-the-windows-show.md) - 3 KB
- [Product decisions (ask the maintainer before changing)](docs/agents/03-product-decisions-ask-the-maintainer-bef.md) - 5 KB
- [Layers](docs/agents/04-layers.md) - 5 KB
- [Where to change what](docs/agents/05-where-to-change-what.md) - 4 KB
- [Checking a change](docs/agents/06-checking-a-change.md) - 3 KB
- [Code style](docs/agents/07-code-style.md) - 1 KB
- [Releases](docs/agents/08-releases.md) - 2 KB
- [Known problems of texts and settings (open, input for the settings rework)](docs/agents/09-known-text-problems.md) - 3 KB
