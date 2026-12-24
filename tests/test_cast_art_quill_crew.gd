extends RefCounted
## Slice 493: Pim and Ballast wear modelled bodies at the Quills' ship, breathe and blink
## there, and keep a simple body when a model cannot be read.

const PARTS: Array[String] = ["Torso", "Head", "Eyes", "EyesShut", "ArmL", "ArmR", "LegL", "LegR"]
const CARRIED: Dictionary[String, String] = {"Map": "ArmL", "Crayon": "ArmR"}
const MOST_TRIANGLES: int = 30000
const MOST_SURFACES: int = 60


func test_each_wears_a_modelled_body() -> String:
	var ship: QuillShip = QuillShip.build()
	var fault: String = ""
	for who: String in ["pim", "ballast"]:
		var figure: Node3D = ship._site.get_node(who.capitalize())
		if figure.has_node("Fallback") or not figure.has_node("Body"):
			fault = "%s should wear the modelled body" % who
		else:
			fault = _fault(figure, who)
		if fault != "":
			break
	ship.free()
	return fault


func test_a_model_that_cannot_be_read_gives_the_simple_body() -> String:
	if not CastArt.has("pim"):
		return "Pim's model should be readable"
	var whole: Dictionary = CastArt._parts["pim"]
	CastArt._parts["pim"] = {}
	var ship: QuillShip = QuillShip.build()
	ship._live(0.05)
	var fell_back: bool = ship._site.get_node("Pim").has_node("Fallback") and ship._site.get_node("Ballast").has_node("Body")
	ship.free()
	CastArt._parts["pim"] = whole
	return "" if fell_back else "Pim should stand there in his simple body, and Ballast in his model"


func test_they_breathe_and_blink() -> String:
	var ship: QuillShip = QuillShip.build()
	var fault: String = ""
	for i: int in 2:
		var upper: Node3D = ship._crew[i].upper
		var eyes: Node3D = ship._crew[i].head.get_node("Eyes")
		var heights: Dictionary[float, bool] = {}
		var shut: int = 0
		for step: int in 100:
			ship._live(0.05)
			heights[snappedf(upper.position.y, 0.001)] = true
			shut += 0 if eyes.visible else 1
		if GameSettings.reduced_effects() != (heights.size() == 1):
			fault = "body %d should breathe, unless effects are reduced" % i
		elif shut == 0 or shut > 10:
			fault = "body %d had its eyes shut in %d of 100 steps" % [i, shut]
	ship.free()
	return fault


func _fault(figure: Node3D, who: String) -> String:
	var triangles: int = 0
	var surfaces: int = 0
	var names: Array[String] = []
	for node: Node in figure.get_node("Body").find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		names.append(String(node.name))
		surfaces += mesh.get_surface_count()
		triangles += mesh.get_faces().size() / 3
	for part: String in PARTS:
		if part not in names:
			return "%s has no part called %s" % [who, part]
	if triangles > MOST_TRIANGLES or surfaces > MOST_SURFACES:
		return "%s: %d triangles and %d surfaces are too many" % [who, triangles, surfaces]
	if who == "pim":
		for thing: String in CARRIED:
			var node: Node = figure.find_child(thing, true, false)
			if node == null or String(node.get_parent().name) != CARRIED[thing]:
				return "Pim should hold his %s on %s" % [thing, CARRIED[thing]]
	return ""
