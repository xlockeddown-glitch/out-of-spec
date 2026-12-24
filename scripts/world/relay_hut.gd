class_name RelayHut
extends RefCounted

const ID: String = "relay_hut"
const DOOR: String = "relay_door"
const EXIT := Vector2i(5, 2)
const SPAWN := Vector2i(4, 2)
const CELLS: Dictionary[String, Vector2i] = {
	"table": Vector2i(3, 3), "dish": Vector2i(4, 1), "stove": Vector2i(2, 1),
}


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = WhiteWalk.line("hut")
	area.no_hatch = true
	area.spawn_cell = SPAWN
	area.hatch_cell = EXIT
	area.rows = PackedStringArray(["#######", "#.....#", "#.....#", "#.....#", "#######"])
	area.look = {"ambient": Color("#ffebd3"), "bg": Color("#1d2731"), "ambient_energy": 0.82}
	return area
