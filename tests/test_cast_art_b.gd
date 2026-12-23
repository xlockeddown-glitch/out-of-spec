extends RefCounted
## Slice 465: Roz, Tibby, Rick, Nana and Bunting wear modelled bodies in the cute look and keep
## their box bodies in the plain one.

const PARTS: Array[String] = ["Torso", "Head", "Eyes", "EyesShut", "ArmL", "ArmR", "LegL", "LegR"]
const CARRIED: Dictionary[String, String] = {
	"roz": "SunHat", "tibby": "Teacup", "rill": "HoseCoil", "nana": "Goggles", "bunting": "Megaphone"}
const MOST_TRIANGLES: int = 30000
const MOST_SURFACES: int = 60


func test_each_wears_the_right_body_for_the_look() -> String:
	for id: String in CARRIED:
		if CastArt.has(id) != CuteLook.enabled():
			return "%s should have a modelled body only in the cute look" % id
		var figure: NpcFigure = NpcFigure.make(id)
		var fault: String = _fault(figure, id)
		figure.free()
		if fault != "":
			return "%s: %s" % [id, fault]
	return ""


func _fault(figure: NpcFigure, id: String) -> String:
	if figure.find_child(CARRIED[id], true, false) == null:
		return "%s is missing" % CARRIED[id]
	var shut: Node3D = figure.find_child("EyesShut", true, false)
	if not CuteLook.enabled():
		return "" if shut == null else "the plain look should keep the box body"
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
