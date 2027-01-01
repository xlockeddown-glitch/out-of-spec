# On-foot areas (slice 320)

An on-foot area is a small walkable room or maze entered through a hatch and left the same
way. The rover stays parked where it was; leaving swaps back to the scene that opened it.
Every number and look here is a [PLACEHOLDER].

## Adding an area (data only)

1. Write a static factory that returns a `WalkArea`, like `MineCrawl.build()` in
   `scripts/world/mine_crawl.gd`. Fill in:
   - `id`, `title`, `rows` (`#` wall, `.` floor, `v` ledge), `spawn_cell`, `hatch_cell`
   - `hazards`: `air`, `cold`, `dark`, `falls` (a flag that is off does nothing)
   - `levers` (`id`, `cell`, `door`), `doors` (`id`, `cell`), `caches` (`id`, `cell`,
     `reward` such as `{ "credits": 40 }`)
   - `exit_scene` and `exit_text`
2. Register it in `WalkArea._build()`.
3. In the scene that holds the hatch, call `WalkAreaScene.begin(id, rover_pose)` and then
   `SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)`. See `ColonyMine._go_crawl`.
4. Run `--only=walk_area`. `WalkArea.problem()` reports a broken definition.

No new scene, save field, or network message is needed. Lever and loot state is saved per
area in `GameState.walk_areas` and is decided by the host through `FarmCommands`.

## The Maybe (slice 376)

Take the short spur from the northwest gate in the Lab Quarter. There are two ways in.
Walk up to the door and choose **Visit The Maybe**, or stop a rover on the pad east of
the shed and choose the same. The door puts each player back the way they came: on foot
in front of it, or in their parked rover. The colony ruin works the same way. `FootDoor`
holds both doorsteps, and the host checks a guest on foot against them (slice 1237).

`MaybeShed` builds one warm, lit room. Pets can follow. There are no hazards,
the torch is off, and the visit uses no suit air or battery. Walking and running
use the usual stamina rules. `MaybeRoom` shows Tibby, the case board, bench,
machine and speaking tube. Both door signs and the machine follow the shared
case, including for guests who arrive partway through. Slice 377 adds the heater
and seed cannon (one machine at the spot, the rest moved aside) and the Wall of
Sorry station, with one card per solved case.

## Puzzle framework (slice 323)

Optional `WalkArea` keys, all data (the Olympus vent crawl in `scripts/world/olympus_crawl.gd` uses them all):

- `air_limit_s`: seconds of air per visit (0 = the default). `refills` (`id`, `cell`): a station gives 3 uses per visit.
- `levels` (`name`, `rows_from`, `rows_to`, `tint`) and `ladders` (`id`, `cell`, `to_cell`, `text`): floors in one grid; a ladder moves the walker to `to_cell` (4 m away, instantly).
- `valves` (`id`, `cell`, `states`) with `valve_doors` (`door`, `want`: valve id to position): the door opens when every valve is at its wanted position.
- `plates` (`id`, `cell`) with `plate_doors` (`door`, `sequence`): step on them in order; a wrong plate resets ("The plates click back.").
- `pair_switches` (`id`, `cell`, `door`): two switches held within `WalkPuzzles.HOLD_S` of each other open the door. Solo, one player must be able to run between them in that time (tested).
- `dark_cells` (rects): only these cells are dark (short torch); without it the `dark` hazard covers the whole area.

Logic lives in `WalkPuzzles` (pure, over `WalkAreaState`). A solved door is saved in the area's state (`solved`, `valves`, both optional so old saves load). Half-done plate and switch progress is the host's memory for the visit only (`WalkPuzzles.forget`). The new host commands are `turn_walk_valve`, `step_walk_plate` and `pull_walk_switch`; they go through `FarmCommands` like the lever and cache.

Loot: a cache `reward` may hold `credits`, `standards` (a standard already owned is refunded in credits), `decor` (counted in the saved `GameState.decor_found`, an old save loads without it) and `find` (the rare-find hook).

### Olympus vent crawl

Reached from a hatch on the Olympus hub landing (`OlympusCrawl.HUB_HATCH_CELL`, free in all three outlines; park the rover first). Air is 75 s, not the 150 s once planned: a 30 x 30 grid cannot hold a 300 s walk, and the whole tour is about 160 s at 4 m/s, so at least two refills are a must (tested). Order: lever (UPPER), ladder down, three steam valves, refill R2, four plates, ladder down, refill R3, the dark chamber, two switches, the final cache. Caches pay 60, 90, 140 and 250 CR plus standards and decor.

Known limit: a co-op guest's ladder jump is 4 m at once, which the host's speed check may refuse until the next pose.

### Hooks left open

- Slice 319 skills are wired: `WalkAreaScene._skill_xp` gives 1 XP each for Spelunking (a level entered), Navigation (a new level by ladder), Suit Ops (a refill), Electrics (a valve door), Bypass (a switch or plate door), Scavenging (a cache) and Archaeology (a rare standard or decor). Their training tables in `data/skills.json` are still empty (slice 319 leaves them to the on-foot slices) [PLACEHOLDER].
- Done in slice 327: `GameState._rare_find_hook` grants the pet for a cache's `find` ("pet_rare").

## Left for later slices

- Stamina XP: `WalkAreaScene._stamina_xp` is guarded until slice 319 adds the skill.
- Hazard clocks are per visit, not tied to `GameState.cold_since`.
- A guest announces its area to the host in the WALK pose (protocol 117: a sixth value, the area id). The host only accepts entry from a guest it has in the mine hub with the rover at the hatch, starting at the area's start, and refuses moves faster than `CoopWalkers.AREA_MAX_MPS`.

`pets_allowed` (default true) is data only for now; `allows_pets()` is false whenever the area needs a suit (air or cold hazard). Slice 327 reads it.
