# Build 0.1.0a.R3 report

**Date:** 2026-12-20  
**Branch:** `prototype/0.1.0a-animation`  
**HEAD before this build:** `aa220dc` — build-0.1.0a.1-r2  
**Checkpoint:** `checkpoint/pre-0.1.0a.R3`  
**Protocol:** 11  
**Engine:** Godot 4.8 Forward+

The R3 commit is the commit that adds this report. Its hash is recorded in the handoff after the commit is created.

## Confirmed defects

These were confirmed from the R2 playtest, the R2 report, and the R3 code audit in `docs/0_1_0A_R3_DEFECTS.md`.

- Crouch and prone could not be left reliably. Clearance was checked only for standing, and the standing capsule could catch the floor.
- Sprint forced standing even under a ceiling.
- Crouch and crawl animation used idle and forward clips only. Backward and strafe clips were unused. Remote players had no replicated velocity, so crouch and crawl movement could stay idle.
- Inventory icons were inset to leave a quantity strip, and the drag preview used a different inset.
- Quantity labels competed with artwork.
- Dropping a compatible stack onto another stack did not merge on the offline bag-to-container path.
- Wood Plank used a log icon.
- Crafting recipes were text buttons with a `Needs` line and no ingredient icons.
- Held weapons used a one-time hand transform. The sword was gripped on the thin end.
- Scavengers faced opposite their movement. Wildlife rendered as a capsule or an untextured mesh and faced sideways.

## Corrected defects

- C toggles crouch. Z toggles prone. The same key returns to the previous stance. Crouch plus Z enters prone. Prone plus C enters crouch. A blocked transition keeps the current stance.
- Clearance lifts the test capsule 0.06 m and rejects any taller stance that does not fit. Sprint stands only when standing fits.
- Crouch and crawl BlendSpace2D clips include forward, backward, left, and right. Remote crouch and crawl movement is inferred from position change.
- One `ItemIconRenderer` draws inventory, storage, station, and drag icons. Transparent padding is cropped before aspect-preserving fit. Quantity overlays the bottom-right corner and does not shrink the icon.
- Compatible stacks merge through `InventoryGrid.move_or_merge` and `transfer_at`, including the offline container path. The server still validates and applies the transaction.
- Wood Plank keeps id `wood_plank`, size 3x1, and max stack 10. Its icon is `Icon_Wall_Wood_Horizontal_LP.png`, the closest installed board image. The pack has no single-plank icon.
- Recipe cards show the output icon, name, quantity, duration, station, level, and Ready, Missing, or Locked text. Ingredient blocks show the icon plus Have, Need, and Missing from `RecipeRegistry` and the station input.
- Attachment profiles name the Quaternius `hand_r` bone and local offsets. The sword grip uses the thicker handle end. Axe, pickaxe, and firearm stay in the right hand while standing and crouching.
- Scavenger yaw uses `atan2(-x, -z)`. Wildlife loads the Kenney Prototype Kit `animal-dog` model, applies the colormap, and faces the movement direction.

## Remaining limitations

- Climbing stays disabled.
- Wood stack limit remains the catalog value 30, not 50.
- Copper Wire still outputs 3 wire from 1 copper ingot in 4 seconds. The recipe card shows those registry values.
- The installed icon pack has no single wood plank. The board-wall icon is a stand-in.
- Some icons are diagonal, so the visible art does not fill a rectangular footprint even after padding is cropped.
- Trade offers are still text lists. Trade item grids were not a separate renderer.
- Packaged servers keep development tokens disabled. Export probe checks used `--allow-dev-auth` only on the isolated test server.
- A second computer on another network was not tested.
- Existing `dist\0.1.0a.1R2\persist` saves were left in place.
- Sky3D, day and night, classes, quests, and instanced locations were not started.

## Modified files

- `.gitignore`
- `README.md`
- `assets/ui/icons/icon_manifest.json`
- `docs/0_1_0A_R3_DEFECTS.md`
- `docs/0_1_0A_R3_REPORT.md`
- `docs/0_1_0a_r3/*.png`
- `docs/COPILOT_HANDOFF.md`
- `docs/HOSTING.md`
- `docs/SECURITY_0_0_8.md`
- `docs/distribution/LICENSES.txt`
- `docs/distribution/README.txt`
- `docs/distribution/SERVER_README.txt`
- `docs/distribution/start_server.bat`
- `export_presets.cfg`
- `game/animation_registry.gd`
- `game/build_info.gd`
- `scenes/enemies/enemy.gd`
- `scenes/player/character_visual.gd`
- `scenes/player/player.gd`
- `scenes/ui/grid_view.gd`
- `scenes/ui/item_icon_renderer.gd`
- `scenes/ui/production_panel.gd`
- `scenes/ui/ui_capture.gd`
- `tests/capture_r3_visuals.gd`
- `tests/run_character_tests.gd`
- `tests/run_distribution_net_probe.gd`
- `tests/run_distribution_tests.gd`
- `tests/run_r3_tests.gd`

Raw Quaternius packs, wildlife runtime copies, icon PNGs, and `/dist` stay out of Git.

## Automated tests

All of these exited 0:

- `tests/run_tests.gd`
- `tests/run_character_tests.gd`
- `tests/run_r3_tests.gd`
- `tests/run_inventory_acceptance.gd`
- `tests/run_survival_tests.gd`
- `tests/run_persist_tests.gd`
- `tests/run_icon_tests.gd`
- `tests/run_inventory_ui_tests.gd`
- `tests/run_production_tests.gd`
- `tests/run_distribution_tests.gd`
- `tests/run_construction_tests.gd`

`tests/run_r3_tests.gd` covers crouch and prone toggles, crouch and prone movement, stance clearance, icon rectangles, padding crop, quantity format, drag rectangle equality, wood plank icon, full merge, partial merge, invalid merge, rotated merge, repeated merge, storage merge, station merge, persistence, recipe ingredients, recipe card labels, blade grip, scavenger facing, wildlife body, pursuit, and attack.

## Multiplayer tests

Editor network probes all exited 0:

- character probe
- stance probe: `OK stance=2 locomotion=6`
- inventory probe
- movement probe
- persistence reconnect probe
- production probe
- distribution probe, including reconnect
- construction probe

## Inventory rendering

Inspected screenshots:

- `docs/0_1_0a_r3/inventory_960x540.png`
- `docs/0_1_0a_r3/inventory_1280x720.png`
- `docs/0_1_0a_r3/inventory_1920x1080.png`
- `docs/0_1_0a_r3/storage_inventory.png`
- `docs/0_1_0a_r3/inventory_drag_preview.png`

At 1280x720, ration packs show `x2`, scrap shows `x3`, and ammo shows `x18` in the bottom-right corner. Unique tools have no quantity label. The dragged pickaxe keeps the same footprint and a green placement highlight. Storage uses the same icon scale as the bag.

## Stack merging

`tests/run_r3_tests.gd` passed full merge to the wood limit of 30, partial merge with a remainder, rejection of unique tools, rejection of a repeated merge, rotated wood merge, storage merge, and station partial merge. Persistence restored the merged quantity.

## Crafting UI

Inspected screenshots:

- `docs/0_1_0a_r3/production_960x540.png`
- `docs/0_1_0a_r3/production_1280x720.png`
- `docs/0_1_0a_r3/production_1920x1080.png`
- `docs/0_1_0a_r3/workbench_recipes.png`

Furnace cards show Charcoal x1, Concrete x2, and Copper Ingot x1 with ingredient icons and Have, Need, and Missing counts. The workbench card shows Copper Wire x3, 4 seconds, workbench, level 1, and copper ingot Have 0, Need 1, Missing 1. The queue line stays visible. Missing is written in text as well as the amber border.

## Equipment attachments

Inspected screenshots:

- `docs/0_1_0a_r3/equipped_blade_side.png`
- `docs/0_1_0a_r3/equipped_firearm_side.png`
- `docs/0_1_0a_r3/equipped_axe_side.png`
- `docs/0_1_0a_r3/equipped_pickaxe.png`
- `docs/0_1_0a_r3/equipped_axe_crouch.png`
- `docs/0_1_0a_r3/equipped_weapon.png`

The blade is held by the orange handle, with the pale blade pointing down and forward. The firearm points forward. The axe and pickaxe stay in the right hand. The crouched character keeps the axe in the hand.

## NPC models and animation

Inspected screenshots:

- `docs/0_1_0a_r3/npc_scavenger.png`
- `docs/0_1_0a_r3/npc_wildlife.png`

The scavenger faces the camera while moving toward -Z and uses a run pose. The wildlife dog faces the camera, shows the Kenney colormap, and is no longer a capsule. Character tests confirmed scavenger pursuit and an attack that reduced player health.

## Export

Godot export presets `Windows Client` and `Windows Server` succeeded. Export logs still include the existing non-PCM WAV import errors. The binaries were copied to `C:\Users\Michael\AppData\Local\Temp\IndustriusNature_R3_ExportTest` and launched from that directory.

Export directory:

- `D:\Program Files (x86)\Grok\Projects\IN\dist\IndustriusNature_0.1.0a.R3_Client`
- `D:\Program Files (x86)\Grok\Projects\IN\dist\IndustriusNature_0.1.0a.R3_Server`

Actual filenames:

- `IndustriusNature.exe`
- `IndustriusNatureServer.exe`
- `README.txt`
- `LICENSES.txt`
- `start_server.bat` in the server folder

Package sizes:

- Client folder: 208,249,980 bytes. `IndustriusNature.exe` is 208,246,432 bytes.
- Server folder: 208,249,160 bytes. `IndustriusNatureServer.exe` is 208,246,480 bytes.

The exported client contains `quaternius_runtime`, `animal-dog`, pistol icons, and the wood board icon. It does not contain `sky_3d` or `GD-Sync`.

Clean-directory export checks:

- Dedicated server listened on UDP 7788 and printed `Build 0.1.0a.R3 protocol 11`.
- Two named clients joined.
- The same profile reconnected with `save=true`.
- Stance watch reported `OK stance=2 locomotion=6`.
- Inventory probe reported pickup, deposit, withdraw, race, and disconnect success.
- Production probe reported charcoal and generator completion for two clients.
- A windowed exported client opened with title `Industrius Nature`.
- Exported UI capture showed inventory icons, storage, workbench recipes, and the equipped blade.

`/dist` is gitignored. Existing R2 player saves were not overwritten.

## Manual playtest checklist

- [x] Crouch toggles with C
- [x] Prone toggles with Z
- [x] Crouch and prone movement clips are registered
- [x] Inventory icons use one renderer
- [x] Quantity overlays the icon
- [x] Drag preview keeps the footprint
- [x] Compatible stacks merge in tests
- [x] Recipe cards show registry ingredients
- [x] Blade, firearm, axe, and pickaxe stay in the right hand
- [x] Scavenger faces its movement direction
- [x] Wildlife uses the dog model and faces forward
- [x] Editor multiplayer probes passed
- [x] Exported client and server launched
- [x] Two exported clients connected and reconnected
- [ ] Second computer on another network
- [ ] Owner playtest of the exported build
