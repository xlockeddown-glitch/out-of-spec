class_name LowerGallery
extends RefCounted

const ID: String = "lower_gallery"
const RADIO := Vector2i(6, 5)
const CELLS: Dictionary[String, Vector2i] = {
	"lamp": Vector2i(4, 5), "map": Vector2i(8, 11), "tubes": Vector2i(7, 3), "snacks": Vector2i(12, 2),
	"A": Vector2i(4, 11), "B": Vector2i(11, 11), "C": Vector2i(17, 6),
	"1": Vector2i(8, 8), "2": Vector2i(4, 1), "3": Vector2i(9, 1), "4": Vector2i(15, 1),
	"5": Vector2i(17, 3), "6": Vector2i(1, 5), "7": Vector2i(1, 7), "8": Vector2i(12, 5), "9": Vector2i(16, 8),
}

static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = GalleryQuests.line("hall")
	area.no_hatch = true
	area.exit_scene = SceneSwitcher.FARM_SCENE
	area.spawn_cell = Vector2i(2, 3)
	area.hatch_cell = area.spawn_cell
	area.look = {"wall": Color("#42405a"), "floor": Color("#b98974"), "ambient": Color("#ffe1ce"),
		"bg": Color("#241f38"), "ambient_energy": 0.83}
	area.rows = PackedStringArray([
		"###################",
		"####.####.#####.###",
		"##.....#.....#...##",
		"#..........##.....#",
		"##..##......#..#..#",
		"#....#...x........#",
		"##.......vv....#..#",
		"#.....#.#v....###.#",
		"##................#",
		"#....x....##.....##",
		"##...............##",
		"##................#",
		"###################"])
	return area

const SLOPE: String = "lower_gallery_slope"
const SLIDE: String = "lower_gallery_slide"
const PILLAR := Vector2i(5, 4)
const UP := Vector2i(1, 3)
const OUT := Vector2i(17, 11)

static func is_open(farm: Node) -> bool:
	return farm.side_state[GalleryQuests.ID].stage != ""

static func outside(farm: Node) -> Vector3:
	return SingingCave.door_spot(farm.dug, EchoCase.mouth(farm.second_state))

static func doors() -> Array[Dictionary]:
	return [
		{"id": SLOPE, "open": is_open, "ends": [
			{"area": SingingCave.ID, "cell": PILLAR, "land": PILLAR, "text": GalleryQuests.line("down")},
			{"area": ID, "cell": UP, "land": UP + Vector2i.RIGHT, "text": GalleryQuests.line("up")}]},
		{"id": SLIDE, "open": func(_farm: Node) -> bool: return false, "ends": [
			{"area": "", "spot": outside, "text": GalleryQuests.line("slide")},
			{"area": ID, "cell": OUT, "land": OUT + Vector2i.LEFT, "text": GalleryQuests.line("out")}]},
	]
