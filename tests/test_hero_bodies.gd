extends RefCounted
## The three main characters as a WalkerModel: the same checks for each of them.

const Passenger = preload("res://scripts/walker/tractor_passenger.gd")
const Boat = preload("res://scripts/world/river_boat.gd")
const STEP_S: float = 1.0 / 60.0
const MOST_TRIANGLES: int = 30000
const MOST_SURFACES: int = 60
const MOST_BYTES: int = 1_200_000


## Runs `check` on a fresh model of every body and says whose it was when it fails.
func _each(check: Callable) -> String:
	var ids: Array[String] = HeroBody.ids()
	if ids != (["mika", "timo", "tuss"] as Array[String]):
		return "There are three main characters, found %s." % [ids]
	for id: String in ids:
		var model := WalkerModel.new("", id)
		(Engine.get_main_loop() as SceneTree).root.add_child(model)
		var problem: String = check.call(model)
		model.free()
		if problem != "":
			return "%s: %s" % [id, problem]
	return ""


func _step(model: WalkerModel, delta: float = STEP_S) -> void:
	model._process(delta)
	model._hero.settle(delta)


func _wait(model: WalkerModel, seconds: float, speed: float = 0.0) -> void:
	model.speed_mps = speed
	for i: int in int(seconds / STEP_S):
		model.position += model.basis * Vector3.FORWARD * speed * STEP_S
		_step(model)


func _bounds(node: Node, inside: Node3D) -> AABB:
	var all := AABB()
	for piece: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if not piece.is_visible_in_tree() or piece.mesh == null:
			continue
		var box: AABB = inside.global_transform.affine_inverse() * piece.global_transform * piece.get_aabb()
		all = box if all.size == Vector3.ZERO else all.merge(box)
	return all


func _finite(model: WalkerModel) -> bool:
	for node: Node3D in model._figure.find_children("*", "Node3D", true, false):
		if not node.transform.is_finite() or node.position.length() > 3.0:
			return false
	return true


func test_each_body_has_every_joint() -> String:
	return _each(func(model: WalkerModel) -> String:
		for joints: Array in [model._legs, model._arms, model._elbows, model._hands, model._soles]:
			if joints.size() != 2:
				return "It needs two of every limb."
		if model._head == null or model._pack == null or model._upper == null or model._eyes.size() != 2:
			return "A joint is missing."
		if model.body() != model._hero.id:
			return "It must say which body it has."
		var right: float = model._hands[1].global_position.x
		var left: float = model._hands[0].global_position.x
		if right < 0.1 or absf(right + left) > 0.02:
			return "The hands must hang on both sides: %.3f, %.3f" % [left, right]
		return ""
	)


func test_each_body_stays_within_its_limits() -> String:
	return _each(func(model: WalkerModel) -> String:
		var path: String = "res://assets/voxels_cute/hero_%s.glb" % model.body()
		var triangles: int = 0
		var surfaces: int = 0
		var scene: Node = (load(path) as PackedScene).instantiate()
		for piece: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			surfaces += piece.mesh.get_surface_count()
			triangles += piece.mesh.get_faces().size() / 3
		scene.free()
		var bytes: int = MOST_BYTES
		if FileAccess.file_exists(path):
			bytes = FileAccess.get_file_as_bytes(path).size()
		if triangles > MOST_TRIANGLES or surfaces > MOST_SURFACES or bytes > MOST_BYTES:
			return "%d triangles, %d surfaces, %d bytes." % [triangles, surfaces, bytes]
		return ""
	)


## A triangle wound the wrong way is not drawn, and leaves a hole you can see through.
func test_every_triangle_faces_outward() -> String:
	return _each(func(model: WalkerModel) -> String:
		for file: String in ["hero_%s", "hero_%s_wear"]:
			var path: String = "res://assets/voxels_cute/%s.glb" % (file % model.body())
			var scene: Node = (load(path) as PackedScene).instantiate()
			var problem: String = ""
			for piece: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
				for i: int in piece.mesh.get_surface_count():
					var away: float = _facing_away(piece.mesh.surface_get_arrays(i))
					if away > 0.03:
						problem = "%d%% of %s faces inward." % [roundi(away * 100.0), piece.name]
			scene.free()
			if problem != "":
				return problem
		return ""
	)


## The share of the surface that faces against its own normals.
func _facing_away(arrays: Array) -> float:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var away: float = 0.0
	var whole: float = 0.0
	for i: int in range(0, order.size(), 3):
		var a: Vector3 = points[order[i]]
		var face: Vector3 = (points[order[i + 2]] - a).cross(points[order[i + 1]] - a)
		whole += face.length()
		if face.dot(normals[order[i]] + normals[order[i + 1]] + normals[order[i + 2]]) < 0.0:
			away += face.length()
	return away / maxf(whole, 0.000001)


func test_each_body_stands_on_the_ground_at_the_same_height() -> String:
	return _each(func(model: WalkerModel) -> String:
		model._hero.settle()
		var box: AABB = _bounds(model._hero, model)
		if absf(box.position.y) > 0.004:
			return "The feet are %.4f m from the ground." % box.position.y
		var high: float = _bounds(model, model).end.y
		if high < 1.70 or high > 1.90:
			return "It is %.3f m tall. Doors and cameras are made for 1.7 to 1.9 m." % high
		return ""
	)


## How much of its time on the ground foot `side` has had, over 1 when it is in the air.
func _share(model: WalkerModel, side: int) -> float:
	var motion := model._motion as HeroMotion
	var stands: float = motion._stands(model._hero)
	return fposmod(motion._phase / TAU - 0.5 + stands * 0.5 + (0.5 if side == 1 else 0.0), 1.0) / stands


func test_planted_feet_neither_slide_nor_sink() -> String:
	return _each(func(model: WalkerModel) -> String:
		var hero: HeroBody = model._hero
		for speed: float in [1.5, Walker.SPEED_MPS, Walker.SPEED_MPS * Walker.RUN_MULTIPLIER]:
			_wait(model, 1.5, speed)
			var lowest: float = INF
			var planted: int = 0
			for i: int in 90:
				var before: Array[Transform3D] = [hero.feet[0].global_transform, hero.feet[1].global_transform]
				var was: Array[float] = [_share(model, 0), _share(model, 1)]
				_wait(model, STEP_S * 1.01, speed)
				for side: int in 2:
					var sole: AABB = hero.sole(side)
					# The lowest point of the foot is the one that carries it.
					var touch := Vector3.INF
					for corner: int in 8:
						var at: Vector3 = hero.feet[side].global_transform * sole.get_endpoint(corner)
						if at.y < touch.y:
							touch = at
					lowest = minf(lowest, touch.y)
					# Flat on the ground, between the heel's landing and the toe's push.
					if was[side] > 0.22 and _share(model, side) < 0.56 and was[side] < _share(model, side):
						planted += 1
						var slid: float = (hero.feet[side].global_transform.origin - before[side].origin).length()
						if slid > 0.004:
							return "A planted foot slides %.4f m in a frame at %.1f m/s." % [slid, speed]
			if planted < 4:
				return "No foot was ever planted at %.1f m/s." % speed
			if lowest < -0.03:
				return "A foot goes %.3f m into the ground at %.1f m/s." % [-lowest, speed]
		return ""
	)


func test_legs_and_arms_take_turns() -> String:
	return _each(func(model: WalkerModel) -> String:
		_wait(model, 1.0, Walker.SPEED_MPS)
		var front: float = 0.0
		var same: int = 0
		for i: int in 90:
			_wait(model, STEP_S * 1.01, Walker.SPEED_MPS)
			var legs: float = model._hero.feet[0].position.z - model._hero.feet[1].position.z
			var arms: float = model._arms[0].rotation.x - model._arms[1].rotation.x
			front = maxf(front, absf(legs))
			# A left leg in front goes with a right arm in front.
			if absf(legs) > 0.2 and absf(arms) > 0.2 and legs * arms < 0.0:
				same += 1
		if front < model._hero.hips[0].y * 0.65:
			return "Its steps are %.2f m long, too short to see." % front
		if same > 5:
			return "An arm swings with its own leg."
		return ""
	)


func test_legs_are_never_torn() -> String:
	return _each(func(model: WalkerModel) -> String:
		for speed: float in [0.0, 1.0, Walker.SPEED_MPS, Walker.SPEED_MPS * Walker.RUN_MULTIPLIER, 0.0]:
			model.speed_mps = speed
			for i: int in 60:
				_step(model)
				for side: int in 2:
					var wants: Vector3 = model._legs[side].transform * model._hero._foot_from_leg[side]
					if _share(model, side) >= 1.0:
						# A foot kicked up behind may stay lower, so that the knee has room to bend.
						wants.y = clampf(model._hero.feet[side].position.y, wants.y - 0.2, wants.y)
					var off: float = model._hero.feet[side].position.distance_to(wants)
					# A foot in the air may trail a little behind a straight leg.
					if off > (0.01 if _share(model, side) < 1.0 or speed == 0.0 else 0.06):
						return "A foot hangs %.3f m from where the leg puts it at %.1f m/s." % [off, speed]
		return ""
	)


func test_loose_parts_swing_and_settle() -> String:
	return _each(func(model: WalkerModel) -> String:
		if model._hero.loose.size() < 4:
			return "It has only %d loose parts." % model._hero.loose.size()
		_wait(model, 0.5)
		var most: float = 0.0
		for i: int in 120:
			model.rotation.y += sin(i * 0.2) * 0.2
			_wait(model, STEP_S * 1.01, 7.2 if i % 40 < 20 else 0.0)
			for bit: HeroBody.Loose in model._hero.loose:
				var angle: float = bit.node.quaternion.get_angle()
				most = maxf(most, angle)
				if angle > bit.most * 1.16:
					return "%s turns %.0f degrees." % [bit.node.name, rad_to_deg(angle)]
		if most < 0.15:
			return "Nothing swings."
		model.get_parent().remove_child(model)
		(Engine.get_main_loop() as SceneTree).root.add_child(model)
		model._motion._time = 0.0
		for i: int in 300:
			model._hero.settle(STEP_S)
		for bit: HeroBody.Loose in model._hero.loose:
			if bit.node.quaternion.get_angle() > 0.01:
				return "%s is still turned %.3f when all is quiet." % [bit.node.name, bit.node.quaternion.get_angle()]
		return ""
	)


func test_any_frame_length_and_any_jump_is_safe() -> String:
	return _each(func(model: WalkerModel) -> String:
		for delta: float in [0.0, 0.5, 0.001, 2.0, 0.1, 0.0, 0.25]:
			for speed: float in [0.0, 7.2]:
				model.speed_mps = speed
				model.position += Vector3(40.0 * delta, 0.0, 3.0)
				model.rotation.y += 2.0
				for i: int in 20:
					_step(model, delta)
				if not _finite(model):
					return "A frame of %.3f s throws a part away." % delta
				for bit: HeroBody.Loose in model._hero.loose:
					if speed == 0.0 and delta >= 0.1 and bit.node.quaternion.get_angle() > 0.1:
						return "%s never rests at frames of %.3f s." % [bit.node.name, delta]
		return ""
	)


func test_reduced_effects_keeps_the_loose_parts_still() -> String:
	var was: bool = GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(true)
	var problem: String = _each(func(model: WalkerModel) -> String:
		_wait(model, 2.0, Walker.SPEED_MPS)
		for bit: HeroBody.Loose in model._hero.loose:
			if bit.node.quaternion.get_angle() > 0.0001:
				return "%s swings." % bit.node.name
		return ""
	)
	GameSettings.set_reduced_effects(was)
	return problem


func test_each_one_blinks_and_has_a_habit_of_its_own() -> String:
	var seen: Dictionary = {}
	return _each(func(model: WalkerModel) -> String:
		var blinks: int = 0
		var shut: bool = false
		var still: Array[Vector3] = []
		_wait(model, 1.5)
		for hand: Node3D in model._hands:
			still.append(hand.global_position)
		var far: float = 0.0
		for i: int in int(9.0 / STEP_S):
			_step(model)
			if model._eyes[1].visible and not shut:
				blinks += 1
			shut = model._eyes[1].visible
			if model._eyes[0].visible == shut:
				return "It has two pairs of eyes, or none."
			for side: int in 2:
				far = maxf(far, model._hands[side].global_position.distance_to(still[side]))
		if blinks < 2 or blinks > 6:
			return "It blinks %d times in 9 seconds." % blinks
		if far < 0.25:
			return "It never does anything with its hands, only %.2f m." % far
		var habit: String = model._hero.tune.gesture
		if seen.has(habit):
			return "Two of them share a habit."
		seen[habit] = true
		return ""
	)


func test_a_standing_model_changes_its_body_and_back() -> String:
	var model := WalkerModel.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(model)
	var before: Array[String] = _shape(model)
	var problem: String = ""
	for id: String in ["tuss", "timo", "mika"]:
		_walk_on(model)
		model.speed_mps = 0.0
		model.set_body(id)
		if model.body() != id:
			problem = "It must become %s." % id
		_walk_on(model)
	model.set_body("nobody")
	if model.body() != "mika":
		problem = "A name nobody has must change nothing."
	var fresh := WalkerModel.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(fresh)
	model.set_body("tuss")
	model.set_body("mika")
	if problem == "" and _shape(model) != before:
		for i: int in before.size():
			if i >= _shape(model).size() or before[i] != _shape(model)[i]:
				problem = "The first body comes back different: %s" % before[i]
				break
		if problem == "":
			problem = "The first body comes back with something extra."
	fresh.free()
	model.free()
	return problem


## Somebody who changes looks like somebody who always had that body, standing and on a seat.
func test_a_changed_body_is_the_same_as_a_new_one() -> String:
	return _each(func(fresh: WalkerModel) -> String:
		var model := WalkerModel.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(model)
		var problem: String = ""
		for seated: bool in [false, true]:
			for other: WalkerModel in [model, fresh]:
				other.set_seated(seated)
			model.set_body(_somebody_else(fresh))
			if not seated:
				_walk_on(model)
				model.speed_mps = 0.0
			model.set_body(fresh.body())
			for other: WalkerModel in [model, fresh]:
				other._rest()
				other.set_seated(not seated)
				other.set_seated(seated)
				other._hero.settle()
			if _shape(model) != _shape(fresh):
				problem = "The body before shows through the new one%s." % (" on a seat" if seated else "")
		model.free()
		return problem
	)


## What the old body held fits the new one: the fuel can, the pick and the hands themselves.
func test_what_a_changed_body_holds_fits_it() -> String:
	return _each(func(fresh: WalkerModel) -> String:
		GameState.fuel_in_hand["changer"] = 10.0
		var model := WalkerModel.new("changer")
		(Engine.get_main_loop() as SceneTree).root.add_child(model)
		model.set_body(_somebody_else(fresh))
		var can: Vector3 = model._fuel_can.scale
		var had: bool = model._fuel_can != null
		model.mine_pose("swing", 0.3, Vector3.FORWARD)
		model.put_away_pick()
		var turned: Basis = model._pick.basis
		model.set_body(fresh.body())
		var fits: bool = had and is_equal_approx(model._fuel_can.scale.x, model._hero.number("can"))
		model.mine_pose("swing", 0.3, Vector3.FORWARD)
		model.put_away_pick()
		model._hero.wrists[0].rotation.x = 0.4
		model.set_seated(true)
		var wrist: float = model._hero.wrists[0].rotation.x
		model.set_seated(false)
		model.set_body(_somebody_else(fresh))
		fits = fits and model._fuel_can.scale.is_equal_approx(can)
		model.mine_pose("swing", 0.3, Vector3.FORWARD)
		var pick: bool = model._pick.basis.is_equal_approx(turned)
		GameState.fuel_in_hand.erase("changer")
		model.free()
		if not fits:
			return "The fuel can keeps the size of the body before."
		if not pick:
			return "The body before swings the pick the way the new one held it."
		return "" if is_zero_approx(wrist) else "A bent wrist stays bent on a seat."
	)


## Somebody else than `fresh`, who can change into it.
func _somebody_else(fresh: WalkerModel) -> String:
	return "timo" if fresh.body() == "tuss" else "tuss"


func _walk_on(model: WalkerModel) -> void:
	model.speed_mps = 4.0
	for i: int in 20:
		model._process(STEP_S)


## Every part that is drawn, and where.
func _shape(model: WalkerModel) -> Array[String]:
	var all: Array[String] = []
	for piece: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if piece.is_visible_in_tree() and piece.mesh != null:
			all.append("%s %s" % [piece.name, (piece.global_transform * piece.get_aabb()).position.snappedf(0.001)])
	all.sort()
	return all


## How far hand `side` is from the long axis of something it should hold.
func _off_shaft(model: WalkerModel, side: int, held: Node3D) -> float:
	var local: Vector3 = held.global_transform.orthonormalized().affine_inverse() * model._hands[side].global_position
	return Vector2(local.x, local.z).length()


## The lowest and highest point of both feet over the ground under the model.
func _feet(model: WalkerModel) -> Vector2:
	var low: float = INF
	var high: float = -INF
	for side: int in 2:
		var box: AABB = _bounds(model._hero.feet[side], model)
		low = minf(low, box.position.y)
		high = maxf(high, box.position.y)
	return Vector2(low, high)


func test_two_hands_hold_what_takes_two_hands() -> String:
	return _each(func(model: WalkerModel) -> String:
		model.set_process(false)
		for row: Array in [["ready", 0.0], ["hit", 0.12], ["hit", 0.24], ["hit", 0.4], ["hit", 0.6]]:
			model.mine_pose(row[0], row[1], Vector3(0, 0, -1.3))
			for side: int in 2:
				if _off_shaft(model, side, model._pick) > 0.06:
					return "Hand %d is %.2f m off the pick in %s." % [side, _off_shaft(model, side, model._pick), row]
			var tip: float = _bounds(model._pick, model).position.y
			if tip < -0.25:
				return "The pick sinks %.2f m into the ground in %s." % [-tip, row]
		model.put_away_pick()
		for row: Array in [["cast", 0.19], ["cast", 2.0], ["strike", 0.9]]:
			model._motion.fish(model, Vector3(0, 0, -3), row[0], row[1])
			for side: int in 2:
				if _off_shaft(model, side, model._pole) > 0.07:
					return "Hand %d is %.2f m off the fishing pole in %s." % [side, _off_shaft(model, side, model._pole), row]
		return ""
	)


## Both lab coats are cut for the body: sleeves to the wrist, and a hem at the knee.
func test_each_lab_coat_reaches_the_wrists_and_the_knees() -> String:
	return _each(func(model: WalkerModel) -> String:
		var hero: HeroBody = model._hero
		for cut: Array in [["calibration_lab_coat_", ["calibration_lab_coat"]], ["", ["left_panel", "right_panel"]]]:
			for side: String in HeroBody.SIDES:
				var sleeve: AABB = HeroBody.parts(hero.id)[cut[0] + "cuff" + side].mesh.get_aabb()
				var end: float = hero.at("fore" + side).y + sleeve.position.y - hero.at("hand" + side).y
				if absf(end) > 0.035:
					return "A sleeve ends %.3f m from the wrist." % end
				var knee: float = hero.at("shin" + side).y
				for panel: String in cut[1]:
					var hem: float = hero.at(panel).y + HeroBody.parts(hero.id)[panel].mesh.get_aabb().position.y
					if absf(hem - knee) > 0.03:
						return "%s ends %.3f m from the knee." % [panel, hem - knee]
		return ""
	)


## The skirt of a coat lies along the thighs of somebody who sits, and its back stays down on a walk.
func test_the_coat_sits_down_with_the_body() -> String:
	return _each(func(model: WalkerModel) -> String:
		model.set_process(false)
		model.set_coat_color(str(Cosmetics.COAT_COLORS[1].id))
		for cloth: Node in model._coat_root.get_children():
			if (cloth as MeshInstance3D).get_node_or_null((cloth as MeshInstance3D).skeleton) != model._hero.coat_bones:
				return "%s has no bones to move it." % cloth.name
		var bones: HeroCoat = model._hero.coat_bones
		model.set_seated(true)
		model._hero.settle()
		for bone: int in range(HeroCoat.FRONT, HeroCoat.BONES.size()):
			var way: Vector3 = Basis(bones.get_bone_pose_rotation(bone)) * Vector3.DOWN
			if way.z > -0.7:
				return "%s hangs through the seat." % HeroCoat.BONES[bone]
		if not model._coat_root.transform.basis.get_scale().is_equal_approx(model._figure.scale):
			return "The seat presses the coat flat."
		model.set_seated(false)
		for side: int in 2:
			var ahead: bool = side == 0
			bones.follow(side, Basis(Vector3.RIGHT, 0.6 if ahead else -0.6), Basis.IDENTITY, false)
			var front: float = (Basis(bones.get_bone_pose_rotation(HeroCoat.FRONT + side)) * Vector3.DOWN).z
			var back: float = (Basis(bones.get_bone_pose_rotation(HeroCoat.BACK + side)) * Vector3.DOWN).z
			var edge: float = (Basis(bones.get_bone_pose_rotation(HeroCoat.SIDE + side)) * Vector3.DOWN).z
			if (front > -0.4 or back < -0.1 or edge > -0.4) if ahead else (front < -0.1 or back < 0.4 or edge < 0.4):
				return "The coat doesn't follow leg %d: %.2f in front, %.2f behind." % [side, front, back]
		return ""
	)


func test_a_straw_reaches_the_mouth() -> String:
	return _each(func(model: WalkerModel) -> String:
		model.set_process(false)
		model._motion.advance(model, STEP_S, true)
		(model._motion as HeroMotion).sip(model, 1.0, 1.0)
		model._head.rotation = model._head_pose + Vector3(0.15, 0, 0)
		(model._motion as HeroMotion).sip(model, 1.0, 1.0)
		var cup: Transform3D = (model._motion as HeroMotion).cup_in_hand(model, 1.0)
		var straw: Vector3 = model._hands[1].global_transform * (cup * HeroMotion.CUP_STRAW)
		var mouth: Vector3 = model._head.global_transform * HeroMotion.MOUTH
		if straw.distance_to(mouth) > 0.04:
			return "The straw stops %.2f m from the mouth." % straw.distance_to(mouth)
		return ""
	)


func test_every_pose_keeps_the_feet_near_the_ground() -> String:
	return _each(func(model: WalkerModel) -> String:
		model.set_process(false)
		var flat := Vector2(0, -1.2)
		var poses: Dictionary[String, Callable] = {
			"pet": func() -> void: PetMoment.new("x", "gnat", "meet", 0, false, 300).pose(model),
			"cheer": func() -> void: model._gather_pose({"find": {"at": flat, "kind": "stone"}, "phase": "cheer", "start": Time.get_ticks_msec() - 1200, "mode": 0}),
			"pick up": func() -> void: model._gather_pose({"find": {"at": flat, "kind": "stone"}, "phase": "brush", "start": Time.get_ticks_msec() - 300, "mode": 0}),
			"prize": func() -> void: model._motion.fish(model, Vector3(0, 0, -3), "prize", 1.0),
			"split": func() -> void: model.mine_pose("split", 0.9, Vector3(0, 0, -1.3)),
			"pan": func() -> void: model._gather_pose({"find": {"at": flat, "grit": 0}, "phase": "aim", "start": Time.get_ticks_msec() - 300, "mode": 0}),
		}
		for pose: String in poses:
			model._figure.transform = Transform3D.IDENTITY.scaled(model._figure.scale)
			model._rest()
			poses[pose].call()
			model._hero.settle()
			if not _finite(model):
				return "%s breaks a joint." % pose
			var feet: Vector2 = _feet(model)
			if feet.x < -0.05:
				return "%s: a foot is %.3f m under the ground." % [pose, -feet.x]
			if feet.x > 0.05 and pose != "pet":
				return "%s: the lower foot hangs %.3f m in the air." % [pose, feet.x]
		return ""
	)


const OUTFITS: Dictionary[String, Dictionary] = {
	"cap and workpants": {&"head": &"mechanic_cap_goggles", &"upper": &"mechanic_coverall", &"lower": &"mechanic_workpants"},
	"sun hat and waders": {&"head": &"sun_brim_hat", &"upper": &"botanist_field_vest", &"lower": &"botanist_waders"},
	"hood and greaves": {&"head": &"canyon_respirator_hood", &"upper": &"calibration_lab_coat", &"lower": &"thermal_basalt_greaves"},
}


func test_clothes_fit_each_body() -> String:
	return _each(func(model: WalkerModel) -> String:
		var bare: AABB = _bounds(model._figure, model)
		for outfit: String in OUTFITS:
			model.set_loadout(OUTFITS[outfit])
			if model._dressing.size() < 7:
				return "%s: only %d pieces are on." % [outfit, model._dressing.size()]
			for piece: MeshInstance3D in model._dressing:
				if not piece.is_visible_in_tree():
					return "%s: %s is hidden." % [outfit, piece.name]
				var box: AABB = model.global_transform.affine_inverse() * piece.global_transform * piece.get_aabb()
				if not bare.grow(0.16).encloses(box):
					return "%s: %s lies off the body, at %s." % [outfit, piece.name, box]
				# The box of a bent leg has corners where the leg has nothing, so the points themselves count.
				var low: float = INF
				for point: Vector3 in piece.mesh.get_faces() if box.position.y < 0.0 else PackedVector3Array():
					low = minf(low, (model.global_transform.affine_inverse() * piece.global_transform * point).y)
				if low < -0.005:
					return "%s: %s hangs %.3f m into the ground." % [outfit, piece.name, -low]
			_wait(model, 0.5, 6.0)
			if not _finite(model):
				return "%s: a part flew off on a run." % outfit
			_wait(model, 0.5)
		return "")


func test_a_hat_leaves_the_face_in_the_light() -> String:
	return _each(func(model: WalkerModel) -> String:
		for outfit: String in OUTFITS:
			model.set_loadout(OUTFITS[outfit])
			var hats: int = 0
			for piece: MeshInstance3D in model._dressing:
				if model._head.is_ancestor_of(piece):
					hats += 1
					if piece.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
						return "%s: %s puts the face in the dark." % [outfit, piece.name]
			if hats == 0:
				return "%s: no hat is on." % outfit
		return "")


func test_trousers_stay_inside_a_coat() -> String:
	return _each(func(model: WalkerModel) -> String:
		for coat: bool in [true, false]:
			model.set_loadout({&"upper": &"calibration_lab_coat" if coat else &"botanist_field_vest", &"lower": &"botanist_waders"})
			var wide: float = float(model._hero.tune.coat_thigh) if coat else 1.0
			for thigh: Node3D in model._hero.thighs:
				for cloth: Node in thigh.get_children():
					if cloth is MeshInstance3D and not is_equal_approx((cloth as MeshInstance3D).scale.x, wide):
						return "With a coat %s, %s is %.2f wide." % [coat, cloth.name, (cloth as MeshInstance3D).scale.x]
		return "")


func test_clothes_come_off_without_a_trace() -> String:
	return _each(func(model: WalkerModel) -> String:
		model.set_loadout({})
		var before: Array[String] = _shape(model)
		for outfit: String in OUTFITS:
			model.set_loadout(OUTFITS[outfit])
			model.set_coat_color(Cosmetics.COAT_COLORS[1].id)
			model.set_poncho(UmbraPeople.PONCHOS.keys()[0])
			model.set_coat_color("")
			model.set_poncho("")
			model.set_loadout({})
			if _shape(model) != before:
				return "%s left something behind or took something along." % outfit
		return "")


func test_a_wader_goes_over_the_foot_and_the_trim_of_the_boot() -> String:
	return _each(func(model: WalkerModel) -> String:
		model.set_boots("blue")
		for waders: bool in [true, false]:
			model.set_loadout(OUTFITS["sun hat and waders" if waders else "cap and workpants"])
			for side: int in 2:
				if (model._hero.feet[side].get_child(0) as MeshInstance3D).visible == waders:
					return "With waders %s, its own foot is %s." % [waders, "shown" if waders else "gone"]
				if model._boot_trims[side].visible == waders:
					return "With waders %s, the trim of its boot is %s." % [waders, "shown" if waders else "gone"]
		return "")


func test_the_ears_and_the_tail_of_tuss_come_through_everything() -> String:
	var model := WalkerModel.new("", "tuss")
	(Engine.get_main_loop() as SceneTree).root.add_child(model)
	var problem: String = ""
	for outfit: String in OUTFITS:
		model.set_loadout(OUTFITS[outfit])
		model.set_poncho(UmbraPeople.PONCHOS.keys()[0])
		for part: String in ["EarLeft", "EarRight", "Tail"]:
			if not model._hero._named[part].is_visible_in_tree():
				problem = "%s: %s is gone." % [outfit, part]
		var hat: AABB
		for piece: MeshInstance3D in model._dressing:
			if piece.get_parent() == model._head:
				hat = piece.global_transform * piece.get_aabb()
		for part: String in ["EarLeft", "EarRight"]:
			var ear: AABB = _bounds(model._hero._named[part], model)
			if ear.end.y < hat.end.y + 0.04:
				problem = "%s: %s only comes to %.2f, and the hat to %.2f." % [outfit, part, ear.end.y, hat.end.y]
	model.free()
	return problem


## The colors that are drawn on the left foot.
func _foot_colors(model: WalkerModel) -> Array[Color]:
	var skin := model._hero.feet[0].get_child(0) as MeshInstance3D
	var all: Array[Color] = []
	for surface: int in skin.mesh.get_surface_count():
		all.append((skin.get_active_material(surface) as StandardMaterial3D).albedo_color)
	return all


func test_boot_paint_and_suit_bands_sit_on_each_body() -> String:
	return _each(func(model: WalkerModel) -> String:
		var plain: Array[Color] = _foot_colors(model)
		model.set_boots("coral")
		if _foot_colors(model) == plain or model._boot_trims.size() != 2:
			return "Painted boots look the same."
		model.set_boots("")
		if _foot_colors(model) != plain or not model._boot_trims.is_empty():
			return "The paint does not wash off."
		model.set_suit_finish("suit_graphite")
		if model._bands.size() != 2:
			return "The suit has %d bands." % model._bands.size()
		for side: int in 2:
			var at: Vector3 = model._bands[side].global_position / model._figure.scale.y
			var hip: Vector3 = model._hero.hips[side]
			if absf(at.x - hip.x) > 0.06 or at.y < 0.1 or at.y > hip.y:
				return "A band is at %s, and the leg starts at %s." % [at, hip]
		return "")


func test_each_body_sits_on_a_chair_and_gets_up_again() -> String:
	return _each(func(model: WalkerModel) -> String:
		model.set_coat_color(Cosmetics.COAT_COLORS[1].id)
		for side: int in 2:
			model.pose_arm(side, 0.0, 0.0)
		model._hero.settle()
		var before: Array[String] = _shape(model)
		model.set_seated(true)
		model._hero.settle()
		for side: int in 2:
			var toes: float = rad_to_deg(model._hero.feet[side].global_basis.orthonormalized().get_euler().x)
			if toes < 30.0 or toes > 80.0:
				return "The toes of foot %d point up by %.0f degrees." % [side, toes]
			var hand: Vector3 = model._figure.global_transform.affine_inverse() * model._hands[side].global_position
			if hand.distance_to(model._hero.lap(side)) > 0.1:
				return "Hand %d isn't in the lap." % side
		var hip: float = model.to_local(model._hero.thighs[0].global_position).y
		if hip < -0.05 or hip > 0.15:
			return "Its hips are %.2f m above the seat." % hip
		# The back of a chair is this far behind the middle of its seat.
		var back: float = _bounds(model._figure, model).end.z
		if back > 0.45:
			return "Something goes through the back of the chair, %.2f m behind it." % back
		model.set_seated(false)
		model._hero.settle()
		if _shape(model) != before:
			return "It doesn't stand as it did before."
		model.set_seated(true)
		var blinked: bool = false
		for i: int in int(9.0 / STEP_S):
			model._hero._process(STEP_S)
			blinked = blinked or model._eyes[1].visible
		if not blinked:
			return "It never blinks on a seat."
		return "")


func test_a_seated_model_changes_its_body() -> String:
	var model := WalkerModel.new("", "mika")
	(Engine.get_main_loop() as SceneTree).root.add_child(model)
	model.set_seated(true)
	model.set_body("tuss")
	var other := WalkerModel.new("", "tuss")
	(Engine.get_main_loop() as SceneTree).root.add_child(other)
	other.set_seated(true)
	var same: bool = model.is_seated() and _shape(model) == _shape(other)
	model.set_body("nobody")
	var kept: bool = model.is_seated() and model.body() == "tuss"
	model.free()
	other.free()
	return "" if same and kept else "A body that is changed on a seat must sit there like any other."


func test_each_body_fits_the_seats_of_the_vehicles() -> String:
	for id: String in HeroBody.ids():
		var cart := GolfCart.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(cart)
		for slot: int in [-1, 0]:
			var rider: WalkerModel = Passenger.new(id)
			cart.add_child(rider)
			rider.set_seated(true)
			rider.follow(cart, slot)
			rider._process(STEP_S)
			rider._hero.settle()
			var seat_y: float = rider.global_position.y
			var sole: float = _bounds(rider._hero.feet[0], cart).position.y + cart.global_position.y - seat_y
			if absf(sole + 0.2) > 0.03:
				return "%s: in the golf cart its soles are %.2f m from the floor." % [id, sole + 0.2]
			var wanted: Vector3 = Passenger.WHEEL if slot < 0 else rider._hero.lap(1)
			var hand: Vector3 = rider._figure.global_transform.affine_inverse() * rider._hands[1].global_position
			if hand.distance_to(wanted) > 0.1:
				return "%s: in the golf cart, seat %d, its hand is %.2f m off." % [id, slot, hand.distance_to(wanted)]
			# A jump seat of the tractor has a step and a handle.
			rider._settle_in(Passenger.TREAD_Y, Passenger.HANDLE)
			rider._hero.settle()
			hand = rider._figure.global_transform.affine_inverse() * rider._hands[1].global_position
			if hand.distance_to(Passenger.HANDLE) > 0.1:
				return "%s: on a jump seat its hand is %.2f m from the handle." % [id, hand.distance_to(Passenger.HANDLE)]
			for side: int in 2:
				var tread: float = _bounds(rider._hero.feet[side], rider._figure).position.y
				if absf(tread - Passenger.TREAD_Y) > 0.02:
					return "%s: on a jump seat foot %d is %.2f m off the step." % [id, side, tread - Passenger.TREAD_Y]
			rider.free()
		cart.free()
	return ""


func test_each_body_holds_the_oars_all_the_way() -> String:
	for id: String in HeroBody.ids():
		var boat := Boat.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(boat)
		var rower: WalkerModel = Boat.Rower.new(id)
		boat._hull.add_child(rower)
		rower.position = Vector3(0, 0.34, -0.3)
		rower.rotation.y = PI
		rower.set_seated(true)
		for pulled: float in [0.0, 0.3, 0.6, 1.0]:
			var sweep: float = lerpf(rower.reaches(), 0.55, pulled)
			for i: int in 2:
				var side: float = i * 2.0 - 1.0
				boat._oars[i].rotation = Vector3(0.0, -side * sweep, -side * 0.2)
			rower.row(pulled, boat._oars)
			for i: int in 2:
				var hand: Vector3 = boat._oars[i].global_transform.affine_inverse() * rower._hands[1 - i].global_position
				if Vector2(hand.y, hand.z).length() > 0.13:
					return "%s: at %.1f of the stroke a hand is %.2f m off its oar." % [id, pulled, Vector2(hand.y, hand.z).length()]
		boat.free()
	return ""


func test_the_wind_spoons_turn_faster_when_mika_runs() -> String:
	var model := WalkerModel.new("", "mika")
	(Engine.get_main_loop() as SceneTree).root.add_child(model)
	var spoons: Node3D = null
	for bit: HeroBody.Loose in model._hero.loose:
		if bit.spin > 0.0:
			spoons = bit.node.get_child(0) as Node3D
	if spoons == null:
		model.free()
		return "Mika has no spoons that turn."
	_wait(model, 0.5, 0.0)
	var calm: float = spoons.rotation.y
	_wait(model, 0.5, 6.0)
	var quick: float = spoons.rotation.y - calm
	model.free()
	return "" if calm > 0.0 and quick > calm * 3.0 else "They turn %.2f standing and %.2f running." % [calm, quick]


func test_the_order_of_dressing_does_not_matter() -> String:
	return _each(func(model: WalkerModel) -> String:
		var dress: Array[Callable] = [
			func() -> void: model.set_suit(WalkerModel.GUEST_SUITS[0]),
			func() -> void: model.set_loadout({
				Loadout.HEAD: "sun_brim_hat", Loadout.UPPER: "calibration_lab_coat", Loadout.LOWER: "botanist_waders" }),
			func() -> void: model.set_coat_color("teal"),
			func() -> void: model.set_poncho("plum"),
			func() -> void: model.set_seated(true)]
		var wanted: Array[String] = []
		for first: int in dress.size():
			for way: int in [1, -1]:
				for i: int in dress.size():
					dress[posmod(first + i * way, dress.size())].call()
				var seen: Array[String] = _shape(model)
				# The coat under the poncho counts too.
				model.set_poncho("")
				seen += _shape(model)
				if wanted.is_empty():
					wanted = seen
				elif seen != wanted:
					return "Starting with step %d, way %d, it looks different: %s." % [
						first, way, seen.filter(func(line: String) -> bool: return line not in wanted)]
				model.set_seated(false)
				model.set_coat_color("")
				model.set_loadout({})
				model.set_suit(WalkerModel.GUEST_SUITS[1])
		return "")


func test_a_made_tool_stays_off_the_ground_at_any_speed() -> String:
	return _each(func(model: WalkerModel) -> String:
		for kind: String in Smithing.numbers().kinds:
			var tool := WalkerModel.HandTool.new(model, { "id": 1, "kind": kind })
			model._hands[1].add_child(tool)
			for speed: float in [0.0, Walker.SPEED_MPS, Walker.SPEED_MPS * Walker.RUN_MULTIPLIER]:
				model.speed_mps = speed
				for i: int in 60:
					_step(model)
					tool.pose()
					var low: float = (tool.tool.global_transform * tool.bounds).position.y
					if not tool.visible or low < 0.0:
						return "The %s is %.3f m over the ground at %.1f m/s." % [kind, low, speed]
			tool.free()
		return "")


func test_both_hands_stay_on_every_handlebar() -> String:
	var problem: String = _each(func(model: WalkerModel) -> String:
		for kind: String in [FirstWheels.SCOOTER, FirstWheels.ELECTRIC, FirstWheels.ATV, FirstWheels.MOTORCYCLE, FirstWheels.MINE_CART]:
			CoopWalkers.rolling["rider"] = kind
			CoopWalkers.last_ride["rider"] = kind
			for i: int in 40:
				model.show_gear("rider")
				_step(model)
			for side: int in 2:
				var point: Vector3 = { FirstWheels.ATV: WalkerMotion.ATV_GRIP_RIGHT, FirstWheels.MOTORCYCLE: Motorcycle.GRIP_RIGHT,
					FirstWheels.MINE_CART: MineCart.GRIP_RIGHT }.get(kind, HeroMotion.SCOOTER_GRIP)
				point.x *= -1.0 if side == 0 else 1.0
				var off: float = model._hands[side].global_position.distance_to(model.to_global(point))
				if off > 0.05:
					return "Hand %d is %.3f m from the handlebar of the %s." % [side, off, kind]
		return "")
	CoopWalkers.rolling.erase("rider")
	CoopWalkers.last_ride.erase("rider")
	return problem
