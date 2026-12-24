class_name WinterGarden
extends RefCounted

const ID: String = "winter_garden"
const CLOCK := Vector2i(7, 1)
const GLASS := Vector2i(9, 1)
const CELLS: Dictionary[String, Vector2i] = {
	"crank": Vector2i(5, 1), "noon": Vector2i(8, 3), "beds": Vector2i(3, 5),
	"radio": Vector2i(11, 7), "photo": Vector2i(2, 2),
}

static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = WatchesQuest.line("garden")
	area.rows = PackedStringArray([
		"#############", "####...######", "##.......x..#", "#..##......##",
		"#..##.......#", "##.........##", "#.....##...v#", "#.x...##....#",
		"##.........##", "###.....##..#", "#############",
	])
	area.spawn_cell = Vector2i(2, 4)
	area.hatch_cell = area.spawn_cell
	area.no_hatch = true
	area.exit_scene = SceneSwitcher.FARM_SCENE
	area.look = {"wall": Color("#69818a"), "floor": Color("#bc9879"),
		"ambient": Color("#d6e8ff"), "bg": Color("#233343"), "ambient_energy": 0.85}
	return area

const DOOR: String = "winter_garden_door"
const STEP: String = "winter_garden_step"
const HOUSE := Vector2i(1, 4)
const FRONT := Vector2i(11, 2)
const BEDS: Array[Rect2i] = [Rect2i(3, 3, 2, 2), Rect2i(6, 6, 2, 2)]

static func is_open(farm: Node) -> bool:
	return farm.side_state[WatchesQuest.ID].stage in ["timed", "clear", "proved", "spoken", "chosen"]

static func green(row: Dictionary, day: int) -> bool:
	return row.stage == "chosen" and day >= row.wait_until + 3

static func doors() -> Array[Dictionary]:
	return [
		{"id": DOOR, "open": is_open, "ends": [
			{"area": QuietHouse.ID, "cell": GLASS, "land": GLASS, "text": WatchesQuest.line("enter")},
			{"area": ID, "cell": HOUSE, "land": HOUSE + Vector2i.RIGHT, "text": WatchesQuest.line("back")}]},
		{"id": STEP, "open": func(_farm: Node) -> bool: return false, "ends": [
			{"area": "", "spot": func(farm: Node) -> Vector3: return QuietHouse.door_spot(farm.dug), "text": WatchesQuest.line("front")},
			{"area": ID, "cell": FRONT, "land": FRONT + Vector2i.LEFT, "text": WatchesQuest.line("step")}]},
	]
