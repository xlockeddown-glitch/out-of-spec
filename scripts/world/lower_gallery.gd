class_name LowerGallery
extends RefCounted

const ID: String = "lower_gallery"
const STONE := Color("#b98974")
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
	area.nodes = HandMining.nodes_for(ID)
	area.title = GalleryQuests.line("hall")
	area.no_hatch = true
	area.exit_scene = SceneSwitcher.FARM_SCENE
	area.spawn_cell = Vector2i(2, 3)
	area.hatch_cell = area.spawn_cell
	area.look = {"wall": Color("#42405a"), "floor": STONE, "ambient": Color("#ffe1ce"),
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

static func route(nook: int) -> Array[Vector2i]:
	var area: WalkArea = WalkArea.get_area(ID)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, area.width(), area.height())
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for y: int in area.height():
		for x: int in area.width():
			grid.set_point_solid(Vector2i(x, y), area.char_at(Vector2i(x, y)) != WalkArea.FLOOR)
	var path: Array[Vector2i] = grid.get_id_path(CELLS["1"], CELLS[str(nook)])
	# Disappear beside rock near the six-second mark.
	for i: int in [9, 8, 10, 7, 11]:
		for side: Vector2i in [Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT]:
			if i < path.size() and area.char_at(path[i] + side) == WalkArea.WALL:
				return path.slice(0, i + 1)
	return path
