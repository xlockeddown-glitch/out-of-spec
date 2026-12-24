extends RefCounted
## Slice 572: Hester, Desmond and the nine Umbra Society members, built from their three models.

const MODEL: String = "res://assets/voxels_cute/cast_%s.glb"
const MEMBER: String = "umbra_member"
const HELD: Dictionary[String, String] = {"hester": "BadgeTin", "desmond": "Ledger", "umbra_member": "Mug"}
const TALL: Dictionary[String, Vector2] = {"hester": Vector2(1.52, 1.60), "desmond": Vector2(1.96, 2.06), "umbra_member": Vector2(1.62, 1.80)}
const MOST_BYTES: Dictionary[String, int] = {"hester": 1200000, "desmond": 1200000, "umbra_member": 2000000}
const WIDEST: float = 1.3
const MOST_TRIANGLES: int = 30000
const MOST_SURFACES: int = 60
const NAMED: Array[String] = ["Pip", "Olu", "Marta", "Jane", "Jane", "Bertrand", "Soo-ah", "Wick", "Grandpa Teo"]
const HEADS: Array[String] = ["a", "b", "b", "a", "b", "c", "b", "a", "c"]
const PONCHOS: Array[String] = ["c8493c", "2f8f8b", "7a4468", "7a8a45", "7fb0cf", "a85a32", "d98a98", "e6d7b0", "5c6470"]
const HEAD_PARTS: Array[String] = ["head", "eyes", "eyes_shut"]


func test_the_models_are_there_and_within_their_limits() -> String:
	for id: String in TALL:
		var file: FileAccess = FileAccess.open(MODEL % id, FileAccess.READ)
		if file == null or not CastArt.has(id):
			return "%s has no model." % id
		if file.get_length() > MOST_BYTES[id]:
			return "%s's model is %d bytes." % [id, file.get_length()]
		var count: int = NAMED.size() if id == MEMBER else 1
		for index: int in count:
			var figure: NpcFigure = UmbraPeople.make_member(index) if id == MEMBER else NpcFigure.make(id)
			var fault: String = _size_fault(figure, id)
			figure.free()
			if fault != "":
				return fault
	return ""


func _size_fault(figure: NpcFigure, id: String) -> String:
	var box: AABB = AABB()
	var triangles: int = 0
	var surfaces: int = 0
	for part: MeshInstance3D in _meshes(figure):
		var way: Transform3D = Transform3D.IDENTITY
		var node: Node3D = part
		while node != figure:
			way = node.transform * way
			node = node.get_parent() as Node3D
		var faces: PackedVector3Array = part.mesh.get_faces()
		for corner: Vector3 in faces:
			box = AABB(way * corner, Vector3.ZERO) if box == AABB() else box.expand(way * corner)
		triangles += faces.size() / 3
		surfaces += part.mesh.get_surface_count()
	if triangles > MOST_TRIANGLES or surfaces > MOST_SURFACES:
		return "%s shows %d triangles and %d surfaces." % [id, triangles, surfaces]
	if box.end.y < TALL[id].x or box.end.y > TALL[id].y or absf(box.position.y) > 0.05:
		return "%s stands from %.3f to %.3f m." % [id, box.position.y, box.end.y]
	if box.size.x > WIDEST or box.size.z > WIDEST:
		return "%s takes too much room: %s." % [id, box.size]
	if (figure.get_node(^"NameTag") as Label3D).position.y <= box.end.y:
		return "%s's name is inside the head." % id
	return ""


func test_each_member_has_the_name_and_only_the_head_of_the_table() -> String:
	var model: Dictionary = CastArt._read(MEMBER)
	for index: int in NAMED.size():
		var figure: NpcFigure = UmbraPeople.make_member(index)
		var tag: String = (figure.get_node(^"NameTag") as Label3D).text
		var drawn: Array[Mesh] = []
		for part: MeshInstance3D in _meshes(figure):
			drawn.append(part.mesh)
		figure.free()
		if tag != NAMED[index]:
			return "Member %d is called %s." % [index, tag]
		for part_name: String in model:
			var mesh: Mesh = model[part_name]["mesh"]
			var is_head: bool = part_name.left(-2) in HEAD_PARTS
			var expected: bool = not is_head or part_name.ends_with("_" + HEADS[index])
			if drawn.count(mesh) != int(expected):
				return "Member %d has %d copies of %s." % [index, drawn.count(mesh), part_name]
		if drawn.size() != 9:
			return "Member %d should have six body parts and one head with two pairs of eyes." % index
	for pair: Array in [[-3, "Pip"], [99, "Grandpa Teo"]]:
		var figure: NpcFigure = UmbraPeople.make_member(pair[0])
		var tag: String = (figure.get_node(^"NameTag") as Label3D).text
		figure.free()
		if tag != pair[1]:
			return "Index %d should give %s." % pair
	return ""


func test_one_mesh_is_shared_and_each_poncho_has_its_own_tint() -> String:
	var first: NpcFigure = UmbraPeople.make_member(0)
	var pip: Array[StandardMaterial3D] = _worn(first)
	var fault: String = ""
	for index: int in NAMED.size():
		var figure: NpcFigure = UmbraPeople.make_member(index)
		var worn: Array[StandardMaterial3D] = _worn(figure)
		figure.free()
		if worn.size() != 3:
			fault = "Member %d needs a tinted torso and two matching sleeves." % index
			break
		for material: StandardMaterial3D in worn:
			if material == null or material != worn[0] or material.albedo_color.to_html(false) != PONCHOS[index]:
				fault = "Member %d has the wrong poncho." % index
			elif not material.vertex_color_use_as_albedo or not material.vertex_color_is_srgb:
				fault = "Member %d lost the shading of the folds." % index
		if (worn == pip) != (index == 0):
			fault = "Only another Pip should reuse Pip's tint."
	if _worn(first) != pip or pip.is_empty() or pip[0] == null or pip[0].albedo_color.to_html(false) != PONCHOS[0]:
		fault = "Making the others changed Pip's poncho."
	first.free()
	for id: String in ["hester", "desmond"]:
		var figure: NpcFigure = NpcFigure.make(id)
		for part: MeshInstance3D in _meshes(figure):
			for surface: int in part.mesh.get_surface_count():
				if part.get_surface_override_material(surface) != null:
					fault = "%s should not be tinted." % id
		figure.free()
	return fault


func test_the_same_number_looks_the_same_and_the_nine_differ_a_little() -> String:
	var sizes: Array[float] = []
	var rests: Array[Vector3] = []
	for index: int in NAMED.size():
		var one: NpcFigure = UmbraPeople.make_member(index)
		var two: NpcFigure = UmbraPeople.make_member(index)
		two.advance(0.3)
		var size: float = (one.get_node(^"Body") as Node3D).scale.y
		var fault: String = "" if size == (two.get_node(^"Body") as Node3D).scale.y else "Member %d changes size." % index
		for arm: String in ["Body/Upper/ArmL", "Body/Upper/ArmR"]:
			var out: Vector3 = (one.get_node(arm) as Node3D).rotation
			if arm == "Body/Upper/ArmL" and out not in rests:
				rests.append(out)
			if out != (two.get_node(arm) as Node3D).rotation or absf(out.z) > 0.1:
				fault = "Member %d's arms are not at a steady, small rest." % index
		one.free()
		two.free()
		if absf(size - 1.0) > 0.0401 or sizes.has(size):
			fault = "Member %d is %.2f of the size." % [index, size]
		sizes.append(size)
		if fault != "":
			return fault
	return "" if rests.size() > 1 else "All nine arms rest at the same angle."


func test_the_nine_do_not_blink_in_step() -> String:
	var nine: Array[NpcFigure] = []
	for index: int in NAMED.size():
		nine.append(UmbraPeople.make_member(index))
	var blinked: Dictionary[int, bool] = {}
	var most: int = 0
	var fault: String = ""
	for step: int in 250:  # Five seconds, more than one round of blinks.
		var shut_now: int = 0
		for index: int in NAMED.size():
			nine[index].advance(0.02)
			var shut: bool = (nine[index].get_node(^"Body/Upper/Head/EyesShut") as Node3D).visible
			if shut == (nine[index].get_node(^"Body/Upper/Head/Eyes") as Node3D).visible:
				fault = "Member %d shows both pairs of eyes, or neither." % index
			if shut:
				shut_now += 1
				blinked[index] = true
		most = maxi(most, shut_now)
	for figure: NpcFigure in nine:
		figure.free()
	if blinked.size() != NAMED.size() or most > 1:
		fault = "%d of nine blinked, %d at once." % [blinked.size(), most]
	return fault


func test_everybody_holds_their_thing_and_shows_one_pair_of_eyes() -> String:
	for id: String in HELD:
		var figure: NpcFigure = NpcFigure.make(id)
		var arm: MeshInstance3D = figure.get_node(^"Body/Upper/ArmL/ArmL") as MeshInstance3D
		var held: MeshInstance3D = arm.get_parent().get_node_or_null(HELD[id]) as MeshInstance3D
		var hand: AABB = arm.transform * arm.get_aabb()
		var fault: String = ""
		if held == null or not hand.grow(0.02).intersects(held.transform * held.get_aabb()):
			fault = "%s should hold %s." % [id, HELD[id]]
		var eyes: Node3D = figure.get_node(^"Body/Upper/Head/Eyes") as Node3D
		var shut: Node3D = figure.get_node(^"Body/Upper/Head/EyesShut") as Node3D
		var previous: float = 0.0
		for moment: float in [0.0, 3.96, 3.98, 4.09, 4.11]:
			var closed: bool = moment > 3.97 and moment < 4.1
			figure.advance(moment - previous)
			previous = moment
			if eyes.visible == closed or shut.visible != closed:
				fault = "%s has the wrong eyes at %.2f s." % [id, moment]
		figure.free()
		if fault != "":
			return fault
	return ""


func test_without_a_model_there_is_still_a_figure() -> String:
	for id: String in TALL:
		var kept: Variant = CastArt._parts.get(id)
		CastArt._parts[id] = {} as Dictionary
		var figure: NpcFigure = NpcFigure.make(id)
		var fault: String = "" if not CastArt.has(id) else "%s's model should be gone for this test." % id
		var parts: Array[MeshInstance3D] = _meshes(figure)
		if parts.size() < 6 or figure.find_child("EyesShut", true, false) != null:
			fault = "%s should have a face, torso and all four limbs." % id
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


func _meshes(figure: NpcFigure) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for node: Node in figure.find_children("*", "MeshInstance3D", true, false):
		out.append(node as MeshInstance3D)
	return out


## Check the overrides against the uncolored source, including both sleeves.
func _worn(figure: NpcFigure) -> Array[StandardMaterial3D]:
	var out: Array[StandardMaterial3D] = []
	for part: MeshInstance3D in _meshes(figure):
		for surface: int in part.mesh.get_surface_count():
			var source: StandardMaterial3D = part.mesh.surface_get_material(surface) as StandardMaterial3D
			var tint: Material = part.get_surface_override_material(surface)
			if source.resource_name == "poncho":
				if source.albedo_color != Color.WHITE or tint == source:
					return []
				out.append(tint as StandardMaterial3D)
			elif tint != null:
				return []
	return out
