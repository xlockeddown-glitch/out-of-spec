class_name DeepLockers
extends RefCounted

const ID: String = "deep_lockers"
const QUEST: String = "eight_months_late"
const LADDER: String = "deep_lockers_ladder"
const HOIST: String = "deep_lockers_hoist"
const UP := Vector2i(2, 7)
const SHAFT := Vector2i(9, 1)
const CELLS: Dictionary[String, Vector2i] = {
	"chart": Vector2i(1, 4), "rows": Vector2i(5, 2), "boiler": Vector2i(12, 5),
	"3": Vector2i(3, 1), "4": Vector2i(12, 7), "5": Vector2i(8, 5),
	"6": Vector2i(8, 9), "7": Vector2i(4, 9), "8": Vector2i(8, 3),
}

static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + QUEST + "/" + key))

static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.nodes = HandMining.nodes_for(ID)
	area.title = line("room")
	area.no_hatch = true
	area.spawn_cell = Vector2i(3, 7)
	area.hatch_cell = UP
	area.rows = PackedStringArray([
		"###############", "###..###...####", "##....#.....###", "#............##",
		"#..x......v...#", "#......#..v...#", "##....##......#", "#.........x...#",
		"#...........###", "###...#....####", "###############"])
	area.look = {"wall": Color("#705971"), "floor": Color("#aa897e"),
		"ambient": Color("#b4c9ed"), "bg": Color("#242233")}
	return area

static func is_open(farm: Node) -> bool:
	return farm.side_state[QUEST].stage in ["told", "gathered", "party", "rung"]

static func exit_only(_farm: Node) -> bool:
	return false

static func doors() -> Array[Dictionary]:
	return [
		{"id": LADDER, "open": is_open, "ends": [
			{"area": BShift.ID, "cell": BShift.DOWN, "land": Vector2i(8, 4), "text": line("down")},
			{"area": ID, "cell": UP, "land": Vector2i(3, 7), "text": line("up")}]},
		{"id": HOIST, "open": exit_only, "ends": [
			{"area": BShift.ID, "cell": BShift.HOIST, "land": Vector2i(2, 3), "text": line("hoist")},
			{"area": ID, "cell": SHAFT, "land": Vector2i(9, 2), "text": line("ride")}]}]
