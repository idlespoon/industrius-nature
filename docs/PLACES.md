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
