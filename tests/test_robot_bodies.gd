extends RefCounted
## Slice 494: in the cute look each of the farm's robots has a modelled body of its own that
## takes the player's paint; the classic look keeps its boxes.

const MAX_TRIANGLES: int = 30000
const MAX_SURFACES: int = 30


func _cost(node: Node) -> Vector2i:
	var cost := Vector2i.ZERO
	for piece: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (piece as MeshInstance3D).mesh
		cost += Vector2i(mesh.get_faces().size() / 3, mesh.get_surface_count())
	return cost


func test_each_robot_has_a_body_of_its_own() -> String:
	if not RobotArt.enabled():
		return ""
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
	if not RobotArt.enabled():
		return ""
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
	if not RobotArt.enabled():
		return ""
	var node := Node3D.new()
	RobotArt.add_parts(node)
	var cost: Vector2i = _cost(node)
	node.free()
	return "" if cost.x > 0 and cost.x <= MAX_TRIANGLES and cost.y <= MAX_SURFACES else "The heap costs %s." % cost
