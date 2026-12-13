class_name IceCrawl
extends RefCounted
## The Ice Caves' crawlspace (slice 322): a winding, slippery ice maze off the hub, cold on the suit
## (the cold clock; at 0 you are sent back up), lit by icicles. Two puzzles beyond a plain door:
## carry the HEATER to the frozen door and let it thaw, then turn two MIRRORS so the lamp's beam
## reaches the receiver, which opens the second door. Three caches: gauge blocks, an old standard
## and silk; the first is behind the frozen door, the other two behind the beam's door. Every number,
## name and look is a [PLACEHOLDER]; the skills (319) are awarded by WalkAreaPieces.

const ID: String = "ice_crawl"
## The hub cell of the hatch down into it: a free floor cell of IceDepth.hub_grid().
const HUB_HATCH_CELL := Vector2i(17, 13)
const ROWS: Array[String] = [
	"###################",
	"#...#.......#.....#",
	"#.#.#.#####.#.###.#",
	"#.#...#.#.#...#.#.#",
	"#.#####.#.#####.#.#",
	"#.......#.......#.#",
	"#########.#######.#",
	"#.......#.#.......#",
	"#.#####.#.#.#####.#",
	"#...........#.....#",
	"###################",
]


static func hub_position() -> Vector3:
	return TunnelRock.at_in(IceDepth.hub_grid(), HUB_HATCH_CELL)


static func near_hub_hatch(at: Vector3) -> bool:
	var there: Vector3 = hub_position()
	return Vector2(there.x - at.x, there.z - at.z).length() <= ZoneDepth.REACH_M


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.nodes = HandMining.nodes_for(ID)
	area.title = "ICE CAVES CRAWLSPACE"
	area.rows = PackedStringArray(ROWS)
	area.spawn_cell = Vector2i(2, 1)
	area.hatch_cell = Vector2i(1, 1)
	area.hazards = { "air": false, "cold": true, "dark": false, "falls": false }
	area.pets_allowed = false
	area.slippery = true
	# The heater waits in a dead end of the first maze; the frozen door is the only way on.
	area.doors = [
		{ "id": "d_frost", "cell": Vector2i(4, 3), "kind": "frozen" },
		{ "id": "d_beam", "cell": Vector2i(17, 5) },
	]
	area.pieces = [
		{ "id": "heater", "kind": "heater", "cell": Vector2i(7, 3) },
		{ "id": "lamp", "kind": "lamp", "cell": Vector2i(5, 1), "dir": 1 },
		{ "id": "m1", "kind": "mirror", "cell": Vector2i(11, 1), "start": 0 },
		{ "id": "m2", "kind": "mirror", "cell": Vector2i(11, 3), "start": 3 },
		{ "id": "recv", "kind": "receiver", "cell": Vector2i(13, 3), "door": "d_beam" },
	]
	area.caches = [
		{ "id": "c0", "cell": Vector2i(16, 1), "reward": { "credits": 30, "decor": ["decor_gauge_block_set"], "items": { "ice_salt": 1 }, "recipes": ["turnip_bake"] } },
		{ "id": "c1", "cell": Vector2i(15, 9), "reward": { "credits": 45, "decor": ["decor_old_standard"], "items": { "crisp_crumb": 1 }, "recipes": ["fish_chowder"] } },
		{ "id": "c2", "cell": Vector2i(1, 7), "reward": { "credits": 35, "decor": ["decor_silk_spool"], "items": { "ice_salt": 1 }, "recipes": ["green_pods"] } },
	]
	area.look = {
		"floor": Color(0.62, 0.78, 0.88), "wall": Color(0.40, 0.56, 0.70), "bg": Color(0.02, 0.04, 0.08),
		"ambient": Color(0.45, 0.58, 0.75), "ambient_energy": 0.7, "icicles": true,
		"lights": [{ "cell": Vector2i(3, 1), "color": Color(0.5, 0.75, 1.0) }, { "cell": Vector2i(9, 1), "color": Color(0.5, 0.75, 1.0) },
				{ "cell": Vector2i(13, 1), "color": Color(0.6, 0.85, 1.0) }, { "cell": Vector2i(5, 5), "color": Color(0.5, 0.75, 1.0) },
				{ "cell": Vector2i(9, 7), "color": Color(0.6, 0.85, 1.0) }, { "cell": Vector2i(3, 9), "color": Color(0.5, 0.75, 1.0) },
				{ "cell": Vector2i(15, 7), "color": Color(0.6, 0.85, 1.0) }],
	}
	area.exit_scene = SceneSwitcher.ICE_SCENE
	area.exit_text = "Back up to the ice hall"
	area.hub_place = IceDepth.ZONE
	area.near_hub = near_hub_hatch
	return area
