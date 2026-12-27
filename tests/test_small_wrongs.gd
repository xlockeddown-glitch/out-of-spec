extends RefCounted
## Small Wrongs, Put Right: E does what you stand beside even with a tractor near, friends go by
## the names they picked, no screen names a climate fault that its display hides, and every tank
## shows one spider. Every global touched is saved first and put back.

const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
const DomeScene: PackedScene = preload("res://scenes/dome_interior.tscn")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const Unset: GDScript = preload("res://tests/helpers/unset_species.gd")
const HOST: String = "player_1"
const FRIEND: String = "player_2"
const SENTINEL: String = "cobalt_sentinel"
const SPINNER: String = "orbital_silk_spinner"
const RIME: String = "rime_carapace_spinner"
const VAGUE: String = "WEBBING PAUSED: she isn't settled"
const HUMID: String = "WEBBING PAUSED: humidity out of range"
const SIDES: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree().process_frame


## Runs `body` on `scene` over a farm it may change, then puts everything back.
func _in_scene(scene: PackedScene, hour: float, body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved: Dictionary = {
		"out": CoopWalkers.out.duplicate(true), "riding": CoopWalkers.riding.duplicate(true), "in_area": CoopWalkers.in_area.duplicate(true),
		"rounds": GameState.npc_rounds.duplicate(true), "moods": GameState.npc_moods.duplicate(true), "talked": GameState._talked_on.duplicate(true),
		"device": Controls.last_device, "pad": Controls.pad_present_override, "days": GameClock.elapsed_days, "paused": GameClock.paused,
		"guest": FarmCommands.guest, "local": GameState.local_player_id, "players": CoopSession.players.duplicate(), "blocked": RoverController.input_blocked,
	}
	GameState.local_player_id = HOST
	FarmCommands.guest = false
	RoverController.input_blocked = false
	GameClock.paused = true
	GameState.tractor_job = GameState.TRACTOR_JOB_DONE
	GameState.sentinel_out = false
	GameState.quest_state.clear()
	GameState.phone_log.clear()
	GameState.ensure_player_rover(HOST)
	CoopWalkers.out.clear()
	CoopWalkers.riding.clear()
	CoopWalkers.in_area.clear()
	Controls.last_device = Controls.Device.KEY
	Controls.pad_present_override = false
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, hour)
	GameState.npc_rounds.clear()
	var node: Node = scene.instantiate()
	_tree().root.add_child(node)
	_tree().root.gui_release_focus()
	await _frames()
	var out: Variant = await body.call(node)
	_shut_screens(node)
	node.get_parent().remove_child(node)
	node.free()
	SaveGame.restore(held)
	CoopWalkers.out = saved["out"]
	CoopWalkers.riding = saved["riding"]
	CoopWalkers.in_area = saved["in_area"]
	GameState.npc_rounds = saved["rounds"]
	GameState.npc_moods = saved["moods"]
	GameState._talked_on = saved["talked"]
	GameClock.elapsed_days = saved["days"]
	GameClock.paused = saved["paused"]
	FarmCommands.guest = saved["guest"]
	GameState.local_player_id = saved["local"]
	CoopSession.players.assign(saved["players"])
	RoverController.input_blocked = saved["blocked"]
	Controls.last_device = saved["device"]
	Controls.pad_present_override = saved["pad"]
	Clickable.hovered = null
	return out if out is String else "The test stopped early or did not return a String."


func _on_farm(hour: float, body: Callable) -> String:
	return await _in_scene(FarmScene, hour, body)


## Closes the talks and the fishing screens open now, and says which there were.
func _shut_screens(farm: Node) -> Array[String]:
	var open: Array[String] = []
	for node: Node in _tree().get_nodes_in_group(ConversationUI.GROUP):
		open.append((node as ConversationUI).npc_id)
		node.get_parent().remove_child(node)
		node.free()
	for node: Node in farm.find_children("*", "FishingUI", true, false):
		open.append("fishing")
		node.get_parent().remove_child(node)
		node.free()
	return open


func _press(action: StringName, pad: bool = false) -> void:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton if pad else event is InputEventKey:
			var down: InputEvent = event.duplicate()
			down.set(&"pressed", true)
			down.device = 0
			_tree().root.push_input(down)
			await _frames(3)
			return


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _on_ground(at: Vector2) -> Vector3:
	return Vector3(at.x, Terrain.height(at, GameState.dug), at.y)


func _figure(farm: Node, id: String) -> Node3D:
	return (farm.get(&"_npc_view") as NpcView).figure(id)


## The host on foot at `me`, the tractor at `tractor`.
func _place(farm: Node, me: Vector2, tractor: Vector2) -> void:
	(farm.get(&"_rover") as RoverController).global_position = _on_ground(tractor)
	var at: Vector3 = _on_ground(me)
	CoopWalkers.out[HOST] = [at.x, at.y, at.z, 0.0, 0.0]
	for i: int in 60:
		await _frames(1)
		if (farm.get(&"_walkers") as FarmWalkers).own_at().distance_to(me) < 0.05:
			break
	(farm.get(&"_rover") as RoverController).global_position = _on_ground(tractor)


# --- 1. E and a tractor near ----------------------------------------------------------------

## Beside `spot` (a Callable: where to stand now) with a tractor at 2, 4 and 6 m on every side,
## the prompt has `verb` on E, and with it on two sides E and the pad's button open `opens`.
func _keeps_e(farm: Node, spot: Callable, verb: String, opens: String) -> String:
	var near: int = 0
	for gap: float in [2.0, 4.0, 6.0]:
		for side: Vector2 in SIDES:
			var me: Vector2 = spot.call()
			await _place(farm, me, me + side * gap)
			me = spot.call()  # a figure steps aside for a tractor
			await _place(farm, me, me + side * gap)
			near += int((farm.get(&"_walkers") as FarmWalkers).rover_in_reach())
			var target: Dictionary = farm.verb_target()
			if target.get("verb") != verb or target.get("action") != &"interact":
				return "With a tractor %s m off at %s the prompt should be '%s', got %s." % [gap, side, verb, target]
			if side.x == 0.0:
				continue
			await _press(&"interact", side == Vector2.LEFT)
			var open: Array[String] = _shut_screens(farm)
			if open != [opens]:
				return "With a tractor %s m off at %s the key should open %s, got %s." % [gap, side, opens, open]
	return "" if near >= 8 else "Setup: the tractor should be in reach at 2 and 4 m, was %d times." % near


func test_e_talks_to_bram_with_a_tractor_near() -> String:
	return await _on_farm(7.0, func(farm: Node) -> String:
		return await _keeps_e(farm, func() -> Vector2: return _flat(_figure(farm, "bram").global_position) + Vector2(0.0, 1.0),
			NpcTalk.verb("bram"), "bram"))


func test_e_talks_to_lin_with_a_tractor_near() -> String:
	return await _on_farm(11.0, func(farm: Node) -> String:
		return await _keeps_e(farm, func() -> Vector2: return _flat(_figure(farm, "lin").global_position) + Vector2(0.0, 1.0),
			NpcTalk.verb("lin"), "lin"))


## Where to stand 1 m off the edge of a frozen pool, or INF.
func _by_the_pool() -> Vector2:
	for feature: Dictionary in FrostDressing._layout(GameState.world_seed).features:
		if feature["kind"] == FrostDressing.Kind.POOL:
			var shape: Vector4 = feature["shape"]
			return Vector2(shape.x, shape.y) + Vector2(0.0, shape.z + 1.0)
	return Vector2.INF


func test_e_fishes_the_pool_with_a_tractor_near() -> String:
	return await _on_farm(11.0, func(farm: Node) -> String:
		var at: Vector2 = _by_the_pool()
		if not at.is_finite():
			return "Setup: this world has no frozen pool."
		GameState.add_skill_xp(HOST, "fishing", GameState.xp_for_level(60), "test")
		if Fishing.gate_reason("frost_hole", GameState.skill_level("fishing")) != "":
			return "Setup: level %d should fish the pool." % GameState.skill_level("fishing")
		# Anyone fishes with a pole of their own since the river rack: the spare one will do.
		var held: Dictionary = GameState.fishing_poles
		GameState.fishing_poles = {HOST: {"kind": "spare"}}
		var problem: String = await _keeps_e(farm, func() -> Vector2: return at, "Fish", "fishing")
		GameState.fishing_poles = held
		return problem)


func test_the_tractor_keeps_its_key_and_its_prompt_when_it_is_nearer() -> String:
	return await _on_farm(7.0, func(farm: Node) -> String:
		var walkers: FarmWalkers = farm.get(&"_walkers")
		var bram: Vector2 = _flat(_figure(farm, "bram").global_position)
		# Between the two, nearer to the tractor.
		await _place(farm, bram + Vector2(0.0, 2.4), bram + Vector2(0.0, 4.2))
		_figure(farm, "bram").global_position = _on_ground(bram)
		if farm.verb_target().get("action") != &"get_out_in":
			return "Nearer to the tractor the prompt should be getting in, got %s." % farm.verb_target()
		await _place(farm, bram + Vector2(0.0, 1.0), bram + Vector2(0.0, 5.0))
		_figure(farm, "bram").global_position = _on_ground(bram)
		await _frames()
		if farm.verb_target().get("npc") != "bram" or not farm.walker_caption().contains(FarmWalkers.GET_IN_CAPTION):
			return "Beside Bram the hint line should still name getting in, got '%s'." % farm.walker_caption()
		await _press(&"get_out_in")
		return "" if not CoopWalkers.on_foot() and walkers != null else "The get-in key should still get in beside Bram.")


func test_the_errand_and_a_nearer_pump_come_before_a_person() -> String:
	return await _on_farm(7.0, func(farm: Node) -> String:
		var pump: Vector2 = Vector2(FarmFuel.PUMP_SPOT.x, FarmFuel.PUMP_SPOT.z)
		var far: Vector2 = pump + Vector2(0.0, 30.0)
		var bram: Node3D = _figure(farm, "bram")
		for row: Array in [[1.0, 2.0, FarmPumpUI.VERB], [4.0, 1.0, NpcTalk.verb("bram")]]:
			var me: Vector2 = pump + Vector2(row[0], 0.0)
			await _place(farm, me, far)
			bram.global_position = _on_ground(me + Vector2(row[1], 0.0))
			if farm.verb_target().get("verb") != row[2]:
				return "%s m from the pump and %s m from Bram the prompt should be '%s', got %s." % [row[0], row[1], row[2], farm.verb_target()]
		var here: Vector2 = pump + Vector2(0.0, 20.0)
		await _place(farm, here, here + Vector2(4.0, 0.0))
		bram.global_position = _on_ground(here + Vector2(0.0, 1.0))
		GameState.tractor_job = GameState.TRACTOR_JOB_FIT
		var fit: Dictionary = farm.verb_target()
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		return "" if str(fit.get("verb", "")).begins_with("Fit the") else "On the errand E should fit the part, got %s." % fit)


# --- 2. A friend's name ---------------------------------------------------------------------

func _named(gs: Node, player: String, name: String) -> void:
	gs.player_loadouts[player] = { "name": name, "parts": {}, "gear": [] }


func test_a_calibration_names_the_friend_who_did_it() -> String:
	return await _in_scene(DomeScene, 11.0, func(dome: Node) -> String:
		var bench: CalBenchUI = dome.get(&"_bench_ui")
		CoopSession.players.assign([HOST, FRIEND])
		var record: Dictionary = GameState.calibrate(GameState.HYGROMETER_ID, FRIEND, false)
		if record.get("performed_by", "") != FRIEND:
			return "Setup: the record should be the friend's, got %s." % record
		GameState.player_loadouts.erase(FRIEND)
		var said: PackedStringArray = [bench._last_record_text(GameState.HYGROMETER_ID)]
		_named(GameState, FRIEND, "Ada %s")
		said.append(bench._last_record_text(GameState.HYGROMETER_ID))
		CoopSession.players.assign([HOST])  # gone home: the farm still knows the name
		said.append(bench._last_record_text(GameState.HYGROMETER_ID))
		GameState.local_player_id = FRIEND  # on the friend's own screen
		said.append(bench._last_record_text(GameState.HYGROMETER_ID))
		for row: Array in [[0, " by PLAYER 2,"], [1, " by Ada %s,"], [2, " by Ada %s,"], [3, " by You,"]]:
			if not said[row[0]].contains(row[1]):
				return "Look %d should say '%s', got '%s'." % [row[0], row[1], said[row[0]]]
		return "" if GameState.performer_name("Manager") == "Manager" and GameState.performer_name("TR-1") == "TR-1" \
			else "The manager and the robots keep their names.")


func _rescue_lines(who: String, players: Array[String], names: Dictionary) -> String:
	var held: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.assign(players)
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.credits = 500
	gs.crystal_ore = 7
	for player: String in names:
		_named(gs, player, names[player])
	gs.rescue_from_tunnels(who)
	var said: String = "%s\n%s" % [gs.phone_log[-1], gs._rescue_notes[0]]
	gs.free()
	CoopSession.players.assign(held)
	return said


func test_a_rescue_names_the_player_everyone_knows() -> String:
	var names: Dictionary = { HOST: "Ryan", FRIEND: "Ada" }
	# Who, the players here, the names picked, and what both lines should call them.
	for row: Array in [[FRIEND, [HOST, FRIEND], names, "Ada", "Ada"], [FRIEND, [HOST, FRIEND], {}, "PLAYER 2", "PLAYER 2"],
			[FRIEND, [HOST], names, "Ada", "Ada"], [HOST, [HOST, FRIEND], names, "Ryan", "Ryan"], [HOST, [HOST, FRIEND], {}, "PLAYER 1", "PLAYER 1"],
			[HOST, [], names, "you", "You"]]:
		var players: Array[String] = []
		players.assign(row[1])
		var said: String = _rescue_lines(row[0], players, row[2])
		if not said.contains("carried %s out" % row[3]) or not said.contains("fee for %s:" % row[4]) or said.contains("player_"):
			return "%s with %s here: got '%s'." % [row[0], players, said]
	return ""


# --- 3. The climate the display hides -------------------------------------------------------

## Off by `error`; the display shows it, or a bad standard hid it.
func _off(id: String, error: float, shown: bool) -> void:
	var sensor: DriftingSensor = GameState.get_sensor(id)
	sensor.error = error
	sensor.reference_offset = 0.0 if shown else sensor.error  # the error may have been clamped


## Runs `body` in a dome with a true climate, both instruments in service and a few spiders.
func _in_dome(body: Callable) -> String:
	return await _in_scene(DomeScene, 11.0, func(dome: Node) -> String:
		GameState.tagged_instruments.clear()
		GameState.enclosures.clear()
		GameState.last_molts.clear()
		GameState.molt_stage = GameState.MoltStage.ACTIVE
		GameState.molt_progress = 0.0
		for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
			GameState.owned_standards[GameState.get_sensor(id).calibrated_by] = 0
			_off(id, 0.0, true)
		for id: String in [SENTINEL, SPINNER, RIME]:
			GameState.catch_species(id)
		await _frames(1)
		# Drift alone never takes the thermometer past the Sentinel's 3 °C; these tests may.
		var thermometer: DriftingSensor = GameState.get_sensor(GameState.THERMOMETER_ID)
		var most: float = thermometer.max_error
		thermometer.max_error = INF
		var out: Variant = await body.call(dome)
		thermometer.error = 0.0
		thermometer.max_error = most
		return out if out is String else "The test stopped early.")


## The first part of what the tank's line says ("" is the main tank).
func _line(tank: String) -> String:
	var text: String = GameState.molt_text() if tank == "" else GameState.enclosure_text(tank)
	return text.split("\n")[0].split(". ")[0]


func test_a_paused_molt_names_only_what_the_display_shows() -> String:
	return await _in_dome(func(_dome: Node) -> String:
		var hygro: String = GameState.HYGROMETER_ID
		var thermo: String = GameState.THERMOMETER_ID
		for tank: String in ["", SENTINEL]:
			for side: float in [1.0, -1.0]:
				# The hygrometer's error and whether it shows, the same for the thermometer, the words.
				for row: Array in [[0.0, true, 0.0, true, "WEBBING  0 %"], [9.0, true, 0.0, true, HUMID], [9.0, false, 0.0, true, VAGUE],
						[0.0, true, 4.0, true, "WEBBING PAUSED: temperature out of range"], [0.0, true, 4.0, false, VAGUE],
						[9.0, true, 4.0, true, "WEBBING PAUSED: temperature and humidity out of range"],
						[9.0, true, 4.0, false, HUMID], [9.0, false, 4.0, false, VAGUE]]:
					_off(hygro, side * float(row[0]), row[1])
					_off(thermo, side * float(row[2]), row[3])
					if _line(tank) != row[4]:
						return "Tank '%s', %s: expected '%s', got '%s'." % [tank, row, row[4], _line(tank)]
			# The display is wrong the other way: out on the screen, true in the tank.
			_off(thermo, 0.0, true)
			_off(hygro, 0.0, true)
			GameState.hygrometer.reference_offset = 9.0
			if _line(tank) != "WEBBING  0 %":
				return "Tank '%s': a wrong alarm holds nothing, got '%s'." % [tank, _line(tank)]
			# One reads out but is true, the other is out but hidden: neither may be named.
			_off(thermo, 4.0, false)
			if _line(tank) != VAGUE:
				return "Tank '%s': a wrong alarm must not take the blame, got '%s'." % [tank, _line(tank)]
			_off(thermo, 0.0, true)
		# A caught spider goes by its own tolerance on the display too: 3 % is out for the Silk-Spinner.
		_off(hygro, 3.0, true)
		if _line(SPINNER) != HUMID or _line("") != "WEBBING  0 %":
			return "The Silk-Spinner's own limit counts: '%s'." % _line(SPINNER)
		# The words alone change: the molt still stops for the true climate.
		_off(hygro, 9.0, false)
		GameState._tick_molt(1.0)
		if GameState.molt_progress != 0.0 or GameState.enclosures[SENTINEL]["molt_progress"] != 0.0 or not GameState.is_molt_paused():
			return "A hidden fault must still hold the molt."
		if GameState.molt_pause_reason() != "humidity out of range":
			return "The rules still know the cause."
		return "")


func test_a_tag_and_a_value_not_set_keep_their_own_words() -> String:
	return await _in_dome(func(_dome: Node) -> String:
		for shown: bool in [true, false]:
			_off(GameState.HYGROMETER_ID, 9.0, shown)
			GameState.set_tag_out(GameState.HYGROMETER_ID, true)
			var tag: String = "WEBBING PAUSED: " + GameState.climate_tag_reason()
			var got: Array[String] = [_line(""), _line(SENTINEL)]
			GameState.set_tag_out(GameState.HYGROMETER_ID, false)
			if tag == "WEBBING PAUSED: " or got != [tag, tag]:
				return "Tagged, both tanks should say '%s', got %s." % [tag, got]
		Unset.add()
		GameState.enclosures[Unset.ID] = GameState.enclosures[SENTINEL].duplicate()
		var unset: String = _line(Unset.ID)
		GameState.enclosures.erase(Unset.ID)
		Unset.remove()
		return "" if unset.ends_with("not set") else "A value not set is said so, got '%s'." % unset)


func test_a_guest_reads_the_hosts_words() -> String:
	return await _in_dome(func(_dome: Node) -> String:
		for shown: bool in [true, false]:
			_off(GameState.HYGROMETER_ID, 9.0, shown)
			var sent: Dictionary = GameState.sensors_to_dict()
			var host: Array[String] = [_line(""), _line(SENTINEL)]
			_off(GameState.HYGROMETER_ID, 0.0, true)
			GameState.sensors_from_dict(sent)
			FarmCommands.guest = true
			var guest: Array[String] = [_line(""), _line(SENTINEL)]
			FarmCommands.guest = false
			var want: String = HUMID if shown else VAGUE
			if host != [want, want] or guest != host:
				return "Shown %s: the host reads %s, a guest %s." % [shown, host, guest]
		return "")


func test_the_toast_and_the_chiller_lamp_keep_the_secret() -> String:
	return await _in_dome(func(dome: Node) -> String:
		var lamp := LabStatusLamp.new()
		lamp.model_path = "res://assets/voxels/dome_hvac_chiller.glb"
		dome.add_child(lamp)
		for row: Array in [[true, "Webbing still paused: humidity out of range."], [false, "Webbing still paused: she isn't settled."]]:
			_off(GameState.HYGROMETER_ID, 9.0, row[0])
			dome._toast_left = 0.0
			dome._on_calibration_recorded({ "instrument_id": GameState.THERMOMETER_ID, "as_found_in_tolerance": false })
			if not str(dome._toast_text).ends_with(row[1]):
				return "The toast should end '%s', got '%s'." % [row[1], dome._toast_text]
			lamp.refresh()
			if lamp.is_good() == row[0]:
				return "With the display %s the chiller's lamp must agree with it." % ("out" if row[0] else "in")
		return "")


func test_lin_refuses_the_crate_without_naming_a_hidden_fault() -> String:
	return await _in_dome(func(_dome: Node) -> String:
		GameState.larder_state["crate"] = "none"
		GameState.quest_state[GameState.QUEST_LARDER] = { "steps_done": [], "counts": {}, "done": false }
		GameState._set_place(HOST, ZonePresence.FARM, 0)
		for i: int in GameState.LARDER_COLONY_SIZE:
			GameState._add_spool(GameState.LARDER_SPECIES, false)
		if not GameState.larder_crate_open():
			return "Setup: Odalys should have asked for a colony."
		_off(GameState.HYGROMETER_ID, 5.0, true)
		var shown: String = GameState.larder_crate(HOST)
		_off(GameState.HYGROMETER_ID, 5.0, false)
		var hidden: String = GameState.larder_crate(HOST)
		if not shown.ends_with("climate band: humidity out of range."):
			return "A fault on the display is named, got '%s'." % shown
		if not hidden.contains("isn't settled") or hidden.contains("climate") or hidden.contains("humidity"):
			return "A hidden fault is not named, got '%s'." % hidden
		return "" if GameState.larder_state["crate"] == "none" else "Neither may seal the crate.")


# --- 4. One spider to a tank ----------------------------------------------------------------

func test_every_tank_shows_one_spider() -> String:
	return await _in_dome(func(dome: Node) -> String:
		var tanks: int = 0
		for node: Node in dome.get_children():
			var tank := node as Terrarium
			if tank == null or tank.tarantula == null:
				continue
			if tank.species_id != "" and not GameState.is_caught(tank.species_id):
				GameState.catch_species(tank.species_id)
			await _frames(1)
			tanks += 1
			var seen: PackedStringArray = []
			for child: Node in tank.tarantula.get_children():
				if child is Node3D and (child as Node3D).is_visible_in_tree() and (child is ModelSlot or child is TarantulaRig or child is PlushSpider or child.name == &"RareSpider"):
					seen.append(child.name)
			if seen.size() != 1:
				return "%s should show one spider, shows %s." % [tank.name, seen]
			if RareSpiderLook.has_look(tank.species_id) != (seen[0] == "RareSpider"):
				return "%s shows the wrong one: %s." % [tank.name, seen]
		return "" if tanks >= 6 else "Only %d tanks looked at." % tanks)
