# Industrius Nature — Copilot Handoff Report

**Date:** 2026-12-18  
**Engine:** Godot 4.8 (Forward+)  
**Repo:** https://github.com/idlespoon/industrius-nature  
**Branch:** `master`  
**HEAD before this build:** `e2fc13f` — cooperative industrial production  
**Current build:** 0.0.7 inventory and production UI

Use this document to advise on the next milestone. Keep recommendations server-authoritative.

## Current play loop

Spawn with a development character token, gather, refine in the furnace, manufacture on the workbench and fabricator, transfer outputs, assemble an industrial generator, and deliver it to the shared generator project. Combat, inventory, trade, XP, audio, icons, and JSON persistence remain in place.

Tab opens the bag from gameplay and closes whichever inventory panel is active. Esc closes that panel before releasing the mouse. Station interaction opens one grid interface: player bag, station input and output, recipe filter, missing ingredients, and queue. Click, drag, and Shift-click move items. Compatible stacks merge before a new cell is allocated. Transfers stay server-authoritative and use request ids. The canvas reference stays 960x540 and scales to the window. `--ui-scale` adjusts `content_scale_factor`.

## Architecture

Autoloads: Session, ServerConsoleLog, ItemCatalog, Economy, GameData, RecipeRegistry, Production, AudioManager, AudioHooks, Persist, IconRegistry.

Recipes live in `items/recipe_registry.gd`. Stations are `scenes/interact/production_station.gd`. `net/production_manager.gd` validates jobs, consumes inputs, and completes jobs from server timestamps. The generator project is `scenes/interact/generator_project.gd`.

Persistence still uses `JsonPersistStore`. Disconnect now commits the character and world in one transaction. World state includes station inventories, queues, job timestamps, and generator contributions.

## Not in this build

Electrical grid, construction, vehicles, guilds, PvP, client prediction, production authentication, and SQLite. Items still have no durability field, so tooltips show damage, tool type, and equip slot when those values exist.

## Suggested next milestone

Deepen the production loop with a powered station or a second objective. Combat collision layers and remote interpolation are still open, but they are separate from manufacturing. Narrow windows below 860 px of canvas width switch the station panel to Bag, Station, and Recipes tabs.
