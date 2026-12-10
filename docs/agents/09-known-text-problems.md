<!-- Part of "Working on this add-on". Index: ../../AGENTS.md -->
## Known problems of texts and settings (open)

Found on 2026-12-10 by one pass over the stand pictures and `Locales\ruRU.lua` against
[the text rules](02-texts-and-what-the-windows-show.md). Seen on the stand only, not in the game. The
maintainer's decision: they are not fixed one by one; they go into the next rework of the settings.
Whoever does that rework takes this list as input and deletes each line it closes. Pictures:
`docs\design\text-problems\` (not in git).

One thing, several names (rule 4)

1. Stacks in one cell: `BTN_MERGE` "Группировка одинаковых предметов" / "Group identical items",
   `OPT_MERGE` "Объединять одинаковые предметы" / "Merge identical items", the CurseForge page
   "Группировать одинаковые предметы". "Группировка" also reads as something about groups.
2. Free space, in Russian: "ячеек" (`SLOTS`, window title), "Свободные места" (`FREE_SLOTS`, tooltip),
   "Свободные ячейки" (`LIVE_PART_FREE`), "клетка" (`OPT_SPACING_TIP`), "Пусто" (`EMPTY`).
3. "Закрепить", in Russian: `BTN_LOCK` "Закрепить окно" locks the window, `PINNED` "Закреплённое" is the
   strip of items. English has two words (lock, pinned).
4. The window is "Инвентарь" in its title (`BAG_TITLE`) and "сумка" in every setting and on the page.

Labels and places

5. `EMPTY` "Пусто" in the bank and in another character's bag stands at the left edge, its cell with the
   number at the right edge: it reads as "this window is empty" (`bank-swap.png`, `alts-bag.png`).
6. `OPT_MARKS` "Где кончается группа" has the value `OPT_MARKS_TINT` "Подложка": the answer does not fit
   the question (`live-layout.png`).
7. `OPT_NUMBERS` "Все числа" with `OPT_NUM_NAME_H` "Строка названия" and `OPT_NUM_TAG_H` "Ярлык
   названия": not clear whose numbers, nor how a row differs from a tag.
8. A group's page shows the heading "Отдельные предметы" with nothing under it (rule 13, `live-group.png`).
9. The first page of the settings has two headings and a sentence over one list: "Все части", "Щёлкни по
   части сумки или выбери её ниже.", "Части сумки" (`live-root.png`).

Texts that point to the wrong place (rule 7)

10. `MOVE_ALL_DONE` says "вкладка «Группы»"; the tabs are "Сумка" and "Банк", "Группы" is a part in the list.
11. The CurseForge page says "Настройки → Вид" / "Settings → Appearance"; the list of parts has no such
    entry.
12. The section `sec.sell` "Хлам" / "Junk" holds the group "На аукцион".

Shown to the player, meant for us

13. `CHAT_HELP` and the CurseForge page list `/shelf perf` and `/shelf debug`.

Small

14. `LIVE_OPTIONS_NOTE` "Настройки открываются прямо на сумке." is a candidate for removal (rule 10).
15. Two-sentence tooltips: `OPT_VIEW_TIP`, `OPT_ALT_TAGS_TIP`, `OPT_SPACING_TIP` (rule 9).
16. " - " and " — " are mixed in the Russian texts.
17. The CurseForge page has one slogan sentence ("Это твоя сумка, и как её сортировать, решаешь ты.") and
    developer details (protected buttons, the `Themes` folder).
18. To check in the game: the characters' menu is see-through on the stand, the strip label and the
    search box show through it (`alts-menu.png`).
19. A question, not a defect: the bank swap mode puts a round gold button into every group, about 30 on
    two windows (`bank-swap.png`).
