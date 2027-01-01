extends RefCounted
## Slice 419: the people of the story quests in their own shapes.

## The simple bodies for a missing model file, standing, in meters as measured in slice 592:
## [width, top and depth of the whole body; middle of the left arm; middle of the right arm;
## the middle of each part beyond SIMPLE_PARTS; what the left and the right hand hold].
const SIMPLE := {
	"tamsin": [Vector3(0.637, 1.520, 0.714), Vector3(-0.133, 0.825, -0.153), Vector3(0.134, 0.831, -0.153), {"Upper/Clipboard": Vector3(0.000, 0.840, -0.208)}, ["Clipboard", "Clipboard"]],
	"ferro": [Vector3(0.940, 1.627, 1.011), Vector3(-0.296, 0.811, -0.157), Vector3(0.289, 0.818, -0.131), {"ArmL/Spanner": Vector3(-0.223, 0.846, -0.340), "Upper/LaundryBag": Vector3(0.156, 0.815, 0.344)}, ["Spanner", "LaundryBag"]],
	"posy": [Vector3(0.808, 1.398, 0.824), Vector3(-0.156, 0.640, -0.149), Vector3(0.156, 0.640, -0.149), {"Head/SunHat": Vector3(0.004, 1.123, 0.065), "Head/SideBraid": Vector3(0.204, 0.723, -0.119), "Upper/SeedlingJar": Vector3(0.000, 0.661, -0.275), "SeedlingJar/Glass": Vector3(0.000, 0.581, -0.275)}, ["SeedlingJar", "SeedlingJar"]],
	"dov": [Vector3(0.677, 1.777, 0.703), Vector3(-0.213, 1.028, -0.034), Vector3(0.213, 1.028, -0.034), {"Upper/FoldedArms": Vector3(-0.000, 0.974, -0.156)}, ["FoldedArms", "FoldedArms"]],
	"quade": [Vector3(0.627, 1.579, 0.595), Vector3(-0.218, 0.754, -0.012), Vector3(0.218, 0.754, -0.012), {"Head/StewardCap": Vector3(0.000, 1.453, 0.039)}, ["", ""]],
	"aggie": [Vector3(1.022, 1.535, 0.674), Vector3(-0.322, 0.739, -0.019), Vector3(0.322, 0.739, -0.019), {"Head/SideBraid": Vector3(0.199, 0.889, -0.157)}, ["", ""]],
	"wendell": [Vector3(0.625, 1.609, 0.688), Vector3(-0.145, 0.871, -0.128), Vector3(0.209, 0.919, -0.136), {"ArmL/Cards": Vector3(-0.073, 0.849, -0.284), "ArmR/Ruler": Vector3(0.165, 0.939, -0.297)}, ["Cards", "Ruler"]],
	"juniper": [Vector3(0.750, 1.443, 0.522), Vector3(-0.228, 1.023, -0.010), Vector3(0.236, 0.698, -0.016), {"ArmL/PointingHand": Vector3(-0.303, 1.307, -0.022)}, ["PointingHand", ""]],
	"philippa": [Vector3(0.587, 1.576, 0.670), Vector3(-0.120, 0.766, -0.141), Vector3(0.120, 0.766, -0.141), {"Head/RedPencil": Vector3(0.005, 1.395, 0.070)}, ["", ""]],
	"bertram": [Vector3(0.879, 1.816, 0.808), Vector3(-0.198, 0.843, -0.169), Vector3(0.198, 0.843, -0.169), {"Head/CooksHat": Vector3(0.030, 1.519, 0.096)}, ["", ""]],
	"chet": [Vector3(0.754, 1.606, 0.629), Vector3(-0.256, 0.744, -0.003), Vector3(0.256, 0.744, -0.003), {"Upper/NeonVest": Vector3(0.000, 0.812, -0.004)}, ["", ""]],
	"merritt": [Vector3(0.584, 1.797, 0.650), Vector3(-0.131, 0.986, -0.127), Vector3(0.131, 1.001, -0.143), {"Head/PillboxCap": Vector3(0.039, 1.708, 0.035)}, ["", ""]],
	"aurelia": [Vector3(0.632, 1.662, 0.736), Vector3(-0.140, 0.848, -0.169), Vector3(0.141, 0.858, -0.166), {"Upper/GuestBook": Vector3(0.000, 0.825, -0.245)}, ["GuestBook", "GuestBook"]],
	"taddy": [Vector3(0.692, 1.591, 0.746), Vector3(-0.182, 0.885, -0.160), Vector3(0.219, 0.772, -0.030), {"ArmL/NightBook": Vector3(-0.045, 0.877, -0.238), "ArmR/NightLamp": Vector3(0.275, 0.419, -0.095)}, ["NightBook", "NightLamp"]],
	"leopold": [Vector3(0.821, 1.583, 0.677), Vector3(-0.211, 0.808, -0.148), Vector3(0.211, 0.808, -0.148), {"Upper/Towels": Vector3(0.000, 0.805, -0.345)}, ["Towels", "Towels"]],
	"hester": [Vector3(0.568, 1.420, 0.582), Vector3(-0.188, 0.638, -0.012), Vector3(0.188, 0.638, -0.012), {}, ["", ""]],
	"desmond": [Vector3(0.598, 1.759, 0.594), Vector3(-0.202, 0.902, -0.012), Vector3(0.202, 0.902, -0.012), {}, ["", ""]],
	"umbra_member": [Vector3(0.578, 1.460, 0.582), Vector3(-0.193, 0.675, -0.012), Vector3(0.193, 0.675, -0.012), {}, ["", ""]],
	"edda": [Vector3(0.588, 1.710, 0.582), Vector3(-0.197, 0.874, -0.012), Vector3(0.197, 0.874, -0.012), {}, ["", ""]],
	"tallulah": [Vector3(0.578, 1.430, 0.582), Vector3(-0.193, 0.648, -0.012), Vector3(0.193, 0.648, -0.012), {}, ["", ""]],
	"zaza": [Vector3(0.557, 1.430, 0.582), Vector3(-0.183, 0.660, -0.012), Vector3(0.183, 0.660, -0.012), {}, ["", ""]],
	"bruno": [Vector3(0.698, 1.658, 0.619), Vector3(-0.252, 0.794, -0.012), Vector3(0.252, 0.794, -0.012), {}, ["", ""]],
	"flip": [Vector3(0.568, 1.510, 0.582), Vector3(-0.188, 0.728, -0.012), Vector3(0.188, 0.728, -0.012), {}, ["", ""]],
	"dell": [Vector3(0.558, 1.510, 0.582), Vector3(-0.183, 0.728, -0.012), Vector3(0.183, 0.728, -0.012), {}, ["", ""]],
	"gus": [Vector3(0.618, 1.520, 0.582), Vector3(-0.213, 0.726, -0.012), Vector3(0.213, 0.726, -0.012), {}, ["", ""]],
	"nettie": [Vector3(0.588, 1.450, 0.582), Vector3(-0.198, 0.675, -0.012), Vector3(0.198, 0.675, -0.012), {}, ["", ""]],
}
const SIMPLE_PARTS: Array[String] = ["ArmL/Arm0", "ArmR/Arm1", "Head/Face", "LegL/Leg0", "LegR/Leg1", "Upper/Torso"]
## Whose arms swing in a walk without a model, left and right. Everybody else holds still.
const SWING := {"quade": [0.7, 0.7], "juniper": [1.0, 0.8], "chet": [1.0, 1.0]}


func _person(id: String) -> NpcFigure:
	var figure := NpcFigure.make(id)
	figure.set_process(false)
	return figure


## From `figure` down to `node`, without the tree.
func _placed(figure: Node3D, node: Node3D) -> Transform3D:
	var at: Transform3D = node.transform
	var parent := node.get_parent() as Node3D
	while parent != figure:
		at = parent.transform * at
		parent = parent.get_parent() as Node3D
	return at


func _bounds(figure: Node3D, from: Node = figure) -> AABB:
	var out := AABB()
	var first: bool = true
	for mesh: MeshInstance3D in from.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = _placed(figure, mesh) * mesh.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


func test_everyone_is_there_with_the_right_thing_at_a_sane_height() -> String:
	if StoryPeople.SHAPE.keys().size() != 26 or not StoryPeople.SHAPE.has_all(NpcFigure.CAMPERS.keys()) or not StoryPeople.MARK.has_all(NpcFigure.CAMPERS.keys()):
		return "All story people need a shape and a mark."
	var seen: Dictionary = {}
	for id: String in NpcFigure.CAMPERS:
		var figure: NpcFigure = _person(id)
		figure.advance(0.01)
		var box: AABB = _bounds(figure)
		var mark: Node = figure.find_child(StoryPeople.MARK[id], true, false)
		# The box around Desmond's tilted head extends above his hair, and
		# Edda's dipstick is taller than she is.
		var height: Vector2 = Vector2(1.96, 2.08) if id in ["desmond", "edda"] else Vector2(1.1, 1.86)
		var problem: String = ""
		if mark == null or (not mark is MeshInstance3D and mark.find_children("*", "MeshInstance3D", true, false).is_empty()):
			problem = "%s lost the %s." % [id, StoryPeople.MARK[id]]
		elif box.end.y < height.x or box.end.y > height.y or box.position.y < -0.05 or box.position.y > 0.05:
			problem = "%s stands from %.2f to %.2f m." % [id, box.position.y, box.end.y]
		elif box.size.x > 1.2 or box.size.z > 1.2:
			problem = "%s takes too much room: %s" % [id, box.size]
		elif seen.has(StoryPeople.MARK[id]):
			problem = "Two people share a %s." % StoryPeople.MARK[id]
		elif (id in StoryPeople.B_SHIFT) != (figure.find_child("PocketB", true, false) != null):
			problem = "Only B Shift wears the B: %s" % id
		seen[StoryPeople.MARK[id]] = true
		figure.free()
		if problem != "":
			return problem
	return ""


func test_a_walk_moves_the_legs_and_leaves_what_they_hold() -> String:
	for id: String in NpcFigure.CAMPERS:
		var figure: NpcFigure = _person(id)
		figure.advance(0.01)
		var mark := figure.find_child(StoryPeople.MARK[id], true, false) as Node3D
		var held: Transform3D = _placed(figure, mark)
		var legs: Array[float] = []
		var feet: float = 0.0
		figure.speed_mps = 1.4
		for i: int in 12:
			figure.advance(0.08)
			legs.append((figure.find_child("LegL", true, false) as Node3D).position.z)
			feet = minf(feet, _bounds(figure).position.y)
		var problem: String = ""
		if legs.max() - legs.min() < 0.1:
			problem = "%s should walk." % id
		elif feet < -0.05:
			problem = "%s walks into the ground: %.2f" % [id, feet]
		elif id != "juniper" and _placed(figure, mark).origin.distance_to(held.origin) > 0.12:
			problem = "%s should keep hold of the %s." % [id, StoryPeople.MARK[id]]
		figure.free()
		if problem != "":
			return problem
	return ""


func test_juniper_points_then_rests() -> String:
	var reduced: bool = GameSettings.reduced_effects()
	var still: float = StoryPeople.lowered(1.0, 0.0)
	var resting: float = StoryPeople.lowered(StoryPeople.POINT_S + 2.0, 0.0)
	if not is_zero_approx(still) or not is_equal_approx(resting, 0.0 if reduced else 1.0) or StoryPeople.lowered(1.0, 0.4) != 1.0:
		return "She points while she stands, rests now and then, and walks with her arm down."
	var figure: NpcFigure = _person("juniper")
	figure.advance(0.01)
	var hand := figure.find_child("PointingHand", true, false) as Node3D
	var up: float = _bounds(figure, hand.get_parent()).end.y
	figure.speed_mps = 1.4
	figure.advance(0.1)
	var down: float = _bounds(figure, hand.get_parent()).end.y
	figure.free()
	return "" if up > down + 0.1 else "The hand should come down: %.2f to %.2f" % [up, down]


func test_a_second_one_costs_no_new_shapes() -> String:
	for id: String in NpcFigure.CAMPERS:
		var one: NpcFigure = _person(id)
		var two: NpcFigure = _person(id)
		var first: Array = one.find_children("*", "MeshInstance3D", true, false).map(func(node: MeshInstance3D) -> Mesh: return node.mesh)
		var second: Array = two.find_children("*", "MeshInstance3D", true, false).map(func(node: MeshInstance3D) -> Mesh: return node.mesh)
		one.free()
		two.free()
		# The Tollivers have elbows and knees that bend, four shapes more, for the trapeze.
		var most: int = 13 if id in CircusPeople.IDS or id == "nettie" else 12
		if first != second or first.size() > most:
			return "%s: %d meshes, and both should share them." % [id, first.size()]
	return ""


## `id` as they are built when their model file is missing.
func _simple(id: String) -> NpcFigure:
	if not CastArt.has(id):
		return _person(id)
	var whole: Dictionary = CastArt._parts[id]
	CastArt._parts[id] = {}
	var figure: NpcFigure = _person(id)
	CastArt._parts[id] = whole
	return figure


func _arm(figure: NpcFigure, i: int) -> MeshInstance3D:
	return figure._arms[i].get_node("Arm%d" % i) as MeshInstance3D


## How far the nearest point of `arm` is from the box around `thing`, in meters.
func _gap(figure: Node3D, arm: MeshInstance3D, thing: MeshInstance3D) -> float:
	var way: Transform3D = _placed(figure, thing).affine_inverse() * _placed(figure, arm)
	var box: AABB = thing.get_aabb()
	var best: float = INF
	for surface: int in arm.mesh.get_surface_count():
		for point: Vector3 in arm.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			var at: Vector3 = way * point
			best = minf(best, at.distance_to(at.clamp(box.position, box.end)))
	return best


func test_without_a_model_each_has_the_whole_simple_body() -> String:
	if SIMPLE.size() != 26 or not SIMPLE.has_all(NpcFigure.CAMPERS.keys()):
		return "Every one of them needs a measured simple body."
	for id: String in NpcFigure.CAMPERS:
		var figure: NpcFigure = _simple(id)
		figure.advance(0.01)
		var parts: Array = figure.find_children("*", "MeshInstance3D", true, false).map(func(node: Node) -> String: return "%s/%s" % [node.get_parent().name, node.name])
		var expected: Array = SIMPLE_PARTS + SIMPLE[id][3].keys()
		parts.sort()
		expected.sort()
		var box: AABB = _bounds(figure)
		var size := Vector3(box.size.x, box.end.y, box.size.z)
		var off: Vector3 = (size - SIMPLE[id][0]).abs()
		var problem: String = ""
		if parts != expected:
			problem = "%s without a model has %s." % [id, parts]
		elif off[off.max_axis_index()] > 0.005:
			problem = "%s without a model measures %s." % [id, size]
		elif absf(box.position.y) > 0.005:
			problem = "%s without a model has feet at %.3f." % [id, box.position.y]
		elif (id in StoryPeople.B_SHIFT) != (figure.find_child("PocketB", true, false) != null):
			problem = "Only B Shift wears the B without a model too: %s" % id
		figure.free()
		if problem != "":
			return problem
	return ""


func test_without_a_model_the_arms_stay_on_what_they_hold() -> String:
	for id: String in NpcFigure.CAMPERS:
		var figure: NpcFigure = _simple(id)
		figure.advance(0.01)
		var problem: String = ""
		for i: int in 2:
			var middle: Vector3 = (_placed(figure, _arm(figure, i)) * _arm(figure, i).get_aabb()).get_center()
			if middle.distance_to(SIMPLE[id][1 + i]) > 0.005:
				problem = "%s without a model has arm %d at %s." % [id, i, middle]
		for part: String in SIMPLE[id][3]:
			var thing := figure.find_child(part.get_file(), true, false) as MeshInstance3D
			var at: Vector3 = Vector3.INF if thing == null else (_placed(figure, thing) * thing.get_aabb()).get_center()
			if not at.distance_to(SIMPLE[id][3][part]) < 0.005:
				problem = "%s without a model has the %s at %s." % [id, part, at]
		figure.speed_mps = 1.4
		for step: int in 8:
			figure.advance(0.12)
			if problem == "":
				problem = _holding(figure, id)
			for i: int in 2:
				# An arm swings 0.45 rad where the foot goes 0.2 m. Juniper's left arm has a test of its own.
				var swing: float = figure._legs[i].position.z * 2.25 * SWING.get(id, [0.0, 0.0])[i]
				if problem == "" and not (id == "juniper" and i == 0) and absf(figure._arms[i].rotation.x - swing) > 0.001:
					problem = "%s without a model swings arm %d by %.3f, not %.3f." % [id, i, figure._arms[i].rotation.x, swing]
		figure.speed_mps = 0.0
		for mood: String in ["happy", "grumpy", "worried", "excited"]:
			figure.set_mood(mood)
			figure.advance(0.01)
			if problem == "":
				problem = _holding(figure, id)
		figure.free()
		if problem != "":
			return problem
	return ""


func _holding(figure: NpcFigure, id: String) -> String:
	for i: int in 2:
		var thing: String = SIMPLE[id][4][i]
		if thing == "":
			continue
		var node: Node = figure.find_child(thing, true, false)
		if node == null:
			return "%s without a model lost the %s." % [id, thing]
		var mesh: MeshInstance3D = node as MeshInstance3D if node is MeshInstance3D else node.find_children("*", "MeshInstance3D", true, false)[0]
		var gap: float = _gap(figure, _arm(figure, i), mesh)
		if gap > 0.005:
			return "%s without a model holds the %s from %.3f m away." % [id, thing, gap]
		if not SWING.has(id) and not figure._arms[i].rotation.is_zero_approx():
			return "%s without a model moves the arm that holds the %s." % [id, thing]
	return ""


func test_without_a_model_a_step_leans_the_leg() -> String:
	for id: String in NpcFigure.CAMPERS:
		var figure: NpcFigure = _simple(id)
		figure.speed_mps = 1.4
		figure.advance(0.1)
		var hip := Vector3(0, StoryPeople.hip_m(id), 0)
		var problem: String = ""
		for leg: Node3D in figure._legs:
			var top: Vector3 = leg.transform * hip
			if absf(leg.position.z) < 0.05:
				problem = "%s without a model should step." % id
			elif absf(top.z) > 0.001 or absf(top.y - hip.y - leg.position.y) > 0.001:
				problem = "%s without a model leaves the hip at %s." % [id, top]
		figure.free()
		if problem != "":
			return problem
	return ""


func test_without_a_model_juniper_points_then_rests() -> String:
	var figure: NpcFigure = _simple("juniper")
	figure.advance(0.01)
	var up: float = figure._arms[0].rotation.z
	figure.advance(StoryPeople.POINT_S + 2.0)
	var rest: float = figure._arms[0].rotation.z
	figure.speed_mps = 1.4
	figure.advance(0.1)
	var walk: float = figure._arms[0].rotation.z
	figure.free()
	var resting: float = 0.0 if GameSettings.reduced_effects() else 2.35
	return "" if is_zero_approx(up) and is_equal_approx(rest, resting) and is_equal_approx(walk, 2.35) else "Her arm turns %.2f, %.2f and %.2f." % [up, rest, walk]


## [balls, cans, blocks, width, top] of the two who are round all over, and of an id nobody knows.
func test_without_a_model_nana_and_bunting_stay_round() -> String:
	var expected := {"nana": [34, 0, 0, 0.737, 1.233], "bunting": [48, 10, 3, 1.653, 1.867], "nobody_here": [0, 0, 9, 0.828, 1.040]}
	for id: String in expected:
		var figure: NpcFigure = _simple(id)
		var meshes: Array = figure.find_children("*", "MeshInstance3D", true, false)
		var found: Array = [0, 0, 0]
		for node: MeshInstance3D in meshes:
			found[0 if node.mesh is SphereMesh else 1 if node.mesh is CylinderMesh else 2] += 1
		figure.advance(0.01)
		var box: AABB = _bounds(figure)
		figure.free()
		if found != expected[id].slice(0, 3):
			return "%s without a model is made of %s." % [id, found]
		if absf(box.size.x - expected[id][3]) > 0.005 or absf(box.end.y - expected[id][4]) > 0.005:
			return "%s without a model is %.3f m wide and %.3f m high." % [id, box.size.x, box.end.y]
	return ""
