# industrius nature

Two-player prototype. A headless dedicated server simulates characters. Clients send movement input and render the synchronized result.

This build has a survival yard, a Kenney protagonist with idle, walk, run, and jump clips, a spring-arm camera, and server-spawned players. Inventory, combat, crafting, construction, vehicles, and persistence are later modules.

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

WASD moves, Shift sprints, Space jumps, the mouse looks, and Esc releases the mouse.

## Tests

```powershell
$console = "C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64_console.exe"
$project = "D:\Program Files (x86)\Grok\Projects\IN"

& $console --headless --path $project --script res://tests/run_tests.gd
& $console --headless --path $project --script res://tests/run_net_probe.gd
```

`run_tests.gd` checks the movement step and the launch arguments. `run_net_probe.gd` starts a server and two clients and checks that both players appear on the server and on each client, that one client's movement is visible to the other, that a disconnect removes that character, and that the remaining client still moves.
