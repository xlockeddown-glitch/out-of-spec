class_name AquiferCrawl
extends RefCounted
## Layout, colours, puzzle settings and cache contents are [PLACEHOLDER].

const ID := "aquifer_crawl"
const HUB_HATCH_CELL := Vector2i(16, 12)
const THEME := { "fog": Color("406579"), "fog_density": 0.012, "floor": Color("506878"), "wall": Color("334957"),
	"accent": Color("55d5e2"), "ambient": Color("b2d8ed") }
const ROWS: PackedStringArray = [
	"###################",
	"#.....#####....#..#",
	"#.~~..vvvvv.~~.#..#",
	"#.~~.........~.F..#",
	"#.....vvvvv....F..#",
	"#.....#####....#..#",
	"################.##",
	"##############....#",
	"###################",
]


static func hub_position() -> Vector3:
	return TunnelRock.at_in(AquiferDepth.hub_grid(), HUB_HATCH_CELL)


static func near_hub_hatch(at: Vector3) -> bool:
	var there := hub_position()
	return Vector2(at.x - there.x, at.z - there.z).length() <= ZoneDepth.REACH_M


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.nodes = HandMining.nodes_for(ID)
	area.hub_place = AquiferDepth.ZONE
	area.near_hub = near_hub_hatch
	area.title = "Pump-house flood galleries"
	area.theme = THEME
	area.flood_gate = "drain"
	area.rows = ROWS
	area.spawn_cell = Vector2i(2, 1)
	area.hatch_cell = Vector2i(1, 1)
	area.hazards["falls"] = true
	area.exit_scene = SceneSwitcher.AQUIFER_SCENE
	area.exit_text = "Back to the pump house"
	area.doors = [{ "id": "sluice", "cell": Vector2i(11, 3) }, { "id": "locker", "cell": Vector2i(16, 6) }]
	area.levers = [{ "id": "sluice_lever", "cell": Vector2i(1, 5), "door": "sluice" }]
	area.pieces = [{ "id": "inlet", "kind": "valve", "label": "1 · INLET", "cell": Vector2i(4, 5), "order": 0, "door": "drain" },
		{ "id": "outlet", "kind": "valve", "label": "2 · OUTLET", "cell": Vector2i(12, 1), "order": 1, "last": true, "door": "drain" },
		{ "id": "log", "kind": "note", "label": "PUMP LOG", "cell": Vector2i(13, 5), "text": "Service log: inlet before outlet. Locker code 417." },
		{ "id": "panel", "kind": "keypad", "label": "LOCKER KEYPAD", "cell": Vector2i(17, 4), "code": "417", "door": "locker" }]
	area.caches = [{ "id": "stores", "cell": Vector2i(14, 7), "reward": { "items": { "gauge_blocks": 1, "old_standard": 1, "optical_silk_spool": 1, "aquifer_moss": 1, "pond_cress": 4, "aqua_greens": 4 }, "decor": ["decor_old_plaque", "decor_silk_throw"], "recipes": ["moss_fish_pie", "deep_soup_ration"] } }]
	return area
