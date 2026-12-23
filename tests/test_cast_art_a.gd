extends RefCounted
## Bram, Kestrel, Lin and Ondine: modelled bodies in the cute look, box bodies in the plain one.

const PARTS: Array[String] = ["torso", "head", "eyes", "eyes_shut", "arm_l", "arm_r", "leg_l", "leg_r"]
const CARRIED: Dictionary[String, Array] = {
	"bram": ["arm_r__PipeWrench"],
	"kestrel": ["torso__TraderPack"],
	"lin": ["torso__SpecimenSatchel"],
	"ondine": ["head__Pencils", "arm_l__Chart"],
}
const MOST_TRIANGLES: int = 30000
const MOST_SURFACES: int = 60


func test_models_in_the_cute_look_and_boxes_in_the_plain_one() -> String:
	var look: int = CuteLook._forced
	var problem: String = ""
	for id: String in CARRIED:
		for cute: int in [1, 0]:
			CuteLook._forced = cute
			var figure := NpcFigure.make(id)
			var meshes: Array[Node] = figure.find_children("*", "MeshInstance3D", true, false)
			var from_model: int = 0
			for mesh: MeshInstance3D in meshes:
				if mesh.mesh is ArrayMesh and mesh.mesh.resource_path.begins_with(CastArt.PATH % id):
					from_model += 1
			var wanted: int = PARTS.size() + CARRIED[id].size() if cute == 1 else 0
			if problem == "" and (from_model != wanted or meshes.size() < wanted or meshes.is_empty()):
				problem = "%s, cute %d: %d of %d parts come from the model." % [id, cute, from_model, meshes.size()]
			for part: String in CARRIED[id]:
				if problem == "" and cute == 1 and figure.find_child(part.get_slice("__", 1), true, false) == null:
					problem = "%s left %s behind." % [id, part]
			figure.free()
	CuteLook._forced = look
	return problem


func test_each_model_has_its_parts_and_stays_small() -> String:
	for id: String in CARRIED:
		var model: Node = (load(CastArt.PATH % id) as PackedScene).instantiate()
		var triangles: int = 0
		var surfaces: int = 0
		var found: Array[String] = []
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			found.append(String(mesh.name))
			surfaces += mesh.mesh.get_surface_count()
			triangles += mesh.mesh.get_faces().size() / 3
		model.free()
		for part: String in PARTS + CARRIED[id]:
			if not found.has(part):
				return "%s has no part called %s." % [id, part]
		if triangles > MOST_TRIANGLES or surfaces > MOST_SURFACES:
			return "%s takes %d triangles in %d surfaces." % [id, triangles, surfaces]
	return ""


func test_they_blink() -> String:
	var look: int = CuteLook._forced
	CuteLook._forced = 1
	var problem: String = ""
	for id: String in CARRIED:
		var figure := NpcFigure.make(id)
		var open: Node3D = figure.find_child("Eyes", true, false)
		var shut: Node3D = figure.find_child("EyesShut", true, false)
		if open == null or shut == null or not open.visible or shut.visible:
			if problem == "":
				problem = "%s should start with open eyes." % id
		else:
			figure.advance(CastArt.BLINK_EVERY_S - CastArt.BLINK_S / 2.0)
			if problem == "" and (open.visible or not shut.visible):
				problem = "%s never blinked." % id
			figure.advance(CastArt.BLINK_S)
			if problem == "" and (not open.visible or shut.visible):
				problem = "%s kept their eyes shut." % id
		figure.free()
	CuteLook._forced = look
	return problem


## At her ship she used to wear another model over a hidden body.
func test_the_captain_wears_her_own_body_at_the_ship() -> String:
	var look: int = CuteLook._forced
	CuteLook._forced = 1
	var ship := QuillShip.build()
	var own: Node3D = ship.ondine.find_child("Torso", true, false)
	var shown: bool = own != null and ship.ondine._body.visible
	var other: Node = ship.ondine.get_parent().get_node_or_null("Model")
	ship.free()
	CuteLook._forced = look
	return "" if shown and other == null else "The captain at the ship should show her modelled body and nothing else."
