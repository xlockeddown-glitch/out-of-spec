extends RefCounted
## Bram, Kestrel, Lin and Ondine: modelled bodies, and simple ones when a model cannot be read.

const PARTS: Array[String] = ["torso", "head", "eyes", "eyes_shut", "arm_l", "arm_r", "leg_l", "leg_r"]
const CARRIED: Dictionary[String, Array] = {
	"bram": ["arm_r__PipeWrench"],
	"kestrel": ["torso__TraderPack"],
	"lin": ["torso__SpecimenSatchel"],
	"ondine": ["head__Pencils", "arm_l__Chart"],
}
const MOST_TRIANGLES: int = 30000
const MOST_SURFACES: int = 60


func test_each_wears_the_whole_model() -> String:
	var problem: String = ""
	for id: String in CARRIED:
		var figure := NpcFigure.make(id)
		var made: Vector2i = _drawn(figure, id)
		if made != Vector2i.ONE * (PARTS.size() + CARRIED[id].size()):
			problem = "%s: %d of %d parts come from the model." % [id, made.x, made.y]
		for part: String in CARRIED[id]:
			if figure.find_child(part.get_slice("__", 1), true, false) == null:
				problem = "%s left %s behind." % [id, part]
		figure.free()
	return problem


## Damages each model in turn, as a spoiled file would, and puts it back.
func test_without_a_model_each_keeps_a_body_and_a_name() -> String:
	var problem: String = ""
	for id: String in CARRIED:
		if not CastArt.has(id):
			return "%s's model should be readable." % id
		var whole: Dictionary = CastArt._parts[id]
		CastArt._parts[id] = {}
		var figure := NpcFigure.make(id)
		var made: Vector2i = _drawn(figure, id)
		if made.x > 0 or made.y == 0 or (figure.get_node(^"NameTag") as Label3D).text != NpcFigure.NAMES[id]:
			problem = "%s: %d of %d parts come from the model, under the name %s." % [id, made.x, made.y, (figure.get_node(^"NameTag") as Label3D).text]
		figure.free()
		CastArt._parts[id] = whole
	return problem


## How many meshes come from the model of `id`, and how many there are.
func _drawn(figure: NpcFigure, id: String) -> Vector2i:
	var out := Vector2i.ZERO
	for mesh: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		out.y += 1
		if mesh.mesh is ArrayMesh and mesh.mesh.resource_path.begins_with(CastArt.PATH % id):
			out.x += 1
	return out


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
	return problem


## At her ship she used to wear another model over a hidden body.
func test_the_captain_wears_her_own_body_at_the_ship() -> String:
	var ship := QuillShip.build()
	var own: Node3D = ship.ondine.find_child("Torso", true, false)
	var shown: bool = own != null and ship.ondine._body.visible
	var other: Node = ship.ondine.get_parent().get_node_or_null("Model")
	ship.free()
	return "" if shown and other == null else "The captain at the ship should show her modelled body and nothing else."
