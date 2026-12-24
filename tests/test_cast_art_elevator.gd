extends RefCounted
## Slice 540: the people of The Slowest Elevator and Mrs. Bell. Merritt is the tall
## one with the crooked cap, Aurelia holds her guest book like a shield, Leopold brings one towel too
## many, and Mrs. Bell is a tarantula who lies on her back only to molt.

const PARTS: Array[String] = ["Torso", "Head", "Eyes", "EyesShut", "ArmL", "ArmR", "LegL", "LegR"]
const NAMES: Dictionary[String, String] = {"merritt": "Merritt Upshaw", "aurelia": "Aurelia Penhallow", "leopold": "Leopold Penhallow"}
const CARRIED: Dictionary[String, String] = {"merritt": "PillboxCap", "aurelia": "GuestBook", "leopold": "Towels"}
const HELD_BY: Dictionary[String, String] = {"merritt": "Head", "aurelia": "Upper", "leopold": "Upper"}
## Shortest and tallest each may be with everything on, metres.
const TALL: Dictionary[String, Vector2] = {"merritt": Vector2(1.78, 1.84), "aurelia": Vector2(1.60, 1.68), "leopold": Vector2(1.53, 1.59)}
const WIDEST: float = 1.2
const MOST_TRIANGLES: int = 30000
const MOST_SURFACES: int = 60
## How far the fur stands out past the skin of a plush spider, metres.
const FUR_M: float = 0.01


func test_each_is_the_right_size_and_carries_the_right_thing() -> String:
	var sizes: Array[Vector3] = []
	for id: String in CARRIED:
		var figure: NpcFigure = NpcFigure.make(id)
		var fault: String = _body_fault(figure, id)
		var size: Vector3 = _box(figure, figure).size
		figure.free()
		if fault != "":
			return "%s: %s" % [id, fault]
		if size in sizes:
			return "%s is the size of somebody else" % id
		sizes.append(size)
	return ""


func _body_fault(figure: NpcFigure, id: String) -> String:
	var box: AABB = _box(figure, figure)
	if box.end.y < TALL[id].x or box.end.y > TALL[id].y:
		return "%.3f m tall, not %.2f to %.2f" % [box.end.y, TALL[id].x, TALL[id].y]
	if box.size.x > WIDEST or box.size.z > WIDEST or absf(box.position.y) > 0.05:
		return "stands badly: %s" % box
	var tag := figure.get_node(^"NameTag") as Label3D
	if tag.text != NAMES[id] or tag.position.y <= box.end.y:
		return "the tag says %s at %.2f m" % [tag.text, tag.position.y]
	var mark: Node = figure.find_child(CARRIED[id], true, false)
	if mark == null:
		return "%s is missing" % CARRIED[id]
	if String(mark.get_parent().name) != HELD_BY[id]:
		return "%s hangs on %s" % [CARRIED[id], mark.get_parent().name]
	var triangles: int = 0
	var surfaces: int = 0
	var names: Array[String] = []
	for node: Node in figure.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		if mesh is BoxMesh:
			return "%s is a box" % node.name
		names.append(String(node.name))
		surfaces += mesh.get_surface_count()
		triangles += mesh.get_faces().size() / 3
	if triangles > MOST_TRIANGLES or surfaces > MOST_SURFACES:
		return "%d triangles and %d surfaces are too many" % [triangles, surfaces]
	return _model_fault(figure, names) if CastArt.has(id) else ""


func _model_fault(figure: NpcFigure, names: Array[String]) -> String:
	for part: String in PARTS:
		if part not in names:
			return "no part called %s" % part
	var eyes := figure.find_child("Eyes", true, false) as Node3D
	var shut := figure.find_child("EyesShut", true, false) as Node3D
	if not eyes.visible or shut.visible:
		return "the eyes should start open"
	CastArt.blink(eyes.get_parent() as Node3D, CastArt.BLINK_EVERY_S - CastArt.BLINK_S * 0.5)
	return "" if shut.visible and not eyes.visible else "the eyes should shut for a blink"


func test_each_has_a_modelled_body() -> String:
	for id: String in CARRIED:
		if not CastArt.has(id):
			return "%s should have a modelled body" % id
	return ""


func test_moods_and_walking() -> String:
	for id: String in CARRIED:
		var figure: NpcFigure = NpcFigure.make(id)
		var fault: String = _mood_fault(figure)
		if fault == "":
			fault = _walk_fault(figure)
		figure.free()
		if fault != "":
			return "%s: %s" % [id, fault]
	return ""


## Damages all three models, as spoiled files would, and puts them back.
func test_without_their_models_they_look_and_move_alike() -> String:
	var whole: Dictionary[String, Dictionary] = {}
	for id: String in CARRIED:
		if not CastArt.has(id):
			return "%s's model should be readable" % id
	var fault: String = ""
	for id: String in CARRIED:
		whole[id] = CastArt._parts[id]
		CastArt._parts[id] = {}
		var figure: NpcFigure = NpcFigure.make(id)
		if CastArt.has(id) or figure.find_child("EyesShut", true, false) != null:
			fault = "%s should wear the simple body" % id
		figure.free()
	for check: Callable in [test_each_is_the_right_size_and_carries_the_right_thing, test_moods_and_walking, test_hands_are_where_they_belong]:
		if fault == "":
			fault = check.call()
	for id: String in whole:
		CastArt._parts[id] = whole[id]
	return fault


func _mood_fault(figure: NpcFigure) -> String:
	var icon := figure.get_node(^"MoodIcon") as Sprite3D
	var head := figure.get_node(^"Body/Upper/Head") as Node3D
	var poses: Array[Vector3] = []
	var icons: Array[PackedByteArray] = []
	for value: String in ["neutral", "happy", "grumpy", "worried", "excited"]:
		figure.set_mood(value)
		var drawn: PackedByteArray = icon.texture.get_image().get_data()
		if head.rotation in poses or drawn in icons:
			return "%s looks like another mood" % value
		poses.append(head.rotation)
		icons.append(drawn)
	figure.set_mood("unknown")
	return "" if head.rotation == poses[0] and figure.icon_mood() == "neutral" else "an unknown mood should be neutral"


func _walk_fault(figure: NpcFigure) -> String:
	var left := figure.get_node(^"Body/LegL") as Node3D
	var right := figure.get_node(^"Body/LegR") as Node3D
	figure.speed_mps = WalkerModel.STEP_M
	figure.advance(0.5)
	if left.position.z >= 0.0 or right.position.z <= 0.0:
		return "the legs should be apart in a step"
	figure.advance(1.0)
	if left.position.z <= 0.0 or right.position.z >= 0.0:
		return "the legs should swap"
	figure.speed_mps = 0.1
	figure.advance(0.1)
	return "" if is_zero_approx(left.position.z) and is_zero_approx(right.position.z) else "the legs should come to rest"


## Merritt's hands meet at her waist; Aurelia has both arms on her book and Leopold both hands under
## his towels, standing or walking.
func test_hands_are_where_they_belong() -> String:
	for id: String in CARRIED:
		var figure: NpcFigure = NpcFigure.make(id)
		var fault: String = _hands_fault(figure, id)
		figure.speed_mps = WalkerModel.STEP_M
		for i: int in 6:
			figure.advance(0.3)
			if fault == "" and id != "merritt":
				fault = _hands_fault(figure, id)
		figure.free()
		if fault != "":
			return "%s: %s" % [id, fault]
	return ""


func _hands_fault(figure: NpcFigure, id: String) -> String:
	var held: AABB = _box(figure.find_child(CARRIED[id], true, false), figure)
	var arms: Array[AABB] = [_box(figure.get_node(^"Body/Upper/ArmL"), figure), _box(figure.get_node(^"Body/Upper/ArmR"), figure)]
	var head: AABB = _box(figure.get_node(^"Body/Upper/Head"), figure)
	var chin: float = head.position.y + head.size.y * 0.2  # Collars and chains hang a little lower.
	if id == "merritt":
		var waist: float = minf(arms[0].position.y, arms[1].position.y)
		return "" if arms[0].grow(0.02).intersects(arms[1]) and waist > 0.7 and waist < 1.1 else "her hands should be folded at the waist"
	for arm: AABB in arms:
		if not arm.grow(0.02).intersects(held):
			return "an arm has let go"
		if id == "leopold" and arm.position.y > held.position.y + 0.03:
			return "the towels hide a hand"
	return "" if held.end.y < chin else "%s is in front of the face" % CARRIED[id]


# --- Mrs. Bell ------------------------------------------------------------------

func test_mrs_bell_keeps_to_her_space_in_every_pose() -> String:
	var bell: MrsBell = MrsBell.make()
	var room := AABB(Vector3(-MrsBell.SPACE.x * 0.5, -0.03, -MrsBell.SPACE.z * 0.5), MrsBell.SPACE + Vector3(0, 0.03, 0))
	var fault: String = ""
	var span: float = TankRoom.leg_span(bell.get_node(^"Her/Spider") as Node3D)
	if span < 0.40 or span > 0.45:
		fault = "her legs span %.3f m" % span
	for id: String in MrsBell.POSES:
		_pose(bell, id)
		for part: Node in bell.get_children():
			if (part as Node3D).visible and not room.encloses(_true_box(part, bell)):
				fault = "%s: %s sticks out, %s" % [id, part.name, _true_box(part, bell)]
	bell.free()
	return fault


func test_mrs_bell_is_on_her_back_only_to_molt() -> String:
	var bell: MrsBell = MrsBell.make()
	var fault: String = ""
	var standing: float = 0.0
	for id: String in MrsBell.POSES + (["no such pose"] as Array[String]):
		_pose(bell, id)
		var up: bool = (bell.get_node(^"Her") as Node3D).transform.basis.y.y < 0.0
		if up != (id == "molting") or (bell.get_node(^"Silk") as Node3D).visible != (id == "molting"):
			fault = "%s: on her back and on silk only while she molts" % id
		var feet: PackedVector3Array = _feet(bell)
		var middle: float = _true_box(bell.get_node(^"Her"), bell).get_center().y
		var apart: float = 0.0
		for i: int in 4:
			apart += feet[i].distance_to(feet[i + 4]) / 4.0
			for foot: Vector3 in [feet[i], feet[i + 4]]:
				if (foot.y > middle) != (id == "molting"):
					fault = "%s: a foot at %.2f m" % [id, foot.y]
		if id == "out":
			standing = apart
		elif id == "molting" and apart < standing * 0.6:
			fault = "her legs are curled in like a dead spider's: %.2f of %.2f m" % [apart, standing]
	bell.free()
	return fault


func test_mrs_bell_keeps_nothing_of_the_pose_before() -> String:
	var bell: MrsBell = MrsBell.make()
	var fault: String = ""
	var first: Dictionary[String, Array] = {}
	for id: String in MrsBell.POSES:
		var fresh: MrsBell = MrsBell.make()
		_pose(fresh, id)
		first[id] = _stands(fresh)
		fresh.free()
	for before: String in MrsBell.POSES:
		for id: String in MrsBell.POSES + (["no such pose"] as Array[String]):
			_pose(bell, before)
			_pose(bell, id)
			var known: String = id if id in MrsBell.POSES else "bark"
			if bell.pose_id != known:
				fault = "%s leaves her at %s" % [id, bell.pose_id]
			elif _stands(bell) != first[known]:
				fault = "%s after %s is not %s" % [id, before, known]
	bell.free()
	return fault


## Everything a pose sets.
func _stands(bell: MrsBell) -> Array:
	var out: Array = [(bell.get_node(^"Her") as Node3D).transform]
	for part: NodePath in [^"Silk", ^"OldSkin"]:
		out.append((bell.get_node(part) as Node3D).visible)
	var plush := bell.get_node(^"Her/Spider") as PlushSpider
	out.append_array([plush.idles, plush.resting, plush.shedding, plush.sulk, plush.curl])
	return out


func test_her_old_skin_lies_still() -> String:
	var bell: MrsBell = MrsBell.make()
	(Engine.get_main_loop() as SceneTree).root.add_child(bell)
	bell.pose("bright")
	var fault: String = ""
	for one: Node in bell.get_node(^"OldSkin").find_children("*", "Node3D", true, false):
		if one is PlushSpider and one.is_processing():
			fault = "her old skin still breathes"
	bell.free()
	return fault


func test_mrs_bell_is_at_home_or_out_or_beside_one_old_skin() -> String:
	var bell: MrsBell = MrsBell.make()
	var fault: String = ""
	for id: String in MrsBell.POSES:
		_pose(bell, id)
		var bark: AABB = _box(bell.get_node(^"Bark"), bell)
		var her: AABB = _true_box(bell.get_node(^"Her"), bell)
		var skin := bell.get_node(^"OldSkin") as Node3D
		if not (bell.get_node(^"Bark") as Node3D).visible or bark.intersects(her) != (id == "bark"):
			fault = "%s: she is %s, her bark %s" % [id, her, bark]
		if id == "bark" and her.end.x < bark.end.x + 0.1:
			fault = "nobody can see her at the mouth of her bark"
		if skin.visible != (id == "bright") or bell.find_children("OldSkin*", "", true, false).size() != 1:
			fault = "%s: one old skin, and only once she is bright" % id
		if id == "bright" and (_true_box(skin, bell).get_center().distance_to(her.get_center()) < 0.25):
			fault = "her old skin should lie beside her"
		var plush := bell.get_node(^"Her/Spider") as PlushSpider
		if plush == null:
			fault = "she should be plush"
		elif (plush.wash == PlushSpider.NO_WASH) != (id != "molting"):
			fault = "%s: her colors are wrong" % id
	bell.free()
	return fault


func _pose(bell: MrsBell, id: String) -> void:
	bell.pose(id)
	(bell.get_node(^"Her/Spider") as PlushSpider)._pose()


## Where her eight feet are, left four first.
func _feet(bell: MrsBell) -> PackedVector3Array:
	var out := PackedVector3Array()
	var plush := bell.get_node(^"Her/Spider") as PlushSpider
	for leg: int in PlushLooks.LEGS:
		out.append(_way(plush, bell) * plush.bones().get_bone_pose(PlushLooks.LEG + leg * 2 + 1) * plush.build().ankles[leg])
	return out


## The box round a part, with a plush spider's bones where they really are.
func _true_box(part: Node, root: Node) -> AABB:
	var plush: Array[Node] = part.find_children("*", "Skeleton3D", true, false)
	if plush.is_empty():
		return _box(part, root)
	var spider := plush[0].get_parent() as PlushSpider
	var arrays: Array = spider.build().mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var each: int = bones.size() / points.size()
	var way: Transform3D = _way(spider, root)
	var poses: Array[Transform3D] = []
	for bone: int in PlushLooks.BONES:
		poses.append(way * spider.bones().get_bone_pose(bone))
	var out := AABB()
	for i: int in points.size():
		var at := Vector3.ZERO
		for k: int in each:
			if weights[i * each + k] > 0.0:
				at += poses[bones[i * each + k]] * points[i] * weights[i * each + k]
		out = AABB(at, Vector3.ZERO) if i == 0 else out.expand(at)
	return out if spider.husk else out.grow(FUR_M)


func _way(node: Node, root: Node) -> Transform3D:
	var out := Transform3D.IDENTITY
	while node != root:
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
