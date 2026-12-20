# Industrius Nature — Copilot Handoff

**Date:** 2026-12-20  
**Engine:** Godot 4.8 Forward Plus  
**Repo:** https://github.com/idlespoon/industrius-nature  
**Branch:** `prototype/0.1.0a-animation`  
**Current build:** 0.1.0a.R3, protocol 11  
**Previous commit:** `aa220dc` — build-0.1.0a.1-r2  
**Checkpoint before R3:** `checkpoint/pre-0.1.0a.R3`

R3 repaired stance toggles, inventory presentation, stack merging, recipe cards, equipment holds, and NPC facing. It did not add Sky3D, day and night, classes, quests, or instanced locations. Wait for explicit approval before starting those.

## Current play loop

A headless dedicated server simulates characters, inventory, combat, harvesting, manufacturing, construction, chat, voice relay, and saves. Clients send input and render the synchronized result. The session supports up to 8 peers.

The loop is join, gather, manufacture, deliver the industrial generator, and build the Industrial Outpost.

WASD jogs, Ctrl walks, Shift sprints, C toggles crouch, Z toggles prone, and Space jumps. Climbing stays disabled.

## What R3 changed

- Stance changes are edge-triggered toggles with clearance checks. Crouch and crawl use directional Universal Animation Library clips.
- Inventory, storage, station, and drag icons share `scenes/ui/item_icon_renderer.gd`. Quantity is an `xN` overlay.
- Compatible stacks merge on the server through `InventoryGrid.move_or_merge` and `transfer_at`.
- Production recipes are icon cards fed by `RecipeRegistry`. Copper Wire still requires 1 copper ingot and outputs 3 wire.
- Held items use Quaternius `hand_r` attachment profiles. The sword grip is the thicker handle end.
- Scavengers face their movement direction. Wildlife uses the Kenney Prototype Kit dog model.

## Architecture to preserve

The dedicated server owns movement, inventory, combat, harvesting, crafting, production, currency, construction, and persistence. Player nodes use multiplayer authority 1. Clients send input. The local owner predicts with `Movement.step`.

Do not replicate bone transforms. Do not replace the movement stack with a third-party controller.

## Export

Validated Windows packages:

- `dist/IndustriusNature_0.1.0a.R3_Client/IndustriusNature.exe`
- `dist/IndustriusNature_0.1.0a.R3_Server/IndustriusNatureServer.exe`

`/dist` is not committed. Details are in `docs/0_1_0A_R3_REPORT.md`.

## Suggested next step

Stop here. The next requested milestone may be day and night, but only after the owner approves this build.
