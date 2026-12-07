<!-- Part of "Working on this add-on". Index: ../../AGENTS.md -->
## Code style

- A file starts with a comment that says what it is for and what it relies on. Comments say why, not what.
- One job per file; when a file grows a second job, it gets a file of its own in the same layer.
- Shared things live in `ns` under a clear name; locals for everything else. The only globals are the
  frames' names (prefix `ShelfControl`), the saved variables and the slash command.
- A function of the game that some client may lack is checked before it is called; an event handler or
  a click runs through `ns.Safe`, so that an error is written to chat once instead of vanishing.
- A refusal is said where the game says its own (`ns.Fail`, the red line); a result goes to chat (`ns.Print`).
