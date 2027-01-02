extends RefCounted

const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const Commands: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const Walkers: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const Net: GDScript = preload("res://tests/test_star_coop.gd")
const Errand: GDScript = preload("res://tests/test_earn_tractor.gd")
const Skins: GDScript = preload("res://tests/test_skins.gd")
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const Page: GDScript = preload("res://scripts/ui/tractor_setup_ui.gd")
const SETUP: StringName = &"setup_tractor"
const BUY: StringName = &"overhaul_tractor"
const HOST: String = GameState.HOST_PLAYER_ID
const TRACTOR: String = GameState.ROVER
const OTHER: String = "player_2"


func _run(body: Callable) -> String:
	var day: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	var farm: Farm = Farm.new()
	farm.build_registry()
	farm.set_world_seed(7)
	farm.ensure_player_rover(HOST)
	farm.player_loadouts[HOST] = farm.loadout_of(HOST)
	farm.player_loadouts[HOST].name = "Fern"
	var commands: Commands = Commands.new()
	commands.state = farm
	commands.walkers = Walkers.new()
	farm.walkers_node = commands.walkers
	commands.walkers.stand(HOST, farm.parked_rover_transform(TRACTOR).origin)
	var result: Variant = body.call(farm, commands)
	commands.walkers.free()
	commands.free()
	farm.free()
	GameClock.elapsed_days = day
	return result if result is String else "The test stopped early."


func test_limits_skip_poor_and_only_once() -> String:
	return _run(func(farm: Farm, commands: Commands) -> String:
		if SETUP not in Commands.SCORED or commands.problem(SETUP, [TRACTOR, "98"]) == "":
			return "Setup needs a whole score."
		var before: Array = [farm.credits, farm.lab_xp, farm.player_skill_xp.duplicate(true), farm.quest_state.duplicate(true)]
		for row: Array in [[-1, "Standard"], [0, "Standard"], [59, "Standard"], [60, "Good"], [79, "Good"],
				[80, "Fine"], [94, "Fine"], [95, "Reference"], [97, "Reference"], [98, "Once-in-a-Sol"], [100, "Once-in-a-Sol"]]:
			farm.rover_grades.clear()
			var args: Array = [TRACTOR] if row[0] < 0 else [TRACTOR, row[0], ""]
			var answer: Dictionary = commands.execute(HOST, SETUP, args)
			if answer.get("unit_grade") != row[1] or answer.get("graded_name") != "Fern" or farm.rover_grade(TRACTOR) != row[1]:
				return "Wrong reveal at %s. Got %s" % [row, answer]
			var saved: Dictionary = farm.rover_grades.duplicate(true)
			if saved[TRACTOR].graded_by != HOST or commands.execute(HOST, SETUP, [TRACTOR, 100]).ok or farm.rover_grades != saved:
				return "A second setup changed the record at %s." % row[0]
		if before != [farm.credits, farm.lab_xp, farm.player_skill_xp, farm.quest_state]:
			return "A setup changed pay, XP or quests."
		return "")


func test_host_refuses_another_owner_at_the_same_wheel() -> String:
	return _run(func(farm: Farm, commands: Commands) -> String:
		farm.ensure_player_rover(OTHER)
		commands.walkers.stand(OTHER, farm.parked_rover_transform(TRACTOR).origin)
		var reply: Dictionary = commands.execute(OTHER, SETUP, [TRACTOR, 100])
		return "" if not reply.ok and farm.rover_grades.is_empty() else "A visitor graded the host tractor.")


func test_errand_distance_seat_route_and_field_rover() -> String:
	return _run(func(farm: Farm, commands: Commands) -> String:
		var at: Vector3 = farm.parked_rover_transform(TRACTOR).origin
		for step: int in Farm.TRACTOR_JOB_DONE:
			farm.tractor_job = step
			if commands.execute(HOST, SETUP, [TRACTOR, 100]).ok or farm.tractor_job != step:
				return "Setup interfered with the errand."
		farm.tractor_job = Farm.TRACTOR_JOB_DONE
		commands.walkers.stand(HOST, at + Vector3.RIGHT * (Walkers.REACH_M + 1.0))
		if commands.execute(HOST, SETUP, [TRACTOR, 100]).ok:
			return "Set up at a distance."
		commands.walkers.out.clear()
		if commands.execute(HOST, SETUP, [TRACTOR, 100]).ok:
			return "Set up from the seat."
		commands.walkers.stand(HOST, at)
		farm.rover_routes[TRACTOR] = {"stops": ["relay_dish", "crop_fields"], "index": 0}
		if commands.execute(HOST, SETUP, [TRACTOR, 100]).ok or commands.execute(HOST, SETUP, [Farm.TUNNEL_ROVER, 100]).ok:
			return "A moving or shared rover got a grade."
		return "" if farm.rover_grades.is_empty() else "A refusal wrote a grade.")


func test_drain_matches_forecast_at_every_grade() -> String:
	return _run(func(farm: Farm, commands: Commands) -> String:
		var stops: Array = ["relay_dish", "crop_fields"]
		var start: Vector3 = RoverAutopilot.stop_position(stops[1])
		var first: Vector3 = RoverAutopilot.stop_position(stops[0])
		first.y = start.y
		var distance: float = 3.0 * start.distance_to(first)
		farm.park_rover(TRACTOR, Transform3D(Basis.IDENTITY, start))
		commands.walkers.stand(HOST, start)
		# Isolate the estimate from rounding to a gauge mark.
		farm.get_sensor(Farm.FUEL_GAUGE_ID).resolution = 0.000001
		farm.get_sensor(Farm.FUEL_GAUGE_ID).error = 0.0
		var base: float = Loadout.capacity(farm.loadout_of(HOST).parts) * farm.storm_range_factor()
		for row: Array in [[-2, 1.0], [-1, 1.0], [60, 0.98], [80, 0.96], [95, 0.93], [98, 0.90]]:
			farm.rover_grades.clear()
			if row[0] != -2 and not commands.execute(HOST, SETUP, [TRACTOR, row[0]]).ok:
				return "Could not set grade for fuel check."
			var need: float = RoverFuel.liters_for(distance, base) * row[1]
			farm.rover_fuel[TRACTOR] = RoverFuel.TANK_L
			farm.drain_rover_fuel(TRACTOR, distance)
			var left: float = farm.rover_fuel_liters(TRACTOR)
			if absf(left - (RoverFuel.TANK_L - need)) > 1e-10 or (row[1] == 1.0 and left != RoverFuel.drained(RoverFuel.TANK_L, distance, base)):
				return "Wrong burn at %s." % row[0]
			for gap: float in [-0.0001, 0.0001]:
				farm.rover_fuel[TRACTOR] = need + gap
				var refused: String = farm.set_rover_route(TRACTOR, stops, HOST)
				if refused.is_empty() != (gap > 0.0):
					return "Forecast disagrees at score %s, gap %s. %s" % [row[0], gap, refused]
				farm.clear_rover_route(TRACTOR)
		farm.rover_lent_from = TRACTOR
		farm.rover_zone = Farm.TUNNELS_ZONE
		farm.rover_lent = true
		farm.rover_fuel[TRACTOR] = 20.0
		farm.drain_rover_fuel(Farm.TUNNEL_ROVER, 1000.0)
		return "" if is_equal_approx(farm.rover_fuel_liters(TRACTOR), 20.0 - 3.6 / base) else "The loan lost the grade.")


func test_day_zero_load_old_save_and_bad_records() -> String:
	return _run(func(farm: Farm, commands: Commands) -> String:
		commands.execute(HOST, SETUP, [TRACTOR, 95])
		var data: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var old: Dictionary = data.duplicate(true)
		old.erase("rover_grades")
		var problem: String = farm.farm_from_dict(old)
		if problem != "" or farm.rover_grade(TRACTOR) != "Ungraded" or not commands.execute(HOST, SETUP, [TRACTOR]).ok:
			return "An old tractor lost its try. " + problem
		problem = farm.farm_from_dict(data)
		if problem != "" or farm.rover_grade(TRACTOR) != "Reference" or farm.rover_grades[TRACTOR].graded_name != "Fern":
			return "Day zero round trip failed. " + problem
		var good: Dictionary = data.rover_grades[TRACTOR]
		var bad: Array = [false, [], {"unknown": good}, {Farm.TUNNEL_ROVER: good}, {TRACTOR: 3}, {TRACTOR: {}}]
		bad.append({TRACTOR: good.merged({"first_grade": MinigameScore.RARE, "overhaul": "pending"}, true)})
		for pair: Array in [["first_grade", 1], ["first_grade", "Gold"], ["first_grade", "Ungraded"], ["graded_by", OTHER],
				["graded_by", 42], ["graded_name", "x".repeat(65)], ["graded_name", []], ["graded_name", "bad\nname"], ["graded_name", ""], ["overhaul", 1], ["overhaul", "again"]]:
			var row: Dictionary = good.duplicate()
			row[pair[0]] = pair[1]
			bad.append({TRACTOR: row})
		for value: Variant in bad:
			data.rover_grades = value
			if farm.farm_from_dict(data) == "" or farm.rover_grade(TRACTOR) != "Reference":
				return "Accepted a bad record %s." % [value]
		return "")


func _press(farm: Node) -> Page:
	var key := InputEventAction.new()
	key.action = &"wheel_service"
	key.pressed = true
	farm._unhandled_input(key)
	return farm.get_node_or_null("HUDLayer/TractorSetup") as Page


func test_prompt_key_errand_tank_get_in_and_real_round() -> String:
	var errand: Errand = Errand.new()
	return errand._on_the_farm(GameState.TRACTOR_JOB_WALK, func(farm: Node) -> String:
		GameState.rover_grades.clear()
		GameState.rover_cans[TRACTOR] = RoverFuel.CAN_L
		farm._world_camera.look_at_from_position(Vector3(-10, 14, 10), Vector3(-19, 0, 0))
		for step: int in GameState.TRACTOR_JOB_DONE:
			GameState.tractor_job = step
			farm._update_verb_prompt()
			if farm._setup_prompt.visible or _press(farm) != null:
				return "Early offer at step %d." % step
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		errand._stand(farm, Vector3.ZERO)
		farm._update_verb_prompt()
		if farm._setup_prompt.visible or _press(farm) != null:
			return "Out of reach."
		errand._stand(farm, Vector3(-18.0, 0.05, 0.0))
		GameState.rover_owners[TRACTOR] = OTHER
		farm._update_verb_prompt()
		if farm._setup_prompt.visible or _press(farm) != null:
			return "Wrong owner."
		GameState.rover_owners[TRACTOR] = HOST
		var now: int = Time.get_ticks_msec()
		for dipped: bool in [false, true]:
			errand._stand(farm, Vector3(-22.0 if dipped else -18.0, 0.05, 0.0))
			if dipped:
				farm._use_fuel_gauge(&"dip_fuel_tank")
			farm._update_verb_prompt(now)
			var extra: VerbPrompt = farm._calibrate_prompt if dipped else farm._dip_prompt
			if not farm._verb_prompt.visible or not extra.visible or farm._setup_prompt.visible or farm._fuel_prompt.visible or farm._calibrate_prompt.visible != dipped:
				return "Expected just the main verb and the next gauge step."
			now += 1500
			farm._update_verb_prompt(now)
			for target: Dictionary in [farm._setup_target(), farm.event_fuel_target(), RoverFuel.gauge_verb(GameState.fuel_gauge_target(), &"dip_fuel_tank")]:
				# Slice 1271: the prompt shows the first offer and a count; the actions menu has them all.
				var listed: bool = farm.here_actions().any(func(row: Dictionary) -> bool: return row.action == target.action)
				if not listed or extra.text.contains("\n") or extra.get_rect().intersects(farm._verb_prompt.get_rect()):
					return "The actions list lost %s beside %s" % [target.verb, extra.text]
			if dipped and farm.verb_target().get("action") != &"get_out_in":
				return "Getting in disappeared beside the tractor."
			if not dipped and (farm.verb_target().verb != FarmPumpUI.VERB or not FarmWalkers.GET_IN_CAPTION in farm.walker_caption()):
				return "Lost the pump or the get-in caption."
		# Force the screen edge to clamp the fuel stack while the walker stays put.
		var camera: Camera3D = farm._world_camera
		var home: Transform3D = camera.global_transform
		camera.global_position += camera.global_basis.y * camera.size
		farm._update_verb_prompt(now + 100)
		if not farm._calibrate_prompt.visible or not farm._verb_prompt.visible or farm._calibrate_prompt.get_rect().intersects(farm._verb_prompt.get_rect()):
			return "The screen edge buried a key."
		camera.global_transform = home
		var page: Page = _press(farm)
		if page == null or not "First setup grades your tractor. Skip for Standard. Below the top grade you can pay for one retry." in page.line.text or page.proceed.has_focus():
			return "No safe warning on the wheel key."
		MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
		page.proceed.pressed.emit()
		if page.game == null or not page.game.is_playing():
			return "Missing Set the Zero."
		if page.game.practice:
			page.game._finish(100)
			if page.game.practice or not GameState.rover_grades.is_empty():
				return "Practice settled a grade."
		var entry: Array = CoopWatch.entries.get(HOST, [])
		if not CoopWatch.is_sane(entry) or entry[1] != CoopWatch.ROVER:
			return "Spectators lost the tractor."
		page.game._finish(98)
		if not "Once-in-a-Sol" in page.line.text or not CoopUI.player_name(HOST) in page.line.text:
			return "Missing reveal. " + page.line.text
		page.free()
		farm._update_verb_prompt()
		if farm._setup_prompt.visible or _press(farm) != null:
			return "The top grade got a second offer."
		CoopWalkers.out.clear()
		GameState.rover_grades.clear()
		farm._update_verb_prompt()
		return "" if not farm._setup_prompt.visible and _press(farm) == null else "Setup from the driver's seat.")


func test_wheel_key_through_overhaul_payment_and_last_try() -> String:
	var previous: String = MinigameSettings.path
	MinigameSettings.path = "user://test_tractor_setup_off.cfg"
	var result: String = Errand.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		GameState.rover_grades.clear()
		GameState.credits = 800
		farm._world_camera.look_at_from_position(Vector3(-10, 14, 10), Vector3(-19, 0, 0))
		FarmCommands.execute(HOST, SETUP, [TRACTOR, 60])
		farm._update_verb_prompt(0)
		farm._update_verb_prompt(1500)
		MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
		var buy: Page = _press(farm)
		if not farm.here_actions().any(func(row: Dictionary) -> bool: return "Overhaul" in str(row.verb)) or buy == null or not "800 CR" in buy.proceed.text:
			return "The overhaul prompt and wheel key disagree."
		buy.proceed.pressed.emit()
		buy.proceed.pressed.emit()
		if GameState.credits != 0 or GameState.rover_grades[TRACTOR].overhaul != "pending" or buy.game != null:
			return "A double tap spent the paid round."
		var warning: String = "Skip uses your only retry. Close and turn games on to try for a better grade."
		if buy.line.text != warning or buy.proceed.text != "Use up retry and keep grade":
			return "No warning after paying with games off."
		buy.free()
		farm._update_verb_prompt(1600)
		var again: Page = _press(farm)
		if not farm.here_actions().any(func(row: Dictionary) -> bool: return "again" in str(row.verb)) or again == null or again.line.text != warning or GameState.rover_grades[TRACTOR].overhaul != "pending":
			return "The paid prompt and wheel key disagree."
		again.proceed.pressed.emit()
		again.free()
		var copy: Farm = Farm.new()
		copy.build_registry()
		var issue: String = copy.farm_from_dict(GameState.farm_to_dict())
		var kept: bool = issue == "" and copy.rover_grade(TRACTOR) == "Good" and copy.rover_grades[TRACTOR].overhaul == "used"
		copy.free()
		if not kept:
			return "Skipping must save Good and spend the retry. " + issue
		farm._update_verb_prompt()
		if farm._setup_prompt.visible or _press(farm) != null:
			return "A used overhaul offered a third try."
		return "")
	DirAccess.remove_absolute(MinigameSettings.path)
	MinigameSettings.path = previous
	return result


func _round(farm: Node, paid: bool, practice: bool) -> Page:
	GameState.rover_grades.clear()
	GameState.credits = 5000
	CoopWalkers.out.clear()
	farm._world_camera.look_at_from_position(Vector3(-10, 14, 10), Vector3(-19, 0, 0))
	MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
	MinigameSettings._keep("practiced", [])
	if not practice:
		MinigameSettings.mark_practiced(MinigameScore.SET_THE_ZERO)
	Errand.new()._stand(farm, Vector3(-18.0, 0.05, 0.0))
	if paid:
		FarmCommands.execute(HOST, SETUP, [TRACTOR, 60])
		FarmCommands.execute(HOST, BUY, [TRACTOR])
		if GameState.rover_grades.get(TRACTOR, {}).get("overhaul") != "pending":
			return null
	farm._update_verb_prompt()
	var page: Page = _press(farm)
	page.proceed.pressed.emit()
	return page


func test_setup_round_hint_tooltip_result_skip_and_leaving() -> String:
	return Errand.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		for paid: bool in [false, true]:
			var page: Page = _round(farm, paid, false)
			if page == null:
				return "Could not pay for the try."
			var game: SetTheZero = page.game as SetTheZero
			if game == null or not game.is_playing() or game.practice:
				return "No real round."
			var said: String = MinigameScore.practice_hint(Page.PAID_SKIP if paid else Page.FIRST_SKIP, false)
			if not said in game._hint_label.text or game._skip_button.tooltip_text != said or "calibrates" in game._hint_label.text + game._skip_button.tooltip_text:
				return "Wrong skip words. " + game._hint_label.text
			game._score = 98
			game._begin(SetTheZero.Stage.RESULT)
			if game._hint_label.text != "Score 98 of 100.":
				return "The result gave away the grade. " + game._hint_label.text
			game._begin(SetTheZero.Stage.COARSE)
			game.skip()
			var record: Dictionary = GameState.rover_grades.get(TRACTOR, {})
			if paid and (record.get("first_grade") != MinigameScore.unit_grade(60) or record.get("overhaul") != "used"):
				return "Esc on a paid try must keep the grade and use the try. " + str(record)
			if not paid and record.get("first_grade") != MinigameScore.STANDARD_GRADE:
				return "Esc on a first setup must give Standard. " + str(record)
			page.free()
		for paid: bool in [false, true]:
			for practice: bool in [true, false]:
				var page: Page = _round(farm, paid, practice)
				if page == null:
					return "Could not pay for the try."
				var game: SetTheZero = page.game as SetTheZero
				if game == null or not game.is_playing() or game.practice != practice:
					return "No round to leave."
				Errand.new()._stand(farm, Vector3(-40.0, 0.05, 0.0))
				game._finish(100 if practice else 98)
				if not page.is_queued_for_deletion() or GameState.rover_grades.get(TRACTOR, {}).has("first_grade") != paid:
					return "Leaving settled or kept the card. paid=%s practice=%s" % [paid, practice]
				if paid and GameState.rover_grades[TRACTOR].overhaul != "pending":
					return "Leaving spent the paid try."
				page.free()
		return "")


func test_bench_zero_text_unchanged() -> String:
	var game: SetTheZero = load("res://ui/minigames/set_the_zero.tscn").instantiate()
	Engine.get_main_loop().root.add_child(game)
	game.play(0.0, MinigameSettings.Mode.STANDARD, 5, "The probe")
	var problem: String = ""
	if not "calibrates without the game" in game._hint_label.text or not "calibrates without the game" in game._skip_button.tooltip_text:
		problem = "The bench lost its skip words."
	game._score = 98
	game._begin(SetTheZero.Stage.RESULT)
	if problem == "" and game._hint_label.text != MinigameScore.result_text(98):
		problem = "The bench result changed."
	game.free()
	return problem


func _badge_problem(rover: RoverController, grade: String, studs: int) -> String:
	var badge := rover.get_node_or_null("VisualRoot/GradeBadge") as MeshInstance3D
	if studs == 0:
		return "" if badge == null else "Standard has a badge."
	if badge == null or not badge.is_visible_in_tree() or badge.get_child_count() != studs or badge.material_override.albedo_color != MinigameScore.grade_color(grade):
		return "Missing, hidden or repainted badge for " + grade
	var triangles: int = badge.mesh.get_faces().size() / 3
	for stud: MeshInstance3D in badge.get_children():
		triangles += stud.mesh.get_faces().size() / 3
	return "" if triangles <= 300 else "Too many triangles."


func test_badge_on_peer_after_wide_treads_and_finish() -> String:
	var skins: Skins = Skins.new()
	var held: Dictionary = GameState.rover_grades
	GameState.rover_grades = {}
	var problem: String = await skins._on_own_farm(func() -> String:
		GameState.has_wide_treads = false
		var own: RoverController = skins._rover(TRACTOR)
		var why: String = _badge_problem(own, "Ungraded", 0)
		var grades: Array[String] = ["Standard", "Good", "Fine", "Reference", "Once-in-a-Sol"]
		for i: int in grades.size():
			GameState.rover_grades[TRACTOR] = {"first_grade": grades[i]}
			GameState.workshop_changed.emit()
			why += _badge_problem(own, grades[i], i)
		var peer: RoverController = RoverController.spawn_peer_from(own, "rover_player_2")
		own.get_parent().add_child(peer)
		why += _badge_problem(peer, "Ungraded", 0)
		GameState.has_wide_treads = true
		GameState.upgrades_changed.emit()
		if not own.get_node("VisualRoot").model_path.contains("wide"):
			why += "Treads never swapped."
		why += _badge_problem(own, grades.back(), 4)
		GameState.buy_finish(Skins.STEEL, HOST)
		GameState.wear_finish(Skins.STEEL, HOST)
		own._refresh_loadout()
		if own.finish() != Skins.STEEL:
			why += "No finish change."
		why += _badge_problem(own, grades.back(), 4)
		peer.keep_parked_on_exit = true
		own.keep_parked_on_exit = true
		peer.free()
		own.free()
		return why)
	GameState.rover_grades = held
	return problem


func test_overhaul_keeps_the_better_grade_and_its_signature() -> String:
	return _run(func(farm: Farm, commands: Commands) -> String:
		for score: int in [100, 95, 80, 60, 0, -1]:
			farm.rover_grades.clear()
			farm.credits = 2400
			farm.player_loadouts[HOST].name = "Fern"
			commands.execute(HOST, SETUP, [TRACTOR, 80])
			farm.player_loadouts[HOST].name = "Sprout"
			if commands.execute(HOST, BUY, [TRACTOR]) != "" or farm.credits != 1600:
				return "Wrong price."
			if commands.execute(HOST, BUY, [TRACTOR]) == "" or farm.credits != 1600:
				return "Double charge."
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			if farm.farm_from_dict(saved) != "" or farm.rover_grades[TRACTOR].overhaul != "pending":
				return "Lost the paid try."
			commands.walkers.out.clear()
			if commands.execute(HOST, SETUP, [TRACTOR, score]).ok or farm.rover_grades[TRACTOR].overhaul != "pending":
				return "A refusal spent the retry."
			commands.walkers.stand(HOST, farm.parked_rover_transform(TRACTOR).origin)
			var answer: Dictionary = commands.execute(HOST, SETUP, [TRACTOR, score])
			var best: String = MinigameScore.unit_grade(maxi(score, 80))
			if answer.get("unit_grade") != best or farm.rover_grade(TRACTOR) != best or answer.grade_kept != (score <= 80):
				return "Lost the better grade on %d. Got %s" % [score, answer]
			if answer.graded_name != ("Sprout" if score > 80 else "Fern") or farm.rover_grades[TRACTOR].overhaul != "used":
				return "Wrong name or chance after %d." % score
			if commands.execute(HOST, BUY, [TRACTOR]) == "" or commands.execute(HOST, SETUP, [TRACTOR, 100]).ok or farm.credits != 1600:
				return "A third try slipped through."
		return "")


func test_overhaul_refusals_are_free() -> String:
	return _run(func(farm: Farm, commands: Commands) -> String:
		farm.credits = 800
		if commands.execute(HOST, BUY, [TRACTOR]) == "":
			return "Paid for a first try."
		commands.execute(HOST, SETUP, [TRACTOR, 100])
		if commands.execute(HOST, BUY, [TRACTOR]) == "" or farm.credits != 800:
			return "Paid to improve the top grade."
		farm.rover_grades.clear()
		commands.execute(HOST, SETUP, [TRACTOR])
		commands.walkers.stand(OTHER, farm.parked_rover_transform(TRACTOR).origin)
		if commands.execute(OTHER, BUY, [TRACTOR]) == "" or farm.credits != 800:
			return "Another player spent my chance."
		farm.credits = 799
		var refusal: String = commands.execute(HOST, BUY, [TRACTOR])
		if not "800 CR" in refusal or farm.credits != 799 or farm.rover_grades[TRACTOR].overhaul != "":
			return "Short funds lost the offer."
		return "")


func test_two_guests_overhaul_race_and_late_join() -> String:
	var net: Net = Net.new()
	return net._play(func(farm: Farm, one: Node) -> String:
		var two: Node = net._join()
		if two == null:
			return "Second guest failed to join."
		CoopSession.players.assign(net._host_end.players)
		var who: String = one.commands.state.local_player_id
		var rid: String = farm.ensure_player_rover(who)
		var other: String = two.commands.state.local_player_id
		var there: Vector3 = farm.parked_rover_transform(rid).origin
		for id: String in [who, other]:
			net._host_end.commands.walkers.stand(id, there)
		for link: Dictionary in net._host_end._links.values():
			link.tokens = float(net._host_end.BURST)
		var start: Dictionary = net._ask(one, &"start_minigame", [CoopWatch.ROVER, ""])
		if not start.ok:
			return "An owner on foot could not start."
		var answers: Array = net._race(one, two, SETUP, [rid, 95, ""])
		if answers.size() != 2 or answers[1].ok or answers[0].get("unit_grade") != "Reference" or answers[0].graded_name != CoopUI.player_name(who, farm):
			return "Only the owner gets a reveal. Got %s." % [answers]
		farm.credits = 1600
		var buys: Array = net._race(one, two, BUY, [rid])
		if buys.size() != 2 or buys[0] != "" or buys[1] == "" or farm.credits != 800:
			return "Expected one purchase. Got %s." % [buys]
		net._host_sync.tick(1000000)
		if not net._both(func() -> bool:
				return one.commands.state.rover_grades == farm.rover_grades and two.commands.state.rover_grades == farm.rover_grades and two.commands.state.credits == 800):
			return "The payment or grade missed a guest."
		var reply: Dictionary = net._ask(one, SETUP, [rid, 98])
		var late: Node = net._join()
		if late == null or reply.get("unit_grade") != MinigameScore.RARE or late.commands.state.rover_grades != farm.rover_grades:
			return "The late joiner missed the upgraded badge."
		var held: Dictionary = GameState.rover_grades
		GameState.rover_grades = late.commands.state.rover_grades
		var seen: RoverController = Skins.new()._rover(rid)
		var problem: String = _badge_problem(seen, MinigameScore.RARE, 4)
		seen.keep_parked_on_exit = true
		seen.free()
		GameState.rover_grades = held
		return problem)


func test_price_focus_paid_hint_and_largest_text() -> String:
	var size: TextSize = TextSize.new()
	return await size._on_a_farm(GameSettings.TEXT_SIZES.back(), func(holder: Node) -> String:
		var who: String = GameState.local_player_id
		GameState.player_places[who] = [ZonePresence.FARM, 0]
		var rid: String = GameState.ensure_player_rover(who)
		CoopWalkers.stand(who, GameState.parked_rover_transform(rid).origin)
		GameState.rover_grades.clear()
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		GameState.player_loadouts[who] = GameState.loadout_of(who)
		GameState.player_loadouts[who].name = "W".repeat(Loadout.MAX_NAME)
		MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
		var first: Dictionary = FarmCommands.execute(who, SETUP, [rid, 80])
		if not first.ok:
			return "Could not open the offer."
		var page: Page = Page.new()
		page.rover_id = rid
		holder.add_child(page)
		await size._frames()
		if not "800 CR" in page.proceed.text or page.proceed.has_focus() or size._outside(page) != "":
			return "Missing price or unsafe focus."
		var before: int = GameState.credits
		page.proceed.pressed.emit()
		if GameState.credits != before - 800 or not "paid" in page.line.text or page.proceed.has_focus():
			return "Payment did not land safely."
		page.free()
		page = Page.new()
		page.rover_id = rid
		page.play = func(_game: SetTheZero) -> Array: return [100, ""]
		holder.add_child(page)
		if not "paid" in page.line.text:
			return "Reopening forgot the paid try."
		MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
		page.proceed.pressed.emit()
		await size._frames()
		if not "Once-in-a-Sol" in page.line.text or page.line.get_visible_line_count() != page.line.get_line_count() or page.line.get_theme_color(&"font_color") != PaperTheme.ink_of(MinigameScore.grade_color(MinigameScore.RARE)):
			return "Clipped or wrong reveal. " + page.line.text
		var hud: FieldPhoneHUD = TextSize.HudScene.instantiate()
		holder.add_child(hud)
		hud.show_bram("", 0, 0, true)
		hud.show_wheel_service(GameState.wheel_service_text(), false)
		await size._frames()
		if hud._fits_this_frame >= FieldPhoneHUD.MAX_FITS_A_FRAME or hud._bram_scroll.size.y < 120.0:
			return "Bram's shop did not settle."
		var button: Button = hud._wheels_button
		if button.text.count("Once-in-a-Sol") != 1 or button.size.y < button.get_combined_minimum_size().y or button.size.x > hud.size.x:
			return "The grade did not fit by wheel service."
		return size._outside(page))


func test_two_owners_share_only_enough_for_one_overhaul() -> String:
	var net: Net = Net.new()
	return net._play(func(farm: Farm, one: Node) -> String:
		var two: Node = net._join()
		if two == null:
			return "Could not start the race."
		CoopSession.players.assign(net._host_end.players)
		var tractors: Array[String] = []
		for guest: Node in [one, two]:
			var id: String = guest.commands.state.local_player_id
			var rid: String = farm.ensure_player_rover(id)
			net._host_end.commands.walkers.stand(id, farm.parked_rover_transform(rid).origin)
			var answer: Dictionary = net._ask(guest, SETUP, [rid])
			if answer.get("unit_grade") != "Standard":
				return "The guest could not skip."
			tractors.append(rid)
		farm.credits = 800
		for link: Dictionary in net._host_end._links.values():
			link.tokens = float(net._host_end.BURST)
		var first: Array = net._request(one, BUY, [tractors[0]])
		var second: Array = net._request(two, BUY, [tractors[1]])
		if not net._both(func() -> bool: return first.size() == 1 and second.size() == 1):
			return "Missing purchase reply."
		if [first[0], second[0]].count("") != 1 or farm.credits != 0:
			return "Two owners spent the same credits."
		for i: int in 2:
			var paid: bool = [first[0], second[0]][i] == ""
			if (farm.rover_grades[tractors[i]].overhaul == "pending") != paid:
				return "Wrong tractor got the paid try."
		return "")
