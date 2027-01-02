extends "res://tests/coop_farm.gd"

const ME: String = GameState.HOST_PLAYER_ID

func test_reserved_rack_and_walk_in_sixty_worlds() -> String:
	var fixed: Dictionary = LayoutSweep.lane_context().fixed
	var scatter: RefCounted = preload("res://tests/test_env_scatter.gd").new()
	for world_seed: int in 60:
		var rack: Vector2 = Kites.rack(world_seed)
		var mast: Vector2 = EnvScatter.fixed_props(world_seed)[0].at
		var cell: Vector2i = Terrain.cell_at(mast)
		var blocked: Dictionary[Vector2i, String] = fixed.duplicate()
		for prop: Dictionary in BigScatter.props(world_seed):
			LayoutSweep._box(blocked, prop.at, Vector2(prop.size.x, prop.size.z) * 0.5, "rock")
		if rack.distance_to(mast) < 0.65 or not LayoutSweep._reachable(blocked).has(cell):
			return "Blocked mast in %d." % world_seed
		var why: String = scatter._check_props_clear(world_seed, [{"model": &"rack", "at": rack}] as Array[Dictionary], "rack")
		if why != "" or DrawnPaths.on_drawn_path(rack, 0.38):
			return "Rack on a lane or prop in %d. %s" % [world_seed, why]
		for offset: Vector2 in [Vector2(-0.35, -0.2), Vector2(-0.35, 0.2), Vector2(0.35, -0.2), Vector2(0.35, 0.2)]:
			if Terrain.cell_at(rack + offset) != cell or Terrain.water_depth_m(rack + offset, true) > 0:
				return "Foot outside the dry cell in %d." % world_seed
	return ""

func test_hours_warnings_and_gentle_landing() -> String:
	for day: int in range(1, 12):
		var seen: Dictionary = {}
		for h: int in 72:
			var wind: int = Kites.breeze(93, day + floori(h / 24.0), h % 24)
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day + floori(h / 24.0), float(h % 24) + 0.5)
			if wind not in [0, 1, 2] or wind != Kites.current(93):
				return "Wind changed or left the three winds at day %d hour %d." % [day, h]
			seen[wind] = true
		if seen.size() != 3:
			return "Missing wind."
	for wind: int in 3:
		for playing: bool in [false, true]:
			var flight := Kites.new()
			flight.wind = wind
			var warned: Array[int] = []
			for i: int in 600:
				warned.append(flight.gust(Kites.LEAD))
				if flight.gust() != 0 and (i < 25 or flight.gust() != warned[i - 25]):
					return "Surprise gust at %s." % flight.age
				var lean: float = -signf(flight.side) if playing else 0.0
				var was: float = flight.height
				flight.step(0.05, lean)
				if flight.height < 0 or was - flight.height > 0.72:
					return "Kite fell."
			if flight.height > 0.01 or (flight.best >= Kites.TOP[wind] - 0.1) != playing:
				return "Wrong peak or landing %s." % [[wind, playing, flight.best, flight.height]]
	return ""

func _clear(farm: Node, hour: float = 12.0) -> void:
	var day: int = 1
	while Weather.storm_on(farm.world_seed, day) or Weather.storm_on(farm.world_seed, day + 1):
		day += 1
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, hour)
	_walk(ME, Kites.rack(farm.world_seed))

func test_host_height_limit_and_refusals() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		var cmd: Node = _host_end.commands
		var at: Vector2 = Kites.rack(farm.world_seed)
		if farm.start_kite("hen", ME) == "":
			return "Flew from the rover."
		_clear(farm)
		for action: StringName in [&"start_kite", &"steer_kite", &"stop_kite", &"land_kite"]:
			if action not in CoopWalkers.ON_FOOT or action in CoopWalkers.WHILE_RIDING:
				return "Wrong movement rule."
		_walk(ME, at + Vector2.RIGHT * (Kites.REACH + 0.01))
		if farm.start_kite("hen", ME) == "":
			return "Reached too far."
		_walk(ME, at + Vector2.RIGHT * (Kites.REACH - 0.01))
		for args: Array in [["sock"], ["missing"], [], [{}], [NAN]]:
			if cmd.execute(ME, &"start_kite", args) == "" or not farm.kite_air.is_empty():
				return "Took %s." % [args]
		if cmd.execute(ME, &"start_kite", ["hen"]) != "":
			return "Couldn't fly."
		var air: Dictionary = farm.kite_air.duplicate(true)
		if farm.start_kite("hen", ME) == "" or farm.steer_kite(101, 1, ME) == "":
			return "Two flights or bad steering."
		for args: Array in [[100], [-1], [NAN], ["3"], [2, 3]]:
			cmd.execute(ME, &"land_kite", args)
			if farm.kite_air != air or not farm.kite_books.is_empty() or not farm.kite_best.is_empty() or farm.skill_xp("stamina", ME) != 0:
				return "Short or malformed flight paid."
		farm.kite_air[ME].start -= 30000
		farm.land_kite(999, ME)
		return "" if farm.kite_best.height == Kites.TOP[air[ME].wind] else "Host accepted impossible height.")

func test_three_paid_then_free_and_dawn() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		_clear(farm, 5.99)
		var day: int = GameClock.get_day_index()
		var xp: int = 0
		for high: int in [9, 10, 28, 28]:
			if farm.start_kite("hen", ME) != "":
				return "Rack closed."
			var air: Dictionary = farm.kite_air[ME]
			air.start -= 30000
			var free: bool = Kites.paid(farm, ME, day) == 3
			if not free:
				xp += 1 + int(high >= 10) + int(mini(high, Kites.TOP[air.wind]) >= 20)
			var line: String = farm.land_kite(high, ME)
			if farm.skill_xp("stamina", ME) != xp or (free and not line.contains("Just for fun")):
				return "Wrong daily pay. %s" % line
		# The day's real pay stays within three of the four level-one stones.
		if farm.skill_xp("stamina", ME) > 3 * int(Forage.KINDS.stone.xp):
			return "More than ten minutes of forage."
		farm.start_kite("hen", ME)
		farm.kite_air[ME].start -= 30000
		GameClock.elapsed_days = day
		farm.land_kite(12, ME)
		farm.land_kite(12, ME)
		if farm.skill_xp("stamina", ME) != xp or Kites.paid(farm, ME, day + 1) != 0:
			return "Paid on the wrong morning."
		farm.start_kite("hen", ME)
		farm.kite_air[ME].start -= 30000
		farm.land_kite(1, ME)
		return "" if farm.skill_xp("stamina", ME) == xp + 1 else "No new allowance.")

func test_goals_and_record() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		_clear(farm)
		if Notebook.tally([_kite_rows(farm)]) != [1, 6]:
			return "Missing starter."
		farm.start_kite("hen", ME)
		farm.stop_kite(ME)
		if not farm.kite_air.is_empty() or Kites.owned(farm, ME, "sock") or not farm.kite_books.is_empty():
			return "Stopped early and won."
		for pair: Array in [["kettle", 10], ["turnip", 24]]:
			if Kites.earned(pair[0], pair[1] - 1, {}) or not Kites.earned(pair[0], pair[1], {}):
				return "Wrong goal for " + pair[0]
		if Kites.earned("wheel", 0, {"wind": 1}) or Kites.earned("moth", 0, {"dusk": false}):
			return "Wrong weather or hour."
		for high: int in [24, 23, 24, 25]:
			var who: String = ME if farm.kite_best.is_empty() else "player_2"
			Kites.settle(farm, who, {"wind": 2, "day": 0, "dusk": true}, high)
			if farm.kite_best.name != CoopUI.player_name("player_2" if high == 25 else ME, farm):
				return "Wrong name on record."
		return "" if farm.skill_xp("stamina", ME) == 3 and Notebook.tally([_kite_rows(farm)]) == [6, 6] else "Missing goal.")

func test_save_day_zero_old_retired_and_bad() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		Kites.settle(farm, ME, {"day": 0, "dusk": false, "wind": 0}, 11)
		var data: Dictionary = farm.farm_to_dict()
		data.kite_books[ME].won.append("retired")
		if farm.farm_from_dict(data) != "" or farm.kite_books != data.kite_books or farm.kite_best != data.kite_best or Kites.owned(farm, ME, "retired"):
			return "Day zero or retired design failed."
		for bad: Dictionary in [{"paid": 4}, {"day": -1}, {"won": [NAN]}, {"won": ["sock", "sock"]}, {"won": ["a".repeat(100)]}]:
			var broken: Dictionary = data.duplicate(true)
			broken.kite_books[ME].merge(bad, true)
			if farm.farm_from_dict(broken) == "" or farm.kite_books != data.kite_books:
				return "Bad book accepted."
		for entry: Variant in [false, {"height": 29, "name": "Flyer"}, {"height": 4, "name": "a\nb"}, {"height": NAN, "name": ""}]:
			if Kites.valid({}, entry):
				return "Bad ribbon accepted."
		data.erase("kite_books")
		data.erase("kite_best")
		return "" if farm.farm_from_dict(data) == "" and farm.kite_books.is_empty() and farm.kite_best.is_empty() else "Old farm kept progress.")

func _send(guest: Node, action: StringName, args: Array) -> Variant:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return _ask(guest, action, args)

func test_guest_two_lines_late_join_and_dropout() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_clear(farm)
		var who: String = guest.commands.state.local_player_id
		if _send(guest, &"start_kite", ["hen"]) == "":
			return "Guest flew at host's feet."
		_walk(who, Kites.rack(farm.world_seed))
		if _send(guest, &"start_kite", ["hen"]) != "" or farm.start_kite("hen", ME) != "":
			return "Two lines couldn't go up."
		farm.kite_air[who].start -= 30000
		if not str(_send(guest, &"land_kite", [12])).contains("12 meters") or farm.skill_xp("stamina", who) != 2 or farm.skill_xp("stamina", ME) != 0:
			return "Wrong pay."
		if _send(guest, &"start_kite", ["sock"]) != "" or _send(guest, &"steer_kite", [48, 8]) != "" or farm.kite_air[who].height > 1:
			return "Guest height escaped elapsed time."
		var late: Node = _join()
		if late == null or late.commands.state.kite_best != farm.kite_best or late.commands.state.kite_air != farm.kite_air or farm.kite_air.size() != 2:
			return "Late join missed the ribbon or a flight."
		guest.leave()
		if not _both(func() -> bool: return who not in _host_end.players) or farm.kite_air.has(who):
			return "Dropped flyer left a kite."
		_host_sync.send_farm()
		if not _both(func() -> bool: return late.commands.state.kite_air.keys() == [ME]):
			return "Observer kept the other kite."
		_walk(ME, Vector2.ZERO)
		farm.walkers_node.tick(Time.get_ticks_msec())
		if not farm.kite_air.is_empty():
			return "Moved flyer kept a kite."
		_clear(farm)
		farm.start_kite("hen", ME)
		while not Kites.storm(farm):
			GameClock.elapsed_days += 1
		farm.walkers_node.tick(Time.get_ticks_msec())
		return "" if farm.kite_air.is_empty() and farm.start_kite("hen", ME) == Kites.DUST else "Storm allowed flying.")

const World: GDScript = preload("res://tests/test_claim_world.gd")

signal stop_answer



func test_picker_waits_for_a_held_stick_to_rest() -> String:
	var before: int = Controls.last_device
	var pads: Callable = Pads.list
	Pads.list = func() -> Array[int]: return [0]
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	stick.axis_value = 0.5
	Input.parse_input_event(stick)
	Input.flush_buffered_events()
	var page := preload("res://scripts/ui/kite_ui.gd").new()
	var view := preload("res://scripts/world/kite_view.gd").new()
	page.view = view
	GameState.get_tree().root.add_child(page)
	stick.axis_value = 0.9
	page._input(stick)
	var stayed: bool = page.stops[0].has_focus()
	stick.axis_value = 0.0
	Input.parse_input_event(stick)
	Input.flush_buffered_events()
	stick.axis_value = 0.9
	page._input(stick)
	var moved: bool = page.stops.size() > 1 and page.stops[1].has_focus()
	page.free()
	view.rack.free()
	view.ribbon.free()
	view.free()
	Pads.list = pads
	Controls.last_device = before
	return "" if stayed and moved else "The kite picker must wait for rest, then move one row."


func test_a_timed_out_launch_sends_stop_when_the_picker_closes() -> String:
	var before := FarmCommands.guest
	var saved := FarmCommands.remote
	var calls: Array[StringName] = []
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
		calls.append(action)
		if action == &"stop_kite":
			await stop_answer
		return null if action == &"start_kite" else ""
	FarmCommands.request(&"stop_kite")  # The last flight's stop is still unanswered.
	var page := preload("res://scripts/ui/kite_ui.gd").new()
	var view := preload("res://scripts/world/kite_view.gd").new()
	page.view = view
	GameState.get_tree().root.add_child(page)
	page._start("hen")
	page.free()
	stop_answer.emit()
	view.rack.free()
	view.ribbon.free()
	view.free()
	FarmCommands.remote = saved
	FarmCommands.guest = before
	return "" if calls == [&"stop_kite", &"start_kite", &"stop_kite"] else "Launch timeout sent %s." % [calls]


func test_camera_inputs_prompt_priority_and_interruptions() -> String:
	var world: World = World.new()
	var save: Dictionary = world._saved()
	var paused: bool = GameClock.paused
	var root: Window = world._tree().root
	var scale: float = root.content_scale_factor
	root.content_scale_factor = GameSettings.TEXT_SIZES.max()
	GameClock.paused = true
	while Kites.storm(GameState):
		GameClock.elapsed_days += 1
	var farm: Node = await world._open_farm()
	var problem: String = await _exercise(world, farm, root)
	world._end_farm(farm)
	world._put_back(save)
	root.content_scale_factor = scale
	GameClock.paused = paused
	return problem

func _exercise(world: World, farm: Node, root: Window) -> String:
	var at: Vector2 = Kites.rack(GameState.world_seed)
	await world._stand(at + Vector2.LEFT * 1.4)
	await world._park(farm, at + Vector2.LEFT * 5)
	# The walker is made on a physics step, and a few drawn frames can pass without one.
	for step: int in 2:
		await world._tree().physics_frame
	await world._frames()
	if farm.verb_target().has("kite"):
		return "Displaced rover."
	await world._park(farm, Vector2.ZERO)
	# Slice 829 put a mug tray in reach of the rack, and slice 1262 moved it away. With one back in its old place,
	# the mugs still answer beside the mugs.
	var mugs: MugTraysView = farm._mugs
	var trays: Dictionary = mugs.left.duplicate()
	mugs.left[1] = FirstDome.BOULDER_MUGS[0]
	var beside: int = 0
	for slot: int in mugs.left:
		var point: Vector2 = mugs.left[slot]
		if point.distance_to(at) > Forage.REACH_M:
			continue
		beside += 1
		await world._stand(point)
		if not farm.verb_target().has("mug"):
			return "Missing mug prompt beside the rack. %s" % farm.verb_target()
	if beside == 0:
		return "No mug tray by the rack to check."
	mugs.left = trays
	await world._stand(at + Vector2.LEFT * 1.4)
	var view: Node = farm._kites
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	stick.axis_value = 0.9
	var button := InputEventJoypadButton.new()
	button.pressed = true
	for cause: String in ["back", "menu", "talk", "finish", "load"]:
		if world._verb(farm) != "Fly a kite":
			return "Missing rack prompt. %s" % farm.verb_target()
		root.push_input(world._press(KEY_E))
		await world._frames()
		var page: Node = farm.get_node_or_null("KitePicker")
		if page == null or not root.get_visible_rect().encloses(page.picker.panel.get_global_rect()):
			return "Picker missing or too large."
		root.push_input(stick)
		root.push_input(stick)
		if root.gui_get_focus_owner() != page.stops[1]:
			return "Stick skipped a row."
		button.button_index = JOY_BUTTON_DPAD_UP
		root.push_input(button)
		button.button_index = JOY_BUTTON_A
		root.push_input(button)
		await world._frames(4)
		if view.flight == null or not view.flying.has(ME) or not is_instance_valid(view.sock):
			return "No kite or sock."
		var faces: int = view.flying[ME].mesh.get_faces().size() + view.rack.get_node("Rack").mesh.get_faces().size()
		if faces + 54 > 9000:
			return "Rack and kite exceed budget."
		for action: StringName in [&"rover_steer_left", &"ui_right"]:
			Input.action_press(action)
			var lean: float = page.lean()
			Input.action_release(action)
			if lean != (-1.0 if action == &"rover_steer_left" else 1.0) or not RoverController.panel_has_stick(root.get_tree()):
				return "Steering walked the flyer or missed a button."
		if cause == "back":
			PlaytestNotes._open()
			for action: StringName in [&"rover_steer_left", &"ui_right"]:
				Input.action_press(action)
				var lean: float = page.lean()
				Input.action_release(action)
				if lean != 0.0:
					PlaytestNotes._close(false)
					return "Typing a note steered the kite."
			PlaytestNotes._close(false)
			await world._frames()
		view.flight.age = 10
		var camera: Camera3D = farm._world_camera
		camera.global_position = camera._desired_position()
		for side: float in [-1.0, 1.0]:
			view.flight.height = 28
			view.flight.side = side
			view._process(0.0)
			if not camera.is_position_in_frustum(view.flying[ME].global_position + Vector3.UP * 1.2):
				return "Kite off screen."
		var modal := Control.new()
		farm.add_child(modal)
		match cause:
			"back": root.push_input(world._press(KEY_ESCAPE))
			"finish":
				page.started -= 30000
				GameState.kite_air[ME].start -= 30000
			"load": GameState.farm_loaded.emit()
			_:
				modal.add_to_group(QuestsUI.MODAL_GROUP)
				if cause == "talk":
					modal.add_to_group(ConversationUI.GROUP)
		await world._frames(4)
		modal.free()
		if cause == "finish" and (not view.ribbon.visible or not Kites.owned(GameState, ME, "sock")):
			return "Landing missed the ribbon or sock."
		if not GameState.kite_air.is_empty() or not view.flying.is_empty() or is_instance_valid(page):
			return "Still flying after " + cause
	return ""

func test_forgotten_guest_takes_the_book_and_line() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		var gone: String = "player_9"
		farm.guest_ids.clear()
		farm.guest_ids["gone".sha256_text()] = gone
		Kites.settle(farm, gone, {"day": 0, "dusk": false, "wind": 0}, 11)
		farm.kite_air[gone] = {"id": "hen"}
		var none: Array[String] = [ME]
		farm._forget_a_guest(none)
		if farm.kite_books.has(gone) or farm.kite_air.has(gone) or farm.guest_ids.has("gone".sha256_text()):
			return "Forgotten guest kept %s." % [[farm.kite_books.has(gone), farm.kite_air.has(gone), farm.guest_ids.has("gone".sha256_text())]]
		return "")

func test_forty_five_seconds_and_a_friends_kite() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		_clear(farm)
		var friend: String = "player_7"
		if farm.start_kite("hen", ME) != "":
			return "Rack closed."
		farm.kite_air[friend] = farm.kite_air[ME].duplicate()  # the friend is nowhere near the rack
		var start: int = farm.kite_air[ME].start
		farm.walkers_node.tick(start + 44999)
		if not farm.kite_air.has(ME) or farm.kite_air.has(friend):
			return "Wrong kite dropped at 44.9 s. %s" % [farm.kite_air.keys()]
		farm.walkers_node.tick(start + 45001)
		return "" if farm.kite_air.is_empty() else "Old kite stayed up past 45 s.")

func test_landing_moves_quests_but_a_refusal_does_not() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		_clear(farm)
		var cmd: Node = _host_end.commands
		# Stand-in for any quest news: the Hullabaloo leaflet is offered when update_quests runs.
		farm.hullabaloo_voucher = Hullabaloo.HELD
		farm.action_counts[ME] = {GameStateScript.REACHED_PREFIX + Shuttle.PHOBOS: {"count": 1}}
		if HullabalooCase.stage(farm.hullabaloo_state) != "":
			return "Leaflet already offered."
		if cmd.execute(ME, &"start_kite", ["hen"]) != "":
			return "Couldn't fly."
		# Too soon: refused, and quests are left alone.
		if str(cmd.execute(ME, &"land_kite", [5])) == "" or farm.kite_air.is_empty() or HullabalooCase.stage(farm.hullabaloo_state) != "":
			return "A refusal touched quests."
		farm.kite_air[ME].start -= 30000
		var line: String = str(cmd.execute(ME, &"land_kite", [5]))
		return "" if line.contains("Best height") and farm.kite_air.is_empty() and HullabalooCase.stage(farm.hullabaloo_state) == "offered" else "Landing did not reach the quests. %s" % line)


## The notebook's kite section, by its title: others may follow it.
func _kite_rows(farm: Node) -> Dictionary:
	for section: Dictionary in Notebook.sections(Notebook.COLONY, farm, ME):
		if str(section["title"]) == "KITES":
			return section
	return {}


func test_the_mast_reservation_never_changes_ore_draws() -> String:
	# A replacement from a lot checks site_problem. Put the mast right on its winning draw.
	var lot: Vector2i = Structures.Lots.cells().keys()[0]
	for world_seed: int in range(1, 11):
		var mast: Vector2 = EnvScatter.fixed_props(world_seed)[0].at
		var before: Array[Vector2i] = OrePocket.cells(world_seed).duplicate()
		var grown := OrePocket.replacement(world_seed, lot, {}, {}, [])
		if grown == OrePocket.NONE:
			return "No replacement for seed %d." % world_seed
		EnvScatter._spots[0] = (Vector2(grown) + Vector2.ONE * 0.5) * Terrain.CELL_M
		OrePocket.reset()
		var after: Array[Vector2i] = OrePocket.cells(world_seed).duplicate()
		var again := OrePocket.replacement(world_seed, lot, {}, {}, [])
		EnvScatter._spots[0] = mast
		OrePocket.reset()
		if after != before or again != grown:
			return "The mast moved a pocket in seed %d." % world_seed
	return ""
