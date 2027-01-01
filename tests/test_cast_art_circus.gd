extends RefCounted
## Slice 1030: the five Tollivers of the old circus tank, built from their models.

const MODEL: String = "res://assets/voxels_cute/cast_%s.glb"
const NAMES: Dictionary[String, String] = {"zaza": "Nonna Zaza", "bruno": "Bruno Tolliver", "flip": "Flip Tolliver",
	"dell": "Dell Tolliver", "gus": "Gus Tolliver"}
const TALL: Dictionary[String, Vector2] = {"zaza": Vector2(1.42, 1.50), "bruno": Vector2(1.74, 1.84), "flip": Vector2(1.55, 1.65),
	"dell": Vector2(1.58, 1.68), "gus": Vector2(1.57, 1.67)}
## The thing that sets each apart, where the act looks for it: Bruno's hat has to come off in Zaza's hand.
const OWN: Dictionary[String, String] = {"zaza": "Head/StarComb", "bruno": "Head/RoundHat", "flip": "Head/Headband",
	"dell": "Head/HairRing", "gus": "ArmR/ForeR/Drumsticks"}
const MOST_BYTES: int = 1200000
const MOST_TRIANGLES: int = 30000
const MOST_SURFACES: int = 60
const WIDEST: float = 1.3


func test_the_people_are_there_and_within_their_limits() -> String:
	if CircusPeople.IDS != TALL.keys():
		return "The people of this slice are %s." % [CircusPeople.IDS]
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
	var crown: float = box.end.y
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


func test_a_walk_swings_arms_and_legs_and_keeps_each_ones_own_thing() -> String:
	for id: String in OWN:
		var figure: NpcFigure = NpcFigure.make(id)
		var own: MeshInstance3D = figure.get_node_or_null("Body/Upper/" + OWN[id]) as MeshInstance3D
		if own == null:
			figure.free()
			return "%s has no %s." % [id, OWN[id]]
		var place: Transform3D = own.transform
		var leg := Vector2.ZERO
		var arm := Vector2.ZERO
		figure.speed_mps = 1.4
		for step: int in 40:  # More than one whole cycle, which is a second.
			figure.advance(0.03)
			leg = _wider(leg, (figure.get_node(^"Body/LegL") as Node3D).rotation.x)
			arm = _wider(arm, (figure.get_node(^"Body/Upper/ArmL") as Node3D).rotation.x)
		var moved: bool = own.transform != place
		figure.free()
		if moved:
			return "%s's %s should stay put in a walk." % [id, OWN[id]]
		if leg.y - leg.x < 0.3 or arm.y - arm.x < 0.1:
			return "%s should swing legs and arms: %s and %s." % [id, leg, arm]
	return ""


func _wider(span: Vector2, value: float) -> Vector2:
	return Vector2(minf(span.x, value), maxf(span.y, value))


func test_all_blink_and_never_show_two_pairs_of_eyes() -> String:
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
