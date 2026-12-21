# Slice 364, playtest round: flicker, path ends, lamps

Everything here is drawn only with the cute look on. The look is a local setting, so no rule,
saved value, collider or synced value reads it. With the look off nothing changes.
Views 07 to 11 are in `before/` and `after/`.

## Note 1: flickering floors
Cause: the top of Bram's bay floor lay in the same plane as the ground (13.96 m2 of it), and the
dock deck and some other floors were within a few centimetres of the ground or cut by it.
Fix: `cute_floors.gd` raises the drawn meshes only (about 3 cm clear of the highest ground under
them, and clear of each other). Colliders stay put. The ruin steps are lifted the same way.

Least gap after the fix, measured from the mesh data (m):

| Floor | Gap |
|---|---|
| Bay floor over ground | .030 |
| Dock deck over bay floor | .026 |
| Gulch bend, tiles A B C E F (was 1.4 to 1.5 m2 in clash each) | .030 |
| Ruin steps (was .41 m2) | .033 |
| Lab Quarter Pad_0, 1, 2, 3 (Pad_0 and Pad_2 were .19 m2) | .066, .149, .034, .182 |
| Marker pads: lab, badlands, basalt, frost, landing | .032, .035, .036, .035, .032 |
| Landing slab | .035 |
| Geodesic lab floor | .200 |
| Feed stones | .120 |
| Sinkhole discs, over the highest ground | .04, .06 |

The ice ramp sat about 1.1 m under the ground that covers it and is drawn on top of it now.
Small scatter patches owned by other slices still touch the ground and were left alone:
polar spike, cooled-flow rubble, frost ridge, CO2 vents, dust-devil track, hill plants, road edges.

## Note 2: path ends
Cause: lines ran to a node's centre or stopped short with a round end, whatever the target faced.
Fix: one table in `drawn_paths.gd` gives each end a point on the target's face and the way that
face looks. The path comes in straight, centred, and ends in a paved apron cut square to the edge.

- Lab Quarter: the path goes to the 4 m marker pad, not to one of the 4.8 m decks, so the
  suspected 0.4 m gap does not apply.
- Lab Quarter: the branch leaves the main path level with the pad's north approach, so there is no loop.
  It does not use the nearer east edge, because the pad's fixed, clickable sign stands there.
- Doorsteps are 1.6 m deep, or 1.0 m at the aquifer, mine, ice ramp, landing slab, shuttle terminal,
  Lab Quarter (more would reach diggable ground) and Frost Flats (a bend is close).
- Colony ruin: the path stops at a paved apron short of the hab. That is the last protected ground.

### Dig protection
Paths are drawn on ground the rules already protect, and `test_drawn_paths.gd` checks that with
`Terrain.dig_problem` over seeds 0, 7, 1234 and 99991. The exceptions are doorsteps at doors that
have no protected strip in front. A player can dig there and the paint follows the ground.

| Place | Terrain cell: m2 |
|---|---|
| Frost pad | (0,-37) .63 |
| Ice ramp | (-7,-37) 3.38, (-7,-36) 2.07, (-6,-36) 2.19 |
| Mine doors | (5,-17) 3.44, (6,-17) 4.0 |
| Valles gate | (38,7) 3.0, (39,7) 1.13, (38,8) 3.0, (39,8) 1.13 |
| Polar gate | (-40,13) 1.13, (-39,13) 3.0, (-40,14) 1.13, (-39,14) 3.0 |
| Shuttle terminal | (3,49) 3.69, (4,49) 1.82 |
| Landing slab | (-1,50) 3.19, (0,50) 3.19 |
| Slivers | (-27,-33) .125, (-22,-17) .19 |

## Note 3: lamps and signs
Cause: lamps were placed from the gameplay road lines and plaza circles, not from the paths drawn.
Fix: `DrawnPaths.on_drawn_path(point, margin)` is the one check. `drawn_posts.gd` places the drawn
lamps and signs beside the path, about 5 m or more apart, away from doors and signs, with a small
hash-based shift. `RoadLamps.spots()`, `lamp_spots()` and `sign_at()` return what they did.

- Road lamps drawn of planned: lab 4/4, badlands 5/5, basalt 3/4, frost 5/5, landing 5/5,
  aquifer 2/2, Valles 3/3, Olympus 5/5, polar 4/4, mine 2/2, ice 2/3. A lamp with no good spot is left out.
- Plaza lamps: 4 each, station square 3. Plaza signs moved: station square 5.0 m, market 1.0 m,
  east post .9 m. No exit sign moved.
- Visual-only clutter, decals and road-edge stones on a path are skipped.
- Solid things are not moved. Hill rocks, farm boulders and big props are off the path for the
  same four seeds.

## Bake time
Ground bake about 76 ms before, 185 to 260 ms now. Placing posts adds about 96 ms the first time
and 36 ms after that. Both run when the world is built, never per frame.

## Why big rocks differ between some before and after shots
Not this slice. The big solid rocks for one world seed depend on which seed the process saw first:
`SurfaceScatter._static_clear` holds hill rocks, which move with the seed, but is kept when the seed
changes. Seed 357 gives 25, 27 or 28 big rocks by history, the same with the look on or off.
The capture tool starts each view from a random seed, so its rocks vary. Needs its own fix: the
rocks are solid, so a host and a guest with different histories could disagree.

## Who built this round
- Base: a Claude subagent, with small fixes by the Claude session running the slice.
- Deeper doorsteps: Astra (router job 1220-010838-6448).
- Earlier job 1219-223607-1f84 left a mix of Astra, Grok and Claude edits. It was rendered and compared.
  None of its code is here. Its deeper doorsteps and loop-free Lab Quarter branch were used as reference.
