extends RefCounted
## Slice 621: Edda and Tallulah, built from their models, and Winifred's photograph.

const MODEL: String = "res://assets/voxels_cute/cast_%s.glb"
const NAMES: Dictionary[String, String] = {"edda": "Edda Fairweather", "tallulah": "Tallulah Pym"}
const TALL: Dictionary[String, Vector2] = {"edda": Vector2(1.80, 1.90), "tallulah": Vector2(1.50, 1.58)}
## Arm -> the thing in that hand.
const HELD: Dictionary[String, Dictionary] = {"edda": {"ArmR": "Dipstick"}, "tallulah": {"ArmL": "PaintPot", "ArmR": "Brush"}}
const MOST_BYTES: int = 1200000
const MOST_TRIANGLES: int = 30000
const MOST_SURFACES: int = 60
const WIDEST: float = 1.3
const PHOTO_TALL := Vector2(0.30, 0.36)
const PHOTO_MOST_BYTES: int = 300000
const PHOTO_MOST_TRIANGLES: int = 8000
const PHOTO_LEAN_RAD: float = 0.16
const GROUND_GIVE_M: float = 0.02


func test_the_people_are_there_and_within_their_limits() -> String:
	if SidePeople.IDS != TALL.keys():
		return "The people of this slice are %s." % [SidePeople.IDS]
	for id: String in TALL:
		var file: FileAccess = FileAccess.open(MODEL % id, FileAccess.READ)
		if file == null or not CastArt.has(id):
			return "%s has no model." % id
		if file.get_length() > MOST_BYTES:
			return "%s's model is %d bytes." % [id, file.get_length()]
		var figure: NpcFigure = NpcFigure.make(id)
		var fault: String = _size_fault(figure, id)
		figure.free()
		if fault != "":
			return fault
	return ""


func _size_fault(figure: NpcFigure, id: String) -> String:
	var triangles: int = 0
	var surfaces: int = 0
	for part: MeshInstance3D in _meshes(figure):
		triangles += part.mesh.get_faces().size() / 3
		surfaces += part.mesh.get_surface_count()
	if triangles > MOST_TRIANGLES or surfaces > MOST_SURFACES:
		return "%s shows %d triangles and %d surfaces." % [id, triangles, surfaces]
	var box: AABB = _box_of(_corners(figure, figure))
	# Without the dipstick, which is taller than Edda.
	var crown: float = _box_of(_corners(figure, figure.get_node(^"Body/Upper/Head"))).end.y
	if crown < TALL[id].x or crown > TALL[id].y or absf(box.position.y) > 0.05:
		return "%s stands from %.3f to %.3f m." % [id, box.position.y, crown]
	if box.size.x > WIDEST or box.size.z > WIDEST:
		return "%s takes too much room: %s." % [id, box.size]
	if (figure.get_node(^"NameTag") as Label3D).position.y <= box.end.y:
		return "%s's name is inside the art." % id
	return ""


func test_each_has_the_right_name() -> String:
	for id: String in NAMES:
		var figure: NpcFigure = NpcFigure.make(id)
		var tag: String = (figure.get_node(^"NameTag") as Label3D).text
		figure.free()
		if tag != NAMES[id]:
			return "%s is called %s." % [id, tag]
	return ""


func test_a_walk_leaves_the_things_in_the_hands_and_off_the_ground() -> String:
	for id: String in HELD:
		var figure: NpcFigure = NpcFigure.make(id)
		var fault: String = _hold_fault(figure, id)
		var before: Array[Transform3D] = _grips(figure, id)
		var forward: float = 0.0
		var back: float = 0.0
		figure.speed_mps = 1.4
		for step: int in 40:  # More than one whole cycle, which is a second.
			figure.advance(0.03)
			var leg: float = (figure.get_node(^"Body/LegL") as Node3D).position.z
			forward = minf(forward, leg)
			back = maxf(back, leg)
			if fault == "":
				fault = _hold_fault(figure, id)
			if _grips(figure, id) != before:
				fault = "%s's things should stay put on the arm." % id
		if fault == "" and (forward > -0.05 or back < 0.05):
			fault = "%s should take whole steps." % id
		figure.speed_mps = 0.0
		for step: int in 30:  # Standing, she breathes.
			figure.advance(0.1)
			if fault == "":
				fault = _hold_fault(figure, id)
		figure.free()
		if fault != "":
			return fault
	return ""


func _hold_fault(figure: NpcFigure, id: String) -> String:
	for arm_name: String in ["ArmL", "ArmR"]:
		var joint: Node3D = figure.get_node("Body/Upper/" + arm_name) as Node3D
		var things: Dictionary = HELD[id]
		if not things.has(arm_name):
			if joint.get_child_count() != 1:
				return "%s's %s should be empty." % [id, arm_name]
			continue
		var held: MeshInstance3D = joint.get_node_or_null(NodePath(things[arm_name] as String)) as MeshInstance3D
		var arm: MeshInstance3D = joint.get_node(NodePath(arm_name)) as MeshInstance3D
		if held == null or not (arm.transform * arm.get_aabb()).grow(0.02).intersects(held.transform * held.get_aabb()):
			return "%s should hold the %s in %s." % [id, things[arm_name], arm_name]
		if not joint.rotation.is_zero_approx():
			return "%s's %s should be still." % [id, arm_name]
		var low: float = _box_of(_corners(figure, held)).position.y
		if low < -GROUND_GIVE_M:
			return "%s's %s goes %.3f m into the ground." % [id, held.name, -low]
	return ""


## Each held thing's place on its arm.
func _grips(figure: NpcFigure, id: String) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for arm_name: String in HELD[id]:
		var held: Node3D = figure.get_node_or_null("Body/Upper/%s/%s" % [arm_name, HELD[id][arm_name]]) as Node3D
		if held != null:
			out.append(held.transform)
	return out


func test_both_blink_and_never_show_two_pairs_of_eyes() -> String:
	for id: String in NAMES:
		var figure: NpcFigure = NpcFigure.make(id)
		var eyes: Node3D = figure.get_node_or_null(^"Body/Upper/Head/Eyes") as Node3D
		var shut: Node3D = figure.get_node_or_null(^"Body/Upper/Head/EyesShut") as Node3D
		var fault: String = "" if eyes != null and shut != null else "%s needs open and shut eyes." % id
		var blinks: int = 0
		for step: int in 250:  # Five seconds, more than one round of blinks.
			if fault != "":
				break
			figure.advance(0.02)
			if eyes.visible == shut.visible:
				fault = "%s shows both pairs of eyes, or neither." % id
			blinks += int(shut.visible)
		figure.free()
		if fault == "" and (blinks == 0 or blinks > 20):
			fault = "%s had shut eyes in %d of 250 looks." % [id, blinks]
		if fault != "":
			return fault
	return ""


func test_without_a_model_there_is_still_a_figure() -> String:
	for id: String in NAMES:
		var kept: Variant = CastArt._parts.get(id)
		CastArt._parts[id] = {} as Dictionary
		var figure: NpcFigure = NpcFigure.make(id)
		var fault: String = "" if not CastArt.has(id) else "%s's model should be gone for this test." % id
		var parts: Array[MeshInstance3D] = _meshes(figure)
		if parts.size() < 6 or figure.find_child("EyesShut", true, false) != null:
			fault = "%s should have a face, torso and all four limbs." % id
		figure.speed_mps = 1.4
		figure.advance(0.1)
		for part: MeshInstance3D in parts:
			if part.mesh == null or part.mesh.get_surface_count() == 0:
				fault = "%s has an empty %s without the model." % [id, part.name]
		figure.free()
		if kept == null:
			CastArt._parts.erase(id)
		else:
			CastArt._parts[id] = kept
		if fault != "":
			return fault
	return ""


func test_the_photograph_stands_on_the_shelf_and_faces_forward() -> String:
	var file: FileAccess = FileAccess.open(SidePeople.photo_path, FileAccess.READ)
	if file == null or file.get_length() > PHOTO_MOST_BYTES:
		return "The photograph is missing or too big."
	var photo: Node3D = SidePeople.photo()
	var corners: PackedVector3Array = _corners(photo, photo)
	var modelled: bool = photo.get_node_or_null(^"Photo") != null
	var solid: bool = not photo.find_children("*", "CollisionObject3D", true, false).is_empty()
	photo.free()
	if not modelled or solid:
		return "The photograph should be its model, with nothing to bump into."
	var box: AABB = _box_of(corners)
	if corners.size() / 3 > PHOTO_MOST_TRIANGLES or box.size.y < PHOTO_TALL.x or box.size.y > PHOTO_TALL.y:
		return "The photograph has %d triangles and is %.3f m high." % [corners.size() / 3, box.size.y]
	if absf(box.position.y) > 0.005:
		return "The photograph stands %.3f m off its shelf." % box.position.y
	if box.end.z < 0.1 or box.position.z < -0.05:
		return "The easel's foot should be behind the picture: %s." % box
	# The portrait is thousands of small triangles before the leaning board; behind it is only the easel.
	var front: int = 0
	var behind: int = 0
	for i: int in range(0, corners.size(), 3):
		var middle: Vector3 = (corners[i] + corners[i + 1] + corners[i + 2]) / 3.0
		if absf(middle.x) < 0.12 and middle.y > 0.05 and middle.y < 0.29:
			if middle.z < middle.y * tan(PHOTO_LEAN_RAD):
				front += 1
			else:
				behind += 1
	return "" if front > 1000 and front > behind * 3 else "%d triangles are before the board and %d behind." % [front, behind]


func test_without_its_file_the_photograph_is_a_small_frame() -> String:
	var kept: String = SidePeople.photo_path
	SidePeople.photo_path = "res://assets/voxels_cute/no_such_photo.glb"
	var photo: Node3D = SidePeople.photo()
	SidePeople.photo_path = kept
	if photo == null:
		return "There should always be something to look at."
	var boxes: int = photo.find_children("*", "MeshInstance3D", true, false).size()
	var box: AABB = _box_of(_corners(photo, photo))
	var picture: MeshInstance3D = photo.get_node_or_null(^"Picture") as MeshInstance3D
	var ahead: bool = picture != null and picture.position.z < 0.0
	photo.free()
	if boxes != 2 or not ahead:
		return "Two boxes should make the frame, the picture in front."
	if absf(box.position.y) > 0.005 or box.size.y < PHOTO_TALL.x or box.size.y > PHOTO_TALL.y:
		return "The plain frame stands from %.3f to %.3f m." % [box.position.y, box.end.y]
	return ""


func _meshes(from: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if from is MeshInstance3D:
		out.append(from as MeshInstance3D)
	for node: Node in from.find_children("*", "MeshInstance3D", true, false):
		out.append(node as MeshInstance3D)
	return out


## Every triangle's corners at and under `from`, in the places of `root`.
func _corners(root: Node3D, from: Node) -> PackedVector3Array:
	var out := PackedVector3Array()
	for part: MeshInstance3D in _meshes(from):
		var way: Transform3D = Transform3D.IDENTITY
		var node: Node3D = part
		while node != root:
			way = node.transform * way
			node = node.get_parent() as Node3D
		out.append_array(way * part.mesh.get_faces())
	return out


func _box_of(corners: PackedVector3Array) -> AABB:
	var out: AABB = AABB() if corners.is_empty() else AABB(corners[0], Vector3.ZERO)
	for corner: Vector3 in corners:
		out = out.expand(corner)
	return out


func test_lake_job_props_keep_the_existing_stops_clear() -> String:
	var tub: Vector2 = LakeOverflowQuest.TUB_AT
	var buoy: Vector2 = LakeOverflowQuest.BUOY_AT
	var held: bool = Terrain.pucker_cut
	Terrain.pucker_cut = true
	var problem := ""
	if PuckerLake.shore_m(tub) <= Fishing.RIVER_REACH_M + 0.55:
		problem = "The floats and tub overlap the fishing shore."
	elif PuckerLake.shore_m(buoy) >= -1.0:
		problem = "The buoy is on the fishing bank."
	elif not PuckerLake.PAD_SOUTH.has_point(tub) or tub.distance_to(PuckerCase.ODILE_AT) > PuckerCase.TALK_M:
		problem = "The tub is away from Odile's reserved pad."
	Terrain.pucker_cut = held
	if problem != "":
		return problem
	var imogen: Vector2 = UmbraCrescentQuest.spot()
	var door: Vector2 = UmbraBlanketQuest.door_spot()
	if not UmbraCamp.covers(imogen) or not UmbraCamp.covers(door):
		return "An Umbra job is outside the camp."
	for stop: Vector2 in [UmbraMeters.card_at(), UmbraMeters.rack_at(), UmbraStone.stand_spot(), UmbraQuests.spot(UmbraQuests.BOARD)]:
		if imogen.distance_to(stop) <= UmbraMeters.num("reach_m") or door.distance_to(stop) <= 1.25:
			return "A lake job takes over an existing camp key."
	var camp := UmbraCamp.build()
	var cloth: Node3D = camp.get_node("UmbraClothJobs")
	# The camp must not carry these until a quest needs them.
	var early: int = cloth.get_child_count()
	var heavy: int = 0
	for part: String in ["LovedayBlanketPegged", "LovedayDoorPegs", "LovedayBlanketRolled", "ValeEclipseSheet"]:
		var mesh: Mesh = (cloth._camp_part(part) as MeshInstance3D).mesh
		for surface: int in mesh.get_surface_count():
			heavy += (mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var imogen_shown: bool = not cloth._camp_part("ValeImogen").find_children("*", "MeshInstance3D", true, false).is_empty()
	var clear: bool = cloth.find_children("*", "CollisionObject3D", true, false).is_empty()
	camp.free()
	if early != 0 or heavy == 0 or heavy > 12000:
		return "%d job parts were made early, or the cloth has %d triangles." % [early, heavy]
	return "" if imogen_shown and clear else "Imogen needs a visible figure and the cloth a clear path."
