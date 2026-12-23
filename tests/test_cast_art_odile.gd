extends RefCounted
## Slice 489: Odile Brack and the Commodore, before slice 481 puts them in the game. Both looks.

const PARTS: Array[String] = ["Torso", "Head", "Eyes", "EyesShut", "ArmL", "ArmR", "LegL", "LegR", "ForeL", "ForeR", "ShinL", "ShinR"]
const CARRIED: Dictionary[String, String] = {"Whistle": "Upper", "Binoculars": "Upper", "WhistleUp": "Head"}
const MOST_TRIANGLES: int = 30000
const MOST_SURFACES: int = 60
## How far a sole or a palm may be from the footrest or the armrest and still touch it.
const TOUCH_M: float = 0.025


func test_she_has_her_joints_and_carries_her_things() -> String:
	var figure: NpcFigure = NpcFigure.make("odile")
	var fault: String = ""
	for thing: String in CARRIED:
		var node: Node3D = figure.find_child(thing, true, false)
		if node == null or node.get_parent() != (figure._upper if CARRIED[thing] == "Upper" else figure._head):
			fault = "%s should hang on her %s" % [thing, CARRIED[thing]]
	for i: int in 2:
		var end: String = "L" if i == 0 else "R"
		if not (figure._arms[i].has_node("Fore" + end) and figure._legs[i].has_node("Shin" + end)):
			fault = "she needs an elbow and a knee on side " + end
	if fault == "" and CuteLook.enabled():
		fault = _size_fault(figure, PARTS)
	if fault == "" and NpcFigure.NAMES["odile"] != "Odile Brack":
		fault = "her tag should say Odile Brack"
	figure.free()
	return fault


func test_she_blinks() -> String:
	if not CuteLook.enabled():
		return ""  # the plain faces do not blink
	var figure: NpcFigure = NpcFigure.make("odile")
	var eyes: Node3D = figure.find_child("Eyes", true, false)
	var lids: Node3D = figure.find_child("EyesShut", true, false)
	var shut: int = 0
	var both: int = 0
	for step: int in 100:
		figure.advance(0.05)
		shut += 0 if eyes.visible else 1
		both += 1 if eyes.visible == lids.visible else 0
	figure.free()
	if both > 0:
		return "her eyes were open and shut at once, or neither, in %d steps" % both
	return "" if shut > 0 and shut <= 10 else "her eyes were shut in %d of 100 steps" % shut


func test_she_walks_from_the_hip_and_bends_her_knees() -> String:
	var figure: NpcFigure = NpcFigure.make("odile")
	figure.speed_mps = 1.0
	var swung: float = 0.0
	var bent: float = 0.0
	for step: int in 60:
		figure.advance(0.05)
		swung = maxf(swung, absf(figure._legs[0].rotation.x))
		bent = maxf(bent, absf((figure._legs[0].get_node("ShinL") as Node3D).rotation.x))
	figure.speed_mps = 0.0
	figure.advance(0.05)
	var still: bool = figure._legs[0].rotation.is_zero_approx() and (figure._legs[0].get_node("ShinL") as Node3D).rotation.is_zero_approx()
	figure.free()
	if swung < NpcFigure.STRIDE_TURN * 0.9 or bent < 0.4:
		return "her thigh swung %.2f and her knee bent %.2f" % [swung, bent]
	return "" if still else "her legs should be straight again when she stops"


func test_sitting_keeps_feet_and_hands_on_the_chair() -> String:
	var figure: NpcFigure = NpcFigure.make("odile")
	figure.act("sit", true)
	var fault: String = ""
	for time: int in 3:
		for i: int in 2:
			var end: String = "L" if i == 0 else "R"
			var side: float = NpcFigure.SIDES[i]
			var foot: AABB = _box(figure, figure._legs[i].get_node("Shin" + end))
			var thigh: Vector3 = _in(figure, figure._legs[i]).basis * Vector3.DOWN
			var arm: Node3D = figure._arms[i].get_node("Fore" + end)
			var palm: Vector3 = _in(figure, arm) * (FigurePoses.PALM["odile"] * Vector3(side, 1, 1))
			var rest := Vector3(side * FigurePoses.ARMREST.x, FigurePoses.ARMREST.y + FigurePoses.PALM_M, FigurePoses.ARMREST.z)
			var hand: float = _lowest_near(figure, arm, rest)
			if absf(foot.position.y) > TOUCH_M:
				fault = "sole %s is at %.3f m, not on the footrest" % [end, foot.position.y]
			elif thigh.z > -0.9:
				fault = "thigh %s should lie level and point ahead: %s" % [end, thigh]
			elif palm.distance_to(rest) > TOUCH_M:
				fault = "palm %s is at %s, not on its armrest" % [end, palm]
			elif absf(hand - FigurePoses.ARMREST.y) > TOUCH_M:
				fault = "the underside of hand %s is at %.3f m, not on the armrest" % [end, hand]
		figure.advance(0.7)
	figure.act("", true)
	figure.advance(0.1)
	if fault == "" and absf(_in(figure, figure._legs[0]).basis.get_euler().x) > 0.01:
		fault = "she should stand straight again afterwards"
	figure.free()
	return fault


func test_the_whistle_goes_to_her_mouth_and_back() -> String:
	var figure: NpcFigure = NpcFigure.make("odile")
	var hanging: Node3D = figure._upper.get_node("Whistle")
	var up: Node3D = figure._head.get_node("WhistleUp")
	var fault: String = ""
	if up.visible or not hanging.visible:
		fault = "the whistle should hang on its cord until she blows it"
	figure.act("whistle", true)
	var hand: Vector3 = _in(figure, figure._arms[1].get_node("ForeR")) * FigurePoses.PALM["odile"]
	var mouth: Vector3 = _in(figure, up).origin
	if fault == "" and (hanging.visible or not up.visible):
		fault = "she should have the whistle in her mouth, and only there"
	elif fault == "" and hand.distance_to(mouth) > 0.10:
		fault = "her hand is %.2f m from the whistle" % hand.distance_to(mouth)
	figure.act("")
	for step: int in 30:
		figure.advance(0.05)
	if fault == "" and (up.visible or not hanging.visible):
		fault = "the whistle should be back on its cord"
	figure.free()
	return fault


func test_she_waves_above_her_shoulder_and_swims_level() -> String:
	var figure: NpcFigure = NpcFigure.make("odile")
	figure.act("wave", true)
	var hand: Vector3 = _in(figure, figure._arms[1].get_node("ForeR")) * FigurePoses.PALM["odile"]
	var shoulder: Vector3 = _in(figure, figure._arms[1]).origin
	var fault: String = "" if hand.y > shoulder.y and hand.x > shoulder.x else "her waving hand is at %s" % hand
	figure.act("swim", true)
	var spine: Vector3 = _in(figure, figure._upper).basis * Vector3.UP
	var reach: Dictionary[float, bool] = {}
	for step: int in 34:
		figure.advance(0.1)
		reach[snappedf((_in(figure, figure._arms[1].get_node("ForeR")) * FigurePoses.PALM["odile"]).z, 0.01)] = true
	if fault == "" and spine.z > -0.85:
		fault = "a swimmer lies down, head first: %s" % spine
	elif fault == "" and GameSettings.reduced_effects() != (reach.size() == 1):
		fault = "her arms should sweep, unless effects are reduced"
	figure.free()
	return fault


func test_others_can_sit_without_knees() -> String:
	var figure: NpcFigure = NpcFigure.make("bram")
	var stood: AABB = _box(figure, figure._legs[0])
	figure.act("sit", true)
	var leg: AABB = _box(figure, figure._legs[0])
	figure.act("", true)
	figure.advance(0.0)
	var after: AABB = _box(figure, figure._legs[0])
	figure.free()
	if absf(leg.position.y - FigurePoses.SEAT_M) > TOUCH_M:
		return "Bram's legs lie at %.2f m, and the seat is at %.2f m" % [leg.position.y, FigurePoses.SEAT_M]
	if -leg.position.z < stood.size.y * 0.7:
		return "Bram's legs should point ahead of the chair, not to %.2f m" % leg.position.z
	return "" if after.is_equal_approx(stood) else "Bram should stand as he did before"


func test_the_commodore_has_moving_fins_and_one_bubble() -> String:
	var fish: PuckerCommodore = PuckerCommodore.make()
	var body: Node3D = fish.find_child("Body", true, false)
	var fault: String = ""
	for part: String in ["Dorsal", "Tail", "FinL", "FinR", "Bubble"]:
		if body == null or fish.find_child(part, true, false) == null:
			fault = "the Commodore has no " + part
	if fault == "" and CuteLook.enabled():
		fault = _size_fault(fish, [])
	if fault == "":
		var tail: Dictionary[float, bool] = {}
		var bubbles: int = 0
		for step: int in 100:
			fish.advance(0.05)
			tail[snappedf(fish.find_child("Tail", true, false).rotation.y, 0.01)] = true
			bubbles += 1 if fish.find_child("Bubble", true, false).visible else 0
		var still: bool = tail.size() == 1 and bubbles == 0
		if GameSettings.reduced_effects() != still:
			fault = "he should fan his tail and blow a bubble, unless effects are reduced"
		elif not still and bubbles > 60:
			fault = "one bubble now and then, not %d steps of 100" % bubbles
	fish.free()
	return fault


func _in(root: Node3D, node: Node3D) -> Transform3D:
	var at := Transform3D.IDENTITY
	while node != root:
		at = node.transform * at
		node = node.get_parent()
	return at


func _points(root: Node3D, joint: Node3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	for node: Node in joint.find_children("*", "MeshInstance3D", true, false):
		points.append_array(_in(root, node) * (node as MeshInstance3D).mesh.get_faces())
	return points


func _box(root: Node3D, joint: Node3D) -> AABB:
	var points: PackedVector3Array = _points(root, joint)
	var box := AABB(points[0], Vector3.ZERO)
	for point: Vector3 in points:
		box = box.expand(point)
	return box


func _lowest_near(root: Node3D, joint: Node3D, at: Vector3) -> float:
	var low: float = INF
	for point: Vector3 in _points(root, joint):
		if Vector2(point.x - at.x, point.z - at.z).length() < 0.05:
			low = minf(low, point.y)
	return low


func _size_fault(root: Node3D, parts: Array[String]) -> String:
	var triangles: int = 0
	var surfaces: int = 0
	var names: Array[String] = []
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		names.append(String(node.name))
		surfaces += mesh.get_surface_count()
		triangles += mesh.get_faces().size() / 3
	for part: String in parts:
		if part not in names:
			return "no part called " + part
	if triangles > MOST_TRIANGLES or surfaces > MOST_SURFACES:
		return "%d triangles and %d surfaces are too many" % [triangles, surfaces]
	return ""
