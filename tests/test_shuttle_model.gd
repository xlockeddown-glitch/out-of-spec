extends RefCounted
## The shuttle at the hubs and on the farm's pad (slice 413): built the same every time and
## parked shut, collision that stays put while the ship flies, a door that opens for the
## walker, flights that can be cut short, and swaps that wait for a take-off without ever
## losing the player. The ship itself is mostly a stand-in with the same part names.

const SETTINGS: String = "user://test_shuttle_model_settings.cfg"
const DOOR_EDGE := Vector3(0.6, 0.95 + ShuttleModel.DOOR_LENGTH_M, 2.05)

var _nodes: Array[Node] = []


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _keep(node: Node) -> Node:
	_nodes.append(node)
	_tree().root.add_child(node)
	return node


func _cleanup() -> void:
	for node: Node in _nodes:
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.free()
	_nodes.clear()


## Runs `check` as if the shuttle's model files were missing.
func _without_models(check: Callable) -> Variant:
	var was: String = ShuttleModel.folder
	ShuttleModel.folder = "res://nowhere/"
	var result: Variant = check.call()
	ShuttleModel.folder = was
	return result


## A parked shuttle showing the test's own model in place of the real one, at `at`.
func _ship(at: Vector3 = Vector3.ZERO, solid: bool = true) -> ShuttleModel:
	var holder: Node3D = _keep(Node3D.new())
	var ship: ShuttleModel = ShuttleModel.add(holder, at, Color.WHITE, Color.GRAY, solid)
	ship.use_model(_stand_in())
	ship.set_process(false)  # the test moves the time
	return ship


func _stand_in() -> Node3D:
	var root := Node3D.new()
	for part: String in ["hull", "door", "legs", "bubble", "pod_a", "pod_b", "emit_thruster_a", "emit_thruster_b", "emit_flame_a", "emit_flame_b", "emit_lamp_a", "emit_cabin", "lid_a", "lid_b"]:
		var mesh := MeshInstance3D.new()
		mesh.name = part
		mesh.mesh = BoxMesh.new()
		mesh.mesh.surface_set_material(0, StandardMaterial3D.new())
		root.add_child(mesh)
	return root


func _run(ship: ShuttleModel, seconds: float) -> void:
	for i: int in roundi(seconds / 0.05):
		ship._process(0.05)


func _part(ship: ShuttleModel, part: String) -> MeshInstance3D:
	return ship.flyer.get_node("Ship/" + part) as MeshInstance3D


func _energy(ship: ShuttleModel, part: String) -> float:
	return (_part(ship, part).get_surface_override_material(0) as BaseMaterial3D).emission_energy_multiplier


func _reduced(on: bool) -> void:
	GameSettings.path = SETTINGS
	DirAccess.remove_absolute(SETTINGS)
	GameSettings.reset()
	if on:
		GameSettings.set_reduced_effects(true)


func _settings_back(was: String) -> void:
	DirAccess.remove_absolute(SETTINGS)
	GameSettings.path = was
	GameSettings.reset()


func _tree_lines(node: Node) -> Array[String]:
	var lines: Array[String] = []
	for child: Node in node.get_children():
		var at: String = str((child as Node3D).transform) if child is Node3D else ""
		lines.append("%s|%s|%s" % [child.get_class(), "" if child.name.begins_with("@") else String(child.name), at])
		lines.append_array(_tree_lines(child))
	return lines


## What is wrong with what is seen in the Flyer, or "": the real ship alone, or without its
## model the hull's boxes alone, each where it belongs.
func _seen_problem(ship: ShuttleModel, real: bool) -> String:
	var seen: Array = ship.flyer.get_children().map(func(node: Node) -> String: return String(node.name))
	if real:
		var model := ship.flyer.get_node_or_null(^"Ship") as Node3D
		if seen != ["Ship"] or model.scene_file_path != ShuttleModel.CUTE_SHIP or model.transform != Transform3D.IDENTITY:
			return "the real ship stands there alone, not %s." % [seen]
		return ""
	if seen.size() != ShuttleModel.BOXES.size() + 1 or not seen.has("ShuttleDetail"):
		return "only the hull's boxes stand in for the ship, not %s." % [seen]
	for part: String in ShuttleModel.BOXES:
		var box := ship.flyer.get_node_or_null(part) as MeshInstance3D
		if box == null or not box.visible or box.position != ShuttleModel.BOXES[part][0] or (box.mesh as BoxMesh).size != ShuttleModel.BOXES[part][1]:
			return "%s is not drawn in its place." % part
	return ""


func test_it_is_built_parked_and_the_same_every_time_with_or_without_its_model() -> String:
	var problems: Array[String] = []
	for real: bool in [true, false]:
		var lines: Array = []
		for i: int in 2:
			var holder: Node3D = _keep(Node3D.new())
			var build: Callable = func() -> ShuttleModel:
				return ShuttleModel.add(holder, Vector3(3.0, 0.0, 2.0), Color.WHITE, Color.GRAY)
			var ship: ShuttleModel = build.call() if real else _without_models(build)
			lines.append(_tree_lines(ship))
			if ship.is_flying() or ship.is_away() or ship.is_door_open() or ship.flyer.transform != Transform3D.IDENTITY:
				problems.append("model %s: it must be built parked with its door shut." % real)
			var wrong: String = _seen_problem(ship, real)
			if wrong != "":
				problems.append("model %s: %s" % [real, wrong])
			if ship.nose() != (Vector3.RIGHT if real else Vector3.LEFT):
				problems.append("model %s: its nose points %s." % [real, ship.nose()])
		if lines[0] != lines[1]:
			problems.append("model %s: two builds differ." % real)
	_cleanup()
	return "\n".join(problems)


## A model handed to a ship takes the place of the one it had: there is never a second ship.
func test_a_model_handed_over_replaces_the_old_one() -> String:
	var ship: ShuttleModel = _ship()
	var seen: Array[Node] = ship.flyer.get_children()
	var problem: String = ""
	if seen.size() != 1 or seen[0].name != &"Ship" or seen[0].scene_file_path != "":
		problem = "The new model stands there alone: %s" % [seen]
	else:
		for part: String in ship._parts:
			if not seen[0].is_ancestor_of(ship._parts[part]):
				problem = "%s is not the new model's." % part
	_cleanup()
	return problem


## Nothing of the old model is kept either: a ship in the air with no power, with its hat on,
## gets a model that lacks some parts and has others elsewhere. Its parts are posed from where
## they are on the new one, and only its own lamps are at hand.
func test_a_model_handed_over_leaves_nothing_of_the_old_one_behind() -> String:
	var was: String = GameSettings.path
	_reduced(true)  # a ship that does not change is posed once only: the new model must be, too
	var problems: Array[String] = []
	var ship: ShuttleModel = _real_ship()
	ship.suit(MoonLook.PHOBOS_PAD)
	ship.lit = false
	ship.hover(5.0)
	ship._process(0.05)
	var old_glows: Array[BaseMaterial3D] = []
	for glows: Array in ship._glows.values():
		old_glows.append_array(glows)
	if ship._hold.is_empty() or not ship._glows.has("emit_hat_phobos") or not ship._parts.has("bubble") or not is_equal_approx(ship._burn, 1.0):
		problems.append("Setup: the old ship has a hold, a hat with a lamp and a bubble, and is up.")
	var model: Node3D = _stand_in()
	for gone: String in ["bubble", "lid_b", "emit_cabin"]:
		model.get_node(gone).free()
	(model.get_node(^"legs") as Node3D).position = Vector3(0.0, 0.25, 0.5)
	ship.use_model(model)
	var parts: Array = ["door", "emit_flame_a", "emit_flame_b", "emit_thruster_a", "emit_thruster_b", "legs", "lid_a", "pod_a", "pod_b"]
	for kept: Dictionary in [ship._parts, ship._rest]:
		var names: Array = kept.keys()
		names.sort()
		if names != parts:
			problems.append("Only the new model's parts are at hand: %s" % [names])
	var lamps: Array = ship._glows.keys()
	lamps.sort()
	if lamps != ["emit_flame_a", "emit_flame_b", "emit_lamp_a", "emit_thruster_a", "emit_thruster_b"]:
		problems.append("Only the new model's lamps are at hand: %s" % [lamps])
	for glows: Array in ship._glows.values():
		if glows.is_empty() or glows.any(func(glow: BaseMaterial3D) -> bool: return old_glows.has(glow)):
			problems.append("A lamp of the old model is still at hand.")
	if not ship._hold.is_empty():
		problems.append("The old hold is still at hand.")
	# Nothing about the ship has changed, but the new model has yet to be put as the ship is.
	ship._process(0.05)
	if not _part(ship, "legs").position.is_equal_approx(Vector3(0.0, 0.8, 0.5)):
		problems.append("In the air the new legs are tucked up: %s" % _part(ship, "legs").position)
	if not is_equal_approx(_part(ship, "pod_a").quaternion.get_angle(), deg_to_rad(72.0)):
		problems.append("The new engines point down.")
	if not is_equal_approx(_energy(ship, "emit_lamp_a"), 0.18):
		problems.append("With no power the new lamps are dark: %.2f" % _energy(ship, "emit_lamp_a"))
	ship.hover(0.0)
	ship._process(0.05)
	if not _part(ship, "legs").position.is_equal_approx(Vector3(0.0, 0.25, 0.5)):
		problems.append("Down again, the new legs are where the new model has them: %s" % _part(ship, "legs").position)
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


func test_the_collision_stays_on_the_pad_while_the_ship_flies() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	var ship: ShuttleModel = _ship(Vector3(-14.0, 0.0, 1.0))
	ship.take_off()
	_run(ship, 0.6)
	if not ship.is_flying() or ship.flyer.position.y <= 1.0:
		problems.append("Half way through a take-off it is up: %s" % ship.flyer.position)
	if ship.find_children("*", "CollisionObject3D", true, false).size() != ShuttleModel.BOXES.size():
		problems.append("The hull has its %d boxes and no more." % ShuttleModel.BOXES.size())
	for part: String in ShuttleModel.BOXES:
		var body := ship.get_node(part) as StaticBody3D
		var box := (body.get_child(0) as CollisionShape3D).shape as BoxShape3D
		if body.global_position != ship.position + ShuttleModel.BOXES[part][0] or box.size != ShuttleModel.BOXES[part][1]:
			problems.append("%s moved with the ship." % part)
	if not _ship(Vector3.ZERO, false).find_children("*", "CollisionObject3D", true, false).is_empty():
		problems.append("A ship that is not solid has no collision.")
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


func test_every_flight_ends_at_rest_played_out_or_finished() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	var ship: ShuttleModel = _ship()
	var done: Array[int] = [0]
	ship.flight_done.connect(func() -> void: done[0] += 1)
	var legs_at: Vector3 = _part(ship, "legs").position
	for skipped: bool in [false, true]:
		done[0] = 0
		ship.take_off()
		if skipped:
			ship.finish()
		else:
			_run(ship, ShuttleModel.TAKE_OFF_S + 0.1)
		if ship.is_flying() or not ship.is_away() or ship.flyer.visible:
			problems.append("skipped %s: after a take-off it is gone." % skipped)
		ship.land()
		if not ship.flyer.visible or not is_equal_approx(ship.flyer.position.y, ShuttleModel.LAND_FROM_M):
			problems.append("skipped %s: a landing is seen, from its first frame, high up: %s" % [skipped, ship.flyer.position])
		if skipped:
			ship.finish()
		else:
			_run(ship, ShuttleModel.LAND_S + 0.1)
		_run(ship, 0.5)
		if ship.is_flying() or ship.is_away() or ship.flyer.position != Vector3.ZERO or _part(ship, "legs").position != legs_at:
			problems.append("skipped %s: after a landing it is parked on its legs." % skipped)
		ship.finish()
		if done[0] != 2:
			problems.append("skipped %s: two flights end twice, not %d times." % [skipped, done[0]])
	ship.hover(5.0)
	_run(ship, 1.0)
	if ship.is_flying() or ship.is_away() or not is_equal_approx(ship.flyer.position.y, 5.0):
		problems.append("It hovers where it was told to: %s" % ship.flyer.position)
	if not is_equal_approx(_part(ship, "legs").position.y, legs_at.y + ShuttleModel.LEG_TUCK_M):
		problems.append("Its legs are tucked up in the air.")
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


## Parked, the fans face out as modelled and there is no flame; in the air both blow down.
func test_the_engines_swivel_down_and_burn_only_in_flight() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	var ship: ShuttleModel = _ship()
	_run(ship, 0.2)
	for in_air: bool in [false, true, false]:
		if in_air:
			ship.hover(5.0)
			_run(ship, 1.0)
		elif ship.flyer.position.y > 0.0:
			ship.hover(0.0)
			_run(ship, 2.0)
		for side: String in ShuttleModel.PODS:
			var pod: MeshInstance3D = _part(ship, "pod" + side)
			var face: Vector3 = (pod.basis * (ShuttleModel.POD_FACE * Vector3(1.0, 1.0, ShuttleModel.PODS[side]))).normalized()
			if in_air and face.y > -0.8:
				problems.append("Pod %s blows down in the air: %s" % [side, face])
			if not in_air and not pod.transform.is_equal_approx(Transform3D.IDENTITY):
				problems.append("Pod %s is back as modelled on the ground." % side)
			if not _part(ship, "emit_thruster" + side).transform.is_equal_approx(pod.transform):
				problems.append("The fan %s turns with its pod." % side)
			if _part(ship, "emit_flame" + side).visible != in_air:
				problems.append("The flame %s shows only in the air (in the air: %s)." % [side, in_air])
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


func test_the_door_opens_onto_its_step_for_a_walker_and_shuts_behind_them() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	var ship: ShuttleModel = _ship(Vector3(-14.0, 0.0, 1.0))
	var shut: Transform3D = _part(ship, "door").transform
	var walker := _keep(Node3D.new()) as Node3D
	var foot: Vector3 = ship.position + Vector3(ShuttleModel.DOOR_HINGE.x, 0.0, ShuttleModel.DOOR_HINGE.z)
	walker.position = foot
	_run(ship, 1.0)
	if ship.is_door_open():
		problems.append("With nobody to follow the door stays shut.")
	ship.follow = walker
	_run(ship, 1.0)
	for rest_m: float in [ShuttleModel.DOOR_REST_HUB_M, ShuttleModel.DOOR_REST_FARM_M]:
		ship.door_rest_m = rest_m
		_run(ship, 0.1)
		var edge: Vector3 = _part(ship, "door").transform * shut.affine_inverse() * DOOR_EDGE
		if absf(edge.y - rest_m) > 0.01 or edge.z < DOOR_EDGE.z + 1.5:
			problems.append("The open door's edge rests %.2f up and outside: %s" % [rest_m, edge])
	walker.position = foot + Vector3(0.0, 0.0, (ShuttleModel.DOOR_OPEN_M + ShuttleModel.DOOR_CLOSE_M) / 2.0)
	_run(ship, 1.0)
	if not ship.is_door_open():
		problems.append("The door does not flap at the edge of its reach.")
	walker.position = foot + Vector3(0.0, 0.0, ShuttleModel.DOOR_CLOSE_M + 0.5)
	_run(ship, 1.0)
	if ship.is_door_open() or not _part(ship, "door").transform.is_equal_approx(shut):
		problems.append("The door shuts behind a walker who left.")
	walker.position = foot
	ship.lit = false
	_run(ship, 1.0)
	if ship.is_door_open() or _energy(ship, "emit_cabin") > ModelSlot.EMIT_ENERGY * 0.5:
		problems.append("With no power the door stays shut and the lamps are dark.")
	ship.lit = true
	_run(ship, 1.0)
	ship.take_off()
	_run(ship, 0.6)
	if ship.is_door_open():
		problems.append("The door shuts for a flight.")
	ship.land()
	ship.finish()
	walker.free()
	_run(ship, 0.5)
	if ship.is_door_open():
		problems.append("A walker who is gone opens nothing.")
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


## The real model has every part that the stand-in has, or that part would never move or light up.
func test_the_model_has_all_the_parts_that_move() -> String:
	var ship: Node3D = ShuttleModel.cute(ShuttleModel.CUTE_SHIP)
	if ship == null:
		return "There is no model."
	var missing: Array[String] = []
	var stand_in: Node3D = _stand_in()
	for part: Node in stand_in.get_children():
		if ship.find_child(part.name, true, false) == null:
			missing.append(String(part.name))
	stand_in.free()
	ship.free()
	return "" if missing.is_empty() else "The model lacks %s." % [missing]


## The two headlamps are its eyes: a blink now and then, wide open in the air, drooping on a pad
## with no power. Each lid turns in its own place.
func test_its_eyes_blink_and_droop_on_a_pad_with_no_power() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	var ship: ShuttleModel = _ship()
	var rested: int = 0
	var most: float = 0.0
	var steps: int = roundi(ShuttleModel.LID_EVERY_S / 0.02)
	for i: int in steps:
		ship._process(0.02)
		var turned: float = _part(ship, "lid_a").quaternion.get_angle()
		rested += int(turned < 0.001)
		most = maxf(most, turned)
	if rested < steps * 0.9 or most < deg_to_rad(ShuttleModel.LID_SHUT_DEG) * 0.9:
		problems.append("One short blink a turn, all the way shut: at rest %d of %d, %.2f rad." % [rested, steps, most])
	ship.hover(5.0)
	_run(ship, 1.0)
	var wide: float = _part(ship, "lid_a").quaternion.get_angle()
	if not is_equal_approx(wide, deg_to_rad(ShuttleModel.LID_WIDE_DEG)):
		problems.append("Eyes wide open in the air: %.2f rad." % wide)
	ship.hover(0.0)
	_run(ship, 2.0)
	ship.lit = false
	_run(ship, 0.1)
	for side: String in ShuttleModel.PODS:
		var lid: Transform3D = _part(ship, "lid" + side).transform
		var hinge: Vector3 = ShuttleModel.LID_AT[side]
		if not (lid * hinge).is_equal_approx(hinge) or not is_equal_approx(lid.basis.get_rotation_quaternion().get_angle(), deg_to_rad(ShuttleModel.LID_DROOP_DEG)):
			problems.append("With no power lid%s droops, turned in its place." % side)
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


## Every place the shuttle stands has a hat of its own in the file, and the ship wears that
## one only, lamp and all. It takes off with the ship. While the hats' file is missing
## it wears none, and nor do the boxes that stand in for a missing ship.
func test_it_wears_the_hat_of_the_place_and_takes_it_along() -> String:
	var problems: Array[String] = []
	var hats: Array[String] = []
	for look: Dictionary in [MoonLook.PHOBOS_PAD, MoonLook.DEIMOS_PAD, MoonLook.BELT_PAD, MoonLook.FROST_PAD, MoonLook.FARM_PAD]:
		for there: bool in [true, false]:
			var holder: Node3D = _keep(Node3D.new())
			var ship: ShuttleModel = ShuttleModel.add(holder, Vector3.ZERO, Color.WHITE, Color.GRAY)
			if there:
				ship.suit(look)
			else:
				_without_models(func() -> void: ship.suit(look))
			var hat: Node = ship.flyer.get_node_or_null(^"Hat")
			if not there:
				if hat != null or _seen_problem(ship, true) != "":
					problems.append("With no hats to wear the ship is as it was (%s)." % look["hat"])
				continue
			var worn: Array[String] = []
			if hat != null:
				for node: Node in hat.find_children("*", "MeshInstance3D", true, false):
					if not String(node.name).begins_with(ModelSlot.EMIT_PREFIX):
						worn.append(String(node.name))
					elif not String(node.name).ends_with("hat_" + String(look["hat"])):
						problems.append("At %s it wears the lamp %s." % [look["hat"], node.name])
				if look == MoonLook.PHOBOS_PAD and hat.find_child(ModelSlot.EMIT_PREFIX + "hat_phobos", true, false) == null:
					problems.append("The hard hat has lost its lamp.")
			if worn != ["hat_" + String(look["hat"])]:
				problems.append("At %s it wears %s." % [look["hat"], worn])
			hats.append_array(worn)
		var boxes: ShuttleModel = _without_models(func() -> ShuttleModel:
			var made: ShuttleModel = ShuttleModel.add(_keep(Node3D.new()) as Node3D, Vector3.ZERO, Color.WHITE, Color.GRAY)
			var before: Array[String] = _tree_lines(made)
			made.suit(look)
			if _tree_lines(made) != before:
				problems.append("The box ship is as it was before it was fitted out (%s)." % look["hat"])
			return made)
		if boxes.flyer.has_node(^"Hat") or _seen_problem(boxes, false) != "":
			problems.append("The box ship wears no hat (%s): %s" % [look["hat"], _seen_problem(boxes, false)])
	for hat: String in hats:
		if hats.count(hat) != 1:
			problems.append("%s is worn at two places." % hat)
	_cleanup()
	return "\n".join(problems)


func test_reduced_effects_leave_nothing_moving() -> String:
	var was: String = GameSettings.path
	_reduced(true)
	var problems: Array[String] = []
	var ship: ShuttleModel = _ship()
	ship.take_off()
	if ship.is_flying() or not ship.is_away() or ship.flyer.visible:
		problems.append("A take-off is over at once.")
	ship.land()
	if ship.is_flying() or ship.is_away() or ship.flyer.position != Vector3.ZERO or not ship.flyer.visible:
		problems.append("So is a landing.")
	var lamps: Dictionary = {}
	for i: int in 40:
		ship._process(0.1)
		lamps[_energy(ship, "emit_lamp_a")] = true
		if ship.flyer.transform != Transform3D.IDENTITY or _part(ship, "bubble").position != Vector3.ZERO or _part(ship, "lid_a").transform != Transform3D.IDENTITY:
			problems.append("It must not breathe, drift or blink.")
			break
	if lamps.size() != 1:
		problems.append("The lamps must not blink.")
	if ship.has_node("Dust"):
		problems.append("There must be no dust.")
	var walker := _keep(Node3D.new()) as Node3D
	ship.follow = walker
	ship._process(0.01)
	if not is_equal_approx(ship._door, 1.0):
		problems.append("The door snaps open.")
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


## A press ends the show and is used up by that; the rider is out of sight meanwhile.
func test_any_press_skips_a_take_off_and_a_second_ask_does_not_double_it() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	for press: InputEvent in [InputEventKey.new(), InputEventMouseButton.new(), InputEventJoypadButton.new()]:
		press.set(&"pressed", true)
		var ship: ShuttleModel = _ship()
		var rider := _keep(Node3D.new()) as Node3D
		var ended: Array = []
		var fly: Callable = func() -> void: ended.append(await SceneSwitcher.fly_out(ship, rider))
		fly.call()
		if not ended.is_empty() or not SceneSwitcher.swap_pending() or SceneSwitcher.is_busy():
			problems.append("A take-off holds its swap back, and nothing else.")
		if rider.visible or rider.can_process():
			problems.append("The rider is aboard: out of sight and still.")
		if await SceneSwitcher.fly_out(ship, rider):
			problems.append("A second ask during a take-off does not go on to swap.")
		var echo := InputEventKey.new()
		echo.pressed = true
		echo.echo = true
		SceneSwitcher._input(echo)
		SceneSwitcher._input(InputEventMouseMotion.new())
		if not ship.is_flying():
			problems.append("A held key or a mouse move skips nothing.")
		SceneSwitcher._input(press)
		await _tree().process_frame
		await _tree().process_frame
		if ended != [true] or ship.is_flying() or SceneSwitcher.swap_pending():
			problems.append("%s must skip to the swap: %s" % [press.get_class(), ended])
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


func test_a_take_off_is_capped_and_yields_to_another_swap_or_a_freed_scene() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	var ended: Array = []
	var fly: Callable = func(ship: ShuttleModel, rider: Node3D) -> void:
		ended.append(await SceneSwitcher.fly_out(ship, rider))
	# The stand-in ship never gets any time, so only the cap can end this one.
	var from_ms: int = Time.get_ticks_msec()
	await fly.call(_ship(), null)
	var took_s: float = (Time.get_ticks_msec() - from_ms) / 1000.0
	if ended != [true] or took_s > SceneSwitcher.TAKE_OFF_CAP_S + 1.0:
		problems.append("A take-off that never ends is cut off: %s after %.1f s" % [ended, took_s])
	ended.clear()
	var rider := _keep(Node3D.new()) as Node3D
	fly.call(_ship(), rider)
	SceneSwitcher._busy = true
	await _tree().process_frame
	await _tree().process_frame
	SceneSwitcher._busy = false
	if ended != [false] or not rider.visible or not rider.can_process():
		problems.append("Another swap wins, and the rider is let go: %s" % [ended])
	ended.clear()
	var ship: ShuttleModel = _ship()
	fly.call(ship, rider)
	rider.free()
	ship.free()
	await _tree().process_frame
	await _tree().process_frame
	if ended != [false] or SceneSwitcher.swap_pending():
		problems.append("A ship and rider freed with their scene end it: %s" % [ended])
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


func test_a_ship_already_gone_or_going_is_not_taken_off_again() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	var ship: ShuttleModel = _ship()
	ship.take_off()
	_run(ship, 0.5)
	var up_m: float = ship.flyer.position.y
	ship.take_off()
	_run(ship, 0.05)
	if up_m <= 0.0 or ship.flyer.position.y < up_m:
		problems.append("A second ask starts the climb over: %s, then %s" % [up_m, ship.flyer.position.y])
	ship.finish()
	var rider := _keep(Node3D.new()) as Node3D
	var ended: Array = []
	var fly: Callable = func() -> void: ended.append(await SceneSwitcher.fly_out(ship, rider))
	fly.call()
	if ended != [true] or not rider.visible or not rider.can_process() or ship.is_flying():
		problems.append("A ship away with someone else shows no take-off and keeps nobody: %s" % [ended])
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


func test_a_refused_swap_lets_the_rider_off() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	var scene: Node = _tree().current_scene
	var held: bool = FastTravel.pending
	var dome := Node3D.new()
	dome.scene_file_path = SceneSwitcher.DOME_SCENE
	_keep(dome)
	_tree().current_scene = dome
	FastTravel.pending = true  # the dome stays while a console trip waits on the host
	if not SceneSwitcher.swap_blocked(SceneSwitcher.FARM_SCENE, SceneSwitcher.DOME_SCENE):
		problems.append("The test needs a swap that is refused.")
	var ship: ShuttleModel = _ship()
	var rider := _keep(Node3D.new()) as Node3D
	var ended: Array = []
	var fly: Callable = func() -> void: ended.append(await SceneSwitcher.fly_out(ship, rider))
	fly.call()
	SceneSwitcher.swap_to(SceneSwitcher.FARM_SCENE)
	if rider.visible or not ship.is_away() or not ship.is_flying():
		problems.append("A refused swap in the middle of a take-off for another one lets nobody off in mid-air.")
	ship.finish()
	await _tree().process_frame
	await _tree().process_frame
	if ended != [true] or rider.visible:
		problems.append("The rider stays aboard for the swap: %s" % [ended])
	if problems.is_empty():
		SceneSwitcher._busy = true
		SceneSwitcher.swap_to(SceneSwitcher.FARM_SCENE)
		SceneSwitcher._busy = false
		if rider.visible or not ship.is_away():
			problems.append("A swap that only lost to one under way lets nobody off.")
		var told: Array[int] = [0]
		SceneSwitcher.go_to(SceneSwitcher.FARM_SCENE, func() -> void: told[0] += 1)
		if not rider.visible or not rider.can_process() or SceneSwitcher.is_busy():
			problems.append("A refused swap lets the rider off.")
		if ship.is_away() or told[0] != 1:
			problems.append("The ship comes back, and whoever asked is told once: %d" % told[0])
	FastTravel.pending = held
	_tree().current_scene = scene
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


func test_a_hub_whose_flight_home_came_to_nothing_can_send_it_again() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	var trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	GameState.shuttle_trips.clear()
	var hub: PhobosHub = _hub()
	hub._seen_trip = true  # the trip was seen, and has just ended
	var scene: Node = _tree().current_scene
	var held: bool = FastTravel.pending
	var dome := Node3D.new()
	dome.scene_file_path = SceneSwitcher.DOME_SCENE  # no hub refuses a swap; the dome does
	_keep(dome)
	_tree().current_scene = dome
	FastTravel.pending = true
	for time: int in 2:
		hub._go_home()
		if not hub.shuttle.is_away() or not hub._leaving or hub.walker.visible:
			problems.append("Take-off %d has the walker aboard." % (time + 1))
		hub.shuttle.finish()
		await _tree().process_frame
		await _tree().process_frame
		if hub.shuttle.is_away() or hub._leaving or not hub.walker.visible or not hub.walker.can_process():
			problems.append("After refusal %d the ship is back and the walker can ask again." % (time + 1))
		hub.shuttle.finish()
	# Nobody has to ask: with no trip left, the hub tries again by itself once the way is clear.
	var went: Array[String] = []
	hub.change_scene = func(path: String) -> void: went.append(path)
	hub._process(PhobosHub.GRACE_S * 2.0)
	if not went.is_empty():
		problems.append("The hub waits while another trip is still being asked for.")
	FastTravel.pending = false
	hub._process(PhobosHub.GRACE_S * 2.0)
	if went != [SceneSwitcher.FARM_SCENE]:
		problems.append("After a refusal the player still gets home, once: %s" % [went])
	FastTravel.pending = held
	GameState.shuttle_trips.assign(trips)
	_tree().current_scene = scene
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


func test_only_the_trips_between_home_and_a_hub_are_flights() -> String:
	for hub: String in SceneSwitcher.HUB_SCENES:
		for home: String in [SceneSwitcher.FARM_SCENE, SceneSwitcher.DOME_SCENE]:
			if not SceneSwitcher.is_flight(home, hub):
				return "%s to %s is a flight." % [home, hub]
		if not SceneSwitcher.is_flight(hub, SceneSwitcher.FARM_SCENE):
			return "%s to the farm is a flight." % hub
		for from: String in ["", SceneSwitcher.TITLE_SCENE, BeltClaim.SCENE_PATH, MoonCave.SCENE_PATH]:
			if SceneSwitcher.is_flight(from, hub):
				return "'%s' to %s is not a flight." % [from, hub]
		for to: String in [SceneSwitcher.TITLE_SCENE, BeltClaim.SCENE_PATH, MoonCave.SCENE_PATH]:
			if SceneSwitcher.is_flight(hub, to):
				return "%s to %s is not a flight." % [hub, to]
	if SceneSwitcher.is_flight(SceneSwitcher.FARM_SCENE, SceneSwitcher.DOME_SCENE) or SceneSwitcher.is_flight(SceneSwitcher.TITLE_SCENE, SceneSwitcher.FARM_SCENE):
		return "Walking home or loading a save is not a flight."
	return ""


## A farm screen with only its pad: a stand-in for the scene, so nothing is really swapped.
func _farm() -> PadShuttle:
	var farm := Node3D.new()
	farm.scene_file_path = SceneSwitcher.FARM_SCENE
	_keep(farm)
	var landing := LandingDressing.new()
	var none: Dictionary[Vector2i, int] = {}
	landing.build(none)
	farm.add_child(landing)
	var pad := PadShuttle.new()
	pad.landing = landing
	pad.set_process(false)
	farm.add_child(pad)
	return pad


func test_leaving_the_farm_waits_for_the_take_off_and_a_lost_trip_stays_home() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	var held: Dictionary = GameState.shuttle_trips.duplicate(true)
	var scene: Node = _tree().current_scene
	var me: String = GameState.local_player_id
	GameState.shuttle_trips.clear()
	var pad: PadShuttle = _farm()
	_tree().current_scene = pad.get_parent()
	var went: Array = []
	var ask: Callable = func(path: String) -> void: went.append(await SceneSwitcher._shuttle_away(path))
	ask.call(SceneSwitcher.DOME_SCENE)
	if went != [SceneSwitcher.DOME_SCENE] or pad.ship.is_away():
		problems.append("The dome is not a flight: %s" % [went])
	went.clear()
	# A guest's own go_to, before the host's word of the trip.
	ask.call(SceneSwitcher.PHOBOS_SCENE)
	ask.call(SceneSwitcher.PHOBOS_SCENE)
	if went != [""] or not pad.ship.is_away():
		problems.append("The first ask takes off and the second drops out: %s" % [went])
	pad.ship.finish()
	await _tree().process_frame
	await _tree().process_frame
	if went != ["", SceneSwitcher.PHOBOS_SCENE]:
		problems.append("Then it goes to the hub, once: %s" % [went])
	went.clear()
	pad.ship.land()
	pad.ship.finish()
	GameState.shuttle_trips[me] = { "moon": Shuttle.PHOBOS, "ends_at": 1.0e9 }
	ask.call(SceneSwitcher.PHOBOS_SCENE)
	GameState.shuttle_trips.erase(me)
	pad.ship.finish()
	await _tree().process_frame
	await _tree().process_frame
	if went != [""]:
		problems.append("A trip taken away during the take-off flies nobody: %s" % [went])
	pad._look(0.1)
	if pad.ship.is_away():
		problems.append("The shuttle comes back for them.")
	_tree().current_scene = scene
	GameState.shuttle_trips.assign(held)
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


## A Phobos hub on its own; the test moves its time.
func _hub() -> PhobosHub:
	var hub := _keep((load(SceneSwitcher.PHOBOS_SCENE) as PackedScene).instantiate()) as PhobosHub
	hub.set_process(false)
	return hub


## A real swap, from the hub's scene to the farm's, where the same ship is seen landing.
func test_the_hub_flies_home_once() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	var scene: Node = _tree().current_scene
	var hub: PhobosHub = _hub()
	_tree().current_scene = hub
	if hub.shuttle.follow != hub.walker or hub.shuttle.is_flying():
		problems.append("A hub opened without a flight has its shuttle parked, minding the walker.")
	var flights: Array[int] = [0]
	hub.shuttle.flight_done.connect(func() -> void: flights[0] += 1)
	var swaps: Array[String] = []
	var note: Callable = func(path: String) -> void: swaps.append(path)
	SceneSwitcher.scene_swapped.connect(note)
	hub._go_home()
	hub._go_home()
	if not hub.shuttle.is_away() or hub.walker.visible or not hub._leaving or SceneSwitcher.is_busy():
		problems.append("Going home takes off with the walker aboard, and the swap waits for it.")
	hub.shuttle.finish()
	hub._go_home()
	await _tree().process_frame
	await _tree().process_frame
	if flights[0] != 1 or not SceneSwitcher.is_busy():
		problems.append("One take-off, then the swap: %d" % flights[0])
	while SceneSwitcher.swap_pending():
		await _tree().process_frame
	await _tree().process_frame
	SceneSwitcher.scene_swapped.disconnect(note)
	var farm: Node = _tree().current_scene
	if swaps != [SceneSwitcher.FARM_SCENE] or farm == null or farm.scene_file_path != SceneSwitcher.FARM_SCENE or is_instance_valid(hub):
		problems.append("The farm is opened, once, in the hub's place: %s" % [swaps])
	else:
		var pad := farm.find_child("PadShuttle", true, false) as PadShuttle
		if pad == null or not pad.ship.is_flying() or pad.ship.is_away():
			problems.append("The ship is seen landing at home.")
		_nodes.append(farm)
	_tree().current_scene = scene
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


## A swap that starts during the take-off wins. If it then comes to nothing, the player is
## still at the hub with no trip: the hub must send them home, and not leave them there.
func test_a_way_home_overtaken_by_another_swap_is_flown_again() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	var held: Dictionary = GameState.shuttle_trips.duplicate(true)
	GameState.shuttle_trips.clear()
	for case: String in ["another swap", "another take-off", "a guest"]:
		var hub: PhobosHub = _hub()
		hub._seen_trip = true  # the trip was seen, and has just ended
		if case == "a guest":
			FarmCommands.guest = true
			FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant: return Shuttle.text("not_away_text")
		if case == "another take-off":
			SceneSwitcher._departing = _ship()
			hub._go_home()
			SceneSwitcher._departing = null
		else:
			hub._go_home()
			SceneSwitcher._busy = true
			await _tree().process_frame
			await _tree().process_frame
			SceneSwitcher._busy = false
			SceneSwitcher._let_off()  # as swap_to does when its scene does not open
		if hub._leaving or not hub.walker.visible or not hub.walker.can_process() or hub.shuttle.is_away():
			problems.append("After %s the ship is back and the walker is free." % case)
		var went: Array[String] = []
		hub.change_scene = func(path: String) -> void: went.append(path)
		hub._process(PhobosHub.GRACE_S * 0.5)
		if not went.is_empty():
			problems.append("After %s the hub waits a little first." % case)
		hub._process(PhobosHub.GRACE_S)
		hub._process(PhobosHub.GRACE_S * 2.0)
		if went != [SceneSwitcher.FARM_SCENE]:
			problems.append("After %s the player must still get home, once: %s" % [case, went])
		FarmCommands.guest = false
		FarmCommands.remote = Callable()
	# The other swap did open its scene, and this one has left the tree.
	var paths: Array[String] = []
	SceneSwitcher.swap_hook = func(path: String) -> void: paths.append(path)
	var gone: PhobosHub = _hub()
	gone._go_home()
	_tree().root.remove_child(gone)
	await _tree().process_frame
	await _tree().process_frame
	SceneSwitcher.swap_hook = Callable()
	if not paths.is_empty() or SceneSwitcher.swap_pending():
		problems.append("A hub that is gone sends nobody anywhere: %s" % [paths])
	_nodes.erase(gone)
	gone.free()
	GameState.shuttle_trips.assign(held)
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


func test_only_a_flight_is_shown_landing_and_only_once() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	SceneSwitcher._flight_inbound = true  # as a flight to a hub leaves it
	var flown_to: PhobosHub = _hub()
	var opened_later: PhobosHub = _hub()
	if not flown_to.shuttle.is_flying() or flown_to.shuttle.is_away():
		problems.append("The hub that was flown to shows the ship landing.")
	if not flown_to.walker.visible or not flown_to.walker.can_process():
		problems.append("The walker is out and free from the start of it.")
	if opened_later.shuttle.is_flying():
		problems.append("The next hub, with no flight, has its ship parked.")
	SceneSwitcher._flight_inbound = true  # as a flight home leaves it
	var home: PadShuttle = _farm()
	var home_later: PadShuttle = _farm()
	if not home.ship.is_flying() or home.ship.is_away():
		problems.append("The farm that was flown to shows the ship landing.")
	if home_later.ship.is_flying():
		problems.append("The next farm, with no flight, has its ship parked.")
	for path: String in [BeltClaim.SCENE_PATH, MoonCave.SCENE_PATH]:
		SceneSwitcher._flight_inbound = true
		_keep((load(path) as PackedScene).instantiate())
		if SceneSwitcher.take_flight_inbound():
			problems.append("%s has no pad, and must not leave the landing for the next hub." % path)
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


## A parked ship's parts are put in place once, not on every frame. A part moved by hand
## shows it: it stays where it was put until something about the ship changes.
func test_a_ship_with_nothing_to_show_is_left_alone() -> String:
	var was: String = GameSettings.path
	var problems: Array[String] = []
	for case: String in ["reduced effects", "out of sight"]:
		_reduced(case == "reduced effects")
		var ship: ShuttleModel = _ship()
		if case == "out of sight":
			ship.take_off()
			ship.finish()
			_run(ship, 1.0)
		ship._process(0.05)
		var door: MeshInstance3D = _part(ship, "door")
		var lamp := _part(ship, "emit_lamp_a").get_surface_override_material(0) as BaseMaterial3D
		var at: Transform3D = door.transform
		door.position.y += 5.0
		lamp.emission_energy_multiplier = 77.0
		_run(ship, 3.0)
		if is_equal_approx(door.position.y, at.origin.y) or lamp.emission_energy_multiplier != 77.0:
			problems.append("With %s, nothing changed and nothing is written." % case)
		ship.lit = false
		ship._process(0.05)
		if not door.transform.is_equal_approx(at) or lamp.emission_energy_multiplier > 1.0e1:
			problems.append("With %s, a change still puts every part right." % case)
	_reduced(false)
	var live: ShuttleModel = _ship()
	var seen: Dictionary = {}
	for i: int in 40:
		live._process(0.1)
		seen[live.flyer.scale.y] = true
	if seen.size() < 10:
		problems.append("In plain sight a parked ship goes on breathing.")
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


func test_the_farm_shuttle_makes_way_and_flies_the_others() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	var held: Dictionary = GameState.shuttle_trips.duplicate(true)
	var held_out: Dictionary = CoopWalkers.out.duplicate(true)
	GameState.shuttle_trips.clear()
	CoopWalkers.out.clear()
	var pad: PadShuttle = _farm()
	if pad.ship.dust_col != ShuttleModel.DUST_FARM:
		problems.append("The ship is fitted out for the farm.")
	var on_slab := Vector3(LandingDressing.SLAB_AT.x, pad.landing.slab_top_now(), LandingDressing.SLAB_AT.y)
	# The hubs' round pad lies on the slab, and the ship stands on that.
	on_slab.y += MoonLook.CUTE_PAD_TOP_M * (pad.landing.get_node(^"Deck") as Node3D).scale.y
	if not pad.position.is_equal_approx(on_slab) or not pad.visible or pad.ship.lit != pad.landing.is_lit():
		problems.append("It stands on the slab, lit when the slab is: %s" % pad.position)
	if not pad.find_children("*", "CollisionObject3D", true, false).is_empty():
		problems.append("Nothing on the farm can bump into it.")
	for at: Vector2 in [Shuttle.TERMINAL_AT, Shuttle.RETURN_AT]:
		if PadShuttle._is_near(Vector3(at.x, 0.0, at.y), PadShuttle.ROVER_NEAR_M):
			problems.append("The terminal and the way home (%s) are clear of it." % at)
	CoopWalkers.out["player_9"] = [on_slab.x + 2.0, on_slab.y, on_slab.z, 0.0]
	pad._look(0.1)
	_run(pad.ship, 1.0)
	if not is_equal_approx(pad.ship.flyer.position.y * PadShuttle.SCALE, PadShuttle.HOVER_M):
		problems.append("It hovers over somebody on the slab: %s" % pad.ship.flyer.position)
	CoopWalkers.out.clear()
	pad._look(0.1)
	if pad.ship.is_flying():
		problems.append("It waits for the slab to stay clear.")
	pad._look(PadShuttle.CLEAR_S)
	_run(pad.ship, 1.0)
	if pad.ship.flyer.position.y != 0.0:
		problems.append("Then it settles: %s" % pad.ship.flyer.position)
	GameState.shuttle_trips[GameState.local_player_id] = { "moon": Shuttle.PHOBOS, "ends_at": 1.0e9 }
	pad._on_trips_changed()
	if pad.ship.is_away():
		problems.append("This player's own take-off is the switcher's.")
	GameState.shuttle_trips["player_9"] = { "moon": Shuttle.PHOBOS, "ends_at": 1.0e9 }
	pad._on_trips_changed()
	pad._look(0.1)
	if not pad.ship.is_away():
		problems.append("It takes another player away.")
	pad.ship.finish()
	pad._on_trips_changed()
	pad._look(PadShuttle.AWAY_S)
	pad.ship.finish()
	if pad.ship.is_away() or not pad.ship.flyer.visible:
		problems.append("And it comes back while they are gone.")
	GameState.shuttle_trips.assign(held)
	CoopWalkers.out.assign(held_out)
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


## With no model files there is no round pad on the slab either: the box ship stands right on the
## slab's own top, in its middle.
func test_the_farm_shuttle_stands_on_the_bare_slab_without_its_model() -> String:
	var pad: PadShuttle = _without_models(_farm)
	var problems: Array[String] = []
	if pad.landing.has_node(^"Deck") or _seen_problem(pad.ship, false) != "":
		problems.append("Setup: a box ship and no round pad. %s" % _seen_problem(pad.ship, false))
	var slab := pad.landing.get_node(^"Slab") as MeshInstance3D
	var drawn: AABB = slab.global_transform * slab.get_aabb()
	var middle := Vector3(0.0, drawn.end.y, 106.0)
	if not pad.visible or not pad.global_position.is_equal_approx(middle) or not pad.ship.flyer.global_position.is_equal_approx(middle):
		problems.append("It stands on the slab at %s, not at %s." % [middle, pad.ship.flyer.global_position])
	# The hull's box, at the farm's 0.7 of its size: its middle 1.12 m up, its foot on the slab.
	var hull := pad.ship.flyer.get_node(^"ShuttleBody") as MeshInstance3D
	var body: AABB = hull.global_transform * hull.get_aabb()
	if not hull.global_position.is_equal_approx(middle + Vector3.UP * 1.12) or absf(body.position.y - drawn.end.y) > 0.001:
		problems.append("Its hull is drawn %.3f m over the slab." % (body.position.y - drawn.end.y))
	_cleanup()
	return "\n".join(problems)


# --- The real model: its shape, its hinges and its weight (slice 498) ---

const MOST_TRIANGLES: int = 60000
const MOST_SURFACES: int = 60
const MOST_BYTES: int = 2500000
## The clear middle of the way in, and how far in it must be clear: x, y (the door stands at +z).
const WAY_IN := Rect2(-0.4, 1.35, 2.0, 1.4)
const WAY_IN_TO_Z: float = 1.8
## The cells the ship is filled into to see what hangs together: parts nearer than this touch.
const CELL_M: float = 0.08
## How far past the ship's boxes a part may stand at a walker's height: a walker's own half
## width, and the belly's curve, which the boxes never quite covered.
const PAST_BOX_M: float = 0.55
const HEAD_M: float = 1.45
## How well the two ends of an eyelid match.
const MIRROR_M: float = 0.004


## The real ship, with the time in the test's hands.
func _real_ship() -> ShuttleModel:
	var holder: Node3D = _keep(Node3D.new())
	var ship: ShuttleModel = ShuttleModel.add(holder, Vector3.ZERO, Color.WHITE, Color.GRAY)
	ship.set_process(false)
	return ship


func _real_part(ship: ShuttleModel, part: String) -> MeshInstance3D:
	return ship.flyer.find_child(part, true, false) as MeshInstance3D


## Each corner of each triangle of `part` as it stands now, in the ship's frame.
func _corners(ship: ShuttleModel, part: String) -> PackedVector3Array:
	var node: MeshInstance3D = _real_part(ship, part)
	return (ship.flyer.global_transform.affine_inverse() * node.global_transform) * node.mesh.get_faces()


func _bounds(points: PackedVector3Array) -> AABB:
	var box := AABB(points[0], Vector3.ZERO)
	for point: Vector3 in points:
		box = box.expand(point)
	return box


func _names(ship: ShuttleModel) -> Array[String]:
	var names: Array[String] = []
	for node: Node in ship.flyer.find_children("*", "MeshInstance3D", true, false):
		if _real_part(ship, node.name) == node and not node.name.begins_with("@") and not node.name.begins_with("emit_flame"):
			names.append(String(node.name))
	return names


func _pose(ship: ShuttleModel, door: float, burn: float, height_m: float, clock_s: float = 0.0) -> void:
	ship._door = door
	ship._burn = burn
	ship._height_m = height_m
	ship._clock_s = clock_s
	ship._pose()


func test_the_model_is_light_enough_to_draw() -> String:
	var problems: Array[String] = []
	var model: Node3D = ShuttleModel.cute(ShuttleModel.CUTE_SHIP)
	var triangles: int = 0
	var surfaces: int = 0
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		triangles += mesh.get_faces().size() / 3
		surfaces += mesh.get_surface_count()
	model.free()
	if triangles > MOST_TRIANGLES or triangles < 1000:
		problems.append("%d triangles, at most %d." % [triangles, MOST_TRIANGLES])
	if surfaces > MOST_SURFACES:
		problems.append("%d surfaces to draw, at most %d." % [surfaces, MOST_SURFACES])
	var bytes: int = FileAccess.get_file_as_bytes(ShuttleModel.CUTE_SHIP).size()
	if bytes > MOST_BYTES:
		problems.append("The file is %d bytes, at most %d." % [bytes, MOST_BYTES])
	return "\n".join(problems)


## Whether `points` are the same on both sides of the plane through `at` across `axis`: a lid is
## half a shell, so only about its own hinge line does each end match the other.
func _is_mirrored(points: PackedVector3Array, at: Vector3, axis: Vector3) -> bool:
	var corners: Dictionary[Vector3, bool] = {}
	for point: Vector3 in points:
		corners[point.snapped(Vector3.ONE * 0.0001)] = true
	for corner: Vector3 in corners:
		var twin: Vector3 = corner - 2.0 * (corner - at).dot(axis) * axis
		if not corners.keys().any(func(other: Vector3) -> bool: return other.distance_to(twin) < MIRROR_M):
			return false
	return not corners.is_empty()


## A part turned about a point that is not its own hinge swings away from where it is held.
func test_each_part_of_the_model_moves_about_its_own_hinge() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	var ship: ShuttleModel = _real_ship()
	_pose(ship, 0.0, 0.0, 0.0)
	var parked: Dictionary[String, AABB] = {}
	for part: String in ["door", "legs", "bubble", "pod_a", "pod_b", "emit_thruster_a", "emit_thruster_b", "lid_a", "lid_b", "emit_vial"]:
		parked[part] = _bounds(_corners(ship, part))
	var door: AABB = parked["door"]
	if absf(door.position.y - ShuttleModel.DOOR_HINGE.y) > 0.15 or absf(door.end.y - ShuttleModel.DOOR_HINGE.y - ShuttleModel.DOOR_LENGTH_M) > 0.2:
		problems.append("The shut door does not stand on its hinge: %s" % door)
	if absf(parked["legs"].position.y) > 0.03:
		problems.append("The parked feet are %.2f m off the pad." % parked["legs"].position.y)
	for side: String in ShuttleModel.PODS:
		if not _is_mirrored(_corners(ship, "lid" + side), ShuttleModel.LID_AT[side], ShuttleModel.LID_AXIS[side].normalized()):
			problems.append("lid%s is not modelled about LID_AXIS." % side)
	_pose(ship, 0.0, 0.0, 0.0, ShuttleModel.LID_EVERY_S - ShuttleModel.LID_BLINK_S / 2.0)
	for side: String in ShuttleModel.PODS:
		var down: Vector3 = _bounds(_corners(ship, "lid" + side)).get_center() - parked["lid" + side].get_center()
		if down.x + down.z < 0.05:  # both lamps look between the nose and the door side
			problems.append("lid%s does not come down over the front of its lamp." % side)
	for rest_m: float in [ShuttleModel.DOOR_REST_HUB_M, ShuttleModel.DOOR_REST_FARM_M]:
		ship.door_rest_m = rest_m
		_pose(ship, 1.0, 0.0, 0.0)
		var open: AABB = _bounds(_corners(ship, "door"))
		if open.position.y < -0.03 or open.position.y > rest_m + 0.05 or open.end.z < ShuttleModel.DOOR_HINGE.z + 1.7:
			problems.append("The open door lies from %.2f up, out to %.2f." % [open.position.y, open.end.z])
		if open.position.z > ShuttleModel.DOOR_HINGE.z + 0.2:
			problems.append("The open door has come off its hinge.")
	_pose(ship, 0.0, 1.0, ShuttleModel.LEG_TUCK_BY_M, 0.2)
	for side: String in ShuttleModel.PODS:
		var pod: AABB = _bounds(_corners(ship, "pod" + side))
		if pod.get_center().distance_to(parked["pod" + side].get_center()) > 0.3:
			problems.append("pod%s swings away from where it is held." % side)
		var fan: AABB = _bounds(_corners(ship, "emit_thruster" + side))
		if fan.get_center().y > pod.get_center().y - 0.3 or not pod.grow(0.1).encloses(fan):
			problems.append("The fan of pod%s is not in its foot in flight." % side)
		var lamp: Vector3 = ShuttleModel.LID_AT[side]
		var reach: Array[float] = []
		for lid: Vector3 in _corners(ship, "lid" + side):
			reach.append(lid.distance_to(lamp))
		if reach.min() < 0.2 or reach.max() > 0.5:
			problems.append("lid%s does not turn about its lamp: %.2f to %.2f m from it." % [side, reach.min(), reach.max()])
		if _bounds(_corners(ship, "lid" + side)).is_equal_approx(parked["lid" + side]):
			problems.append("lid%s does not move." % side)
	if not is_equal_approx(_bounds(_corners(ship, "legs")).position.y, parked["legs"].position.y + ShuttleModel.LEG_TUCK_M):
		problems.append("The legs do not tuck.")
	for clock_s: float in [PI / 14.0, 3.0 * PI / 14.0]:
		_pose(ship, 0.0, 1.0, 5.0, clock_s)
		var bubble: AABB = _bounds(_corners(ship, "bubble"))
		if bubble.position.x < parked["emit_vial"].position.x or bubble.end.x > parked["emit_vial"].end.x:
			problems.append("The bubble leaves its vial.")
		if bubble.is_equal_approx(parked["bubble"]):
			problems.append("The bubble does not slide.")
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


## The hold's lamplight is painted on, so its paint is shown as it is, and goes dark with the
## ship's own lamps and no other ship's.
func test_the_hold_goes_dark_with_its_own_ship() -> String:
	var problems: Array[String] = []
	var ship: ShuttleModel = _real_ship()
	var dark: ShuttleModel = _real_ship()
	for relit: bool in [false, true]:
		dark.lit = relit  # dark before it is first posed
		for each: ShuttleModel in [ship, dark]:
			_pose(each, 0.0, 0.0, 0.0)
		for each: ShuttleModel in [ship, dark]:
			var want: Color = Color.WHITE if each.lit else ShuttleModel.HOLD_DARK
			var cabin: MeshInstance3D = _real_part(each, "cabin")
			for i: int in cabin.mesh.get_surface_count():
				var paint := cabin.get_surface_override_material(i) as BaseMaterial3D
				if paint == null or paint.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
					problems.append("The hold's paint %d is not shown as it is." % i)
				elif not paint.albedo_color.is_equal_approx(want):
					problems.append("Lit %s: the hold's paint %d is %s, not %s." % [each.lit, i, paint.albedo_color, want])
	var painted: int = 0
	for part: String in _names(ship):
		var node: MeshInstance3D = _real_part(ship, part)
		var mesh := node.mesh as ArrayMesh
		for i: int in mesh.get_surface_count():
			if mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR:
				painted += 1
				var paint := node.get_active_material(i) as BaseMaterial3D
				if paint == null or not paint.vertex_color_use_as_albedo or not paint.vertex_color_is_srgb:
					problems.append("%s does not show the colours at its corners." % part)
	if painted == 0:
		problems.append("Nothing on the ship is painted.")
	_cleanup()
	return "\n".join(problems)


## Whether a straight line from outside, at `at` on the door side, comes in as far as `to_z`.
func _is_clear(faces: PackedVector3Array, at: Vector2, to_z: float) -> bool:
	var from := Vector3(at.x, at.y, 6.0)
	var to := Vector3(at.x, at.y, to_z)
	for i: int in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(from, to, faces[i], faces[i + 1], faces[i + 2]) != null:
			return false
	return true


func test_the_door_shuts_the_way_in_and_leaves_it_clear() -> String:
	var problems: Array[String] = []
	var ship: ShuttleModel = _real_ship()
	for door: float in [0.0, 1.0]:
		_pose(ship, door, 0.0, 0.0)
		var faces := PackedVector3Array()
		for part: String in _names(ship):
			faces.append_array(_corners(ship, part))
		for x: int in 5:
			for y: int in 4:
				var at: Vector2 = WAY_IN.position + WAY_IN.size * Vector2(x / 4.0, y / 3.0)
				if _is_clear(faces, at, WAY_IN_TO_Z) != (door == 1.0):
					problems.append("Door %d: the way in is %s at %s." % [door, "stopped" if door == 1.0 else "open", at])
	_cleanup()
	return "\n".join(problems)


## The cells of CELL_M that the triangles pass through.
func _fill(cells: Dictionary[Vector3i, String], faces: PackedVector3Array, part: String) -> void:
	for i: int in range(0, faces.size(), 3):
		var a: Vector3 = faces[i]
		var ab: Vector3 = faces[i + 1] - a
		var ac: Vector3 = faces[i + 2] - a
		var steps: int = maxi(1, ceili(maxf(ab.length(), maxf(ac.length(), (ab - ac).length())) / CELL_M))
		for u: int in steps + 1:
			for v: int in steps + 1 - u:
				var at: Vector3 = (a + ab * u / steps + ac * v / steps) / CELL_M
				var cell := Vector3i(at.floor())
				if not cells.has(cell):
					cells[cell] = part


## Parked, the whole ship hangs together in one piece, and its hat sits on it. Without the
## hat first: that touches so much that it would hold up a loose part.
func test_no_part_of_the_model_floats_free() -> String:
	var problems: Array[String] = []
	var ship: ShuttleModel = _real_ship()
	for state: String in ["shut", "open", "with its hat"]:
		if state == "with its hat":
			ship.suit(MoonLook.PHOBOS_PAD)
			if not _names(ship).has("hat_phobos"):
				problems.append("The ship put on no hat.")
		_pose(ship, float(state == "open"), 0.0, 0.0)
		var cells: Dictionary[Vector3i, String] = {}
		for part: String in _names(ship):
			_fill(cells, _corners(ship, part), part)
		var pieces: Array[String] = []
		while not cells.is_empty():
			var first: Vector3i = cells.keys()[0]
			var size: int = 0
			var part: String = cells[first]
			var next: Array[Vector3i] = [first]
			cells.erase(first)
			while not next.is_empty():
				var cell: Vector3i = next.pop_back()
				size += 1
				for n: int in 27:
					var near: Vector3i = cell + Vector3i(n % 3 - 1, n / 3 % 3 - 1, n / 9 - 1)
					if cells.erase(near):
						next.append(near)
			pieces.append("%s near %s (%d cells)" % [part, Vector3(first) * CELL_M, size])
		if pieces.size() != 1:
			problems.append("The ship %s: %d pieces: %s" % [state, pieces.size(), pieces])
	_cleanup()
	return "\n".join(problems)


## What stands at a walker's height is inside the ship's boxes, or as good as.
func test_nobody_walks_into_the_parked_ship() -> String:
	var problems: Array[String] = []
	var ship: ShuttleModel = _real_ship()
	_pose(ship, 0.0, 0.0, 0.0)
	var boxes: Array[AABB] = []
	for body: Node in ship.find_children("*", "StaticBody3D", true, false):
		var shape: CollisionShape3D = body.get_child(0) as CollisionShape3D
		var size: Vector3 = (shape.shape as BoxShape3D).size
		boxes.append(AABB((body as Node3D).position - size / 2.0, size).grow(PAST_BOX_M))
	for part: String in _names(ship):
		for at: Vector3 in _corners(ship, part):
			if at.y < HEAD_M and not boxes.any(func(box: AABB) -> bool: return box.has_point(at)):
				problems.append("%s sticks out at %s." % [part, at])
				break
	_cleanup()
	return "\n".join(problems)
