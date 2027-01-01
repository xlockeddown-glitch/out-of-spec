class_name BurrowEnd
extends RefCounted
## Burrow End from inside (slice 510): one room on foot, data only, with no hazards. The way in is
## Taddy Marrow's door at BurrowCase.HATCH_AT. From west to east: the porch, a middle walk with three
## soil beds on each side, then a bench, a wall of cards, a stove and two chairs. Cells and colours
## are [PLACEHOLDER].

const ID: String = "burrow_end"
## Where each thing is used from. None is within reach of the way out, which wins ties.
const CELLS: Dictionary[String, Vector2i] = {
	"taddy": Vector2i(12, 2),  # The card and bench win ties.
	"sign": Vector2i(2, 1), "bays": Vector2i(7, 3), "cards": Vector2i(12, 1),
	"bench": Vector2i(12, 4), "chairs": Vector2i(11, 6), "stove": Vector2i(13, 6),
	"back_room": Vector2i(3, 1),  # The round door beside the sign (slice 1200, LabVisits).
}


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = "BURROW END"  # [PLACEHOLDER]
	# Beds, bench, chairs and stove are walls here, so nobody walks through them.
	area.rows = PackedStringArray([
		"###############",
		"#...#######...#",
		"#...#######..##",
		"#...#........##",
		"#............##",
		"#...#........##",
		"#...#######...#",
		"#...###########",
		"###############",
	])
	area.spawn_cell = Vector2i(2, 4)
	area.hatch_cell = Vector2i(1, 4)
	area.exit_scene = SceneSwitcher.FARM_SCENE
	area.exit_text = "Back outside"  # [PLACEHOLDER]
	area.look = {"wall": Color("#8a6a52"), "floor": Color("#7a5a45"),
		"ambient": Color("#c98a70"), "bg": Color("#241a1c"), "ambient_energy": 0.55}
	area.pets_allowed = false  # A hen in here helps nobody.
	return area


## True for a spot on the room's floor.
static func on_floor(area: WalkArea, at: Vector3) -> bool:
	return area.char_at(area.world_to_cell(at)) == WalkArea.FLOOR and absf(at.y) <= CoopWalkers.AREA_ENTRY_M


## The farm scene asks once as it opens: did this player just come out of here?
static func take_arrival() -> bool:
	if not ZoneDepth.arrive_pending or ZoneDepth.arrive_from != ID:
		return false
	ZoneDepth.arrive_pending = false
	ZoneDepth.arrive_from = ""
	return true


## Where a player stands after coming out.
static func door_spot(dug: Dictionary) -> Vector3:
	return Vector3(BurrowCase.DOOR_AT.x, Terrain.height(BurrowCase.DOOR_AT, dug), BurrowCase.DOOR_AT.y)
