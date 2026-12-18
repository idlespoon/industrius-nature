# Industrius Nature — Copilot Handoff Report

**Date:** 2026-12-17  
**Engine:** Godot 4.8 (Forward+)  
**Repo:** https://github.com/idlespoon/industrius-nature  
**Branch:** `master`  
**HEAD (local):** pending `build-0.0.5a` icon library integration (after `d118271` persistence)  
**Prior persistence:** `d118271` — `build-0.0.5: implement persistent multiplayer player and world state`  
**Prior audio:** `d7ee501` — `build-0.0.4c`; `bcebc20` — `build-0.0.4b`

Use this document to advise on **next milestones, general architecture, and risk**. Prefer **server-authoritative multiplayer** constraints in all recommendations.

---

## 1. Product intent

**Industrius Nature** is a small multiplayer survival / industrial prototype:

- Dedicated **headless server** + local clients (`play.ps1` / Desktop bat)
- Server-authoritative movement, interaction, inventory, combat, economy
- Tone: post-industrial / scavenger PvE on a test range (not a full open world yet)

Primary play loop today: spawn → gather resources with tools → fight wildlife/scavengers → loot / inventory / trade → light progression (XP/level).

---

## 2. Build history (landed on `origin/master`)

| Build | Commit | Summary |
|-------|--------|---------|
| **0.0.2** | (earlier) | Collision + synchronized interactions |
| **0.0.3** | (earlier) | Multiplayer inventory / item systems |
| Hotkeys / credits / trade | `86bd182` | Tarkov-like inventory controls, wallets, player trade |
| **0.0.4** | `2ee1dfa` | PvE: gathering, combat, loot, XP |
| **0.0.3a** | `21156fb` | Curated licensed audio library + `AUDIO_LICENSES.md` + JSON manifest (no runtime AudioManager yet) |
| **0.0.4b** | `bcebc20` | Spatial + 2D `AudioManager`, `AudioHooks`, expanded ~444-file library, combat control fixes (LMB/R/hotbar sync), server console log, audio inbox sorter |
| **0.0.4c** | `d7ee501` | Audio asset organization + licensing docs |
| **0.0.5** | `d118271` | Server JSON persistence (characters, world storages/resources/drops) |
| **0.0.5a** | (this) | Icon registry + inventory icon wiring; Unity pack PNGs local/gitignored |

Working tree after push: clean except untracked `.cursor/` and local `assets/Low Poly Icon Pack/` / curated icon PNGs (not shipped).

---

## 3. Current architecture

### 3.1 Autoloads (`project.godot`)

| Autoload | Role |
|----------|------|
| `Session` | CLI parse, ENet host/client, input bindings, probe reports |
| `ServerConsoleLog` | Dedicated-server log capture → `tests/results/server_playtest.log` (periodic flush via `OS.add_logger`) |
| `ItemCatalog` | Item definitions registry |
| `Economy` | Per-peer credits / wallets |
| `GameData` | Resources, loot tables, XP curve, registers combat items |
| `AudioManager` | Manifest-driven SFX/music/ambience + 2D/3D pools + world beds |
| `AudioHooks` | Thin gameplay façade → `AudioManager` |
| `Persist` | Server JSON character/world persistence |
| `IconRegistry` | Lazy icon lookup via `assets/ui/icons/icon_manifest.json` |

### 3.2 Networking

- **ENet** via `Session.start_server()` / `start_client()`
- Default `127.0.0.1:7777`
- Players spawned by `net/spawner.gd` + `MultiplayerSpawner` into `Players`
- Authority: server (`set_multiplayer_authority(1)` on players)
- Client sends input RPC; server simulates `net/movement.gd` and replicates
- Resource harvest nodes use stable names `Resource_<id>_<n>` (avoids anonymous `@Node3D@N` RPC path failures)

### 3.3 Core gameplay modules

```
scenes/boot/boot.gd          → menu / server / client routing
scenes/world/test_range.*    → prototype world (props, resources, enemies, solids)
scenes/player/player.gd      → movement, inventory UI, combat, hotbar, trade
scenes/enemies/enemy.gd      → wildlife / scavenger AI (server)
scenes/world/resource_node.gd→ harvest nodes (tool-gated)
scenes/interact/*            → world items, storage, switches
items/*                      → ItemDef, InventoryGrid, instances
game/health.gd               → HP / death
net/economy.gd + trade_*     → credits + peer trading
```

### 3.4 Inventory / economy (stable since 0.0.3 era)

- Grid inventory with rotate / split / transfer / hotbar bind
- Storage containers + world pickups
- Credits + trade sessions
- Acceptance / net probes under `tests/`

### 3.5 PvE (0.0.4 + 0.0.4b control fixes)

- Resource defs (tree/rock/ores/scrap) with required tools (axe/pickaxe)
- Enemies on physics layer 2; melee cone + firearm hitscan (+ fallback)
- Loot tables, XP / level / strength / endurance
- Starter loadout: hotbar **1 blade, 2 gun, 3 axe, 4 pick**; blade default; gun auto-loads magazine on equip
- Hotbar replicated to clients via `receive_hotbar` (fixes empty client hotbar)

### 3.6 Combat controls (fixed in 0.0.4b)

| Input | Action |
|-------|--------|
| LMB | Attack / fire (when mouse captured) |
| R | Reload (inventory closed; R still rotates items when bag open) |
| 1–5 | Equip hotbar |
| RMB | Recapture mouse after Esc |

Prior bugs fixed: attack was V/B; hotbar not synced to clients; magazine stayed 0 on equip.

### 3.7 Audio system (0.0.3a library → 0.0.4b runtime)

**Library layout (in git under `assets/audio/`):**

| Category | Approx files |
|----------|-------------:|
| sfx/ui | 99 |
| sfx/industrial | 181 |
| sfx/combat | 69 |
| sfx/player | 36 |
| sfx/vehicles | 25 |
| sfx/gathering | 10 |
| ambience | 21 |
| music | 3 |
| **Total** | **444** (~529–555 MB on disk) |

**Docs / machine data:**

- `assets/audio/AUDIO_LICENSES.md` — pack licenses (CC0 vs royalty-free vs **flagged**)
- `assets/audio/audio_manifest.json` — id, path, category, source_pack, looping, status  
  - `version`: **0.0.4b**  
  - **38** assets `status=implemented` (wired in `AudioManager.EVENT_BINDINGS`)  
  - remainder `not_implemented` (library reserve)

**`AudioManager.EVENT_BINDINGS` (logical event → manifest id):**  
ui_click/hover/open/close/confirm/error, inventory_open/close, item_pickup, level_up, interact, footstep / footstep_stone, weapon_attack / weapon_melee / weapon_hit, player_hurt / player_die, harvest, reload, equip, trade_open, door, music_morning/afternoon/night, ambience_factory/hum/fire/wind, vehicle_horn, industrial_hit.

**Spatial events** (play via `AudioStreamPlayer3D` when position provided): footsteps, weapon_* , player_hurt/die, harvest, item_pickup, interact, door, industrial_hit, vehicle_horn, etc.

**Playback design:**

- 2D pool: UI SFX + music + soft global ambience bed
- 3D pool: spatial events under a fixed `SpatialRoot` (not parented to camera)
- World beds: factory / campfire / wind emitters spawned into current scene
- Dedicated server: RPC spatial/event playback to clients; headless does not audibly play
- Per-subdir `.gdignore` under audio (root `assets/.gdignore` blocked imports — fixed)

**Staging outside git (`.gitignore`):**

- `assets/sounds/`, `assets/music/` — full Factory/Industrial/Kenney trees + `sonniss_gdc2026_inbox` (multi-GB)
- Policy: import ≤ ~12 MB/file into `assets/audio/`; prefer OGG; keep huge beds / Sonniss dumps local only
- Root `*.zip` gitignored (Kenney kit zips restored before 0.0.4b commit after accidental delete risk)

**Tooling:**

- `tools/sort_audio_inbox.ps1` — inbox → curated tree + manifest rebuild
- `tools/AUDIO_INBOX.md` — drop-zone workflow
- `.cursor/rules/audio-inbox-sort.mdc` — agent guidance (local; not in git)

### 3.8 Ops / debug

- `play.ps1`: headless `--server` + two windowed clients
- `tests/results/server_playtest.log`: periodic server console export (ERR/WARN/OUT)
- Tests: `run_tests.gd`, `run_survival_tests.gd`, inventory acceptance + net probes  
  - Last local run before 0.0.4b: **unit OK**, **survival OK** (survival expectation updated for blade-default hotbar)

---

## 4. Known issues / risks

1. **Repo size:** ~530+ MB audio in tree; GitHub LFS may become necessary if library grows.
2. **Sonniss / VD Sounds licensing:** royalty-free with redistribution limits; public repo = “game assets” vs “sound library” nuance — keep full dumps out of git (already policy).
3. **Unlabeled RPG SFX:** still **flagged** for manual license review in `AUDIO_LICENSES.md`.
4. **Missing packs (never found locally):** “The World Fell Silent”; named “RPG Sound Effect Pack” archive (only loose oggs).
5. **Hitscan layer:** players and enemies both layer 2 — may hit peers; consider dedicated enemy layer.
6. **Audio coupling:** some gameplay RPCs call `AudioHooks` on server (fine with RPC-out); footsteps currently local-only.
7. **No Audio buses / mixer UI yet:** everything on Master; no mute categories, ducking, or occlusion.
8. **World beds hardcoded** in `AudioManager` spawn positions — not scene-authored.
9. **Manifest drift:** `implemented` status is maintained alongside `EVENT_BINDINGS`; no auto-sync yet.
10. **Handoff doc drift:** this file was first written before 0.0.4b push; treat **HEAD `bcebc20`** as source of truth for shipped code.

---

## 5. What is deliberately deferred

- Full AudioBus layout / mixer / mastering
- Footstep surface materials + network-synced remote footsteps
- Dynamic music transitions (crossfade/stems) beyond timed track swap
- Environmental audio zones as first-class data (only hardcoded world beds today)
- Weapon-specific banks / reload/fire distinct one-shots per gun
- Voice / announcer integration (many VO assets staged or imported unused)
- Streaming / compressed import presets optimization pass
- Dedicated “AudioDirector” for threat/intensity
- World streaming beyond single `test_range`
- Server-side persistence (landed in 0.0.5)
- Icon pack redistribution (Unity EULA — PNGs stay local; registry ships)

---

## 6. Suggested questions for Copilot (architecture advice)

1. **Audio architecture next:** buses (Music/SFX/UI/Ambience/Spatial), `AudioListener3D` policy, and whether world beds should be scene-placed nodes vs spawned from code.
2. **Multiplayer audio authority:** best pattern for predicted local SFX vs server-confirmed spatial events without double-plays.
3. **Combat systems:** enemy collision layers, firearm ballistic fidelity, melee hurtboxes vs cone checks.
4. **Content pipeline:** keep growing `assets/sounds` staging + sorter, or move to AssetLib-style packs + CI size budgets / LFS?
5. **World expansion:** graduate `test_range` into streamed scenes without breaking MultiplayerSpawner paths.
6. **Persistence hardening:** migrate JSON store → SQLite; auth beyond `--dev-token`.
7. **Test strategy:** expand survival/net probes to cover attack/reload/hotbar sync and audio no-op on headless.
8. **Milestone sequencing:** deepen combat/UI (abilities/map icons already reserved) vs world expansion.

---

## 7. Recommended near-term backlog (opinionated starting point)

**P0 — Verify ship**

- Playtest checklist: LMB melee, `2`+LMB gun, `R` reload, spatial falloff near factory/campfire, `server_playtest.log` clean of Resource path errors
- Confirm GitHub shows `bcebc20` on `master`

**P1 — Architecture**

- Audio buses + volume API
- Enemy physics layer separation
- Scene-authored `AmbientEmitter` nodes (replace hardcoded positions)
- Manifest statuses: generate `implemented` set from `EVENT_BINDINGS` automatically

**P2 — Gameplay depth**

- Better weapon feedback (muzzle/reload/empty click banks)
- Remote player footstep replication (low rate)
- More PvE content / second play space
- Persistence sketch (server JSON or SQLite)

---

## 8. Key file map for reviewers

| Path | Why it matters |
|------|----------------|
| `game/audio_manager.gd` | Spatial + 2D playback core |
| `game/audio_hooks.gd` | Gameplay entry points |
| `assets/audio/audio_manifest.json` | Asset index (444 entries, 38 implemented) |
| `assets/audio/AUDIO_LICENSES.md` | Legal |
| `tools/sort_audio_inbox.ps1` | Import pipeline |
| `tools/AUDIO_INBOX.md` | Inbox workflow |
| `net/session.gd` | Input map + net session |
| `net/server_console_log.gd` | Playtest diagnostics |
| `scenes/player/player.gd` | Combat, hotbar, inventory, hooks |
| `scenes/world/test_range.gd` | Prototype level composition |
| `scenes/world/resource_node.gd` | Stable-named harvest nodes |
| `game/game_data.gd` | Items/resources/loot/XP registration |
| `play.ps1` | Local multiplayer launch |
| `game/icon_registry.gd` | Stable icon id → texture |
| `assets/ui/icons/icon_manifest.json` | Icon index (~1263 entries; PNGs local) |
| `assets/ui/icons/ICON_LICENSES.md` | Unity Asset Store EULA notes |
| `tests/run_tests.gd` / `run_survival_tests.gd` / `run_icon_tests.gd` | Regression gates |

---

## 9. One-paragraph status (pasteable)

Industrius Nature is a Godot 4.8 server-authoritative multiplayer prototype with working inventory, trading, gathering, PvE combat, and XP on a single test range. Build 0.0.3a added a curated licensed audio library under `assets/audio/` with a JSON manifest; build 0.0.4b (`bcebc20`, on `origin/master`) expands that library to 444 files (~530 MB), adds `AudioManager` with 2D + spatial playback and world ambience beds, wires `AudioHooks` into gameplay, fixes combat hotbar/reload/LMB controls, and logs dedicated-server output to `tests/results/server_playtest.log`. Full Sonniss/source dumps stay gitignored under `assets/sounds/`. Open decisions: audio bus architecture, enemy collision layers, multiplayer audio authority pattern, and whether to deepen combat/audio fidelity or expand world/persistence next.

---

## 10. Ask of Copilot

Please provide:

1. A **prioritized architecture plan** for the next 2–3 milestones (compatible with server authority).
2. A **concrete next-milestone spec** (scope in / out, acceptance criteria, risk).
3. Explicit advice on **audio buses + multiplayer SFX authority** and **enemy physics layers**.
4. Any **repo-size / licensing / CI** recommendations given ~530 MB of tracked audio.

*End of handoff.*
