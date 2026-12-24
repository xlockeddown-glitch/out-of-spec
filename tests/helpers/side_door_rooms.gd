extends RefCounted
## Slice 601: two bare rooms and three doors for the side room tests: B Shift - A - B - the farm.

const ROOM_A: String = "test_side_a"
const ROOM_B: String = "test_side_b"
const SHIFT_A: String = "test_side_shift_a"
const A_B: String = "test_side_a_b"
const B_FARM: String = "test_side_b_farm"
const FARM_SPOT := Vector3(14.0, 0.0, -6.0)

## What the gated doors (SHIFT_A and B_FARM) say.
static var open: bool = true


static func set_open(to: bool) -> void:
	open = to


static func room(id: String) -> WalkArea:
	var area := WalkArea.new()
	area.id = id
	area.title = id.to_upper()
	area.rows = PackedStringArray(["#######", "#.....#", "#.....#", "#.....#", "#######"])
	area.spawn_cell = Vector2i(1, 2)
	area.hatch_cell = Vector2i(1, 2)
	area.no_hatch = true
	return area


static func end(area: String, cell: Vector2i, land: Vector2i, text: String) -> Dictionary:
	return { "area": area, "cell": cell, "land": land, "text": text }


static func add() -> void:
	open = true
	var gate: Callable = func(_farm: Node) -> bool: return open
	WalkArea.register(room(ROOM_A))
	WalkArea.register(room(ROOM_B))
	SideRooms.register({ "id": SHIFT_A, "open": gate, "ends": [
		end(BShift.ID, Vector2i(5, 2), Vector2i(5, 2), "Into side A"),
		end(ROOM_A, Vector2i(1, 2), Vector2i(1, 2), "Back to B Shift")] })
	SideRooms.register({ "id": A_B, "ends": [
		end(ROOM_A, Vector2i(5, 2), Vector2i(4, 2), "Into side B"),
		end(ROOM_B, Vector2i(1, 2), Vector2i(2, 2), "Back to side A")] })
	SideRooms.register({ "id": B_FARM, "open": gate, "ends": [
		{ "area": "", "spot": func(_farm: Node) -> Vector3: return FARM_SPOT, "text": "Into side B" },
		end(ROOM_B, Vector2i(5, 2), Vector2i(5, 2), "Out to the farm")] })


static func remove() -> void:
	for id: String in [SHIFT_A, A_B, B_FARM]:
		SideRooms.unregister(id)
	SideRooms.clear_arrival()
	WalkArea._registry.erase(ROOM_A)
	WalkArea._registry.erase(ROOM_B)
