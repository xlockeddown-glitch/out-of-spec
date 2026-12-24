extends RefCounted
## Slice 491: the things at Pucker Lake, before slices 482 to 484 put them in the game.
## Every check runs on the shipped models, and again on the recovery bodies that stand in when a model
## cannot be read.

const HEAD_M: float = 2.2
## Ropes, corners and a recovery body's rounding may dip or hang this far.
const GROUND_M: float = 0.03
const EDGE_M: float = 0.005
const LARGE: Array[String] = ["chair", "hut", "headwall"]
const MOST_BYTES: int = 300000
const SETTINGS_PATH: String = "user://test_pucker_props.cfg"
const BROKEN: String = "user://test_pucker_props/"
const NO_FOLDER: String = "res://assets/no_such_folder/"
## All the pieces of one recovery body together.
const MOST_RECOVERY_TRIANGLES: int = 4500
## Pieces that hold each other up come this near.
const TOUCH_M: float = 0.002
## Lines are cut at a hundred times the size: the engine passes over triangles smaller than 10 mm2.
const BIG: float = 100.0
## What a marker is for, as rays from it: a step from the marker, a direction, and how near and far the
## prop's own surface may be. FAR means nothing is in the way.
const FAR: float = 100.0
const AROUND: Dictionary[String, Array] = {
	"Foot": [[Vector3(0, 0.02, 0), Vector3.UP, 1.9, FAR], [Vector3(0, 0.41, 0), Vector3.BACK, 0.0, 0.5]],
	"Lantern": [[Vector3.ZERO, Vector3.UP, 0.0, 0.15], [Vector3.ZERO, Vector3.DOWN, 0.0, 0.15]],
	"Radio": [[Vector3.ZERO, Vector3.UP, 0.0, 0.08], [Vector3.ZERO, Vector3.DOWN, 0.0, 0.08]],
	"Take": [[Vector3.ZERO, Vector3.BACK, 0.0, 0.15], [Vector3.ZERO, Vector3.FORWARD, FAR, FAR]],
	"EndL": [[Vector3.ZERO, Vector3.RIGHT, 0.0, 0.08], [Vector3(-0.045, 0, 0), Vector3.LEFT, FAR, FAR]],
	"EndR": [[Vector3.ZERO, Vector3.LEFT, 0.0, 0.08], [Vector3(0.045, 0, 0), Vector3.RIGHT, FAR, FAR]],
	"Inlet": [[Vector3.ZERO, Vector3.UP, 0.0, 0.08], [Vector3.ZERO, Vector3.DOWN, 0.0, 0.08]],
	"Mud": [[Vector3.ZERO, Vector3.DOWN, 0.0, 0.04]],
	"Feed": [[Vector3.ZERO, Vector3.DOWN, 0.0, 0.06], [Vector3(0, 0.02, 0), Vector3.UP, FAR, FAR]],
	"Deck": [[Vector3(0.1, 0, 0.05), Vector3.DOWN, 0.0, 0.02], [Vector3(0.1, 0, 0.05), Vector3.UP, FAR, FAR]],
	"Lead": [[Vector3(0, -0.02, 0), Vector3.UP, 0.0, 0.07]],
	"Pipe1": [[Vector3(0, 0, 0.1), Vector3.UP, 0.1, 0.3], [Vector3(0, 0, 0.1), Vector3.DOWN, 0.1, 0.3], [Vector3.ZERO, Vector3.FORWARD, FAR, FAR]],
	"Pipe2": [[Vector3(0, 0, 0.1), Vector3.UP, 0.1, 0.3], [Vector3(0, 0, 0.1), Vector3.DOWN, 0.1, 0.3], [Vector3.ZERO, Vector3.FORWARD, FAR, FAR]],
	"Pipe3": [[Vector3(0, 0, 0.1), Vector3.UP, 0.1, 0.3], [Vector3(0, 0, 0.1), Vector3.DOWN, 0.1, 0.3], [Vector3.ZERO, Vector3.FORWARD, FAR, FAR]],
	"Doorway": [[Vector3(0, 1.0, -0.2), Vector3.BACK, 0.05, 0.9], [Vector3(0, 1.0, -0.2), Vector3.FORWARD, FAR, FAR]],
	"End": [[Vector3.ZERO, Vector3.DOWN, 0.0, 0.02], [Vector3.ZERO, Vector3.UP, FAR, FAR]],
	"Ladder": [[Vector3(0, 0.02, 0), Vector3.UP, 0.05, FAR], [Vector3(0, 0.5, 0), Vector3.BACK, 0.0, 0.6]],
	"Towel": [[Vector3.ZERO, Vector3.DOWN, 0.0, 0.03], [Vector3.ZERO, Vector3.UP, 1.5, FAR]],
	"Middle": [[Vector3.ZERO, Vector3.LEFT, 0.2, 0.5], [Vector3.ZERO, Vector3.RIGHT, 0.2, 0.5], [Vector3.ZERO, Vector3.FORWARD, 0.2, 0.5], [Vector3.ZERO, Vector3.BACK, 0.2, 0.5]],
}

var _recovering: bool = false


func test_every_prop_is_whole_and_stands_in_its_ground() -> String:
	return _on_both(_check_whole)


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
	var drawn: int = prop.find_children("*", "MeshInstance3D", true, false).size()
	if drawn != prop.parts.size():
		return "is drawn in %d pieces, not %d" % [drawn, prop.parts.size()]
	var path: String = "res://assets/voxels_cute/pucker_%s.glb" % id
	if not _recovering:
		if not ResourceLoader.exists(path) or not prop.parts["body"].mesh.surface_get_material(0).resource_name in PuckerProps.FINISHES:
			return "does not use its model"
		var file: PackedByteArray = FileAccess.get_file_as_bytes(path)
		if file.size() > MOST_BYTES:
			return "is %d bytes" % file.size()
	elif prop.parts["body"].mesh.surface_get_material(0) != StoryClay.matte():
		return "is not its recovery body"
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
	prop.open = 0.0
	if PuckerProps.SPINS.has(id):
		var fault: String = _turn_fault(id, prop, half)
		if fault != "":
			return fault
	if id != "bathing_cap" and absf(bounds.position.y) > GROUND_M:
		return "stands at %.3f m" % bounds.position.y
	if minf(bounds.size.x / (half.x * 2), bounds.size.z / (half.y * 2)) < 0.6:
		return "is much smaller than its ground, %s" % bounds.size
	if triangles > (MOST_RECOVERY_TRIANGLES if _recovering else 14000 if id in LARGE else 8000) or triangles < 200:
		return "has %d triangles" % triangles
	return ""


## One whole turn, as the game makes it: the turning parts stay over their ground and out of it.
func _turn_fault(id: String, prop: PuckerProps, half: Vector2) -> String:
	var settings: String = GameSettings.path
	GameSettings.path = SETTINGS_PATH
	GameSettings.reset()
	var fault: String = ""
	var turned: float = 0.0
	prop.running = true
	for step: int in 60:
		var was: float = prop._turned
		prop.advance(0.9 / float(PuckerProps.SPINS[id][2]) * 0.4)
		turned += wrapf(prop._turned - was, 0.0, TAU)
		for part: String in prop.parts:
			if part == "body" or fault != "":
				continue
			for corner: Vector3 in prop.parts[part].transform * prop.parts[part].mesh.get_faces():
				if absf(corner.x) > half.x or absf(corner.z) > half.y or corner.y < 0.0:
					fault = "turns %s out to %s" % [part, corner]
					break
		if turned > TAU:
			break
	if fault == "" and turned <= TAU:
		fault = "does not make a whole turn"
	DirAccess.remove_absolute(SETTINGS_PATH)
	GameSettings.path = settings
	return fault


## The names of the parts a player sees, in every state.
func test_states_show_the_right_parts() -> String:
	return _on_both(_check_states)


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
	var dim: Array = _light(hut)
	hut.lit = 1.0
	var bright: Array = _light(hut)
	for i: int in 3:
		if fault == "" and (dim[i] <= 0.0 or bright[i] < dim[i] * 1.2):
			fault = "a turned up lantern should have more light and flame than %s, not %s" % [dim, bright]
	var drum: PuckerProps = PuckerProps.make("drum")
	if fault == "" and _seen(drum) != ["body", "stones", "wheel"]:
		fault = "a still drum should have stones and no water, not %s" % [_seen(drum)]
	drum.running = true
	if fault == "" and _seen(drum) != ["body", "stones", "trickle", "wheel"]:
		fault = "a turning drum should have water on it, not %s" % [_seen(drum)]
	drum.running = false
	if fault == "" and drum.parts["trickle"].visible:
		fault = "the water should stop with the drum"
	drum.free()
	hut.lit = 0.0
	if fault == "" and (hut.get_node("Lamp") as Light3D).visible:
		fault = "the lantern should go out"
	for prop: PuckerProps in [wall, hut, other, umbrella]:
		prop.free()
	return fault


func _light(hut: PuckerProps) -> Array:
	var flame: MeshInstance3D = hut.parts["flame"]
	return [(hut.get_node("Lamp") as Light3D).light_energy, flame.scale.y, (flame.material_override as StandardMaterial3D).emission_energy_multiplier]


func _seen(prop: PuckerProps) -> Array:
	var seen: Array = prop.parts.keys().filter(func(part: String) -> bool: return prop.parts[part].visible)
	seen.sort()
	return seen


func test_what_turns_turns_and_stops() -> String:
	return _on_both(_check_turning)


func _check_turning() -> String:
	var settings: String = GameSettings.path
	GameSettings.path = SETTINGS_PATH
	GameSettings.reset()
	var fault: String = _processing_fault()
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
		if fault == "" and id == "drum" and prop.parts["stones"].rotation.x > -0.1:
			fault = "the stones should ride up in a turning drum"
		GameSettings.set_reduced_effects(true)
		if fault == "" and _moves(prop, part):
			fault = id + " turns with reduced effects"
		if fault == "" and id == "drum" and not is_zero_approx(prop.parts["stones"].rotation.x):
			fault = "the stones should lie at rest with reduced effects"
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
	DirAccess.remove_absolute(SETTINGS_PATH)
	GameSettings.path = settings
	return fault


## In the tree, where the engine starts _process by itself, only what turns works every frame.
func _processing_fault() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	for id: String in PuckerProps.SIZES:
		var prop: PuckerProps = PuckerProps.make(id)
		root.add_child(prop)
		var still: bool = not prop.is_processing()
		prop.running = true
		var turns: bool = prop.is_processing() == PuckerProps.SPINS.has(id)
		prop.running = false
		prop.advance(0.1)
		var stopped: bool = not prop.is_processing()
		prop.free()
		var started: PuckerProps = PuckerProps.make(id)
		started.running = true
		root.add_child(started)
		turns = turns and started.is_processing() == PuckerProps.SPINS.has(id)
		started.free()
		if not (still and turns and stopped):
			return "%s in the tree: still %s, works when it should %s, stops %s" % [id, still, turns, stopped]
	return ""


func _moves(prop: PuckerProps, part: Node3D) -> bool:
	var was: Basis = part.basis
	for i: int in 7:
		prop.advance(0.05)
	return not part.basis.is_equal_approx(was)


## Odile sits: her feet reach the footrest, the seat and the armrests are where she is made for.
func test_the_chair_fits_odile() -> String:
	return _on_both(_check_chair)


func _check_chair() -> String:
	var chair: PuckerProps = PuckerProps.make("chair")
	var seat: Vector3 = (chair.get_node("Seat") as Node3D).position
	var fault: String = ""
	var rest: float = FigurePoses.ARMREST.y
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


## The first thing met straight down through `at`, from a sitting head's height above `near`: a cover counts.
func _top_at(mesh: Mesh, at: Vector3, near: float) -> float:
	var from := Vector3(at.x, near + 0.75, at.z)
	return from.y - _gap(mesh.get_faces(), from, Vector3.DOWN)


func _gap(faces: PackedVector3Array, from: Vector3, way: Vector3) -> float:
	var gap: float = FAR
	for i: int in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, way, faces[i], faces[i + 1], faces[i + 2])
		if hit != null:
			gap = minf(gap, from.distance_to(hit))
	return gap


func test_markers_are_where_they_are_used() -> String:
	return _on_both(_check_markers)


func _check_markers() -> String:
	var faults: PackedStringArray = []
	for id: String in PuckerProps.MARKERS:
		var prop: PuckerProps = PuckerProps.make(id)
		var faces: PackedVector3Array = []
		for part: MeshInstance3D in prop.parts.values():
			if part.visible or part.name == "Flame":
				faces.append_array(part.transform * part.mesh.get_faces())
		for title: String in PuckerProps.MARKERS[id]:
			var at: Vector3 = (prop.get_node(title) as Node3D).position
			if title in ["Foot", "Doorway", "Ladder"] and not is_zero_approx(at.y):
				faults.append("%s of %s is not on the ground" % [title, id])
			if not AROUND.has(title) and not PuckerProps.BOARDS.has(title) and title != "Seat":
				faults.append("%s of %s is not checked" % [title, id])
			for ray: Array in AROUND.get(title, []):
				# A hair aside, so no ray runs along an edge.
				var gap: float = _gap(faces, at + ray[0] + Vector3(0.0003, 0.0004, 0.0002), ray[1])
				if gap < ray[2] or gap > ray[3]:
					faults.append("%s of %s has the prop %.3f m off along %s" % [title, id, gap, ray[1]])
		prop.free()
	return "; ".join(faults)


## Every loose shell of a mesh touches another, down to the ground; none is hidden in the ground.
func test_nothing_floats_or_is_buried() -> String:
	return _on_both(_check_touching)


func _check_touching() -> String:
	var faults: PackedStringArray = []
	for id: String in PuckerProps.SIZES:
		var prop: PuckerProps = PuckerProps.make(id)
		var body: Array[Dictionary] = _shells(prop.parts["body"])
		var fault: String = _loose(body, [], id != "bathing_cap")
		if fault != "":
			faults.append("%s body: %s" % [id, fault])
		for part: String in prop.parts:
			if part == "body" or part == "trickle":  # Water falls through the air.
				continue
			var held: Array[Dictionary] = body
			if part == "stones":
				held = _shells(prop.parts["wheel"])
			fault = _loose(_shells(prop.parts[part]), held, false)
			if fault != "":
				faults.append("%s %s: %s" % [id, part, fault])
		prop.free()
	return "; ".join(faults)


## The mesh cut into its separate shells: their triangles, their box and a quick mesh to cut lines with.
func _shells(node: MeshInstance3D) -> Array[Dictionary]:
	var faces: PackedVector3Array = node.transform * node.mesh.get_faces()
	var numbers: Dictionary[Vector3i, int] = {}
	var over: PackedInt32Array = []
	var corners: PackedInt32Array = []
	for corner: Vector3 in faces:
		var key := Vector3i((corner * 10000.0).round())
		if not numbers.has(key):
			numbers[key] = over.size()
			over.append(over.size())
		corners.append(numbers[key])
	for i: int in range(0, corners.size(), 3):
		var top: int = _top(over, corners[i])
		over[_top(over, corners[i + 1])] = top
		over[_top(over, corners[i + 2])] = top
	var sorted: Dictionary[int, PackedVector3Array] = {}
	for i: int in range(0, corners.size(), 3):
		var top: int = _top(over, corners[i])
		if not sorted.has(top):
			sorted[top] = PackedVector3Array()
		sorted[top].append_array([faces[i], faces[i + 1], faces[i + 2]])
	var shells: Array[Dictionary] = []
	for mine: PackedVector3Array in sorted.values():
		var box := AABB(mine[0], Vector3.ZERO)
		for corner: Vector3 in mine:
			box = box.expand(corner)
		var quick := TriangleMesh.new()
		quick.create_from_faces(Transform3D(Basis.from_scale(Vector3.ONE * BIG), Vector3.ZERO) * mine)
		shells.append({"faces": mine, "box": box, "quick": quick})
	return shells


func _top(over: PackedInt32Array, i: int) -> int:
	while over[i] != i:
		i = over[i]
	return i


func _loose(shells: Array[Dictionary], held: Array[Dictionary], ground: bool) -> String:
	var waiting: Array[Dictionary] = shells.duplicate()
	var fresh: Array[Dictionary] = held.duplicate()
	if held.is_empty():
		if ground:
			fresh = waiting.filter(func(shell: Dictionary) -> bool: return shell.box.position.y < GROUND_M)
		else:
			fresh = [waiting[0]]
		for shell: Dictionary in fresh:
			waiting.erase(shell)
			if ground and shell.box.end.y < TOUCH_M:
				return "a piece is under the ground at %s" % shell.box.get_center()
	while not fresh.is_empty() and not waiting.is_empty():
		var by: Dictionary = fresh.pop_back()
		for i: int in range(waiting.size() - 1, -1, -1):
			if _touch(waiting[i], by):
				fresh.append(waiting[i])
				waiting.remove_at(i)
	if waiting.is_empty():
		return ""
	return "%d of %d pieces touch nothing, one at %s size %s" % [waiting.size(), shells.size(), waiting[0].box.get_center(), waiting[0].box.size]


func _touch(one: Dictionary, two: Dictionary) -> bool:
	if not (one.box as AABB).grow(TOUCH_M).intersects(two.box):
		return false
	return _cuts(one, two) or _cuts(two, one)


## An edge of `one`, a touch longer at both ends, or a short feeler off its corners, meets `two`.
func _cuts(one: Dictionary, two: Dictionary) -> bool:
	var faces: PackedVector3Array = one.faces
	var room: AABB = (two.box as AABB).grow(TOUCH_M)
	var quick: TriangleMesh = two.quick
	for i: int in range(0, faces.size(), 3):
		if not room.intersects(AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2]).grow(0.0001)):
			continue
		var out: Vector3 = Plane(faces[i], faces[i + 1], faces[i + 2]).normal * TOUCH_M
		for k: int in 3:
			var from: Vector3 = faces[i + k]
			var to: Vector3 = faces[i + (k + 1) % 3]
			var on: Vector3 = from.direction_to(to) * TOUCH_M
			if not quick.intersect_segment((from - on) * BIG, (to + on) * BIG).is_empty() or not quick.intersect_segment((from - out) * BIG, (from + out) * BIG).is_empty():
				return true
	return false


## Writing hangs just in front of its board, not in it or behind it.
func test_writing_sits_on_its_boards() -> String:
	return _on_both(_check_boards)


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
			fault = "an unknown prop should be one small body"
		var size: Vector3 = odd.parts["body"].mesh.get_aabb().size
		if fault == "" and (maxf(size.x, maxf(size.y, size.z)) > 0.6 or odd.parts["body"].mesh.get_faces().size() > 900):
			fault = "an unknown prop should be small and simple, not %s" % size
		odd.free()
	PuckerProps.folder = NO_FOLDER
	for id: String in PuckerProps.SIZES:
		var prop: PuckerProps = PuckerProps.make(id)
		if fault == "" and prop.parts["body"].mesh.surface_get_material(0) != StoryClay.matte():
			fault = id + " without its model should be its recovery body"
		prop.free()
	PuckerProps.folder = BROKEN
	for kind: String in ["is garbage", "is no scene", "is empty", "misses its wheel"]:
		var kept: Resource = _spoil(kind)
		Engine.print_error_messages = false  # The engine's own words about the garbage.
		var found: bool = ResourceLoader.exists(BROKEN + "pucker_drum.glb")
		var drum: PuckerProps = PuckerProps.make("drum")
		Engine.print_error_messages = true
		if fault == "" and not found:
			fault = "the test's model that %s was not tried" % kind
		if fault == "" and (drum.parts.size() != 4 or drum.parts["body"].mesh.surface_get_material(0) != StoryClay.matte() or drum.find_children("*", "MeshInstance3D", true, false).size() != 4):
			fault = "a drum whose model %s should be its recovery body" % kind
		drum.free()
		if kept != null:
			kept.resource_path = ""
	for file: String in DirAccess.get_files_at(BROKEN):
		DirAccess.remove_absolute(BROKEN + file)
	DirAccess.remove_absolute(BROKEN)
	PuckerProps.folder = was
	if fault == "" and PuckerProps._shared.size() > PuckerProps.FINISHES.size():
		fault = "the shared materials should not grow"
	return fault


## Puts a spoiled drum where the props look for it. Hold on to what it returns: that keeps it there.
func _spoil(kind: String) -> Resource:
	if kind == "is garbage":
		DirAccess.make_dir_recursive_absolute(BROKEN)
		for file: String in ["pucker_drum.glb", "broken.scn"]:
			FileAccess.open(BROKEN + file, FileAccess.WRITE).store_string("not a model")
		FileAccess.open(BROKEN + "pucker_drum.glb.import", FileAccess.WRITE).store_string("[remap]\n\nimporter=\"scene\"\ntype=\"PackedScene\"\npath=\"%sbroken.scn\"\n" % BROKEN)
		return null
	var spoiled: Resource = Gradient.new() if kind == "is no scene" else PackedScene.new()
	if kind == "misses its wheel":
		var model := Node3D.new()
		var body := MeshInstance3D.new()
		body.name = "body"
		body.mesh = BoxMesh.new()
		model.add_child(body)
		body.owner = model
		(spoiled as PackedScene).pack(model)
		model.free()
	spoiled.take_over_path(BROKEN + "pucker_drum.glb")
	return spoiled


func _on_both(check: Callable) -> String:
	var was: String = PuckerProps.folder
	var fault: String = ""
	for recovering: bool in [false, true]:
		_recovering = recovering
		PuckerProps.folder = NO_FOLDER if recovering else was
		var found: String = check.call()
		if found != "":
			fault += "%s: %s. " % ["recovery bodies" if recovering else "models", found]
	_recovering = false
	PuckerProps.folder = was
	return fault
