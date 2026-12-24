extends RefCounted
## Slice 496: Pru wears a modelled body, and a simple rounded one when it cannot be read. In both
## her long ruler is strapped to her back, and her arms stay round the posters in every mood.

const PARTS: Array[String] = ["Torso", "Head", "Eyes", "EyesShut", "ArmL", "ArmR", "LegL", "LegR"]
const MOODS: Array[String] = ["neutral", "happy", "grumpy", "worried", "excited"]
const MOST_TRIANGLES: int = 30000
const MOST_SURFACES: int = 60
## How far an arm may turn before its hand goes through the paper, rad.
const MOST_ARM_TURN: float = 0.08


func test_she_wears_a_modelled_body() -> String:
	if not CastArt.has("pru"):
		return "Pru should have a modelled body"
	var figure: NpcFigure = NpcFigure.make("pru")
	var fault: String = _body_fault(figure)
	figure.free()
	return fault


func test_the_ruler_is_on_her_back_and_the_posters_in_front() -> String:
	var figure: NpcFigure = NpcFigure.make("pru")
	var ruler: Vector3 = _in_figure(figure, "Kerning")
	var posters: Vector3 = _in_figure(figure, "Posters")
	figure.free()
	if not ruler.is_finite() or not posters.is_finite():
		return "she needs both a ruler and posters"
	if ruler.z < 0.15:
		return "the ruler should be behind her, not at %.2f m" % ruler.z
	if posters.z > -0.15:
		return "the posters should be in front of her, not at %.2f m" % posters.z
	return ""


func test_her_arms_stay_round_the_posters() -> String:
	for mood: String in MOODS:
		for speed: float in [0.0, 1.4]:
			var figure: NpcFigure = NpcFigure.make("pru")
			figure.set_mood(mood)
			figure.speed_mps = speed
			var fault: String = ""
			for step: int in 12:
				figure.advance(0.07)
				for arm: Node3D in figure._arms:
					if arm.rotation.length() > MOST_ARM_TURN:
						fault = "an arm turns %.2f rad when %s at %.1f m/s" % [arm.rotation.length(), mood, speed]
				if figure._head.rotation.x < -0.06 or figure._head.rotation.x > 0.13:
					fault = "her head nods %.2f rad into the ruler or the paper when %s" % [figure._head.rotation.x, mood]
			figure.free()
			if fault != "":
				return fault
	return ""


## Damages her model, as a spoiled file would, and puts it back.
func test_without_her_model_she_holds_the_same_things_the_same_way() -> String:
	if not CastArt.has("pru"):
		return "Pru's model should be readable"
	var whole: Dictionary = CastArt._parts["pru"]
	CastArt._parts["pru"] = {}
	var figure: NpcFigure = NpcFigure.make("pru")
	var fault: String = "" if figure.find_child("EyesShut", true, false) == null else "she should wear the simple body"
	if (figure.get_node(^"NameTag") as Label3D).text != NpcFigure.NAMES["pru"]:
		fault = "she should keep her name"
	figure.free()
	if fault == "":
		fault = test_the_ruler_is_on_her_back_and_the_posters_in_front()
	if fault == "":
		fault = test_her_arms_stay_round_the_posters()
	CastArt._parts["pru"] = whole
	return fault


## The middle of a part, measured from the figure's own feet.
func _in_figure(figure: NpcFigure, part: String) -> Vector3:
	var node: Node3D = figure.find_child(part, true, false) as Node3D
	if node == null:
		return Vector3.INF
	var at: Vector3 = (node as MeshInstance3D).mesh.get_aabb().get_center()
	while node != figure:
		at = node.transform * at
		node = node.get_parent() as Node3D
	return at


func _body_fault(figure: NpcFigure) -> String:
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
