class_name MaybeYard
extends RefCounted
## The Test Yard behind The Maybe's shed (slice 604): where everything The Maybe built was tried
## out first. Data only; MaybeYardRoom draws it. No hatch: a side door leads in from the shed and
## a gate leads out to the farm.

## Sizes, colors and every line of text here are drafts.
const _note: String = "[PLACEHOLDER] numbers and DRAFT copy, for Ryan to edit"

const ID: String = "maybe_yard"
const SHED_DOOR: String = "maybe_back_door"
const GATE: String = "maybe_yard_gate"
const DOOR_CELL := Vector2i(5, 1)
const DOOR_LAND := Vector2i(5, 2)
const GATE_CELL := Vector2i(14, 11)
const GATE_LAND := Vector2i(14, 10)
## The back door's place in the shed, in its low front rim.
const SHED_CELL := Vector2i(6, 6)
const SHED_LAND := Vector2i(5, 6)
## The episode of The Maybe that opens the back door.
const OPENED_BY: String = "seed_cannon"

## Where a player stands to use each thing. Slice 605 hangs its quest on the first four, by name.
const CELLS: Dictionary[String, Vector2i] = {
	"cloud_oven": Vector2i(3, 6), "dip_baths": Vector2i(15, 6),
	"tea_tray": Vector2i(6, 10), "yard_lamp": Vector2i(8, 10), "thimble_kitchen": Vector2i(13, 1),
	"scones": Vector2i(1, 5),
	"plan_umbrella": Vector2i(1, 8), "plan_ladder": Vector2i(1, 9), "plan_silence": Vector2i(1, 10),
}
const NAMES: Dictionary[String, String] = {
	"cloud_oven": "Cloud oven", "dip_baths": "Dip baths", "tea_tray": "Tea tray", "yard_lamp": "Yard lamp",
	"thimble_kitchen": "Thimble kitchen", "scones": "Plate of scones",
	"plan_umbrella": "Plan: shoe umbrella", "plan_ladder": "Plan: ladder for one leg",
	"plan_silence": "Plan: a louder silence",
}
const LINES: Dictionary[String, String] = {
	"cloud_oven": "Makes clouds. Bakes scones. Will not say which first.",
	"dip_baths": "One is a bath. One is a mistake.",
	"tea_tray": "Tested to one cup.", "yard_lamp": "Yard lamp.",
	"thimble_kitchen": "Serves forty. Forty what is not written down.",
	"scones": "Fossils? No. Tuesday's.",
	"plan_umbrella": "A shoe umbrella. Stamped NO. The other shoe got wet.",
	"plan_ladder": "A ladder for one leg. Stamped NO. Twice, by a left foot.",
	"plan_silence": "A louder silence. Stamped NO. Nobody heard why.",
}
const SHUT_NOTE: String = "NOT YET.\n(Ask me about\nthe cannon.)"
const FARM_SIGN: String = "OPENS FROM THE\nOTHER SIDE."

## The terrace by the back wall: its cells, and how high each stands.
const TERRACE: Dictionary[Vector2i, float] = {
	Vector2i(9, 2): 0.95, Vector2i(10, 2): 0.95, Vector2i(11, 2): 0.95,
	Vector2i(9, 3): 0.55, Vector2i(10, 3): 0.55, Vector2i(11, 3): 0.55,
}


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = "The Test Yard"
	area.rows = PackedStringArray([
		"###################",
		"####...#####...####",
		"###......####.#####",
		"##......v###v...###",
		"##...............##",
		"#.................#",
		"#.................#",
		"##..............vv#",
		"#.#..............##",
		"#...............###",
		"#.#......xx......##",
		"#####....###....###",
		"###################",
	])
	area.spawn_cell = DOOR_LAND
	area.hatch_cell = DOOR_LAND  # Never drawn: there is no hatch.
	area.no_hatch = true
	area.exit_scene = SceneSwitcher.FARM_SCENE
	area.look = {"wall": Color("#7d8f86"), "floor": Color("#c2ab86"),
		"ambient": Color("#b9c6ea"), "bg": Color("#243038"), "ambient_energy": 0.8}
	area.rooms = [
		{"id": "kitchen", "rect": Rect2i(12, 1, 3, 2), "floor": Color("#cbb692"), "breaker": ""},
		{"id": "baths", "rect": Rect2i(13, 5, 5, 3), "floor": Color("#b3ab93"), "breaker": ""},
		{"id": "oven", "rect": Rect2i(1, 4, 4, 3), "floor": Color("#b3a08a"), "breaker": ""},
		{"id": "plans", "rect": Rect2i(1, 8, 2, 3), "floor": Color("#bb9f7a"), "breaker": ""},
	]
	return area


## The case that opens the yard. `farm` is the farm's state: the host's own, or a guest's copy.
static func is_open(farm: Node) -> bool:
	return OPENED_BY in farm.maybe_state.solved


## The yard's two doors, for SideRooms.
static func doors() -> Array[Dictionary]:
	return [
		{"id": SHED_DOOR, "open": is_open, "ends": [
			{"area": MaybeShed.ID, "cell": SHED_CELL, "land": SHED_LAND, "text": "Out the back door"},
			{"area": ID, "cell": DOOR_CELL, "land": DOOR_LAND, "text": "Back to the shed"}]},
		{"id": GATE, "open": func(_farm: Node) -> bool: return false, "ends": [
			{"area": "", "spot": func(_farm: Node) -> Vector3: return MaybeShed.gate_spot(), "text": "The yard gate"},
			{"area": ID, "cell": GATE_CELL, "land": GATE_LAND, "text": "Out to the rover pad"}]},
	]
