# Build 0.1.0c.R3 report

**Branch:** `prototype/0.1.0c.R3`  
**Version:** 0.1.0c.R3, protocol 13

## What changed

- The shipping container grid is 15 by 56. The panel is a tall column with readable icons and vertical scrolling.
- Opening the bank keeps the bank session active, so Iris, the systems bank page, and the new bank vault can deposit and withdraw. The bank grid is 8 by 48 and uses the same long scrolling column as the shipping container.
- A bank vault stands beside Iris. Using it opens the personal bank.
- A standing character holds its predicted pose when a small network correction arrives, which stops the model from vibrating in place.
- Held tools follow the right arm and stay 90 degrees off the forearm. The grip sits in the fist. Firearms aim along the character's forward direction, and the pistol and rifle grip is the rear handle, seated in the palm.
- The character visual drops so the soles meet foundations and the ground. Town NPCs stand on that same ground with the same sole drop.
- The settlement pad, cabin floor, and factory floor sit with their tops on the walk surface, so crafting machines and other ground objects rest on the visible floor.

## Export

- `dist/0.1.0c.R3/IndustriusNature.exe`
- `dist/0.1.0c.R3/IndustriusNatureServer.exe`
