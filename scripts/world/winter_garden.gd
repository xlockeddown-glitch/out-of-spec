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
