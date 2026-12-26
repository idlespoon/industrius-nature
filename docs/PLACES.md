# Hand-made places

Each landing site can have a scene in `scenes/places/<site>.tscn`. The site loads it as its child `Places`,
on the server and on every client, with the same node names. Positions are metres from the middle of the site.

| Site | Town | Landmark | Hidden interior |
|---|---|---|---|
| Cinder | Anvil Camp | The Ring | Deep Nine, by lift; Station Three, by a hatch under the fallen dish |
| Rustfall | Sandgate | The Meridian Dawn and its lower hold | The Cistern, down the Old Well; the twelfth ship, by a hatch in a dune |
| Frosthollow | Hearthline | The Singing Field | The Glass Caverns, through the Split; the wheel, by the lift at the drill |
| Glowmire | Lanternroot | The Last Relay | The Sleeper's dream, by a door in its side; the Rootcellar |
| Meridian Station | Freeholders' Row | The Loose Berth | The hold, by a loose vent or a sticky hatch |

## Adding to a place

- `scenes/places/place.gd` holds the building blocks: `art`, `prop`, `block`, `tube`, `skin`, `arc`, `room`,
  `hall`, `cavern`, `person`, `cache`, `passage`, `camp`, `anchor`, `light`, `motes`, `hum`.
- Call `zone(name, middle, reach)` before adding art. A zone is built the first time the camera comes within
  reach, and hidden outside it.
- `clear` and `clear_way` keep random props away. The pads (z 10 to 45) and the parked vehicles stay free.
- `anchor(id, at, yaw)` marks a spot for the quests: giver, board, vendor, landmark_1 to 4, secret_1 to 3,
  terminal_1, terminal_2, vault, or the id of one quest spot.
- `sky_globe` hangs a world in the sky of a site.
- Interiors sit about 46 m below the site and are reached with a `passage` each way.

## Checking

- `tools/world/check.sh <site>` parses the scene, then checks that people, chests, doors and anchors can be reached.
- `tests/places_walk.sh <port> <site> [routes|doors|people]` starts a real server and one client that walks there.
  `WALK_ROUTE="name"` picks one route.
- `tools/world/shots.sh <site> <folder> "name:x,y,z>x,y,z;..."` takes pictures from one point towards another.

## Life on the sites

`scenes/places/life.gd` moves what is not part of the game: passers-by, small animals, flocks, weather and the sound
of the air. It runs on clients only. A site fills it in from `_life()` with `walker`, `critters`, `animals`, `flock` and `sky`.

- `tools/world/find_way.gd -- <site> "x,z x,z ..."` works out a clear way for a walker.
- Weather follows the clock, so all players share it. `LIFE_STORM=1` in the environment forces the worst of it.
- `scenes/places/sound_box.gd` makes the sounds from arithmetic. There are no sound files to install.

## Day and night

`scenes/places/day.gd` holds the clock and the looks. A day lasts 24 minutes, 15 with the sun up and 9 without.
`hour()` gives the time of day (0 to 24, sunrise at 6, sunset at 18), `sun()` the direction to the sun, `light()` 0 at
night to 1 by day, `is_night()` the obvious. All four are static and read the computer's own clock, so every player sees
the same hour as long as their computers show the right time. `life.gd` applies the look of the hour on Cinder, Rustfall,
Frosthollow and Glowmire; the station and everything below the ground stay as they are. `lamp()` posts are dim by day and
brighter at night, and half of the passers-by go home. Set `DAY_HOUR=0` to see any hour in pictures and walks.

## Uncharted worlds stay the way they are

Version 1 of the ground is what players build on, so it must never change for a world somebody has built on.

- The shape comes from `game/frontier.gd` (number, yards, landing sites), `scenes/space/planet_site.gd` (`height()`) and
  the order in which `scenes/places/wild.gd` draws random numbers. A new random call before `_flora()` moves everything
  after it: use a generator of its own for anything new.
- The engine's noise (`FastNoiseLite`) and its random numbers are part of version 1 as well. After an engine update run
  `tests/run_world_print_tests.gd` first. If it fails, the ground has moved under people's houses.
- To make different ground, raise `Frontier.VERSION` and keep the old way for older worlds. `net/wilds.gd` remembers the
  version of every world that has buildings.

## Pictures and clipping

- `tests/world_gallery.gd` takes pictures without a server. `AT="name:x y z:x y z;..."` puts the camera anywhere.
- `tests/run_clip_tests.gd` looks at what `place.gd` puts up, `tests/run_valley_clip_tests.gd` at the home valley and at
  Meridian's deck and hall (`-- outpost 1/2`, `facility 1/2`, `meridian`).
- Models that many nodes share must be held in a static dictionary. `load()` alone reads them from the disk every time.
  `--verbose` prints each reading as "Loading resource".
