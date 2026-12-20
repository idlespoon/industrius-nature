# Build 0.1.0a.R3 confirmed defects

**Date:** 2026-12-20  
**Branch:** `prototype/0.1.0a-animation`  
**HEAD at audit:** `aa220dc`  
**Checkpoint:** `checkpoint/pre-0.1.0a.R3`

These defects were confirmed from the R2 code, the R2 report, and the playtest screenshots supplied with this milestone. Fixes are not claimed here.

## Stance controls

- C and Z already use edge-triggered toggles, but the transitions are incomplete. Crouch plus Z becomes prone, and prone plus C becomes crouch, only as a side effect of the current branch logic.
- Standing clearance is checked only when leaving a lowered stance for standing. Prone to crouch does not check crouch clearance.
- The standing clearance capsule sits on the floor plane, so a nearby floor or prop contact can reject a valid stand-up.
- Sprint forces standing even when the player is crouched or prone.

## Stance animation

- Crouch and crawl blend only idle against forward movement.
- Backward crouch and crawl clips exist in Universal Animation Library and are unused.
- Remote players do not replicate velocity, so crouch and crawl movement can stay on the idle pose for other clients.

## Inventory

- `grid_view.gd` shrinks the icon rectangle to leave a quantity strip. Quantity therefore reduces icon size.
- The drag preview uses a different inset and does not draw quantity, so a dragged icon changes apparent size.
- Icons keep aspect ratio, but rotation is not drawn.
- Same-inventory merge exists in `InventoryGrid.move_or_merge`. The offline bag-to-container path still calls `transfer_to`, which refuses an occupied compatible stack.
- Wood Plank currently uses `Icon_Wood_LP.png`, a log. The installed pack has no single-plank icon. `Icon_Wall_Wood_Horizontal_LP.png` shows wooden boards and is the closest honest match.

## Crafting UI

- Recipes are text buttons plus a `Needs name have/need` line.
- Ingredient icons, available counts, and missing counts are not shown as compact blocks.
- Availability is mostly color-free text, and the recipe list is hard to scan.

## Equipment and NPCs

- Held items are placed with a one-time world transform on the right-hand attachment. Offsets are position-only.
- Scavenger facing uses `atan2(x, z)`. With the Quaternius body already rotated 180 degrees, that yaw points the model opposite the movement direction.
- Wildlife still uses a rotated capsule mesh. Kenney prototype animal meshes exist locally and are not used.

## Baseline tests

All unit suites passed. Character, inventory, production, persistence, construction, and most network probes passed. `run_distribution_net_probe.gd` failed twice with `That character is already connected` on reconnect after the first client was killed.
