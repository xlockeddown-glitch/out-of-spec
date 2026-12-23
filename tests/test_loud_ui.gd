extends RefCounted
## The walking billboard, floor marks and Claim Duel in the town and on small screens.

const Duel := preload("res://tests/test_loud_case.gd")
const Town := preload("res://tests/test_hullabaloo_town.gd")
const People := preload("res://tests/test_hullabaloo_people.gd")


func _clearance(hub: HullabalooHub, stage: String) -> String:
	# A conservative box around the frame, feet and horn, in the billboard's
	# own axes. Check the actual town collisions as well as the unblocked places.
	var space := hub.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	query.shape = box
	query.collision_mask = 1
	var scale := BigLoud.height_m(stage) / LoudCase.num("tall_m")
	var half := Vector2(2.04, 0.85) * scale
	box.size = Vector3(half.x * 2 + 2, BigLoud.height_m(stage), half.y * 2 + 2)
	var places: Array[Vector3] = []
	var radii: Array[float] = []
	for key: String in hub._spots():
		if key not in ["BigLoud", "LoudNear", "LoudFar"]:
			places.append(hub._spots()[key])
			radii.append(0.65 if key in ["Bunting", "Fizz", "Otto"] else 0.0)
	for spot: Vector2 in HullabalooHub.PLACES.values():
		places.append(HullabalooTown.spot(spot))
		radii.append(0.0)
	for x: int in range(9, 25):
		places.append(HullabalooTown.spot(Vector2(x, 0)))
		radii.append(1.2)
	# Flags hang along chords, closer to the middle than either lamp.
	var last := Vector2.INF
	for angle: float in HullabalooTown.LAMPS:
		var lamp := Vector2.from_angle(deg_to_rad(angle)) * HullabalooTown.LAMP_M
		places.append(HullabalooTown.spot(lamp))
		radii.append(0.25)
		if last.is_finite():
			for j: int in 9:
				places.append(HullabalooTown.spot(last.lerp(lamp, (j + 0.5) / 9.0)))
				radii.append(0.22)
		last = lamp
	var billboard := hub.big_loud
	var steps := 1 if LoudCase.standing(stage) else 360
	for frame: int in steps:
		var seconds := LoudCase.num("parade_seconds") * frame / steps
		billboard.pose(stage, seconds)
		var r := billboard.position.length()
		if r < HullabalooTown.ROAD_M.x or r > HullabalooTown.ROAD_M.y:
			return "The parade left the road."
		var middle := billboard.global_transform.translated_local(Vector3(0, 0, 0.15 * scale))
		query.transform = middle.translated(Vector3.UP * (box.size.y * 0.5 + 0.1))
		var hit := space.intersect_shape(query, 1)
		if not hit.is_empty():
			return "%s at %s is too close to %s." % [stage, seconds, hit[0].collider.global_position]
		var local := middle.affine_inverse()
		for i: int in places.size():
			var p := local * places[i]
			var distance := (Vector2(p.x, p.z).abs() - half).max(Vector2.ZERO).length() - radii[i]
			if distance < 1.0:
				return "%s at %s is only %s from %s." % [stage, seconds, distance, places[i]]
	return ""


func test_whole_parade_stand_marks_and_walkers() -> String:
	return await People.new()._unmet(func(hub: HullabalooHub) -> String:
		var town := Town.new()
		var cells := await town._walkable(hub)
		if not hub.is_inside_tree():
			return "Left town."
		var model := hub.big_loud
		if model._legs.size() != 6 or not model.find_children("*", "PhysicsBody3D", true, false).is_empty():
			return "Six feet, none able to push a walker."
		var fallen: Array[String] = []
		model.panel_fell.connect(func(panel: String) -> void: fallen.append(panel))
		for stage: String in LoudCase.STAGES:
			if stage in ["", "lent", "shrunk"]:
				var why := _clearance(hub, stage)
				if why != "":
					return why
			model.pose(stage, 0.0)
			if stage == "lent":
				# The camera looks up the town, so the Gantry in its middle hides whatever is straight behind it.
				for spot: Vector2 in [BigLoud.spot_at(BigLoud.STAND_DEG), BigLoud.near_mark(), BigLoud.far_mark()]:
					if spot.y > -1.0 and absf(spot.x) < 3.5:
						return "The Gantry hides %s." % spot
				var lip := model.transform * (Vector3.BACK * BigLoud.FACE_M)
				# Measure along the road plane from the horn, not the stand's center.
				for key: String in ["LoudNear", "LoudFar"]:
					var distance := LoudCase.num("claim_m" if key == "LoudNear" else "crowd_m")
					if not is_equal_approx(lip.distance_to(hub._spots()[key]), distance):
						return "The floor mark is at the wrong distance."
					if not cells.keys().any(func(cell: Vector2) -> bool: return HullabalooTown.spot(cell).distance_to(hub._spots()[key]) < BigLoud.MARK_M):
						return "No route from the pad to %s." % key
		if fallen != LoudCase.PANEL_STAGES:
			return "Each correct answer should release one panel: %s." % [fallen]
		for level: int in [ComicLook.Level.OFF, ComicLook.Level.LIGHT, ComicLook.Level.FULL]:
			GameSettings.set_comic_look(level)
			for words: Label3D in model.find_children("*", "Label3D", true, false):
				if words.material_overlay != null or words.is_in_group(ComicLook.OUTLINED):
					return "Ink on a reading or sign."
		GameSettings.set_reduced_effects(true)
		model.pose("", 0.1)
		if not model._face.position.is_zero_approx():
			return "A reduced parade must glide."
		hub.walker.global_position = model.global_position
		model.pose("", 0.1)
		for leg: Node3D in model._legs:
			if leg.global_position.y < Walker.TALL_M:
				return "Lift the feet over a walker."
		return "")


func test_otto_lends_and_the_town_opens_the_duel() -> String:
	return await People.new()._unmet(func(hub: HullabalooHub) -> String:
		var tree := hub.get_tree()
		Duel.offer(GameState)
		# Otto has been met, so no card of hers waits in front of the billboard's.
		GameSettings.mark_slam_card_seen(GameState.local_player_id, Hullabaloo.OTTO)
		hub.walker.global_position = hub._spots()["Otto"]
		hub.person_clicks[Hullabaloo.OTTO].clicked.emit()
		await People.new()._frames(3)
		if not hub.is_inside_tree():
			return "Left town."
		var talk := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
		if talk == null:
			return "Otto's talk did not open."
		People.new()._press_conv_first(talk)
		talk.free()
		await People.new()._frames(2)
		if GameState.loud_stage != "lent":
			return "Otto did not lend the meter."
		hub.big_loud.refresh()
		hub.walker.global_position = hub._spots()["LoudNear"]
		hub._process(0.0)
		if not GameSettings.seen_slam_cards(GameState.local_player_id).has(BigLoud.CARD_ID):
			return "The walking billboard needs a first meeting."
		hub.slam_card._dismiss()
		hub._hailed_people.clear()
		hub._process(0.0)
		if hub.slam_card.visible or not hub.slam_card._waiting.is_empty():
			return "The billboard introduces itself once, not on every visit."
		hub.loud_clicks["LoudNear"].activate()
		var screen := tree.get_first_node_in_group(DuelUI.GROUP) as DuelUI
		if screen == null:
			return "The near mark did not open the duel."
		var ok := screen.spot == DuelUI.NEAR_MARK and QuestsUI.other_panel_open(tree)
		screen.free()
		return "" if ok and not QuestsUI.other_panel_open(tree) else "The duel must hold the screen until closed.")


func _press(screen: DuelUI, pad: bool, key: Key, button: JoyButton) -> void:
	var event: InputEvent
	if pad:
		var joy := InputEventJoypadButton.new()
		joy.button_index = button
		joy.pressed = true
		event = joy
	else:
		var stroke := InputEventKey.new()
		stroke.keycode = key
		stroke.pressed = true
		event = stroke
	screen.get_viewport().push_input(event)


func _enter(screen: DuelUI, pad: bool) -> void:
	_press(screen, pad, KEY_ENTER, JOY_BUTTON_A)


func _give(screen: DuelUI, pad: bool, typed: String, turns: Array) -> void:
	if pad:
		for i: int in turns.size():
			if i > 0:
				_press(screen, true, KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT)
			for j: int in absi(turns[i]):
				_press(screen, true, KEY_UP, JOY_BUTTON_DPAD_UP if turns[i] > 0 else JOY_BUTTON_DPAD_DOWN)
	else:
		for ch: String in typed:
			_press(screen, false, ch.unicode_at(0) as Key, JOY_BUTTON_A)
	_enter(screen, pad)


func _check(screen: DuelUI, pad: bool) -> String:
	var people := People.new()
	var who := GameState.local_player_id
	for stage: String in ["lent", "checked", "measured", "powered", "verdict", "shrunk"]:
		if GameState.loud_stage != stage or screen._shown != stage:
			return "Expected %s, got %s: %s" % [stage, screen._shown, screen._message.text]
		if stage in ["lent", "checked"]:
			_enter(screen, pad)
		await people._frames(3)
		if not screen.is_inside_tree():
			return "Lost the duel."
		var issue := people._cut(screen, screen._panel, screen._side, screen._stops, stage)
		if issue != "":
			return issue
		match stage:
			"lent":
				if screen._reading(stage) != "96.0":
					return "Use the calibrator."
				_give(screen, pad, "-2.0", [1, 0, 0, 2, 0])
			"checked":
				# The way a real walk is told: each step reports where the walker is.
				var mark := HullabalooTown.spot(BigLoud.near_mark())
				CoopWalkers.moon_moved(Shuttle.HULLABALOO, mark, 0.0, 0.0)
				if CoopWalkers.on_moon.get(who, {}).get("pose", [])[0] != mark.x:
					return "The walk to the mark was not heard."
				_give(screen, pad, "100", [0, 1, 0, 0, 0])
			"measured":
				_enter(screen, pad)
				if screen._message.text.is_empty():
					return "A wrong pick needs a hint."
				for i: int in 3:
					_press(screen, pad, KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT)
				_enter(screen, pad)
				if screen._wheels != null:
					return "Walk to the crowd first."
				screen.spot = DuelUI.FAR_MARK
				screen._refresh()
			"powered":
				Duel.stand(GameState, who, false)
				var words := people._conv_text(screen)
				if words.contains("83.9") or not words.contains("12") or not words.contains("6"):
					return "Show the doublings and hide the reading."
				_give(screen, pad, "81.9", [0, 0, -2, 1, -1])
			"verdict":
				if screen._reading(stage) != "83.9" or not people._conv_text(screen).contains("agrees"):
					return "Reveal the corrected agreement."
				_enter(screen, pad)
			"shrunk":
				if not people._conv_text(screen).contains("FAIRLY LOUD"):
					return "Where is the new sign?"
	return ""


func test_keyboard_and_pad_fit_every_text_size() -> String:
	for scale: float in GameSettings.TEXT_SIZES:
		for pad: bool in [false, true]:
			var people := People.new()
			var why := await people._kept(func() -> String:
				Duel.offer(GameState)
				if GameState.loud_lend(GameState.local_player_id) != "":
					return "No loan."
				var viewport := people._small_screen(scale)
				var screen := DuelUI.new()
				screen.spot = DuelUI.NEAR_MARK
				viewport.add_child(screen)
				var saved := CoopWalkers.on_moon.duplicate(true)
				var result: Variant = await _check(screen, pad)
				CoopWalkers.on_moon = saved
				if is_instance_valid(screen) and screen.is_inside_tree():
					screen.free()
				viewport.free()
				return result if result is String else "Duel stopped.")
			if why != "":
				return "Scale %s, pad %s: %s" % [scale, pad, why]
	return ""


signal host_reply(result: Dictionary)


func test_mouse_turns_and_a_late_reply_moves_on_in_either_order() -> String:
	var people := People.new()
	return await people._kept(func() -> String:
		Duel.offer(GameState)
		var held := FarmCommands.remote
		var problem := ""
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return await host_reply
		for state_first: bool in [true, false]:
			GameState.hullabaloo_state.loud = {"stage": "lent"}
			var screen := DuelUI.new()
			(Engine.get_main_loop() as SceneTree).root.add_child(screen)
			screen._stops[0].pressed.emit()
			await people._frames(2)
			if not screen.is_inside_tree():
				problem = "The screen closed before a reply."
				break
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			for index: int in [0, 3, 3]:
				screen._wheels.keys[index].gui_input.emit(click)
			if screen._wheels.answer() != -2.0:
				problem = "Clicking a wheel did not turn it."
			screen._answer.call()
			if not screen._busy:
				problem = "The guest should wait for the host."
			if state_first:
				GameState.hullabaloo_state.loud = {"stage": "checked"}
				GameState.hullabaloo_changed.emit()
			host_reply.emit({"ok": false, "refused": true, "reason": LoudCase.line("already")})
			if not state_first:
				GameState.hullabaloo_state.loud = {"stage": "checked"}
				GameState.hullabaloo_changed.emit()
			if screen._busy or screen._shown != "checked" or screen._wheels != null or screen._message.text != PlayerText.glue(LoudCase.line("already")):
				problem = "Stale question or missing refusal."
			# A hint about a wrong answer goes when a friend moves the question on. Praise stays.
			for right: bool in [false, true]:
				GameState.hullabaloo_state.loud = {"stage": "lent"}
				GameState.hullabaloo_changed.emit()
				screen._stops[0].pressed.emit()
				screen._answer.call()
				host_reply.emit({"ok": right, "right": right, "text": "Two words.", "hint": "Two words."})
				if not screen._message.text.contains(PlayerText.glue("Two words.")):
					problem = "The answer's words are missing: %s" % screen._message.text
				GameState.hullabaloo_state.loud = {"stage": "checked"}
				GameState.hullabaloo_changed.emit()
				if (screen._message.text != "") != right:
					problem = "After a friend's answer: right %s, words '%s'." % [right, screen._message.text]
			# The other order: the friend's move gets here first, then the reply to the older question.
			for right: bool in [false, true]:
				GameState.hullabaloo_state.loud = {"stage": "lent"}
				GameState.hullabaloo_changed.emit()
				screen._stops[0].pressed.emit()
				screen._answer.call()
				GameState.hullabaloo_state.loud = {"stage": "checked"}
				GameState.hullabaloo_changed.emit()
				host_reply.emit({"ok": right, "right": right, "text": "Two words.", "hint": "Two words."})
				if screen._busy or screen._shown != "checked" or (screen._message.text != "") != right:
					problem = "A late reply: right %s, on '%s', words '%s'." % [right, screen._shown, screen._message.text]
			screen.free()
		FarmCommands.remote = held
		FarmCommands.guest = false
		return problem)
