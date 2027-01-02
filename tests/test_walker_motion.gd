extends RefCounted
## The player's figure in motion: it walks, idles and holds things without moving itself.

const Passenger: GDScript = preload("res://scripts/walker/tractor_passenger.gd")


func _walk(model: WalkerModel, speed: float, seconds: float) -> void:
	model.speed_mps = speed
	for i: int in int(seconds * 60.0):
		model._process(1.0 / 60.0)


func test_walking_swings_and_standing_settles() -> String:
	var model := WalkerModel.new()
	var feet: Array[Node3D] = model._hero.feet
	model._hero.settle()
	var rest: Array[Vector3] = [feet[0].position, feet[1].position]
	var strides: Array[PackedFloat32Array] = [[], [], []]
	var lifted: float = 0.0
	var problem: String = ""
	model.speed_mps = Walker.SPEED_MPS
	for i: int in 240:
		model._process(1.0 / 60.0)
		model._hero.settle()
		if i >= 60:
			strides[0].append(feet[0].position.z - rest[0].z)
			strides[1].append(feet[1].position.z - rest[1].z)
			# An arm that swings forward has a positive angle, and a foot in front a negative z.
			strides[2].append(-model._arms[0].rotation.x)
			lifted = maxf(lifted, feet[0].position.y - rest[0].y)
	if _together(strides[0], strides[1]) > -0.7 or _together(strides[0], strides[2]) > -0.7:
		problem = "Legs must alternate, and each arm must swing against its leg: %.2f, %.2f" % [_together(strides[0], strides[1]), _together(strides[0], strides[2])]
	var order: PackedFloat32Array = strides[0].duplicate()
	order.sort()
	if order[0] > -0.03 or order[-1] < 0.03 or lifted < 0.03:
		problem = "A walking leg must reach both ways and leave the ground: %.3f, %.3f, %.3f" % [order[0], order[-1], lifted]
	_walk(model, 0.0, 2.0)
	model._hero.settle()
	for side: int in 2:
		if feet[side].position.distance_to(rest[side]) > 0.001:
			problem = "The feet must settle when it stops: %s, not %s." % [feet[side].position, rest[side]]
	if not model.transform.is_equal_approx(Transform3D.IDENTITY):
		problem = "Moving its joints must not move the model itself."
	model.free()
	return problem


## How alike two movements are: 1 is the same, -1 is opposite.
func _together(one: PackedFloat32Array, two: PackedFloat32Array) -> float:
	var middle := Vector2.ZERO
	for i: int in one.size():
		middle += Vector2(one[i], two[i]) / one.size()
	var sums := Vector3.ZERO
	for i: int in one.size():
		var off := Vector2(one[i], two[i]) - middle
		sums += Vector3(off.x * off.y, off.x * off.x, off.y * off.y)
	return sums.x / maxf(sqrt(sums.y * sums.z), 0.000001)


func test_feet_stay_above_the_ground() -> String:
	var model := WalkerModel.new()
	var lowest: float = INF
	model.speed_mps = Walker.SPEED_MPS * Walker.RUN_MULTIPLIER
	for i: int in 120:
		model._process(1.0 / 60.0)
		for foot: Node3D in model._hero.feet:
			var boot := foot.get_child(0) as MeshInstance3D
			var pose: Transform3D = boot.transform
			var above: Node3D = boot.get_parent_node_3d()
			while above != model:
				pose = above.transform * pose
				above = above.get_parent_node_3d()
			var low: float = (pose * boot.get_aabb()).position.y
			lowest = minf(lowest, low)
	model.free()
	if lowest < -0.09 or lowest > 0.05:
		return "The boots of a runner come down to %.3f m." % lowest
	return ""


func test_idle_breathes_then_shows_its_habit_and_walking_stops_it() -> String:
	var model := WalkerModel.new()
	var low: float = INF
	var high: float = -INF
	for i: int in 240:
		model._process(1.0 / 60.0)
		low = minf(low, model._upper.scale.y)
		high = maxf(high, model._upper.scale.y)
	var problem: String = ""
	if high - low < 0.005 or high - low > 0.06:
		problem = "Standing must breathe a little, stretched %.4f" % (high - low)
	if model._motion._reaching[1] > 0.0:
		problem = "Its habit begins too soon."
	_walk(model, 0.0, model._hero.number("gesture_every_s") - 4.0 + 1.0)
	if model._motion._reaching[1] < 0.9:
		problem = "After a while it must lift a hand to look far away."
	_walk(model, Walker.SPEED_MPS, 1.0)
	if model._motion._reaching[1] > 0.0:
		problem = "Walking must take the hand down again."
	model.free()
	return problem


func test_reading_raises_the_meter_for_a_moment() -> String:
	var model := WalkerModel.new()
	var problem: String = ""
	model._motion.read()
	_walk(model, 0.0, 1.0)
	if model._arms[0].rotation.x < 0.5 or model._arms[1].rotation.x > 0.2 or not model._motion.shows_meter():
		problem = "Reading must raise the meter in the left hand only."
	_walk(model, 0.0, WalkerMotion.READ_S)
	if model._motion.shows_meter() or model._arms[0].rotation.x > 0.1:
		problem = "The meter must go away after the reading."
	model._motion.read()
	_walk(model, Walker.SPEED_MPS, 0.1)
	if model._motion.shows_meter():
		problem = "Walking must put the meter away."
	model.free()
	return problem


func test_only_its_own_new_reading_raises_the_meter() -> String:
	var before: Dictionary = GameState.action_counts.duplicate(true)
	GameState.action_counts["reader"] = { GameState.BATTERY_CHECK_COUNT: { "day": 1, "count": 2 } }
	var model := WalkerModel.new("reader")
	var problem: String = ""
	_walk(model, 0.0, 0.5)
	if model._motion.shows_meter():
		problem = "Readings from before must not raise the meter."
	GameState.action_counts["other"] = { GameState.FUEL_DIP_COUNT: { "day": 1, "count": 1 } }
	_walk(model, 0.0, 0.5)
	if model._motion.shows_meter():
		problem = "Another player's reading must not raise this meter."
	for reading: String in WalkerModel.READINGS:
		GameState.action_counts["reader"][reading] = { "day": 1, "count": 3 }
		_walk(model, 0.0, 0.1)
		if not model._motion.shows_meter():
			problem = "A %s must raise the meter." % reading
		_walk(model, 0.0, WalkerMotion.READ_S)
	model.free()
	GameState.action_counts = before
	return problem


func test_the_hand_with_the_can_hangs_nearly_still() -> String:
	var model := WalkerModel.new()
	model._motion.carries = true
	model.speed_mps = Walker.SPEED_MPS
	var most: float = 0.0
	for i: int in 120:
		model._process(1.0 / 60.0)
		if i > 60:
			most = maxf(most, absf(model._arms[1].rotation.x))
	model._motion.read()
	_walk(model, 0.0, model._hero.number("gesture_every_s") + 1.0)
	var taps: bool = model._motion.shows_meter() or model._motion._reaching[1] > 0.0
	model.free()
	if taps:
		return "It has no free hand for a meter or a habit."
	return "" if most < 0.3 else "The hand with the can swung %.2f rad" % most


func test_sitting_down_mid_step_and_getting_up_is_clean() -> String:
	var model := WalkerModel.new()
	model.set_coat_color("teal")
	var standing: Array[Transform3D] = _joints(model)
	_walk(model, Walker.SPEED_MPS, 0.4)
	model.set_seated(true)
	var problem: String = ""
	var fresh := WalkerModel.new()
	fresh.set_coat_color("teal")
	fresh.set_seated(true)
	if _joints(model) != _joints(fresh):
		problem = "Sitting down mid-step must give the same seat pose."
	model.set_seated(false)
	var up: Array[Transform3D] = _joints(model)
	var same: bool = up.size() == standing.size()
	for i: int in up.size():
		same = same and up[i].is_equal_approx(standing[i])
	if not same:
		problem = "Getting up must give the standing pose."
	fresh.free()
	model.free()
	return problem


func _joints(model: WalkerModel) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	# The legs and hands of a body take the pose of the walker when it is drawn.
	model._hero.settle()
	for part: Node in model.find_children("*", "Node3D", true, false):
		out.append((part as Node3D).transform)
	return out


func test_all_clothes_clear_the_seat() -> String:
	var worst: String = ""
	for slot: StringName in [Loadout.HEAD, Loadout.UPPER, Loadout.LOWER]:
		for part: Dictionary in Loadout.parts_of(slot):
			for who: int in 6:
				var id: String = HeroBody.ids()[who % 3]
				var seated_first: bool = who > 2
				var model := WalkerModel.new("", id)
				if seated_first:
					model.set_seated(true)
				model.set_loadout({slot: part["id"]})
				model.set_coat_color("teal")
				model.set_seated(true)
				var low: float = _lowest(model)
				if low < -0.15:
					worst = "%s on %s hangs %.3f m below the seat." % [part["id"], id, -low]
				model.set_seated(false)
				var fresh := WalkerModel.new("", id)
				fresh.set_loadout({slot: part["id"]})
				fresh.set_coat_color("teal")
				if not is_equal_approx(_lowest(model), _lowest(fresh)):
					worst = "%s must hang as before after getting up." % part["id"]
				fresh.free()
				model.free()
	return worst


func _lowest(model: WalkerModel) -> float:
	model._hero.settle()
	var low: float = INF
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		var pose: Transform3D = mesh.transform
		var parent: Node3D = mesh.get_parent_node_3d()
		while parent != model:
			pose = parent.transform * pose
			parent = parent.get_parent_node_3d()
		# A box around a tilted boot is much bigger than the boot.
		for corner: Vector3 in _drawn(mesh, model):
			low = minf(low, (pose * corner).y)
	return low


## The corners of a mesh as they are drawn: a lab coat is bent by its bones.
func _drawn(mesh: MeshInstance3D, model: WalkerModel) -> PackedVector3Array:
	if mesh.mesh == null:
		return []
	if not mesh.mesh is ArrayMesh or not HeroCoat.moves(mesh.mesh):
		return mesh.mesh.get_faces()
	var bones: HeroCoat = model._hero.coat_bones
	var moved: Array[Transform3D] = []
	for bone: int in bones.get_bone_count():
		moved.append(bones.get_bone_global_pose(bone) * bones.get_bone_global_rest(bone).affine_inverse())
	var out := PackedVector3Array()
	for surface: int in mesh.mesh.get_surface_count():
		var data: Array = mesh.mesh.surface_get_arrays(surface)
		var corners: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var held: PackedInt32Array = data[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
		var each: int = held.size() / corners.size()
		for i: int in corners.size():
			var at := Vector3.ZERO
			for k: int in each:
				at += moved[held[i * each + k]] * corners[i] * weights[i * each + k]
			out.append(at)
	return out


## The box of one mesh in its own space, as the body holds it now.
func box_of(mesh: MeshInstance3D, model: WalkerModel) -> AABB:
	var corners: PackedVector3Array = _drawn(mesh, model)
	if corners.is_empty():
		return AABB()
	var box := AABB(corners[0], Vector3.ZERO)
	for corner: Vector3 in corners:
		box = box.expand(corner)
	return box


## The box around every mesh of the model, in the model's own space.
func _bounds(model: WalkerModel) -> AABB:
	model._hero.settle()
	var out := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var pose: Transform3D = mesh.transform
		var parent: Node3D = mesh.get_parent_node_3d()
		while parent != model:
			pose = parent.transform * pose
			parent = parent.get_parent_node_3d()
		var box: AABB = pose * mesh.get_aabb()
		out = out.merge(box) if out.has_surface() else box
	return out


func test_a_hidden_walker_rests_and_keeps_its_readings() -> String:
	var before: Dictionary = GameState.action_counts.duplicate(true)
	GameState.action_counts.erase("reader")
	var level := Node3D.new()
	var model := WalkerModel.new("reader")
	level.add_child(model)
	(Engine.get_main_loop() as SceneTree).root.add_child(level)
	level.visible = false
	var problem: String = ""
	_walk(model, Walker.SPEED_MPS, 0.5)
	if model._motion._gait != 0.0:
		problem = "A hidden walker must not move its joints."
	GameState.action_counts["reader"] = { GameState.READ_PROBE_COUNT: { "count": 1 } }
	_walk(model, 0.0, 0.1)
	level.visible = true
	_walk(model, 0.0, 0.5)
	if model._motion.shows_meter():
		problem = "A reading taken while it was hidden must not raise the meter later."
	_walk(model, Walker.SPEED_MPS, 0.5)
	if model._motion._gait < 0.5:
		problem = "It must walk again when it shows."
	level.free()
	GameState.action_counts = before
	return problem


func test_the_can_and_the_meter_are_put_away_on_a_seat() -> String:
	var before: Dictionary = GameState.fuel_in_hand.duplicate(true)
	GameState.fuel_in_hand["carrier"] = 3.0
	var model := WalkerModel.new("carrier")
	var problem: String = ""
	_walk(model, 0.0, 0.5)
	if not model._fuel_can.visible or not model._motion.carries:
		problem = "The can must be in its hand."
	model.set_seated(true)
	if model._fuel_can.visible or model._motion.carries:
		problem = "The can must not be in its hand on a seat."
	model.set_seated(false)
	if not model._fuel_can.visible or not model._motion.carries:
		problem = "The can must be back in its hand after getting up."
	GameState.fuel_in_hand.erase("carrier")
	GameState.fuel_changed.emit()
	model._motion.read()
	_walk(model, 0.0, 0.5)
	if model._fuel_can.visible or not model._meter.visible:
		problem = "With the can empty, reading must show the meter."
	model.set_seated(true)
	if model._meter.visible or model._motion.shows_meter():
		problem = "Sitting down must put the meter away."
	model.free()
	GameState.fuel_in_hand = before
	return problem


func test_dressing_in_any_order_looks_the_same() -> String:
	var dress: Array[Callable] = [
		func(model: WalkerModel) -> void: model.set_suit(WalkerModel.GUEST_SUITS[0]),
		func(model: WalkerModel) -> void: model.set_loadout({
			Loadout.HEAD: "sun_brim_hat", Loadout.UPPER: "calibration_lab_coat", Loadout.LOWER: "botanist_waders" }),
		func(model: WalkerModel) -> void: model.set_coat_color("teal"),
		func(model: WalkerModel) -> void: model.set_seated(true),
		func(model: WalkerModel) -> void: model.set_name_tag("Pat"),
	]
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var wanted: Array[String] = []
	for first: int in dress.size():
		for backwards: bool in [false, true]:
			for enters_after: int in [0, 2, dress.size()]:
				var model := WalkerModel.new()
				for i: int in dress.size() + 1:
					if i == enters_after:
						root.add_child(model)
					if i < dress.size():
						dress[posmod(first + (-i if backwards else i), dress.size())].call(model)
				var seen: Array[String] = _looks(model)
				model.free()
				if wanted.is_empty():
					wanted = seen
				elif seen != wanted:
					return "Starting with step %d (backwards: %s, enters after %d) looks different." % [first, backwards, enters_after]
	return "" if wanted.size() > 10 else "It has only %d parts." % wanted.size()


## Every part with its place on the model, its color and whether it shows, in a fixed order.
func _looks(model: WalkerModel) -> Array[String]:
	var out: Array[String] = []
	for part: Node in model.find_children("*", "GeometryInstance3D", true, false):
		var place := Transform3D.IDENTITY
		var shows: bool = true
		var at := part as Node3D
		while at != model:
			place = at.transform * place
			shows = shows and at.visible
			at = at.get_parent_node_3d()
		var paints: Array[Color] = []
		if part is MeshInstance3D and (part as MeshInstance3D).mesh != null:
			for surface: int in (part as MeshInstance3D).mesh.get_surface_count():
				var paint := (part as MeshInstance3D).get_active_material(surface) as StandardMaterial3D
				paints.append(paint.albedo_color if paint != null else Color.BLACK)
		out.append("%s %s %s" % [place, shows, paints])
	out.sort()
	return out


func test_undressing_leaves_nothing_behind() -> String:
	var model := WalkerModel.new()
	var bare: Array[String] = _looks(model)
	var problem: String = ""
	for slot: StringName in [Loadout.HEAD, Loadout.UPPER, Loadout.LOWER]:
		for part: Dictionary in Loadout.parts_of(slot):
			if part["id"] == Loadout.default_parts()[slot]:
				continue
			model.set_loadout({slot: part["id"]})
			if _looks(model) == bare:
				problem = "%s must show." % part["id"]
			model.set_loadout({})
			if _looks(model) != bare:
				problem = "Taking off %s must bring the old look back." % part["id"]
	model.set_coat_color("teal")
	if _looks(model) == bare:
		problem = "The coat must show."
	model.set_coat_color("")
	if _looks(model) != bare:
		problem = "Taking off the coat must bring the old look back."
	model.free()
	return problem


func test_a_new_coat_color_replaces_the_old_one() -> String:
	var changed := WalkerModel.new()
	changed.set_coat_color("teal")
	var teal: Array[String] = _looks(changed)
	changed.set_coat_color("terra")
	var fresh := WalkerModel.new()
	fresh.set_coat_color("terra")
	var problem: String = ""
	if _looks(changed) == teal:
		problem = "A new coat color must show."
	elif _looks(changed) != _looks(fresh):
		problem = "Nothing of the old coat may stay on."
	var back: MeshInstance3D = fresh.get("_coat_root").get_child(0)
	for sleeve: MeshInstance3D in fresh.get("_coat_sleeves"):
		if sleeve.get_active_material(0).albedo_color != back.get_active_material(0).albedo_color:
			problem = "%s must have the color of the coat." % sleeve.name
	changed.free()
	fresh.free()
	return problem


func test_coat_sleeves_swing_with_the_arms() -> String:
	var problem: String = ""
	for coat: Callable in [
			func(model: WalkerModel) -> void: model.set_coat_color("teal"),
			func(model: WalkerModel) -> void: model.set_loadout({Loadout.UPPER: "calibration_lab_coat"})]:
		var model := WalkerModel.new()
		var before: Dictionary[MeshInstance3D, bool] = {}
		for piece: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			before[piece] = true
		coat.call(model)
		for side: int in 2:
			var upper: int = 0
			var lower: int = 0
			for piece: MeshInstance3D in model._arms[side].find_children("*", "MeshInstance3D", true, false):
				if not before.has(piece):
					lower += int(model._elbows[side].is_ancestor_of(piece))
					upper += int(not model._elbows[side].is_ancestor_of(piece))
			if upper != 1 or lower != 1:
				problem = "%s must carry one half of its sleeve over the elbow and one under it, found %d and %d." % [model._arms[side].name, upper, lower]
		model.free()
	return problem


func test_blankets_ride_with_the_pack() -> String:
	var problem: String = ""
	for part_id: StringName in [&"mechanic_coverall", &"botanist_field_vest"]:
		var model := WalkerModel.new()
		model.set_loadout({Loadout.UPPER: part_id})
		var roll: Node = model.find_child((String(part_id) + "_roll").to_pascal_case(), true, false)
		if roll == null:
			problem = "%s must bring its blanket." % part_id
		elif roll.get_parent() != model.get("_pack"):
			problem = "The blanket of %s must be on the pack, which shrinks on a seat." % part_id
		model.free()
	return problem


func test_the_needle_moves_with_the_steps() -> String:
	var model := WalkerModel.new()
	var needle: Node3D = model.get("_needle")
	var at_rest: Basis = needle.basis
	_walk(model, Walker.SPEED_MPS, 1.0)
	var least: float = INF
	var most: float = -INF
	for _frame: int in 60:
		_walk(model, Walker.SPEED_MPS, 1.001 / 60.0)
		var turn: float = (at_rest.inverse() * needle.basis).get_euler().z
		least = minf(least, turn)
		most = maxf(most, turn)
	var face: Vector3 = needle.basis * Vector3.BACK
	var leans: float = face.y
	var off: float = face.angle_to(at_rest * Vector3.BACK)
	model.free()
	if most - least < 0.5:
		return "The needle must jump with each step, not only hang lower: it moved %.2f." % (most - least)
	if off > 0.001 or leans < 0.2:
		return "The needle must stay flat on its dial, which leans back to face the high camera."
	return ""


func test_the_pack_fits_the_jump_seat() -> String:
	var problem: String = ""
	for id: String in HeroBody.ids():
		var model: WalkerModel = Passenger.new(id)
		var seat: Dictionary[StringName, AABB] = {}
		for part: MeshInstance3D in model.seat.find_children("*", "MeshInstance3D", true, false):
			seat[part.name] = _box_in(part, model)
		for part: MeshInstance3D in model._pack.find_children("*", "MeshInstance3D", true, false):
			if not part.visible:
				continue
			var box: AABB = _box_in(part, model)
			if box.position.y < seat[&"Cushion"].end.y:
				problem = "%s: %s is %.3f m in the cushion." % [id, part.name, seat[&"Cushion"].end.y - box.position.y]
			if box.end.z > seat[&"Pad"].position.z + 0.005:
				problem = "%s: %s is %.3f m in the backrest." % [id, part.name, box.end.z - seat[&"Pad"].position.z]
			if maxf(-box.position.x, box.end.x) > 0.18:
				problem = "%s: %s reaches %.3f m to the side, into the deck beside the seat." % [id, part.name, maxf(-box.position.x, box.end.x)]
		model.set_seated(false)
		if not model._wrench.visible:
			problem = "The wrench must be back on the pack after a ride."
		model.free()
	return problem


func _box_in(part: MeshInstance3D, model: WalkerModel) -> AABB:
	var place: Transform3D = part.transform
	var above: Node3D = part.get_parent_node_3d()
	while above != model:
		place = above.transform * place
		above = above.get_parent_node_3d()
	return place * part.get_aabb()


func test_no_hat_reaches_the_name_tag() -> String:
	var problem: String = ""
	for part: Dictionary in Loadout.parts_of(Loadout.HEAD):
		var model := WalkerModel.new()
		model.set_loadout({Loadout.HEAD: part["id"]})
		model.set_name_tag("Pat")
		for i: int in 20:
			_walk(model, Walker.SPEED_MPS, 0.05)
			if _bounds(model).end.y >= model._name_tag.position.y - NameTag.ROW_M / 2.0:
				problem = "%s is %.2f m tall and touches the name tag." % [part["id"], _bounds(model).end.y]
		model.free()
	return problem


func test_suits_are_not_shared() -> String:
	var one := WalkerModel.new()
	var two := WalkerModel.new()
	var before: Array[String] = _looks(two)
	one.set_suit(WalkerModel.GUEST_SUITS[0])
	var problem: String = ""
	if _looks(two) != before:
		problem = "Dyeing one suit must not change another."
	if _looks(one) == before:
		problem = "The dyed suit must change."
	one.free()
	two.free()
	return problem


func test_any_frame_length_is_safe() -> String:
	var problem: String = ""
	for delta: float in [0.0, 0.00001, 5.0, 100000.0]:
		for speed: float in [0.0, Walker.SPEED_MPS]:
			var model := WalkerModel.new()
			model.speed_mps = speed
			for i: int in 3:
				model._process(delta)
			for joint: Transform3D in _joints(model):
				if not joint.is_finite() or absf(joint.basis.determinant()) < 0.000001 or joint.origin.length() > 3.0:
					problem = "A frame of %s s at %s m/s breaks a joint: %s" % [delta, speed, joint]
			model.free()
	return problem


func test_seated_boot_lift_and_return() -> String:
	var problem: String = ""
	for id: String in HeroBody.ids():
		var model := WalkerModel.new("", id)
		var feet: Array[Node3D] = model._hero.feet
		model._hero.settle()
		var rest: Array[Transform3D] = [feet[0].transform, feet[1].transform]
		_walk(model, Walker.SPEED_MPS, 0.4)
		for _round: int in 2:
			model.set_seated(true)
			model._hero.settle()
			for side: int in 2:
				# Over the seat the height is counted from the cushion.
				var low: float = (feet[side].transform * model._hero.sole(side)).position.y
				if feet[side].position.z > -0.2:
					problem = "%s: a seated foot must be out in front, found z = %.3f m." % [id, feet[side].position.z]
				if low < -0.08 or low > 0.12:
					problem = "%s: a seated foot is %.3f m over the cushion." % [id, low]
				if (feet[side].basis * Vector3.FORWARD).y < 0.5:
					problem = "%s: on a chair the toes point up." % id
			if model._shadow.visible or model._wrench.visible:
				problem = "The shadow and the wrench must be hidden on a seat."
			model.set_seated(false)
			model._hero.settle()
			for side: int in 2:
				if not feet[side].transform.is_equal_approx(rest[side]):
					problem = "%s: a standing foot did not come back: %s, not %s." % [id, feet[side].transform, rest[side]]
			if not model._shadow.visible or not model._wrench.visible:
				problem = "The shadow and the wrench must come back."
		model.free()
	return problem


func test_meter_follows_the_left_elbow() -> String:
	var model := WalkerModel.new()
	var problem: String = ""
	if model._meter != null:
		model.free()
		return "Before first use there must be no meter."
	var first_meter: Node3D = null
	for sample: Array in [[0.8, 0.2, 0.6], [1.4, 0.3, 1.1]]:
		model.pose_arm(0, float(sample[0]), float(sample[1]), float(sample[2]))
		model.show_meter(true)
		if model._meter == null or model._meter.get_parent() != model._hands[0] or model._hands[0].get_child_count() != 1:
			problem = "Meter must be a single child of the left hand."
			break
		if first_meter == null:
			first_meter = model._meter
		elif model._meter != first_meter:
			problem = "Meter instance must be reused."
			break
		if not (model._meter is MeshInstance3D) or (model._meter as MeshInstance3D).mesh != OperatorArt._all()["meter"]["mesh"]:
			problem = "Meter must use OperatorArt meter mesh."
			break
		if not model._meter.visible:
			problem = "Meter must be visible when shown."
			break
		var combined: float = model._arms[0].rotation.x + model._elbows[0].rotation.x + model._meter.rotation.x
		if absf(combined - (-WalkerModel.METER_LEAN_RAD)) > 0.001:
			problem = "Combined X turn must be -0.35 rad, got %.4f rad." % combined
			break
		model.show_meter(false)
		if model._meter.visible or model._hands[0].get_child_count() != 1:
			problem = "Hiding must hide without duplicating the meter."
			break
		model.show_meter(true)
		if not model._meter.visible or model._meter != first_meter:
			problem = "Re-showing must reuse the same meter."
			break
	if problem == "":
		model._motion.read()
		_walk(model, 0.0, 0.5)
		if model._meter == null or not model._meter.visible:
			problem = "Timed read must show the meter."
		else:
			var read_combined: float = model._arms[0].rotation.x + model._elbows[0].rotation.x + model._meter.rotation.x
			if absf(read_combined - (-WalkerModel.METER_LEAN_RAD)) > 0.001:
				problem = "Timed read combined X turn must be -0.35 rad, got %.4f rad." % read_combined
	model.free()
	return problem
