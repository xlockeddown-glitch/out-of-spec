extends RefCounted
## Slice 489: Odile Brack and the Commodore, with their models and with the
## simple bodies they keep when a model cannot be read.

const PARTS: Array[String] = ["Torso", "Head", "Eyes", "EyesShut", "ArmL", "ArmR", "LegL", "LegR", "ForeL", "ForeR", "ShinL", "ShinR"]
const CARRIED: Dictionary[String, String] = {"Whistle": "Upper", "Binoculars": "Upper", "WhistleUp": "Head"}
const MOST_TRIANGLES: int = 30000
const MOST_SURFACES: int = 60
## How far a sole or a palm may be from the footrest or the armrest and still touch it.
const TOUCH_M: float = 0.025
## The same for a hand on the whistle, and for a body that must not move at all.
const GRIP_M: float = 0.01
const STILL_M: float = 0.001
## The simple body's round hand stands this far off the whistle itself.
const HOLD_M: float = 0.03
const SETTINGS_PATH: String = "user://test_cast_art_odile.cfg"
## Everybody these tests pose.
const DAMAGED: Array[String] = ["odile", "tibby", "bram"]


func test_she_has_her_joints_and_carries_her_things() -> String:
	return _in_both_bodies(_check_she_has_her_joints_and_carries_her_things)


func _check_she_has_her_joints_and_carries_her_things() -> String:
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
	if fault == "" and CastArt.has("odile"):
		fault = _size_fault(figure, PARTS)
	if fault == "" and NpcFigure.NAMES["odile"] != "Odile Brack":
		fault = "her tag should say Odile Brack"
	figure.free()
	return fault


func test_she_blinks() -> String:
	return _in_both_bodies(_check_she_blinks)


func _check_she_blinks() -> String:
	if not CastArt.has("odile"):
		return ""  # the simple face does not blink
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
	return _in_both_bodies(_check_she_walks_from_the_hip_and_bends_her_knees)


func _check_she_walks_from_the_hip_and_bends_her_knees() -> String:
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
	return _in_both_bodies(_check_sitting_keeps_feet_and_hands_on_the_chair)


func _check_sitting_keeps_feet_and_hands_on_the_chair() -> String:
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
	figure.free()
	return fault


func test_every_pose_leaves_her_as_she_stood() -> String:
	return _in_both_bodies(_check_every_pose_leaves_her_as_she_stood)


func _check_every_pose_leaves_her_as_she_stood() -> String:
	var figure: NpcFigure = NpcFigure.make("odile")
	var joints: Dictionary[String, Node3D] = _joints(figure)
	var idle: NpcFigure = NpcFigure.make("odile")
	var idle_joints: Dictionary[String, Node3D] = _joints(idle)
	var before: Dictionary[String, Transform3D] = {}
	for joint: String in joints:
		before[joint] = joints[joint].transform
	var fault: String = ""
	for pose: String in FigurePoses.ALL:
		for at_once: bool in [true, false]:
			figure.act(pose, true)
			figure.advance(0.6)
			idle._time = figure._time  # breathing alone is no pose
			idle.advance(0.0)
			var moved: bool = false
			for joint: String in joints:
				moved = moved or not joints[joint].transform.is_equal_approx(idle_joints[joint].transform)
			figure.act("", at_once)
			if not at_once:
				figure.advance(10.0)
			figure._time = 0.0  # the same breath as before
			figure.advance(0.0)
			if not moved:
				fault = "%s should move her" % pose
			for joint: String in joints:
				if not joints[joint].transform.is_equal_approx(before[joint]):
					fault = "her %s is not back where it was after %s" % [joint, pose]
	idle.free()
	figure.free()
	return fault


func test_a_long_step_ends_one_pose_and_starts_the_next() -> String:
	return _in_both_bodies(_check_a_long_step_ends_one_pose_and_starts_the_next)


func _check_a_long_step_ends_one_pose_and_starts_the_next() -> String:
	var figure: NpcFigure = NpcFigure.make("odile")
	var fault: String = ""
	figure.act("sit", true)
	figure.act("wave")
	figure.advance(1.5 / FigurePoses.EASE_PER_S)
	if figure._poses.pose != "wave" or absf(figure._poses.amount - 0.5) > 0.01:
		fault = "after one and a half easings she should be half way into the wave, not %.2f into %s" % [figure._poses.amount, figure._poses.pose]
	figure.act("sit", true)
	figure.act("wave")
	figure.advance(10.0)
	var hand: Vector3 = _palm(figure, 1)
	if fault == "" and (hand.y < _in(figure, figure._arms[1]).origin.y or not figure._legs[0].rotation.is_zero_approx()):
		fault = "one long step should take her from the chair to a wave; her hand is at %s" % hand
	figure.free()
	return fault


func test_one_long_step_poses_her_like_two_short_ones() -> String:
	return _in_both_bodies(_check_one_long_step_poses_her_like_two_short_ones)


func _check_one_long_step_poses_her_like_two_short_ones() -> String:
	var fault: String = ""
	for first: String in FigurePoses.ALL:
		for second: String in FigurePoses.ALL:
			if first == second:
				continue
			var whole: NpcFigure = NpcFigure.make("odile")
			var split: NpcFigure = NpcFigure.make("odile")
			whole.act(first, true)
			split.act(first, true)
			for pose: String in [second, first]:  # There and back again.
				whole.act(pose)
				split.act(pose)
				whole.advance(0.6)
				split.advance(0.2)
				split.advance(0.4)
				var joints: Dictionary[String, Node3D] = _joints(split)
				for joint: String in joints:
					var off: float = _apart(_joints(whole)[joint].transform, joints[joint].transform)
					if fault == "" and off > STILL_M:
						fault = "%s to %s: her %s is %.3f off after one step instead of two" % [first, second, joint, off]
			whole.free()
			split.free()
	return fault


func test_the_whistle_goes_to_her_mouth_and_back() -> String:
	return _in_both_bodies(_check_the_whistle_goes_to_her_mouth_and_back)


func _check_the_whistle_goes_to_her_mouth_and_back() -> String:
	var figure: NpcFigure = NpcFigure.make("odile")
	var hanging: Node3D = figure._upper.get_node("Whistle")
	var up: Node3D = figure._head.get_node("WhistleUp")
	var fault: String = ""
	if up.visible or not hanging.visible:
		fault = "the whistle should hang on its cord until she blows it"
	figure.act("whistle", true)
	if fault == "" and (hanging.visible or not up.visible):
		fault = "she should have the whistle in her mouth, and only there"
	for step: int in 20:  # The hand goes along with every puff.
		var grip: Vector3 = _in(figure, figure._head) * (up.position + (up.get_meta("grip", FigurePoses.GRIP) as Vector3))
		var off: float = _palm(figure, 1).distance_to(grip)
		if fault == "" and off > GRIP_M:
			fault = "her palm is %.3f m from its grip on the whistle" % off
		figure.advance(0.1)
	var gap: float = _gap(_points(figure, figure._arms[1].get_node("ForeR")), _whistle_box(figure, up))
	if fault == "" and gap > HOLD_M:
		fault = "her hand is %.3f m from the whistle itself" % gap
	figure.act("")
	for step: int in 30:
		figure.advance(0.05)
	if fault == "" and (up.visible or not hanging.visible):
		fault = "the whistle should be back on its cord"
	figure.free()
	return fault


func test_she_waves_above_her_shoulder_and_swims_level() -> String:
	return _in_both_bodies(_check_she_waves_above_her_shoulder_and_swims_level)


func _check_she_waves_above_her_shoulder_and_swims_level() -> String:
	var figure: NpcFigure = NpcFigure.make("odile")
	figure.act("wave", true)
	var hand: Vector3 = _palm(figure, 1)
	var shoulder: Vector3 = _in(figure, figure._arms[1]).origin
	var fault: String = "" if hand.y > shoulder.y and hand.x > shoulder.x else "her waving hand is at %s" % hand
	figure.act("swim", true)
	var spine: Vector3 = _in(figure, figure._upper).basis * Vector3.UP
	if fault == "" and spine.z > -0.85:
		fault = "a swimmer lies down, head first: %s" % spine
	figure.free()
	return fault


func test_the_stroke_sweeps_and_reduced_effects_rest_it() -> String:
	return _in_both_bodies(_check_the_stroke_sweeps_and_reduced_effects_rest_it)


func _check_the_stroke_sweeps_and_reduced_effects_rest_it() -> String:
	var figure: NpcFigure = NpcFigure.make("odile")
	figure.act("swim", true)
	var fault: String = ""
	# Measured from the upper body, so nothing but the stroke itself counts.
	var hands: Array[AABB] = [AABB(_reach(figure, 0), Vector3.ZERO), AABB(_reach(figure, 1), Vector3.ZERO)]
	var kick := Vector2(INF, -INF)
	for step: int in 40:
		figure.advance(FigurePoses.STROKE_S / 40.0)
		for i: int in 2:
			hands[i] = hands[i].expand(_reach(figure, i))
		kick = Vector2(minf(kick.x, figure._legs[0].rotation.x), maxf(kick.y, figure._legs[0].rotation.x))
	for hand: AABB in hands:
		if hand.size.y < 0.35 or hand.size.x < 0.12:
			fault = "each hand should reach ahead and sweep wide, not just %s" % hand.size
	if fault == "" and kick.y - kick.x < 0.25:
		fault = "her legs should kick, not just %.2f" % (kick.y - kick.x)
	figure.advance(FigurePoses.STROKE_S * 0.4)
	GameSettings.set_reduced_effects(true)
	figure.advance(0.1)
	var fresh: NpcFigure = NpcFigure.make("odile")
	fresh.act("swim", true)
	for step: int in 10:
		for i: int in 2:
			if fault == "" and _reach(figure, i).distance_to(_reach(fresh, i)) > STILL_M:
				fault = "with reduced effects hand %d should rest in the first stroke, not at %s" % [i, _reach(figure, i)]
			if fault == "" and absf(figure._legs[i].rotation.x - fresh._legs[i].rotation.x) > STILL_M:
				fault = "with reduced effects leg %d should rest too" % i
		figure.advance(0.23)
	fresh.free()
	figure.free()
	return fault


func test_breath_steps_and_moods_do_not_move_a_swimmer() -> String:
	return _in_both_bodies(_check_breath_steps_and_moods_do_not_move_a_swimmer)


func _check_breath_steps_and_moods_do_not_move_a_swimmer() -> String:
	var figure: NpcFigure = NpcFigure.make("odile")
	figure.act("swim", true)
	var fault: String = ""
	var parts: Array[Node3D] = [figure._body, figure._upper, figure._legs[0], figure._legs[1]]
	var start: Array[Vector3] = []
	for part: Node3D in parts:
		start.append(_in(figure, part).origin)
	for mood: String in ["neutral", "excited", "happy", "grumpy", "worried"]:
		for speed: float in [0.0, 1.0]:
			figure.set_mood(mood)
			figure.speed_mps = speed
			for step: int in 20:
				figure.advance(0.09)
				for i: int in parts.size():
					var off: float = _in(figure, parts[i]).origin.distance_to(start[i])
					if fault == "" and off > STILL_M:
						fault = "her %s slid %.3f m, %s at %.0f m/s" % [parts[i].name, off, mood, speed]
	figure.free()
	return fault


func test_tibbys_tea_stays_level_in_every_pose() -> String:
	return _in_both_bodies(_check_tibbys_tea_stays_level_in_every_pose)


func _check_tibbys_tea_stays_level_in_every_pose() -> String:
	var figure: NpcFigure = NpcFigure.make("tibby")
	var cup: Node3D = figure.find_child("Teacup", true, false)
	var fault: String = "" if cup != null else "Tibby has no teacup"
	for pose: String in FigurePoses.ALL if cup != null else []:
		figure.act("", true)
		figure.act(pose)
		for step: int in 8:
			figure.advance(0.07)
			var up: Vector3 = (_in(figure, cup).basis * Vector3.UP).normalized()
			if fault == "" and up.y < 0.999:
				fault = "the tea tilts during %s: up is %s" % [pose, up]
	figure.free()
	return fault


func test_others_can_sit_without_knees() -> String:
	return _in_both_bodies(_check_others_can_sit_without_knees)


func _check_others_can_sit_without_knees() -> String:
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
	return _in_both_bodies(_check_commodore)


func test_without_his_model_the_commodore_is_the_simple_fish() -> String:
	return _in_both_bodies(_check_commodore_without_his_model)


func _check_commodore_without_his_model() -> String:
	var path: String = PuckerCommodore.model_path
	var fault: String = ""
	# No file at all, and a model that is not a fish.
	for other: String in ["res://assets/voxels_cute/no_such_fish.glb", CastArt.PATH % "odile"]:
		PuckerCommodore.model_path = other
		var fish: PuckerCommodore = PuckerCommodore.make()
		var meshes: Array[Node] = fish.find_children("*", "MeshInstance3D", true, false)
		if meshes.size() != PuckerCommodore.PARTS.size():
			fault = "%d parts instead of the simple fish's %d, with %s" % [meshes.size(), PuckerCommodore.PARTS.size(), other]
		for node: MeshInstance3D in meshes:
			if node.mesh.resource_path != "":
				fault = "%s comes from a model, with %s" % [node.name, other]
		fish.free()
		if fault == "":
			fault = _check_commodore()
	PuckerCommodore.model_path = path
	return fault


func _check_commodore() -> String:
	var fish: PuckerCommodore = PuckerCommodore.make()
	var fault: String = ""
	for part: String in ["Body", "Dorsal", "Tail", "FinL", "FinR", "Bubble"]:
		if fish.find_child(part, true, false) == null:
			fault = "the Commodore has no " + part
	if fault == "":
		fault = _size_fault(fish, [])
	for reduced: bool in [false, true]:
		if fault != "":
			break
		GameSettings.set_reduced_effects(reduced)
		var tail: Dictionary[float, bool] = {}
		var bubbles: int = 0
		for step: int in 100:
			fish.advance(0.05)
			tail[snappedf(fish.find_child("Tail", true, false).rotation.y, 0.01)] = true
			bubbles += 1 if fish.find_child("Bubble", true, false).visible else 0
		if reduced and (tail.size() != 1 or bubbles > 0):
			fault = "he should hold still when effects are reduced"
		elif not reduced and (tail.size() < 10 or bubbles == 0):
			fault = "he should fan his tail and blow a bubble"
		elif bubbles > 60:
			fault = "one bubble now and then, not %d steps of 100" % bubbles
	GameSettings.set_reduced_effects(false)
	fish.free()
	return fault


## Runs a check with the models and then with all of them damaged, as spoiled files would be, with
## full effects and settings of its own.
func _in_both_bodies(check: Callable) -> String:
	var settings: String = GameSettings.path
	var fish: String = PuckerCommodore.model_path
	var whole: Dictionary[String, Dictionary] = {}
	var problem: String = ""
	for id: String in DAMAGED:
		if not CastArt.has(id):
			return "the model of %s should be readable" % id
		whole[id] = CastArt._parts[id]
	GameSettings.path = SETTINGS_PATH
	for damaged: bool in [false, true]:
		if damaged:
			PuckerCommodore.model_path = "res://assets/voxels_cute/no_such_fish.glb"
			for id: String in DAMAGED:
				CastArt._parts[id] = {}
		GameSettings.set_reduced_effects(false)
		var fault: String = check.call()
		if fault != "" and problem == "":
			problem = "%s: %s" % ["without the models" if damaged else "with the models", fault]
	for id: String in DAMAGED:
		CastArt._parts[id] = whole[id]
	PuckerCommodore.model_path = fish
	DirAccess.remove_absolute(SETTINGS_PATH)
	GameSettings.path = settings
	return problem


## The farthest that a joint's place, or the tip of one of its axes, is from the other's.
func _apart(one: Transform3D, other: Transform3D) -> float:
	var most: float = one.origin.distance_to(other.origin)
	for axis: int in 3:
		most = maxf(most, one.basis[axis].distance_to(other.basis[axis]))
	return most


func _joints(figure: NpcFigure) -> Dictionary[String, Node3D]:
	var joints: Dictionary[String, Node3D] = {"body": figure._body, "upper body": figure._upper, "head": figure._head}
	for i: int in 2:
		var end: String = "L" if i == 0 else "R"
		joints["arm " + end] = figure._arms[i]
		joints["leg " + end] = figure._legs[i]
		joints["forearm " + end] = figure._arms[i].get_node("Fore" + end)
		joints["shin " + end] = figure._legs[i].get_node("Shin" + end)
	return joints


## Odile's palm `i`, from the figure's origin.
func _palm(figure: NpcFigure, i: int) -> Vector3:
	var fore: Node3D = figure._arms[i].get_node("ForeL" if i == 0 else "ForeR")
	return _in(figure, fore) * (FigurePoses.PALM["odile"] * Vector3(NpcFigure.SIDES[i], 1, 1))


## The same from her upper body.
func _reach(figure: NpcFigure, i: int) -> Vector3:
	return _in(figure, figure._upper).affine_inverse() * _palm(figure, i)


func _whistle_box(figure: NpcFigure, whistle: Node3D) -> AABB:
	if whistle is MeshInstance3D:
		return _in(figure, whistle) * (whistle as MeshInstance3D).get_aabb()
	return _box(figure, whistle)


## How far the nearest point stands from the box.
func _gap(points: PackedVector3Array, box: AABB) -> float:
	var least: float = INF
	for point: Vector3 in points:
		least = minf(least, point.distance_to(point.clamp(box.position, box.end)))
	return least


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
