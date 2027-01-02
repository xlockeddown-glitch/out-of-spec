extends RefCounted
## The small wrongs of the fifth playtest that every player met: what a screen says is what happens.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const Closeup := preload("res://tests/test_tank_closeup.gd")
const LineTest := preload("res://tests/test_line_ui.gd")
const Signs := preload("res://tests/test_place_signs.gd")
const FRIEND: String = "player_2"


## What the engine itself reports, by the words given.
class EngineErrors extends Logger:
	var said: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		said.append(code + " " + rationale)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for i: int in count:
		await _tree().process_frame


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	return gs


# --- 1. "SILK READY: take it from the tank" ---------------------------------------------

func _ripen(tank: Terrarium) -> void:
	if tank.species_id == "":
		GameState.molt_progress = 1.0
		GameState.molt_stage = GameStateScript.MoltStage.MOLTED
		GameState.molt_changed.emit(1.0, GameState.molt_stage)
	else:
		GameState.enclosures[tank.species_id]["molt_progress"] = 1.0
		GameState.enclosures[tank.species_id]["molt_stage"] = int(GameStateScript.MoltStage.MOLTED)
		GameState.enclosures_changed.emit()


## Every tank: from the room the first click takes the silk and the lens stays, the next looks closer.
func test_a_click_on_a_tank_whose_silk_is_ready_takes_it_and_the_next_looks_closer() -> String:
	var t := Closeup.new()
	return await t._in_dome(func() -> String:
		var tanks: Dictionary = t._dome._moody_tanks
		if tanks.size() < 10:
			return "Setup: the dome should have its tanks, not %d." % tanks.size()
		for tank: Terrarium in tanks:
			var click: Clickable = tanks[tank]
			_ripen(tank)
			await _frames()
			if not tank.spool_pickup.enabled:
				return "Setup: %s should have its silk ready." % tank.name
			var before: int = GameState.optical_silk_spools
			click.activate()
			await _frames()
			if GameState.optical_silk_spools != before + 1 or tank.spool_pickup.enabled:
				return "%s: the click must take the silk (%d spools, %d before)." % [tank.name, GameState.optical_silk_spools, before]
			if t._look.tank_shown() != null:
				return "%s: the click that takes the silk doesn't bring the lens up." % tank.name
			click.activate()
			await t._settle()
			if GameState.optical_silk_spools != before + 1 or (t._look.tank_shown() != click and not t._look.subject_points(click).is_empty()):
				return "%s: the next click looks closer and takes nothing." % tank.name
			if t._dome._substrates.visible:
				t._dome._substrates.close()
			t._look.leave()
			await t._settle()
		return "")


## Up close too: a click on her glass takes silk that is ready, and the lens stays on her.
func test_up_close_a_click_on_her_tank_takes_the_silk_and_stays() -> String:
	var t := Closeup.new()
	return await t._in_dome(func() -> String:
		var click: Clickable = t._dome._terrarium_click
		click.activate()
		await t._settle()
		_ripen(t._dome.get_node("Terrarium"))
		await _frames()
		var spot: Vector2 = t._glass_spot(click)
		if not t._look.hint_text().contains("click her to take it"):
			return "Up close the line tells of the silk: '%s'." % t._look.hint_text()
		var before: int = GameState.optical_silk_spools
		if spot.x < 0.0 or t._look.tank_shown() != click:
			return "Setup: the lens must be at the main tank."
		await t._press(spot)
		await _frames()
		if GameState.optical_silk_spools != before + 1 or t._look.tank_shown() != click:
			return "The click takes the silk and the lens stays: %d spools, %d before." % [GameState.optical_silk_spools, before]
		await t._press(spot)
		await _frames()
		return "" if t._look.tank_shown() == null else "With no silk ready the same click steps back, as before.")


func test_the_feeder_cup_comes_before_the_silk_and_gives_the_click_back() -> String:
	var t := Closeup.new()
	return await t._in_dome(func() -> String:
		var click: Clickable = t._dome._terrarium_click
		_ripen(t._dome.get_node("Terrarium"))
		await _frames()
		var feeder: FeederBox = t._take_cup()
		var before: int = GameState.optical_silk_spools
		await _frames()
		click.activate()
		await _frames()
		if not SpiderCare.has_meal(GameState, SpiderCare.MAIN) or GameState.optical_silk_spools != before:
			return "With the cup in hand the click feeds her, and the silk waits."
		if feeder.carrying:
			feeder._on_box()
		await _frames()
		click.activate()
		await _frames()
		return "" if GameState.optical_silk_spools == before + 1 else "The cup back in its box, the click takes the silk.")


## Silk that can't be had is asked for once: the closer look is never locked behind it.
func test_a_refused_click_never_locks_the_closer_look() -> String:
	var t := Closeup.new()
	return await t._in_dome(func() -> String:
		var tank: Terrarium = t._dome.get_node("Terrarium")
		var click: Clickable = t._dome._terrarium_click
		var before: int = GameState.optical_silk_spools
		_ripen(tank)
		await _frames()
		# As on a friend's farm that is behind the host's: the spool shows, and the host has none.
		GameState.molt_stage = GameStateScript.MoltStage.ACTIVE
		tank.spool_pickup.enabled = true
		click.activate()
		await _frames()
		if GameState.optical_silk_spools != before or t._look.tank_shown() != null:
			return "The first click asks for the silk."
		if not tank.spool_pickup.enabled:
			return "Setup: the spool should still show."
		click.activate()
		await t._settle()
		return "" if t._look.tank_shown() == click else "After a no, the next click looks closer.")


func test_mouse_and_pad_are_told_that_the_click_takes_the_silk() -> String:
	var t := Closeup.new()
	return await t._in_dome(func() -> String:
		var click: Clickable = t._dome._terrarium_click
		var label: Label = t._dome.get_node("%HintLabel")
		t._dome._toast_left = 0.0
		t._dome.walk.hint_left = 0.0
		t._dome.walk.mouse = true
		click.set_hover(true)
		await _frames()
		var usual: String = label.text
		_ripen(t._dome.get_node("Terrarium"))
		await _frames()
		if not GameState.molt_text().contains("take it from the tank") or not label.text.contains("silk") or label.text == usual:
			return "With the mouse on her the line says that a click takes the silk: '%s'." % label.text
		click.set_hover(false)
		Controls.pad_present_override = true
		Controls.last_device = Controls.Device.PAD
		var pointer: DomePadPointer = t._dome.get_node("DomePadPointer")
		pointer.selected = click
		await _frames()
		if not t._dome._verb_prompt.text.contains("Take the silk") or not label.text.contains("Silk ready"):
			return "The pad's prompt names it: '%s', '%s'." % [t._dome._verb_prompt.text, label.text]
		var before: int = GameState.optical_silk_spools
		var use := InputEventAction.new()
		use.action = &"interact"
		use.pressed = true
		pointer.handle_unhandled_input(use)
		await _frames()
		if GameState.optical_silk_spools != before + 1:
			return "The pad's press takes the silk."
		t._dome._toast_left = 0.0
		await _frames()
		return "" if t._dome._verb_prompt.text.contains(click.verb) and label.text.contains(click.hint) else "Once it is taken the words are the usual ones: '%s'." % label.text)


# --- 2. A prompt over a sign with no words --------------------------------------------

## The prompt on every sign of the dome and the farm, those without words too: nothing in the log.
func test_a_prompt_on_any_sign_writes_no_engine_error() -> String:
	var log := EngineErrors.new()
	var empty: Array[int] = [0]
	OS.add_logger(log)
	var problem: String = await Signs.new()._in_each(["dome_interior", "main_farm"], 1.0, func(scene: Node, camera: Camera3D) -> String:
		var prompt := VerbPrompt.new()
		scene.add_child(prompt)
		prompt.label_camera = camera
		var on: int = 0
		for node: Node in scene.find_children("*", "Label3D", true, false):
			var sign := node as ZoomLabel
			if sign == null or not sign.is_in_group(ZoomLabel.GROUP) or camera.is_position_behind(sign.global_position):
				continue
			empty[0] += 1 if sign.text == "" else 0
			on += 1
			prompt.point_at(camera.unproject_position(sign.global_position), "Use")
			prompt.clear()
		prompt.free()
		return "" if on > 5 else "Only %d signs to point at." % on)
	OS.remove_logger(log)
	if problem != "":
		return problem
	if empty[0] == 0:
		return "Setup: no sign without words to try."
	var bad: Array[String] = log.said.filter(func(line: String) -> bool: return line.contains("Rect2"))
	return "" if bad.is_empty() else "%d engine errors, the first: %s" % [bad.size(), bad[0]]


# --- 3. A room bought ---------------------------------------------------------------

func test_a_bought_room_is_told_once_with_who_which_and_how_much() -> String:
	var gs: GameStateScript = _state()
	var heard: Array[String] = []
	gs.phone_message.connect(func(text: String) -> void: heard.append(text))
	var problem: String = ""
	for room: String in House.BOUGHT_ROOMS:
		var row: Dictionary = House.BOUGHT_ROOMS[room]
		heard.clear()
		gs.credits = int(row["price"]) - 1
		gs.buy_house_room(room, FRIEND)
		if not heard.is_empty():
			problem = "A refused buy says nothing: %s" % [heard]
			break
		gs.credits = int(row["price"])
		gs.buy_house_room(room, FRIEND)
		gs.buy_house_room(room, FRIEND)
		if heard.size() != 1 or not heard[0].contains(CoopUI.player_name(FRIEND, gs)) or not heard[0].contains(str(row["name"])) \
				or not heard[0].contains(SP811.integer(int(row["price"])) + " CR"):
			problem = "%s: one line with who, which room and what it cost, got %s" % [room, heard]
			break
	gs.free()
	return problem


# --- 4. The dome's bottom line ----------------------------------------------------------

func test_the_domes_bottom_line_rests_under_a_panel_and_speaks_for_the_house() -> String:
	var t := Closeup.new()
	# Someone who has calibrated before: a new player's line names the bench instead.
	var kept: Array[Dictionary] = GameState.cal_log.duplicate()
	GameState.cal_log.append({"instrument_id": "terrarium_hygrometer", "traceable": true, "performed_by": "You"})
	var result: String = await t._in_dome(func() -> String:
		var dome: Node = t._dome
		var label: Label = dome.get_node("%HintLabel")
		var board: Clickable = dome.get_node("%PlanBoardClick")
		dome._toast_left = 0.0
		dome.walk.hint_left = 0.0
		dome.walk.mouse = true
		await _frames()
		if label.text != dome._default_text:
			return "Setup: in the room the line is the room's, got '%s'." % label.text
		var house: HouseUI = dome.get_node("UI/HouseUI")
		house.open()
		for hovered: Clickable in [null, board]:
			Clickable.hovered = hovered
			await _frames()
			if not house.visible or label.text != "":
				return "Under an open panel the line rests, got '%s'." % label.text
		Clickable.hovered = null
		GameState.decor_found["decor_chair"] = 1
		house._place("decor_chair")
		for hovered: Clickable in [null, board]:
			Clickable.hovered = hovered
			await _frames()
			var wing: HouseWing = dome.get_node("HouseWing")
			if not wing.placing() or label.text == "" or label.text != wing.words() or label.text.contains("bench"):
				return "While a piece is placed the line is the house's, got '%s'." % label.text
		Clickable.hovered = null
		(dome.get_node("HouseWing") as HouseWing).cancel_placement()
		if house.visible:
			house.close()
		await _frames()
		return "" if label.text == dome._default_text else "Back in the room the line is the room's, got '%s'." % label.text)
	GameState.cal_log.assign(kept)
	return result


# --- 5. Morning dispatches ------------------------------------------------------------

func _dispatches() -> Array[Dictionary]:
	return DataManager.get_records(&"dialogue_dispatches", "morning_dispatches")


func _record(as_found: float, as_left: float, more: Dictionary = {}) -> Dictionary:
	var out: Dictionary = { "instrument_id": "rover_steering_encoder", "as_found": as_found, "as_left": as_left, "tur": null,
		"interval_days": 5, "previous_interval_days": 5 }
	out.merge(more, true)
	return out


## A new farm in order: no card that says otherwise comes, in three turns of the deck.
func test_a_farm_in_order_never_hears_that_it_is_not() -> String:
	var at: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.3
	var gs: GameStateScript = _state()
	var told: Dictionary = {}
	for card: Dictionary in _dispatches():
		if card.has("when"):
			told[str(card["id"])] = true
	var problem: String = "" if told.has("disp_11") and told.has("disp_12") else "The two cards about the steering need their `when`."
	var drawn: Dictionary = {}
	for morning: int in 60:
		var card: Dictionary = MorningDispatch.draw(gs)
		var id: String = str(card.get("id", ""))
		if card.is_empty() or told.has(id):
			problem = "Morning %d said '%s' on a farm in order." % [morning + 1, card.get("text", "nothing")]
			break
		drawn[id] = int(drawn.get(id, 0)) + 1
	if problem == "" and drawn.size() != _dispatches().size() - told.size():
		problem = "Every card that is only talk still comes: %d of %d." % [drawn.size(), _dispatches().size() - told.size()]
	if problem == "" and drawn.values().max() - drawn.values().min() > 1:
		problem = "No card comes twice before the others have: %s" % drawn
	gs.free()
	GameClock.elapsed_days = at
	return problem


## Each card about the farm comes once what it says is so, and only then.
func test_each_card_about_the_farm_waits_until_it_is_so() -> String:
	var at: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.3
	var makes: Dictionary[String, Callable] = {
		"hygrometer_overdue": func(gs: GameStateScript) -> void: gs.hygrometer.cal_due_day = 0,
		"steering_low_tur": func(gs: GameStateScript) -> void: gs.last_cal_records[gs.STEERING_ID] = _record(0.0, 0.0, { "tur": 3.4 }),
		"steering_in_guard_band": func(gs: GameStateScript) -> void: gs.steering.error = gs.steering.mpe * 0.9,
		"steering_adjusted": func(gs: GameStateScript) -> void: gs.last_cal_records[gs.STEERING_ID] = _record(-0.9, 0.1),
		"steering_interval_shorter": func(gs: GameStateScript) -> void: gs.last_cal_records[gs.STEERING_ID] = _record(0.0, 0.0, { "interval_days": 3 }),
		"humidity_standard_uncertified": func(gs: GameStateScript) -> void: gs.certificates.erase(gs.hygrometer.calibrated_by),
		"silk_in_relay": func(gs: GameStateScript) -> void: gs.relay_slotted = true,
		"flare_tonight": func(gs: GameStateScript) -> void: GameClock.elapsed_days = 10.3 if gs.is_flare_day(11) else 9.3,
		"old_skin": func(gs: GameStateScript) -> void: gs.last_molts[String(gs.dome_species_id)] = GameClock.elapsed_days - Molts.MOLTING_DAYS - 0.01,
	}
	var problem: String = ""
	for card: Dictionary in _dispatches():
		var when: String = str(card.get("when", ""))
		if when == "" or problem != "":
			continue
		if not makes.has(when):
			problem = "%s asks for '%s', which nothing makes so." % [card["id"], when]
			continue
		GameClock.elapsed_days = 0.3
		var gs: GameStateScript = _state()
		var before: bool = MorningDispatch.holds(gs, when)
		makes[when].call(gs)
		if before or not MorningDispatch.holds(gs, when):
			problem = "'%s' was %s on a farm in order and is %s once it is so." % [when, before, MorningDispatch.holds(gs, when)]
		else:
			gs._dispatch_deck.assign([card])
			var text: String = MorningDispatch.draw(gs).get("text", "")
			if text.get_slice(".", 0).left(12) != str(card["text"]).left(12) or text.contains("{") or not gs._dispatch_deck.is_empty():
				problem = "%s should come then: '%s'" % [card["id"], text]
			elif when == "steering_adjusted" and not (text.contains(gs.steering.format_value(-0.9)) and text.contains(gs.steering.format_value(0.1))):
				problem = "The card has the farm's own readings: '%s'" % text
		gs.free()
	GameClock.elapsed_days = at
	return problem


## The reading a player sees decides, never the true error behind it; and one tagged out has none.
func test_the_guard_band_card_goes_by_what_the_phone_shows() -> String:
	var gs: GameStateScript = _state()
	var problem: String = ""
	gs.steering.error = gs.steering.mpe * 0.9
	gs.steering.reference_offset = gs.steering.mpe * 0.9
	if gs.steering.get_band() != DriftingSensor.Band.GUARDBAND or gs.steering.get_observed_band() != DriftingSensor.Band.IN_BAND:
		problem = "Setup: a bad standard should hide the error."
	elif MorningDispatch.holds(gs, "steering_in_guard_band"):
		problem = "The dispatch must not give away an error the phone doesn't show."
	gs.free()
	return problem


## What is passed over stays, also over a save, and nothing is lost or drawn twice.
func test_a_card_that_waits_stays_in_the_deck_and_a_save_keeps_it() -> String:
	var at: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.3
	var gs: GameStateScript = _state()
	var seen: Array[String] = []
	for morning: int in 5:
		seen.append(str(MorningDispatch.draw(gs)["id"]))
	# As a save from before the cards had a `when`: the data's card is asked.
	for card: Dictionary in gs._dispatch_deck:
		card.erase("when")
	var loaded: GameStateScript = _state()
	var problem: String = loaded.farm_from_dict(bytes_to_var(var_to_bytes(gs.farm_to_dict())))
	if problem == "" and loaded._dispatch_deck != gs._dispatch_deck:
		problem = "The save keeps the deck as it is."
	var talk: int = _dispatches().filter(func(card: Dictionary) -> bool: return not card.has("when")).size()
	GameClock.elapsed_days = 0.3
	while problem == "" and seen.size() < talk:
		var id: String = str(MorningDispatch.draw(loaded)["id"])
		if id in seen:
			problem = "%s came twice." % id
		seen.append(id)
	if problem == "" and loaded._dispatch_deck.size() != _dispatches().size() - talk:
		problem = "The cards that wait should be all that is left, not %d." % loaded._dispatch_deck.size()
	if problem == "":
		loaded.relay_slotted = true
		if not str(MorningDispatch.draw(loaded)["text"]).to_lower().contains("optical silk"):
			problem = "A card that waited comes on the first morning it is so."
	gs.free()
	loaded.free()
	GameClock.elapsed_days = at
	return problem


# --- 6. Masa under their own name ---------------------------------------------------------

func test_masas_morning_line_is_masas_on_the_messages_page() -> String:
	if Letters.read("DAY 12  [MASA] The Sentinel is out tonight.") != ["Masa", "The Sentinel is out tonight."]:
		return "Masa's line is Masa's, without the brackets: %s" % [Letters.read("DAY 12  [MASA] The Sentinel is out tonight.")]
	for card: Dictionary in _dispatches():
		var row: Array[String] = Letters.read("DAY 3  [%s] %s" % [card["sender"], card["text"]])
		if row[0] != Letters.DISPATCH or not row[1].begins_with("[%s] " % card["sender"]):
			return "A department's stays Dispatch's: %s" % [row]
	var kept: Array[Dictionary] = Letters.clean([{ "day": 4, "who": Letters.DISPATCH, "text": "[MASA] Good morning.", "owner": "" }])
	return "" if kept == ([{ "day": 4, "who": "Masa", "text": "Good morning.", "owner": "" }] as Array[Dictionary]) else "A list from before is put right: %s" % [kept]


# --- 7. A Line of Your Own ------------------------------------------------------------------

## A key the host would refuse can't be pressed, and its reason stands there once.
func test_the_lines_dead_keys_look_dead_and_say_why_once() -> String:
	var t := LineTest.new()
	return await t._run(1, func() -> void:
		var id: int = t._screen.picked
		if t._screen.button_for("measure:%d:1" % id) == null:
			t._problems.append("Setup: with the table in order a reading can be taken.")
		if t._screen.button_for("name:%d" % id) != null or not t._screen._main.disabled:
			t._problems.append("A spider of the first generations can't be named, so its key is dead.")
		var young: String = SpiderLine.name_problem(GameState.line_state, id)
		if young == "" or t._text().count(young) != 1:
			t._problems.append("The foot says once why it can't be named: %s" % young)
		GameState.get_sensor(SpiderLine.TURNTABLE).cal_due_day = GameClock.get_day_index() - 1
		GameState.calibration_recorded.emit({})
		await _frames()
		for count: int in [1, 5]:
			if t._screen.button_for("measure:%d:%d" % [id, count]) != null:
				t._problems.append("With the table overdue TAKE %d can't be pressed." % count)
		var why: String = SpiderLine.table_problem(GameState)
		if t._text().count(why) != 1:
			t._problems.append("The table's reason stands there once, not %d times." % t._text().count(why))
		if GameState.line_measure(id, 1).ok:
			t._problems.append("Setup: the host refuses that reading too.")
		# The foot's words on its light face.
		var ink: Color = t._screen._message.get_theme_color(&"font_color")
		if ScopeTheme.ENAMEL_TOP.get_luminance() - ink.get_luminance() < 0.5:
			t._problems.append("The foot's words must be dark on its light face."))


# --- 8. Words ---------------------------------------------------------------------------

func test_one_of_a_thing_is_one() -> String:
	for row: Array in [[0, "fan", "0 fans"], [1, "fan", "1 fan"], [2, "fan", "2 fans"], [1, "prop", "1 prop"]]:
		if MineDepth.counted(row[0], row[1]) != row[2]:
			return "%s, not %s" % [row[2], MineDepth.counted(row[0], row[1])]
	return ""


func test_the_heater_the_pump_and_the_fan_cost_cr() -> String:
	for said: String in [IceDepth.heater_problem(IceDepth.ZONE, 0, 0, true), AquiferDepth.buy_problem(AquiferDepth.ZONE, 0, false, 0, true),
			MineDepth.buy_fan_problem(MineDepth.ZONE, 0, 0, true)]:
		if not said.contains(" CR.") or said.contains("credits"):
			return "'%s' should say CR." % said
	for file: String in ["ice_caves", "flooded_aquifer", "colony_mine"]:
		if FileAccess.get_file_as_string("res://scripts/world/%s.gd" % file).contains("%d credits"):
			return "%s still says credits." % file
	return ""


## Every zone tells its danger in one form: the name, how much of what is used, then what to do.
func test_every_zone_tells_its_danger_in_one_form() -> String:
	var form := RegEx.create_from_string("^(COLD|HEAT|THIN AIR): (\\d+) % of your [a-z' ]+ used\\.( [A-Z].*\\.)?$")
	for used: float in [0.0, 35.0, 80.0, 100.0]:
		for said: String in [IceDepth.cold_text(used), PolarDepth.cold_text(used), OlympusDepth.heat_text(used), VallesDepth.air_text(used)]:
			var found: RegExMatch = form.search(said)
			if found == null or found.get_string(2) != str(int(used)):
				return "'%s' has another form." % said
			var word: String = found.get_string(1)
			if said.count(word) != 1 or said.to_upper().count(word + " ") > 1:
				return "'%s' names its danger twice." % said
	for hub: String in ["polar_hub", "olympus_hub", "valles_hub"]:
		if RegEx.create_from_string("push_log\\(\"[A-Z ]+: \" \\+ \\w+Depth\\.(cold|heat|air)_text").search(FileAccess.get_file_as_string("res://scripts/world/%s.gd" % hub)) != null:
			return "%s says the danger's name once more." % hub
	return ""


func test_read_the_probe_says_where_to_go_once() -> String:
	for quest: Dictionary in QuestEngine.quests():
		if quest["id"] == "read_the_probe":
			var line: String = QuestEngine.new_quest_line(QuestEngine.giver_name(quest), str(quest["title"]),
				QuestEngine.phone_line(str(quest["offer_line"])), QuestEngine.step_text(quest["steps"][0]))
			return "" if line.to_lower().count("south") == 1 and line.contains("just south of the plot") and line.to_lower().count("walk to the soil probe") == 1 else "It says it twice: %s" % line
	return "Setup: no such quest."
