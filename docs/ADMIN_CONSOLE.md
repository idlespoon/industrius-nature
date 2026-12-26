# Admin console

For debugging and quick testing until the full release. Press the key left of 1 (`~` on an American keyboard) to open and close it. Esc closes it too. Another key can be chosen in Settings, Controls.

## First use

1. Start the game with `Play_Galaxy.bat`. Games started from the main menu have no test tools.
2. Press `~`, type `admin` and press Enter.
3. Choose a password of at least 6 characters and type it again. It is not shown.

From then on, `admin` asks for that password once each time you join. Forgotten? Delete `admin_password.cfg`; the console says where it is after a wrong try. `password` changes it.

## Typing

- Tab completes commands and names, and pressing it again goes through all that fit. Up and Down bring back earlier lines.
- Names can be shortened as long as only one thing fits: `tp oriel`, `give iron plate 20`.
- `help` lists everything, `help tp` explains one command, `find relay` looks for a name everywhere.

## Commands

| For | Type |
| --- | --- |
| Items | `give item [count] [quality]`, `take item [count]`, `ammo` |
| Credits | `credits 500`, `credits -200`, `credits set 1000` |
| Places | `tp` with a site, person, spot, camp or player, or with `quest`, `ship`, `home`, `back` or three numbers; `where` |
| Rifts | `rift` opens one and takes you in, `rift cinder 3` at a site and depth, `rift leave` |
| Star systems | `systems` lists them with numbers, `systems 2` shows the worlds in one, `jump 2` or `jump kestrel` takes your ship there with you aboard |
| Ship | `ship site` docks it there, `fuel` fills and repairs it |
| Quests | `quest list`, `quest start name`, `quest step name 2`, `quest next`, `quest finish [name] [choice]`, `quest reset name`, `quest track name` |
| Progress | `level`, `xp`, `class`, `talents`, `mastery`, `rep`, `blueprint`, `fabrication` |
| Survival | `heal`, `god`, `free` (free building and crafting, the old F9) |
| World | `spawn enemy [rank] [level] [count]`, `kill`, `vehicle name`, `despawn`, `time`, `weather` |
| Buildings | `building list`, `building go 3`, `building new cabin`, `building finish`, `building clear 3`, `building menu` (F10) |
| Settlements | `settlement` lists them, `settlement new name` founds yours with everybody hired, `settlement days 3` lets days of pay and sales pass, `settlement go`, `settlement staff` |
| Looking closer | `state [person]`, `slow 0.3` (only while you are alone), `stamina` (once the game has it) |
| Bugs | `report what is wrong` saves a picture, the place, the build and the last log lines on your computer. `report open` shows the folder. Nothing is sent. |
| Other | `players`, `find`, `password`, `clear` |

`time` turns the clock of the game for everybody: on worlds with a day and a night, lamps and people follow. It stands still until `time off`. On other worlds, and for `weather`, only the look changes.

`home [class]` goes to the home world of a class and starts its missions over. `pod up`, `pod down [site]` and `pod skip` ride between the ground and your ship. Both answer that the game does not have them yet where that is so.

Worlds beyond the map are built when somebody goes there, so `tp` and `ship` take a moment longer for them.

Quest rewards are real: finishing a quest again after `quest reset` pays again.

## For developers

`net/dev_commands.gd` holds the list and one `_do_<name>` function for each command. `net/dev_console.gd` decides who may use it, on top of `Session.cheat_sender_allowed`, and `net/admin_password.gd` keeps the password. `tests/console.sh` types every command on a real server.

## Ten lines for testing the new things

Open with `~`, type `admin`, then:

1. `home vanguard` goes to the home world of a class and starts its first mission over. `home` alone does it for your own class.
2. `pod up` rides to your ship and `pod skip` arrives at once. `pod down cinder` takes ship and pod to another world.
3. `rift cinder 3` opens a rift at depth 3 and takes you in. `rift leave` brings you out.
4. `tp halcyon_w0` goes to an uncharted world. The first time takes a moment. `systems 3` names more of them. `landing` lists its landing sites and `landing 3` takes you to the third.
5. `tp windbreak` goes to a far place on Saffra. Others: `saltglass`, `longshadow`, `ferrys_end`, `red_antenna`, `far_gate`.
6. `building new generator`, `building new mine`, then `building finish` lets your machines work two days ahead.
7. `give pulse_rifle relic` gives a weapon or armor by name and quality. Tab completes names.
8. `god on`, then `spawn raider elite 5 2` for a fight. `despawn` clears up.
9. `time night` and `weather storm` change the light. `time off` and `weather off` end it.
10. `report what is wrong` saves a picture and the last log lines on this computer. `quest next` skips a step that is stuck.
