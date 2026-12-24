extends RefCounted
## Slice 515a: Taddy Marrow, the keeper of Burrow End, in either look: small and soft, her notebook
## held to her chest and her red lamp held low, standing in the free corner past the potting bench.

const Rooms: GDScript = preload("res://tests/test_burrow_bed_ui.gd")
const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const WHO: String = "taddy"
const MODEL: String = "res://assets/voxels_cute/cast_taddy.glb"
const PARTS: Array[String] = ["Torso", "Head", "Eyes", "EyesShut", "ArmL", "ArmR", "LegL", "LegR"]
const HELD: Dictionary[String, String] = {"ArmL": "NightBook", "ArmR": "NightLamp"}
const TALL := Vector2(1.55, 1.62)
const WIDEST: float = 1.2
const MOST_TRIANGLES: int = 30000
const MOST_SURFACES: int = 60
const MOST_BYTES: int = 1200000
const SPOT := Vector3(12, 0, -4)


func test_her_size_and_parts() -> String:
	var figure: NpcFigure = NpcFigure.make(WHO)
	var fault: String = _body_fault(figure)
	if fault == "" and CuteLook.enabled():
		fault = _cute_fault(figure)
	figure.free()
	return fault


func _body_fault(figure: NpcFigure) -> String:
	var box: AABB = _box(figure, figure)
	if box.end.y < TALL.x or box.end.y > TALL.y:
		return "She is %.3f m tall, not %.2f to %.2f." % [box.end.y, TALL.x, TALL.y]
	if box.size.x > WIDEST or box.size.z > WIDEST or absf(box.position.y) > 0.05:
		return "She stands badly: %s." % box
	var tag := figure.get_node(^"NameTag") as Label3D
	if tag.text != "Taddy Marrow" or tag.position.y <= box.end.y:
		return "Her tag says %s at %.2f m." % [tag.text, tag.position.y]
	var triangles: int = 0
	var surfaces: int = 0
	for node: Node in figure.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		if mesh is BoxMesh:
			return "%s is a box." % node.name
		surfaces += mesh.get_surface_count()
		triangles += mesh.get_faces().size() / 3
	if triangles > MOST_TRIANGLES or surfaces > MOST_SURFACES:
		return "%d triangles and %d surfaces are too many." % [triangles, surfaces]
	if not figure.find_children("*", "Light3D", true, false).is_empty():
		return "Her lamp glows by its material only."
	return ""


func _cute_fault(figure: NpcFigure) -> String:
	var drawn: Array[String] = []
	for mesh: Node in figure.find_children("*", "MeshInstance3D", true, false):
		drawn.append(String(mesh.name))
	for part: String in PARTS:
		if part not in drawn:
			return "No modelled part called %s." % part
	var eyes := figure.find_child("Eyes", true, false) as Node3D
	var shut := figure.find_child("EyesShut", true, false) as Node3D
	if not eyes.visible or shut.visible:
		return "Her eyes should start open."
	CastArt.blink(eyes.get_parent() as Node3D, CastArt.BLINK_EVERY_S - CastArt.BLINK_S * 0.5)
	return "" if shut.visible and not eyes.visible else "Her eyes should shut for a blink."


func test_the_model_is_for_the_cute_look_and_not_too_big() -> String:
	if CastArt.has(WHO) != CuteLook.enabled():
		return "She should have a modelled body only in the cute look."
	var file := FileAccess.open(MODEL, FileAccess.READ)
	if file == null:
		return "Her model is missing."
	return "" if file.get_length() < MOST_BYTES else "Her model is %d bytes." % file.get_length()


func test_both_hands_keep_hold() -> String:
	var figure: NpcFigure = NpcFigure.make(WHO)
	var fault: String = _hands_fault(figure)
	figure.speed_mps = WalkerModel.STEP_M
	for i: int in 6:
		figure.advance(0.3)
		if fault == "":
			fault = _hands_fault(figure)
	figure.free()
	return fault


func _hands_fault(figure: NpcFigure) -> String:
	for arm_name: String in HELD:
		var arm: Node = figure.get_node("Body/Upper/" + arm_name)
		var thing: Node = arm.get_node_or_null(HELD[arm_name])
		if thing == null:
			return "%s should hold %s." % [arm_name, HELD[arm_name]]
		var hand := AABB()
		for mesh: Node in [arm] + arm.get_children():
			if mesh is MeshInstance3D and mesh != thing:
				var one: AABB = _way(mesh, figure) * (mesh as MeshInstance3D).mesh.get_aabb()
				hand = one if hand == AABB() else hand.merge(one)
		var held: AABB = _box(thing, figure)
		if not hand.grow(0.02).intersects(held):
			return "%s has let go of %s." % [arm_name, HELD[arm_name]]
		if arm_name == "ArmL" and (held.position.y < 0.65 or held.end.y > 1.1 or held.end.z > 0.0):
			return "Her notebook should be against her chest, not at %s." % held
		if arm_name == "ArmR" and (held.end.y > 0.75 or held.position.y < 0.15 or held.position.x < 0.0):
			return "Her lamp should hang low at her right side, not at %s." % held
	return ""


func test_without_her_model_she_is_the_plain_body() -> String:
	var kept: Variant = CastArt._parts.get(WHO)
	CastArt._parts[WHO] = {} as Dictionary
	var figure: NpcFigure = NpcFigure.make(WHO)
	var fault: String = "" if not CastArt.has(WHO) else "The model should be gone for this test."
	if fault == "" and figure.find_child("EyesShut", true, false) != null:
		fault = "She still has her modelled body."
	if fault == "":
		fault = _body_fault(figure)
	if fault == "":
		fault = _hands_fault(figure)
	figure.free()
	if kept == null:
		CastArt._parts.erase(WHO)
	else:
		CastArt._parts[WHO] = kept
	return fault


func test_she_stands_in_the_free_corner() -> String:
	return await Rooms.new()._in_the_house("met", func(_world: ClaimWorld, scene: WalkAreaScene) -> String:
		var keepers: Array[Node] = scene.find_children("*", "BurrowEndKeeper", true, false)
		if keepers.size() != 1:
			return "There should be one of her, not %d." % keepers.size()
		var keeper := keepers[0] as BurrowEndKeeper
		var figure: NpcFigure = keeper.figure
		if not figure.global_position.is_equal_approx(SPOT):
			return "She stands at %s." % figure.global_position
		if not scene.area.is_solid(BurrowEndKeeper.CELL):
			return "The room must keep walkers out of her cell."
		if not keeper.find_children("*", "CollisionObject3D", true, false).is_empty():
			return "Nothing of hers should be solid or clickable."
		if (figure.get_node(^"MoodIcon") as Node3D).visible or not (figure.get_node(^"NameTag") as Label3D).visible:
			return "She has a name here, and no mood."
		var hers: AABB = figure.global_transform * _box(figure, figure)
		for station: String in ["cards", "bench"]:
			var click := scene._interactions["burrow_end:" + station][1] as Node3D
			if AABB(click.global_position - Vector3(0.8, 1.0, 0.8), Vector3(1.6, 2.0, 1.6)).intersects(hers):
				return "She is in the way of the %s." % station
		var bench: Node = scene.find_child("Bench", true, false)
		if bench == null:
			return "The bench is gone."
		if (scene.global_transform * _box(bench, scene)).intersects(hers):
			return "She stands in the bench."
		return "")


func test_she_turns_slowly_to_the_nearest_walker() -> String:
	return await Rooms.new()._in_the_house("met", func(_world: ClaimWorld, scene: WalkAreaScene) -> String:
		var keeper := scene.find_children("*", "BurrowEndKeeper", true, false)[0] as BurrowEndKeeper
		keeper.set_process(false)
		keeper.figure.rotation.y = BurrowEndKeeper.REST_TURN
		scene.walker.position = SPOT + Vector3(-3, 0, 0)
		var goal: float = PI * 0.5
		keeper._process(0.1)
		var left: float = absf(angle_difference(keeper.figure.rotation.y, goal))
		if left > PI * 0.5 - 0.05 or left < PI * 0.5 * 0.8:
			return "A tenth of a second should turn her a little, not leave %.2f rad." % left
		for i: int in 60:
			keeper._process(0.1)
		if absf(angle_difference(keeper.figure.rotation.y, goal)) > 0.02:
			return "She should end up facing the walker."
		return "")


func _way(node: Node, root: Node) -> Transform3D:
	var out := Transform3D.IDENTITY
	while node != root:
		if node is Node3D:
			out = (node as Node3D).transform * out
		node = node.get_parent()
	return out


## The box round every mesh under `part`, as `root` sees it.
func _box(part: Node, root: Node) -> AABB:
	var out := AABB()
	for node: Node in part.find_children("*", "MeshInstance3D", true, false) + [part]:
		var mesh := node as MeshInstance3D
		if mesh != null and mesh.mesh != null:
			var way: Transform3D = _way(mesh, root)
			for corner: Vector3 in mesh.mesh.get_faces():
				out = AABB(way * corner, Vector3.ZERO) if out == AABB() else out.expand(way * corner)
	return out
