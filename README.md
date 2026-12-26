# industrius nature

Two-player prototype. A headless dedicated server simulates characters, inventory, combat, and manufacturing. Clients send input and render the synchronized result.

**Every change a player can notice brings a note.** Add one small text file to `updates/` in the same commit; the main menu shows it under What's new. The format is in [updates/README.md](updates/README.md), and `tests/run_updates_tests.gd` fails when a note is missing or malformed.

Build 0.2.0a turns the valley into one stop in a galaxy: every player has a walkable starship, five star systems to jump between, planets and a station to land on, asteroid mining and raiders. It needs protocol 18 on both client and server.

Build 0.1.1b.R4 adds a Play on this PC button that starts and joins a local game, rests feet on the ground, drops slow computers less easily, and lets a player who crashed come straight back. It needs protocol 16 on both client and server.

Build 0.1.1b.R3 adds chop, mining, and gunshot sounds timed to each swing and shot, slows walking, jogging, and sprinting by about 14 percent, and redraws the inventory with larger item art, a details pane, and icon hotbar slots. It needs protocol 15 on both client and server.

Build 0.1.1b.R2 aims shots at the crosshair, including up and down, stops shots, melee, and enemy attacks at walls, smooths enemy movement, and blends small position corrections. It needs protocol 14 on both client and server.

Build 0.0.9a improves character movement, combat presentation, social tools, and the test range. WASD jogs, Ctrl walks, Shift sprints, C crouches, Z prones, and holding Space against a wall climbs. Jump height rises while Space stays held. Esc opens the in-game menu, Alt frees the cursor, T opens chat, V is push-to-talk, and Y starts a trade. Peer numbers stay above each player. The Esc menu and the main menu both choose a character model and skin.

Build 0.0.9 adds modular construction and the Industrial Outpost settlement project. Press B to enter construction mode, aim the preview, R rotates, the mouse wheel cycles pieces, 1-6 choose a category, left-click requests placement, and Esc leaves build mode. H repairs a focused structure, X dismantles it, P cycles permission, and L locks a door.

Build 0.0.8 adds a Windows client package and a connection menu for invited external playtests. The windowed game opens that menu. Enter a server address, UDP port, and character name. The first join receives a server-issued credential stored on that computer. A display name is not authentication. The current local playtest build is 0.2.0a, protocol 18. See `docs/HOSTING.md` and `docs/SECURITY_0_0_8.md`.

Build 0.1.0a.R3 keeps the Quaternius character pipeline and repairs stance toggles, inventory icons, stack merging, recipe cards, equipment holds, and NPC facing. C toggles crouch and Z toggles prone. Climbing stays disabled. Details are in `docs/0_1_0A_R3_REPORT.md`.

Build 0.1.0c adds inventory kits for placeable objects, object pickup, a readable outpost quest tracker, a longer experience curve, stationary dialogue NPCs, and shared quest, craft, skill, class, and bank screens. The key left of 1 (`~`) opens the admin console for testing, which replaced the F9 key: see `docs/ADMIN_CONSOLE.md`. Build 0.1.0c.R1 seats objects and feet on foundations, counts outpost pieces, and opens settlement privacy with O. Build 0.1.0c.R2 completes the outpost quest with a reward dialog, seats and animates doors, enlarges chest and container storage, opens the bank as a large scrollable inventory, and reserves a username with a 4-digit number. Build 0.1.0c.R3 opens the bank from Iris and a bank vault, shows the shipping container and bank as long scrolling columns, steadies a standing character, seats held items in the fist at 90 degrees off the arm, seats the soles on foundations, and seats crafting machines on the cabin and factory floors. Details are in `docs/0_1_0C_REPORT.md`. Raw Quaternius files stay out of Git.

Build 0.0.7a keeps that manufacturing loop and presents inventory and stations as compact floating windows. The UI uses a 960x540 canvas that scales with the window, Tab opens and closes the active inventory or station panel, and compatible stacks merge on pickup, placement, and transfer. The inventory window shows carry weight, slot capacity, credits, and selected-item details. Station screens show the player bag, station input and output, recipe requirements, and the production queue together. Narrow windows switch the station panel to Bag, Station, and Recipes tabs.

## Session and persistence

Launching with `play.bat` claims characters `alpha` and `bravo` with development tokens. Disconnect saves that character and the world together. Reconnecting with the same character id and token restores the bag, credits, progression, and position. Shared storage, stations, production queues, and the generator project stay on the dedicated server.

Identity is a development token, not production authentication. The store is JSON behind `PersistStore`.

## Requirements

Godot 4.8. The binary used for the automated runs is:

`C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64.exe`

## Launch

Double-click `Play Industrius Nature.bat` on the Desktop, or `play.bat` in this folder. That starts the server and two clients.

```powershell
$godot = "C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64.exe"
$project = "D:\Program Files (x86)\Grok\Projects\IN"

& $godot --headless --path $project -- --server --persist-dir "$project\tests\results\persist_play"

& $godot --path $project -- --client --character alpha --dev-token dev-alpha --window-x 40 --window-y 40

& $godot --path $project -- --client --character bravo --dev-token dev-bravo --window-x 700 --window-y 40
```

WASD jogs, Ctrl walks, Shift sprints, C crouches, Z prones, Space jumps and climbs, E uses a station, crate, or the generator project, Tab opens or closes the inventory and also closes an open station, crate, or trade panel, T chats, Y trades, V talks, LMB attacks, R reloads, 1-5 equip the hotbar, the mouse looks, Alt frees the cursor, and Esc closes an open panel before it opens the in-game menu.

Manufacturing: open a station with E, move items by selecting a stack and clicking a destination cell, or Shift-click to quick-transfer. Start a recipe from the recipe list. The generator recipe needs level 2. Deliver one industrial generator to the generator project. `--ui-scale` accepts values from 0.75 to 1.5.

## Tests

```powershell
$console = "C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64_console.exe"
$project = "D:\Program Files (x86)\Grok\Projects\IN"

& $console --headless --path $project --script res://tests/run_tests.gd
& $console --headless --path $project --script res://tests/run_0_1_1b_r2_tests.gd
& $console --headless --path $project --script res://tests/run_character_tests.gd
& $console --headless --path $project --script res://tests/run_r3_tests.gd
& $console --headless --path $project --script res://tests/run_r4_tests.gd
& $console --headless --path $project --script res://tests/run_0_1_0b_tests.gd
& $console --headless --path $project --script res://tests/run_character_net_probe.gd
& $console --headless --path $project --script res://tests/run_stance_net_probe.gd
& $console --headless --path $project --script res://tests/run_inventory_acceptance.gd
& $console --headless --path $project --script res://tests/run_survival_tests.gd
& $console --headless --path $project --script res://tests/run_persist_tests.gd
& $console --headless --path $project --script res://tests/run_icon_tests.gd
& $console --headless --path $project --script res://tests/run_inventory_ui_tests.gd
& $console --headless --path $project --script res://tests/run_production_tests.gd
& $console --headless --path $project --script res://tests/run_inventory_net_probe.gd
& $console --headless --path $project --script res://tests/run_net_probe.gd
& $console --headless --path $project --script res://tests/run_persist_reconnect_probe.gd
& $console --headless --path $project --script res://tests/run_production_net_probe.gd
& $console --headless --path $project --script res://tests/run_distribution_tests.gd
& $console --headless --path $project --script res://tests/run_distribution_net_probe.gd
& $console --headless --path $project --script res://tests/run_construction_tests.gd
& $console --headless --path $project --script res://tests/run_construction_net_probe.gd
```

`run_production_tests.gd` runs the recipe chain through the generator and checks duplicate jobs, blocked output, and restart restore. `run_production_net_probe.gd` runs two clients against a dedicated server and restarts that server on the same save.

The isolated animation prototype check is separate from that production list:

```powershell
& $console --headless --path $project --script res://prototypes/animation/run_retarget_check.gd
```

It needs the local ignored UAL copy under `prototypes/animation/local_assets/`.
