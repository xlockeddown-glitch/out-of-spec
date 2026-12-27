extends RefCounted
## The Spiders Notice First: a tank's light shows what the instruments read, its spider how the
## climate is. Nothing else on the dome's screen may give a hidden error away.

const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")
const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const SENTINEL: String = "cobalt_sentinel"
const KNEE: String = "terracotta_knee"
const WEAVER: String = "crystal_weaver"
const SPINNER: String = "orbital_silk_spinner"
const VENT: String = "basalt_thermal_vent"
const Unset: GDScript = preload("res://tests/helpers/unset_species.gd")
const SETTINGS_PATH: String = "user://test_spider_mood.cfg"
const TEAL: Color = Color("#38E1C6")
const RED: Color = Color("#FF5A5F")


## Runs `body` with a dome over a farm whose climate is true, then puts the farm back.
func _dome(body: Callable, caught: Array[String] = [SENTINEL]) -> String:
	var kept: Dictionary = SaveGame.snapshot()
	var guest: bool = FarmCommands.guest
	var blocked: bool = RoverController.input_blocked
	var settings: String = GameSettings.path
	GameSettings.path = SETTINGS_PATH
	FarmCommands.guest = false
	RoverController.input_blocked = false
	GameState.tagged_instruments.clear()
	GameState.enclosures.clear()
	GameState.last_molts.clear()
	GameState.substrate_stock.clear()
	GameState.action_counts.clear()
	GameState.molt_stage = GameState.MoltStage.ACTIVE
	GameState.molt_progress = 0.0
	GameState.exuvia_until_day = 0
	for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
		GameState.owned_standards[GameState.get_sensor(id).calibrated_by] = 0
		_hidden(id, 0.0)
	for id: String in caught:
		GameState.catch_species(id)
	var dome: Node = DOME.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(dome)
	_settle(dome)
	var out: Variant = await body.call(dome)
	dome.free()
	RoverController.input_blocked = blocked
	FarmCommands.guest = guest
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	GameSettings.path = settings
	var back: String = SaveGame.restore(kept)
	var problem: String = out if out is String else "The test stopped early."
	return problem if problem != "" else back


## Off by `error`, and a bad standard hid it: the display reads the ideal.
func _hidden(id: String, error: float) -> void:
	GameState.get_sensor(id).reference_offset = error
	GameState.get_sensor(id).error = error


## Off by `error`, and the display shows it.
func _shown(id: String, error: float) -> void:
	GameState.get_sensor(id).reference_offset = 0.0
	GameState.get_sensor(id).error = error


func _tanks(dome: Node) -> Array[Terrarium]:
	var out: Array[Terrarium] = []
	for tank: Terrarium in dome._moody_tanks:
		out.append(tank)
	return out


func _name(tank: Terrarium) -> String:
	var species: Dictionary = GameState.get_dome_species() if tank.species_id == "" \
		else DataManager.get_record(GameState.SPECIES_TABLE, StringName(tank.species_id))
	return str(species["common_name"])


## Long enough for every spider to have turned.
func _settle(dome: Node) -> void:
	for tank: Terrarium in _tanks(dome):
		tank._process(10.0)
		tank._process(10.0)


## Degrees between where the spider looks and the back wall.
func _off_the_wall(tank: Terrarium) -> float:
	var ahead: Vector3 = tank._model.global_basis * Vector3.FORWARD
	return rad_to_deg(Vector2(ahead.x, ahead.z).angle_to(Vector2(0.0, -1.0)))


# --- The rule --------------------------------------------------------------------

func test_the_true_error_makes_a_sulk_whatever_the_display_says() -> String:
	return await _dome(func(_dome_node: Node) -> String:
		var hygro: String = GameState.HYGROMETER_ID
		var thermo: String = GameState.THERMOMETER_ID
		# Tank, instrument, error, does it sulk: the main tank goes by the MPE, a caught one by its species.
		for row: Array in [["", hygro, 5.0, false], ["", hygro, 5.01, true], ["", hygro, -5.01, true],
				["", thermo, 0.5, false], ["", thermo, -0.51, true],
				[SENTINEL, hygro, 8.0, false], [SENTINEL, hygro, -8.1, true], [SENTINEL, thermo, 0.51, false],
				[SPINNER, hygro, 2.1, true], [SPINNER, thermo, 0.8, false], [SPINNER, thermo, 0.81, true],
				[VENT, hygro, 1.5, false], [VENT, hygro, -1.6, true], [VENT, thermo, 0.4, false], [VENT, thermo, 0.41, true],
				[Unset.ID, hygro, 9.0, false]]:
			_hidden(hygro, 0.0)
			_hidden(thermo, 0.0)
			for bad_standard: bool in [true, false]:
				if bad_standard:
					_hidden(row[1], row[2])
				else:
					_shown(row[1], row[2])
				Unset.add()
				var out: bool = SpiderMood.climate_out(row[0])
				Unset.remove()
				if out != row[3]:
					return "%s with %s off by %s, hidden %s: expected sulk %s." % [row[0], row[1], row[2], bad_standard, row[3]]
				# Wherever the data sets the limits, a sulk is just what holds the molt.
				var held: bool = GameState.is_molt_paused() if row[0] == "" else GameState.enclosure_pause_reason(row[0]) != ""
				if row[0] != Unset.ID and held != row[3]:
					return "%s: the sulk and the molt disagree." % [row]
		_hidden(hygro, 0.0)
		GameState.owned_standards.erase(GameState.get_sensor(thermo).calibrated_by)
		_hidden(thermo, 1.4)
		return "" if not SpiderMood.climate_out("") and SpiderMood.limits("").size() == 1 else "A thermometer not in service counted.")


func test_the_mood_goes_by_the_limit_and_never_by_what_was_seen_before() -> String:
	return await _dome(func(_dome_node: Node) -> String:
		var host := SpiderMood.new("")
		for error: float in [4.9, 5.1, 4.9, 5.1, 4.6, 4.4]:
			_hidden(GameState.HYGROMETER_ID, error)
			host.update()
			var just_joined := SpiderMood.new("")
			just_joined.update()
			if host.sulking != (error > 5.0) or just_joined.sulking != host.sulking:
				return "At an error of %.1f the host sees %s and a guest who has just joined %s." % [error, host.sulking, just_joined.sulking]
		return "")


# --- The tanks ---------------------------------------------------------------------

func test_a_hidden_error_leaves_the_light_calm_and_the_spider_sulking() -> String:
	return await _dome(func(dome: Node) -> String:
		var homes: Dictionary[Terrarium, Vector3] = {}
		for tank: Terrarium in [dome.get_node("Terrarium"), dome._sentinel_tank, dome._terracotta_tank]:
			homes[tank] = tank.tarantula.position
			if tank.is_sulking() or absf(_off_the_wall(tank)) < 120.0 or tank.tarantula.scale != Vector3.ONE:
				return "%s: content, it should face the room, %d degrees off the wall." % [tank.name, _off_the_wall(tank)]
		for side: float in [1.0, -1.0]:
			_hidden(GameState.HYGROMETER_ID, 9.0 * side)
			_settle(dome)
			for tank: Terrarium in homes:
				if not tank._led_mat.albedo_color.is_equal_approx(TEAL) or tank.heat_lamp.light_color != Terrarium.LAMP_WARM:
					return "%s: the light or the lamp gave the error away." % tank.name
				if not tank.is_sulking() or absf(_off_the_wall(tank)) > 50.0:
					return "%s: it should face the wall, %d degrees off it." % [tank.name, _off_the_wall(tank)]
				if tank.tarantula.position.distance_to(tank._corner) > 0.001 or tank.tarantula.scale.y > 0.65:
					return "%s: it should sit low in the corner." % tank.name
		for child: Node in dome._sentinel_tank.tarantula.get_children():
			if child is TarantulaRig and (child as TarantulaRig).idles:
				return "A sulking spider still looks around."
		return "", [SENTINEL, KNEE])


## A sulk that starts while she is at her dish must not leave her stiff afterwards.
func test_a_plush_one_breathes_again_after_a_sulk_at_her_dish() -> String:
	return await _dome(func(dome: Node) -> String:
		var main: Terrarium = dome.get_node("Terrarium")
		var dish: SpiderDish = main.get_node_or_null("SpiderDish")
		var her: PlushSpider = main._model as PlushSpider
		if dish == null or her == null or dish._body != her:
			return "The main tank has no plush spider at a dish."
		her._alive = true
		her._look_left = 1.0e6
		dish._by_dish = true
		dish._dish_way = 1.0
		dish._move_her(0.0)
		if not her.drinking:
			return "She is not at her dish."
		_hidden(GameState.HYGROMETER_ID, 9.0)
		_settle(dome)
		dish._move_her(100.0)
		if not main.is_sulking() or her.sulk != 1.0 or her.drinking:
			return "She should have left her dish to sulk."
		dish._by_dish = false
		_hidden(GameState.HYGROMETER_ID, 0.0)
		_settle(dome)
		dish._move_her(0.1)
		if main.is_sulking() or her.sulk != 0.0:
			return "With the climate right she should be content."
		her._process(0.05)
		var then: Array[Transform3D] = []
		for bone: int in her.bones().get_bone_count():
			then.append(her.bones().get_bone_pose(bone))
		for step: int in 8:
			her._process(0.05)
		for bone: int in her.bones().get_bone_count():
			if not then[bone].is_equal_approx(her.bones().get_bone_pose(bone)):
				return ""
		return "After a sulk at her dish she stays stiff.")


func test_a_shown_error_turns_the_light_red_and_a_wrong_alarm_leaves_her_content() -> String:
	return await _dome(func(dome: Node) -> String:
		for tank: Terrarium in [dome.get_node("Terrarium"), dome._sentinel_tank]:
			# Really out, and read as out: both show it.
			_shown(GameState.HYGROMETER_ID, 9.0)
			_settle(dome)
			if not tank._led_mat.albedo_color.is_equal_approx(RED) or tank.heat_lamp.light_color != Terrarium.LAMP_HARSH or not tank.is_sulking():
				return "%s: out, and read as out, the light and the spider must both say so." % tank.name
			# True, but read as out.
			GameState.hygrometer.error = 0.0
			GameState.hygrometer.reference_offset = 9.0
			_settle(dome)
			if not tank._led_mat.albedo_color.is_equal_approx(RED) or tank.is_sulking():
				return "%s: a wrong alarm belongs to the light alone." % tank.name
		# The thermometer reads out: the main tank's light shows that too.
		_hidden(GameState.HYGROMETER_ID, 0.0)
		_shown(GameState.THERMOMETER_ID, 0.6)
		_settle(dome)
		return "" if (dome.get_node("Terrarium") as Terrarium)._led_mat.albedo_color.is_equal_approx(RED) \
			else "The main tank's light leaves the thermometer out.")


func test_a_tag_keeps_the_light_gray_and_says_nothing_of_the_reading() -> String:
	return await _dome(func(dome: Node) -> String:
		for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
			var problem: String = GameState.set_tag_out(id, true)
			if problem != "":
				return problem
			for tank: Terrarium in [dome.get_node("Terrarium"), dome._sentinel_tank]:
				for error: float in [0.0, 9.0]:
					for bad_standard: bool in [true, false]:
						if bad_standard:
							_hidden(GameState.HYGROMETER_ID, error)
						else:
							_shown(GameState.HYGROMETER_ID, error)
						for at: float in [0.0, 0.3]:  # in both halves of a blink
							tank._time = at
							tank._process(0.0)
							if tank._led_mat.albedo_color != Color.DIM_GRAY or tank._led_mat.emission != Color.DIM_GRAY \
									or tank.heat_lamp.light_color != Terrarium.LAMP_HARSH:
								return "%s, %s tagged, off by %s: the light must stay a steady gray." % [tank.name, id, error]
						# The tag stops the reading, not the weather.
						if tank.is_sulking() != (error > 0.0):
							return "%s: the tag changed the spider's mood." % tank.name
				if not tank.mood_text().ends_with(SpiderMood.DISPLAY_TAGGED):
					return "A look with the tag up says '%s'." % tank.mood_text()
			GameState.set_tag_out(id, false)
			_hidden(GameState.HYGROMETER_ID, 0.0)
		return "")


func test_a_calibration_cheers_them_up_the_same_day() -> String:
	return await _dome(func(dome: Node) -> String:
		var main: Terrarium = dome.get_node("Terrarium")
		var home: Transform3D = main.tarantula.transform
		_hidden(GameState.HYGROMETER_ID, 9.0)
		_settle(dome)
		var told: Array[bool] = []
		main.sulk_changed.connect(func(on: bool) -> void: told.append(on))
		var standard: DriftingSensor = GameState.get_sensor(GameState.hygrometer.calibrated_by)
		standard.error = 0.0
		var day: int = GameClock.get_day_index()
		GameState.calibrate(GameState.HYGROMETER_ID)
		if absf(GameState.hygrometer.error) > 0.5:
			return "The calibration did not take: %s" % GameState.hygrometer.error
		main._process(0.1)
		if main.is_sulking() or told != [false] or main._hop_left <= 0.0 or main._sulk <= 0.0:
			return "She should turn back at once, with a hop."
		_settle(dome)
		if not main.tarantula.transform.is_equal_approx(home) or dome._sentinel_tank.is_sulking():
			return "They should be back as they were."
		return "" if GameClock.get_day_index() == day else "It took more than a day.")


## The silk's progress is no reason to stop sulking; her molt is (Molts).
func test_empty_and_molting_tanks_show_no_sulk() -> String:
	return await _dome(func(dome: Node) -> String:
		var main: Terrarium = dome.get_node("Terrarium")
		var id: String = String(GameState.dome_species_id)
		_hidden(GameState.HYGROMETER_ID, 12.0)
		_settle(dome)
		if dome._sentinel_tank.is_sulking() or dome._sentinel_tank.mood_text() != "" or not main.is_sulking():
			return "Only the main spider is here to sulk."
		for progress: float in [0.9, 1.0]:
			GameState.molt_progress = progress
			GameState.molt_stage = GameState._molt_stage_at(progress)
			GameState.molt_changed.emit(progress, GameState.molt_stage)
			_settle(dome)
			if not main.is_sulking() or main.mood_text() == "" or not main.tarantula.visible or main.exuvia.visible:
				return "With %.0f %% of her web spun she should sulk on, in sight and with no husk." % (progress * 100.0)
		for ago: float in [Molts.length(id) - 1.0, Molts.length(id) - 0.01, 0.1]:
			GameState.last_molts[id] = GameClock.elapsed_days - ago
			_settle(dome)
			if main.is_sulking() or main.mood_text() != "" or main._sulk != 0.0 or not main.tarantula.visible:
				return "%.2f d after a molt she has other things to do than sulk." % ago
		GameState.last_molts[id] = GameClock.elapsed_days - 3.0
		main._process(1.0)
		return "" if main.is_sulking() else "Hard again, she should start to sulk again.", [])


func test_a_spider_away_in_the_pairing_tank_leaves_no_sulk_behind() -> String:
	return await _dome(func(dome: Node) -> String:
		var main: Terrarium = dome.get_node("Terrarium")
		_hidden(GameState.HYGROMETER_ID, 12.0)
		_settle(dome)
		if not main.is_sulking():
			return "At home she sulks."
		var id: String = main.species_id if main.species_id != "" else String(GameState.dome_species_id)
		GameState.pairing_state["parents"] = [id, "cobalt_sentinel"]
		var away: bool = not main.is_sulking() and main.mood_text() == ""
		GameState.pairing_state["parents"] = []
		if not away:
			return "Her empty tank must not say she is facing the wall."
		return "" if main.is_sulking() else "Home again, the climate is still wrong.", [])


func test_reduced_effects_go_straight_to_the_pose_with_no_hop() -> String:
	return await _dome(func(dome: Node) -> String:
		var main: Terrarium = dome.get_node("Terrarium")
		_hidden(GameState.HYGROMETER_ID, 9.0)
		main._process(0.1)
		if main._sulk <= 0.0 or main._sulk >= 1.0:
			return "She should turn over some frames."
		GameSettings.set_reduced_effects(true)
		main._process(0.001)
		if main._sulk != 1.0:
			return "Reduced effects should hold the pose at once."
		_hidden(GameState.HYGROMETER_ID, 0.0)
		main._process(0.001)
		return "" if main._sulk == 0.0 and main._hop_left == 0.0 and main.tarantula.position == main._home \
			else "Reduced effects should have no hop.")


# --- What the screen says ------------------------------------------------------------

func test_a_look_never_names_the_instrument_the_amount_or_the_way() -> String:
	var tell := RegEx.create_from_string("(?i)[0-9%°]|humid|hygro|thermo|temper|damp|wet|dry|water|warm|hot|cold|cool|high|low\\b|too ")
	return await _dome(func(dome: Node) -> String:
		var main: Terrarium = dome.get_node("Terrarium")
		if main.mood_text() != "":
			return "A content spider has nothing to say."
		for species: Dictionary in DataManager.get_records(GameState.SPECIES_TABLE):
			var says: String = SpiderMood.sulk_of(str(species["id"]))["says"]
			if tell.search(says) != null:
				return "'%s' tells too much." % says
		var heard: Array[String] = []
		for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
			for side: float in [1.0, -1.0]:
				_hidden(id, side * GameState.get_sensor(id).mpe * 1.4)
				_settle(dome)
				heard.append(main.mood_text())
				_hidden(id, 0.0)
				_settle(dome)
		if heard[0] != "She's facing the wall. The display says she's fine." or heard.count(heard[0]) != 4:
			return "The words differ by cause: %s" % [heard]
		_shown(GameState.HYGROMETER_ID, 7.0)
		_settle(dome)
		if not main.mood_text().ends_with(SpiderMood.DISPLAY_OUT):
			return "The display reads out too: '%s'" % main.mood_text()
		GameState.hygrometer.reference_offset = 2.5  # reads 4.5, in the guard band
		return "" if main.mood_text().ends_with(SpiderMood.DISPLAY_EDGE) else "In the guard band: '%s'" % main.mood_text())


func test_a_click_adds_the_look_to_the_toast_or_the_bed_panel() -> String:
	return await _dome(func(dome: Node) -> String:
		GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
		var clicks: Dictionary = dome._moody_tanks
		for tank: Terrarium in clicks:
			clicks[tank].activate()
			if tank.mood_text() != "" or dome._toast_text.contains("The display"):
				return "%s: a content spider was said to sulk." % tank.name
		_hidden(GameState.HYGROMETER_ID, 9.0)
		_settle(dome)
		for tank: Terrarium in [dome.get_node("Terrarium"), dome._sentinel_tank, dome._terracotta_tank]:
			dome._toast_left = 0.0
			clicks[tank].activate()
			var card: String = dome._toast_text
			if tank.mood_text() == "" or card.count(tank.mood_text()) != 1 or card.count(_name(tank)) != 1 or card.length() > GameState.CARD_MAX:
				return "%s: the click says '%s'." % [tank.name, card]
		_shown(GameState.HYGROMETER_ID, 30.0)
		_settle(dome)
		for tank: Terrarium in [dome.get_node("Terrarium"), dome._sentinel_tank, dome._terracotta_tank]:
			dome._toast_left = 0.0
			clicks[tank].activate()
			var card: String = dome._toast_text
			if not card.begins_with("WEBBING PAUSED") or card.count(_name(tank)) != 1 or card.length() > GameState.CARD_MAX:
				return "%s: the warning comes first: '%s'." % [tank.name, card]
		_hidden(GameState.HYGROMETER_ID, 9.0)
		_settle(dome)
		GameState.substrate_stock = { "frontier_moss": 1 }
		clicks[dome._sentinel_tank].activate()
		var panel: SubstratePanel = dome._substrates
		var shown: String = panel._status.text
		if not panel.visible or shown.count(dome._sentinel_tank.mood_text()) != 1:
			return "The bed panel says '%s'." % shown
		panel.close()
		return "", [SENTINEL, KNEE])


## The heart of the piece: with the error hidden, only the spider and the molt may differ.
func test_nothing_else_on_the_dome_screen_gives_a_hidden_error_away() -> String:
	return await _dome(func(dome: Node) -> String:
		# Lin has called before: her line is the spiders' hint, not another one.
		GameState._count_quest_action(GameState.local_player_id, dome.TWO_SULKING_COUNT)
		var before: Dictionary = _screen(dome)
		_hidden(GameState.HYGROMETER_ID, 9.0)
		_hidden(GameState.THERMOMETER_ID, 1.4)
		_settle(dome)
		var after: Dictionary = _screen(dome)
		if before.size() < 20 or before.size() != after.size():
			return "Read %d things, then %d." % [before.size(), after.size()]
		var changed: Array = before.keys().filter(func(key: String) -> bool: return before[key] != after[key])
		if changed != ["UI/%s" % dome.get_node("UI").get_path_to(dome._molt_label)]:
			return "These gave it away: %s" % [changed]
		# The same look does see an error that is read.
		_shown(GameState.HYGROMETER_ID, 9.0)
		_settle(dome)
		var read: Dictionary = _screen(dome)
		return "" if before.keys().any(func(key: String) -> bool: return key.contains("HeatLamp") and before[key] != read[key]) \
			else "The check itself is blind.", [SENTINEL, KNEE, WEAVER, SPINNER])


## Every label in sight, every lamp's color and every tank's light, by path.
func _screen(dome: Node) -> Dictionary:
	dome._refresh_status()
	var out: Dictionary = {}
	for node: Node in dome.find_children("*", "", true, false):
		if node is Label and (node as Label).is_visible_in_tree():
			out[str(dome.get_path_to(node))] = (node as Label).text
		elif node is Label3D and (node as Label3D).is_visible_in_tree():
			out[str(dome.get_path_to(node))] = (node as Label3D).text
		elif node is Light3D:
			out[str(dome.get_path_to(node))] = (node as Light3D).light_color
		elif node is Terrarium:
			out[str(dome.get_path_to(node)) + ":led"] = (node as Terrarium)._led_mat.albedo_color
	return out


func test_lin_calls_once_when_a_second_spider_sulks() -> String:
	return await _dome(func(dome: Node) -> String:
		var line: String = "LIN: " + str(DataManager.get_value(&"dialogue_dispatches", "npcs/lin/two_sulking", ""))
		if line.length() < 20:
			return "Lin's line is missing."
		GameState.phone_log.clear()
		_hidden(GameState.HYGROMETER_ID, 7.0)  # the Curlyhair alone
		_settle(dome)
		if line in GameState.phone_log:
			return "One spider is only a mood."
		FarmCommands.guest = true
		_hidden(GameState.HYGROMETER_ID, 9.0)
		_settle(dome)
		if line in GameState.phone_log or GameState.action_count(dome.TWO_SULKING_COUNT) != 0:
			return "The host's phone is not a guest's to write on."
		_hidden(GameState.HYGROMETER_ID, 0.0)
		_settle(dome)
		FarmCommands.guest = false
		for i: int in 2:
			_hidden(GameState.HYGROMETER_ID, 9.0)
			_settle(dome)
			_hidden(GameState.HYGROMETER_ID, 0.0)
			_settle(dome)
		if GameState.phone_log.count(line) != 1:
			return "Lin called %d times." % GameState.phone_log.count(line)
		# It is in the save, with the other counts.
		var saved: Dictionary = GameState.farm_to_dict()
		return "" if saved["action_counts"][GameState.local_player_id].has(dome.TWO_SULKING_COUNT) else "A reload would make her call again.")


func test_a_guest_has_what_the_mood_needs() -> String:
	var elapsed: float = GameClock.elapsed_days
	var host: Farm = Farm.new()
	var copy: Farm = Farm.new()
	var problem: String = ""
	for farm: Farm in [host, copy]:
		farm.build_registry()
		farm.set_world_seed(5)
	for id: String in [host.HYGROMETER_ID, host.THERMOMETER_ID]:
		host.get_sensor(id).reference_offset = 0.3
		host.get_sensor(id).error = 0.4
	var guest: bool = FarmCommands.guest
	var state: PackedByteArray = FarmSync.capture(host)
	FarmCommands.guest = true
	problem = FarmSync.update(state, copy)
	FarmCommands.guest = guest
	for id: String in [host.HYGROMETER_ID, host.THERMOMETER_ID]:
		if problem == "" and not (is_equal_approx(copy.get_sensor(id).error, 0.4) and is_equal_approx(copy.get_sensor(id).observed_error, 0.1)):
			problem = "%s: a guest has error %s, observed %s." % [id, copy.get_sensor(id).error, copy.get_sensor(id).observed_error]
	host.free()
	copy.free()
	GameClock.elapsed_days = elapsed
	return problem
