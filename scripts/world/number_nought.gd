class_name NumberNought
extends RefCounted

const ID: String = "number_nought"
const LADDER := Vector2i(1, 8)
const HOIST := Vector2i(11, 8)
const CELLS: Dictionary[String, Vector2i] = {
	"mark": Vector2i(5, 2), "tip": Vector2i(9, 2), "shelf": Vector2i(12, 1),
	"label": Vector2i(1, 5), "chalk": Vector2i(6, 6), "drum": Vector2i(14, 8)}

static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = PatchQuests.line("cellar")
	area.no_hatch = true
	area.spawn_cell = LADDER
	area.hatch_cell = LADDER
	area.rows = PackedStringArray([
		"#################", "####..####....###", "##.............##", "#..............##",
		"##...###........#", "#....###....x...#", "#.............#.#", "##.......##.vv..#",
		"#........##.vv..#", "###..........x.##", "#################"])
	area.look = {"wall": Color("#a05430"), "floor": Color("#cf9460"), "ambient": Color("#ffd7a1"),
		"bg": Color("#341f24"), "ambient_energy": 0.82}
	return area
