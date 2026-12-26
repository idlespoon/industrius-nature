# Saffra: where it stands

State on 26 December 2026, 3:30 AM New York time. Whether it goes into the 9:00 AM build is decided at 4:45 AM.

Tested without a window, before the merge onto e16fb87a (last run at a1273d56):
- Ground tiles, arrivals, places, jobs: run_wide_ground_tests, run_places_tests, run_job_tests.
- Far edge: run_far_edge_tests (vehicle guns, driving, a camp, a dropped item, a house).

Not tested:
- Nothing has been run since the merge onto e16fb87a (5c7876a4). The files are not imported either.
- Saffra has never been seen on screen.
- The camera fix in wide_site.gd. Without it that merge draws no ground.
- scenes/space/wide_meadow.gd. It needs scenes/look from claude/project-thread-qo7wzg.
- The film and the play-through: tools/film_saffra.sh, tools/play_saffra.sh.
- Hand weapons at the far edge, and how a second player sees somebody there.

Next: import, rerun the suites above, then `tools/window_turn.sh 3 bash tools/play_saffra.sh 7911 views drive_scout_rover drive_interceptor`.
After that merge the look branch. Conflicts to expect: ground.gdshader (take theirs, it has the tracks) and tests/places_walk.gd.
