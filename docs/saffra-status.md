# Saffra: where it stands

State on 26 December 2026, 8:00 AM New York time. Final game version from this work: c4d57780.

Passed without a window:
- Suites, on different commits of that night: run_wide_ground_tests, run_far_edge_tests, run_skyfall_tests, run_structure_tests, run_places_tests, run_job_tests, run_strata_tests, run_works_tests.
- On c4d57780: run_vehicle_tests, run_updates_tests, run_steep_hill_tests (24 fast drives over the hill at (-440, 255)).
- tools/play_ore_run.sh on c4d57780, a real connection: call the rover, drive 598 m, get out, scan, sample.
- Landing by pod on d6f54ea4: SERVER=pod_host POD_SITES=saffra HEADLESS_PLAY=1 LIMIT=420 bash tests/tour.sh 7921 saffra_pod pods

Filmed before the shared look was merged: a rover's drive, a low flight, both mechs.

Known faults and open points:
- A rover once stayed under the ground on that hill (8e6b3565). The old code only reproduced dips of up to 0.95 m, so the cause is a best guess. vehicle.gd now holds every ground and air vehicle within 0.3 m of the surface there.
- Off the tracks, hills and boulders stop a rover often: 12 times on 598 m for a scripted driver that goes straight.

Not checked here:
- Saffra on screen with the shared grass, trees and ground (the starships thread saw them show up).
- Crash sites on screen: tools/play_salvage.sh <port> <vehicle> saffra
- Tiles popping in, frame by frame. Vehicle sounds by ear. How a second player sees vehicles there.
- Wheel dust since its colour changed.

Next: TURN=_4 FILM_TIME=570 bash tools/window_turn.sh 40 bash tools/film_saffra.sh views drive_scout_rover
