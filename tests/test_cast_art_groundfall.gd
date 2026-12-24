extends RefCounted
## Slice 466: Tamsin, Ferro, Posy, Dov and Quade wear modelled bodies, and keep
## a simple one when a model cannot be read.

const PARTS: Array[String] = ["Torso", "Head", "Eyes", "EyesShut", "ArmL", "ArmR", "LegL", "LegR"]
## What each is known by, and the joint it hangs on, so it moves with that hand or head.
const MARKS: Dictionary[String, Dictionary] = {
	"tamsin": {"Clipboard": "Upper"},
	"ferro": {"Spanner": "ArmL", "LaundryBag": "Upper"},
	"posy": {"SeedlingJar": "Upper", "SunHat": "Head", "SideBraid": "Head"},
	"dov": {"FoldedArms": "Upper"},
	"quade": {"StewardCap": "Head"},
}
## Both arms are busy, so they stay where they were made through a walk and every mood.
const ARMS_FULL: Array[String] = ["tamsin", "posy", "dov"]
const MOST_TRIANGLES: int = 30000
const MOST_SURFACES: int = 60


func test_each_wears_a_modelled_body() -> String:
	for id: String in MARKS:
		if not CastArt.has(id):
			return "%s should have a modelled body" % id
		var figure: NpcFigure = NpcFigure.make(id)
		var fault: String = _fault(figure, id)
		figure.free()
		if fault != "":
			return "%s: %s" % [id, fault]
	return ""


func test_full_arms_hold_still_through_every_mood() -> String:
	for id: String in ARMS_FULL:
		var figure: NpcFigure = NpcFigure.make(id)
		var fault: String = ""
		for mood: String in NpcFigure.SYMBOLS:
			figure.set_mood(mood)
			for i: int in 12:
				figure.advance(0.1)
			for arm: String in ["ArmL", "ArmR"]:
				if not (figure.find_child(arm, true, false) as Node3D).rotation.is_zero_approx():
					fault = "%s lets go of what they hold when %s" % [arm, mood]
		figure.free()
		if fault != "":
			return "%s: %s" % [id, fault]
	return ""


## Damages each model in turn, as a spoiled file would, and puts it back.
func test_without_a_model_each_keeps_a_body_and_a_name() -> String:
	var fault: String = ""
	for id: String in MARKS:
		if not CastArt.has(id):
			return "%s's model should be readable" % id
		var whole: Dictionary = CastArt._parts[id]
		CastArt._parts[id] = {}
		var figure: NpcFigure = NpcFigure.make(id)
		if figure.find_child("EyesShut", true, false) != null or figure.find_children("*", "MeshInstance3D", true, false).is_empty():
			fault = "%s should wear the simple body" % id
		elif (figure.get_node(^"NameTag") as Label3D).text != NpcFigure.NAMES[id]:
			fault = "%s should keep the name" % id
		figure.free()
		CastArt._parts[id] = whole
	return fault


func _fault(figure: NpcFigure, id: String) -> String:
	var shut: Node3D = figure.find_child("EyesShut", true, false)
	for mark: String in MARKS[id]:
		var held: Node = figure.find_child(mark, true, false)
		if held == null:
			return "%s is missing" % mark
		if String(held.get_parent().name) != MARKS[id][mark]:
			return "%s hangs on %s, not on %s" % [mark, held.get_parent().name, MARKS[id][mark]]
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
