extends RefCounted
## Slice 433: Fizz and Otto wear modelled bodies, and keep a simple one when a model
## cannot be read. What they hold stays in the hand, and out of the face, in every mood.

const PARTS: Array[String] = ["Torso", "Head", "Eyes", "EyesShut", "ArmL", "ArmR", "LegL", "LegR"]
const CARRIED: Dictionary[String, String] = {"fizz": "StarredBox", "otto": "Thermometer"}
const MOST_TRIANGLES: int = 30000
const MOST_SURFACES: int = 60


func test_each_wears_a_modelled_body() -> String:
	for id: String in CARRIED:
		if not CastArt.has(id):
			return "%s should have a modelled body" % id
		var figure: NpcFigure = NpcFigure.make(id)
		var fault: String = _fault(figure, id)
		figure.free()
		if fault != "":
			return "%s: %s" % [id, fault]
	return ""


func test_what_they_hold_keeps_clear_of_the_face() -> String:
	for id: String in CARRIED:
		for mood: String in ["neutral", "happy", "grumpy", "worried", "excited"]:
			var figure: NpcFigure = NpcFigure.make(id)
			figure.set_mood(mood)
			figure.advance(0.1)
			var held: float = _in_figure(figure, CARRIED[id]).x
			figure.free()
			if held < 0.2:
				return "%s holds the %s %.2f m from the middle when %s" % [id, CARRIED[id], held, mood]
	return ""


## The middle of a part, measured from the figure's own feet.
func _in_figure(figure: NpcFigure, part: String) -> Vector3:
	var node: Node3D = figure.find_child(part, true, false) as Node3D
	var at: Vector3 = (node as MeshInstance3D).mesh.get_aabb().get_center()
	while node != figure:
		at = node.transform * at
		node = node.get_parent() as Node3D
	return at


## Damages each model in turn, as a spoiled file would, and puts it back.
func test_without_a_model_each_keeps_a_body_a_name_and_the_mark() -> String:
	var fault: String = ""
	for id: String in CARRIED:
		if not CastArt.has(id):
			return "%s's model should be readable" % id
		var whole: Dictionary = CastArt._parts[id]
		CastArt._parts[id] = {}
		var figure: NpcFigure = NpcFigure.make(id)
		if figure.find_child("EyesShut", true, false) != null or figure.find_children("*", "MeshInstance3D", true, false).is_empty():
			fault = "%s should wear the simple body" % id
		elif (figure.get_node(^"NameTag") as Label3D).text != NpcFigure.NAMES[id]:
			fault = "%s should keep the name" % id
		elif figure.find_child(CARRIED[id], true, false) == null:
			fault = "%s should still have the %s" % [id, CARRIED[id]]
		figure.free()
		CastArt._parts[id] = whole
	return fault


func _fault(figure: NpcFigure, id: String) -> String:
	if figure.find_child(CARRIED[id], true, false) == null:
		return "%s is missing" % CARRIED[id]
	var shut: Node3D = figure.find_child("EyesShut", true, false)
	var triangles: int = 0
	var surfaces: int = 0
	var names: Array[String] = []
	for node: Node in figure.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		names.append(String(node.name))
		surfaces += mesh.get_surface_count()
		triangles += mesh.get_faces().size() / 3
	for part: String in PARTS:
		if part not in names:
			return "no part called %s" % part
	if triangles > MOST_TRIANGLES or surfaces > MOST_SURFACES:
		return "%d triangles and %d surfaces are too many" % [triangles, surfaces]
	var eyes: Node3D = figure.find_child("Eyes", true, false)
	if not eyes.visible or shut.visible:
		return "the eyes should start open"
	CastArt.blink(eyes.get_parent() as Node3D, CastArt.BLINK_EVERY_S - CastArt.BLINK_S * 0.5)
	if eyes.visible or not shut.visible:
		return "the eyes should shut for a blink"
	return ""
