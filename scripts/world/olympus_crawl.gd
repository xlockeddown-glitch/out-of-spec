class_name OlympusCrawl
extends RefCounted
## The Olympus vent crawl (slice 323): the toughest crawlspace, a multi-level volcanic vent system
## off the Olympus caves hub. Three levels (UPPER VENT, MIDDLE VENT, LOWER VENT) of one 30 x 30
## grid, joined by ladders. Each stretch is gated by a door a puzzle opens, in order:
##   UPPER  lever l0 -> d_lever; ladder down; cache c0.
##   MIDDLE three steam valves -> d_steam; refill R2; four pressure plates in order -> d_plate; cache c1.
##   LOWER  refill R3; a dark chamber (cache c2); two switches held at once -> d_pair; the final cache c3.
## The air is short (AIR_LIMIT_S) and there are three refill stations (R1 by the start, R2 mid, R3
## deep). Every number, name and the look are [PLACEHOLDER]s. Static, like MineCrawl.

const ID: String = "olympus_crawl"
## The hub cell of the hatch down into it: a floor cell of the landing (OlympusDepth.LANDING), clear
## of every outline's way down, way up, start, exit pad and notice board (tests/test_olympus_crawl.gd).
const HUB_HATCH_CELL := Vector2i(14, 16)
## Seconds of air a visit holds [PLACEHOLDER]. At the 4 m/s walk the whole tour is about 160 s, so a
## limit under half of that makes two refills a must (tests/test_olympus_crawl.gd). The brief said 150 s,
## but a 30 x 30 grid cannot hold a 300 s walk, so 150 s would need no refill at all.
const AIR_LIMIT_S: float = 75.0
const HOLD_S: float = 10.0
## The dark chamber of the lower level: only here the torch is short.
const DARK_CHAMBER := Rect2i(10, 22, 6, 3)
const LABEL_COLOR := Color(0.95, 0.55, 0.20)
const REFILL_NAMES: Dictionary = { "r1": "AIR (START)", "r2": "AIR (MID)", "r3": "AIR (DEEP)" }

const ROWS: Array[String] = [
	# --- UPPER VENT (rows 0-9): spawn (2,1), hatch (1,1); ladder down at (2,8)
	"##############################",
	"#............................#",
	"############################.#",
	"#............................#",
	# Two bends leave shelves on opposite sides of an unbroken wall before the lever door.
	"#.###..###..##################",
	"#.#..###..###................#",
	"#.............##############.#",
	"#################............#",
	"#.................##.###.#####",
	"##############################",
	# --- MIDDLE VENT (rows 10-19): arrive (2,10); plate room x 10-16, rows 14-16; ladder down at (6,18)
	"#............................#",
	"############################.#",
	"#............................#",
	"#.############################",
	"#................#############",
	"##########...................#",
	"##########.......###########.#",
	"############################.#",
	"#............................#",
	"##############################",
	# --- LOWER VENT (rows 20-29): arrive (6,20); dark chamber x 10-15, rows 22-24
	"#............................#",
	"############################.#",
	"##########...................#",
	"##########......##############",
	"#...............##############",
	"#.############################",
	"#............................#",
	"#............#...............#",
	"###############..............#",
	"##############################",
]


static func hub_position() -> Vector3:
	return TunnelRock.at_in(OlympusDepth.hub_grid(), HUB_HATCH_CELL)


static func near_hub_hatch(at: Vector3) -> bool:
	var there: Vector3 = hub_position()
	return Vector2(there.x - at.x, there.z - at.z).length() <= ZoneDepth.REACH_M


## A plate of dark boards with a basalt rim and a label over the vent hatch [PLACEHOLDER].
static func build_hub_hatch(decor: Node3D) -> void:
	var at: Vector3 = hub_position()
	decor.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.8, 0.08, 1.8)), at + Vector3(0.0, 0.04, 0.0), TunnelLook.flat_mat(Color(0.40, 0.18, 0.10))))
	decor.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.4, 0.10, 1.4)), at + Vector3(0.0, 0.06, 0.0), TunnelLook.flat_mat(Color(0.08, 0.07, 0.07))))
	decor.add_child(TunnelLook.label("VENT CRAWL", at + Vector3(0.0, 1.0, 0.0), LABEL_COLOR))


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.hub_place = OlympusDepth.ZONE
	area.near_hub = near_hub_hatch
	area.nodes = HandMining.nodes_for(ID)
	area.title = "OLYMPUS VENT CRAWL"
	area.rows = PackedStringArray(ROWS)
	area.spawn_cell = Vector2i(2, 1)
	area.hatch_cell = Vector2i(1, 1)
	area.hazards = { "air": true, "cold": false, "dark": false, "falls": false }
	area.pets_allowed = false
	area.air_limit_s = AIR_LIMIT_S
	area.exit_scene = SceneSwitcher.OLYMPUS_SCENE
	area.exit_text = "Back up to the Olympus hub"
	area.levels = [
		{ "name": "UPPER VENT", "rows_from": 0, "rows_to": 9, "tint": Color(0.55, 0.42, 0.33) },
		{ "name": "MIDDLE VENT", "rows_from": 10, "rows_to": 19, "tint": Color(0.52, 0.30, 0.24) },
		{ "name": "LOWER VENT", "rows_from": 20, "rows_to": 29, "tint": Color(0.44, 0.22, 0.20) },
	]
	area.ladders = [
		{ "id": "down_a", "cell": Vector2i(2, 8), "to_cell": Vector2i(2, 10), "text": "Climb down to the middle vent" },
		{ "id": "up_a", "cell": Vector2i(2, 10), "to_cell": Vector2i(2, 8), "text": "Climb up to the upper vent" },
		{ "id": "down_b", "cell": Vector2i(6, 18), "to_cell": Vector2i(6, 20), "text": "Climb down to the lower vent" },
		{ "id": "up_b", "cell": Vector2i(6, 20), "to_cell": Vector2i(6, 18), "text": "Climb up to the middle vent" },
	]
	area.refills = [
		{ "id": "r1", "cell": Vector2i(5, 1) },
		{ "id": "r2", "cell": Vector2i(24, 12) },
		{ "id": "r3", "cell": Vector2i(27, 20) },
	]
	area.levers = [{ "id": "l0", "cell": Vector2i(8, 3), "door": "d_lever" }]
	area.valves = [
		{ "id": "v1", "cell": Vector2i(8, 10), "states": 3 },
		{ "id": "v2", "cell": Vector2i(14, 10), "states": 2 },
		{ "id": "v3", "cell": Vector2i(22, 10), "states": 4 },
	]
	area.valve_doors = [{ "door": "d_steam", "want": { "v1": 2, "v2": 1, "v3": 3 } }]
	area.plates = [
		{ "id": "pa", "cell": Vector2i(11, 15) },
		{ "id": "pb", "cell": Vector2i(13, 15) },
		{ "id": "pc", "cell": Vector2i(15, 15) },
		{ "id": "pd", "cell": Vector2i(13, 16) },
	]
	area.plate_doors = [{ "door": "d_plate", "sequence": ["pc", "pa", "pd", "pb"] }]
	area.pair_switches = [
		{ "id": "s1", "cell": Vector2i(8, 26), "door": "d_pair" },
		{ "id": "s2", "cell": Vector2i(12, 27), "door": "d_pair" },
	]
	area.dark_cells = [DARK_CHAMBER]
	area.doors = [
		{ "id": "d_lever", "cell": Vector2i(14, 5) },
		{ "id": "d_steam", "cell": Vector2i(14, 12) },
		{ "id": "d_plate", "cell": Vector2i(17, 15) },
		{ "id": "d_pair", "cell": Vector2i(14, 26) },
	]
	# Rewards climb with the depth; the credits beat the mine's 40.
	area.caches = [
		{ "id": "c0", "cell": Vector2i(20, 8), "reward": { "credits": 60, "decor": ["decor_vent_lamp"], "items": { "vent_pepper": 1 }, "recipes": ["vent_curry"] } },
		{ "id": "c1", "cell": Vector2i(1, 18), "reward": { "credits": 90, "standards": ["pressure_controller"], "decor": ["decor_basalt_vase"], "items": { "olympus_truffle": 1 }, "recipes": ["truffle_stew"] } },
		{ "id": "c2", "cell": Vector2i(12, 23), "reward": { "credits": 140, "decor": ["decor_steam_gauge_art"], "items": { "canyon_saffron": 1, "mine_cumin": 1 }, "recipes": ["crew_roast"] } },
		{ "id": "c3", "cell": Vector2i(15, 28), "reward": { "credits": 250, "standards": ["rubidium_reference"], "decor": ["decor_vent_lamp"], "find": "pet_rare", "items": { "olympus_truffle": 2 }, "recipes": ["grand_pie", "masterwork_hotpot", "crew_table"] } },
	]
	return area
