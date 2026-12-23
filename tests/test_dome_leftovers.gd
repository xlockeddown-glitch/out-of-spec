extends RefCounted
## Slice 501: the last boxes among the modelled things. In the dome, the Sentinel's tank, the humidity
## generator (a robot now, a cousin of the farm's) and two tools on the long bench; in The Maybe, the
## painting robot. A model that is missing, or lacks a part, leaves the old build drawn.

const StateHelper = preload("res://tests/test_planboard_kestrel_ui.gd")
const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")
const ROBOT: String = "HumidityGeneratorModel"
const CLASSIC_PAINTER: String = "res://assets/voxels/maybe_robot.glb"
## Slot in the dome -> the model hung on it.
const PROPS: Dictionary[String, String] = {
	"SentinelTank/TankModel": "sentinel_crib", "SilkSpoolModel": "silk_winder", "MisterKitModel": "mister_kit",
}
const MOST_PROP_TRIANGLES: int = 8000
const MOST_PROP_BYTES: int = 250 * 1024
const MOST_ROBOT_TRIANGLES: int = 30000
const MOST_ROBOT_SURFACES: int = 30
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


## Runs `check` in a settled dome in the given look, its models read from `folder`; puts back the
## look, the folder and the player's settings file.
func _in_dome(cute: int, folder: String, check: Callable) -> String:
	var held: Array = [CuteLook._forced, DomePropArt.folder, GameSettings.path]
	GameSettings.path = "user://test_dome_leftovers.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	CuteLook._forced = cute
	DomePropArt.folder = folder
	var dome: Node = DOME.instantiate()
	_tree().root.add_child(dome)
	for i: int in 3:
		await _tree().process_frame
	var problem: String = await check.call(dome)
	_tree().root.remove_child(dome)
	dome.free()
	Clickable.hovered = null
	DirAccess.remove_absolute(GameSettings.path)
	CuteLook._forced = held[0]
	DomePropArt.folder = held[1]
	GameSettings.path = held[2]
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
	return await _in_dome(1, DomePropArt.folder, func(dome: Node) -> String:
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
	return await _in_dome(1, DomePropArt.folder, func(dome: Node) -> String:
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
	for cute: int in [0, 1]:
		var problem: String = await _in_dome(cute, DomePropArt.folder, func(dome: Node) -> String:
			var found: Dictionary = {}
			for path: String in NAMED:
				var node := dome.get_node_or_null(path) as Node3D
				if node == null or not node.is_class(NAMED[path]):
					return "%s is gone, or is no longer a %s (cute look %d)." % [path, NAMED[path], cute]
				var click := node as Clickable
				found[path] = [node.global_position.snapped(Vector3.ONE * 0.01), node.visible, click.hint if click != null else ""]
			for part: String in ["glass", "prop"]:
				if dome.get_node("SentinelTank/TankModel").find_child(part, true, false) == null:
					return "The tank has lost its old %s, which the spider's care asks for." % part
			said.append(found)
			return "")
		if problem != "":
			return problem
	return "" if said[0] == said[1] else "The two looks differ: %s and %s." % [said[0], said[1]]


func test_the_status_light_sits_on_its_socket() -> String:
	return await _in_dome(1, DomePropArt.folder, func(dome: Node) -> String:
		var light := dome.get_node("SentinelTank/StatusLED") as Node3D
		var tank := dome.get_node("SentinelTank/TankModel/Art") as MeshInstance3D
		var at: Vector3 = tank.global_transform.affine_inverse() * light.global_position
		var box: AABB = tank.get_aabb()
		# Past the front, so it shows, and near enough to touch.
		if at.z < box.end.z - 0.02 or at.z > box.end.z + 0.03 or at.x > box.end.x or at.y < 0.0:
			return "The status light is at %s of a tank that is %s." % [at, box]
		return "")


## Up close, the lens looks in through the glass: that goes, and the ground, the painted back, the
## hide and the moss stay behind her.
func test_the_close_view_only_takes_the_tanks_glass_away() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		GameState.catch_species("cobalt_sentinel")
		return await _in_dome(1, DomePropArt.folder, func(dome: Node) -> String:
			dome._sentinel_click.activate()
			for i: int in 3:
				await _tree().process_frame
				dome.closeup.advance(10.0)
			if dome.closeup.tank_shown() == null:
				return "The view never came close."
			var art := dome.get_node("SentinelTank/TankModel/Art") as MeshInstance3D
			var pieces: Array[Node] = [art]
			pieces.append_array(art.get_children())
			for node: Node in pieces:
				var piece := node as MeshInstance3D
				if piece.name != &"Glass" and piece.transparency != 0.0:
					return "The tank's %s is gone from the close view." % piece.name
			for part: String in ["Bed", "Back", "Glass"]:
				if art.get_node_or_null(part) == null:
					return "The tank has no %s of its own." % part
			if (art.get_node("Glass") as MeshInstance3D).transparency != 1.0:
				return "The glass stays in front of the lens."
			return ""))


func test_the_classic_look_and_missing_models_keep_the_boxes() -> String:
	var problem: String = await _in_dome(0, DomePropArt.folder, _boxes_stay.bind(PROPS.keys() + [ROBOT]))
	if problem != "":
		return "Classic look: " + problem
	return await _in_dome(1, "res://nowhere/", _boxes_stay.bind(PROPS.keys()))


## A model that reads, but without the part that is asked for.
func test_a_model_without_its_part_keeps_the_boxes() -> String:
	var folder: String = "res://partless/"
	var other: Dictionary = {"lid": BoxMesh.new()}
	for id: String in PROPS.values() + ["terrarium_bench", "calibration_bench", "chamber_cart", "tank_stand", "airlock"]:
		DomePropArt._read_parts[folder + "prop_%s.glb" % id] = other
	# A tank with a stand, and no glass.
	DomePropArt._read_parts[folder + "prop_sentinel_crib.glb"] = {"body": BoxMesh.new(), "bed": BoxMesh.new(), "back": BoxMesh.new()}
	# Lamps with a shade and no cable.
	DomePropArt._read_parts[folder + "prop_dome_lamp.glb"] = {"body": BoxMesh.new()}
	var whole: Dictionary = RobotArt._read(DomePropArt.HUMID)
	var problem: String = ""
	for part: String in RobotArt.NEEDED:
		var lacking: Dictionary = whole.duplicate()
		lacking.erase(part)
		RobotArt._parts[DomePropArt.HUMID] = lacking
		problem = await _in_dome(1, folder, _boxes_stay.bind([ROBOT]))
		if problem != "":
			problem = "Without %s: %s" % [part, problem]
			break
	RobotArt._parts[DomePropArt.HUMID] = whole
	if problem == "":
		problem = await _in_dome(1, folder, func(dome: Node) -> String:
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


## Runs `check` on a painting robot in the given look.
func _with_painter(cute: int, file: String, check: Callable) -> String:
	var held: int = CuteLook._forced
	CuteLook._forced = cute
	var spot := Node3D.new()
	_tree().root.add_child(spot)
	var problem: String = check.call(spot, MaybeRoom.painter(spot, file))
	spot.free()
	CuteLook._forced = held
	return problem


func test_the_painter_has_the_new_robots_face() -> String:
	return _with_painter(1, "maybe_robot", func(spot: Node3D, model: Node3D) -> String:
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
		# The classic one, beside it, for its size.
		var old := (load(CLASSIC_PAINTER) as PackedScene).instantiate() as Node3D
		old.scale = Vector3.ONE * MaybeRoom.PAINTER_VOXEL_M
		var beside := Node3D.new()
		spot.add_child(beside)
		beside.add_child(old)
		return _same_place("The painter", _box(model, true), _box(old, true)))


func test_a_painter_without_its_parts_is_the_classic_one() -> String:
	# A boulder has a model in both looks, and none of a robot's parts.
	var problem: String = _with_painter(1, "boulder_a", func(spot: Node3D, model: Node3D) -> String:
		if model == null or spot.get_child_count() != 1 or spot.get_child(0) != model:
			return "Something else than one model is left."
		if model.scene_file_path != "res://assets/voxels/boulder_a.glb":
			return "%s stands in for it." % model.scene_file_path
		return "")
	if problem != "":
		return problem
	return _with_painter(0, "maybe_robot", func(_spot: Node3D, model: Node3D) -> String:
		return "" if model.scene_file_path == CLASSIC_PAINTER else "The classic look has %s." % model.scene_file_path)


func test_the_painter_blinks_but_not_with_reduced_effects() -> String:
	var held: Array = [CuteLook._forced, GameSettings.path, WalkAreaScene.area_id, WalkAreaScene.arrive_cell, ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from, GameState.maybe_state]
	GameSettings.path = "user://test_dome_leftovers.cfg"
	GameSettings.reset()
	CuteLook._forced = 1
	GameState.maybe_state = MaybeCase.clean()
	WalkAreaScene.begin(MaybeShed.ID, Transform3D(Basis(), Vector3(MaybeShed.PARK_AT.x, 0, MaybeShed.PARK_AT.y)))
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	_tree().root.add_child(scene)
	var problem: String = _still(scene.find_child("MaybeRoom", true, false) as MaybeRoom)
	scene.free()
	DirAccess.remove_absolute(GameSettings.path)
	CuteLook._forced = held[0]
	GameSettings.path = held[1]
	GameSettings.reset()
	WalkAreaScene.area_id = held[2]
	WalkAreaScene.arrive_cell = held[3]
	ZoneDepth.arrive_at = held[4]
	ZoneDepth.arrive_pending = held[5]
	ZoneDepth.arrive_from = held[6]
	GameState.maybe_state = held[7]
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
