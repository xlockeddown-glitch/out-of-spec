extends RefCounted
## Slice 474: the six B Shift people wear modelled bodies, and keep their simple
## clay ones when a model cannot be read.

const PARTS: Array[String] = ["Torso", "Head", "Eyes", "EyesShut", "ArmL", "ArmR", "LegL", "LegR"]
const CARRIED: Dictionary[String, String] = {
	"aggie": "SideBraid", "bertram": "CooksHat", "juniper": "PointingHand", "wendell": "Ruler", "philippa": "RedPencil", "chet": "NeonVest"}
## The joint each mark hangs on, so it moves with that hand or head.
const HELD_BY: Dictionary[String, String] = {
	"aggie": "Head", "bertram": "Head", "juniper": "ArmL", "wendell": "ArmR", "philippa": "Head", "chet": "Upper"}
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


func test_wendells_ruler_never_covers_his_letter() -> String:
	var wendell: NpcFigure = NpcFigure.make("wendell")
	var ruler: Rect2 = _seen_from_ahead(wendell, "Ruler")
	var letter: Rect2 = _seen_from_ahead(wendell, "PocketB")
	wendell.free()
	return "" if letter.has_area() and ruler.has_area() and not ruler.intersects(letter) else "the ruler %s is in front of the B %s" % [ruler, letter]


## The room a part takes up when you look straight at its owner.
func _seen_from_ahead(figure: NpcFigure, part: String) -> Rect2:
	var node := figure.find_child(part, true, false) as MeshInstance3D
	if node == null:
		return Rect2()
	var way: Transform3D = node.transform
	var above: Node = node.get_parent()
	while above != figure:
		way = (above as Node3D).transform * way
		above = above.get_parent()
	var box: AABB = way * node.get_aabb()
	return Rect2(box.position.x, box.position.y, box.size.x, box.size.y)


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
	var holder: String = String(figure.find_child(CARRIED[id], true, false).get_parent().name)
	if holder != HELD_BY[id]:
		return "%s hangs on %s, not on %s" % [CARRIED[id], holder, HELD_BY[id]]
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
