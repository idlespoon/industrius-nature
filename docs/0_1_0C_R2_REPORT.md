# Build 0.1.0c.R2 report

**Branch:** `prototype/0.1.0c.R2`  
**Version:** 0.1.0c.R2, protocol 13

## What changed

- The Industrial Outpost completes when the buildings and the project chest supplies are both done. The reward dialog grants 40 XP when Accept is pressed, then the completed quest leaves the on-screen tracker and the quest menu. The server rechecks completion after chest transfers, world load, and join. Username and the 4-digit number stay in separate login fields.
- Wooden and reinforced doors seat in the doorway opening, on the floor and under the lintel. Opening swings the door on a hinge and clears the passage.
- Storage crates hold 10 by 6 squares. Industrial containers hold 12 by 12. The project chest holds 12 by 12. The shipping container grid fits the panel width and scrolls vertically when the rows need it.
- Iris and the bank page open a 16 by 24 bank grid beside the bag. The bank grid scrolls.
- Online players reserve a username with exact spelling and a 4-digit number, shown as `idlespoon #7447`. A blank number receives a free reservation. Structure inspect shows that public name.
- The experience bar and the level-up threshold use the same cost. A filled level 1 bar advances to level 2, and a saved character whose experience already covers the next level is leveled when the character loads.
- Opening the bag during a harvest keeps the gather swing and the harvest bar visible. The bag slides aside and the camera frames the character until the harvest finishes.
- Disconnecting returns to the menu and keeps the current window size, position, and maximized state.

## Export

- `dist/0.1.0c.R2/IndustriusNature.exe`
- `dist/0.1.0c.R2/IndustriusNatureServer.exe`
