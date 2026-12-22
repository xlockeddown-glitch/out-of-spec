extends RefCounted
## The player's figure in motion: it walks, idles and holds things without moving itself.


func _walk(model: WalkerModel, speed: float, seconds: float) -> void:
	model.speed_mps = speed
	for i: int in int(seconds * 60.0):
		model._process(1.0 / 60.0)


func test_walking_swings_and_standing_settles() -> String:
	var model := WalkerModel.new()
	var front: float = 0.0
	var back: float = 0.0
	var lifted: float = 0.0
	var rest_y: float = model._legs[0].position.y
	var problem: String = ""
	model.speed_mps = Walker.SPEED_MPS
	for i: int in 120:
		model._process(1.0 / 60.0)
		front = minf(front, model._legs[0].position.z)
		back = maxf(back, model._legs[0].position.z)
		lifted = maxf(lifted, model._legs[0].position.y - rest_y)
		var together: float = model._legs[0].position.z * model._legs[1].position.z
		var arm: float = model._arms[0].rotation.x * model._legs[0].rotation.x
		if together > 0.00001 or arm > 0.00001:
			problem = "Legs must alternate, and each arm must swing against its leg."
	if front > -0.03 or back < 0.03 or lifted < 0.03:
		problem = "A walking leg must reach both ways and leave the ground: %.3f, %.3f, %.3f" % [front, back, lifted]
	_walk(model, 0.0, 2.0)
	for leg: MeshInstance3D in model._legs:
		if absf(leg.position.z) > 0.001 or absf(leg.position.y - rest_y) > 0.001:
			problem = "The feet must settle when it stops."
	if not model.transform.is_equal_approx(Transform3D.IDENTITY):
		problem = "Moving its joints must not move the model itself."
	model.free()
	return problem


func test_feet_stay_above_the_ground() -> String:
	var model := WalkerModel.new()
	var problem: String = ""
	model.speed_mps = Walker.SPEED_MPS * Walker.RUN_MULTIPLIER
	for i: int in 120:
		model._process(1.0 / 60.0)
		for leg: MeshInstance3D in model._legs:
			for part: MeshInstance3D in leg.find_children("*", "MeshInstance3D", true, false):
				var low: float = (leg.transform * (part.transform * part.get_aabb())).position.y
				if low < -0.09:
					problem = "A boot is %.3f m under the ground." % -low
	model.free()
	return problem


func test_idle_breathes_then_taps_and_walking_stops_it() -> String:
	var model := WalkerModel.new()
	var low: float = INF
	var high: float = -INF
	for i: int in 240:
		model._process(1.0 / 60.0)
		low = minf(low, model._upper.position.y)
		high = maxf(high, model._upper.position.y)
	var problem: String = ""
	if high - low < 0.005 or high - low > 0.06:
		problem = "Standing must breathe a little, moved %.4f m" % (high - low)
	if model._motion.is_tapping():
		problem = "It taps too soon."
	_walk(model, 0.0, WalkerMotion.TAP_AFTER_S - 3.0)
	if not model._motion.is_tapping() or model._arms[0].rotation.x < 0.5:
		problem = "After a while it must raise its meter and tap it."
	_walk(model, Walker.SPEED_MPS, 1.0)
	if model._motion.is_tapping() or model._motion.shows_meter():
		problem = "Walking must put the meter away."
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
	_walk(model, 0.0, WalkerMotion.TAP_AFTER_S + 1.0)
	var taps: bool = model._motion.shows_meter()
	model.free()
	if taps:
		return "It has no free hand to tap a meter."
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
	if _joints(model) != standing:
		problem = "Getting up must give the standing pose."
	fresh.free()
	model.free()
	return problem


func _joints(model: WalkerModel) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for part: Node in model.find_children("*", "Node3D", true, false):
		out.append((part as Node3D).transform)
	return out


func test_all_clothes_clear_the_seat() -> String:
	var worst: String = ""
	for slot: StringName in [Loadout.HEAD, Loadout.UPPER, Loadout.LOWER]:
		for part: Dictionary in Loadout.parts_of(slot):
			for seated_first: bool in [false, true]:
				var model := WalkerModel.new()
				if seated_first:
					model.set_seated(true)
				model.set_loadout({slot: part["id"]})
				model.set_coat_color("teal")
				model.set_seated(true)
				var low: float = _lowest(model)
				if low < -0.15:
					worst = "%s hangs %.3f m below the seat." % [part["id"], -low]
				model.set_seated(false)
				var fresh := WalkerModel.new()
				fresh.set_loadout({slot: part["id"]})
				fresh.set_coat_color("teal")
				if not is_equal_approx(_lowest(model), _lowest(fresh)):
					worst = "%s must hang as before after getting up." % part["id"]
				fresh.free()
				model.free()
	return worst


func _lowest(model: WalkerModel) -> float:
	return _bounds(model).position.y


## The box around every mesh of the model, in the model's own space.
func _bounds(model: WalkerModel) -> AABB:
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
		var paint: StandardMaterial3D = null
		if part is MeshInstance3D:
			paint = (part as MeshInstance3D).get_active_material(0) as StandardMaterial3D
		out.append("%s %s %s" % [place, shows, paint.albedo_color if paint != null else Color.BLACK])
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
	if not CuteLook.enabled():
		return ""  # Classic coats have no sleeves.
	var problem: String = ""
	for coat: Callable in [
			func(model: WalkerModel) -> void: model.set_coat_color("teal"),
			func(model: WalkerModel) -> void: model.set_loadout({Loadout.UPPER: "calibration_lab_coat"})]:
		var model := WalkerModel.new()
		var before: Array[int] = []
		for joint: Node3D in model._arms + model._elbows:
			before.append(joint.get_child_count())
		coat.call(model)
		for joint: Node3D in model._arms + model._elbows:
			if joint.get_child_count() != before.pop_front() + 1:
				problem = "%s must carry one half of its sleeve." % joint.name
		model.free()
	return problem


func test_blankets_ride_with_the_pack() -> String:
	if not CuteLook.enabled():
		return ""  # Classic clothes have no blankets.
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
	if not CuteLook.enabled():
		return ""  # The classic pack has no dial.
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


func test_the_pack_clears_the_rover_deck() -> String:
	if not CuteLook.enabled():
		return ""  # The classic pack is a small box.
	var model := WalkerModel.new()
	model.set_seated(true)
	var pack: Node3D = model.get("_pack")
	var low: float = INF
	var wide: float = 0.0
	for part: MeshInstance3D in pack.find_children("*", "MeshInstance3D", true, false):
		var place: Transform3D = part.transform
		var above: Node3D = part.get_parent_node_3d()
		while above != model:
			place = above.transform * place
			above = above.get_parent_node_3d()
		var box: AABB = place * part.get_aabb()
		low = minf(low, box.position.y)
		if part.visible:
			wide = maxf(wide, maxf(-box.position.x, box.end.x))
	var wrench: Node3D = model.get("_wrench")
	model.set_seated(false)
	var back: bool = wrench.visible
	model.free()
	if not back:
		return "The wrench must be back on the pack after a ride."
	if wide > 0.18:
		return "The pack reaches %.3f m to the side, into the deck beside the seat." % wide
	return "" if low > 0.18 else "The pack hangs %.3f m over the seat, too low for the deck." % low


func test_no_hat_reaches_the_name_tag() -> String:
	var problem: String = ""
	for part: Dictionary in Loadout.parts_of(Loadout.HEAD):
		var model := WalkerModel.new()
		model.set_loadout({Loadout.HEAD: part["id"]})
		model.set_name_tag("Pat")
		for i: int in 20:
			_walk(model, Walker.SPEED_MPS, 0.05)
			if _bounds(model).end.y >= model._name_tag.position.y - WalkerModel.ROW_M / 2.0:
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
