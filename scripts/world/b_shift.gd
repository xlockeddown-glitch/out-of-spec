class_name BShift
extends RefCounted
## The B Shift tunnel under Basalt Ridge (slice 420): one room on foot, data only, with no
## hazards. The way in is the hatch at SticksCase.HATCH_AT, entered and left on foot.
## Cells and colours are [PLACEHOLDER].

const ID: String = "b_shift"
const DOWN := Vector2i(9, 4)
const HOIST := Vector2i(1, 3)
## Where each thing is used from. Two are never within reach of the hatch, which wins ties.
const CELLS: Dictionary[String, Vector2i] = {
	"mat": Vector2i(3, 4), "aggie": Vector2i(4, 3), "wendell": Vector2i(6, 3), "juniper": Vector2i(8, 3),
	"book": Vector2i(5, 2), "cards": Vector2i(2, 1), "lockers": Vector2i(7, 1), "locker": Vector2i(9, 1),
	"urn": Vector2i(1, 2),
}


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = "B SHIFT"  # [PLACEHOLDER]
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
	area.exit_text = "Back up the ladder"  # [PLACEHOLDER]
	area.look = {"wall": Color("#dfe3cf"), "floor": Color("#8f9a8c"),
		"ambient": Color("#fff2dc"), "bg": Color("#2f3438")}
	return area


## True for a spot on the room's floor.
static func on_floor(area: WalkArea, at: Vector3) -> bool:
	return area.char_at(area.world_to_cell(at)) == WalkArea.FLOOR and absf(at.y) <= CoopWalkers.AREA_ENTRY_M


## The farm scene asks once as it opens: did this player just climb out of here?
static func take_arrival() -> bool:
	if not ZoneDepth.arrive_pending or ZoneDepth.arrive_from != ID:
		return false
	ZoneDepth.arrive_pending = false
	ZoneDepth.arrive_from = ""
	return true


## Where a player stands after climbing out.
static func door_spot(dug: Dictionary) -> Vector3:
	return Vector3(SticksCase.DOOR_AT.x, Terrain.height(SticksCase.DOOR_AT, dug), SticksCase.DOOR_AT.y)
