extends RefCounted
## Slice 541b: the slowest elevator's five floors and the room at the top, before the story uses them.

const Shells: GDScript = preload("res://tests/test_pucker_props.gd")
const FLOORS: Array[String] = ["f1", "f2", "f3", "f4", "f5", "top"]
const LARGE: Array[String] = ["front_desk", "hotel_window", "sunrise_window", "trunk_wall"]
const MOST_BYTES: int = 300000
const MOST_FLOOR: int = 60000
const EDGE_M: float = 0.005
const GROUND_M: float = 0.035
const HEAD_M: float = 2.2
const WALL_M: float = 2.6
## Nothing in a room's near half stands higher than this, but for what hangs on the west wall.
const NEAR_M: float = 1.2
const CELL_M: float = 0.1
const BODY_M: float = 0.3  # Half a person, for the way through.
const FREE_M: float = 1.5
const FAR: float = 100.0
## These are no things but a picture behind glass, in layers, and steam.
const PAINTED: Array[String] = ["steam", "view", "sky", "land", "homes"]
## The most a side of a stand-in block may be off the model's, and the most triangles a piece may have in blocks.
const BLOCK_OFF_M: float = 0.14
const MOST_BLOCKS: int = 2000
## These stay lower than the model: a book lies on the desk, someone lives in the case, homes stand before the hills.
## Each one's least height in blocks, so that it can't be all but gone.
const LOW: Dictionary[String, float] = {"front_desk.body": 0.95, "bell_case.body": 0.15, "sunrise_window.land": 0.5}
const SETTINGS_PATH: String = "user://test_elevator_floor_props.cfg"
const BROKEN: String = "user://test_elevator_floor_props/"
## How high each piece stands, or how tall it is on its wall, in metres.
const TALL: Dictionary[String, float] = {
	"wall_lamp": 0.41, "seed_trays": 2.15, "watering_can": 0.51, "bean_wall": 2.44, "planter": 0.83, "front_desk": 1.45, "hotel_window": 2.65,
	"armchair": 1.04, "towel_shelf": 2.16, "key_cabinet": 1.92, "hotel_sign": 0.66, "trunk_wall": 2.43, "luggage_desk": 0.90, "tips_jar": 0.26,
	"bell_case": 0.77, "padded_door": 2.33, "music_stands": 1.26, "instrument_cases": 1.87, "aerial": 3.30, "radio_bench": 1.64, "headphones": 0.385,
	"sunrise_window": 2.87, "love_seat": 0.80, "kettle": 1.23, "cups": 0.60, "bed": 1.01, "lamp": 1.61,
	"seed_trunk": 0.70, "horn_case": 0.47, "slide_case": 0.47, "fiddle_case": 0.45, "music_stand": 1.31,
}
## Which pieces' fronts someone stands at.
const FRONTS: Array[String] = [
	"seed_trays", "bean_wall", "front_desk", "hotel_window", "towel_shelf", "trunk_wall", "luggage_desk", "padded_door", "music_stands",
	"instrument_cases", "aerial", "radio_bench", "sunrise_window", "kettle", "bed",
]
const STAND: Array = [[Vector3(0, 0.05, 0), Vector3.UP, FAR, FAR], [Vector3(0, 0.9, 0), Vector3.BACK, 0.25, 1.2], [Vector3(0, 0.9, 0), Vector3.FORWARD, 0.3, FAR]]
const TOP: Array = [[Vector3(0, 0.02, 0), Vector3.DOWN, 0.0, 0.03], [Vector3(0, 0.02, 0), Vector3.UP, FAR, FAR]]
## What a marker is for, as rays in its own turn: a step, a direction, how near and far the piece may be.
const AROUND: Dictionary[String, Array] = {
	"Aurelia": STAND, "Leopold": STAND, "Book": TOP, "Case": TOP, "Jar": TOP, "Headphones": [[Vector3.ZERO, Vector3.FORWARD, 0.0, 0.08]],
}

var _tools: RefCounted = Shells.new()


func test_every_piece_is_whole_and_keeps_its_size() -> String:
	var faults: PackedStringArray = []
	for id: String in ElevatorFloorProps.SIZES:
		var prop: ElevatorFloorProps = ElevatorFloorProps.make(id)
		var fault: String = _whole_fault(id, prop)
		prop.free()
		if fault != "":
			faults.append("%s %s" % [id, fault])
	return "; ".join(faults)


func _whole_fault(id: String, prop: ElevatorFloorProps) -> String:
	if not prop.parts.has_all(["body"] + (ElevatorFloorProps.PARTS.get(id, {}) as Dictionary).keys()):
		return "misses a part, it has %s" % str(prop.parts.keys())
	var path: String = "res://assets/voxels_cute/elevator_%s.glb" % id
	if not ResourceLoader.exists(path) or not prop.parts["body"].mesh.surface_get_material(0).resource_name in ElevatorFloorProps.FINISHES:
		return "does not use its model"
	if FileAccess.get_file_as_bytes(path).size() > MOST_BYTES:
		return "is %d bytes" % FileAccess.get_file_as_bytes(path).size()
	for title: String in ElevatorFloorProps.MARKERS.get(id, {}):
		if not prop.has_node(title):
			return "misses the marker " + title
	if prop.pieces.size() != (ElevatorFloorProps.SETS.get(id, []) as Array).size() or prop.pieces.any(func(one: Node) -> bool: return one.get_parent() == null):
		return "misses a piece of its set"
	var triangles: int = _faces(prop, false).size() / 3
	var few: int = 500 if id == "wall_lamp" else 1500
	if triangles > (14000 if id in LARGE else 8000) or triangles < few:
		return "has %d triangles" % triangles
	var half: Vector2 = ElevatorFloorProps.SIZES[id] / 2 + Vector2.ONE * EDGE_M
	var bounds: AABB
	for state: int in 5:
		_set_all(prop, state / 4.0)
		var corners: PackedVector3Array = _faces(prop, false)
		if state == 0:
			bounds = AABB(corners[0], Vector3.ZERO)
		for at: Vector3 in corners:
			if at.y < HEAD_M and (absf(at.x) > half.x or absf(at.z) > half.y) and not id in ElevatorFloorProps.HANGS:
				return "reaches %s, outside its ground" % at
			if state == 0:
				bounds = bounds.expand(at)
	if id in FLOORS:
		return "stands at %.3f m" % bounds.position.y if absf(bounds.position.y) > GROUND_M else "is %.2f m tall" % bounds.end.y if bounds.end.y > WALL_M else ""
	if id in ElevatorFloorProps.HANGS:
		if bounds.position.z < -GROUND_M and id != "headphones" or bounds.position.z > 0.005:
			return "is %.3f m off its wall" % bounds.position.z
		if bounds.size.z > half.y * 2 or bounds.size.y > 0.75:
			return "is %s" % bounds.size
	elif absf(bounds.position.y) > GROUND_M:
		return "stands at %.3f m" % bounds.position.y
	var most_off: float = maxf(0.08, TALL.get(id, 0.0) * 0.06)
	if absf(bounds.size.y - TALL.get(id, 0.0)) > most_off:
		return "is %.2f m tall, not %.2f" % [bounds.size.y, TALL.get(id, 0.0)]
	if bounds.size.x / (half.x * 2) < 0.8 or bounds.size.x > half.x * 2:
		return "is %.2f m wide" % bounds.size.x
	return ""


func _set_all(prop: ElevatorFloorProps, value: float) -> void:
	prop.lights(value)
	prop.dim(value)
	prop.lid(value)
	prop.lit(value)
	prop.sky(value)
	prop.steam(value > 0.5)


## Everything a player sees of a piece, and with `whole` of all that stands on it.
func _faces(prop: Node3D, whole: bool = true, at: Transform3D = Transform3D.IDENTITY) -> PackedVector3Array:
	var faces: PackedVector3Array = []
	for node: Node in prop.get_children():
		if node is MeshInstance3D and (node as MeshInstance3D).visible:
			faces.append_array(at * (node as MeshInstance3D).transform * (node as MeshInstance3D).mesh.get_faces())
		elif node is Node3D and whole:
			faces.append_array(_faces(node, true, at * (node as Node3D).transform))
	return faces


func test_markers_are_where_they_are_used() -> String:
	var faults: PackedStringArray = []
	for id: String in ElevatorFloorProps.MARKERS:
		if id in FLOORS or id == "bell_case":
			continue
		var prop: ElevatorFloorProps = ElevatorFloorProps.make(id)
		var faces: PackedVector3Array = _faces(prop, false)
		for title: String in ElevatorFloorProps.MARKERS[id]:
			var at: Transform3D = (prop.get_node(title) as Node3D).transform
			if title == "Words":
				var board: Vector2 = ElevatorFloorProps.BOARDS[id] / 2
				for corner: Vector2 in [Vector2(0.1, 0.2), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
					var off: float = _tools._gap(faces, at * Vector3(corner.x * board.x, corner.y * board.y, 0.1), -at.basis.z) - 0.1
					if off < 0.0005 or off > 0.03:
						faults.append("%s of %s is %.3f m off its board at %s" % [title, id, off, corner])
			elif not AROUND.has(title):
				faults.append("%s of %s is not checked" % [title, id])
			for ray: Array in AROUND.get(title, []):
				var gap: float = _tools._gap(faces, at * (ray[0] + Vector3(0.0003, 0.0004, 0.0002)), at.basis * ray[1])
				if gap < ray[2] or gap > ray[3]:
					faults.append("%s of %s has the piece %.3f m off along %s" % [title, id, gap, ray[1]])
		prop.free()
	return "; ".join(faults)


## The case keeps clear, level ground for whoever lives in it: 1.10 by 0.50 m and 0.45 m high.
func test_the_case_is_clear_inside() -> String:
	var prop: ElevatorFloorProps = ElevatorFloorProps.make("bell_case")
	var soil: Vector3 = (prop.get_node("Soil") as Node3D).position
	var room := AABB(soil + Vector3(-0.55, 0.012, -0.25), Vector3(1.10, 0.438, 0.50))
	var fault: String = ""
	var faces: PackedVector3Array = _faces(prop, false)
	for i: int in range(0, faces.size(), 3):
		if AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2]).intersects(room):
			fault = "something is in the case at %s" % faces[i]
	for x: float in [-0.5, 0.01, 0.5]:
		for z: float in [-0.22, 0.01, 0.22]:
			var gap: float = _tools._gap(faces, soil + Vector3(x, 0.1, z), Vector3.DOWN) - 0.1
			if absf(gap) > 0.013:
				fault = "the ground is %.3f m off at %.2f, %.2f" % [gap, x, z]
	if (prop.parts["glass"].get_active_material(0) as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
		fault = "the glass should be seen through"
	# Open, a hand gets in from above.
	prop.lid(1.0)
	if fault == "" and _tools._gap(_faces(prop, false), soil + Vector3(0.05, 0.05, 0.02), Vector3.UP) < FAR:
		fault = "the open lid is still over the case"
	prop.free()
	return fault


## The markers are where the walk area has its stations, and the shared pieces fit between a floor's own.
func test_each_floor_fits_its_room() -> String:
	var faults: PackedStringArray = []
	for id: String in FLOORS:
		var area: WalkArea = ElevatorRooms.build(ElevatorRooms.PREFIX + id)
		var half := Vector2(area.width() - 2, area.height() - 2) * (WalkArea.CELL_M / 2.0)
		if not (half * 2).is_equal_approx(ElevatorFloorProps.SIZES[id]):
			faults.append("%s is made for %s, its room is %s" % [id, ElevatorFloorProps.SIZES[id], half * 2])
		var prop: ElevatorFloorProps = ElevatorFloorProps.make(id)
		var at: Dictionary[String, Vector3] = {}
		for station: String in ElevatorRooms.CELLS[area.id]:
			if station in ["desk", "case", "seat", "trunk"]:  # In front of a piece of furniture, not on the wall.
				if ElevatorRooms.CELLS[area.id][station] != ElevatorFurniture.KEEP_FREE[id][station]:
					faults.append("%s has its %s away from the furniture's" % [id, station])
				continue
			at[station.capitalize()] = Vector3(area.cell_to_world(ElevatorRooms.CELLS[area.id][station]).x, 0, -half.y)
		at["Landing"] = (at["Gauge"] + at["Plate"]) / 2
		at["Tube"] = (at["Plate"] + at["Call"]) / 2
		at["Stairs"] = Vector3(-half.x, 0, area.cell_to_world(area.stairs[0]["cell"]).z)
		var faces: PackedVector3Array = _faces(prop)
		for title: String in at:
			var marker := prop.get_node(title) as Node3D
			if Vector2(marker.position.x - at[title].x, marker.position.z - at[title].z).length() > 0.31:
				faults.append("%s of %s is at %s, the room's at %s" % [title, id, marker.position, at[title]])
			# The wall piece's own space, between the wall and a little before it, is free.
			var piece: ElevatorProps = ElevatorProps.make({"Call": "call_button", "Stairs": "stairs_door", "Tube": "tubes"}.get(title, title.to_lower()))
			var space: AABB = marker.transform * _bounds(_faces(piece, false)).grow(-0.012)
			piece.free()
			for i: int in range(0, faces.size(), 3):
				if AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2]).intersects(space):
					faults.append("%s of %s has something in its place at %s" % [title, id, faces[i]])
					break
		for corner: Vector3 in faces:
			if corner.z > 0.1 and corner.y > NEAR_M and corner.x > -half.x + 0.45:
				faults.append("%s has something %.2f m high in its near half at %s" % [id, corner.y, corner])
				break
		if faces.size() / 3 > MOST_FLOOR:
			faults.append("%s has %d triangles" % [id, faces.size() / 3])
		prop.free()
	return "; ".join(faults)


func _bounds(corners: PackedVector3Array) -> AABB:
	var bounds := AABB(corners[0], Vector3.ZERO)
	for corner: Vector3 in corners:
		bounds = bounds.expand(corner)
	return bounds


## There is free floor before every marker and every piece, and a way from the landing to each.
func test_there_is_room_to_walk() -> String:
	var faults: PackedStringArray = []
	for id: String in FLOORS:
		var prop: ElevatorFloorProps = ElevatorFloorProps.make(id)
		var half: Vector2 = ElevatorFloorProps.SIZES[id] / 2
		var full: Dictionary[Vector2i, bool] = _full(_faces(prop))
		var goals: Dictionary[String, Transform3D] = {}
		for title: String in ["Landing", "Stairs", "Port", "Gauge", "Plate", "Call", "Tube"]:
			var way: Basis = (prop.get_node(title) as Node3D).basis
			var on_wall: Vector3 = (prop.get_node(title) as Node3D).position
			goals[title] = Transform3D(way, Vector3(-half.x if title == "Stairs" else on_wall.x, 0, on_wall.z if title == "Stairs" else -half.y))
		for one: ElevatorFloorProps in prop.pieces:
			if one.id in FRONTS:
				goals[one.id] = one.transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, ElevatorFloorProps.SIZES[one.id].y / 2))
		var landing: Vector3 = goals["Landing"] * Vector3(0, 0, 1.2)
		var reached: Dictionary[Vector2i, bool] = _walk(full, half, _cell(landing))
		for title: String in goals:
			var clear: float = _clear(full, half, goals[title])
			if clear < FREE_M:
				faults.append("%s %s has %.1f m free" % [id, title, clear])
			if not reached.has(_cell(goals[title] * Vector3(0, 0, 0.9))):
				faults.append("%s %s cannot be walked to" % [id, title])
		prop.free()
	return "; ".join(faults)


func _cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL_M), floori(at.z / CELL_M))


## The floor's cells with something in them, from a shoe's height to a head's.
func _full(faces: PackedVector3Array) -> Dictionary[Vector2i, bool]:
	var full: Dictionary[Vector2i, bool] = {}
	for i: int in range(0, faces.size(), 3):
		var a: Vector3 = faces[i]
		var b: Vector3 = faces[i + 1] - a
		var c: Vector3 = faces[i + 2] - a
		var steps: int = ceili(maxf(maxf(b.length(), c.length()), (b - c).length()) / (CELL_M / 2)) + 1
		for u: int in steps + 1:
			for v: int in steps + 1 - u:
				var at: Vector3 = a + b * (float(u) / steps) + c * (float(v) / steps)
				if at.y > 0.05 and at.y < 1.9:
					full[_cell(at)] = true
	return full


## How far out from `from` a strip of floor 0.9 m wide stays free: straight before it, or half a step to one side.
func _clear(full: Dictionary[Vector2i, bool], half: Vector2, from: Transform3D) -> float:
	var best: float = 0.0
	for aside: float in [0.0, -0.18, 0.18, -0.35, 0.35]:
		best = maxf(best, _strip(full, half, from * Transform3D(Basis.IDENTITY, Vector3(aside, 0, 0))))
	return best


func _strip(full: Dictionary[Vector2i, bool], half: Vector2, from: Transform3D) -> float:
	for out: int in 16:
		for side: int in 9:
			var at: Vector3 = from * Vector3((side - 4) * 0.11, 0, 0.12 + out * CELL_M)
			if full.has(_cell(at)) or absf(at.x) > half.x + 0.01 or absf(at.z) > half.y + 0.01:
				return out * CELL_M
	return FREE_M + CELL_M


func _walk(full: Dictionary[Vector2i, bool], half: Vector2, start: Vector2i) -> Dictionary[Vector2i, bool]:
	var wide: Dictionary[Vector2i, bool] = {}
	var reach: int = roundi(BODY_M / CELL_M)
	for cell: Vector2i in full:
		for x: int in range(-reach, reach + 1):
			for z: int in range(-reach, reach + 1):
				if x * x + z * z <= reach * reach:
					wide[cell + Vector2i(x, z)] = true
	var seen: Dictionary[Vector2i, bool] = {start: true}
	var waiting: Array[Vector2i] = [start]
	while not waiting.is_empty():
		var at: Vector2i = waiting.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = at + step
			if not seen.has(next) and not wide.has(next) and absf(next.x * CELL_M) < half.x - BODY_M and absf(next.y * CELL_M) < half.y - BODY_M:
				seen[next] = true
				waiting.append(next)
	return seen


func test_nothing_floats() -> String:
	var faults: PackedStringArray = []
	for id: String in ElevatorFloorProps.SIZES:
		var prop: ElevatorFloorProps = ElevatorFloorProps.make(id)
		var held: Array[Dictionary] = []
		var whole: Array[Dictionary] = []
		for part: String in prop.parts:
			if part in PAINTED:
				continue
			whole.append_array(_tools._shells(prop.parts[part]))
		if id in FLOORS:  # The room itself holds these: its floor, and the two walls that stand.
			var half: Vector2 = ElevatorFloorProps.SIZES[id] / 2
			held = whole.filter(func(shell: Dictionary) -> bool:
				return shell.box.position.y < GROUND_M or shell.box.position.x < -half.x + GROUND_M or shell.box.position.z < -half.y + GROUND_M)
			whole = whole.filter(func(shell: Dictionary) -> bool: return not shell in held)
		else:
			held = whole.slice(0, 1) if id in ElevatorFloorProps.HANGS else whole.filter(func(shell: Dictionary) -> bool: return shell.box.position.y < GROUND_M)
			whole = whole.filter(func(shell: Dictionary) -> bool: return not shell in held)
		var fault: String = _loose(whole, held)
		if fault != "":
			faults.append("%s: %s" % [id, fault])
		if id in FLOORS:
			faults.append_array(_unplaced(id, prop))
		prop.free()
	return "; ".join(faults)


## Which pieces of a floor stand neither on its ground nor at another piece's marker, or hang off its two walls.
func _unplaced(id: String, prop: ElevatorFloorProps) -> PackedStringArray:
	var faults: PackedStringArray = []
	var half: Vector2 = ElevatorFloorProps.SIZES[id] / 2
	for one: ElevatorFloorProps in prop.pieces:
		var space: AABB = one.transform * _bounds(_faces(one))
		var gap: float = absf(space.position.y)
		if one.get_parent() != prop:
			gap = one.position.length()  # It is set down at another piece's marker.
		elif one.id in ElevatorFloorProps.HANGS:
			gap = minf(absf(space.position.x + half.x), absf(space.position.z + half.y))
		if gap > GROUND_M:
			faults.append("%s of %s is %.2f m off what holds it" % [one.id, id, gap])
	return faults


## Which of `waiting` hang on none of `held`, on nothing that does, and are not sunk in it either.
func _loose(waiting: Array[Dictionary], held: Array[Dictionary]) -> String:
	var fresh: Array[Dictionary] = held.duplicate()
	while not fresh.is_empty() and not waiting.is_empty():
		var by: Dictionary = fresh.pop_back()
		for i: int in range(waiting.size() - 1, -1, -1):
			if _tools._touch(waiting[i], by) or _sunk(waiting[i], by) or _sunk(by, waiting[i]):
				fresh.append(waiting[i])
				waiting.remove_at(i)
	if waiting.is_empty():
		return ""
	return "%d pieces touch nothing, one at %s size %s" % [waiting.size(), waiting[0].box.get_center(), waiting[0].box.size]


func _sunk(one: Dictionary, two: Dictionary) -> bool:
	if not (two.box as AABB).intersects(one.box):
		return false
	var at: Vector3 = one.faces[0]
	var crossed: int = 0
	for i: int in range(0, two.faces.size(), 3):
		if Geometry3D.ray_intersects_triangle(at, Vector3(0.0131, 1.0, 0.0173).normalized(), two.faces[i], two.faces[i + 1], two.faces[i + 2]) != null:
			crossed += 1
	return crossed % 2 == 1


func test_what_is_told_to_change_changes() -> String:
	var faults: PackedStringArray = []
	# A lamp, the call that turns it, and the part that shines.
	for row: Array in [["seed_trays", "lights", "lamps"], ["padded_door", "lights", "light"], ["bell_case", "dim", "bulb"], ["lamp", "lit", "bulb"]]:
		var prop: ElevatorFloorProps = ElevatorFloorProps.make(row[0])
		var other: ElevatorFloorProps = ElevatorFloorProps.make(row[0])
		var light := prop._glow[0]
		var seen: Array[float] = []
		for value: float in [-1.0, 0.0, 0.5, 1.0, 9.0]:
			prop.call(row[1], value)
			seen.append(light.light_energy if light.visible else 0.0)
		var bright: float = _tint(prop, row[2]).get_luminance()
		prop.call(row[1], 0.0)
		if seen[0] != 0.0 or seen[1] != 0.0 or seen[2] <= 0.0 or seen[3] <= seen[2] or seen[4] != seen[3]:
			faults.append("%s of %s gives %s" % [row[1], row[0], seen])
		if _tint(prop, row[2]).get_luminance() > bright - 0.1:
			faults.append("the %s of %s should look lit" % [row[2], row[0]])
		if prop.parts[row[2]].material_override == other.parts[row[2]].material_override:
			faults.append("one %s's lamp turns another's" % row[0])
		prop.free()
		other.free()
	var case: ElevatorFloorProps = ElevatorFloorProps.make("bell_case")
	case.lid(0.0)
	var shut: AABB = case.parts["lid"].transform * case.parts["lid"].mesh.get_aabb()
	case.lid(5.0)
	var open: AABB = case.parts["lid"].transform * case.parts["lid"].mesh.get_aabb()
	if open.end.y < shut.end.y + 0.3 or open.end.z > 0.05 or case.opened != 1.0:
		faults.append("the lid should lean back when it opens: %s, %s" % [shut, open])
	# Her lamp is set in the lid: bulb and light keep their places in it, however far it opens.
	var bulb: MeshInstance3D = case.parts["bulb"]
	var lamp := case._glow[0]
	var held: Array[Vector3] = []
	for value: float in [0.0, 0.05, 0.5, 1.0]:
		case.lid(value)
		var into: Transform3D = case.parts["lid"].transform.affine_inverse()
		held.append(into * (bulb.transform * bulb.mesh.get_aabb().get_center()))
		held.append(into * lamp.position)
		if not held[-2].is_equal_approx(held[0]) or not held[-1].is_equal_approx(held[1]) or not bulb.visible or not lamp.visible:
			faults.append("her lamp should turn with the lid at %.2f: %s" % [value, held])
	if held[0].distance_to(held[1]) > 0.25:
		faults.append("her lamp's light should be at its bulb: %s, %s" % [held[0], held[1]])
	case.lid(-2.0)
	if not is_zero_approx(case.parts["lid"].rotation.x) or not bulb.transform.is_equal_approx(Transform3D.IDENTITY):
		faults.append("the lid should shut")
	case.free()
	var window: ElevatorFloorProps = ElevatorFloorProps.make("sunrise_window")
	var glow := window._glow[0]
	var land: Array[float] = []
	for value: float in [-1.0, 0.0, 0.5, 1.0, 3.0]:
		window.sky(value)
		land.append(_tint(window, "land").get_luminance())
		if not is_equal_approx(window._air.get_shader_parameter("dawn"), clampf(value, 0, 1)) or glow.visible != (value > 0):
			faults.append("the sky should be %.1f" % clampf(value, 0, 1))
	if land[0] != land[1] or land[2] < land[1] + 0.1 or land[3] < land[2] + 0.1 or land[4] != land[3]:
		faults.append("the canyon should brighten with the sky: %s" % [land])
	# Two of a kind each keep their own colors.
	var second: ElevatorFloorProps = ElevatorFloorProps.make("sunrise_window")
	window.sky(1.0)
	second.sky(0.0)
	var night: Color = _tint(second, "homes")
	if window._air == second._air or window._air.get_shader_parameter("dawn") != 1.0 or second._air.get_shader_parameter("dawn") != 0.0:
		faults.append("one window's sky turns another's")
	for part: String in ["land", "homes"]:
		if _tint(window, part) == _tint(second, part):
			faults.append("one window's %s turns another's" % part)
	if night != Color.WHITE or not is_equal_approx(glow.light_energy, glow.get_meta("full")):
		faults.append("the homes should shine at night and the window at dawn")
	window.free()
	second.free()
	var lit: ElevatorFloorProps = ElevatorFloorProps.make("lamp")
	var out: ElevatorFloorProps = ElevatorFloorProps.make("lamp")
	lit.lit(1.0)
	out.lit(0.0)
	var shades: Array = [lit, out].map(func(one: ElevatorFloorProps) -> Material: return one.parts["shade"].material_override)
	if shades[0] == shades[1] or shades[0].emission.get_luminance() < 0.2 or shades[1].emission.get_luminance() != 0.0 or shades[0].albedo_color == shades[1].albedo_color:
		faults.append("a lit lamp's shade should glow, and no other's")
	lit.free()
	out.free()
	# A whole floor passes it on.
	for row: Array in [["f1", "seed_trays", "lights", 0.3], ["f3", "bell_case", "dim", 0.3], ["f4", "padded_door", "lights", 0.3], ["top", "lamp", "lit", 0.3]]:
		var floor_: ElevatorFloorProps = ElevatorFloorProps.make(row[0])
		floor_.call(row[2], row[3])
		if not is_equal_approx(floor_.piece(row[1]).lighted, row[3]):
			faults.append("%s should pass on %s" % [row[0], row[2]])
		floor_.free()
	var luggage: ElevatorFloorProps = ElevatorFloorProps.make("f3")
	luggage.lid(1.0)
	var top: ElevatorFloorProps = ElevatorFloorProps.make("top")
	top.sky(0.7)
	top.steam(true)
	if luggage.piece("bell_case").opened != 1.0 or not is_equal_approx(top.piece("sunrise_window").dawn, 0.7) or not top.piece("kettle").steaming or top.piece("no_such_piece") != null:
		faults.append("a floor should pass on lid, sky and steam")
	luggage.lid(0.0)
	top.sky(0.0)
	top.steam(false)
	if luggage.piece("bell_case").opened != 0.0 or top.piece("sunrise_window").dawn != 0.0 or top.piece("kettle").steaming or top.piece("kettle").parts["steam"].visible:
		faults.append("a floor should pass on lid, sky and steam when they go off")
	# What is set down has one place, also when no piece or two pieces offer it.
	luggage._set_down(["luggage_desk", Vector3.ZERO, 0.0])
	for title: String in ["Jar", "NoSuchPlace"]:
		luggage._set_down(["tips_jar", Vector3.ZERO, 0.0, title])
		var parent: Node = luggage.pieces[-1].get_parent()
		if parent != (luggage.piece("luggage_desk").get_node("Jar") if title == "Jar" else luggage):
			faults.append("a jar for %s stands on %s" % [title, parent])
	luggage.free()
	top.free()
	return "; ".join(faults)


func _tint(prop: ElevatorFloorProps, part: String) -> Color:
	return (prop.parts[part].material_override as StandardMaterial3D).albedo_color


func test_only_the_steam_moves_and_it_can_stand() -> String:
	var settings: String = GameSettings.path
	GameSettings.path = SETTINGS_PATH
	GameSettings.reset()
	var fault: String = _running_fault()
	DirAccess.remove_absolute(SETTINGS_PATH)
	GameSettings.path = settings
	return fault


func _running_fault() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	for id: String in ElevatorFloorProps.SIZES:
		var prop: ElevatorFloorProps = ElevatorFloorProps.make(id)
		root.add_child(prop)
		var still: bool = not prop.is_processing() and not prop.pieces.any(func(one: Node) -> bool: return one.is_processing())
		_set_all(prop, 1.0)
		var works: bool = prop.is_processing() == (id == "kettle") and prop.pieces.all(func(one: ElevatorFloorProps) -> bool: return one.is_processing() == (one.id == "kettle"))
		_set_all(prop, 0.0)
		var stopped: bool = not prop.is_processing() and not prop.pieces.any(func(one: Node) -> bool: return one.is_processing())
		prop.free()
		if not (still and works and stopped):
			return "%s in the tree: still %s, works when it should %s, stops %s" % [id, still, works, stopped]
	var kettle: ElevatorFloorProps = ElevatorFloorProps.make("kettle")
	var steam: MeshInstance3D = kettle.parts["steam"]
	var hidden: bool = not steam.visible
	kettle.steam(true)
	var up: AABB = steam.transform * steam.mesh.get_aabb()
	var spout: bool = steam.visible and up.position.y > 1.05 and up.size.y > 0.2 and absf(up.get_center().x - 0.24) < 0.2
	kettle.advance(0.5)
	var moved: bool = steam.scale != Vector3.ONE
	var was: Transform3D = steam.transform
	GameSettings.set_reduced_effects(true)
	kettle.advance(0.5)
	var held: bool = steam.transform == was
	kettle.free()
	var early: ElevatorFloorProps = ElevatorFloorProps.make("top")
	early.steam(true)
	root.add_child(early)
	var goes_on: bool = early.piece("kettle").is_processing()
	early.free()
	if not goes_on:
		return "a kettle that boils before it enters the tree should go on"
	return "" if hidden and spout and moved and held else "the steam: hidden at first %s, at the spout %s (%s), moves %s, stands with reduced effects %s" % [hidden, spout, up, moved, held]


func test_unknown_or_unreadable_is_safe() -> String:
	var was: String = ElevatorFloorProps.folder
	var fault: String = ""
	for id: String in ["", "no_such_floor"]:
		var odd: ElevatorFloorProps = ElevatorFloorProps.make(id)
		_set_all(odd, 1.0)
		odd.advance(0.1)
		if odd.parts.size() != 1 or odd.parts["body"].mesh.get_surface_count() == 0:
			fault = "an unknown piece should be one plain block"
		odd.free()
	ElevatorFloorProps.folder = "res://assets/no_such_folder/"
	for id: String in ElevatorFloorProps.SIZES:
		var prop: ElevatorFloorProps = ElevatorFloorProps.make(id)
		_set_all(prop, 0.4)
		if fault == "" and prop.parts["body"].mesh.surface_get_material(0) != StoryClay.matte():
			fault = id + " without its model should be made of blocks"
		prop.free()
	ElevatorFloorProps.folder = BROKEN
	for kind: String in ["is garbage", "is no scene", "is empty", "misses its shade", "has a part of nothing", "has two bodies"]:
		var kept: Resource = _spoil(kind)
		Engine.print_error_messages = false  # The engine's own words about the garbage.
		var found: bool = ResourceLoader.exists(BROKEN + "elevator_lamp.glb")
		var lamp: ElevatorFloorProps = ElevatorFloorProps.make("lamp")
		Engine.print_error_messages = true
		if fault == "" and not found:
			fault = "the test's model that %s was not tried" % kind
		if fault == "" and (lamp.parts.size() != 3 or lamp.parts["body"].mesh.surface_get_material(0) != StoryClay.matte() or lamp.find_children("*", "MeshInstance3D", true, false).size() != 3):
			fault = "a lamp whose model %s should be made of blocks" % kind
		lamp.free()
		if kept != null:
			kept.resource_path = ""
	for file: String in DirAccess.get_files_at(BROKEN):
		DirAccess.remove_absolute(BROKEN + file)
	DirAccess.remove_absolute(BROKEN)
	ElevatorFloorProps.folder = was
	if fault == "" and ElevatorFloorProps._shared.size() > ElevatorFloorProps.FINISHES.size():
		fault = "the shared materials should not grow"
	return fault


## Without its model a piece is a few soft blocks: each part where the model has it and as big, and what the story
## and the walker need of it still there.
func test_the_blocks_do_a_missing_models_work() -> String:
	var was: String = ElevatorFloorProps.folder
	var faults: PackedStringArray = []
	for id: String in ElevatorFloorProps.SIZES:
		ElevatorFloorProps.folder = was
		var model: ElevatorFloorProps = ElevatorFloorProps.make(id)
		ElevatorFloorProps.folder = "res://assets/no_such_folder/"
		var blocks: ElevatorFloorProps = ElevatorFloorProps.make(id)
		var fault: String = _blocks_fault(id, model, blocks)
		model.free()
		blocks.free()
		if fault != "":
			faults.append("%s %s" % [id, fault])
	# The folder is still empty, so these look at the blocks.
	for check: Callable in [
		test_markers_are_where_they_are_used, test_the_case_is_clear_inside, test_there_is_room_to_walk,
		test_what_is_told_to_change_changes, test_only_the_steam_moves_and_it_can_stand,
	]:
		var found: String = check.call()
		if found != "":
			faults.append("%s: %s" % [check.get_method(), found])
	ElevatorFloorProps.folder = was
	return "; ".join(faults)


func _blocks_fault(id: String, model: ElevatorFloorProps, blocks: ElevatorFloorProps) -> String:
	if _faces(blocks, false).size() / 3 > MOST_BLOCKS:
		return "has %d triangles in its blocks" % (_faces(blocks, false).size() / 3)
	if model.parts.size() != blocks.parts.size():
		return "has the parts %s in blocks" % str(blocks.parts.keys())
	for part: String in model.parts:
		if not blocks.parts.has(part) or model.parts[part].position != blocks.parts[part].position:
			return "has its %s on another joint in blocks" % part
		if blocks.parts[part].mesh.surface_get_material(0) != StoryClay.matte():
			return "has a %s that is no block" % part
		var want: AABB = model.parts[part].transform * model.parts[part].mesh.get_aabb()
		var got: AABB = blocks.parts[part].transform * blocks.parts[part].mesh.get_aabb()
		if id in FLOORS:
			var half: Vector2 = ElevatorFloorProps.SIZES[id] / 2
			if absf(got.position.y) > GROUND_M or got.end.y > GROUND_M or got.end.x > half.x or got.end.z > half.y or got.position.x < -half.x or got.position.z < -half.y:
				return "should be a low mat within its walls, it is %s" % got
			continue
		var off: Vector3 = (got.position - want.position).abs().max((got.end - want.end).abs())
		var low: String = "%s.%s" % [id, part]
		if low in LOW:
			off.y = absf(got.position.y - want.position.y) if got.size.y >= LOW[low] and got.end.y < want.end.y else FAR
		if maxf(off.x, maxf(off.y, off.z)) > BLOCK_OFF_M:
			return "has a %s of %s in blocks, not %s" % [part, got, want]
	return ""


## Puts a spoiled lamp where the pieces look for it. Hold on to what it returns: that keeps it there.
func _spoil(kind: String) -> Resource:
	if kind == "is garbage":
		DirAccess.make_dir_recursive_absolute(BROKEN)
		for file: String in ["elevator_lamp.glb", "broken.scn"]:
			FileAccess.open(BROKEN + file, FileAccess.WRITE).store_string("not a model")
		FileAccess.open(BROKEN + "elevator_lamp.glb.import", FileAccess.WRITE).store_string("[remap]\n\nimporter=\"scene\"\ntype=\"PackedScene\"\npath=\"%sbroken.scn\"\n" % BROKEN)
		return null
	var spoiled: Resource = Gradient.new() if kind == "is no scene" else PackedScene.new()
	if spoiled is PackedScene and kind != "is empty":
		var model := Node3D.new()
		var titles: Array = {"misses its shade": ["body", "bulb"], "has a part of nothing": ["body", "bulb", "shade"], "has two bodies": ["body", "body"]}.get(kind, ["body"])
		for i: int in titles.size():
			var holder := Node3D.new()  # Under one each, two parts may share a name.
			model.add_child(holder)
			holder.owner = model
			var part := MeshInstance3D.new()
			part.name = titles[i]
			part.mesh = null if kind == "has a part of nothing" and i == titles.size() - 1 else BoxMesh.new()
			holder.add_child(part)
			part.owner = model
		(spoiled as PackedScene).pack(model)
		model.free()
	spoiled.take_over_path(BROKEN + "elevator_lamp.glb")
	return spoiled
