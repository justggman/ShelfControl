<!-- Part of "Working on this add-on". Index: ../../AGENTS.md -->
## Rules that do not bend

1. **No code from EllesmereUI or Baganator.** Both are "all rights reserved" (Baganator also forbids AI
   use). Reading them to learn how the game's API behaves is fine; copying or adapting their code is not.
   Art is the game's own; no EllesmereUI media is used. Our code is MIT. Only the theme made for
   EllesmereUI (`Themes\`) reads two things of an installed EllesmereUI (its font, the currencies ticked
   in its bag), and only while that theme is chosen; nothing may need it.
2. **The look is WoW Forever's own style.** The windows are drawn with the game's art and fonts; no
   other add-on or author is credited for the look, and nothing names the add-on's own authors. What a
   window is drawn with comes from a theme (`Themes\`, one file each, picked in the settings). A theme
   made for another add-on is the only file that names that add-on; elsewhere only the file's line in the
   `.toc`, rule 1, the list of bag add-ons this one gives way to (`ns.CONFLICTS`), the README's install
   step and the stand's fake of it name it.
3. **Item cells are the game's secure buttons** (`ContainerFrameItemButtonTemplate`), so a click does
   what the game does, also in combat. They are **created only out of combat** (a button made in a
   fight taints the use of an item) and kept warm in a pool; made ones are moved, bound to another slot,
   shown or hidden at any time, in a fight too. Only a layout that needs more buttons than the pool has
   waits for `PLAYER_REGEN_ENABLED` (`ns.AfterCombat`). A global function of the
   game is never replaced: it is hooked with `hooksecurefunc`, and the game's own windows are parked
   under a hidden parent instead of being hidden.
4. **Every text the player sees is a key in both `Locales\enUS.lua` and `Locales\ruRU.lua`.** No text in
   the code, except each language's own name and each theme's name (in its file). The stand fails when
   a key is missing in one of them or is not used.
5. **Saved keys are stable.** Group and section ids (`potions`, `sell`...), setting keys and the layout of
   `ShelfControlDB` are in players' saved files: rename nothing; when a meaning changes, convert the old
   value in `ns.InitDB`.
6. **The settings stay simple.** A setting is one switch, slider or list that a player understands
   without a manual, named with the plain words players use for it. No rule editors, no expressions, no
   priorities to tune. A feature without a proven benefit is removed, not hidden behind a switch.
7. **Opening the bag costs nothing a player notices.** Nothing slow runs when the bag opens or an item
   changes: no tooltip scans, no waiting for the server, no work per item that grows with the settings.
   `/shelf perf` says what the last layout cost; the stand keeps the pure part under a limit.
8. **Nothing is published by an agent.** No tag, release, CurseForge upload or page text without the
   maintainer's word. Secrets are never printed.
9. **A window says nothing of its own under the pointer until the player's key is held.** The key is the
   setting `modKey` (Alt or Ctrl, `ns.ModDown()`). Without it: an item shows the game's tooltip and
   nothing else, a button that is only an icon shows its name, labels, headers and plain cells show
   nothing. A section header says nothing with the key either (the maintainer asked twice to remove
   that tooltip, not to hide it). With it: the add-on's lines in tooltips, and the extra actions (right click opens
   the menu of an item: its group; a click on a group label moves the group). A new extra goes under the key, never on a bare
   click or a bare hover. Shift is not offered: the game's own Shift+click on an item would act too.
   One exception, the maintainer's (2026-12-10, a player did not find the move under the key): the swap
   cell after each group while the bank is open moves the group on a bare click and names its group
   without the key - it is a button that is only an icon and stands only for that. It can be turned off.
