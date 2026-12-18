# industrius nature

Two-player prototype. A headless dedicated server simulates characters. Clients send movement input and render the synchronized result.

This build has a survival yard, a Kenney protagonist with idle, walk, run, and jump clips, a spring-arm camera, server-spawned players, collision, interactions, and a server-authoritative tetris inventory.

### Session retention policy (Build 0.0.3)

Player bags exist only while that player's body is connected. Disconnect despawns the character and discards their bag. Shared storage containers and world items remain on the dedicated server for the live session. Reconnecting creates a new character with the starter kit. Durable player vaults wait for the database persistence milestone.

Later multiplayer work, after this loop is solid: client-side prediction and reconciliation, interpolation for remote characters, and stricter checks for input rate, jump timing, and impossible motion.

## Requirements

Godot 4.8. The binary used for the automated runs is:

`C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64.exe`

## Launch

Double-click `Play Industrius Nature.bat` on the Desktop, or `play.bat` in this folder. That starts the server and two clients.

Open three terminals if you want to launch them yourself.

```powershell
$godot = "C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64.exe"
$project = "D:\Program Files (x86)\Grok\Projects\IN"

# Dedicated server. Headless with no extra flags also starts the server.
& $godot --headless --path $project -- --server

# Client A
& $godot --path $project -- --client --window-x 40 --window-y 40

# Client B
& $godot --path $project -- --client --window-x 700 --window-y 40
```

The game window can also be opened with no arguments. It shows a connect menu aimed at `127.0.0.1:7777`.

WASD moves, Shift sprints, Space jumps, E interacts, Tab opens inventory, T starts a nearby trade, R rotates a held item, Q drops, X splits, F/Ctrl-click quick-transfers, Z sorts, 1-5 bind hotbar slots, the mouse looks, and Esc releases the mouse. Players start with 100 credits.

## Tests

```powershell
$console = "C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64_console.exe"
$project = "D:\Program Files (x86)\Grok\Projects\IN"

& $console --headless --path $project --script res://tests/run_tests.gd
& $console --headless --path $project --script res://tests/run_inventory_acceptance.gd
& $console --headless --path $project --script res://tests/run_survival_tests.gd
& $console --headless --path $project --script res://tests/run_persist_tests.gd
& $console --headless --path $project --script res://tests/run_icon_tests.gd
& $console --headless --path $project --script res://tests/run_inventory_net_probe.gd
& $console --headless --path $project --script res://tests/run_net_probe.gd
```
Combat/gathering: V attacks, B reloads, G/1-5 equip hotbar, E harvests with the required tool equipped.

UI icons (0.0.5a): place the Unity **Low Poly Icon Pack** under `assets/Low Poly Icon Pack/`, then run `tools/import_icon_pack.ps1` and `tools/rebuild_icon_manifest.ps1`. Pack PNGs stay gitignored (Asset Store EULA); `IconRegistry` + `icon_manifest.json` ship in git.

`run_tests.gd` checks movement, launch args, collision, interaction, and inventory primitives. `run_inventory_acceptance.gd` runs the Build 0.0.3 supply-transfer acceptance scenario against the authoritative inventory APIs. `run_inventory_net_probe.gd` runs a two-client networked inventory transfer, race, and disconnect check. `run_net_probe.gd` starts a server and two clients and checks that both players appear on the server and on each client, that one client's movement is visible to the other, that a disconnect removes that character, and that the remaining client still moves.
