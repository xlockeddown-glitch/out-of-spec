extends RefCounted

const MODELS: Dictionary[String, String] = {"hester": "res://assets/voxels_cute/cast_hester.glb", "desmond": "res://assets/voxels_cute/cast_desmond.glb", "umbra_member": "res://assets/voxels_cute/cast_umbra_member.glb"}
const HELD: Dictionary[String, String] = {"hester": "BadgeTin", "desmond": "Ledger"}
const HEIGHTS: Dictionary[String, Vector2] = {"hester": Vector2(1.52, 1.60), "desmond": Vector2(1.96, 2.06), "umbra_member": Vector2(1.62, 1.80)}


func test_models_fit_the_budget() -> String:
	for id: String in MODELS:
		var file := FileAccess.open(MODELS[id], FileAccess.READ)
		if file == null:
			return "%s model is missing." % id
		if file.get_length() > (2000000 if id == "umbra_member" else 1200000):
			return "%s file is too large." % id
		var triangles: int = 0
		var surfaces: int = 0
		var scene := load(MODELS[id]) as PackedScene
		var model: Node = scene.instantiate()
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			var mesh := (node as MeshInstance3D).mesh
			triangles += mesh.get_faces().size() / 3
			surfaces += mesh.get_surface_count()
		model.free()
		if triangles > 30000 or surfaces > 60:
			return "%s has %d triangles and %d surfaces." % [id, triangles, surfaces]
	return ""


func test_members_use_one_head_and_share_body_meshes() -> String:
	if not CuteLook.enabled():
		return ""
	var first: NpcFigure = UmbraPeople.make_member(0)
	var same_head: NpcFigure = UmbraPeople.make_member(3)
	var other_head: NpcFigure = UmbraPeople.make_member(1)
	var a: MeshInstance3D = first.find_child("Head", true, false) as MeshInstance3D
	var b: MeshInstance3D = same_head.find_child("Head", true, false) as MeshInstance3D
	var c: MeshInstance3D = other_head.find_child("Head", true, false) as MeshInstance3D
	var fault: String = "" if a.mesh == b.mesh and a.mesh != c.mesh else "Matching heads should share only their matching mesh."
	if String((first.get_node(^"NameTag") as Label3D).text) != "Pip" or String((same_head.get_node(^"NameTag") as Label3D).text) != "Jane" or String((other_head.get_node(^"NameTag") as Label3D).text) != "Olu":
		fault = "Member names should follow the table."
	for figure: NpcFigure in [first, same_head, other_head]:
		for node: Node in figure.find_children("*", "MeshInstance3D", true, false):
			if String(node.name) in ["HeadA", "HeadB", "HeadC", "EyesA", "EyesB", "EyesC", "EyesShutA", "EyesShutB", "EyesShutC"]:
				fault = "An unused head is in the tree."
	for figure: NpcFigure in [first, same_head, other_head]:
		figure.free()
	return fault


func test_tints_size_arms_and_blink_offsets_are_stable() -> String:
	if not CuteLook.enabled():
		return ""
	var first: NpcFigure = UmbraPeople.make_member(0)
	var same: NpcFigure = UmbraPeople.make_member(0)
	var other: NpcFigure = UmbraPeople.make_member(1)
	var fault: String = ""
	if first.scale != same.scale or first._arms[0].rotation != same._arms[0].rotation or first._arms[1].rotation != same._arms[1].rotation:
		fault = "The same member index should keep its size and arms."
	var first_tint: StandardMaterial3D
	var other_tint: StandardMaterial3D
	for node: Node in first.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface: int in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface) as StandardMaterial3D
			if material != null and material.resource_name.begins_with("UmbraPoncho"):
				first_tint = material
	for node: Node in other.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface: int in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface) as StandardMaterial3D
			if material != null and material.resource_name.begins_with("UmbraPoncho"):
				other_tint = material
	if first_tint == null or other_tint == null or first_tint == other_tint or first_tint.albedo_color != UmbraPeople.MEMBERS[0]["color"]:
		fault = "Poncho materials should have cached individual colors."
	var offsets: Array[float] = []
	for index: int in 9:
		var figure: NpcFigure = UmbraPeople.make_member(index)
		offsets.append(float(figure._head.get_meta("umbra_blink_offset")))
		figure.free()
	if offsets.max() == offsets.min():
		fault = "Members should blink at different times."
	for figure: NpcFigure in [first, same, other]:
		figure.free()
	return fault


func test_held_things_and_eye_states() -> String:
	for id: String in HELD:
		var figure: NpcFigure = NpcFigure.make(id)
		var eyes := figure.find_child("Eyes", true, false) as MeshInstance3D
		var shut := figure.find_child("EyesShut", true, false) as MeshInstance3D
		if figure.find_child(HELD[id], true, false) == null or eyes.visible == shut.visible:
			figure.free()
			return "%s lost its held thing or shows both eye states." % id
		figure.free()
	return ""


func test_missing_files_fall_back_to_story_people() -> String:
	for id: String in MODELS:
		var saved: Dictionary = CastArt._parts.get(id, {})
		CastArt._parts[id] = {}
		var figure: NpcFigure = UmbraPeople.make_member(1) if id == "umbra_member" else NpcFigure.make(id)
		var fault: String = "" if not figure.find_children("*", "MeshInstance3D", true, false).is_empty() else "%s did not draw its fallback." % id
		figure.free()
		if saved.is_empty():
			CastArt._parts.erase(id)
		else:
			CastArt._parts[id] = saved
		if fault != "":
			return fault
	return ""
