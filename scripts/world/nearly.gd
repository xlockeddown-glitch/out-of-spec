class_name Nearly
extends RefCounted
## Slice 1265: Nearly, a small village in a hollow behind the wall of the Valles cleft. Four people there invent
## things that almost work. The way in is a round plank door at the end of a side passage off the low band.

const ID: String = "nearly"
const GATE: String = "nearly_gate"
## The Valles end.
const ARCH := Vector2i(2, 10)
const ARCH_LAND := Vector2i(3, 10)
const INSIDE := Vector2i(1, 5)
const INSIDE_LAND := Vector2i(2, 5)
const PEOPLE: Array[String] = ["mabs", "tobin", "bettina", "osric"]
## Everything that can be used here. The quests check how near somebody is to these cells.
const CELLS: Dictionary[String, Vector2i] = {
	"mabs": Vector2i(5, 4), "tobin": Vector2i(3, 7), "bettina": Vector2i(10, 4), "osric": Vector2i(12, 4),
	"mirror": Vector2i(9, 7), "trolley": Vector2i(5, 8), "fan": Vector2i(8, 3),
	"track": Vector2i(8, 8), "barrow": Vector2i(12, 7), "hut": Vector2i(3, 3),
}

const SEE: Dictionary[String, String] = {
	"mabs": "Talk to Mabs", "tobin": "Talk to Tobin", "bettina": "Talk to Bettina", "osric": "Talk to Osric",
	"mirror": "Look at the mirror", "trolley": "Look at the tea trolley", "fan": "Look at the fan and the cups",
	"track": "Look at the ground", "barrow": "Look at the barrow", "hut": "Look at the little door",
}


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = "NEARLY"
	area.no_hatch = true
	area.spawn_cell = INSIDE_LAND
	area.hatch_cell = INSIDE
	area.rows = PackedStringArray([
		"################",
		"################",
		"################",
		"###...........##",
		"##............##",
		"#.............##",
		"##....##......##",
		"##....##......##",
		"##............##",
		"####........####",
		"################",
	])
	area.look = {"wall": Color("#b0664a"), "floor": Color("#d9b48c"), "ambient": Color("#ffe2c4"), "bg": Color("#3a2433"), "ambient_energy": 0.66}
	return area


static func doors() -> Array[Dictionary]:
	return [{"id": GATE, "ends": [
		{"area": VallesCrawl.ID, "cell": ARCH, "land": ARCH_LAND, "text": "To the village of Nearly"},
		{"area": ID, "cell": INSIDE, "land": INSIDE_LAND, "text": "Back to the canyon cleft"},
	]}]
