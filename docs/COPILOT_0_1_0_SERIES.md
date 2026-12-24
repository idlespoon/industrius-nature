# Industrius Nature — Copilot brief for builds 0.1.0a through 0.1.0c

**Date:** 2026-12-21  
**Engine:** Godot 4.8 Forward+  
**Repo:** idlespoon/industrius-nature  
**Current branch:** `prototype/0.1.0c.R3`  
**Current build:** 0.1.0c.R3, protocol 13  
**Godot console:** `C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64_console.exe`  
**Project path:** `D:\Program Files (x86)\Grok\Projects\IN`

This document is the single feed for Copilot covering every shipped 0.1.0a–c milestone. Prefer this over older handoffs such as `docs/COPILOT_HANDOFF.md` (that file still describes 0.1.0a.R3).

---

## Architecture invariants (do not break)

- Headless dedicated server is authoritative for movement, inventory, combat, harvesting, crafting, production, construction, currency, dialogue/quests, bank, and persistence.
- Player nodes use multiplayer authority 1. Clients send input. Local owner predicts with `Movement.step`.
- Character meshes and AnimationTree are presentation only. Do not replicate bone transforms. Clients derive animation from replicated locomotion, stance, held item, and action state.
- Quaternius Universal Base Characters + UAL1/UAL2 runtime copies live under gitignored `assets/quaternius_runtime/`. Raw packs stay out of Git. Export embeds runtime bodies and clips.
- Climbing stays disabled (`Movement.CLIMB_ENABLED = false`) until a full server-authoritative ledge sequence is tested.
- `/dist` is gitignored. Do not overwrite `dist\0.1.0a.1R2\persist` or user AppData persist unless explicitly asked.
- Development tokens `dev-alpha` / `dev-bravo` are local only. Release servers keep material costs unless the playtest cheat gate is intentionally enabled.
- Protocol must match between client and server. Protocol 13 clients cannot join protocol 11/12 servers.

---

## Timeline and protocol map

| Build | Branch / checkpoint | Protocol | Focus |
| --- | --- | ---: | --- |
| Baseline 0.0.9a | `2fbf9e2` | 10 | Locomotion, social, construction, manufacturing |
| 0.1.0a.1 | `prototype/0.1.0a-animation` | 11 | Quaternius bodies, UAL2-first animation |
| 0.1.0a.1 R2 | same + `checkpoint/pre-0.1.0a.1-r2` | 11 | UAL1+UAL2 registry, full stance/combat clips |
| 0.1.0a.R3 | `checkpoint/pre-0.1.0a.R3` | 11 | Stance, inventory icons, merge, recipes, NPC facing |
| 0.1.0a.R4 | `checkpoint/pre-0.1.0a.R4` | 12 | Movement feel, collision, menu, harvest lock, F9 cheats |
| 0.1.0b | `prototype/0.1.0b`, `checkpoint/pre-0.1.0b` | 12 | Industrial HUD / UI theme pass |
| 0.1.0c | `prototype/0.1.0c` | 12 | Kits, quests, XP curve, NPCs, systems/bank UI |
| 0.1.0c.R1 | `prototype/0.1.0c.R1` | 12 | Foundation seating, outpost counts, settlement privacy |
| 0.1.0c.R2 | `prototype/0.1.0c.R2` | 13 | Outpost reward, doors, storage sizes, username#NNNN |
| 0.1.0c.R3 | `prototype/0.1.0c.R3` | 13 | Bank vault, holds, soles, floor seating |

---

## Current play loop

Join → gather → manufacture → deliver industrial generator → build Industrial Outpost → bank / craft / quests.

Controls (current):

- WASD jog, Ctrl walk, Shift sprint, C crouch, Z prone, Space jump
- E interact, Tab inventory, B build, O settlement privacy, P visitor use
- I craft, J quests, K skills, N class
- F pickup placed object (inventory closed), F9 free build/craft on playtest server
- 1–5 hotbar, LMB attack, R reload, T chat, Y trade, V push-to-talk
- Esc menu (Character / Graphics / Audio / Gameplay / Controls + Disconnect)
- Alt free cursor, F3 debug overlay

---

## 0.1.0a.1 — Quaternius character migration

**Report:** `docs/0_1_0A_1_CHARACTER_MIGRATION_REPORT.md`

### What landed

- Replaced Kenney player bodies with Quaternius Universal Base Characters (six FullBody models, 65-bone skeleton, meter scale).
- Presentation scene: `scenes/player/character_visual.tscn` / `character_visual.gd`. Authority stayed on `CharacterBody3D`.
- Appearance replicates `model_id`, `skin_id`, `hair_id`, `display_name`. Legacy save ids map onto new bodies.
- UAL2 used for available action clips. Attachment bones: `hand_r`, `hand_l`, `spine_03`, `pelvis`, `Head`.
- Scavengers use Quaternius + zombie clips. Wildlife stayed non-humanoid at first.
- Local stance ownership fixed so C/Z were not wiped by stale replication each frame.
- Climbing left disabled despite climb clips existing.

### Gaps after 0.1.0a.1

- UAL2 alone lacked neutral idle, jog, sprint, jump, crouch, crawl, death, shoot → walk cycle reused for jog/sprint; crouch physical only.

---

## 0.1.0a.1 R2 — UAL1 + UAL2 registry

**Report:** `docs/0_1_0A_1_R2_ANIMATION_REPORT.md`

### What landed

- Imported 254 clips (UAL1 120 + UAL2 134). Gameplay loads only registry clips (`game/animation_registry.gd`), under ~80 per character.
- Locomotion preference UAL1: Idle, Walk, Jog_Fwd, Sprint, Jump_Start/Jump/Jump_Land, crouch/crawl enter-idle-move-exit, death, pistol idle/aim/shoot/reload.
- UAL2 kept for Mining, TreeChopping, Farm_Harvest, Sword_Regular_A(+Rec), scavenger zombie set.
- Crouch/prone now animated with measured pelvis drops. Death leaves death state on respawn.
- Server stance overwrite-in-`_process` fixed for remote stance stickiness.
- Wildlife still capsule at this revision; scavenger death uses Death01.

### Still open after R2

- Climbing disabled; firearm grip polish; wildlife mesh; windowed playtest of stance/combat.

---

## 0.1.0a.R3 — stance, inventory, recipes, NPCs

**Report:** `docs/0_1_0A_R3_REPORT.md`  
**Defects:** `docs/0_1_0A_R3_DEFECTS.md`

### Fixes

- C/Z toggles with clearance; blocked transitions keep stance; sprint stands only when standing fits.
- Crouch/crawl BlendSpace2D uses forward/back/left/right; remotes infer movement from position delta.
- One `ItemIconRenderer` for bag/storage/station/drag; quantity `xN` overlay; padding cropped.
- Compatible stacks merge via `InventoryGrid.move_or_merge` / `transfer_at` including offline bag→container.
- Recipe cards: output icon, Have/Need/Missing ingredient icons from `RecipeRegistry`.
- Sword grip uses thicker handle end; axe/pickaxe/firearm stay on `hand_r`.
- Scavenger yaw corrected (`atan2(-x, -z)`). Wildlife uses Kenney `animal-dog` + colormap, faces movement.

### Export

- Client/server packages under `dist/IndustriusNature_0.1.0a.R3_*`, protocol 11.
- Sky3D / classes / quests / day-night not started.

---

## 0.1.0a.R4 — movement, collision, harvest, menu (protocol 12)

**Report:** `docs/0_1_0A_R4_REPORT.md`  
**Defects:** `docs/0_1_0A_R4_DEFECTS.md`  
**Commits:** `ccc8307`, follow-up `28aadce`

### Fixes

- Stance clearance messages; no forced jump to stand.
- Acceleration split: ground accel 32, decel 42, air 12, turn 48. Speeds unchanged (walk 3.6, jog 5.8, sprint 9.6, crouch 2.5, prone 1.3). Prediction stores local wish.
- Slopes/stairs use wedge collision; `floor_max_angle` 45°, snap 0.2. Ramp course `scenes/world/ramp_test.tscn`.
- Map doorways: post + lintel collision. Constructed doors clear collision when open.
- Esc menu viewport-capped with scroll; F3 debug overlay.
- Chat/nameplates use character name; empty → `Player` (never peer id).
- Right-click places one; Shift+right-click quantity dialog; server validates duplicates.
- Held items rebuilt from hand bone every frame with attachment profiles.
- Harvest validates tool/range/resource before clip; invalid harvest does nothing.
- Timed gather (2.4 s) with looping clip + progress bar; movement locked for harvest; container open still cancelled by move.
- F9 free craft/build gated (playtest server defaults on; `--no-dev-cheats` disables). Placement/ownership still enforced.
- Follow-up: harvest no longer restarts every frame; dog faces Godot forward; closed-container shift-transfer rejected; inventory hotkey labels; menu sections Character/Graphics/Audio/Gameplay/Controls.

### Known leftovers after R4

- Firearm can still clip shorts; left-hand secondary target not driven.
- Climbing still disabled.
- Protocol 12 required for join.

---

## 0.1.0b — industrial UI / HUD

**Audit:** `docs/0_1_0B_UI_AUDIT.md`  
**Tests:** `tests/run_0_1_0b_tests.gd`  
**Captures:** `docs/0_1_0b/`

### What landed

- Centralized styles in `scenes/ui/ui_theme.gd` (panels, slots, tooltips, notifications, theme).
- HUD: health, level, experience bar, hotbar, ammo, interaction prompts, toast notifications.
- Inventory actions presented as hotkey text (not action buttons).
- Production queue time remaining visible; trade shows both offers/credits/ready.
- Construction readout themed; chat anchored with character names.
- Esc menu Disconnect; menu bounds validated at 960×540, 1280×720, 1920×1080.
- Settings persistence covered by 0.1.0b tests.

Authority for inventory, production, and trade was preserved; this was a presentation pass.

---

## 0.1.0c — kits, quests, NPCs, systems UI (protocol 12)

**Report:** `docs/0_1_0C_REPORT.md`

### What landed

- Craftable kits for placeable storage/stations; place on foundations; F picks up.
- Industrial Outpost quest in quest screen + HUD tracker (icons, counts, chest supplies).
- Longer rising XP curve; HUD bar tracks current level and resets after level-up.
- Three stationary dialogue NPCs (choice / page / topic styles).
- Shared glass panels: quests, inventory crafting, skill tree, class selection, personal bank.
- F9 free build/craft on playtest server (`--no-dev-cheats` to force costs).

### Hotkeys added

- I crafting, J quests, K skills, N class, F pickup, F9 cheats

### Export

- `dist/0.1.0c/IndustriusNature.exe` and `IndustriusNatureServer.exe`

---

## 0.1.0c.R1 — foundation seating and outpost rules (protocol 12)

**Report:** `docs/0_1_0C_R1_REPORT.md`

### What landed

- Workbenches, storage, dropped items, and player feet seat on foundation tops; players can step onto foundations.
- Quest tracker transparency + optional autohide after progress settles.
- Larger crafting windows, compact recipe counts, vertical recipe scroll.
- Larger project stores / placeable containers; Z sorts container/station inventories.
- Outpost counts every foundation kind + doorway + door; wooden door first access piece into doorway.
- Doorway openings clear of imported collision; walkable post gap.
- Bram last page Close; dialogue keeps cursor; number keys choose options.
- O settlement-wide visitor use/building; P toggles visitor use.
- Station grid sizes kept for readable icons.
- Moving interrupts container/crafting open animation.

### Export

- `dist/0.1.0c.R1/...`

---

## 0.1.0c.R2 — outpost reward, doors, bank, identity (protocol 13)

**Report:** `docs/0_1_0C_R2_REPORT.md`

### What landed

- Outpost completes when buildings + project chest supplies are done; Accept grants 40 XP; completed quest leaves tracker/menu. Server rechecks after chest transfers, world load, join.
- Doors seat in doorway (floor under lintel); hinge swing clears passage.
- Storage crate 10×6; industrial container 12×12; project chest 12×12; shipping container width-fit + vertical scroll.
- Iris + systems bank page: 16×24 bank beside bag (scrollable).
- Username + separate 4-digit number reservation (`name #7447`); blank number auto-reserves; structure inspect shows public name.
- XP bar threshold aligned with level-up; saved XP that covers next level applies on load.
- Bag open during harvest keeps gather swing + bar; bag slides aside, camera frames character.
- Disconnect returns to menu keeping window size/position/maximized state.

### Export

- `dist/0.1.0c.R2/...`

---

## 0.1.0c.R3 — bank vault, holds, soles, floors (protocol 13)

**Report:** `docs/0_1_0C_R3_REPORT.md`  
**`game/build_info.gd`:** `VERSION = "0.1.0c.R3"`, `PROTOCOL = 13`

### What landed

- Shipping container grid **15×56** as a tall scrolling column with readable icons.
- Bank session stays open across Iris, systems bank page, and bank vault; bank grid **8×48**, same long column layout.
- Bank vault beside Iris opens personal bank.
- Standing character keeps predicted pose through small network corrections (stops in-place vibration).
- Held tools track right forearm and stay **90° off the arm**; grip in fist. Firearms aim along character forward; pistol/rifle grip is rear handle in palm (`character_visual.gd` arm-tracked placement + `_gun_ends`).
- Character visual sole drop so feet meet foundations/ground; town NPCs use the same sole drop (`FOOT_SOLE_DROP` / NPC visual y = -0.06).
- Settlement pad, cabin floor, and factory floor tops aligned to walk surface so crafting machines rest on the visible floor (not buried under thick floor slabs).

### Export / smoke status (as of 2026-12-21)

- Client: `dist/0.1.0c.R3/IndustriusNature.exe` (re-exported with floor/hold/NPC seating fixes).
- Dist server binary may lag if `IndustriusNatureServer.exe` was locked by a live process on UDP 7777; a parallel export listened on UDP 7833 as `0.1.0c.R3` protocol 13.
- Regression: `run_r4_tests`, `run_character_tests`, `run_0_1_0c_tests`, `run_construction_tests` passed after the seating/hold pass.

### Remaining visual notes for R3

- Pistol idle keeps an open hand; grip seats in palm rather than a closed fist.
- Blade may still use back/sheath presentation depending on equip path.
- Grass visual vertices measure at y≈0; walk collision top is y=0; pad/cabin/factory tops ≈0.004 after sink.

---

## Key systems and files (current)

| Area | Primary files |
| --- | --- |
| Version / protocol | `game/build_info.gd` |
| Animation registry | `game/animation_registry.gd` |
| Character presentation | `scenes/player/character_visual.gd`, `player.gd` |
| Movement | `net/movement.gd` |
| Session / cheats / identity | `net/session.gd` |
| Persistence | `net/persistence/persist_service.gd` |
| Construction | `net/construction.gd`, `game/construction_rules.gd`, `game/building_registry.gd`, `scenes/build/*` |
| Production | `net/production_manager.gd`, `scenes/interact/production_station.gd` |
| World / floors | `scenes/world/map_builder.gd`, `scenes/world/test_range.gd`, `game/world_models.gd` |
| UI theme / HUD | `scenes/ui/ui_theme.gd`, `hud.gd`, `inventory_panel.gd`, `production_panel.gd`, `systems_panel.gd` |
| Quests / dialogue | `game/quest_registry.gd`, `scenes/ui/quest_tracker.gd`, `dialogue_panel.gd`, `scenes/npc/town_npc.gd` |
| Bank vault | `scenes/interact/bank_vault.gd` |
| Hosting / security | `docs/HOSTING.md`, `docs/SECURITY_0_0_8.md` |

---

## Test entry points

```powershell
$console = "C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64_console.exe"
$project = "D:\Program Files (x86)\Grok\Projects\IN"

& $console --headless --path $project --script res://tests/run_r4_tests.gd
& $console --headless --path $project --script res://tests/run_character_tests.gd
& $console --headless --path $project --script res://tests/run_0_1_0b_tests.gd
& $console --headless --path $project --script res://tests/run_0_1_0c_tests.gd
& $console --headless --path $project --script res://tests/run_construction_tests.gd
```

Also retain the longer README list (inventory, production, distribution, persist, stance/character net probes).

---

## Explicit non-goals still paused

Do not start without owner approval:

- Sky3D / day-night
- Re-enabling climbing / ledge traversal
- Vehicles
- New combat balance pass
- Instanced locations
- Public redistribution of raw Quaternius packs

---

## Suggested Copilot operating rules for this repo

1. Preserve server authority and prediction; no client-authoritative inventory or placement.
2. Prefer high-level names/impacts over inventing new network protocols without bumping `PROTOCOL` and updating both client and server exports.
3. Quote paths with spaces; do not kill user Godot (often UDP 7820) or a live playtest server on 7777 unless asked.
4. Smoke servers use a free UDP port (e.g. 7833) and a no-space persist path.
5. Do not commit unless asked; do not sweep unrelated leftovers into commits.
6. When seating world objects, measure AABB bottoms against visible floor tops (`WorldModels.ground` / `show_fitted`) rather than trusting collision-only positions.
7. When adjusting holds, keep tools at 90° off the forearm; firearms aim character-forward with rear-handle grip in the palm.

---

## Source reports (read these for depth)

- `docs/0_1_0A_1_CHARACTER_MIGRATION_REPORT.md`
- `docs/0_1_0A_1_R2_ANIMATION_REPORT.md`
- `docs/0_1_0A_R3_REPORT.md` / `docs/0_1_0A_R3_DEFECTS.md`
- `docs/0_1_0A_R4_REPORT.md` / `docs/0_1_0A_R4_DEFECTS.md`
- `docs/0_1_0B_UI_AUDIT.md`
- `docs/0_1_0C_REPORT.md`
- `docs/0_1_0C_R1_REPORT.md`
- `docs/0_1_0C_R2_REPORT.md`
- `docs/0_1_0C_R3_REPORT.md`
- `docs/HOSTING.md`
- `docs/SECURITY_0_0_8.md`
- `README.md`
