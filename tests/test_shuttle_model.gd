extends RefCounted
## The shuttle at the hubs and on the farm's pad (slice 413): built the same every time and
## parked shut, collision that stays put while the ship flies, a door that opens for the
## walker, flights that can be cut short, and swaps that wait for a take-off without ever
## losing the player. The ship itself is mostly a stand-in with the same part names.

const Look: GDScript = preload("res://tests/helpers/look.gd")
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


## A parked shuttle showing the stand-in model, at `at`.
func _ship(at: Vector3 = Vector3.ZERO, solid: bool = true) -> ShuttleModel:
	var holder: Node3D = _keep(Node3D.new())
	var ship: ShuttleModel = Look.with_look(false, func() -> ShuttleModel:
		return ShuttleModel.add(holder, at, Color.WHITE, Color.GRAY, solid))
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


func test_it_is_built_parked_and_the_same_every_time_in_both_looks() -> String:
	var problems: Array[String] = []
	for cute: bool in [true, false]:
		var lines: Array = []
		for i: int in 2:
			var holder: Node3D = _keep(Node3D.new())
			var ship: ShuttleModel = Look.with_look(cute, func() -> ShuttleModel:
				return ShuttleModel.add(holder, Vector3(3.0, 0.0, 2.0), Color.WHITE, Color.GRAY))
			lines.append(_tree_lines(ship))
			if ship.is_flying() or ship.is_away() or ship.is_door_open() or ship.flyer.transform != Transform3D.IDENTITY:
				problems.append("cute %s: it must be built parked with its door shut." % cute)
			if ship.flyer.get_child_count() == 0:
				problems.append("cute %s: there is no ship to see." % cute)
		if lines[0] != lines[1]:
			problems.append("cute %s: two builds differ." % cute)
	_cleanup()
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
	var ship: Node3D = Look.with_look(true, func() -> Node3D: return ShuttleModel.cute(ShuttleModel.CUTE_SHIP))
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
## one only, lamp and all. It takes off with the ship. None in the classic look.
func test_it_wears_the_hat_of_the_place_and_takes_it_along() -> String:
	var problems: Array[String] = []
	var hats: Array[String] = []
	for look: Dictionary in [MoonLook.PHOBOS_PAD, MoonLook.DEIMOS_PAD, MoonLook.BELT_PAD, MoonLook.FROST_PAD, MoonLook.FARM_PAD]:
		for cute: bool in [true, false]:
			var holder: Node3D = _keep(Node3D.new())
			var ship: ShuttleModel = Look.with_look(cute, func() -> ShuttleModel:
				var made: ShuttleModel = ShuttleModel.add(holder, Vector3.ZERO, Color.WHITE, Color.GRAY)
				made.suit(look)
				return made)
			var hat: Node = ship.flyer.get_node_or_null(^"Hat")
			if not cute:
				if hat != null:
					problems.append("No hat in the classic look (%s)." % look["hat"])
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
	var hub := _keep((load(SceneSwitcher.PHOBOS_SCENE) as PackedScene).instantiate()) as PhobosHub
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
	FastTravel.pending = held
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


## The first silk export's rocket comes down on the slab the shuttle is parked on.
func test_the_shuttle_is_gone_while_the_export_rocket_is_on_its_slab() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	var held_out: Dictionary = CoopWalkers.out.duplicate(true)
	CoopWalkers.out.clear()
	var pad: PadShuttle = _farm()
	var launch := ExportLaunch.new()
	pad.launch = launch
	pad._look(0.1)
	if pad.ship.is_away():
		problems.append("With no launch on it stays parked.")
	launch._t = 0.0
	pad._look(0.1)
	if not pad.ship.is_away() or pad.ship.is_flying() or pad.ship.flyer.visible:
		problems.append("It should be out of the rocket's way at once.")
	pad._look(PadShuttle.AWAY_S)
	if not pad.ship.is_away():
		problems.append("It should stay away for the whole launch.")
	launch._t = -1.0
	pad._look(0.1)
	pad.ship.finish()
	if pad.ship.is_away() or not pad.ship.flyer.visible:
		problems.append("It should land again once the launch is over.")
	launch.free()
	CoopWalkers.out.assign(held_out)
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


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


func test_the_hub_flies_home_once() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	var hub := _keep((load(SceneSwitcher.PHOBOS_SCENE) as PackedScene).instantiate()) as PhobosHub
	var ended: Array[int] = [0]
	hub.shuttle.flight_done.connect(func() -> void: ended[0] += 1)
	if hub.shuttle.follow != hub.walker or hub.shuttle.is_flying():
		problems.append("A hub opened without a flight has its shuttle parked, minding the walker.")
	# The swap itself is held off by a scene that is already the farm.
	var scene: Node = _tree().current_scene
	var farm := _keep(Node.new())
	farm.scene_file_path = SceneSwitcher.FARM_SCENE
	_tree().current_scene = farm
	hub._go_home()
	hub._go_home()
	if not hub.shuttle.is_away() or hub.walker.visible or not hub._leaving:
		problems.append("Going home takes off with the walker aboard.")
	hub.shuttle.finish()
	hub._go_home()
	await _tree().process_frame
	await _tree().process_frame
	if ended[0] != 1 or SceneSwitcher.swap_pending() or hub.shuttle.is_flying():
		problems.append("It flies once: %d" % ended[0])
	_tree().current_scene = scene
	_cleanup()
	_settings_back(was)
	return "\n".join(problems)


func test_only_a_flight_is_shown_landing_and_only_once() -> String:
	var was: String = GameSettings.path
	_reduced(false)
	var problems: Array[String] = []
	SceneSwitcher._flight_inbound = true
	var hubs: Array[bool] = []
	for i: int in 2:
		var hub := _keep((load(SceneSwitcher.PHOBOS_SCENE) as PackedScene).instantiate()) as PhobosHub
		hubs.append(hub.shuttle.is_flying())
		if not hub.walker.visible or not hub.walker.can_process():
			problems.append("The walker is out and free from the start.")
	if hubs != [true, false]:
		problems.append("The first hub after a flight shows the landing: %s" % [hubs])
	SceneSwitcher._flight_inbound = true
	if not _farm().ship.is_flying() or _farm().ship.is_flying():
		problems.append("And so does the farm's pad, once.")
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
	# In the cute look the hubs' round pad lies on the slab, and the ship stands on that.
	var deck := pad.landing.get_node(^"Deck") as Node3D
	on_slab.y += MoonLook.CUTE_PAD_TOP_M * deck.scale.y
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
