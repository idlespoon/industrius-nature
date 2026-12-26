# Resource scanning and extraction

Written on 2026-12-26 for the 9:00 AM build, protocol 39. The rules are in the files named below; this page says why.
Tests: run_strata_tests (deposits, varieties, money), run_works_tests (machines, feeding, a save), and
tests/strata_duo.sh <port> [window] for the whole way with two players and a restart.

## What M asked for
- No hidden clues for ore, water, fuel and the like. An intuitive scanning device and process instead.
- Scanning is a skill that grows with use.
- Many materials with named varieties. A recipe that asks for a type takes any variety of it.
- The same for other resources too.
- Pump jacks, wells and extractors are built, installed and powered over deposits. They fill an inventory over time and
  feed other machines by themselves. Some products take hours, depending on quantity and how much raw material comes in.

## Materials: items/variety.gd and game/strata.gd (new)
- A variety is its own item id: "iron_ore~talvek". Server and clients register the same fixed list right after
  Crafting.install() (net/journal.gd, _ready). About 6 names a type; size, icon and price come from the plain item.
- New raw materials: crude_oil, raw_gas, silica, titanium_ore. Products: refined_fuel, polymer, silicon_wafer,
  titanium_ingot. Water, scrap, stone and resin have no varieties.
- InventoryGrid.count_def and consume_def with a plain id accept every variety, so quests, shops, building and recipes
  need no change. Plain and poor pieces go first; weapons and armor take the best first.
- Products keep the variety by its name: ore, ingot, plate, steel, wire.
- Three traits from 1 to 100. Above 40 they help, below that a variety is as good as plain:
  purity (up to 25% extra output), strength (up to +1 on the gear quality roll), energy (bench jobs up to 20% faster,
  fuel burns up to 40% longer).
- A saved variety that no longer exists becomes the plain material. Check this in ItemInstance.from_dict, Works.clean
  and the materials case in Journal.load_blob.
- Look out for code that uses exact ids: the case (stow, held, spend, _case_takes, journal_pages._case), company.gd 487
  and 575, people_page.gd 124, structure_panel.gd 340 (price), production_manager._consume_inputs.

## Where things lie
- Main ore, water and gas come straight from Riches.richness, so the landing screen stays right.
- Other materials get their own deposits with their own seeds, Frontier.number_of(site + ":strata:" + material).
  Never add draws to Riches.spots(): that moves every deposit. After the 9:00 build deposits must not move at all.
- Two varieties for each material and world. Worlds farther out tend to have better ones.

## Scanner: net/prospecting.gd (child of Journal), scenes/quests/scanner_hud.gd (new)
- {scan} opens a list of what this world has. Choose one and it scans. After that {scan} scans again where you stand,
  holding it takes a sample, and {scan_choose} (Comma; P calls a vehicle) opens the list. "How it works" there is the
  guide, open by itself for the first scans.
- Console: "prospect crude oil" goes to the best deposit of this world with deeds for the machine, a generator and a
  refinery and 40 fuel; "prospect rank 5" sets the skill.
- The answer: a heat map on a small round map and as glowing dots on the ground, a beam on the best place with name,
  percent and metres, and a reading under your feet that changes as you walk. With nothing near, it says which way to go.
- The server answers with a 25 x 25 grid. Reach 60 m + 8 m a rank, x1.35 with scanner_mk2, x1.8 with scanner_mk3.
- Skill "prospecting" in Professions.MASTERIES, saved in state.mastery. Rank adds reach, finer steps and better samples.
- Sampling: 6 seconds standing still, gives pieces of the variety and shows its traits. Keep it below 1.5 credits a second.
- Each scan also runs Journal.scan(player) quietly. Secrets still show, readings still count (50 m apart), and
  A Garden of Light, The Blank Spaces, survey contracts, Keep listening, Something Green and Old Bones can be finished.
- Refuse scans in rooms at y 1000, in rifts and aboard ships.

## Machines: game/works.gd and net/works.gd (this thread owns both now)
- New types pumpjack (crude oil), gas_tap (gas), refinery (long jobs). Each needs TYPES and WORKS in
  structure_catalog.gd, plus MOST, NEEDS and TINT, and a look in a file of our own.
- works.ground(type, point) returns the scanned material and variety; mines take the richest ore at that point.
- Feeding belongs in Works._step, before the work of each 300 s step. Factories and refineries draw what their order
  needs from the stores of their power group, and a generator draws refined_fuel. A switch for each machine, and an
  order that keeps going.
- Refinery jobs of 1 to 10 minutes a piece, so a batch of 20 to 50 takes hours. Factories cool with water, refineries don't.
- Deeds for the new machines at the land office and as recipes.

## Limits to keep
- A factory recipe never sells for more than its inputs cost. Three mines earn at most 250 credits an hour. Hold two
  refineries to about 300 (run_strata_tests prints it).
- A generator gives 12, enough for a pump jack 3, gas extractor 2, well 2 and refinery 4. Four for each owner.
- A scan or sample teaches again only 25 m away from the last one of the same material.
- Sharing: work.share, set by the owner. works.helps() says who: the owner's company from rank member up, and members of
  the settlement around the machine when the owner belongs to it too. They may take, supply and fuel, nothing else.
- The company store keeps varieties apart; all varieties of a material share the room of that material.
- One go and many small steps give the same result (run_works_tests). Catch-up is at most 72 hours.
- Machine numbers 200 to 439 are shared with settlement markers. Keep edits in net/structures.gd small.
- Lunite, cobalt and cryo deposits stay on the surface; Moon Metal, A Small Warmth and The Last Relay need them.
- Riches.MAP_SHOWS_SPOTS stays true until the scanner is in the build.

## What others see
- scenes/quests/scan_gear.gd: a wrist scanner and a sample drill. prospecting._show() tells players within 90 m.

## Not done yet
- Ore picked up from the surface is always plain.
- Somebody a machine is shared with cannot give it orders.

## Notes from other threads
- Quests thread (claude/project-thread-86hxit): the old pulse is Journal.request_scan() and scan(); wild plants and
  relics are in net/homestead.gd scanned(), hollow walls in net/rifts.gd echoes(). homestead.gd is not in ee6c98eb.
- Planets thread (claude/project-thread-yxep2z): the landing map will show three bars a site; finding deposits is the scanner's job.

