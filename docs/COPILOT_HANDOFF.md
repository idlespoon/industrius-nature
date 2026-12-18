# Industrius Nature — Copilot Handoff Report

**Date:** 2026-12-18  
**Engine:** Godot 4.8 (Forward+)  
**Repo:** https://github.com/idlespoon/industrius-nature  
**Branch:** `master`  
**HEAD before this build:** `c230c40` — icon library  
**Current build:** 0.0.6 cooperative industrial production

Use this document to advise on the next milestone. Keep recommendations server-authoritative.

## Current play loop

Spawn with a development character token, gather, refine in the furnace, manufacture on the workbench and fabricator, transfer outputs, assemble an industrial generator, and deliver it to the shared generator project. Combat, inventory, trade, XP, audio, icons, and JSON persistence remain in place.

## Architecture

Autoloads: Session, ServerConsoleLog, ItemCatalog, Economy, GameData, RecipeRegistry, Production, AudioManager, AudioHooks, Persist, IconRegistry.

Recipes live in `items/recipe_registry.gd`. Stations are `scenes/interact/production_station.gd`. `net/production_manager.gd` validates jobs, consumes inputs, and completes jobs from server timestamps. The generator project is `scenes/interact/generator_project.gd`.

Persistence still uses `JsonPersistStore`. Disconnect now commits the character and world in one transaction. World state includes station inventories, queues, job timestamps, and generator contributions.

## Not in this build

Electrical grid, crafting UI beyond the station panel, construction, vehicles, guilds, PvP, client prediction, production authentication, and SQLite.

## Suggested next milestone

0.0.7: deepen the production loop with a powered station or a second objective, after a playtest of the generator chain. Combat collision layers and remote interpolation are still open, but they are separate from manufacturing.
