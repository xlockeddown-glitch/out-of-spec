# Station layout (Slice 334)

Ryan: "the map needs better layout and organization. It should feel like a city,
but in a research-station style where things are spread out a bit."

## Plan

The ground (terrain.gd, hills, level areas) does not change, so old saves keep
their dug and tilled cells. Instead the sites are grouped into districts, each
with a plaza, and the one site that sat in the wrong place moves.

| District | Centre, reach | Role | Sites |
|---|---|---|---|
| Station Core | (0,0) r40 | home | farm, cal lab dome, house wing, field cal pad, notice board, Bram's bay, rover start, tunnel exit |
| Science Quarter | (-48,-48) r34 | labs | lab quarter, satellite relay, flooded aquifer (moved here) |
| Works District | (14,-30) r20 | industry / fab | mine pad, tunnel pad, Basalt Ridge |
| Port and Market | (0,94) r26 | trade | landing field, landing slab, shuttle terminal |
| Frontier | whole map | outlying | ice pad, Frost Flats, Valles, colony ruin, Olympus, polar pad |

Plazas (painted ground, lamps, a district sign): Station Square (6,32),
Science Plaza (-40,-60), Works Yard (6,-43), Market Square (-14,88),
East Post (90,28). Each plaza is flat to under 1 m over its whole painted reach (radius plus 1 m), keeps 1 m
clear of every pad box and built thing, and has its lamps and its sign off the road cells. The sign
faces the middle from 1 m inside the rim. It starts at the north edge and moves along the rim
if a path blocks that spot. Science Plaza sits off the relay road's level strip.

Plazas are kept clear of digging and building by `BiomeData.is_plaza_cell`, which is separate from
`is_road_cell`, so road lamps and the land's dressing do not treat a plaza as a road.

## The one move

The flooded aquifer pad moves from (-24,-22), where it crowded the farm edge,
into the Science Quarter at about (-30,-46). Old saves get `layout_version`
0 and are remapped on load (host only): rovers and rover-route points within 6 m of the
old pad move by the same offset and are set back on the ground there. Dug and tilled cells are left alone.

## Path network (Slice 335)

The `paths` list in `data/station_layout.json` connects 37 nodes with 39 paths.
The older `links` record the original plan. To change a road, edit its `from`
and `to` node IDs and optional `via` bends in metres. `PathNetwork` resolves
each end to a junction, pad edge or building apron. The `served_by` entries
link the house to the cal lab airlock and the rover start to the farm.

`BiomeData.road_lines()` supplies each path once for paint, ribbons and cell
checks. `road(id)` finds the shortest route from the farm. `branches()` gives
the route from each fork to its zone pad. Signs and lamps use `lit_road(id)`,
which includes the approach from the previous junction on short branches.

Run `tests/test_path_network.gd` after changing a path. It checks connectivity,
destination coverage, dead ends and clearance. Paths enter plaza paint only
to meet at the centre. Road lamps stay beyond the painted radius, including
the 1 m soft edge. Away from junctions and ends, paths stay 3 m apart.

Rover routes store stop IDs, so the layout stays at version 1. Existing
structures and dug cells load even where roads now cross them. Road
restrictions apply when placing a structure or digging a new cell.

## Tools

- `tools/layout_dump.gd` dumps heights, biomes, roads, sites and the layout.
- `tools/layout_map.py` draws that dump as a top-down map.
