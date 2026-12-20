## Texts and what the windows show

The maintainer's rule: no filler. These rules come from write-ups on what makes an interface read as
machine-made; the stands cannot check them, so check every new text and control against them.

Texts and names

1. A text that would fit any product is replaced by a concrete one: verbs, numbers, the thing's name.
2. A button is named by what it does ("Delete the group"), not "OK" or "Yes".
3. A label is understood without its tooltip: it names what the player sees in the bag ("\"+\" cell at the end
   of each group", not "Reserve cell"). A noun where that is enough, a verb where the noun alone does not say
   what happens ("Show every free slot"); where it is ambiguous it has the unit or the format.
4. One thing has one name in every window (a group is a "group" everywhere).
5. No exclamation marks, greetings or jokes. No advertising words, no claim that cannot be checked.
6. Sentence case; no full stop on a short label; no "Tip:" or "Note:" in front of a text.
7. A text never promises what the add-on does not do.

Tooltips and explanations

8. A tooltip that retells its label is deleted. One that stays tells something new: what a click does,
   how this differs from the control next to it, the unit, a consequence.
9. One plain sentence. An explanation under a control says only what the value is for.
10. Try to remove the text: if everything is still clear, it stays removed. A paragraph becomes a
    sentence, a sentence becomes a label.
11. An error says what to fix. An idle control says why it is idle (`offTip`).
12. A question before an action names the thing and what happens to it, and its button repeats the
    action. Only an action that cannot be undone, or that costs the player his own work, asks first.

What is on screen

13. An empty list says in one sentence what will be here and how to put it here.
14. An icon, a dot, a number or a mark is there only when it reports something real.
15. One main action per page; the rest are quiet (the reset buttons at the bottom of the settings).
16. Nothing moves or animates unless it answers the player's action or marks an event he has to notice
    (a new item, the group he has just changed).
17. A setting is in one place of the window, not two.
18. Parts are told apart by space and a heading, not by a box around everything. One accent colour; no
    glow, no coloured shadows, no emoji instead of icons.

The window is in a game

19. The window covers the game: a border, a padding or a caption stays only if the window reads worse
    without it.
20. The game's colours are taken (item quality, red "cannot", gold money, yellow quest, the glow of a
    ready button): they get no meaning of ours and are not used as decoration.
21. The usual state is silent: a mark, a colour, a highlight or a chat line appears when something
    changed or is wrong, never to say that all is well.
22. The add-on never speaks first: no chat line at login, no window on the first run, no "what's new".
23. A mockup is drawn with the game's frames, font and sizes; what the game will not draw (rounded
    corners, shadows, a tooltip on hover where the game has none) is not in the mockup.

### Localization

Player-facing text uses keys shared by `Locales/enUS.lua` and `Locales/ruRU.lua`.
Language self-names and theme names live with their definitions. The test stand checks
for missing translations, placeholder counts and unused keys.

### Pointer behavior

Ordinary hover shows the game tooltip for items and names for icon-only buttons.
Labels, plain cells and section headers normally stay silent. A section header has
no tooltip even while the modifier is held.

`modKey` selects Alt or Ctrl. Shift conflicted with the game's item click.
`ns.ModDown()` exposes extra tooltip lines, the item menu on right-click and group
moves on a label click. The optional bank swap button works without a modifier
because players missed the shortcut. Its hover label names the group.
