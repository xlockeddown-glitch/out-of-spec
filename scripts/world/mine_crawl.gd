class_name MineCrawl
extends RefCounted
## The Colony Mine's proof crawlspace (slice 320): a short maze off the hub, one lever
## that opens one door and one loot cache behind it. Only the dark hazard is on
## [PLACEHOLDER]. Every number and the look are placeholders.

const ID: String = "mine_crawl"
## The hub cell of the hatch down into it: a free floor cell of MineDepth.hub_grid().
const HUB_HATCH_CELL := Vector2i(9, 13)
const ROWS: Array[String] = [
	"############",
	"#......#...#",
	"#.####.#.#.#",
	"#.#....#.#.#",
	"#.#.####.###",
	"#........###",
	"############",
]


static func hub_position() -> Vector3:
	return TunnelRock.at_in(MineDepth.hub_grid(), HUB_HATCH_CELL)


static func near_hub_hatch(at: Vector3) -> bool:
	var there: Vector3 = hub_position()
	return Vector2(there.x - at.x, there.z - at.z).length() <= ZoneDepth.REACH_M


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.nodes = HandMining.nodes_for(ID)
	area.title = "COLONY MINE CRAWLSPACE"
	area.rows = PackedStringArray(ROWS)
	area.spawn_cell = Vector2i(2, 1)
	area.hatch_cell = Vector2i(1, 1)
	area.hazards = { "air": false, "cold": false, "dark": true, "falls": false }
	area.levers = [{ "id": "l0", "cell": Vector2i(3, 3), "door": "d0" }]
	area.doors = [{ "id": "d0", "cell": Vector2i(5, 5) }]
	area.caches = [{ "id": "c0", "cell": Vector2i(10, 3), "reward": { "credits": 40, "items": { "mine_cumin": 1, "crisp_crumb": 1 }, "recipes": ["pod_hotpot"] } }]
	area.exit_scene = SceneSwitcher.MINE_SCENE
	area.exit_text = "Back up to the mine hub"
	area.hub_place = MineDepth.ZONE
	area.near_hub = near_hub_hatch
	return area
