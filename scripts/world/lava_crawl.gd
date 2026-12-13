class_name LavaCrawl
extends RefCounted
## Layout, colours, puzzle settings and cache contents are [PLACEHOLDER].

const ID := "lava_crawl"
const HUB_HATCH_CELL := Vector2i(15, 12)
const THEME := { "fog": Color("291c19"), "fog_density": 0.025, "cracks": true, "floor": Color("392c2a"), "wall": Color("201c23"),
	"accent": Color("ff722e"), "ambient": Color("df8754") }
const ROWS: PackedStringArray = [
	"###################",
	"#.....#...#########",
	"#.###.#.#.#########",
	"#...#...#.........#",
	"#.#.###.#.###.###.#",
	"#.#.....#...#...#.#",
	"#.#####.#########.#",
	"#.......#########.#",
	"###################",
]


static func hub_position() -> Vector3:
	return TunnelRock.at(HUB_HATCH_CELL)


static func near_hub_hatch(at: Vector3) -> bool:
	var there := hub_position()
	return Vector2(at.x - there.x, at.z - there.z).length() <= ZoneDepth.REACH_M


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.nodes = HandMining.nodes_for(ID)
	area.hub_place = LavaHub.ZONE
	area.near_hub = near_hub_hatch
	area.title = "Basalt service tubes"
	area.theme = THEME
	area.rows = ROWS
	area.spawn_cell = Vector2i(2, 1)
	area.hatch_cell = Vector2i(1, 1)
	area.hazards["dark"] = true
	area.exit_scene = SceneSwitcher.TUNNELS_SCENE
	area.exit_text = "Back to the lava tubes"
	area.doors = [{ "id": "power", "cell": Vector2i(10, 3) }, { "id": "track", "cell": Vector2i(16, 3) }, { "id": "grate", "cell": Vector2i(17, 5) }]
	area.pieces = [{ "id": "socket", "kind": "socket", "label": "BREAKER BOX", "cell": Vector2i(9, 2), "requires": "breaker", "door": "power" },
		{ "id": "sled", "kind": "block", "label": "PUSH SLED", "cell": Vector2i(13, 5), "pad": Vector2i(15, 5), "door": "track" }]
	area.caches = [{ "id": "breaker", "cell": Vector2i(1, 7), "label": "BREAKER CACHE", "reward": { "pickup": "breaker" } },
		{ "id": "stores", "cell": Vector2i(17, 7), "reward": { "items": { "gauge_blocks": 1, "old_standard": 1, "optical_silk_spool": 1, "vent_pepper": 1 }, "decor": ["decor_crate_lamp"], "recipes": ["saffron_fish"] } }]
	area.levers = [{ "id": "release", "cell": Vector2i(17, 3), "door": "grate" }]
	return area
