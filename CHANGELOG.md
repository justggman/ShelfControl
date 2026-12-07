# Changelog

## 0.8.0

- Compact layout (Bag → Look, off at first): sections no longer start on a row of their own. The next one goes on in the same row, the section's name stands before its first group, a collapsed section is its name alone and "Empty" closes the last row. The window gets lower, which helps on laptop screens. In this layout the vendor button lives only on the toolbar.

## 0.7.5

- Stacks of one item merge again after the mailbox or the auction house: the add-on checks whether a hand-over window is on screen instead of waiting for close events that do not come when walking away.
- The lock in the footer is a crisp padlock (gold when locked) instead of the dark QuestSharing icon.
- `/shelf debug` writes the live grouping state to chat.

## 0.7.4

- The bag opened in a fight shows its items even when it was not opened since the login: it is laid out as the fight begins.

## 0.7.3

- An item of the type «Quest» goes to «Quest items» while a quest in the log asks for it (its name in the quest's objectives), and to «Miscellaneous» after.
- With QuestieDB installed, also the items its data names for the quests in the log: the item a quest hands out, and the ones it needs besides its objectives. Without it, only the objectives count.

## 0.7.2

- Stacks of one item are one cell again after the bank: closing the bank window no longer waits for the game to say the bank closed.
- «Quest items» holds only what the game marks for a quest. Items of the type «Quest» without that mark, and grey items without a price, go to «Miscellaneous».
- An item that starts a quest shows «!», as in the game's own bag.
- The section «Sell» is called «Junk».

## 0.7.1

First public version.
