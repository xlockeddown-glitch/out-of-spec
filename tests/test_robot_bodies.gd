extends RefCounted
## Slice 494: in the cute look each of the farm's robots has a modelled body of its own that
## takes the player's paint; the classic look keeps its boxes. The models are read the same in both
## looks, so all but the tests of what a place draws check them in both.

const MAX_TRIANGLES: int = 30000
const MAX_SURFACES: int = 30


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
	if problem == "" and (prop.get_node_or_null("Eyes") != null) != CuteLook.enabled():
		problem = "Phobos should show the modelled heap in the cute look only."
	if problem == "" and not prop.find_children("*", "CollisionObject3D", true, false).is_empty():
		problem = "The heap on Phobos should not be solid."
	prop.free()
	return problem


func test_a_missing_model_leaves_the_boxes() -> String:
	if RobotArt.available("no_such_robot"):
		return "A model that is not there should not be drawn."
	for id: String in RobotArt.KINDS + [RobotArt.PARTS]:
		if RobotArt.available(id) != CuteLook.enabled():
			return "The %s model should be drawn in the cute look only." % id
	return ""
