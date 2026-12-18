# Industrius Nature — Copilot Handoff Report

**Date:** 2026-12-17  
**Engine:** Godot 4.8 (Forward+)  
**Repo:** https://github.com/idlespoon/industrius-nature  
**Branch:** `master`  
**Local HEAD:** `21156fb` (`build-0.0.3a: add preliminary sound effects, ambience, and music libraries`)  
**Remote:** local is **ahead 1** of `origin/master` (0.0.3a not fully confirmed pushed; 0.0.4b work is **staged/uncommitted**)

Use this document to advise on next milestones, architecture, and risk. Prefer server-authoritative multiplayer constraints in all recommendations.

---

## 1. Product intent

**Industrius Nature** is a small multiplayer survival / industrial prototype:

- Dedicated **headless server** + local clients (`play.ps1` / Desktop bat)
- Server-authoritative movement, interaction, inventory, combat, economy
- Tone: post-industrial / scavenger PvE on a test range (not a full open world yet)

Primary play loop today: spawn → gather resources with tools → fight wildlife/scavengers → loot / inventory / trade → light progression (XP/level).

---

## 2. Build history (landed vs in progress)

| Build | Status | Summary |
|-------|--------|---------|
| **0.0.2** | On remote | Collision + synchronized interactions |
| **0.0.3** | On remote | Multiplayer inventory / item systems |
| Hotkeys / credits / trade | On remote (`86bd182`) | Tarkov-like inventory controls, wallets, player trade |
| **0.0.4** | On remote (`2ee1dfa`) | PvE: gathering, combat, loot, XP |
| **0.0.3a** | Local commit `21156fb` (ahead of origin) | Preliminary curated audio library + licenses + manifest |
| **0.0.3b / 0.0.4b audio** | **Working tree + partial staging — not committed** | Playback + spatial audio + combat control fixes + expanded library |

**Important:** A large amount of audio/combat/audio-manager work exists locally but has **not** been committed/pushed as `build-0.0.4b` yet. Advise whether to commit that as one milestone or split.

---

## 3. Current architecture

### 3.1 Autoloads (`project.godot`)

| Autoload | Role |
|----------|------|
| `Session` | CLI parse, ENet host/client, input bindings, probe reports |
| `ServerConsoleLog` | Dedicated-server log capture → `tests/results/server_playtest.log` (periodic flush) |
| `ItemCatalog` | Item definitions registry |
| `Economy` | Per-peer credits / wallets |
| `GameData` | Resources, loot tables, XP curve, registers combat items |
| `AudioManager` | Manifest-driven SFX/music/ambience + spatial pool |
| `AudioHooks` | Thin gameplay façade → `AudioManager` |

### 3.2 Networking

- **ENet** via `Session.start_server()` / `start_client()`
- Default `127.0.0.1:7777`
- Players spawned by `net/spawner.gd` + `MultiplayerSpawner` into `Players`
- Authority: server (`set_multiplayer_authority(1)` on players)
- Client sends input RPC; server simulates `net/movement.gd` and replicates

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

### 3.4 Inventory / economy (stable)

- Grid inventory with rotate / split / transfer / hotbar bind
- Storage containers + world pickups
- Credits + trade sessions
- Acceptance / net probes under `tests/`

### 3.5 PvE (0.0.4)

- Resource defs (tree/rock/ores/scrap) with required tools (axe/pickaxe)
- Enemies on physics layer 2; melee cone + firearm hitscan (+ fallback)
- Loot tables, XP / level / strength / endurance
- Starter loadout (local uncommitted intent): hotbar **1 blade, 2 gun, 3 axe, 4 pick**; blade default; gun auto-loads magazine

### 3.6 Combat controls (local uncommitted fixes)

| Input | Action |
|-------|--------|
| LMB | Attack / fire (mouse captured) |
| R | Reload (inventory closed; R still rotates items when bag open) |
| 1–5 | Equip hotbar |
| RMB | Recapture mouse after Esc |

Prior bug: attack was V/B; hotbar not synced to clients; magazine stayed 0 on equip.

### 3.7 Audio system (local uncommitted / partially staged)

**Library layout (curated, in git path `assets/audio/`):**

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
| **Total** | **~444** (~529 MB) |

**Docs / machine data:**

- `assets/audio/AUDIO_LICENSES.md` — pack licenses (CC0 vs royalty-free vs **flagged**)
- `assets/audio/audio_manifest.json` — id, path, category, source_pack, looping, status  
  - `version` field currently **0.0.4b**  
  - **~38** assets `status=implemented` (wired in `AudioManager.EVENT_BINDINGS`)  
  - remainder `not_implemented` (library reserve)

**Playback (`game/audio_manager.gd`):**

- 2D pool: UI SFX + music + soft global ambience bed
- 3D pool: `AudioStreamPlayer3D` for spatial events (footsteps, combat, harvest, pickup, …)
- World beds: factory / campfire / wind emitters spawned into current scene
- Dedicated server: RPC spatial/event playback to clients; headless does not audibly play
- Staging **outside git** (`.gitignore`): `assets/sounds/`, `assets/music/`  
  - Includes full Factory/Industrial/Kenney trees + `sonniss_gdc2026_inbox` (~multi-GB)  
  - Policy: import ≤ ~12 MB/file into `assets/audio/`; keep huge beds local only

**Tooling:**

- `tools/sort_audio_inbox.ps1` — inbox → curated tree + manifest rebuild
- `tools/AUDIO_INBOX.md` — drop-zone workflow
- `.cursor/rules/audio-inbox-sort.mdc` — agent guidance

### 3.8 Ops / debug

- `play.ps1`: headless `--server` + two windowed clients
- `tests/results/server_playtest.log`: periodic server console export (ERR/WARN/OUT)
- Tests: `run_tests.gd`, `run_survival_tests.gd`, inventory acceptance + net probes  
  - Last local run: **unit OK**, **survival OK** (after hotbar/combat test updates)

---

## 4. Known issues / risks

1. **Uncommitted milestone:** Spatial audio + combat UX + expanded library risk being lost if not committed/pushed soon.
2. **Repo size:** ~529 MB audio in tree; GitHub LFS may become necessary if library grows.
3. **Sonniss / VD Sounds licensing:** royalty-free with redistribution limits; public repo = “game assets” vs “sound library” nuance — keep full dumps out of git (already policy).
4. **Unlabeled RPG SFX:** still **flagged** for manual license review.
5. **Missing packs (never found locally):** “The World Fell Silent”; named “RPG Sound Effect Pack” archive (only loose oggs).
6. **Multiplayer path bugs (partially addressed):** anonymous `Resources/@Node3D@N` RPC failures — resources now named `Resource_<id>_<n>`; re-verify in playtest log.
7. **Hitscan layer:** players and enemies both layer 2 — may hit peers; consider dedicated enemy layer.
8. **Audio coupling:** some gameplay RPCs call `AudioHooks` on server (fine with RPC-out); footsteps local-only.
9. **Kenney kit zips:** previously tracked under `assets/`; gitignore now has `*.zip` — avoid accidental mass-deletion commits.
10. **No Audio buses / mixer UI yet:** everything on Master; no mute categories, ducking, or occlusion.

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

---

## 6. Suggested questions for Copilot (architecture advice)

1. **Milestone packaging:** Commit/push as single `build-0.0.4b` (spatial + library finalize + combat controls), or split audio assets vs gameplay wiring?
2. **Audio architecture next:** buses (Music/SFX/UI/Ambience/Spatial), `AudioListener3D` policy, and whether world beds should be scene-placed nodes vs spawned from code.
3. **Multiplayer audio authority:** best pattern for predicted local SFX vs server-confirmed spatial events without double-plays.
4. **Combat systems:** enemy collision layers, firearm ballistic fidelity, melee hurtboxes vs cone checks.
5. **Content pipeline:** keep growing `assets/sounds` staging + sorter, or move to Godot AssetLib-style packs + CI size budgets?
6. **World expansion:** graduate `test_range` into streamed scenes without breaking MultiplayerSpawner paths.
7. **Save/persistence:** inventory + economy are runtime; when to introduce server-side persistence?
8. **Test strategy:** expand survival/net probes to cover attack/reload/hotbar sync and audio no-op on headless.

---

## 7. Recommended near-term backlog (opinionated starting point)

**P0 — Ship hygiene**

- Commit + push `build-0.0.4b` with only validated paths (exclude `.cursor/`, staging dumps, accidental zip deletions)
- Confirm `21156fb` (0.0.3a) is on GitHub
- Playtest checklist: LMB melee, `2`+LMB gun, `R` reload, spatial falloff near factory/campfire, `server_playtest.log` clean of Resource path errors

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
| `assets/audio/audio_manifest.json` | Asset index |
| `assets/audio/AUDIO_LICENSES.md` | Legal |
| `tools/sort_audio_inbox.ps1` | Import pipeline |
| `net/session.gd` | Input map + net session |
| `net/server_console_log.gd` | Playtest diagnostics |
| `scenes/player/player.gd` | Combat, hotbar, inventory, hooks |
| `scenes/world/test_range.gd` | Prototype level composition |
| `game/game_data.gd` | Items/resources/loot/XP registration |
| `tests/run_tests.gd` / `run_survival_tests.gd` | Regression gates |

---

## 9. One-paragraph status (pasteable)

Industrius Nature is a Godot 4.8 server-authoritative multiplayer prototype with working inventory, trading, gathering, PvE combat, and XP on a single test range. Build 0.0.3a added a curated licensed audio library under `assets/audio/` with a JSON manifest; local (mostly uncommitted) 0.0.4b work expands that library to ~444 files, adds `AudioManager` with 2D + spatial playback and world ambience beds, fixes combat hotbar/reload/LMB controls, and logs dedicated-server output to `tests/results/server_playtest.log`. Full Sonniss/source dumps stay gitignored under `assets/sounds/`. Next decisions needed: commit/push packaging, audio bus architecture, enemy collision layers, and whether to deepen combat/audio fidelity or expand world/persistence next.

---

*End of handoff. Ask Copilot for a prioritized architecture plan and a concrete next-milestone spec compatible with server authority.*
