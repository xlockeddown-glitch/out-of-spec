class_name UmbraLedge
extends Node3D
## Loveday's Ledge. Grid, fittings and deck positions are [PLACEHOLDER].

const ID := "umbra_ledge"
const ROOM := "phobos:umbra_ledge"
const DOOR := "umbra_rope"
const LAND := Vector2i(5, 6)
const ROPE := Vector2i(5, 7)
const START := Vector3(0, 0, 4)
const LIMIT := Vector2(9, 7)
const POST := Vector3(-25, 0, -6)


static func line(key: String) -> String:
	return str(DataManager.get_value(UmbraCase.TABLE, "ledge/" + key, ""))


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = line("title")
	area.no_hatch = true
	area.pets_allowed = false
	area.spawn_cell = LAND
	area.hatch_cell = ROPE
	area.rows = PackedStringArray(["###########", "##.......##", "#.........#", "#.........#",
		"#.........#", "#.........#", "#.........#", "##.......##", "###########"])
	return area


static func door() -> Dictionary:
	return {"id": DOOR, "ends": [
		{"area": Shuttle.PHOBOS, "spot": POST, "land": POST + Vector3(1, 0, 1), "text": line("there")},
		{"area": ID, "cell": ROPE, "land": LAND, "text": line("back")}]}
