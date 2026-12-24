extends RefCounted
## Slice 494: each of the farm's robots has a modelled body of its own that takes the player's
## paint. One whose model is missing, or lacks a part, stands there as painted boxes.

const StateHelper = preload("res://tests/test_planboard_kestrel_ui.gd")

const MAX_TRIANGLES: int = 30000
const MAX_SURFACES: int = 30
## What a robot is nothing without; the game's own list has to agree.
const NEEDED: Array[String] = ["robot__Body", "robot__Frame", "robot__Lamp", "eyes"]


func _cost(node: Node) -> Vector2i:
	var cost := Vector2i.ZERO
	for piece: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (piece as MeshInstance3D).mesh
		cost += Vector2i(mesh.get_faces().size() / 3, mesh.get_surface_count())
	return cost


func test_each_robot_has_a_body_of_its_own() -> String:
	var meshes: Array[Mesh] = []
	for number: int in range(1, 5):
		var unit := Node3D.new()
		var kind: String = RobotArt.kind_of("TR-%d" % number, false)
		RobotArt.build(unit, kind, ScopeTheme.TEAL, ScopeTheme.AMBER, number == 4)
		var body := unit.get_node_or_null("Body") as MeshInstance3D
		var led := unit.get_node_or_null("Led") as MeshInstance3D
		var cost: Vector2i = _cost(unit)
		var problem: String = ""
		if body == null or led == null or unit.get_node_or_null("Frame") == null:
			problem = "has no Body, Led or Frame"
		elif body.mesh in meshes:
			problem = "shares another robot's body"
		elif (body.material_override as StandardMaterial3D).albedo_color != ScopeTheme.TEAL:
			problem = "does not take the paint"
		elif (led.material_override as StandardMaterial3D).albedo_color != ScopeTheme.AMBER:
			problem = "does not light its lamp"
		elif cost.x > MAX_TRIANGLES or cost.y > MAX_SURFACES:
			problem = "costs %s" % cost
		elif (unit.get_node_or_null("Badge") != null) != (number == 4):
			problem = "is wrong about the badge"
		elif not (unit.get_node("Eyes") as MeshInstance3D).visible or (unit.get_node("EyesShut") as MeshInstance3D).visible:
			problem = "does not start with its eyes open"
		if body != null:
			meshes.append(body.mesh)
		unit.free()
		if problem != "":
			return "TR-%d (%s) %s." % [number, kind, problem]
	return ""


func test_the_badge_goes_with_the_clerk() -> String:
	if RobotArt.kind_of("TR-2", true) != "clerk" or RobotArt.kind_of("TR-4", false) != "clerk":
		return "The badge's bearer should have the clerk's body."
	if RobotArt.kind_of("TR-5", false) != RobotArt.kind_of("TR-1", false):
		return "A fifth robot should start the bodies over."
	return ""


func test_a_robot_blinks_and_opens_its_eyes_again() -> String:
	var unit := Node3D.new()
	RobotArt.build(unit, "water", Color.WHITE, Color.WHITE, false)
	var shut := unit.get_node("EyesShut") as MeshInstance3D
	RobotArt.blink(unit, CastArt.BLINK_EVERY_S - CastArt.BLINK_S * 0.5)
	var closed: bool = shut.visible
	RobotArt.blink(unit, 1.0)
	var opened: bool = not shut.visible
	unit.free()
	return "" if closed and opened else "The eyes should shut for a moment, then open."


func test_the_heap_of_parts() -> String:
	var node := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	RobotArt.add_parts(node)
	var cost: Vector2i = _cost(node)
	var problem: String = PropBounds.heap_problem(node, Vector3.ZERO)
	node.free()
	if problem != "":
		return problem
	return "" if cost.x > 0 and cost.x <= MAX_TRIANGLES and cost.y <= MAX_SURFACES else "The heap costs %s." % cost


func test_the_heap_lies_on_the_station_deck() -> String:
	var at := Vector3(3.0, 0.0, -5.0)
	var prop: Node3D = PhobosDeep.find_prop("f1", "robot_parts", at)
	(Engine.get_main_loop() as SceneTree).root.add_child(prop)
	var problem: String = PropBounds.heap_problem(prop, at)
	if problem == "" and prop.get_node_or_null("Eyes") == null:
		problem = "Phobos should show the modelled heap."
	if problem == "" and not prop.find_children("*", "CollisionObject3D", true, false).is_empty():
		problem = "The heap on Phobos should not be solid."
	prop.free()
	return problem


func test_a_missing_model_leaves_the_boxes() -> String:
	if RobotArt.available("no_such_robot"):
		return "A model that is not there should not be drawn."
	for id: String in RobotArt.KINDS + [RobotArt.PARTS]:
		if not RobotArt.available(id):
			return "The %s model should be drawn." % id
	return ""


## What `check` makes of five robots at their stand: the second and third painted, the first ready,
## the fourth with the badge. Everything is put back after.
func _at_the_stand(check: Callable) -> String:
	return await StateHelper.new()._with_state(func() -> String:
		GameState.robots.clear()
		for number: int in range(1, 6):
			var id: String = "TR-%d" % number
			GameState.robots[id] = {"frame": "trellis", "name": id, "state": "released" if number == 1 else "assembling", "done_day": 999, "ordered_by": "guest_2" if number == 2 else "player_1"}
		GameState.robots["TR-2"]["paint"] = "terra"
		GameState.robots["TR-3"]["paint"] = "teal"
		GameState.credential_state["robot"] = "TR-4"
		var stand := RobotStand.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(stand)
		var problem: String = check.call(stand)
		stand.free()
		return problem)


## One robot at the stand, modelled or in boxes: its own paint, lamp, badge and plate, all once.
func _robot_problem(unit: Node3D, modelled: bool) -> String:
	var id: String = String(unit.name).trim_prefix("Robot_")
	var names: Array[String] = ["Body", "Led"]
	names.append_array(["Frame", "Eyes", "EyesShut"] if modelled else ["Mast"])
	if id == "TR-4":
		names.append("Badge")
	names.append("Nameplate")
	var found: Array[String] = []
	for node: Node in unit.get_children():
		found.append(String(node.name))
	names.sort()
	found.sort()
	if found != names:
		return "%s is made of %s, not %s." % [id, found, names]
	if ((unit.get_node("Body") as MeshInstance3D).mesh is BoxMesh) == modelled:
		return "%s has the wrong kind of body." % id
	var paint := (unit.get_node("Body") as MeshInstance3D).material_override as StandardMaterial3D
	if paint.albedo_color != Cosmetics.robot_paint_color(GameState.robot_paint(id)):
		return "%s lost its paint." % id
	var lamp := (unit.get_node("Led") as MeshInstance3D).material_override as StandardMaterial3D
	if lamp.albedo_color != (ScopeTheme.TEAL if id == "TR-1" else ScopeTheme.AMBER):
		return "%s has the wrong lamp." % id
	return ""


func test_every_robot_at_the_stand_is_whole() -> String:
	return await _at_the_stand(func(stand: RobotStand) -> String:
		if stand.get_child_count() != 5:
			return "%d robots stand there, not 5." % stand.get_child_count()
		for unit: Node in stand.get_children():
			var problem: String = _robot_problem(unit as Node3D, true)
			if problem != "":
				return problem
			if not (unit.get_node("Eyes") as MeshInstance3D).visible:
				return "%s has its eyes shut." % unit.name
		return "")


## The robots of this kind are boxes, and all the others are modelled.
func _only_boxes(stand: RobotStand, kind: String) -> String:
	for unit: Node in stand.get_children():
		var id: String = String(unit.name).trim_prefix("Robot_")
		var problem: String = _robot_problem(unit as Node3D, RobotArt.kind_of(id, id == "TR-4") != kind)
		if problem != "":
			return problem
	stand._process(0.0)
	return "" if stand.get_child_count() == 5 else "%d robots stand there, not 5." % stand.get_child_count()


func test_a_robot_that_lacks_a_part_stands_there_in_boxes() -> String:
	for kind: String in RobotArt.KINDS:
		var whole: Dictionary = RobotArt._read(kind)
		for part: String in NEEDED:
			var lacking: Dictionary = whole.duplicate()
			lacking.erase(part)
			RobotArt._parts[kind] = lacking
			var problem: String = await _at_the_stand(_only_boxes.bind(kind))
			RobotArt._parts[kind] = whole
			if problem != "":
				return "The %s robot without %s: %s" % [kind, part, problem]
	return ""


## Files that are there, and are no models.
func test_a_model_that_cannot_be_read_leaves_the_boxes() -> String:
	for id: String in RobotArt.KINDS + [RobotArt.PARTS]:
		var parts: Dictionary = RobotArt._read(id)
		var file: Resource = load(RobotArt.PATH % id)
		var broken := BoxMesh.new()
		broken.take_over_path(RobotArt.PATH % id)
		RobotArt._parts.erase(id)
		var problem: String = "It counts as there to draw." if RobotArt.available(id) else ""
		if problem == "" and id != RobotArt.PARTS:
			problem = await _at_the_stand(_only_boxes.bind(id))
		elif problem == "":
			var prop: Node3D = PhobosDeep.find_prop("f1", "robot_parts", Vector3.ZERO)
			if _cost(prop).x == 0:
				problem = "Nothing lies on the deck for it."
			prop.free()
		file.take_over_path(RobotArt.PATH % id)
		RobotArt._parts[id] = parts
		if problem != "":
			return "robot_%s.glb: %s" % [id, problem]
	return ""
