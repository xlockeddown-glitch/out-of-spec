extends RefCounted
## Slice 817: first-sight glow gnat tip (A) and low-priority no-jar gnat prompt (B).

const G: GDScript = preload("res://scripts/world/glow_gnats.gd")
const World: GDScript = preload("res://tests/test_claim_world.gd")
const SEEN_PATH: String = "user://test_first_gnat_hint_seen.cfg"
const ME: String = GameState.HOST_PLAYER_ID


func _run(body: Callable) -> String:
	var world: World = World.new()
	var save: Dictionary = world._saved()
	var held_path: String = HazardHints.path
	var held_paused: bool = GameClock.paused
	var held_blocked: bool = RoverController.input_blocked
	var held_jars: Dictionary = GameState.gnat_jars.duplicate(true)
	var held_books: Dictionary = GameState.gnat_books.duplicate(true)
	HazardHints.path = SEEN_PATH
	DirAccess.remove_absolute(SEEN_PATH)
	HazardHints.reset()
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 22)
	GameState.gnat_jars.clear()
	GameState.gnat_books.clear()
	var held_rolling: Dictionary = CoopWalkers.rolling.duplicate(true)
	var held_rides: Dictionary = GameState.rides.duplicate(true)
	FarmTools._forget()
	var farm: Node = await world._open_farm()
	await world._park(farm, Vector2(-40.0, -40.0))
	var problem: String = await body.call(world, farm, farm._gnats)
	world._end_farm(farm)
	FarmTools._forget()
	CoopWalkers.rolling = held_rolling
	GameState.rides = held_rides
	DirAccess.remove_absolute(SEEN_PATH)
	HazardHints.path = held_path
	HazardHints.reset()
	RoverController.input_blocked = held_blocked
	GameClock.paused = held_paused
	GameState.gnat_jars = held_jars
	GameState.gnat_books = held_books
	world._put_back(save)
	return problem


func _place(who: String, at: Vector2) -> void:
	CoopWalkers.out[who] = [at.x, Terrain.height(at, GameState.dug), at.y, 0.0, 0.0]


func test_told_once_per_farm_and_player_and_survives_reload() -> String:
	return await _run(func(world: World, farm: Node, view: Node) -> String:
		var seen: Array[String] = []
		view.line.connect(func(text: String) -> void: seen.append(text))
		var tip: String = str(HazardHints.WORDS[&"glow_gnats"])
		if not tip.contains("glow gnats") or not tip.contains("jar") or not tip.contains("GLOW GNATS"):
			return "First-sight line missing key words: '%s'." % tip
		var spot: Vector2 = view.spots[0]
		await world._stand(spot + Vector2(3.0, 0.0))
		if seen != [tip] or not tip in world._log(farm):
			return "Expected first-sight tip once in signal and log, got %s." % [seen]
		# Walking away and back stays silent.
		await world._stand(spot + Vector2(12.0, 0.0))
		await world._stand(spot + Vector2(2.0, 0.0))
		if seen.size() != 1:
			return "Second approach should stay silent, got %d lines." % seen.size()
		# Survives reloading the hints file from disk and a farm reload.
		HazardHints.reset()
		GameState.farm_loaded.emit()
		await world._stand(view.spots[0] + Vector2(2.0, 0.0))
		if not CoopWalkers.out.has(ME) or view.day < 0:
			return "Test setup error: not beside a gnat after the reload."
		if seen.size() != 1:
			return "Reloading the hints file should stay silent, got %d lines." % seen.size()
		# Another farm (new world_seed) tells it once again.
		GameState.world_seed += 1
		GameState.farm_loaded.emit()
		await world._frames()
		await world._stand(view.spots[0] + Vector2(3.0, 0.0))
		if seen.size() != 2:
			return "Another farm should tell the tip once, got %d lines." % seen.size()
		# Back on the first farm it stays told.
		GameState.world_seed -= 1
		GameState.farm_loaded.emit()
		await world._stand(view.spots[0] + Vector2(3.0, 0.0))
		if seen.size() != 2:
			return "The first farm forgot its tip, got %d lines." % seen.size()
		# Another player on this PC gets their own tip once, then silent.
		CoopWalkers.out.erase(ME)
		GameState.local_player_id = "player_2"
		FarmCommands.guest = true
		_place("player_2", view.spots[0] + Vector2(3.0, 0.0))
		await world._frames()
		_place("player_2", view.spots[0] + Vector2(2.0, 0.0))
		await world._frames()
		CoopWalkers.out.erase("player_2")
		return "" if seen.size() == 3 else "Another player should be told once, got %d lines." % seen.size())


func test_waits_while_a_screen_is_open_and_not_marked() -> String:
	return await _run(func(world: World, _farm: Node, view: Node) -> String:
		var seen: Array[String] = []
		view.line.connect(func(text: String) -> void: seen.append(text))
		var modal := Control.new()
		modal.add_to_group(QuestsUI.MODAL_GROUP)
		world._tree().root.add_child(modal)
		await world._stand(view.spots[0] + Vector2(2.5, 0.0))
		var blocked_lines: int = seen.size()
		var marked_while_open: bool = HazardHints.is_seen(&"glow_gnats", ME)
		modal.get_parent().remove_child(modal)
		modal.free()
		await world._frames()
		if blocked_lines != 0 or marked_while_open:
			return "Must wait while a screen is open and not mark told (lines=%d, marked=%s)." % [blocked_lines, marked_while_open]
		if seen.size() != 1 or not HazardHints.is_seen(&"glow_gnats", ME):
			return "Should fire once the screen closes (lines=%d)." % seen.size()
		return "")


func test_silent_for_day_rover_jar_book_and_friend() -> String:
	return await _run(func(world: World, farm: Node, view: Node) -> String:
		var seen: Array[String] = []
		view.line.connect(func(text: String) -> void: seen.append(text))
		var spot: Vector2 = view.spots[0]
		# Silent by day.
		GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 12)
		await world._stand(spot)
		if not seen.is_empty():
			return "Must stay silent by day."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 22)
		CoopWalkers.out.erase(ME)
		await world._frames()
		spot = view.spots[0]
		# Silent in the rover right beside a gnat.
		await world._park(farm, spot)
		if not seen.is_empty() or HazardHints.is_seen(&"glow_gnats", ME):
			return "Must stay silent while in the rover."
		await world._park(farm, Vector2(-40.0, -40.0))
		# Silent when a friend stands near a gnat while this player is far away.
		_place(ME, spot + Vector2(20.0, 0.0))
		CoopSession.players.append("guest_friend")
		CoopWalkers._heard_at["guest_friend"] = Time.get_ticks_msec()
		_place("guest_friend", spot)
		await world._frames()
		var friend_here: bool = CoopWalkers.out.has("guest_friend")
		CoopWalkers.out.erase("guest_friend")
		CoopWalkers._heard_at.erase("guest_friend")
		CoopSession.players.erase("guest_friend")
		if not friend_here:
			return "Test setup error: friend was not kept on foot."
		if not seen.is_empty() or HazardHints.is_seen(&"glow_gnats", ME):
			return "Must stay silent for another player's position."
		# Silent when already holding a jar.
		GameState.gnat_jars[ME] = {"day": view.day, "mask": 0, "seen": 0}
		await world._stand(spot)
		if not seen.is_empty() or HazardHints.is_seen(&"glow_gnats", ME):
			return "Must stay silent when already holding a jar."
		GameState.gnat_jars.clear()
		# Silent when gnats are already in the notebook.
		GameState.gnat_books[ME] = {"day": 3, "mask": 1, "seen": 1, "total": 1, "full": 0}
		await world._frames()
		if not seen.is_empty() or HazardHints.is_seen(&"glow_gnats", ME):
			return "Must stay silent when gnats are already in the book."
		# Positive control: clearing the book lets the tip fire once.
		GameState.gnat_books.clear()
		await world._frames()
		return "" if seen.size() == 1 else "Positive control failed: expected 1 tip, got %d." % seen.size())


func test_close_without_jar_prompt_and_priority() -> String:
	return await _run(func(world: World, farm: Node, view: Node) -> String:
		HazardHints.tell(&"glow_gnats", ME)
		var seen: Array[String] = []
		view.line.connect(func(text: String) -> void: seen.append(text))
		var spot: Vector2 = view.spots[0]
		await world._stand(spot + Vector2(0.5, 0.0))
		var target: Dictionary = farm.verb_target()
		if not (target.has("at") and target.has("verb") and target.has("action")):
			return "Missing required verb_target keys: %s." % [target]
		if target.verb != view.NO_JAR_LINE or not target.verb.contains("GLOW GNATS") or not target.verb.contains("Jar"):
			return "Wrong no-jar prompt: '%s'." % target.verb
		var before: Dictionary = GameState.farm_to_dict()
		world._tree().root.push_input(world._press(KEY_E))
		var asked: bool = view.asking
		await world._frames()
		if seen != [view.NO_JAR_LINE] or asked or view.asking or not GameState.gnat_jars.is_empty() or GameState.farm_to_dict() != before:
			return "No-jar interact must only emit the line and change nothing (seen=%s, asking=%s)." % [seen, asked or view.asking]
		# Must lose to the rover at the same place.
		await world._park(farm, spot)
		await world._stand(spot + Vector2(0.5, 0.0))
		if world._verb(farm) != farm.VERB_ROVER:
			return "No-jar prompt beat the rover at the same place: '%s'." % world._verb(farm)
		# Must lose to a rover standing nearer.
		await world._park(farm, spot + Vector2(0.5, 0.0))
		await world._stand(spot + Vector2(0.8, 0.0))
		if world._verb(farm) != farm.VERB_ROVER:
			return "No-jar prompt beat a nearer rover: '%s'." % world._verb(farm)
		return "")


func _click(world: World, farm: Node, fly: Vector3) -> void:
	var camera: Camera3D = farm._world_camera
	camera.global_position = camera._desired_position()
	var mouse := InputEventMouseButton.new()
	mouse.pressed = true
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = farm._world_view.position + camera.unproject_position(fly)
	world._tree().root.push_input(mouse, true)


func _listen(view: Node) -> Array[String]:
	var seen: Array[String] = []
	view.line.connect(func(text: String) -> void: seen.append(text))
	return seen


func test_a_picked_tool_keeps_e_and_the_click() -> String:
	return await _run(func(world: World, farm: Node, view: Node) -> String:
		HazardHints.tell(&"glow_gnats", ME)
		var seen: Array[String] = _listen(view)
		await world._stand(view.spots[0] + Vector2(0.5, 0.0))
		if world._verb(farm) != view.NO_JAR_LINE:
			return "Setup: no prompt with bare hands."
		world._tree().root.push_input(world._press(KEY_2))
		var calls: Array[String] = []
		var card: String = GameState.soil_probe_card()
		if farm._toolbar.tools.picked() != FarmTools.Tool.PROBE or farm.verb_target().has("gnat"):
			return "The probe lost the press: %s." % farm.verb_target()
		farm._hover_hint.text = ""
		world._tree().root.push_input(world._press(KEY_E))
		if card == "" or farm._hover_hint.text == "":
			calls.append("probe did not read")
		await world._frames()
		_click(world, farm, view.flies[0].position)
		await world._frames()
		if not seen.is_empty() or not calls.is_empty() or farm._toolbar.tools.picked() != FarmTools.Tool.PROBE:
			return "The gnat took the probe's press: %s %s." % [seen, calls]
		return "")


func test_a_ride_keeps_rolling_and_the_tip_waits() -> String:
	return await _run(func(world: World, farm: Node, view: Node) -> String:
		var tip: String = str(HazardHints.WORDS[&"glow_gnats"])
		for kind: String in [FirstWheels.BOARD, FirstWheels.SCOOTER]:
			DirAccess.remove_absolute(SEEN_PATH)
			HazardHints.reset()
			view._sight_done = false
			var seen: Array[String] = _listen(view)
			await world._stand(view.spots[0] + Vector2(20.0, 0.0))
			GameState._give_ride(ME, kind)
			CoopWalkers._set_ride(ME, kind)
			await world._stand(view.spots[0] + Vector2(0.5, 0.0))
			if not CoopWalkers.rolling.has(ME):
				return "Setup: not rolling on the %s." % kind
			if not seen.is_empty() or HazardHints.is_seen(&"glow_gnats", ME) or farm.verb_target().has("gnat"):
				return "The %s got the tip or the prompt." % kind
			_click(world, farm, view.flies[0].position)
			await world._frames()
			if not seen.is_empty() or not CoopWalkers.rolling.has(ME):
				return "A click on the gnat stopped the %s." % kind
			CoopWalkers.step_off(ME)
			await world._frames()
			if seen != [tip]:
				return "The tip did not come after the %s: %s." % [kind, seen]
		return "")


func test_tip_waits_for_a_swap_and_a_hidden_phone() -> String:
	return await _run(func(world: World, farm: Node, view: Node) -> String:
		var seen: Array[String] = _listen(view)
		var held: bool = SceneSwitcher._airlock_pending
		SceneSwitcher._airlock_pending = true
		await world._stand(view.spots[0] + Vector2(2.0, 0.0))
		var early: bool = HazardHints.is_seen(&"glow_gnats", ME) or not seen.is_empty()
		farm._hud.hide()
		SceneSwitcher._airlock_pending = held
		await world._frames()
		var hidden: bool = HazardHints.is_seen(&"glow_gnats", ME) or not seen.is_empty()
		farm._hud.show()
		await world._frames()
		if early or hidden:
			return "Spent out of sight: swap %s, hidden %s." % [early, hidden]
		return "" if seen.size() == 1 and seen[0] in world._log(farm) else "No tip afterwards: %s." % [seen])


func test_tip_shows_with_the_phone_away_busy_or_its_log_card_off() -> String:
	var held: String = GameSettings.path
	GameSettings.path = "user://test_first_gnat_hint_settings.cfg"
	var problem: String = ""
	for away: bool in [true, false]:
		DirAccess.remove_absolute(GameSettings.path)
		GameSettings.reset()
		GameSettings._config().set_value("phone", "put_away", away)
		GameSettings._config().set_value("phone", "log", false)
		if problem == "":
			problem = await _run(func(world: World, farm: Node, view: Node) -> String:
				var hud: FieldPhoneHUD = farm._hud
				if hud.put_away != away:
					return "Setup: wrong phone state."
				for i: int in 3:
					hud.push_log("Refused: test alert %d." % i, true)
				await world._stand(view.spots[0] + Vector2(2.0, 0.0))
				if not HazardHints.is_seen(&"glow_gnats", ME):
					return "No tip with phone away %s." % away
				if away:
					return "" if hud.strip.body.is_visible_in_tree() and "jar" in hud.strip.body.text else "The watch shows '%s'." % hud.strip.body.text
				return "" if hud._log_scroll.is_visible_in_tree() and "GLOW GNATS" in hud._log_lines[-1] else "The log card stayed hidden.")
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = held
	GameSettings.reset()
	return problem


func test_look_and_the_stall_beat_a_nearer_gnat() -> String:
	return await _run(func(world: World, farm: Node, view: Node) -> String:
		HazardHints.tell(&"glow_gnats", ME)
		var seen: Array[String] = _listen(view)
		var at: Vector2 = FarmBoulders.position_of(&"RockA") + Vector2(3.0, 0.0)
		view.spots[0] = at
		await world._stand(at)
		if view.no_jar_target().is_empty() or not farm.verb_target().has("scenery"):
			return "The gnat hid Look: %s." % farm.verb_target()
		for i: int in 2:
			world._tree().root.push_input(world._press(KEY_E))
			await world._frames()
		if not seen.is_empty() or not farm._scenery.quiet(at):
			return "E did not look: %s." % [seen]
		for spot: Vector3 in [BramBay.pose().origin, BramBay.pose() * BramBay.BOARD]:
			view.spots[0] = Vector2(spot.x, spot.z) + Vector2(1.0, 0.0)
			await world._stand(view.spots[0])
			if view.no_jar_target().is_empty() or not farm.verb_target().has("sheet"):
				return "The gnat hid the stall or board: %s." % farm.verb_target()
		return "")


func test_clicks_only_speak_on_an_open_fly() -> String:
	return await _run(func(world: World, farm: Node, view: Node) -> String:
		HazardHints.tell(&"glow_gnats", ME)
		var seen: Array[String] = _listen(view)
		await world._stand(view.spots[0] + Vector2(0.5, 0.0))
		# Hold the gnat still, so the wall below stays in front of it.
		view.set_process(false)
		var fly: Vector3 = view.flies[0].position
		_click(world, farm, fly + Vector3(3.0, 0.0, 0.0))
		if not seen.is_empty():
			return "A click beside the gnat spoke."
		var thing := Clickable.new()
		Clickable.hovered = thing
		_click(world, farm, fly)
		Clickable.hovered = null
		thing.free()
		if not seen.is_empty():
			return "The gnat took a click from the thing under the pointer."
		var wall := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.8
		shape.shape = ball
		wall.add_child(shape)
		view.add_child(wall)
		wall.global_position = fly + farm._world_camera.global_basis.z * 1.2
		await world._tree().physics_frame
		await world._tree().physics_frame
		_click(world, farm, view.flies[0].position)
		var through: bool = not seen.is_empty()
		wall.free()
		await world._tree().physics_frame
		await world._tree().physics_frame
		if through:
			return "Clicked through a wall."
		_click(world, farm, view.flies[0].position)
		if seen != [view.NO_JAR_LINE] or not GameState.gnat_jars.is_empty():
			return "A click on the gnat should say the line once: %s." % [seen]
		view._no_jar_slot = 99
		return "Took a stale gnat." if view.clicked(farm._world_camera, Vector2.ZERO, view.NO_JAR) else "")

func test_tortoise_beats_an_empty_handed_gnat() -> String:
	return await _run(func(world: World, farm: Node, view: Node) -> String:
		HazardHints.tell(&"glow_gnats", ME)
		var at := Vector2(-40.0, -28.0) # Clear of the parked rover.
		view.spots[0] = at
		await world._stand(at)
		farm._tortoises.left.clear()
		if farm.verb_target().get("gnat") != view.NO_JAR:
			return "Setup: no empty-handed gnat: %s." % farm.verb_target()
		farm._tortoises.left[0] = at
		var target: Dictionary = farm.verb_target()
		farm._tortoises.left.clear()
		return "" if target.get("tortoise") == 0 else "The gnat hid the tortoise: %s." % target)
