extends RefCounted
## Slice 501: the last boxes among the modelled things. In the dome, the humidity
## generator (a robot now, a cousin of the farm's) and two tools on the long bench; in The Maybe, the
## painting robot. A model that is missing, or lacks a part, leaves the old build drawn.

const StateHelper = preload("res://tests/test_planboard_kestrel_ui.gd")
const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")
const ROBOT: String = "HumidityGeneratorModel"
## A folder without models. A dome made from it has no model for the humidity robot either.
const NOWHERE: String = "res://nowhere/"
## The older painter, which stands in when the new one lacks a part.
const OLD_PAINTER: String = "res://assets/voxels/maybe_robot.glb"
const NEW_PAINTER: String = "res://assets/voxels_cute/maybe_robot.glb"
## Slot in the dome -> the model hung on it.
const PROPS: Dictionary[String, String] = {
	"SilkSpoolModel": "silk_winder", "MisterKitModel": "mister_kit",
}
const MOST_PROP_TRIANGLES: int = 8000
const MOST_PROP_BYTES: int = 250 * 1024
const MOST_ROBOT_TRIANGLES: int = 30000
const MOST_ROBOT_SURFACES: int = 30
const PAINTER_SCALE: float = 0.05
## What a robot is nothing without; the game's own list has to agree.
const NEEDED: Array[String] = ["robot__Body", "robot__Frame", "robot__Lamp", "eyes"]
## How much bigger or smaller than the old piece, how far off its middle, and how far off the floor.
const SIZE_SLACK: float = 0.05
const PLACE_M: float = 0.03
const FLOOR_M: float = 0.003
## What others find by name, and what each still has to be.
const NAMED: Dictionary[String, String] = {
	"SentinelTank/TankModel": "Node3D", "SentinelTank/StatusLED": "GeometryInstance3D", "SentinelTank/HeatLamp": "OmniLight3D",
	"SentinelTank/SentinelClick": "Area3D", "HumidityGeneratorModel/Inspect": "Area3D",
	"SilkSpoolModel/Inspect": "Area3D", "MisterKitModel/Inspect": "Area3D",
}


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Runs `check` in a settled dome, its models read from `folder`; puts back the folder and the
## player's settings file.
func _in_dome(folder: String, check: Callable) -> String:
	var held: Array = [DomePropArt.folder, GameSettings.path]
	GameSettings.path = "user://test_dome_leftovers.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	DomePropArt.folder = folder
	var robot: Dictionary = RobotArt._read(DomePropArt.HUMID)
	if folder == NOWHERE:
		RobotArt._parts[DomePropArt.HUMID] = {}  # the humidity robot's model has a path of its own
	var dome: Node = DOME.instantiate()
	_tree().root.add_child(dome)
	for i: int in 3:
		await _tree().process_frame
	var problem: String = await check.call(dome)
	_tree().root.remove_child(dome)
	dome.free()
	Clickable.hovered = null
	DirAccess.remove_absolute(GameSettings.path)
	DomePropArt.folder = held[0]
	if folder == NOWHERE:
		RobotArt._parts[DomePropArt.HUMID] = robot
	GameSettings.path = held[1]
	GameSettings.reset()
	return problem


## The box around everything under `home` that is drawn, or everything that isn't.
func _box(home: Node, drawn: bool) -> AABB:
	var box := AABB()
	for node: Node in home.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		if (piece.layers != 0) == drawn:
			var one: AABB = piece.global_transform * piece.get_aabb()
			box = one if box.size == Vector3.ZERO else box.merge(one)
	return box


func _same_place(what: String, now: AABB, was: AABB) -> String:
	if was.size == Vector3.ZERO or now.size == Vector3.ZERO:
		return "%s has no old build, or no new one." % what
	for axis: int in 3:
		if absf(now.size[axis] - was.size[axis]) > was.size[axis] * SIZE_SLACK + 0.001 or absf(now.get_center()[axis] - was.get_center()[axis]) > PLACE_M:
			return "%s is %s, and the old one was %s." % [what, now, was]
	if absf(now.position.y - was.position.y) > FLOOR_M:
		return "%s stands at %.3f m, not at %.3f m." % [what, now.position.y, was.position.y]
	return ""


func _triangles(home: Node) -> int:
	var count: int = 0
	for node: Node in home.find_children("*", "MeshInstance3D", true, false):
		count += (node as MeshInstance3D).mesh.get_faces().size() / 3
	return count


## The old build is drawn, whole, with nothing hung on it.
func _boxes_stay(dome: Node, slots: Array) -> String:
	for path: String in slots:
		var slot: Node = dome.get_node(path)
		if slot.get_node_or_null("Art") != null:
			return "%s has art on it." % path
		var pieces: Array[Node] = slot.find_children("*", "MeshInstance3D", true, false)
		if pieces.is_empty():
			return "%s has nothing to draw." % path
		for piece: Node in pieces:
			if (piece as MeshInstance3D).layers == 0:
				return "%s is not drawn, and nothing stands in for it." % dome.get_path_to(piece)
	return ""


func test_the_props_stand_in_for_the_old_boxes() -> String:
	return await _in_dome(DomePropArt.folder, func(dome: Node) -> String:
		for path: String in PROPS:
			var id: String = PROPS[path]
			var art := dome.get_node_or_null(path + "/Art") as MeshInstance3D
			if art == null or art.mesh != DomePropArt.mesh(id) or art.layers == 0:
				return "%s is not on %s." % [id, path]
			if art.is_processing() or art.get_script() != null:
				return "%s works every frame, and it never moves." % id
			var triangles: int = art.mesh.get_faces().size() / 3 + _triangles(art)
			var bytes: int = FileAccess.get_file_as_bytes(DomePropArt.folder + "prop_%s.glb" % id).size()
			if triangles < 1500 or triangles > MOST_PROP_TRIANGLES or bytes > MOST_PROP_BYTES:
				return "%s has %d triangles in %d bytes." % [id, triangles, bytes]
			var problem: String = _same_place(id, _box(dome.get_node(path), true), _box(dome.get_node(path), false))
			if problem != "":
				return problem
		return "")


func test_the_humidity_generator_is_a_robot() -> String:
	return await _in_dome(DomePropArt.folder, func(dome: Node) -> String:
		var art: Node = dome.get_node_or_null(ROBOT + "/Art")
		if art == null:
			return "The old cabinet is still there."
		var eyes := art.get_node_or_null("Eyes") as MeshInstance3D
		var shut := art.get_node_or_null("EyesShut") as MeshInstance3D
		if eyes == null or not eyes.visible or shut == null or shut.visible:
			return "Its eyes should be open."
		# Its face looks into the room, as the old screen did, and not at the wall.
		var middle: Vector3 = _box(art, true).get_center()
		if (eyes.global_transform * eyes.get_aabb()).get_center().z <= middle.z:
			return "It looks at the wall."
		var led := (art.get_node("Led") as MeshInstance3D).material_override as StandardMaterial3D
		var body := (art.get_node("Body") as MeshInstance3D).material_override as StandardMaterial3D
		if led.albedo_color != DomePropArt.HUMID_LAMP or body.albedo_color != DomePropArt.HUMID_PAINT:
			return "Its standby lamp or its panels have the wrong color."
		for node: Node in [art] + art.get_children():
			if node.is_processing() or node.get_script() != null:
				return "%s works every frame, and it never moves." % node.name
		if _triangles(art) > MOST_ROBOT_TRIANGLES:
			return "It has %d triangles." % _triangles(art)
		return _same_place("The humidity robot", _box(art, true), _box(dome.get_node(ROBOT), false)))


func test_clicks_lights_and_names_are_kept() -> String:
	var said: Array[Dictionary] = []
	for folder: String in [DomePropArt.folder, NOWHERE]:
		var problem: String = await _in_dome(folder, func(dome: Node) -> String:
			if (dome.get_node(ROBOT).get_node_or_null("Art") == null) != (folder == NOWHERE):
				return "The humidity robot has the wrong body (models from %s)." % folder
			var found: Dictionary = {}
			for path: String in NAMED:
				var node := dome.get_node_or_null(path) as Node3D
				if node == null or not node.is_class(NAMED[path]):
					return "%s is gone, or is no longer a %s (models from %s)." % [path, NAMED[path], folder]
				var click := node as Clickable
				found[path] = [node.global_position.snapped(Vector3.ONE * 0.01), node.visible, click.hint if click != null else ""]
			for part: String in ["glass", "substrate"]:
				if dome.get_node("SentinelTank/TankModel").find_child(part, true, false) == null:
					return "The tank has lost its %s, which the spider's care asks for." % part
			said.append(found)
			return "")
		if problem != "":
			return problem
	return "" if said[0] == said[1] else "The art changes them: %s with it, %s without." % [said[0], said[1]]


func test_the_status_light_sits_on_its_socket() -> String:
	return await _in_dome(DomePropArt.folder, func(dome: Node) -> String:
		var light := dome.get_node("SentinelTank/StatusLED") as Node3D
		var tank := dome.get_node("SentinelTank/TankModel").find_child("frame", true, false) as MeshInstance3D
		var at: Vector3 = tank.global_transform.affine_inverse() * light.global_position
		var faces: PackedVector3Array = tank.mesh.get_faces()
		var front: float = -INF
		for i: int in range(0, faces.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(at.x, at.y, 99.0), Vector3.FORWARD, faces[i], faces[i + 1], faces[i + 2])
			if hit is Vector3:
				front = maxf(front, (hit as Vector3).z)
		# In the olive plate's ring, and it shows.
		var half: float = (light as CSGSphere3D).radius / tank.global_transform.basis.get_scale().z
		if absf(at.z - front) > 0.1 or at.z + half < front + 0.05:
			return "The status light is at %s, %s big, and the frame there ends at %s." % [at, half, front]
		return "")


## Up close, the lens looks in through the glass: that goes, and the soil, the tunnel, the
## plants and the frame stay around her.
func test_the_close_view_only_takes_the_tanks_glass_away() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		GameState.catch_species("cobalt_sentinel")
		return await _in_dome(DomePropArt.folder, func(dome: Node) -> String:
			dome._sentinel_click.activate()
			for i: int in 3:
				await _tree().process_frame
				dome.closeup.advance(10.0)
			if dome.closeup.tank_shown() == null:
				return "The view never came close."
			var home: Node = dome.get_node("SentinelTank/TankModel")
			for part: String in ["substrate", "hide", "plants", "decor", "glass"]:
				var piece := home.find_child(part, true, false) as MeshInstance3D
				if piece == null:
					return "The tank has no %s of its own." % part
				if part != "glass" and piece.transparency != 0.0:
					return "The tank's %s is gone from the close view." % part
			if (home.find_child("glass", true, false) as MeshInstance3D).transparency != 1.0:
				return "The glass stays in front of the lens."
			return ""))


func test_missing_models_keep_the_boxes() -> String:
	var problem: String = await _in_dome(NOWHERE, _boxes_stay.bind(PROPS.keys() + [ROBOT]))
	if problem != "":
		return problem
	# The robot's file is there, and is no model.
	var parts: Dictionary = RobotArt._read(DomePropArt.HUMID)
	return await _with_file_as(RobotArt.PATH % DomePropArt.HUMID, BoxMesh.new(), func() -> String:
		RobotArt._parts.erase(DomePropArt.HUMID)
		var said: String = await _in_dome(DomePropArt.folder, _only_this_stays.bind(ROBOT))
		RobotArt._parts[DomePropArt.HUMID] = parts
		return said)


## Runs `check` while the game finds `file` at `path`, and puts the true file back.
func _with_file_as(path: String, file: Resource, check: Callable) -> String:
	var whole: Resource = load(path)
	file.take_over_path(path)
	var problem: String = await check.call()
	whole.take_over_path(path)
	return problem


## The old build is drawn at `path`, and its neighbors have their art.
func _only_this_stays(dome: Node, path: String) -> String:
	for other: String in PROPS.keys() + [ROBOT]:
		if other != path and dome.get_node_or_null(other + "/Art") == null:
			return "%s lost its art along with %s." % [other, path]
	return _boxes_stay(dome, [path])


func test_one_missing_model_costs_only_its_own_piece() -> String:
	for path: String in PROPS:
		var file: String = DomePropArt.folder + "prop_%s.glb" % PROPS[path]
		if DomePropArt.mesh(PROPS[path]) == null:
			return "%s can't be read." % file
		var parts: Dictionary = DomePropArt._read_parts[file]
		DomePropArt._read_parts[file] = {}
		var problem: String = await _in_dome(DomePropArt.folder, _only_this_stays.bind(path))
		DomePropArt._read_parts[file] = parts
		if problem != "":
			return "Without prop_%s: %s" % [PROPS[path], problem]
	return ""


## A model that reads, but without the part that is asked for.
func test_a_model_without_its_part_keeps_the_boxes() -> String:
	var folder: String = "res://partless/"
	var other: Dictionary = {"lid": BoxMesh.new()}
	for id: String in PROPS.values() + ["terrarium_bench", "calibration_bench", "chamber_cart", "tank_stand", "airlock"]:
		DomePropArt._read_parts[folder + "prop_%s.glb" % id] = other
	# Lamps with a shade and no cable.
	DomePropArt._read_parts[folder + "prop_dome_lamp.glb"] = {"body": BoxMesh.new()}
	var whole: Dictionary = RobotArt._read(DomePropArt.HUMID)
	var problem: String = ""
	for part: String in NEEDED:
		var lacking: Dictionary = whole.duplicate()
		lacking.erase(part)
		RobotArt._parts[DomePropArt.HUMID] = lacking
		problem = await _in_dome(folder, _boxes_stay.bind([ROBOT]))
		if problem != "":
			problem = "Without %s: %s" % [part, problem]
			break
	RobotArt._parts[DomePropArt.HUMID] = whole
	if problem == "":
		problem = await _in_dome(folder, func(dome: Node) -> String:
			var room: Node = dome.get_node("Room/RoomModel")
			for part: String in ["airlock", "emit_airlock_ring", "lamps", "emit_lamps"]:
				if (room.find_child(part, true, false) as GeometryInstance3D).layers == 0:
					return "The room stopped drawing its own %s for a model that lacks a part." % part
			if (dome.get_node("SentinelStand") as GeometryInstance3D).layers == 0:
				return "The tank's stand is gone."
			return _boxes_stay(dome, PROPS.keys() + ["LeftBenchModel", "RightBenchModel", "EnvChamberCartModel"]))
	for path: String in DomePropArt._read_parts.keys():
		if path.begins_with(folder):
			DomePropArt._read_parts.erase(path)
	return problem


## Runs `check` on a painting robot.
func _with_painter(file: String, check: Callable) -> String:
	var spot := Node3D.new()
	_tree().root.add_child(spot)
	var problem: String = check.call(spot, MaybeRoom.painter(spot, file))
	spot.free()
	return problem


func test_the_painter_has_the_new_robots_face() -> String:
	return _with_painter("maybe_robot", func(spot: Node3D, model: Node3D) -> String:
		var eyes := model.find_child("Eyes", true, false) as MeshInstance3D
		var shut := model.find_child("EyesShut", true, false) as MeshInstance3D
		if eyes == null or not eyes.visible or shut == null or shut.visible:
			return "Its eyes should be open."
		# Two eyes: lit points well to the left and well to the right, none on one big middle lens.
		var sides := Vector2i.ZERO
		var wide: float = eyes.get_aabb().size.x
		var middle: float = eyes.get_aabb().get_center().x
		for point: Vector3 in eyes.mesh.get_faces():
			if point.x < middle - wide * 0.2:
				sides.x += 1
			elif point.x > middle + wide * 0.2:
				sides.y += 1
		if mini(sides.x, sides.y) == 0 or maxi(sides.x, sides.y) > mini(sides.x, sides.y) * 2:
			return "Its eyes are not a pair: %s." % sides
		if _triangles(model) > MOST_ROBOT_TRIANGLES:
			return "It has %d triangles." % _triangles(model)
		var surfaces: int = 0
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			surfaces += (node as MeshInstance3D).mesh.get_surface_count()
		if surfaces > MOST_ROBOT_SURFACES:
			return "It has %d surfaces." % surfaces
		# The older one, beside it, for its size.
		var old := (load(OLD_PAINTER) as PackedScene).instantiate() as Node3D
		old.scale = Vector3.ONE * PAINTER_SCALE
		var beside := Node3D.new()
		spot.add_child(beside)
		beside.add_child(old)
		return _same_place("The painter", _box(model, true), _box(old, true)))


## The painter's model without one of its parts.
func _painter_without(part: String) -> PackedScene:
	var model: Node = (load(NEW_PAINTER) as PackedScene).instantiate()
	var gone: Node = model.find_child(part, true, false)
	gone.get_parent().remove_child(gone)
	gone.free()
	var scene := PackedScene.new()
	scene.pack(model)
	model.free()
	return scene


func test_a_painter_without_its_parts_is_the_older_one() -> String:
	# The curlyhair has a new model and an old one, and none of a robot's parts.
	var problem: String = _with_painter("curlyhair", func(spot: Node3D, model: Node3D) -> String:
		if model == null or spot.get_child_count() != 1 or spot.get_child(0) != model:
			return "Something else than one model is left."
		if model.scene_file_path != "res://assets/voxels/curlyhair.glb":
			return "%s stands in for it." % model.scene_file_path
		return "")
	if problem != "":
		return problem
	var sizes: Array[AABB] = []
	problem = _with_painter("maybe_robot", func(_spot: Node3D, model: Node3D) -> String:
		sizes.append(_box(model, true))
		return "" if model.scene_file_path != OLD_PAINTER else "The older painter is there though the new one is whole.")
	if problem != "":
		return problem
	for part: String in NEEDED:
		problem = await _with_file_as(NEW_PAINTER, _painter_without(part), func() -> String:
			return _with_painter("maybe_robot", func(spot: Node3D, model: Node3D) -> String:
				if spot.get_child_count() != 1 or spot.get_child(0) != model:
					return "Something else than one model is left."
				if model.scene_file_path != OLD_PAINTER:
					return "The older painter doesn't stand in."
				return _same_place("The older painter", _box(model, true), sizes[0])))
		if problem != "":
			return "Without %s: %s" % [part, problem]
	return ""


## A file that is there, and is no model: the room builds a simple robot.
func test_a_painter_that_cannot_be_read_is_still_in_its_place() -> String:
	return await _with_file_as(NEW_PAINTER, BoxMesh.new(), func() -> String:
		var problem: String = _with_painter("maybe_robot", func(spot: Node3D, model: Node3D) -> String:
			return "" if model == null and spot.get_child_count() == 0 else "Something is left of it.")
		if problem != "":
			return problem
		return _in_the_maybe(func(room: MaybeRoom) -> String:
			var body: AABB = _box(room.get_node("MuralRobot"), true)
			return "" if body.size.y > 1.0 and body.size.y < 2.0 else "The robot at the wall is %s." % body))


func test_the_painter_blinks_but_not_with_reduced_effects() -> String:
	return _in_the_maybe(_still)


## Runs `check` on the painter's room, and puts back what the visit changed.
func _in_the_maybe(check: Callable) -> String:
	var held: Array = [GameSettings.path, WalkAreaScene.area_id, WalkAreaScene.arrive_cell, ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from, GameState.maybe_state]
	GameSettings.path = "user://test_dome_leftovers.cfg"
	GameSettings.reset()
	GameState.maybe_state = MaybeCase.clean()
	WalkAreaScene.begin(MaybeShed.ID, Transform3D(Basis(), Vector3(MaybeShed.PARK_AT.x, 0, MaybeShed.PARK_AT.y)))
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	_tree().root.add_child(scene)
	var problem: String = check.call(scene.find_child("MaybeRoom", true, false) as MaybeRoom)
	scene.free()
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = held[0]
	GameSettings.reset()
	WalkAreaScene.area_id = held[1]
	WalkAreaScene.arrive_cell = held[2]
	ZoneDepth.arrive_at = held[3]
	ZoneDepth.arrive_pending = held[4]
	ZoneDepth.arrive_from = held[5]
	GameState.maybe_state = held[6]
	return problem


func _still(room: MaybeRoom) -> String:
	if room._painter == null or not room.get_node("MuralRobot").is_ancestor_of(room._painter):
		return "The painter is not in its place."
	var eyes := room._painter.find_child("Eyes", true, false) as MeshInstance3D
	GameSettings.set_reduced_effects(false)
	room._painter_s = 0.0
	room._process(CastArt.BLINK_EVERY_S - CastArt.BLINK_S / 2.0)
	if eyes.visible:
		return "It never blinks."
	GameSettings.set_reduced_effects(true)
	room._painter_s = 0.0
	room._process(CastArt.BLINK_EVERY_S - CastArt.BLINK_S / 2.0)
	return "" if eyes.visible else "It blinks with reduced effects on."
