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

## Left for later slices

- Stamina XP: `WalkAreaScene._stamina_xp` is guarded until slice 319 adds the skill.
- Hazard clocks are per visit, not tied to `GameState.cold_since`.
- A guest's "I am in area X" is not announced to the host; no message was added.

`pets_allowed` (default true) is data only for now; `allows_pets()` is false whenever the area needs a suit (air or cold hazard). Slice 327 reads it.
