class_name QuietHouse
extends RefCounted
## The Quiet House's lounge (slice 422): one room on foot, data only, with no hazards. The way
## in is the front door at QuietCase.HATCH_AT, entered and left on foot. Cells and colours are
## [PLACEHOLDER].

const ID: String = "quiet_house"
## Where each thing is used from. None is within reach of the way out, which wins ties.
const CELLS: Dictionary[String, Vector2i] = {
	"board": Vector2i(2, 1), "hush": Vector2i(4, 1), "post": Vector2i(6, 1), "sign": Vector2i(1, 2),
	"philippa": Vector2i(4, 3), "bertram": Vector2i(6, 3), "meter": Vector2i(8, 2), "log": Vector2i(9, 4),
}


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = "THE QUIET HOUSE"  # [PLACEHOLDER]
	area.rows = PackedStringArray([
		"###########",
		"#.........#",
		"#.........#",
		"#.........#",
		"#.........#",
		"###########",
	])
	area.spawn_cell = Vector2i(2, 4)
	area.hatch_cell = Vector2i(1, 4)
	area.exit_scene = SceneSwitcher.FARM_SCENE
	area.exit_text = "Back outside"  # [PLACEHOLDER]
	area.look = {"wall": Color("#f3dccb"), "floor": Color("#c79a86"),
		"ambient": Color("#ffeedd"), "bg": Color("#3a2f3c")}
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
	return Vector3(QuietCase.DOOR_AT.x, Terrain.height(QuietCase.DOOR_AT, dug), QuietCase.DOOR_AT.y)
