class_name VallesCrawl
extends RefCounted
## Valles Marineris' crawlspace (slice 322): an open, tiered cleft in the canyon wall, not a maze.
## Three bands (low, middle, upper) joined by drops ('v' ledge cells: stepping on one is a fall, and
## the walker is put safely back). A WINCH, cranked with E, runs a bridge across the gap in the low
## band; past it a LADDER, which starts raised, is let down to climb to the middle and upper bands,
## and the high alcove beyond. Three caches: gauge blocks (behind the bridge), an old standard (middle
## band) and silk (the high alcove). Every number and name is a [PLACEHOLDER].

const ID: String = "valles_crawl"
## The hub cell of the hatch down into it: a free floor cell shared by every Valles hub plan.
const HUB_HATCH_CELL := Vector2i(12, 8)
const ROWS: Array[String] = [
	"#####################",
	"#...................#",
	"#...................#",
	"#####vvvvvvv####v####",
	"#...................#",
	"#...................#",
	"#####vvvv#######v####",
	"#........vv.........#",
	"#........vv.........#",
	"######.##############",
	"##.....##############",
	"#####################",
]


static func hub_position() -> Vector3:
	return TunnelRock.at_in(VallesDepth.hub_grid(), HUB_HATCH_CELL)


static func near_hub_hatch(at: Vector3) -> bool:
	var there: Vector3 = hub_position()
	return Vector2(there.x - at.x, there.z - at.z).length() <= ZoneDepth.REACH_M


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.nodes = HandMining.nodes_for(ID)
	area.title = "VALLES MARINERIS CLEFT"
	area.rows = PackedStringArray(ROWS)
	area.rows_added = 2  # The side passage to the arch (slice 1265).
	area.spawn_cell = Vector2i(1, 8)
	area.hatch_cell = Vector2i(1, 7)
	area.hazards = { "air": false, "cold": false, "dark": false, "falls": true }
	area.pets_allowed = false
	area.pieces = [
		{ "id": "winch", "kind": "winch", "cell": Vector2i(7, 8), "turns": 5,
				"covers": [Vector2i(9, 7), Vector2i(10, 7), Vector2i(9, 8), Vector2i(10, 8)] },
		{ "id": "ladder", "kind": "ladder", "cell": Vector2i(16, 7),
				"covers": [Vector2i(16, 6), Vector2i(16, 3)] },
	]
	area.caches = [
		{ "id": "c0", "cell": Vector2i(18, 8), "reward": { "credits": 40, "decor": ["decor_gauge_block_set"], "items": { "canyon_saffron": 1 }, "recipes": ["pickled_turnip"] } },
		{ "id": "c1", "cell": Vector2i(3, 5), "reward": { "credits": 50, "decor": ["decor_old_standard"], "items": { "crisp_crumb": 1 }, "recipes": ["berry_crumble"] } },
		{ "id": "c2", "cell": Vector2i(2, 1), "reward": { "credits": 60, "decor": ["decor_silk_spool"], "items": { "mine_cumin": 1 }, "recipes": ["long_walk_stew"] } },
	]
	# The alcove is drawn raised; the collision stays one flat floor (a visual height only).
	area.high_cells = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1),
			Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2)]
	area.look = {
		"floor": Color(0.62, 0.34, 0.22), "wall": Color(0.55, 0.26, 0.16), "bg": Color(0.35, 0.2, 0.14),
		"ambient": Color(0.9, 0.62, 0.45), "ambient_energy": 0.8, "sky": true, "lights": [],
	}
	area.exit_scene = SceneSwitcher.VALLES_SCENE
	area.exit_text = "Back up to the canyon floor"
	area.hub_place = VallesDepth.ZONE
	area.near_hub = near_hub_hatch
	return area
