# Persistence Architecture — Build 0.0.5

**Status:** Approved for implementation (Phase 1 audit complete, 2026-12-17)  
**Baseline:** unit tests OK prior to changes · working tree had unrelated `docs/COPILOT_HANDOFF.md` / `.cursor/` (left out of this milestone)

## 1. Audit findings (runtime state)

| Domain | Current keys / shape | Persist? |
|--------|----------------------|----------|
| Player bag | `InventoryGrid` with `to_dict`/`from_dict` (uid, def, qty, rotated, x/y) | Yes |
| Credits | `Economy._wallets[peer_id]` — **peer-scoped, wiped on disconnect** | Yes (re-key to character) |
| Progression | `level`, `xp`, `strength`, `endurance`, `Health`, `magazine`, `equipped_uid`, `hotbar` | Yes |
| Position | CharacterBody3D transform | Yes (reconnect convenience) |
| Storage crate | `InventoryGrid` + `snapshot()` | Yes |
| World drops | `WorldItems` via MultiplayerSpawner; item uid as node name | Yes |
| Resources | `Resource_<id>_<n>` names; `durability`, `depleted`, `_respawn_left` | Yes |
| Trades | Ephemeral `TradeSession` | No (cancel on disconnect; settle atomically then save) |
| Identity | **Only ENet `peer_id`** | Must add stable `character_id` |

Item serialization is already DB-ready (`ItemInstance` / `InventoryGrid`). Spawner frees the player and **`Economy.clear_peer`** on disconnect — progress is lost today.

## 2. SQLite evaluation (Godot 4.8 headless)

- **godot-sqlite** (2shady4u) supports Godot 4.x, Windows/Linux, and dedicated/headless use, with caveats: GDExtension packaging on export, glibc ≥ 2.35 on older Linux servers, DB must live **outside** the PCK.
- For 0.0.5 MVP on this Windows + `--headless` workflow, a **JSON file backend** avoids native binary risk while still meeting atomicity via journal + temp-file rename.
- **Storage abstraction** (`PersistStore`) allows a future `SqlitePersistStore` without gameplay changes.

**Decision:** Ship `JsonPersistStore` as default; keep schema document-oriented so SQLite tables can mirror the same documents later.

## 3. Architecture

```
Gameplay (server only)
    ↓ dirty marks / load requests
Persist (autoload)  →  PlayerIdentity  →  PersistStore (interface)
                              ↓                    ↓
                     peer ↔ character_id     JsonPersistStore
                                              user:// or --persist-dir
```

### 3.1 `PersistStore` interface

- `open(path) / close()`
- `get_document(collection, id) → Dictionary`
- `put_document(collection, id, data)`
- `delete_document(collection, id)`
- `list_ids(collection) → PackedStringArray`
- `begin_transaction() / commit_transaction() / rollback_transaction()`
- Atomic multi-document commit via write-ahead journal, then fsync-style replace

### 3.2 Collections

| Collection | Key | Payload |
|------------|-----|---------|
| `meta` | `world` | schema_version, world_id, updated_unix |
| `accounts` | token_fingerprint | character_id, created_unix (**dev auth**) |
| `characters` | character_id | full player blob |
| `world` | `state` | storages, resources, drops |

Schema version: **1**.

### 3.3 Player identity (dev-only MVP)

- CLI: `--character <id>` and `--dev-token <secret>` (clients).
- Server maps `peer_id → character_id` after `claim_character` RPC.
- Ownership: stored `accounts[sha256(token)] → character_id`. New characters bind the token; reclaim requires the same token.
- **Not production auth.** No passwords, no accounts service, no anti-cheat beyond token match. Documented in register + Session help.
- Client-supplied `character_id` alone never loads another player’s blob.

### 3.4 Economy

Re-key wallets to **`character_id`**. Peer lookups go through Identity. Disconnect clears peer mapping but **does not** erase wallet (persisted).

### 3.5 Lifecycle

- Load character on successful claim + spawn  
- Autosave interval (default 30s) for dirty characters + world  
- Save on disconnect (before free)  
- Save on `NOTIFICATION_WM_CLOSE_REQUEST` / tree quit (server)  
- On boot: open store, recover journal, load world onto scene entities  
- Dirty flags avoid full rewrite when idle  

### 3.6 Transactions

- Trade settle, transfer, grant, credit change: mark dirty; `Persist.commit_related([char_a, char_b], world?)` writes one journaled batch  
- Failed write → rollback in-memory where possible; refuse to acknowledge success to clients if persist failed after mutation (log + retry once)

### 3.7 World entity IDs

- Resources: existing `Resource_<id>_<n>`  
- Storage: stable `entity_id` export / `storage_<name>`  
- Drops: item `uid`  

## 4. Out of scope (0.0.5)

New gameplay, production auth, SQLite backend binary, enemy AI persistence, audio.

## 5. Next after 0.0.5

Build **0.0.6 Industrial Production** (furnace, workbench, recipes, generator goal) as planned.
