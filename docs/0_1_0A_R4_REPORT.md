# Build 0.1.0a.R4 report

**Date:** 2026-12-20  
**Branch:** `prototype/0.1.0a-animation`  
**HEAD before this build:** `921be86` — build-0.1.0a.R3  
**Checkpoint:** `checkpoint/pre-0.1.0a.R4`  
**Protocol:** 12  
**Engine:** Godot 4.8 Forward+

The R4 commit is the commit that adds this report. Its hash is recorded after that commit is created.

## Confirmed root causes

These were recorded in `docs/0_1_0A_R4_DEFECTS.md` before gameplay edits.

- Crouch exit compared a local stand request against a stale replicated stance. Client prediction did not keep the wish it had just sent. Standing clearance used one lifted capsule, and a blocked stand showed no message. Jumping changed the body position, which is why a failed stand could succeed after a jump.
- `Movement.step` used one acceleration value of 78 for start, stop, air control, and turning. A 0.05 s step changed speed by 3.9 m/s. The predicting client also simulated a stale wish.
- Dressed slopes and cabin stairs used axis-aligned boxes. The visible wedge was not the collision surface. `floor_max_angle` was the engine default and was not the cause.
- `CabinDoorL` and `FactoryDoorL` were doorway meshes with a full wall box. The opening was solid. Constructed doorways already used posts and a lintel.
- The Esc menu used fixed coordinates and did not scroll. A later export check found the panel still grew to its content height, so it could extend past the window even after the first layout pass.
- Chat printed the sender peer id. Nameplates fell back to the peer id when `display_name` was empty.
- Right-click used the same quick-transfer path as Shift or Ctrl. There was no one-item placement and no quantity dialog.
- Held items were placed from mesh extremes plus a small offset. The firearm, axe, and pickaxe did not stay on the hand grip.
- Harvest swings started before tool, range, and resource checks. A rejected harvest still played the clip and gave no reason.
- Gather and interact clips counted down on their own. Harvest rewards and container open happened before the clip finished, so walking away did not cancel them.
- F9 was unbound. Crafting and building always consumed materials. There was no server development cheat flag.

## Corrected defects

- C toggles crouch. A blocked stand or crouch keeps the current stance and shows `Not enough room to stand` or `Not enough room to crouch`. The player is not forced to jump.
- Ground acceleration is 32, ground deceleration is 42, air control is 12, and turning uses 48. Walk, jog, sprint, crouch, and prone speeds stay 3.6, 5.8, 9.6, 2.5, and 1.3. Server movement and client prediction use the same `Movement.step`. The predicting client stores the local wish.
- Slopes and stairs use wedge collision that rises with the mesh. `floor_max_angle` is 45 degrees and `floor_snap_length` is 0.2. The dedicated course is `scenes/world/ramp_test.tscn`, with ramps at 15, 25, 35, 45, and 55 degrees. The supported walk limit is 45 degrees. The 55 degree ramp stays solid and is above that limit.
- Map doorways use post and lintel collision. Wall posts still block. A constructed door clears collision while open and restores it while closed.
- The Esc menu fills the viewport, stays centered, and caps its panel to the visible area. Extra content scrolls. F3 toggles the optional debug overlay. The persistent control list stays hidden until F3.
- Chat, nameplates, and the hint line use the server character name. Empty or `peer_` identities show `Player`. Peer ids remain internal.
- Right-click while holding a stack places one item. Shift plus right-click opens a quantity dialog. X split is unchanged. The server validates quantity, destination, stack limits, and duplicate request ids.
- Firearm, blade, axe, and pickaxe holds are rebuilt from the right-hand bone every frame. Each item has an attachment profile with bone, position, rotation, scale, and an optional secondary hand name.
- Harvest checks tool, resource, range, and availability before the clip starts. A rejected harvest plays no gather clip, spends no resource durability, and awards nothing. The client may show the reason immediately. The server remains authoritative.
- Pickaxe and axe harvesting now runs as a timed action. The gather clip loops, a progress bar is shown, and movement stays locked until the timer finishes. Container interaction can still be cancelled by moving. Attack, shoot, reload, and punch are not cancelled by movement.
- F9 free craft and free build require `--dev-cheats`, development authentication, a non-template process, and a loopback sender. The mode is off by default. Placement, collision, ownership, and persistence still run. Release client builds ignore the flag.

## Remaining defects

- The firearm grip sits at the right hand, and the barrel points forward. The mesh still overlaps the shorts in the idle and side captures.
- The firearm profile names `hand_l`, and the left hand is not driven to that target.
- Blade, axe, and pickaxe handles sit at the hand. The held blade can still cross the shorts while standing.
- At 960x540, 1280x720, and 1920x1080 the menu panel stays inside the window. Apply, Resume, and Quit can sit below the first view and need the scrollbar.
- The menu preview figure is small.
- Harvesting has no separate resource-permission list beyond the interacting player.
- Harvesting does not consume tool durability in this build, so a rejected harvest cannot spend it.
- Climbing stays disabled.
- The first movement network probe in the final regression pass failed with both players gone. An immediate rerun passed. The same timing failure happened earlier in this build.
- A second computer on another network was not tested.
- Existing `dist\0.1.0a.1R2\persist` saves were left in place.
- Sky3D, classes, quests, interiors, vehicles, new recipes, and new combat were not started.

## Files modified

- `README.md`
- `docs/0_1_0A_R4_DEFECTS.md`
- `docs/0_1_0A_R4_REPORT.md`
- `docs/HOSTING.md`
- `docs/SECURITY_0_0_8.md`
- selected `docs/0_1_0a_r4` screenshots
- `game/build_info.gd`
- `game/collision_shapes.gd`
- `net/construction.gd`
- `net/movement.gd`
- `net/persistence/persist_service.gd`
- `net/production_manager.gd`
- `net/session.gd`
- `scenes/build/building_piece.gd`
- `scenes/interact/storage_container.gd`
- `scenes/player/character_preview.gd`
- `scenes/player/character_visual.gd`
- `scenes/player/chat_overlay.gd`
- `scenes/player/in_game_menu.gd`
- `scenes/player/player.gd`
- `scenes/ui/grid_view.gd`
- `scenes/ui/hud.gd`
- `scenes/ui/inventory_panel.gd`
- `scenes/world/map_builder.gd`
- `scenes/world/ramp_test.gd`
- `scenes/world/ramp_test.tscn`
- `scenes/world/resource_node.gd`
- `tests/capture_r4_menu.gd`
- `tests/capture_r4_visuals.gd`
- `tests/run_character_net_probe.gd`
- `tests/run_distribution_tests.gd`
- `tests/run_r3_tests.gd`
- `tests/run_r4_tests.gd`

`/dist`, temporary audit probes, raw asset packs, and unrelated local leftovers stay out of Git.

## Automated tests

All of these exited 0 in the final regression pass:

- `tests/run_tests.gd`
- `tests/run_character_tests.gd`
- `tests/run_r3_tests.gd`
- `tests/run_r4_tests.gd`
- `tests/run_inventory_acceptance.gd`
- `tests/run_survival_tests.gd`
- `tests/run_persist_tests.gd`
- `tests/run_icon_tests.gd`
- `tests/run_inventory_ui_tests.gd`
- `tests/run_production_tests.gd`
- `tests/run_distribution_tests.gd`
- `tests/run_construction_tests.gd`

`tests/run_r4_tests.gd` covers crouch exit, blocked standing clearance, prone to crouch to stand, movement acceleration and deceleration, ramp rise, doorway opening and post, door collision, menu bounds at 960x540, 1280x720, and 1920x1080, chat names, stack split, one-item transfer, merge, unique-item rejection, duplicate request rejection, attachment profiles, invalid harvest, gather interruption, and cheat authorization.

The character network probe previously required `peer_` display names. It now fails if a replicated name still contains `peer_`. Unnamed development probe peers replicate an empty display name, and the player-facing fallback is `Player`.

## Multiplayer tests

These exited 0:

- `tests/run_character_net_probe.gd`
- `tests/run_stance_net_probe.gd` — `OK stance=2 locomotion=6`
- `tests/run_inventory_net_probe.gd`
- `tests/run_net_probe.gd` — rerun `OK seen=2 max_present=2 disconnects=1 present=1 moved_gone=1.85 moved_remaining=0.68`
- `tests/run_persist_reconnect_probe.gd`
- `tests/run_production_net_probe.gd`
- `tests/run_distribution_net_probe.gd`
- `tests/run_construction_net_probe.gd`

A source session on port 7812 spawned Morgan and Riley. Nameplates showed those names. Chat showed `Morgan: hello from morgan`. C crouched Morgan, and a second C stood him up. Riley's client showed the crouch.

## Collision validation

- A downward ray on the ramp course hits a surface that rises from the low end to the high end.
- A driven walk on the 25 degree ramp climbed and continued onto the ground past the ramp.
- A ray through `CabinDoorL` is clear. A ray through the post is blocked.
- Open door collision layer is 0. Closed door collision layer is 1.
- The maximum documented walkable slope is 45 degrees.

The live two-client session did not walk a ramp or a doorway. Those paths are covered by the collision tests and the ramp walk probe.

## Animation results

Inspected holds:

- `docs/0_1_0a_r4/basic_firearm.png`
- `docs/0_1_0a_r4/basic_firearm_side.png`
- `docs/0_1_0a_r4/basic_melee.png`
- `docs/0_1_0a_r4/primitive_axe.png`
- `docs/0_1_0a_r4/primitive_pickaxe.png`

The axe and pickaxe handles meet the right hand. The blade handle meets the right hand. The firearm stays with the hand and still overlaps the shorts. Invalid harvest does not start a gather clip. A started harvest keeps its clip and pending reward while the timer runs. Combat clips stay active when movement starts.

## Inventory splitting results

The automated split checks passed:

- 20 wood splits into 10 and 10.
- One item leaves the remaining stack.
- A single placed item merges into a compatible stack.
- Unique axes do not merge.
- One wood moves from storage and the combined wood total stays 40.
- A saved split quantity restores.

The live session did not open the inventory and split a stack by hand.

## Chat identity results

- Editor chat showed `Morgan: hello from morgan`.
- Nameplates showed `Morgan` and `Riley`.
- The exported server spawned character `morgan` and character `riley`.
- The exported Morgan window showed the nameplate `Morgan`.
- Chat lookup returns `Morgan` for a named player and `Player` when the name is missing. It does not print the peer id.

Reconnect name persistence is covered by the existing persistence reconnect probe and the stored character display name. The live session did not disconnect and reconnect a named player by hand.

## Development cheat security results

- Cheats stay disabled without `--dev-cheats`.
- Cheats stay disabled without development authentication.
- Template builds reject cheats.
- A public `--server` command line does not enable cheats.
- A cheat request is accepted only from a loopback sender while the server flag is on.
- Free craft and free build skip material cost only after that server check. Placement validation stays in place.
- The exported server was started without `--dev-cheats`. Pressing F9 on the exported client produced no cheat log line.

## Export results

Windows client and dedicated server exports both exited 0:

- `dist/windows_client/IndustriusNature.exe` — 208271400 bytes
- `dist/windows_server/IndustriusNatureServer.exe` — 208271448 bytes

The export log still reports non-PCM WAV import errors. Those errors were already present. Both executables were produced.

The exported server listened on UDP 7816 and printed `Build 0.1.0a.R4 protocol 12`. Exported clients Morgan and Riley both spawned. A second exported server on UDP 7817 spawned Morgan again. C crouched that character, and the next C stood him up.

Inspected exported menu captures:

- `docs/0_1_0a_r4/export_menu_960.png`
- `docs/0_1_0a_r4/export_menu_1280.png`
- `docs/0_1_0a_r4/export_menu_1920.png`
- `docs/0_1_0a_r4/export_menu_fixed_scrolled.png`
- `docs/0_1_0a_r4/menu_window_960x540.png`
- `docs/0_1_0a_r4/menu_window_960x540_scrolled.png`
- `docs/0_1_0a_r4/menu_window_1280x720.png`
- `docs/0_1_0a_r4/menu_window_1920x1080.png`

The first exported menu pass still extended past the window. The panel is now capped to the viewport. On the exported client the menu stayed inside 960x540, 1280x720, and a 1920-wide window. Scrolling the exported menu reached Quit.

## Screenshots

Play and export captures used for this report are under `docs/0_1_0a_r4/`.

- `play_morgan_crouch.png` and `play_morgan_stand.png`
- `play_morgan_menu.png`
- `play_morgan_menu_scrolled.png`, which also shows the chat line
- `export_client.png` and `export_client_riley.png`
- `export_final_crouch.png` and `export_final_stand.png`

## Known limitations

- Live inspection covered crouch exit, names, chat, the Esc menu, and the exported two-client join. Ramp walking, doorway walking, inventory splitting, harvest rejection text, and movement interruption were checked by automated tests and probes.
- The movement probe can fail if the remaining client quits before the server records the remaining walk. The passing rerun is the result recorded above.
- Debug builds still print Godot audio import errors for non-PCM WAV files.
- Protocol 12 clients cannot join a protocol 11 server.

## Playtest follow-up

A later pass on the same build identity fixed the issues found in the first R4 playtest.

- Harvest no longer restarts its clip every frame. A valid pickaxe or axe harvest lasts 2.4 seconds, loops the gather clip, shows a progress bar, and ignores movement until it completes.
- The dog mesh faces -X. It is rotated so the head points along Godot forward, and walk and run clips play while the animal moves.
- Shift-click no longer sends a stack to the last container after that container was closed. The server session ends when storage closes. A shift-click with no open container leaves the stack in the bag and shows a message.
- Inventory controls are listed on the panel. Rotate, split, drop one, drop stack, transfer, and sort work from the selected or hovered item. Q drops one. Shift+Q drops the stack.
- The Esc menu now has Character, Graphics, Audio, Gameplay, and Controls sections. Resume and Quit stay in the footer.

`tests/run_r4_tests.gd` passed after these changes, including harvest lock, drop-one, closed-container transfer, dog facing, and menu bounds. The local regression scripts passed. The movement probe failed once with both clients gone, then passed on rerun.

## Recommended next steps

- Finish the firearm hold so the grip clears the shorts, and drive the left hand to the named secondary target.
- Walk the ramp course and both example doorways in a two-client session.
- Split and merge a stack by hand in the bag and in shared storage.
- Keep Sky3D and RPG progression stopped until this stabilization build is accepted.
