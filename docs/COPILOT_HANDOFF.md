# Industrius Nature — Copilot Handoff Report

**Date:** 2026-12-18  
**Engine:** Godot 4.8 (Forward+)  
**Repo:** https://github.com/idlespoon/industrius-nature  
**Branch:** `master`  
**HEAD before this build:** `5da2173` — inventory and production UI  
**Current build:** 0.0.8 external multiplayer client distribution. Local and LAN export checks passed. A second computer on another network was not tested.

Use this document to advise on the next milestone. Keep recommendations server-authoritative.

## Current play loop

Spawn with a development character token, gather, refine in the furnace, manufacture on the workbench and fabricator, transfer outputs, assemble an industrial generator, and deliver it to the shared generator project. Combat, inventory, trade, XP, audio, icons, and JSON persistence remain in place.

Tab opens the bag from gameplay and closes whichever inventory panel is active. Esc closes that panel before releasing the mouse. Inventory and station screens are floating windows, so the world stays visible around them. The inventory header shows carry weight, slot capacity, and credits. Selecting or hovering an item shows its name, category, quantity, weight, and size. Station interaction opens one grid interface: player bag, station input and output, recipe filter, missing ingredients, and queue. Narrow windows switch that station panel to Bag, Station, and Recipes tabs. Click, drag, and Shift-click move items. Compatible stacks merge before a new cell is allocated. Transfers stay server-authoritative and use request ids. The canvas reference stays 960x540 and scales to the window. `--ui-scale` adjusts `content_scale_factor`. Items have no carry-weight cap, so capacity is the 8x10 bag. Item footprints stay within 5x5 and follow each item's bulk, from 1x1 fasteners and charcoal, through 2x2 ores and 3x1 planks, up to a 4x3 generator housing and a 5x4 industrial generator. A shipping container at the east edge of the range holds one of every item on a 16x12 grid. Every catalog item, including charcoal, copper ingot, and the fabricator components, has a bound icon. Dragging an item previews its footprint on the cell under the cursor.

## Architecture

Autoloads: Session, ServerConsoleLog, ItemCatalog, Economy, GameData, RecipeRegistry, Production, AudioManager, AudioHooks, Persist, IconRegistry.

Recipes live in `items/recipe_registry.gd`. Stations are `scenes/interact/production_station.gd`. `net/production_manager.gd` validates jobs, consumes inputs, and completes jobs from server timestamps. The generator project is `scenes/interact/generator_project.gd`.

Persistence still uses `JsonPersistStore`. Disconnect now commits the character and world in one transaction. World state includes station inventories, queues, job timestamps, and generator contributions.

## Not in this build

Electrical grid, construction, vehicles, guilds, PvP, client prediction, production authentication, and SQLite. Items still have no durability field, so tooltips show damage, tool type, and equip slot when those values exist.

## Suggested next milestone

Deepen the production loop with a powered station or a second objective. Combat collision layers and remote interpolation are still open, but they are separate from manufacturing. Items still have no durability or description fields.
