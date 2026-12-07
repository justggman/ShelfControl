<!-- Part of "Working on this add-on". Index: ../../AGENTS.md -->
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
16. Nothing moves or animates unless the movement explains an action.
17. A setting is in one place of the window, not two.
18. Parts are told apart by space and a heading, not by a box around everything. One accent colour; no
    glow, no coloured shadows, no emoji instead of icons.
