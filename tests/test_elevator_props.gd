extends RefCounted
## Slice 541a: the slowest elevator's door, car, shaft and shared pieces, before 541b and the story use them.
## Every check runs on the shipped models, and again on the emergency pieces that stand in when a model cannot be read.

const Shells: GDScript = preload("res://tests/test_pucker_props.gd")
const HEAD_M: float = 2.2
const GROUND_M: float = 0.035
const EDGE_M: float = 0.005
const LARGE: Array[String] = ["door", "car", "drum_house", "shaft"]
const MOST_BYTES: int = 300000
const SETTINGS_PATH: String = "user://test_elevator_props.cfg"
const BROKEN: String = "user://test_elevator_props/"
const FAR: float = 100.0
## How high each piece stands, or how tall it is on its wall, in metres.
const TALL: Dictionary[String, float] = {
	"door": 3.4, "car": 3.2, "shaft": 4.7, "lever": 1.21, "bell": 0.53, "key_board": 0.52, "drum_house": 2.68, "tag_board": 1.3,
	"weight_rack": 1.5, "recorder": 1.37, "barometer": 0.28, "tubes": 1.0, "port": 0.35, "gauge": 0.56, "plate": 0.43, "call_button": 0.42,
	"landing": 2.9, "stairs_door": 2.3,
}
## What a marker is for, as rays in its own turn: a step, a direction, how near and far the piece may be.
const HUNG: Array = [[Vector3(0.01, 0.01, 0), Vector3.FORWARD, 0.0, 0.03], [Vector3(0.01, 0.01, 0), Vector3.BACK, 1.5, FAR]]
const MOUTH: Array = [[Vector3.ZERO, Vector3.FORWARD, 0.0, 0.08], [Vector3.ZERO, Vector3.BACK, FAR, FAR]]
const HOOK: Array = [[Vector3.ZERO, Vector3.DOWN, 0.0, 0.03], [Vector3.ZERO, Vector3.FORWARD, 0.0, 0.08], [Vector3(0, 0.05, 0), Vector3.UP, 0.05, FAR]]
const AROUND: Dictionary[String, Array] = {
	"Step": [[Vector3.ZERO, Vector3.UP, FAR, FAR], [Vector3(0.1, 1, 0), Vector3.FORWARD, 0.3, 0.8]],
	"Lever": [[Vector3(0, 0.02, 0), Vector3.DOWN, 0.0, 0.05], [Vector3(0, 0.02, 0), Vector3.UP, FAR, FAR], [Vector3(0, 0.5, 0), Vector3.FORWARD, 0.23, 0.5]],
	"Bell": HUNG, "Keys": HUNG, "Port": HUNG, "Gauge": HUNG, "TagBoard": HUNG,
	"Barometer": [[Vector3(0, 0.02, 0.014), Vector3.DOWN, 0.0, 0.05], [Vector3(0, -0.2, 0.0), Vector3.FORWARD, 0.0, 0.08]],
	"Stool": [[Vector3(0.05, FigurePoses.SEAT_M + 0.05, 0), Vector3.DOWN, 0.03, 0.07], [Vector3(0.05, FigurePoses.SEAT_M + 0.05, 0), Vector3.UP, FAR, FAR]],
	"Merritt": [[Vector3(0, 0.03, 0), Vector3.DOWN, 0.0, 0.05], [Vector3(0, 0.03, 0), Vector3.UP, FAR, FAR], [Vector3(0, 0.9, 0), Vector3.LEFT, 0.3, FAR], [Vector3(0, 0.9, 0), Vector3.RIGHT, 0.3, FAR]],
	"Tag1": HOOK, "Tag2": HOOK, "Tag3": HOOK, "Tag4": HOOK, "Tag5": HOOK,
	"Tape": [[Vector3.ZERO, Vector3.FORWARD, 0.0, 0.03]],
	"Mouth1": MOUTH, "Mouth2": MOUTH, "Mouth3": MOUTH, "Mouth4": MOUTH, "Mouth5": MOUTH,
	"Tap": [[Vector3(0.02, 0, 0), Vector3.UP, 0.0, 0.03], [Vector3.ZERO, Vector3.DOWN, FAR, FAR]],
}

var _tools: RefCounted = Shells.new()
## True while the models are taken away and the emergency pieces are what is checked.
var _recovering: bool = false


func test_every_piece_is_whole_and_keeps_its_size() -> String:
	return _on_both(_check_whole)


func _check_whole() -> String:
	for id: String in ElevatorProps.SIZES:
		var prop: ElevatorProps = ElevatorProps.make(id)
		var fault: String = _whole_fault(id, prop)
		prop.free()
		if fault != "":
			return "%s %s" % [id, fault]
	return ""


func _whole_fault(id: String, prop: ElevatorProps) -> String:
	if not prop.parts.has_all(["body"] + (ElevatorProps.PARTS.get(id, {}) as Dictionary).keys()):
		return "misses a part, it has %s" % str(prop.parts.keys())
	if not _recovering:
		var path: String = "res://assets/voxels_cute/elevator_%s.glb" % id
		if not ResourceLoader.exists(path) or not prop.parts["body"].mesh.surface_get_material(0).resource_name in ElevatorProps.FINISHES:
			return "does not use its model"
		if FileAccess.get_file_as_bytes(path).size() > MOST_BYTES:
			return "is %d bytes" % FileAccess.get_file_as_bytes(path).size()
	elif prop.parts["body"].mesh.surface_get_material(0) != StoryClay.matte():
		return "is not the emergency piece"
	for title: String in ElevatorProps.MARKERS.get(id, {}):
		if not prop.has_node(title):
			return "misses the marker " + title
	var triangles: int = 0
	for part: MeshInstance3D in prop.parts.values():
		triangles += part.mesh.get_faces().size() / 3
	if triangles > (14000 if id in LARGE else 8000) or triangles < (100 if _recovering else 1400):
		return "has %d triangles" % triangles
	var half: Vector2 = ElevatorProps.SIZES[id] / 2 + Vector2.ONE * EDGE_M
	var bounds: AABB
	for state: int in 5:
		_set_all(prop, state / 4.0)
		var corners: PackedVector3Array = _faces(prop)
		if state == 0:
			bounds = AABB(corners[0], Vector3.ZERO)
		for at: Vector3 in corners:
			if at.y < HEAD_M and (absf(at.x) > half.x or absf(at.z) > half.y):
				return "reaches %s, outside its ground" % at
			bounds = bounds.expand(at)
	if id in ElevatorProps.HANGS:
		if bounds.position.z < -GROUND_M or bounds.position.z > 0.005:
			return "is %.3f m off its wall" % bounds.position.z
	elif id != "shaft" and absf(bounds.position.y) > GROUND_M:
		return "stands at %.3f m" % bounds.position.y
	if absf(bounds.size.y - TALL[id]) > maxf(0.08, TALL[id] * 0.06):
		return "is %.2f m tall, not %.2f" % [bounds.size.y, TALL[id]]
	if bounds.size.x / (half.x * 2) < 0.85 or bounds.size.x > 3.4 and id == "door":
		return "is %.2f m wide" % bounds.size.x
	return ""


func _set_all(prop: ElevatorProps, value: float) -> void:
	prop.open(value)
	prop.gate(value)
	prop.height(value * ElevatorProps.SHAFT_TOP_M)
	prop.notch(value * 6)
	prop.lift(value)
	prop.turn(value * 1.3)
	prop.plates(int(value * 40))
	prop.needle(value)
	prop.second(value > 0.5)
	prop.lamp(value > 0.5)


## Everything a player sees of a piece, but for the plates in the rack.
func _faces(prop: ElevatorProps) -> PackedVector3Array:
	var faces: PackedVector3Array = []
	for node: Node in prop.get_children():
		if node is MeshInstance3D and (node as MeshInstance3D).visible:
			faces.append_array((node as MeshInstance3D).transform * (node as MeshInstance3D).mesh.get_faces())
	return faces


func test_markers_are_where_they_are_used() -> String:
	return _on_both(_check_markers)


func _check_markers() -> String:
	var faults: PackedStringArray = []
	for id: String in ElevatorProps.MARKERS:
		var prop: ElevatorProps = ElevatorProps.make(id)
		var faces: PackedVector3Array = _faces(prop)
		for title: String in ElevatorProps.MARKERS[id]:
			var at: Transform3D = (prop.get_node(title) as Node3D).transform
			var board: Vector2 = (ElevatorProps.BOARDS.get(id, {}) as Dictionary).get(title, Vector2.ZERO) / 2
			if not AROUND.has(title) and board == Vector2.ZERO:
				faults.append("%s of %s is not checked" % [title, id])
			if board != Vector2.ZERO:  # Writing hangs just in front of its board, all of it.
				for corner: Vector2 in [Vector2(0.1, 0.2), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
					var off: float = _tools._gap(faces, at * Vector3(corner.x * board.x, corner.y * board.y, 0.1), -at.basis.z) - 0.1
					if off < 0.0005 or off > 0.03:
						faults.append("%s of %s is %.3f m off its board at %s" % [title, id, off, corner])
			for ray: Array in AROUND.get(title, []):
				var gap: float = _tools._gap(faces, at * (ray[0] + Vector3(0.0003, 0.0004, 0.0002)), at.basis * ray[1])
				if gap < ray[2] or gap > ray[3]:
					faults.append("%s of %s has the piece %.3f m off along %s" % [title, id, gap, ray[1]])
		prop.free()
	return "; ".join(faults)


func test_nothing_floats() -> String:
	return _on_both(_check_touching)


func _check_touching() -> String:
	var faults: PackedStringArray = []
	for id: String in ElevatorProps.SIZES:
		var prop: ElevatorProps = ElevatorProps.make(id)
		var none: Array[Dictionary] = []
		var whole: Array[Dictionary] = []
		for part: String in prop.parts:
			# Rock and plates hold together by themselves; a part that moves is held by the piece or holds some of it.
			if id in ["shaft", "weight_rack"] and part != "body":
				var alone: String = _tools._loose(_tools._shells(prop.parts[part]), none, false)
				if alone != "":
					faults.append("%s %s: %s" % [id, part, alone])
			else:
				whole.append_array(_tools._shells(prop.parts[part]))
		var fault: String = _tools._loose(whole, none, not (id in ElevatorProps.HANGS or id == "shaft"))
		if fault != "":
			faults.append("%s: %s" % [id, fault])
		prop.free()
	return "; ".join(faults)


func test_doors_and_the_gate_let_people_through() -> String:
	return _on_both(_check_doors)


func _check_doors() -> String:
	for id: String in ["door", "landing", "car"]:
		var prop: ElevatorProps = ElevatorProps.make(id)
		var leaves: Array[MeshInstance3D] = prop._leaves
		if id != "car":
			leaves = [prop.parts["leaf_l"], prop.parts["leaf_r"]]
		var shut: float = _way(leaves)
		prop.call("gate" if id == "car" else "open", 7.0)
		var wide: float = _way(leaves)
		var card := Vector3.ZERO if id != "door" else (prop.get_node("Words") as Node3D).position
		prop.call("gate" if id == "car" else "open", -3.0)
		var again: float = _way(leaves)
		prop.free()
		if shut > 0.03 or wide < (2.3 if id == "car" else 0.95) or not is_equal_approx(shut, again):
			return "%s is %.2f m open when shut, %.2f when open and %.2f when shut again" % [id, shut, wide, again]
		if id == "door" and card.x < 0.75:
			return "the card should go with its leaf"
	return ""


func _way(leaves: Array[MeshInstance3D]) -> float:
	return (leaves[1].transform * leaves[1].mesh.get_aabb()).position.x - (leaves[0].transform * leaves[0].mesh.get_aabb()).end.x


func test_the_shaft_slides_and_never_ends() -> String:
	return _on_both(_check_shaft)


func _check_shaft() -> String:
	var shaft: ElevatorProps = ElevatorProps.make("shaft")
	var fault: String = ""
	var bands: Array[int] = []
	for metres: float in [0.0, 2500.0, 5000.0, 9000.0, -50.0]:
		shaft.height(metres)
		bands.append(_band_at_floor(shaft))
	if bands != [0, 3, 5, 5, 0]:
		fault = "the rock at the floor should have the canyon's bands 0, 3 and 5, not %s" % [bands]
	for stop: int in ElevatorProps.STOPS:
		shaft.height(stop)
		var sill: bool = shaft._stop.any(func(node: MeshInstance3D) -> bool:
			return node.visible and is_zero_approx(node.position.y) and node.mesh == shaft.parts["stop_0"].mesh)
		if fault == "" and not (sill and _landing_courses(shaft) == ElevatorProps.STOP_SLICES):
			fault = "no whole landing at %d m" % stop
	shaft.height(1300)
	if fault == "" and _landing_courses(shaft) != 0:
		fault = "there should be no landing at 1300 m"
	for start: float in [0.0, 3.3, 793.0, 829.0, 2497.0, 4655.0, 4993.0]:
		shaft.height(start)
		var was: Array = _seen(shaft)
		for step: int in 20:
			shaft.height(start + 0.35 * (step + 1))
			var now: Array = _seen(shaft)
			if fault == "" and not _covers(shaft):
				fault = "an end shows at %.2f m" % shaft.height_m
			for piece: Array in now:
				# In sight, every piece was there before, a little higher.
				if fault == "" and piece[2] > -0.95 and piece[2] < 2.45 and not was.any(func(old: Array) -> bool:
					return old[0] == piece[0] and old[1] == piece[1] and absf(old[2] - piece[2] - 0.0175) < 0.001):
					fault = "something pops up at %.2f m, %.2f m over the floor" % [shaft.height_m, piece[2]]
			was = now
	shaft.free()
	return fault


func _band_at_floor(shaft: ElevatorProps) -> int:
	for node: MeshInstance3D in shaft._rock:
		if is_zero_approx(node.position.y):
			return VallesLook.BANDS.find((node.get_surface_override_material(0) as StandardMaterial3D).albedo_color)
	return -1


func _landing_courses(shaft: ElevatorProps) -> int:
	return shaft._stop.filter(func(node: MeshInstance3D) -> bool: return node.visible).size()


func _seen(shaft: ElevatorProps) -> Array:
	var seen: Array = []
	for node: MeshInstance3D in shaft._rock + shaft._stop:
		if node.visible:
			seen.append([node.mesh, node.get_surface_override_material(0), node.position.y])
	return seen


## Course on course, from well under the floor to over the gate.
func _covers(shaft: ElevatorProps) -> bool:
	var ys: Array = shaft._rock.map(func(node: MeshInstance3D) -> float: return node.position.y)
	ys.sort()
	for i: int in ys.size() - 1:
		if absf(ys[i + 1] - ys[i] - ElevatorProps.COURSE_M) > 0.001:
			return false
	return ys[0] <= -0.999 and ys[-1] + ElevatorProps.COURSE_M >= 2.499


func test_what_is_told_to_move_moves() -> String:
	return _on_both(_check_calls)


func _check_calls() -> String:
	var faults: PackedStringArray = []
	var lever: ElevatorProps = ElevatorProps.make("lever")
	var last: float = -1.0
	for i: int in 7:
		lever.notch(i)
		var knob: Vector3 = lever.parts["arm"].transform * Vector3(0, 0.5, 0)
		if knob.x < last + 0.08 or knob.y < 0.8:
			faults.append("notch %d puts the knob at %s" % [i, knob])
		last = knob.x
	var end: float = lever.parts["arm"].rotation.z
	lever.notch(40)
	if lever.parts["arm"].rotation.z != end:
		faults.append("the lever goes past its last notch")
	var drum: ElevatorProps = ElevatorProps.make("drum_house")
	drum.turn(1.0)
	if not (is_equal_approx(drum.parts["drum"].rotation.x, 1.0) and drum.parts["sheave"].rotation.x > 1.0):
		faults.append("the drum and its wheel do not turn")
	var rack: ElevatorProps = ElevatorProps.make("weight_rack")
	if rack.stacked != 18 or rack._stack.visible_instance_count != 18:
		faults.append("the rack should have 18 plates at first")
	rack.plates(24)
	var spots: Dictionary = {}
	var frame: AABB = rack.parts["body"].mesh.get_aabb()
	for i: int in 40:
		var plate: AABB = ElevatorProps.plate_at(i) * rack._stack.mesh.get_aabb()
		spots[Vector2i(int(signf(plate.get_center().x)), roundi(plate.position.y * 1000))] = true
		if not frame.encloses(plate):
			faults.append("plate %d sticks out of the rack" % i)
	if rack._stack.visible_instance_count != 24 or spots.size() != 40:
		faults.append("the rack shows %d plates in %d places" % [rack._stack.visible_instance_count, spots.size()])
	rack.plates(99)
	if rack.stacked != 40:
		faults.append("the rack holds 40")
	rack.plates(-1)
	if rack.stacked != 0:
		faults.append("the rack should be empty")
	var weather: ElevatorProps = ElevatorProps.make("barometer")
	var clean: bool = not weather.parts["scuffs"].visible
	weather.second(true)
	if not (clean and weather.parts["scuffs"].visible):
		faults.append("only the second barometer is scuffed")
	var gauge: ElevatorProps = ElevatorProps.make("gauge")
	gauge.needle(0.0)
	var low: Vector3 = gauge.parts["needle"].basis.y
	gauge.needle(1.0)
	if low.x > -0.5 or gauge.parts["needle"].basis.y.x < 0.5:
		faults.append("the needle should go from left to right")
	var button: ElevatorProps = ElevatorProps.make("call_button")
	var dark: StandardMaterial3D = button.parts["lamp"].material_override
	button.lamp(true)
	if dark.emission_enabled or not (button.parts["lamp"].material_override as StandardMaterial3D).emission_enabled:
		faults.append("the call button's lamp should light")
	for prop: Node in [lever, drum, rack, weather, gauge, button]:
		prop.free()
	return "; ".join(faults)


func test_the_bell_and_the_clock_stop() -> String:
	return _on_both(_check_running)


func _check_running() -> String:
	var settings: String = GameSettings.path
	GameSettings.path = SETTINGS_PATH
	GameSettings.reset()
	var fault: String = _running_fault()
	DirAccess.remove_absolute(SETTINGS_PATH)
	GameSettings.path = settings
	return fault


func _running_fault() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	for id: String in ElevatorProps.SIZES:
		var prop: ElevatorProps = ElevatorProps.make(id)
		root.add_child(prop)
		var still: bool = not prop.is_processing()
		prop.run(true)
		prop.strike()
		var works: bool = prop.is_processing() == (id in ["bell", "recorder"])
		prop.run(false)
		for i: int in 20:
			prop.advance(0.05)
		var stopped: bool = not prop.is_processing()
		prop.free()
		if not (still and works and stopped):
			return "%s in the tree: still %s, works when it should %s, stops %s" % [id, still, works, stopped]
	var clock: ElevatorProps = ElevatorProps.make("recorder")
	clock.run(true)
	clock.advance(1.0)
	var on: float = clock.parts["drum"].rotation.y
	GameSettings.set_reduced_effects(true)
	clock.advance(1.0)
	var held: bool = clock.parts["drum"].rotation.y == on
	clock.free()
	if on < 0.05 or not held:
		return "the clock should turn (%.2f), and stand with reduced effects (%s)" % [on, held]
	var bell: ElevatorProps = ElevatorProps.make("bell")
	var hammer: MeshInstance3D = bell.parts["hammer"]
	bell.strike()
	bell.advance(0.03)
	var calm: bool = is_zero_approx(hammer.rotation.z)
	GameSettings.set_reduced_effects(false)
	var rest: float = _to_bell(bell)
	bell.lift(1.0)
	var drawn: float = _to_bell(bell)
	bell.strike()
	bell.advance(ElevatorProps.STRIKE_S)
	var rung: float = _to_bell(bell)
	for i: int in 10:
		bell.advance(0.05)
	var back: bool = is_zero_approx(hammer.rotation.z)
	bell.free()
	if not calm or not back or drawn < rest + 0.05 or rung > 0.025:
		return "the hammer is %.3f m off the bell at rest, %.3f drawn back and %.3f when it strikes; calm %s, back %s" % [rest, drawn, rung, calm, back]
	return ""


## From the hammer's end to the bell's rim, across the wall.
func _to_bell(bell: ElevatorProps) -> float:
	var near: float = FAR
	for corner: Vector3 in bell.parts["hammer"].transform * bell.parts["hammer"].mesh.get_faces():
		near = minf(near, Vector2(corner.x + 0.07, corner.y - 0.01).length() - 0.204)
	return near


func test_unknown_or_unreadable_is_safe() -> String:
	return _check_safe()


func _check_safe() -> String:
	var was: String = ElevatorProps.folder
	var fault: String = ""
	for id: String in ["", "no_such_piece"]:
		var odd: ElevatorProps = ElevatorProps.make(id)
		_set_all(odd, 1.0)
		odd.strike()
		odd.run(true)
		odd.advance(0.1)
		if odd.parts.size() != 1 or odd.parts["body"].mesh.get_surface_count() == 0:
			fault = "an unknown piece should be a small box"
		odd.free()
	ElevatorProps.folder = "res://assets/no_such_folder/"
	for id: String in ElevatorProps.SIZES:
		var prop: ElevatorProps = ElevatorProps.make(id)
		_set_all(prop, 0.4)
		if fault == "" and prop.parts["body"].mesh.surface_get_material(0) != StoryClay.matte():
			fault = id + " without its model should be the emergency piece"
		if fault == "" and id == "shaft":
			# The rock of the emergency shaft takes its band from the shared cloth finish, not from a look of its own.
			for rock: MeshInstance3D in prop._rock:
				var band: StandardMaterial3D = rock.get_surface_override_material(0) as StandardMaterial3D
				if band == null or not band.resource_name.begins_with("rock_") or not band.vertex_color_use_as_albedo or not VallesLook.BANDS.has(band.albedo_color):
					fault = "the rock of a shaft without its model should be a banded cloth"
					break
		prop.free()
	ElevatorProps.folder = BROKEN
	for kind: String in ["is garbage", "is no scene", "is empty", "misses its arm", "has a part of nothing", "has two bodies"]:
		var kept: Resource = _spoil(kind)
		Engine.print_error_messages = false  # The engine's own words about the garbage.
		var found: bool = ResourceLoader.exists(BROKEN + "elevator_lever.glb")
		var lever: ElevatorProps = ElevatorProps.make("lever")
		Engine.print_error_messages = true
		if fault == "" and not found:
			fault = "the test's model that %s was not tried" % kind
		if fault == "" and (lever.parts.size() != 2 or lever.parts["body"].mesh.surface_get_material(0) != StoryClay.matte() or lever.find_children("*", "MeshInstance3D", true, false).size() != 2):
			fault = "a lever whose model %s should be the emergency piece" % kind
		lever.free()
		if kept != null:
			kept.resource_path = ""
	for file: String in DirAccess.get_files_at(BROKEN):
		DirAccess.remove_absolute(BROKEN + file)
	DirAccess.remove_absolute(BROKEN)
	ElevatorProps.folder = was
	# A finish each, two lamps, and six bands of rock.
	if fault == "" and ElevatorProps._shared.size() > ElevatorProps.FINISHES.size() + 2 + VallesLook.BANDS.size():
		fault = "the shared materials should not grow"
	return fault


## Puts a spoiled lever where the pieces look for it. Hold on to what it returns: that keeps it there.
func _spoil(kind: String) -> Resource:
	if kind == "is garbage":
		DirAccess.make_dir_recursive_absolute(BROKEN)
		for file: String in ["elevator_lever.glb", "broken.scn"]:
			FileAccess.open(BROKEN + file, FileAccess.WRITE).store_string("not a model")
		FileAccess.open(BROKEN + "elevator_lever.glb.import", FileAccess.WRITE).store_string("[remap]\n\nimporter=\"scene\"\ntype=\"PackedScene\"\npath=\"%sbroken.scn\"\n" % BROKEN)
		return null
	var spoiled: Resource = Gradient.new() if kind == "is no scene" else PackedScene.new()
	if spoiled is PackedScene and kind != "is empty":
		var model := Node3D.new()
		var titles: Array = {"has a part of nothing": ["body", "arm"], "has two bodies": ["body", "body"]}.get(kind, ["body"])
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
	spoiled.take_over_path(BROKEN + "elevator_lever.glb")
	return spoiled


## Runs a check on the shipped models, then with the models taken away.
func _on_both(check: Callable) -> String:
	var was: String = ElevatorProps.folder
	var fault: String = ""
	for recovering: bool in [false, true]:
		_recovering = recovering
		ElevatorProps.folder = "res://assets/no_such_folder/" if recovering else was
		var found: String = check.call()
		if found != "":
			fault += "%s: %s. " % ["emergency pieces" if recovering else "models", found]
	ElevatorProps.folder = was
	_recovering = false
	return fault
