extends RefCounted
## Slice 491: the things at Pucker Lake, before slices 482 to 484 put them in the game. Both looks.

const HEAD_M: float = 2.2
## Ropes, corners and the plain look's rounding may dip or hang this far.
const GROUND_M: float = 0.03
const EDGE_M: float = 0.005
const LARGE: Array[String] = ["chair", "hut", "headwall"]
const MOST_BYTES: int = 300000
const SETTINGS_PATH: String = "user://test_pucker_props.cfg"


func test_every_prop_is_whole_and_stands_in_its_ground() -> String:
	return _in_both_looks(_check_whole)


func _check_whole() -> String:
	for id: String in PuckerProps.SIZES:
		var prop: PuckerProps = PuckerProps.make(id)
		var fault: String = _whole_fault(id, prop)
		prop.free()
		if fault != "":
			return "%s %s" % [id, fault]
	return ""


func _whole_fault(id: String, prop: PuckerProps) -> String:
	if not prop.parts.has_all(["body"] + (PuckerProps.PARTS.get(id, {}) as Dictionary).keys()):
		return "misses a part, it has %s" % str(prop.parts.keys())
	var cute: bool = CuteLook.enabled()
	var path: String = "res://assets/voxels_cute/pucker_%s.glb" % id
	if cute:
		if not ResourceLoader.exists(path) or not prop.parts["body"].mesh.surface_get_material(0).resource_name in PuckerProps.FINISHES:
			return "does not use its model"
		var file: PackedByteArray = FileAccess.get_file_as_bytes(path)
		if file.size() > MOST_BYTES:
			return "is %d bytes" % file.size()
	elif prop.parts["body"].mesh.surface_get_material(0) == null:
		return "has no material"
	for title: String in PuckerProps.MARKERS[id]:
		if not prop.has_node(title):
			return "misses the marker " + title
	var half: Vector2 = PuckerProps.SIZES[id] / 2 + Vector2.ONE * EDGE_M
	var bounds := AABB()
	var triangles: int = 0
	for state: float in [0.0, 1.0]:  # a door sweeps, a reel and a wheel turn
		prop.open = state
		for part: String in prop.parts:
			var node: MeshInstance3D = prop.parts[part]
			var joint: Vector3 = (PuckerProps.PARTS.get(id, {}) as Dictionary).get(part, Vector3.ZERO)
			if not node.position.is_equal_approx(joint):
				return "turns %s at %s, not %s" % [part, node.position, joint]
			for surface: int in node.mesh.get_surface_count():
				var arrays: Array = node.mesh.surface_get_arrays(surface)
				if state == 0.0:
					triangles += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				for corner: Vector3 in arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array:
					var at: Vector3 = node.transform * corner
					if at.y < HEAD_M and (absf(at.x) > half.x or absf(at.z) > half.y):
						return "reaches %s in %s, outside its ground" % [at, part]
					bounds = AABB(at, Vector3.ZERO) if bounds.size == Vector3.ZERO and bounds.position == Vector3.ZERO else bounds.expand(at)
	if id != "bathing_cap" and absf(bounds.position.y) > GROUND_M:
		return "stands at %.3f m" % bounds.position.y
	if minf(bounds.size.x / (half.x * 2), bounds.size.z / (half.y * 2)) < 0.6:
		return "is much smaller than its ground, %s" % bounds.size
	if triangles > (14000 if id in LARGE else 8000) or triangles < 200:
		return "has %d triangles" % triangles
	return ""


## The names of the parts a player sees, in every state.
func test_states_show_the_right_parts() -> String:
	return _in_both_looks(_check_states)


func _check_states() -> String:
	var wall: PuckerProps = PuckerProps.make("headwall")
	var hut: PuckerProps = PuckerProps.make("hut")
	var umbrella: PuckerProps = PuckerProps.make("umbrella")
	var fault: String = ""
	if _seen(wall) != ["body", "door"] or _seen(hut) != ["body"] or _seen(umbrella) != ["body", "open_0", "towel_0"]:
		fault = "at first they show %s, %s and %s" % [_seen(wall), _seen(hut), _seen(umbrella)]
	wall.mossy = true
	hut.lit = 0.5
	umbrella.colors = 2
	umbrella.furled = true
	if fault == "" and (_seen(wall) != ["body", "door", "moss"] or _seen(hut) != ["body", "flame"] or _seen(umbrella) != ["body", "furled_2", "towel_2"]):
		fault = "then they show %s, %s and %s" % [_seen(wall), _seen(hut), _seen(umbrella)]
	var other: PuckerProps = PuckerProps.make("hut")
	if fault == "" and (not (hut.get_node("Lamp") as Light3D).visible or (other.get_node("Lamp") as Light3D).visible):
		fault = "one hut's lantern should not light another's"
	hut.lit = 0.0
	if fault == "" and (hut.get_node("Lamp") as Light3D).visible:
		fault = "the lantern should go out"
	for prop: PuckerProps in [wall, hut, other, umbrella]:
		prop.free()
	return fault


func _seen(prop: PuckerProps) -> Array:
	var seen: Array = prop.parts.keys().filter(func(part: String) -> bool: return prop.parts[part].visible)
	seen.sort()
	return seen


func test_what_turns_turns_and_stops() -> String:
	return _in_both_looks(_check_turning)


func _check_turning() -> String:
	GameSettings.path = SETTINGS_PATH
	GameSettings.reset()
	var fault: String = ""
	for id: String in PuckerProps.SPINS:
		var prop: PuckerProps = PuckerProps.make(id)
		var part: Node3D = prop.parts[PuckerProps.SPINS[id][0]]
		if fault == "" and _moves(prop, part):
			fault = id + " moves before it is started"
		prop.running = true
		if fault == "" and not (_moves(prop, part) and _moves(prop, part)):
			fault = id + " does not turn"
		if fault == "" and absf((part.basis * (PuckerProps.SPINS[id][1] as Vector3)).dot(PuckerProps.SPINS[id][1]) - 1.0) > 0.001:
			fault = id + " wobbles off its axle"
		GameSettings.set_reduced_effects(true)
		if fault == "" and _moves(prop, part):
			fault = id + " turns with reduced effects"
		GameSettings.set_reduced_effects(false)
		_moves(prop, part)
		prop.running = false
		for i: int in 60:
			prop.advance(0.05)
		if fault == "" and (_moves(prop, part) or prop.is_processing()):
			fault = id + " does not stop"
		prop.free()
	var wall: PuckerProps = PuckerProps.make("headwall")
	var door: MeshInstance3D = wall.parts["door"]
	var edge := Vector3(-0.75, 0.7, 0)  # the free edge, from the hinge
	var shut: Vector3 = door.transform * edge
	wall.open = 1.0
	var out: Vector3 = door.transform * edge
	wall.open = 0.0
	if fault == "" and (out.z > shut.z - 0.5 or absf(out.y - shut.y) > 0.001 or not (door.transform * edge).is_equal_approx(shut)):
		fault = "the door should swing out from %s and back, not to %s" % [shut, out]
	wall.free()
	GameSettings.reset()
	DirAccess.remove_absolute(SETTINGS_PATH)
	return fault


func _moves(prop: PuckerProps, part: Node3D) -> bool:
	var was: Basis = part.basis
	for i: int in 7:
		prop.advance(0.05)
	return not part.basis.is_equal_approx(was)


## Odile sits: her feet reach the footrest, the seat and the armrests are where she is made for.
func test_the_chair_fits_odile() -> String:
	return _in_both_looks(_check_chair)


func _check_chair() -> String:
	var chair: PuckerProps = PuckerProps.make("chair")
	var seat: Vector3 = (chair.get_node("Seat") as Node3D).position
	var fault: String = ""
	var rest: float = FigurePoses.ARMREST.y - FigurePoses.PALM_M
	for spot: Array in [
		["the footrest", Vector3(0.1, 0, -0.30), 0.0], ["the seat", Vector3(0.1, 0, 0.0), FigurePoses.SEAT_M],
		["the armrest", Vector3(FigurePoses.ARMREST.x, 0, FigurePoses.ARMREST.z), rest],
		["the other armrest", Vector3(-FigurePoses.ARMREST.x, 0, FigurePoses.ARMREST.z), rest],
	]:
		var top: float = _top_at(chair.parts["body"].mesh, seat + spot[1], seat.y + spot[2]) - seat.y
		if fault == "" and absf(top - spot[2]) > 0.03:
			fault = "%s is at %.3f, not %.3f, from her feet" % [spot[0], top, spot[2]]
	chair.free()
	return fault


## The height nearest to `near` where a line straight down through `at` meets the mesh.
func _top_at(mesh: Mesh, at: Vector3, near: float) -> float:
	var faces: PackedVector3Array = mesh.get_faces()
	var best: float = -100.0
	for i: int in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(at.x, 5, at.z), Vector3.DOWN, faces[i], faces[i + 1], faces[i + 2])
		if hit != null and absf(hit.y - near) < absf(best - near):
			best = hit.y
	return best


## Writing hangs just in front of its board, not in it or behind it.
func test_writing_sits_on_its_boards() -> String:
	return _in_both_looks(_check_boards)


func _check_boards() -> String:
	for id: String in PuckerProps.MARKERS:
		for title: String in PuckerProps.MARKERS[id]:
			if not PuckerProps.BOARDS.has(title):
				continue
			var prop: PuckerProps = PuckerProps.make(id)
			var marker: Transform3D = (prop.get_node(title) as Node3D).transform
			var faces: PackedVector3Array = prop.parts["body"].mesh.get_faces()
			var back: Vector3 = -marker.basis.z  # a Label3D is read from its +Z
			var size: Vector2 = PuckerProps.BOARDS[title] / 2
			prop.free()
			for corner: Vector2 in [Vector2(0.1, 0.2), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var from: Vector3 = marker.origin + marker.basis * Vector3(corner.x * size.x, corner.y * size.y, 0) - back * 0.2
				var gap: float = 100.0
				for i: int in range(0, faces.size(), 3):
					var hit: Variant = Geometry3D.ray_intersects_triangle(from, back, faces[i], faces[i + 1], faces[i + 2])
					if hit != null:
						gap = minf(gap, from.distance_to(hit) - 0.2)
				if gap < 0.0 or gap > 0.03:
					return "%s of %s is %.3f m off its board at %s" % [title, id, gap, corner]
	return ""


func test_unknown_or_unreadable_is_safe() -> String:
	return _in_both_looks(_check_safe)


func _check_safe() -> String:
	var was: String = PuckerProps.folder
	var fault: String = ""
	for id: String in ["", "no_such_prop"]:
		var odd: PuckerProps = PuckerProps.make(id)
		odd.running = true
		odd.open = 1.0
		odd.lit = 1.0
		odd.furled = true
		odd.advance(0.1)
		if odd.parts.size() != 1 or odd.parts["body"].mesh.get_surface_count() == 0:
			fault = "an unknown prop should be a plain box"
		odd.free()
	PuckerProps.folder = "res://assets/no_such_folder/"
	for id: String in PuckerProps.SIZES:
		var prop: PuckerProps = PuckerProps.make(id)
		if fault == "" and prop.parts["body"].mesh.surface_get_material(0) != StoryClay.matte():
			fault = id + " without its model should be the plain one"
		prop.free()
	PuckerProps.folder = was
	if fault == "" and PuckerProps._shared.size() > PuckerProps.FINISHES.size():
		fault = "the shared materials should not grow"
	return fault


func _in_both_looks(check: Callable) -> String:
	var was: int = CuteLook._forced
	var fault: String = ""
	for look: int in [1, 0]:
		CuteLook._forced = look
		fault = check.call()
		if fault != "":
			fault = "%s look: %s" % ["cute" if look == 1 else "plain", fault]
			break
	CuteLook._forced = was
	return fault
