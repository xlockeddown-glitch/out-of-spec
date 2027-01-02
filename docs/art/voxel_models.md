# Voxel models (Week 4): merged spec

This spec merges two blind answers to the Week 4 concept-sheet prompt. The source answers, with their full orthographic grids, are in `sources/answer_a.md` and `sources/answer_b.md`; two more models were asked but returned nothing. Where this page and a source answer disagree, this page wins.

**What "pick" means below:** the starting grid to model from. The listed changes override it.

## Global rules

- **Voxel size by class.** Each class is fixed so models sit in the greybox's footprint. The engine applies the size through `model_scale` on each slot, assuming the export has 1 unit = 1 voxel. Verify this on the first export (see Export pipeline).

  | Class | Voxel size | Models |
  |---|---|---|
  | Small props and vehicles | 0.1 m | tractor, terrarium, Curlyhair, dome benches, cal station |
  | Characters and set pieces | 0.2 m | Bram and his bay, ore fissure, drop-pod, AUD-1T, dome room |
  | Bench instruments and hand-held kit | 0.025 m | Ryan's reference and handheld multimeters |
  | Distant landmark | 0.5 m | relay mast |

  The 0.1 m size matches the existing rule in `assets/voxels/README.md`. Answer A proposed 0.25 m for everything; that would make the tractor 3.5 m × 6 m against a 1.6 m × 2.4 m collision box.
- **Axes in MagicaVoxel:** X = width, Y = depth, Z = up. Front faces −Y in MagicaVoxel and −Z in Godot. Put the origin at ground level, centered on the footprint. Exceptions: AUD-1T and `curlyhair.glb` (retired) use a center origin, because their slots sit at the greybox centers.
- **Semantic colors** are the only glow colors. Never use them as plain paint.

  | Meaning | Hex |
  |---|---|
  | in tolerance, outdoor telemetry | `#38E1C6` |
  | guard band, warm indoor lamps | `#F5A623` |
  | out of tolerance | `#FF5A5F` |
  | shadow base | `#1D222B` |

  Answer B's extra glow colors (`#FFA53B`, `#FFA726`, `#8BFFF0`, `#6DFCE6`, `#FFD54F`) are dropped. Amber means guard band, so a lamp must use `#F5A623`, not a near-miss.
- **Red is earned.** No permanently lit red LEDs on the player's kit; red means out of tolerance. The only always-red voxel is Bram's broken torque wrench, which really is out of calibration.
- **State LEDs are not in the model.** The game draws and colors them by band. Leave those voxels empty, or paint them `#1D222B` as a socket:
  - the terrarium hygrometer LED (`Terrarium/StatusLED`)
  - the rover's cab readout
  - the relay's spool core
- **Emissive voxels:** put each glowing part in its own MagicaVoxel object named `emit_<part>`, for example `emit_headlights`. `ModelSlot` makes any mesh named `emit_*` glow in its own colors, because MagicaVoxel exports don't carry emission into Godot. Glow parts are emission only (black albedo, no specular, so scene lights don't tint them) at `ModelSlot.EMIT_ENERGY` (1.2). Amber clips toward yellow under the Filmic tonemap long before teal does, so an amber lamp can get a per-part value through the slot's `emit_energy_overrides`. So far only the dome pendants and the terrarium heat lamp have one (0.5, tuned by eye); the farm's amber lamps (tractor headlights and roof lights, work lamp, drop-pod hatch, AUD-1T eye, relay bay lamp) still use 1.2 and haven't been tuned.
- **Readability at about 40 m:** keep silhouette features at least 2 voxels thick. Where space allows, give small lit details a 1-voxel `#1D222B` border (from answer A: eyes, LEDs, levers). The generator does this for every model (`Model.border_lit` in `tools/voxgen/voxlib.py`): it recolors the visible, non-lit, non-glass voxels next to each voxel of a bordered `emit_*` part (all 26 neighbors), keeping each voxel's part. It never adds voxels, so silhouettes don't change, and a free-standing lit voxel (nothing solid beside it) gets no border. Which parts get one:
  - Only `emit_*` parts of at most `BORDER_MAX_PART_VOXELS` voxels (9, Ryan's cutoff; counted per part name across the model). Today's lit parts are either 1 to 9 voxels or 22 and up, so the heat lamp, crystals, pod hatch, dome lamps, airlock ring and fiber get none.
  - Parts the game hides at times (`Model.hidden_parts`, for example `emit_fiber`) get none.
  - `Model.border_protect` lists the `(part, color)` pairs the border must never recolor: Bram, the red tool beside the torque wrench, and the relay mast's gold flange guides.
  Hand edits to a `.vox` should keep the border.

## 1. Tractor (`tractor.glb`, `tractor_wide.glb`)

Superseded in part by the Neon concept sheet section below: the whip and `emit_antenna` are replaced by the roof dish and `emit_beacon`.

- **Footprint:**
  - standard: 16 × 24 × 14 voxels = 1.6 m × 2.4 m × 1.4 m, matching the collision box
  - wide: 20 × 24 × 14 voxels (+2 voxels each side)
- **Pick: answer B.**
  - B's footprint matches the prompt and the collision box.
  - B's story is right: four chunky wheels as standard, and Bram's upgrade swaps the rear wheels for track units with sprockets and mud scrapers. Answer A put tracks on the standard tractor.
- **Palette** (B, with changes):
  - hull `#C85A2A`; I picked this one, see the open decisions
  - chassis `#1D222B` (B has `#1A1D24`; unified to the shadow base)
  - grille and engine `#4D5663`
  - cab glass `#4A7A82`
  - sat-phone unit `#E2E8F0`
  - tires `#101216`
- **Lit voxels:**
  - Antenna whip: 1 voxel thick, rising to Z = 22 (2.2 m), tip `emit_antenna`, `#38E1C6`. The uplink beam starts at `Rover/Antenna`, 2.2 m up. The cab roof tops out at 14 voxels and the sat-phone unit at 16.
  - Headlamps: `emit_headlights`, `#F5A623`.
- **Changes:**
  - Removed B's red hitch plug and A's red bypass LED.
  - B's amber sat-phone "mode display" becomes a dark socket. The Neon sheet dropped the sat-phone unit, so the game-driven steering readout (`Rover/CabReadout`, `scripts/rover/cab_readout.gd`) sits on the cab roof instead, at its front-right corner, clear of the uplink beam: 2 × 1 × 1 voxels centered at (0.3, 1.55, −0.2) m on the voxel roof (one voxel clear of the wide tractor's amber roof light), or (0.4, 1.7, 0.1) m on the greybox cab roof, colored by the steering band. Its glow energy is 0.5, measured so teal, amber and red render within about 20 RGB of the palette in farm sunlight (night not measured); the models' 1.2 washes it out. These coordinates are a placement choice, not from a spec. The dash spot was hidden from the gameplay camera; the roof spot was checked visible from the iso camera at all 8 rover headings. Keep that roof spot clear in hand-refined models.
- **Wide variant:** swapped in automatically when Bram fits the treads, if `tractor_wide.glb` exists.

## 2. Terrarium and Curlyhair (`terrarium.glb`, `curlyhair.glb`)

Since 2026-11-22 the terrarium's spider is `live_tarantula.glb` (ground origin; see the Pack 3 entry under Boulders and soil tiles). `curlyhair.glb` is retired.

- **Footprint:**
  - tank: 14 × 10 × 12 voxels = 1.4 m × 1.0 m × 1.2 m. The greybox glass is 1.4 m × 0.9 m × 0.9 m, so the model is 0.1 m deeper and 0.3 m taller (the lamp hood adds height).
  - spider: separate file; about 6 × 6 × 3 voxels is my estimate (neither source gives one)
- **Pick: answer A.** Its scale fits, and its palette stays on the semantic colors.
- **Palette:**
  - frame `#1D222B`
  - glass `#A3D5E0`, 25 % alpha
  - substrate `#3B2314`
  - cork bark `#4E6E48` (A) or `#634E3A` (B), your choice
  - lamp hood: `#9E7D3B` (B)
  - lamp bulb: `emit_heat_lamp`, `#F5A623`
- **From B:** the water dish and the bark slab tilted into the back corner.
- **Spider:** *Tliltocatl albopilosus*, a separate model. The pre-molt squash (scale) already applies to it, and it is hidden while molted and for `GameState.EXUVIA_LINGER_DAYS` (1) after the spool is taken: the husk stays until the next morning and the spider stays in its burrow, since both are 0.7 m wide and the tank floor is 1.2 m. While it shows, the voxel exuvia (`Terrarium/Exuvia/ExuviaModel`, `tarantula_exuvia.glb`) shows in its place: its origin (footprint center, on the ground) sits at the voxel spider's measured footprint center and base, (0.2, 0.3, −0.05) m in the terrarium. The old greybox husk box stays as the fallback.
  - carapace `#261710` (A)
  - gold curly tips `#D4A359` (A), on leg tips and joints and as abdomen speckle
  - B's shape: 3 × 4 abdomen, 2 × 2 prosoma, center origin
- **Changes:**
  - Hygrometer pod: body `#D4D9DE` (B). LED left out; the game drives it.
  - Pre-molt dimming applies to the model too: `terrarium.gd` lays a multiply overlay on its meshes equal to the greybox body's own dim, `BODY_PRE_MOLT / BODY_ACTIVE` per channel taken in linear light (about 0.26, 0.35, 0.52 linear), so no new value.

## 3. Bram and his bay (`bram_bay.glb`)

- **Footprint:** 24 × 20 × 16 voxels = 4.8 m × 4.0 m × 3.2 m, against the 5.6 m × 4.6 m greybox roof. Bram is about 6 × 4 × 9 voxels, roughly 1.8 m tall.
- **Pick: answer A.**
  - Its jokes are on theme: a digital torque wrench on the pegboard, permanently red and out of calibration, and a cyan diagnostic scope on the bench.
  - Blue overalls `#2B3C65` stand out against the amber lamp.
- **From B:**
  - Bram's unkempt steel-gray beard, `#5E5855`
  - the sledgehammer raised over a bent suspension arm in a floor vise
- **Lit voxels:**
  - Overhead lamp: `emit_work_lamp`, `#F5A623`.
  - Torque wrench: `emit_torque_wrench`, `#FF5A5F`.
  - Bench scope: `emit_scope`, `#38E1C6`.
- **Changes:**
  - The open side faces +Z; the trade zone is the 5 m × 5 m `BramBay/Shape`.
  - The scene's work light (`BramBay/Visual/WorkLight`) stays on after the swap.

## 4. Crystal ore fissure (`ore_fissure.glb`)

- **Footprint:** 8 × 8 × 6 voxels = 1.6 m × 1.6 m × 1.2 m. The drill reach is 2 m.
- **Pick: answer A.**
  - It sits on ground level with spires rising, so it drops onto the plateau as is. B's version is a slab 4 voxels thick that would stand above the ground.
- **Palette:**
  - clay `#A8422B`
  - rust crust `#6E2617`
  - fissure shadow `#1D222B`
  - quartz base `#1F7A70`
  - crystal tips: `emit_crystals`, `#38E1C6`
- **Changes:**
  - A's grid has clay at Z01–Z02. Put the origin at the top of Z02 so those layers sink into the ground instead of standing 0.4 m proud.
  - The whole model hides while the fissure is mined, so no depleted variant is needed.

## 5. Drop-pod and AUD-1T (`drop_pod.glb`, `aud1t.glb`)

Superseded by the second batch of Neon sheets (see below): the stepped-nose pod with splayed legs and the cross-eyed AUD-1T.

- **Footprint:**
  - pod: 12 × 12 × 16 voxels = 2.4 m × 2.4 m × 3.2 m, against the greybox's 2 m diameter and 3.4 m height
  - AUD-1T: 4 × 4 × 5 voxels = 0.8 m × 0.8 m × 1.0 m, against the 0.8 m greybox sphere
- **Pick: answer A for both.** B's pod grids have row and width errors (two rows labelled 05, rows 14 cells wide). B's drone is too big.
- **Pod palette:**
  - hull `#E85D25`
  - struts `#4F5D73`
  - heat shield `#1D222B`
  - hatch seam: `emit_hatch`, `#F5A623`
- **AUD-1T palette:**
  - shell `#F0F4F8`
  - one scanner eye, 2 × 1 (A): `emit_eye`, `#F5A623`
  - lift ring: `emit_lift_ring`, `#38E1C6`
  - center origin (the slot sits at the greybox sphere's center)
- **Changes:**
  - A's red apex strobe becomes B's `#38E1C6` uplink beacon (`emit_beacon`), because red means out of tolerance.
  - The drone is its own file. The game bobs it beside the pod.

## 6. Relay mast (`relay_mast.glb`)

- **Source: Neon's concept sheet** (Gemini share, 2026-11-21), which replaces the earlier A/B merge for this model.
- **Shape:** square four-leg lattice tower, 3 m × 3 m, with one zigzag brace per 3 m panel (the top panel is 2 m), on a two-step concrete plinth. Side-mounted dish near the top faces the farm (+X +Z, tipped up). Dark cap at 15.5 m with the beacon on a 1 m stub above it, at 17 m.
- **Footprint:** 12 × 12 × 35 voxels at 0.5 m = 6 m × 6 m × 17.5 m.
- **Palette:**
  - lattice `#526075`
  - plinth `#5C6067`
  - cap and bay panels `#1D222B`
  - dish `#E1E8F0`
  - flange guides `#C48F2B`
- **Lit voxels:**
  - beacon: `emit_beacon`, `#38E1C6`
  - spool bay lamp: `emit_bay_lamp`, `#F5A623`
  - fiber run from the bay up to the dish: `emit_fiber`, `#38E1C6`. The game shows it only once a silk spool is installed (`SatelliteRelay.mast_model`).
- **Scene markers moved to match the model:**
  - `SpoolBay` to (2.0, 3.0, 0) m, inside the open pocket of the bay cage
  - `Dish` (the uplink target) to (2.0, 15.5, 2.0) m, at the dish center
  - `Beacon` light to 17.25 m on the tower axis, centered on the beacon voxels

## Neon concept sheets (2026-11-21)

Neon (Gemini) drew concept sheets for the tractor, terrarium, Bram's shed, the ore fissure and the relay mast. The generator follows them for those models; where a sheet and an earlier section of this page differ, the sheet wins, except for the changes below.

- **Tractor:**
  - big rear wheels (1.2 m), small front wheels (0.7 m)
  - mustard lower panels `#C9962E`, kept well off guard-band amber `#F5A623`
  - chrome-slatted grille, amber headlights
  - roof dish and a cyan roof beacon. The uplink dish replaces the whip, and `Rover/Antenna` (the LOS origin and beam start) moved to the dish center, (0.22, 1.88, 0.38) m, the tip of the feed horn.
  - wide variant: full-length tracks with sprocket, idler and fenders, plus amber roof lights
- **Terrarium:** glowing amber dome heat lamp on a slate bracket, hollow half-log hide, round water dish, pebbles. The sheet's two cyan LEDs stay one game-driven LED, colored by the hygrometer band.
- **Bram's shed:**
  - timber posts and a lean-to corrugated roof
  - pegboard tool wall, tire stacks, rusty barrels, a workbench with a cyan monitor, two hanging amber lamps
  - **Change:** the roof covers only the back half of the shed. Bram stands under it; the game camera's angle still shows him.
  - **Change:** the slab is sunk 0.2 m so it is flush with the ground and the rover drives onto it.
  - **Change:** tools are painted `#B0392B`, not alert red; the out-of-cal torque wrench is the only `#FF5A5F` red.
- **Bram:** chibi proportions, navy coveralls, messy brown hair, goggles pushed up, a big pipe wrench. No beard, per the sheet.
- **Ore fissure:** cracked terracotta flush with the ground, a dark jagged crack with a branch, and clusters of tall pointed crystals growing out of it.

### Second batch of sheets (2026-11-21, evening)

- **Drop-pod:** square hull with chamfered slate corner struts and a scorched lower band, a stepped pyramid nose under a teal beacon, a +Z hatch with an amber outline, and four splayed legs (orange upper, slate lower, orange pads). 18 × 18 × 21 voxels at 0.2 m (3.6 m across the legs, 4.2 m tall).
- **AUD-1T:** rounded white shell with a dark visor band and ONE cross-shaped amber eye, off-center like the sheet, plus a teal lift ring. 5 × 5 × 5 voxels at 0.2 m, center origin.
- **Dome interior**, in three new models with slots over the greybox. The clickable areas stay where they were.
  - `dome_room.glb`: arched ribbed vault (14 m wide, 5.6 m peak, 10 m deep, open toward the camera), a round airlock with a cyan ring (`emit_airlock_ring`), a door panel with teal LEDs, and three amber pendant lamps (`emit_lamps`). 0.2 m voxels.
  - `dome_bench.glb`: worn steel work table with slate legs and a shelf, used for the terrarium bench (left). 0.1 m voxels.
  - `cal_station.glb`: reference standard with a cyan screen, a clamp stand holding the hygrometer under test, an encoder test jig, a clipboard and a handheld meter. 0.1 m voxels.
  - **Change from the sheet:** it had a small red LED on the clamped hygrometer. The model has an empty socket instead, because red is only for something actually out of tolerance and the hygrometer's state is game-driven.
  - **Change from the sheet:** its green tablet readout is teal, so it stays on the palette.
  - **Change from the sheet:** the sheet puts the airlock on the left wall; it stays on the back wall to match the scene.

## Generated first pass

`python tools/voxgen/build_models.py` builds all twelve models from this spec. It writes `assets/voxels/*.glb`, which the game loads, and `assets/voxels/source/*.vox`, for refinement in MagicaVoxel. Checked in Godot 4.7.2: the tractor, fissure, bay, terrarium, spider, drop-pod and AUD-1T load at the right scale and facing, and their `emit_*` parts glow. The relay mast (off camera) and `tractor_wide` (needs the trade) were not seen in play.

Where the generated models differ from the footprints above:

| Model | Spec | Built | Why |
|---|---|---|---|
| tractor | 16 × 24 × 14 | 16 × 25 × 19 | Neon sheet: 12-voxel rear wheels; the roof dish tops out at 1.9 m; the hitch adds 1 voxel of depth |
| tractor_wide | 20 × 24 × 14 | 20 × 25 × 19 | same, with full-length tracks |
| terrarium | 14 × 10 × 12 | 14 × 10 × 15 | the dome lamp and bracket sit above the tank, whose frame tops out at 1.2 m |
| bram_bay | 24 × 20 × 16 | 25 × 20 × 18 | Neon sheet: lean-to roof peaks at 3.6 m; Bram's wrench pokes 1 voxel past the slab; the bay sits 0.5 m back to match the greybox |
| relay_mast | 12 × 12 × 35 (Neon sheet) | 12 × 12 × 35 | rebuilt from Neon's concept sheet; see section 6 |
| drop_pod (Neon sheet 2) | 12 × 12 × 16 | 18 × 18 × 21 | splayed legs widen it to 3.6 m; the nose and beacon reach 4.2 m |
| aud1t (Neon sheet 2) | 4 × 4 × 5 | 5 × 5 × 5 | the cross-shaped eye needs a 3-voxel visor |
| curlyhair | about 6 × 6 × 3 | 7 × 7 × 3 | legs reach 3 voxels out; abdomen and prosoma are 3 voxels wide (spec: 3 × 4 and 2 × 2) |
| ore_fissure | 8 × 8 × 6 | 8 × 8 × 7 | Neon sheet: the main crystal is 5 voxels tall above two sunk layers |


## Export pipeline (for hand-refined models)

- Each `.vox` is a single MagicaVoxel model, so part names (`emit_*`, glass) and the center offset are not in it. When refining by hand, split the glowing and glass parts back into named objects before export.
- The generated `.glb` files skip this step. After refining a `.vox` by hand: MagicaVoxel may not export glTF directly (not verified here). If not, export OBJ and convert to `.glb` (for example through Blender), or use a Godot `.vox` import plugin and save the result as a `.tscn`. `ModelSlot` accepts `.glb`, `.gltf` and `.tscn`.
- Whatever the route, check three things on the tractor first:
  - **Scale:** 1 unit = 1 voxel, or adjust that slot's `model_scale`.
  - **Facing:** front on −Z in Godot.
  - **Object names:** `emit_*` must arrive as mesh node names.
- Glow uses the palette texture. If the route bakes colors into vertex colors instead, `emit_*` parts glow white; tell me and I'll switch the glow to vertex colors.

## Verdict (blind)

| Answer | Score | Why |
|---|---|---|
| A | 8/10 | Stays on the semantic palette, has the best metrology jokes, and its grids line up with each other. But its 0.25 m scale breaks every in-game size, and it put tracks on the standard tractor. |
| B | 6/10 | Matches the requested tractor footprint and the wheels-to-tracks story, and has the right relay silhouette. But it invents 5 off-palette glow colors, has broken drop-pod grids, and its fissure would float above the ground. |

## Open decisions

- **Tractor hull color.** The greybox's orange (`#E68C1F`) and answer A's gold (`#D99B26`) both sit too close to guard-band amber. I picked B's `#C85A2A`; say if you want something else.
- **Material values are unverified.** The Strength, Power and Flux numbers in the source answers aren't checked against MagicaVoxel's material panel. The game ignores them: glow comes from the `emit_*` naming.

## Boulders and soil tiles

- **Boulders** (`boulder_a`–`boulder_d`, 0.2 m): canon puts surface boulders on the Terracotta Plateau, so they use the ore fissure's plateau palette (`#A8422B`, `#8E3522`, `#6E2617`, crack `#5E2214`) plus shadow `#1D222B` in the cracks. Each matches its greybox box (A 5 m × 4 m × 4 m, B 4 m × 3.5 m × 5 m, C 4 m cube, D 3 m cube) because the collider stays that box; B's model is 3.6 m tall (18 voxels). Layer 0 sits on the ground. No glow.
  - All four are built voxel for voxel by `boulder_sheet` from Gemini's layer grids, saved as `tools/voxgen/sheets/boulder_a.txt` … `boulder_d.txt` (MagicaVoxel axes; A 25 × 20 × 20, B 20 × 25 × 18, C 20 × 20 × 20, D 15 × 15 × 15). Where Gemini's rendered images disagree with its grids, the grids win.
  - B leans toward +x from layer 4 up (about 50 overhanging cells). C has a canyon split down the middle; one shadow voxel at X = 9, Y = 14, Z = 7 (the sheet's axes) is fully buried and never seen. Each grid is one connected solid with no sealed air.
- **Soil tiles** (`soil_untilled`, `soil_tilled`, 0.1 m): 19 × 2 × 19 voxels (1.9 m × 0.2 m × 1.9 m) in the 2 m cell. Both are built voxel for voxel by `soil_sheet` from Gemini's layer grids, saved as `tools/voxgen/sheets/soil_untilled.txt` and `soil_tilled.txt`. The grids name tokens but give no hex values, so the colors are sampled from Gemini's concept images.
  - Untilled: layer 0 all U1, layer 1 flat with speckles and six 2-voxel pebbles. U1 tan `#78563B`, U2 light `#A98463`, U3 dark `#563D26`. Which of U2 and U3 is light is an assumption; the grid does not say.
  - Tilled: layer 0 all T2 (`#2A1D15`, the wet trough floor). Layer 1 is ridges of T1 (`#442E21`) speckled with T3 (`#2D1E14`), with empty rows at Y = 2, 5, 8, 11, 14 and 17 as the furrows, running along X. No shadow-edge color.
  - Placement: `SoilGrid` sits at y = −0.05 m, so with 0.2 m cells centered on y = 0.05 m each tile's base layer spans −0.05 m to 0.05 m and its top layer 0.05 m to 0.15 m. That keeps the furrow floor 0.05 m above the Ground top (y = 0), so the furrows show `#2A1D15` and not the ground, with no z-fighting. The height is a tuning choice, not from a spec. The rover still drives on the Ground (y = 0), so its wheels sink up to 0.15 m into the tile tops; the tiles have no collision. Before this the base layer was buried (−0.15 m to −0.05 m) and the furrows showed the green ground.
- **Tarantula exuvia** (`tarantula_exuvia`, 0.1 m): 7 × 3 × 7 voxels (0.7 m × 0.3 m × 0.7 m), the same footprint as `curlyhair`. Built voxel for voxel by `tarantula_exuvia()` from Gemini's grid in `tools/voxgen/sheets/tarantula_exuvia.txt`, turned 180° so its front faces −Z like the spider's. E1 husk cream `#E8D4A8`, E2 gold tips `#C6944E` (both sampled from the concept), S hollow interior in shadow `#1D222B`. Origin at the footprint center, on the ground. The grid is coarser than Gemini's render (short single-voxel legs; the leg tips and lid apex touch the body only at edges), and the grid wins. Placed in `dome_interior.tscn` as `Terrarium/Exuvia/ExuviaModel`, shown while the spider is molted and until the morning after the spool is taken (see the Spider bullet in section 2).
- **Field calibration and survey props** (Gemini's spec, with Gemini Neon's corrected grids, 2026-11-21; 0.1 m voxels; origin at the footprint center on the ground; each turned 180° like the exuvia so the sheet's front, −Y, faces −Z). The palettes are Gemini's, as given. P3 safety red `#D9534F` is close to the out-of-tolerance red, and T4 blue and J4 green are outside the UI palette; these are model colors, not UI, but are noted here. None is placed in a scene yet.
  - **Soil moisture probe** (`soil_moisture_probe`): 3 × 10 × 3 voxels (0.3 m × 1.0 m × 0.3 m), 42 voxels, built by `prop_sheet()` from `tools/voxgen/sheets/soil_moisture_probe.txt`. P1 slate `#3A3F47`, P2 galvanized steel `#8A94A0`, P3 safety red `#D9534F`, P4 dial off-white `#E8ECEF`. Two spikes, a 3 × 3 casing at Z = 4..6 with the dial on the front, a stem and a T-handle. The spec's text puts the casing at Z = 4..7; its grid (and exporter) put the stem at Z = 7, and the grid wins.
  - **Steering encoder jig** (`steering_encoder_jig`): 6 × 4 × 6 voxels (0.6 m × 0.4 m × 0.6 m), 48 voxels, built by `prop_sheet()` from `tools/voxgen/sheets/steering_encoder_jig.txt`. J1 anodized black `#2B303A`, J2 machined aluminum `#5C6B73`, J3 knurled brass `#E0A96D`, J4 spirit green `#7BB661`. A base frame around an open wheel channel, brass screws driving two aluminum clamp arms, and a spirit level on a target bridge plate. The spec's Z = 2 left the level floating; Gemini Neon's corrected Z = 2 (2026-11-21) adds the bridge plate and side rails and is the one used.
  - **Field survey tripod** (`field_survey_tripod`): 7 × 14 × 7 voxels (0.7 m × 1.4 m × 0.7 m), 54 voxels, built by `prop_sheet()` from `tools/voxgen/sheets/field_survey_tripod.txt`. T1 hi-vis orange `#C47D2B`, T2 cast iron dark `#4A4E57`, T3 stainless steel `#D1D5DB`, T4 target blue `#3B82F6`. Three legs from the feet to a 3 × 3 hub, a center post, and an upright 3 × 3 target plate with the blue optic at its center, seen from the front and the rear. The spec gives the legs only in words, and Gemini's exporter has legs that touch only at edges and a flat, upward-facing target. Layers 1..13 are Gemini Neon's corrected grids (2026-11-21), which fix both; every leg is face-connected from foot to hub.
- **Sun-pod crop growth stages** (`crop_stage_0` .. `crop_stage_3`; Gemini's "Plateau Sun-Pod" generator script, layer grids and concept sheets, 2026-11-21; 0.1 m voxels; origin at the footprint center on the ground). Built voxel for voxel by `prop_sheet()` from `tools/voxgen/sheets/crop_stage_0.txt` .. `crop_stage_3.txt` and turned 180° like the field props; every grid is exactly symmetric under that turn, so it changes nothing. Every stage is face-connected. Palette as given in the script: T1 seed mound `#3D2919`, G3 dark stalk `#2E4F22`, G1 foliage `#4C7A34`, G2 highlight `#6FA34B`, C1 pod body `#D9A13B`, C2 pod crown ribs `#F2C96B`, S shadow `#1D222B` (the bud's core at Z = 6 in stages 2 and 3). Some of these colors are hidden inside the model: in stage 2 every C1 and S voxel is enclosed, so only the C2 crown ribs show gold, and in stage 3 the S core is enclosed.
  - **Stage 0, seeded mound**: 6 × 3 × 6 voxels (0.6 m × 0.3 m × 0.6 m), 52 voxels.
  - **Stage 1, twin-leaf sprout**: 8 × 6 × 8 voxels in the grid (0.8 m × 0.6 m × 0.8 m), 80 voxels. Its outer rows are empty, so the `.vox` file is trimmed to 8 × 6 × 6.
  - **Stage 2, leafy stalk and tight bud**: 10 × 10 × 10 voxels (1.0 m cube), 192 voxels.
  - **Stage 3, mature sun-pod**: 12 × 14 × 12 voxels (1.2 m × 1.4 m × 1.2 m), 440 voxels.
  - In the farm, `FarmGrid.refresh_crops()` stands a model on each planted cell, on top of the soil tile: stage 0, 1 or 2 by the share of the crop's `growth_days` it has grown (days grown × 3 ÷ growth days, rounded down), stage 3 once it is ready, and the wilted model once its soil has left the moisture band. A crop in `data/crops.json` without a `model` uses these.
  - Open questions (not decided here): whether each crop gets its own models (no crop there is called a sun-pod; Bubble Pods and Suncatch Squash are the nearest names), and whether a crop should sit on the tilled ridge (+0.1 m) or in a furrow. The script says T1 matches the soil_tilled ridge, but the ridge in this repo is `#442E21`, not `#3D2919`; the grid's value is used. C1 and C2 are gold model colors near the UI amber `#F5A623`, not UI. Gemini's concept sheets are looser than its grids (stage 1 shows two leaves where the grid has four arms, and stage 3 shows more leaves and a smoother pod); the grids win.
- **Pack 3** (Ryan's generator script and renders, 2026-11-22; 0.1 m voxels; origin at the footprint center on the ground). Built voxel for voxel by `prop_sheet()` from `tools/voxgen/sheets/<name>.txt` (converted from the script's grids without running it) and turned 180° like the field props, so the sheet's front, −Y, faces −Z. Palettes as given in the script; its S is already the shadow `#1D222B`. The renders are more detailed than the grids, and the grids win. The live tarantula and the irrigation junction are placed in scenes, and the farm shows the wilted crop on planted cells; Ryan's calls on all three are in `docs/decisions.md` (2026-11-22).
  - **Wilted crop** (`crop_stage_wilted`): 12 × 10 × 12 voxels (1.2 m × 1.0 m × 1.2 m), 166 voxels, part `crop`. T1 mound `#3D2919` (the same as the sun-pod mound), W1 straw `#7A6838`, W2 dark stalk `#544728`, W3 dry tips `#9E8B4F`, S shadow (4 voxels in the stalk core at Z = 4..5). A mound, four leaves drooping toward the ground (tips at Z = 2), and a stalk that bends over at the top. Face-connected. Ryan's call: it shows an over-watered crop. The farm shows it on a planted cell whose soil has left its moisture band; what counts as too wet, and whether a crop recovers, is not designed yet.
  - **Live tarantula** (`live_tarantula`): 7 × 3 × 7 voxels (0.7 m × 0.3 m × 0.7 m), 65 voxels, part `spider`, the same footprint as `curlyhair` and the exuvia, and laid out like the exuvia's grid. B1 body `#2B1D16`, B2 highlight `#473124`, E2 gold `#D4A359` (the same gold as `curlyhair`; the exuvia's E2 is `#C6944E`), S shadow. Like the exuvia, the grid's two front legs and the two rear leg tips touch the body only at edges, so 6 voxels are not face-connected to it. Ryan chose it to replace `curlyhair` (2026-11-22): it is `Terrarium/Tarantula/SpiderModel` in `dome_interior.tscn`, at (0, 0.1, 0) m in the Tarantula node so its origin (footprint center, on the ground) lands on the exuvia's origin, (0.2, 0.3, −0.05) m in the terrarium. `terrarium.gd` dims every mesh under the Tarantula node in pre-molt and applies the squash, so both carry over. `curlyhair.glb` is still built and still in the dev model gallery, but no longer placed in the game.
  - **Irrigation junction** (`irrigation_junction`): 12 × 8 × 12 voxels (1.2 m × 0.8 m × 1.2 m), 340 voxels, part `prop`. M1 pipe blue-steel `#4A607A`, M2 valve steel `#6C7A89`, M3 dark housing `#2E3844`, B1 brass `#D9A13B`, S shadow (the base pad). A dark base pad, a manifold with four pipe stubs and brass couplings, a valve body and a brass handwheel on top. The two 2 × 2 posts at Z = 3..4 (a diagonal pair: rear-right at sheet X 8..9, Y 8..9 and front-left at X 2..3, Y 2..3) have no voxel under them at Z = 2 and touch the manifold ring only at edges, so they read as floating; they are built as written. At 1.2 m across it is large for a drip-line valve. Ryan chose to place it (2026-11-22): it is `IrrigationJunctionModel` in `main_farm.tscn`, at true size, at (−9, 0, 13.2) m just outside the plot's front edge, turned 180° so its front faces the camera. Set dressing only, with no collision; its size and what it does in play are left for an irrigation milestone.
- **Plateau Clutter** (Ryan's generator script and renders, 2026-11-22; **0.2 m voxels**, like the boulders; origin at the footprint center on the ground). Built and turned like Pack 3 by `prop_sheet()` from `tools/voxgen/sheets/<name>.txt` (converted without running the script), part `prop`, palettes as given; S is the shadow `#1D222B`. All three are face-connected to the ground (the cobbles as three separate stones). The renders are more detailed than the grids, and the grids win. Ryan chose to place them (2026-11-22): two of each stand in the farm under `Clutter` in `main_farm.tscn`, at true size, scattered about 20 m to 24 m from the plot's center in the open ground between the boulders, fissures and buildings, each turned a different way. Set dressing only, with no collision. How densely they scatter further out is still open. Sizes come from the script's stated 0.2 m voxel; at 0.1 m each would be half as big.
  - **Scrub bush** (`mesa_scrub_bush`): 10 × 10 × 8 voxels (2.0 m × 2.0 m × 1.6 m tall), 180 voxels. B1 bark `#5A3E2B`, B2 dark bark `#3D2919` (the sun-pod mound color), F1 sage `#6D7A4C`, F2 light sage `#8A9663`, F3 dark sage `#4E5936`, S shadow (3 voxels: 1 at the trunk fork at Z = 2 and 2 in the canopy's bottom layer at Z = 3). A short forked trunk with two canopy lobes starting at Z = 3; the front-left lobe tops out at Z = 5 and only the rear-right lobe reaches Z = 7. The render's spread roots and twisted branches are not in the grid. The sheet's front row (Y = 0) is empty, so the model is 9 voxels deep.
  - **Cobble cluster** (`scatter_pebbles_cluster`): 10 × 8 × 3 voxels (2.0 m × 1.6 m × 0.6 m), 114 voxels. P1..P4 are the boulders' plateau colors (`#A8422B`, `#8E3522`, `#6E2617`, `#5E2214`), S shadow (1 voxel). Three flat-topped stones (64, 32 and 18 voxels), the largest 1.0 m × 1.2 m and 0.6 m high, so at 0.2 m these are cobbles and small boulders, not pebbles. The render's continuous base slab and fourth stone are not in the grid.
  - **Dry stump** (`mesa_dry_stump`): 8 × 8 × 6 voxels (1.6 m × 1.6 m × 1.2 m), 95 voxels. P1 dust `#A8422B` (10 voxels around the base at Z = 0), W1 weathered wood `#8C7A65`, W2 dark wood `#6B5B4A` (the roots, mostly at Z = 0), W3 bleached tips `#A89782`, S shadow (a dark core of 10 voxels at Z = 1..3, showing through one open voxel on top at Z = 3). A solid snag that narrows to a staggered crest of 4 bleached voxels at Z = 5. The render's hollow ring and red base slab are not in the grid. The sheet's rear row (Y = 7) is empty, so the model is 7 voxels deep.
- **Farm Logistics** (Ryan's generator script and renders, 2026-11-22; **0.1 m voxels**, like Pack 3; origin at the footprint center on the ground). Built and turned like Pack 3 by `prop_sheet()` from `tools/voxgen/sheets/<name>.txt` (converted without running the script), part `prop`, palettes as given; S is the shadow `#1D222B`. Each is one face-connected piece standing on the ground. The renders are more detailed than the grids, and the grids win. All three are placed in the farm, and no capacity or load is specified for any of them.
  - **Water cistern** (`water_cistern`): 16 × 16 × 18 voxels (1.6 m × 1.6 m × 1.8 m tall), 2088 voxels. The irrigation junction's colors: M1 steel blue `#4A607A` (walls and pipes), M2 light steel `#6C7A89` (wall strips and the dome), M3 dark steel `#2E3844` (legs, base, bands, dome cap and hub), B1 brass `#D9A13B` (couplings, a front plate and the handwheel), S shadow (the 144-voxel ground pad at Z = 0). Legs and a base at Z = 1..2 with two pipe outlets, one to the +X side and one to the front, each with a brass coupling at Z = 2; the body runs Z = 3..13 with dark bands at Z = 3, 7..8 and 13; a stepped dome at Z = 14..15; a hub at Z = 16 with a short M1 stub on its −X side, and a cross-shaped brass handwheel at Z = 17. The render's rounder tiers and open pipe ends are not in the grid. Ryan chose to place it (2026-11-22): it is `WaterCisternModel` in `main_farm.tscn`, at true size, at (−11.6, 0, 13.2) m, 0.4 m past the plot's front edge by its left corner, with 1.2 m edge to edge between it and the irrigation junction. It is turned −90° about Y, so its front outlet points +X at the junction and its side outlet (on its right, seen from the front) points −Z at the plot's front edge. Set dressing only, with no collision; nothing pipes it to the junction.
  - **Harvest crate** (`harvest_crate`): 10 × 8 × 6 voxels (1.0 m × 0.8 m × 0.6 m), 416 voxels. O1 safety orange `#E85D25` and O2 dark orange `#B54414` (striped walls, O2 floor; a model color, not a UI color), M3 dark steel `#2E3844` (corner posts), C1 and C2 the sun-pod colors `#D9A13B` and `#F2C96B`, S shadow (the inside, a divider and handle slots on the ±X ends at Z = 4, and a shadow gap under the end walls at Z = 0). Sun-pods fill the top at Z = 3..4, with two 2 × 4 blocks of pod tips at Z = 5 (16 voxels, mostly C2). The render's tall stepped pods are not in the grid. Placed in the farm at the plot's front edge, its front facing the camera.
  - **Shipping pallet** (`shipping_pallet`): 14 × 12 × 3 voxels (1.4 m × 1.2 m × 0.3 m), 256 voxels. W1 wood `#8C6742` (deck boards), W2 dark wood `#6B4D30` (three stringers at Z = 0..1; the middle one shows through the deck at X = 6..7), M3 dark steel `#2E3844` (corner shoes, full height), S shadow (4 nail heads at the ends of two boards). Four deck boards at Z = 2, each two rows wide, with gaps at rows Y = 2, 5, 6 and 9. Placed in the farm beside the harvest crate, its front facing the camera.
- **Dry Gulch & Plateau Rim** (Ryan's generator script, 2026-11-22; **0.2 m voxels**, like the boulders). Three 10 × 10 terrain tiles for a 2.0 m grid cell, built and turned by `prop_sheet()` from `tools/voxgen/sheets/<name>.txt` (converted without running the script), part `rock` like the boulders. One palette for all three: P1..P4 are the boulders' plateau colors (`#A8422B`, `#8E3522`, `#6E2617`, `#5E2214`), D1 dust `#C26B4A`, S shadow `#1D222B`. The origin is the center of the cell on the ground, so the tiles sit edge to edge on a 2.0 m grid. Each tile is one face-connected piece. The edges were checked voxel for voxel, colors included: each straight tile's −X and +X ends are identical, and the corner's two cut edges match the straight rim's end. In Godot (sheet +X becomes −X, sheet front becomes −Z):
  - **Dry gulch** (`dry_gulch_straight`): 10 × 10 × 6 voxels (2.0 m × 2.0 m × 1.2 m), 427 voxels. A dry wash running along X between two banks 1.2 m high, with a P4 crust at Z = 5. The channel floor is at 0.4 m (the top of Z = 1). The channel is 0.8 m wide (sheet rows Y = 3..6) and 0.8 m deep (banks at 1.2 m, floor at 0.4 m). Rock bands from the bottom: P3, P2 (Z = 1..2), P3, P1, P4. The floor is D1 dust with a few P3 pebbles and 2 S pits, and 4 dust voxels drift against the banks at Z = 2. Both bank tops have notches at Z = 3..5. Its ±Z edges are solid bank, and its banks stand 1.2 m above its base. Whether the tile is sunk into flat ground (banks flush with the ground) or stands on it is open.
  - **Straight plateau rim** (`plateau_rim_straight`): 10 × 10 × 10 voxels (2.0 m × 2.0 m × 2.0 m), 738 voxels. A mesa edge running along X: the cliff faces −Z and the top is flat at 2.0 m (P4 cap) over the rear 6 rows (1.2 m), except a one-voxel notch where the crack reaches the top. From the front, the face steps up 0.2 m and 0.4 m (both a D1 dust apron), 0.8 m, 1.4 m, then 2.0 m. Rock bands: P2 (Z = 0..1), P1 (Z = 2..3), P3, P2 (Z = 5..6), P1 (Z = 7..8), P4. A dark crack (7 S voxels between P3 lips at sheet X = 6) climbs the face from Z = 2 to Z = 8, and a small ledge sticks out at sheet X = 2..3.
  - **Plateau rim corner** (`plateau_rim_corner`): 10 × 10 × 10 voxels (2.0 m × 2.0 m × 2.0 m), 554 voxels. An outer 90° headland: the cliff faces both −Z and +X, with the same steps and bands as the straight rim and a dust apron along both faces (the outermost corner voxel is empty). The top at 2.0 m covers a 6 × 6 voxel block on the −X, +Z side, except a one-voxel notch where the crack reaches the top. A crack (5 S voxels) runs up the corner from Z = 4 to Z = 8. Its −X edge joins a straight rim placed the same way; its +Z edge joins a straight rim turned so its cliff faces +X. Inner (concave) corners and end caps are not in the pack.

  No renders came with this pack. Six gulch tiles, one of them since replaced by the culvert bridge, are placed in the farm: a 12 m run along X behind the plot, centered at (0, −25) m, each sunk 0.4 m so the channel floor is level with the ground and the banks stand 0.8 m above it. The run's east end stops at the cut banks, as the pack has no end caps; at its west end `gulch_bend_corner` (x = −7 m) turns the channel toward +Z, where it stops. Ten rim tiles are placed behind the gulch under a `PlateauRim` node: a 20 m run along X at z = −30 m (x −10 m to 10 m, z −31 m to −29 m), standing on the ground with the cliff facing +Z toward the camera and the plateau top running back. Eight straight tiles are turned 180°; the corner at the west end is turned 180° and the one at the east end −90°, so the steps and the dust apron wrap round both ends. The plateau top is only 1.2 m deep, so from behind the run reads as a 2.0 m wall.
- **Metrology Lab Bench & Multimeters** (Ryan's generator script, concept images and a Gemini grid of the bench, 2026-11-22). Built and turned like Pack 3 by `prop_sheet()` from `tools/voxgen/sheets/<name>.txt` (converted from the script's grids without running it), part `prop`, palettes as given; S is the shadow `#1D222B`. His locked palettes have no glow and no red, and the screen bays are blank. Each sheet's size and voxel count match the .vox files in his zip. The bench is 2.0 m wide, wider than one 1.15 m lab space, so it stands in the dome's right bench spot (`RightBenchModel`, turned 180° to face the camera) with the cal station on its mat. The FM-3 field meter lay on the mat at the bench's rear right until Ryan swapped it for the art loop's FM-3 carry case (`FieldMeterCaseModel`, 2026-11-22). The bench has no room left for the reference meter, so it stands on the chamber cart's lid, front edge, facing the camera (`RefMeterModel`).
  - **Calibration bench** (`lab_calibration_bench`): 20 × 14 × 10 voxels at **0.1 m** (2.0 m × 1.4 m × 1.0 m tall), 1338 voxels. The cistern's steel: M1 `#4A607A`, M2 `#6C7A89`, M3 `#2E3844`; E1 ESD mat `#3A4E5C`; B1 brass `#D9A13B` (feet, a ground lug and a terminal); S shadow. Brass feet at Z = 0, frame, shelf and drawer at Z = 1..6, the tabletop at Z = 7, the ESD mat with a brass lug and a cable trough at Z = 8, and a backsplash rail with a brass terminal at Z = 9. The mat top is 0.9 m above the ground.
  - **Reference multimeter** (`ref_meter_ls85`): 16 × 14 × 6 voxels at **0.025 m** (0.4 m × 0.35 m × 0.15 m), 1164 voxels. C1 light case `#D4DAE0`, C2 case grey `#8D99AE`, F1 front panel `#2E3844`, K1 keys `#6C7A89`, Y1 accent yellow `#E5B53B` (a model color, near but not the UI amber), S shadow (the blank display bay, rear slots, foot recesses under the case and two front-panel sockets).
  - **Handheld multimeter** (`field_meter_fm3`): 6 × 10 × 4 voxels at **0.025 m** (0.15 m × 0.25 m × 0.1 m), 186 voxels, lying face up. Y1 holster yellow `#E5B53B`, Y2 dark yellow `#B88B22`, F1 face `#2E3844`, K1 dial and keys `#6C7A89`, S shadow (the blank screen and three input jacks). The face sits one voxel below the holster's end and screen-side rims; the dial stands one voxel proud.
  - Renamed from Ryan's real-model names to the game's own (Ryan, 2026-11-22: "generic ones that fit game theme"): the reference meter is the Longscale LS-8.5 Reference Meter and the handheld is the Arsia Fieldworks FM-3 Field Meter (`field_meter_dc`), both from `docs/design/equipment_skills_robots.md` and `data/sensor_drift_config.json`.
- **Environmental Chamber** (Ryan's generator script and a Gemini grid, 2026-11-22). Built like the lab pack by `prop_sheet()` from `tools/voxgen/sheets/env_chamber_cart.txt` (converted from the script's grids without running it), part `prop`, his palette as given; no glow, no red, and a blank recessed screen bay. It stands on the dome floor right of the calibration bench (`EnvChamberCartModel`, turned 180° to face the camera), with the reference meter on its lid; both are set dressing for now.
  - **Chamber cart** (`env_chamber_cart`): 14 × 10 × 16 voxels at **0.1 m** (1.4 m wide × 1.0 m deep × 1.6 m tall), 1965 voxels, matching the .vox in his zip. C1 light case `#D4DAE0`, C2 case grey `#8D99AE`, M1 cart blue `#3B5978`, F1 dark panel `#2E3844`, B1 brass `#D9A13B`, S shadow. Four caster wheels in the shadow color (2 × 2 voxels each) at Z = 0, a dark base frame at Z = 1, the blue cart cabinet at Z = 2..5 (a front vent grille, dark side strips, and a dark rear panel with a brass fitting), the chamber at Z = 6..14 (a door with a shadow window and a brass latch, and a dark control panel with brass fittings and the blank screen bay; shadow side ports at Z = 12; a blue strip along the front top edge at Z = 14), and top fittings at Z = 15. At 1.4 m it is wider than one 1.15 m lab space, like the bench.
  - His script's title names a real maker's style; the repo name `env_chamber_cart` is generic.
- **Environmental Standards** (Ryan's generator script, two Gemini grids and a render of the hygrometer, 2026-11-22; **0.025 m voxels**, desktop scale for the calibration bench). Built like the lab pack by `prop_sheet()` from `tools/voxgen/sheets/<name>.txt` (converted from the script's grids without running it), part `prop`, his palettes as given; no glow, no red, and blank recessed screen bays. Both Gemini grids match the script's grids voxel for voxel, and both models match the .vox files in his zip. Every color is one the lab pack or the chamber already uses. The hygrometer sits on the dome's calibration bench (`HygrometerModel`, front-left corner of the mat, turned 180° to face the camera), and the dry well sits on its back-right corner (`DryWellModel`, behind the field meter, turned 180°).
  - **Dry-well calibrator** (`dry_well_calibrator`): 10 × 10 × 14 voxels (0.25 m wide × 0.25 m deep × 0.35 m tall), 1246 voxels. C1 light case `#D4DAE0`, C2 case grey `#8D99AE`, F1 dark panel `#2E3844`, K1 keys `#6C7A89`, Y1 accent yellow `#E5B53B`, S shadow. Four 2 × 2 feet (S) on a dark baseplate at Z = 0, a dark front bezel at Z = 1, keys (K1) at Z = 2..4 and a blank screen bay (S) at Z = 3..4, a yellow header stripe at Z = 5, then a tower set back one row: solid bands at Z = 6 and Z = 11 around four vented layers (Z = 7..10; C2 side louvers, a dark front slot with a C2 vent, dark rear slots). A C2 top deck at Z = 12 with a yellow ring around a 2 × 2 shadow probe well, and at Z = 13 the raised yellow insert rim and a rear carry rail.
  - **Chilled-mirror hygrometer** (`chilled_mirror_hygrometer`): 14 × 12 × 6 voxels (0.35 m wide × 0.3 m deep × 0.15 m tall), 857 voxels. C1 light case, C2 case grey, M1 steel blue `#3B5978` (the chamber's cart blue), F1 dark panel, B1 brass `#D9A13B` (the bench's), S shadow. Four 2 × 2 feet (S) on a dark plate at Z = 0, a full-width dark front bezel two rows deep at Z = 1..5 with softkeys (C2), a brass flow valve, a blank screen bay (S, Z = 2..4), a rotameter slot with a C2 float bead and brass gas ports at the right (Z = 2 and Z = 4); C2 side louvers at Z = 2..3, rear shadow ports and brass fittings; a C1/C2 top cover at Z = 5 with a steel-blue header bar along the front and a 2 × 2 brass optical-head cap.
  - Where Ryan's render differs from the grid, the grid wins: the render shows carry handles on the sides and a raised brass knob on top; the grid has no handles (the columns at X = 0 and X = 13 hold only the front bezel) and the brass cap is flush with the top cover.
  - His script's description names real makers' styles; the repo names are generic. The game's design already calls for a chilled-mirror reference behind the humidity standard (`docs/design/equipment_skills_robots.md`), so the hygrometer could stand for it; nothing in the game uses a temperature reference yet, so the dry well has no role so far. Specs for both are **[PLACEHOLDER]**.
- **Mining & Crystal Extraction** (Ryan's generator script and two pasted grids, 2026-11-22). Built and turned by `prop_sheet()` from `tools/voxgen/sheets/<name>.txt` (converted without running the script), his palettes as given; all five match the .vox files in his zip, are one face-connected piece and stand on Z = 0. Origin at the footprint center on the ground, the sheet's front (-Y) facing -Z. P1..P4 are the boulders' plateau colors, and the fissure's crystals are the only lit part.
  - **Portable core drill** (`portable_core_drill`): 12 × 12 × 16 voxels at **0.1 m** (1.2 m × 1.2 m × 1.6 m tall), 308 voxels, part `prop`. Shadow feet, dark legs that lean in from the corners, a brass bit and steel rod down the middle, a rust-red ring (O1 `#C84B31`) at Z = 9..10, a blue motor body and brass at Z = 11..12, and a steel and brass top.
  - **Ore sorting skip** (`ore_sorting_skip`): 14 × 12 × 10 voxels at 0.1 m (1.4 m × 1.2 m × 1.0 m tall), 1127 voxels, part `prop`. A dark skid frame under a blue hopper that widens upward, a steel rim, and a heap of plateau rock and quartz on top (Q1 `#2A8F85`, Q2 `#6EC8BE`, not lit).
  - **Seismic thumper** (`seismic_thumper`): 8 × 8 × 10 voxels at 0.1 m (0.8 m × 0.8 m × 1.0 m tall), 260 voxels, part `prop`. A shadow and dark base plate with a steel foot, side guide rails, a yellow and brass hammer weight at Z = 4..6, and a brass cap.
  - **Crystal ore fissure, active** (`crystal_ore_fissure`): 10 × 10 × 8 voxels at **0.2 m** (2.0 m × 2.0 m × 1.6 m tall), 370 voxels, part `rock`, crystals `emit_crystals` (`#38E1C6`, 40 voxels, so no border). A slab with P3, P2, P1 and P4 bands at Z = 0..3 (its top is 0.8 m above its base), a Q1 quartz bed at Z = 2, and spires at Z = 3..7.
  - **Crystal ore fissure, depleted** (`crystal_ore_fissure_depleted`): the same slab, 346 voxels, 1.0 m tall. The quartz bed is S, and the spires are ash gray (A1 `#5C6B73`) sheared to a stub at Z = 4; the sheet's top three layers are empty. Nothing is lit.

  The drill, thumper and skip are set dressing by the ore fissures west of the farm (`CoreDrillModel`, `ThumperModel`, `SortingSkipModel`; no collision, no readings, each with an Inspect text). The two fissures are not placed. Whether the new fissure replaces `ore_fissure` (section 4, which is sunk two layers and hides when mined) is open for Ryan, and so is what the drill, skip and thumper do in the game.
- **Outdoor Infrastructure** (Ryan's zip, 2026-11-22). Built and turned by `prop_sheet()` from `tools/voxgen/sheets/<name>.txt`, his palettes as given; all three match the .vox files in his zip, are one face-connected piece and stand on Z = 0. Origin at the footprint center on the ground, the sheet's front (-Y) facing -Z, part `prop`, nothing lit.
  - **Plateau weather mast** (`plateau_weather_mast`): a 10 × 10 × 18 voxel grid at **0.1 m** (1.8 m tall), 296 voxels. Shadow feet and a dark base with brass corners, a gray pole, a dark collar around the pole at Z = 2..3 and a box on its front at Z = 4..6, a white louvered shield at Z = 9..13, a crossarm at Z = 15, and white and brass instruments on top.
  - **Gulch culvert bridge** (`gulch_culvert_bridge`): 10 × 10 × 6 voxels at **0.2 m** (2.0 m × 2.0 m × 1.2 m tall), 540 voxels. It fits `dry_gulch_straight`: the same footprint, channel rows Y = 3..6 along X (the lining narrows the ends to rows Y = 4..5 at Z = 3) and floor top at Z = 1, with a corrugated lining (M1 and M3) and a plank deck at Z = 4..5 flush with the 1.2 m banks. The edges don't match the gulch band for band: the bridge's earth is P2 at Z = 0..4 and its ends at Z = 4..5 are M3 curbs, and the gulch has P3 at Z = 0 and 3, P1 at Z = 4 and P4 at Z = 5.
  - **Solar array skid** (`solar_array_skid`): a 16 × 12 × 12 voxel grid at **0.1 m** (1.2 m tall), 600 voxels. A dark skid and a tilted dark blue panel (PV `#243B55`) at Z = 4..11 facing the front, with a steel frame, brass details and plateau dust.

  All three are set dressing on the farm (no collision, no readings, each with an Inspect text): the mast southwest of the airlock (`WeatherMastModel`), the skid by the cistern (`SolarSkidModel`) and the bridge in place of one gulch tile (`CulvertBridge`). What they do in the game is open for Ryan, and so is whether the bridge takes the gulch's bands.
- **Tarantula & Optical Silk** (Ryan's zip and three grids, 2026-11-23). Built and turned by `prop_sheet()` from `tools/voxgen/sheets/<name>.txt` (converted without running the script), his palettes as given; the grids, the script and the .vox files in his zip match voxel for voxel. Origin at the footprint center on the ground, the sheet's front (-Y) facing -Z, part `prop`, nothing lit. S is shadow.
  - **Silk winding spool** (`silk_winding_spool`): 8 × 8 × 8 voxels at **0.025 m** (0.2 m each way), 194 voxels. A dark base and uprights (M3 `#2E3844`), brass flanges and thread guide (B1 `#D9A13B`), a bronze crank (B2 `#9C6B30`) and silk (K1 `#5CA8A3`, K2 `#E8DEC0`).
  - **Terrarium mister kit** (`terrarium_mister_kit`): 8 × 6 × 8 voxels at 0.025 m (0.2 m × 0.15 m × 0.2 m tall), 147 voxels. A dark tray (M3), a bottle (G1 `#6FA3B0` glass, G2 `#3B5978` water) with a brass nozzle (B1), and steel tongs (M2 `#8D99AE`).
  - **Silk skein** (`tarantula_silk_skein`): 6 × 6 × 4 voxels at **0.1 m** (0.6 m × 0.6 m × 0.4 m tall), 100 voxels. Silk coils (K2 `#E8DEC0`, K1 `#5CA8A3`, K3 `#D4A359`) tied with twine (B2 `#6B4D30`).

  The skein is the dome's silk pickup (`SkeinModel`), shown at half size (0.05 m voxels) because at 0.1 m it cut into the Brazilian black's tank. The spool and the mister kit are set dressing on the terrarium bench (`SilkSpoolModel`, `MisterKitModel`; each with an Inspect text).
- **Rover Docking Pad & Air Dryer** (Ryan's zip and two grids, 2026-11-23). Built and turned by `prop_sheet()` from `tools/voxgen/sheets/<name>.txt` (converted without running the script), his palettes as given; the grids, the script and the .vox files in his zip match voxel for voxel. 0.1 m voxels, origin at the footprint center on the ground, the sheet's front (-Y) facing -Z, part `prop`, nothing lit. S is shadow.
  - **Rover docking pad** (`rover_docking_pad`): 22 × 26 × 3 voxels (2.2 m × 2.6 m × 0.3 m tall), 1218 voxels. Colors M3 `#2E3844`, M2 `#6C7A89`, Y1 `#E5B53B`, B1 `#D9A13B` and P1 `#A8422B`.
  - **Twin-column air dryer** (`twin_column_air_dryer`): 10 × 8 × 14 voxels (1.0 m × 0.8 m × 1.4 m tall), 612 voxels. Colors C1 `#D4DAE0`, C2 `#8D99AE`, M1 `#3B5978`, F1 `#2E3844` and B1 `#D9A13B`.

  Both are turned 180° to face out of Bram's bay: the pad inside it (`RoverPadModel`), sunk 0.18 m so the rover stands on its deck, and the dryer outside to the right (`AirDryerModel`). Neither has collision; each has an Inspect text.

- **Fiber-Tuber Root Crop** (Ryan's zip and five grids, 2026-11-23). Built and turned by `prop_sheet()` from `tools/voxgen/sheets/tuber_stage_<stage>.txt` (converted without running the script), his palette as given; the script and the .vox files in his zip match voxel for voxel. The grids match them too, except the wilted one: at Z=03 its front leaf reaches Y=01 and its back leaf Y=08, where the script has Y=02 and Y=09. The script's version is built. 0.1 m voxels, origin at the footprint center on the ground, part `crop`, nothing lit. Colors T1 `#3D2919`, G3 `#2E4F22`, G1 `#587D3A`, G2 `#7EA856`, R1 `#9C5A2E`, R2 `#C98A4B`, R3 `#E6CF9E`, W1 `#7A6838` and W2 `#544728`; S is shadow. Voxels: stages 0 to 3 have 52, 84, 184 and 252, the wilted one 180. The grids' sizes: 6 × 6 × 3, 8 × 8 × 5, 10 × 10 × 8, 12 × 12 × 9 and 12 × 12 × 6. `FarmGrid` shows them for a crop whose `model` in `data/crops.json` is `tuber_stage` (Dust Turnip).

- **Shrub, Basalt & Poppy** (Ryan's zip and three grids, 2026-11-24). Built and turned by `prop_sheet()` from `tools/voxgen/sheets/<name>.txt` (converted without running the script), his palettes as given; the grids, the script and the .vox files in his zip match voxel for voxel, and every model is face-connected. Origin at the footprint center on the ground, the sheet's front (-Y) facing -Z, nothing lit. S is shadow.
  - **Bitterberry shrub** (`bitterberry_shrub`): 10 × 10 × 9 voxels at 0.1 m (1.0 m × 1.0 m × 0.9 m tall), 332 voxels, part `prop`. Colors B2 `#3D2919`, B1 `#6B4D30`, F3 `#4E5936`, F1 `#6D7A4C`, F2 `#8A9663`, A1 `#D9A13B` and A2 `#E5B53B`.
  - **Basalt column cluster** (`basalt_column_cluster`): 10 × 10 × 14 voxels at **0.2 m** (2.0 m × 2.0 m × 2.8 m tall), 522 voxels, part `rock`. Colors K1 `#343A46`, K2 `#495261`, K3 `#232832` and P1 `#A8422B`.
  - **Plateau poppy** (`plateau_poppy`): 8 × 8 × 11 voxels at 0.1 m (0.8 m × 0.8 m × 1.1 m tall), 248 voxels, part `prop`. Colors G3 `#2E4F22`, G1 `#587D3A`, G2 `#7EA856`, Y1 `#E5B53B`, Y2 `#F2C96B`, Y3 `#C98A4B` and M3 `#2E3844`.

  Most of these are the game's own: the bark is the tuber's T1 and the silk pack's B2, the shrub's greens are the scrub's sage, the poppy's greens the tuber's, A1 is brass, A2 and Y1 the yellow in use, P1 the boulders' clay. The basalt's are new but near others: K2 is 1 step of RGB from `#4A5262`, K1 is 7 from M3 `#2E3844` and K3 is 11 from shadow `#1D222B`, so basalt next to machine trim or in shade reads alike. `#E5B53B` is 33 from amber `#F5A623`; it isn't lit, so it doesn't read as a lamp.
- **Environment Variants** (Ryan's zip and five grids, 2026-11-24). Built and turned by `prop_sheet()` from `tools/voxgen/sheets/<name>.txt` (converted without running the script), his palettes as given; the grids, the script and the .vox files in his zip match voxel for voxel, and every model is face-connected. Origin at the footprint center on the ground, the sheet's front (-Y) facing -Z, all 0.2 m voxels, part `rock`; EC is in part `emit_crystal` (his script's name). S is shadow. The above-ground pair has P1 `#A8422B`, P2 `#8E3522`, P3 `#6E2617`, P4 `#5E2214` (the boulders'), D1 `#C26B4A` (the gulch's) and K1 `#343A46`; the underground three K1, K2 `#495261`, K3 `#232832` (the basalt's), EC `#38E1C6` (the teal) and Q1 `#2A8F85` (the fissures'). A palette lists colors a model may not use.
  - **Mesa butte stack** (`mesa_butte_stack`): 12 × 12 × 14 voxels (2.4 m × 2.4 m × 2.8 m tall), 686 voxels.
  - **Gulch bend corner** (`gulch_bend_corner`): 10 × 10 × 6 voxels (2.0 m × 2.0 m × 1.2 m tall), 442 voxels. It joins a channel along X to one along Z, with the straight gulch's floor, 0.8 m width, 1.2 m banks and bank bands; as built its mouths face +X and +Z. It doesn't use K1.
  - **Cavern crystal grotto** (`cavern_crystal_grotto`): 12 × 12 × 10 voxels (2.4 m × 2.4 m × 2.0 m tall), 818 voxels, 28 of them EC, the only lit ones in the pack. In the tunnels, its EC unlit.
  - **Shale tunnel** (`sub_shale_tunnel`): 10 × 10 × 8 voxels (2.0 m × 2.0 m × 1.6 m tall), 640 voxels. The bore runs along X, 0.8 m wide (sheet rows Y = 3..6) and 0.8 m tall (Z = 1..4), under a solid roof 0.6 m thick (Z = 5..7). The rover is 1.6 m wide and doesn't fit. Its Q1 is 2 voxels inside the wall, not seen; EC isn't used. Not placed.
  - **Sump cistern** (`sub_sump_cistern`): 10 × 10 × 8 voxels (2.0 m × 2.0 m × 1.6 m tall), 472 voxels. The water is Q1, unlit; EC isn't used. In the tunnels, its Q1 under the pool.

  The three underground ones are for the tunnels.
- **More Environment Variants** (Ryan's zip and four grids, 2026-11-24). Built as the Environment Variants, with their palettes and part names; the grids, the script and the .vox files in his zip match voxel for voxel (the seam wall then gets its border, below), and every model is face-connected.
  - **Mesa arch span** (`mesa_arch_span`): 14 × 10 × 12 voxels (2.8 m × 2.0 m × 2.4 m tall), 996 voxels. Its opening runs front to back over a floor 0.4 m up, 0.8 m wide at its narrowest and 1.2 m at its widest. The rover is 1.6 m wide and doesn't fit.
  - **Rim inner corner** (`rim_inner_corner`): 10 × 10 × 10 voxels (2.0 m × 2.0 m × 2.0 m tall), 564 voxels. Despite its name it is a convex outer corner: full height at one corner, stepping down with talus to the two sides away from it. It has no inside corner, so it doesn't turn the plateau rim inward. Neither K1 nor S is used.
  - **Crystal seam wall** (`sub_crystal_seam_wall`): 10 × 10 × 10 voxels (2.0 m × 2.0 m × 2.0 m tall), 616 voxels, 6 of them EC, lit. As 6 is under the 9-voxel cutoff, the generator gives them their `#1D222B` border (answer A): 15 of the voxels around them are S instead of Ryan's colors, the only change. In the tunnels, its EC unlit.
  - **Pillar vault** (`sub_pillar_vault`): 12 × 12 × 10 voxels (2.4 m × 2.4 m × 2.0 m tall), 912 voxels. EC and Q1 aren't used. In the tunnels.

  The two underground ones are for the tunnels.
- **Terrace pack** (Ryan's terrace generator and layer summaries, 2026-11-24). Built and turned by `prop_sheet()` from `tools/voxgen/sheets/<name>.txt`, all 0.2 m voxels, origin at the footprint center on the ground, the sheet's front (-Y) facing -Z, part `rock`; EC is in part `emit_crystal`. Colors P1..P4 (the boulders'), D1 (the gulch's), K1 (the basalt's), O1 `#C97A3B`, F1 `#6D7A4C` and F2 `#8A9663` (the shrub's sages), EC `#38E1C6` (the teal); S is shadow. Every model is face-connected. The ramp, the switchback and the endcap also dress the road edges, shrunk to 0.07 m voxels (`RoadEdges`).
  - Ramp, mid deck, upper bluff and endcap are his script's full grids. The ramp's summary does not agree with its grid (see `docs/decisions.md`); the grid was used. The ramp's and mid deck's sources say 10 tall; their top layers are empty, so they are built 9 and 7 tall. The switchback is his script `build_terrace_switchback_vox.py`, voxel for voxel; his summary and his other script differ from it. The rim overhang shelf had only a summary, so its gaps are filled [ASSUMPTION]; its 4 end voxels at Z=6 (X=0 and X=9, Y=2..3) are joined only sideways and on top. See `docs/decisions.md`.
  - **Terrace ramp block** (`terrace_ramp_block`): 10 × 10 × 9 voxels (2.0 m × 2.0 m × 1.8 m tall), 834 voxels. Stepped tread channel (D1) between side walls, sage (F1, F2) at the front-left. It reads as a block with a stepped D1 channel, not a clear ramp.
  - **Terrace mid deck** (`terrace_mid_deck`): 10 × 10 × 7 voxels (1.4 m tall), 570 voxels. Cliff bands, a crack (S) and a deck with a basalt (K1) rim.
  - **Terrace upper bluff** (`terrace_upper_bluff`): 10 × 10 × 14 voxels (2.8 m tall), 1132 voxels, 8 of them EC, lit, so the border pass puts S around them (14 voxels).
  - **Retaining wall endcap** (`retaining_wall_endcap`): 6 × 10 × 9 voxels (1.2 m × 2.0 m × 1.8 m tall), 374 voxels.
  - **Terrace switchback block** (`terrace_switchback_block`): 12 × 12 × 12 voxels (2.4 m cube), 1002 voxels, 8 of them EC, lit (11 voxels bordered). The S crack cells read nearly black on the stairs.
  - **Rim overhang shelf** (`rim_overhang_shelf`): 10 × 10 × 10 voxels (2.0 m cube), 783 voxels. The S recess under the shelf reads nearly black.
- **On the hills** (`HillDressing`): shrubs and poppies on the slopes, seven basalt clusters, three buttes, the arch, three outcrops (`rim_inner_corner`) and four short terrace rows (mid decks, upper bluffs, rim shelves and endcaps). Plants have no collision; each rock is a whole box that stops rovers and the uplink.
- **Cobalt Sentinel** (Ryan's rigged spider and crib, 2026-11-24): `cobalt_body` 6 × 5 × 12 voxels and `cobalt_leg` 6 × 4 × 2 at 0.025 m, joined by `TarantulaRig`; `sentinel_crib` 14 × 12 × 12 at 0.05 m, G1 as a see-through part `glass`, the 62 voxels of its built-in spider left out. The crib went out in slice 1246: she lives in `home_burrow_jungle`.
