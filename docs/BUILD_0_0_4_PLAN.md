# Build 0.0.4 Implementation Plan

**Baseline:** `86bd182` (inventory hotkeys, credits, trading, spawn fix)  
**Prerequisite:** 0.0.3 inventory/interaction/collision is complete and compatible.

## Audit summary
- Authority: dedicated server; player movement/input RPCs; interactables server-validated.
- Inventory: `ItemDef` / `ItemInstance` / `InventoryGrid` + world items + containers + Economy/Trade.
- Interaction: group `interactable` + camera ray + `request_interact`.
- Compatible: gathering/loot/equip will extend item defs and interactables; no rewrite required.

## Phases
| Phase | Deliverable |
|-------|-------------|
| A | Data-driven resource nodes (wood/stone/ores/scrap), tool-gated harvest, durability, respawn, sync |
| B | Equip slots (tool/weapon), health component, respawn without bag wipe |
| C | Wildlife + scavenger FSM AI, melee + basic firearm, server hit validation |
| D | Loot tables for nodes/enemies; world drops use existing pickup |
| E | Level 1–10 XP curve; STR/END/HP gains; server awards |
| F | HUD (HP/XP/equip/ammo), audio bus hooks, automated + 2-client regression |

## Non-goals
Full crafting, PvP, professions trees, inventory-loss death, complex navmeshes.
