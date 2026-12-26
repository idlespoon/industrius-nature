# What's new: one small file for every change a player can notice

The main menu shows these files under "What's new", newest first. Every change that adds, changes, fixes or
removes something in the game brings its own file in the same commit. Nobody edits anybody else's file, so
branches never clash.

**Name:** `YYYY-MM-DD_HHMM_short-name.txt`, New York time, small letters and hyphens. The name gives the order and the date.

**Content:** the build first, then one line for each change.

    build: 0.2.0a
    added: You can now build houses on open ground on every planet.
    changed: The saber starts switched off. Press its key to light it.
    fixed: Disconnect takes you back to the main menu.
    removed: The races on the planets.

- The words before the colon are only `build`, `added`, `changed`, `fixed`, `removed` or `none`.
- Write for a player: what they see or can do, in plain words, one sentence or two, at most 200 characters.
  No file names, class names, branch names, commit numbers or people.
- Nothing a player can notice? Then one line `none: why` instead. The menu does not show it.
- An old line is never rewritten to match a later change. The later change gets a file of its own.

`tests/run_updates_tests.gd` fails when a file is malformed, and when a branch changes `scenes`, `net`, `game`,
`items` or `art` compared with the shared branch without bringing a file here.
