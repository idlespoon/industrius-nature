# Build 0.1.0a.R4 confirmed defects

**Date:** 2026-12-20  
**Branch:** `prototype/0.1.0a-animation`  
**HEAD:** `921be86` — build-0.1.0a.R3  
**Checkpoint:** `checkpoint/pre-0.1.0a.R4`

These causes were recorded before gameplay edits. Baseline unit suites exited 0.

## Crouch exit

On open ground, a crouched player at the spawn lane can stand. A headless physics pass changed stance from crouch to stand, restored capsule height 1.8, and set locomotion to idle. The remaining stand-up failure is not a permanent open-ground lock.

Confirmed problems that still block a reliable stand:

- `_resolved_stance` treats the replicated `stance` as the current stance. A local stand request can be compared against a stale replicated value.
- Client prediction does not store the local wish. `submit_input` is `call_remote`, and `_wish` is assigned only inside that RPC. The predicting client therefore simulates with a stale wish while the server simulates the real input.
- Standing clearance uses one capsule lifted 0.06 m. Beside `CabinStairs` and `CabinWallE`, the player was not on the floor and the standing query hit both bodies. A blocked stand currently keeps the crouch and shows no message.
- Jumping changes the body position, which is why a failed stand can succeed after a jump.

## Movement

`Movement.step` moves horizontal velocity toward the desired velocity with one `ACCEL` of 78 for acceleration, deceleration, air control, and turning. One 0.05 s step changes speed by 3.9 m/s, so jog speed is reached almost immediately and a stop is equally abrupt.

Client prediction calls the same `Movement.step`, but the predicting client does not apply the wish it just sent. Server authority and client prediction are therefore not using the same inputs.

Locomotion speed checks use the post-step velocity. The stand blend space uses a fixed gait value, not the current speed, so acceleration can show a full walk cycle before the body reaches that speed.

## Slopes and stairs

`MapBuilder.solid_model` gives every dressed prop an axis-aligned `BoxShape3D` sized to `box_size`. `Slope1` uses `cliff_blockSlope_rock.glb` fitted into a 3.2 x 1.4 x 3.2 box. A ray at y=0.4 hits the front face of that box. The visible wedge is not the collision surface.

`CabinStairs` uses the same full-box collision, size 1.6 x 1.6 x 2.4. The constructed `stairs` piece keeps the default full box of size 2 x 1.2 x 2. `CharacterBody3D` does not step onto a vertical box face. `floor_max_angle` is the engine default and is not the cause.

## Doorways

A ray through `CabinDoorL` and `FactoryDoorL` hits collision. Both pieces are doorway meshes placed by `solid_model`, so the opening is filled by the full wall box. Constructed doorway pieces already disable the full box and add post and lintel collision. Map doorways do not.

Constructed doors set the body collision layer to 0 when open and restore layer 1 when closed, then sync the piece. The example buildings have no door leaf.

## Esc menu and debug text

`in_game_menu.gd` places a 520 x 500 panel at (220, 40) and a content box at (240, 56) with fixed minimum widths. At 960 x 540 the panel extends to x=740 and y=540, and the preview plus buttons exceed the window. The layout does not scroll or follow viewport size.

The local hint layer always shows the control list, FPS, RTT, and outpost text.

## Chat and names

`Social` relays the sender peer id. `chat_overlay.gd` prints `Peer %d`. Nameplates and the hint line fall back to the peer id when `display_name` is empty. The server already stores the authenticated display name on the player and replicates `display_name`.

## Inventory splitting

X splits a held player stack in half into the first free cells. Right-click currently emits the same quick-transfer path as Shift or Ctrl. There is no one-item placement and no quantity dialog. `request_move_item` already accepts a quantity and a request id, but the panel does not send a partial quantity.

## Equipment

R3 screenshots show the axe head beside the hand with the handle leaving the grip, the firearm floating in front of the torso, and the pickaxe held near the head rather than the handle. `_place_held` rebuilds a world transform from mesh extremes and then applies a small profile offset. The profile is not the source of the hold pose.

## Harvest feedback

`request_attack` plays punch or attack before harvest validation. Axe and pickaxe use equip slot `tool` and have damage, so a rejected harvest still plays the swing. `_try_harvest` returns false for a wrong tool, depleted resource, or range failure, and the player receives no reason text.

## Action interruption

`_action_left` counts down on its own. Movement does not clear a gather or interact clip. Harvest rewards are granted inside `_try_harvest` before the clip finishes. Container open also happens immediately, then `server_play_interact` starts the interact clip.

## Development cheats

F9 is unbound. Crafting and building consume materials on the server. There is no development free-craft or free-build flag. Packaged servers already require an explicit development-auth flag.

## Crafting and building permissions

`Production.submit_job` checks station access, recipe, level, and ingredients, then consumes inputs. `Construction._place` checks snap, collision rules, and costs, then consumes materials and records the owner character. Those checks stay in place for any free-build mode.
