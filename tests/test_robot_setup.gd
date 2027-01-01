extends RefCounted

const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const Commands: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const Walkers: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const Spot: GDScript = preload("res://tests/test_robot_stand_spot.gd")
const RobotPanel: GDScript = preload("res://tests/test_robots_ui.gd")
const Jig: GDScript = preload("res://tests/test_jig_proposal.gd")
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const Page: GDScript = preload("res://scripts/ui/tractor_setup_ui.gd")
const Net: GDScript = preload("res://tests/test_star_coop.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const ID: String = "TR-1"
const SETUP: StringName = &"setup_robot"
const BUY: StringName = &"overhaul_robot"


func _robot(state: String = "commissioning") -> Dictionary:
	return {"frame": "trellis", "name": "Trellis TR-1", "ordered_by": HOST, "state": state, "done_day": 0}


func _park(farm: Farm, who: String) -> void:
	farm.park_rover(farm.ensure_player_rover(who), Transform3D(Basis.IDENTITY, RoverAutopilot.stop_position("bram_bay")))


func _run(body: Callable) -> String:
	var day: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	var farm: Farm = Farm.new()
	farm.build_registry()
	farm.set_world_seed(7)
	_park(farm, HOST)
	farm.player_loadouts[HOST] = farm.loadout_of(HOST)
	farm.player_loadouts[HOST].name = "Fern"
	farm.robots[ID] = _robot()
	farm._sync_robot_sensors(farm.robots)
	var commands: Commands = Commands.new()
	commands.state = farm
	commands.walkers = Walkers.new()
	commands.walkers.farm = farm  # as in play: the walkers always know their farm
	farm.walkers_node = commands.walkers
	var result: Variant = body.call(farm, commands)
	commands.walkers.free()
	commands.free()
	farm.free()
	GameClock.elapsed_days = day
	return result if result is String else "The test stopped early."


func test_limits_skip_poor_and_only_once() -> String:
	return _run(func(farm: Farm, commands: Commands) -> String:
		if SETUP not in Commands.SCORED or commands.problem(SETUP, [ID, "98"]) == "":
			return "Setup needs a whole score."
		var before: Array = [farm.credits, farm.lab_xp, farm.player_skill_xp, farm.quest_state, farm.cal_log, farm.farm_to_dict().sensors].duplicate(true)
		for row: Array in [[-1, "Standard"], [0, "Standard"], [59, "Standard"], [60, "Good"], [79, "Good"],
				[80, "Fine"], [94, "Fine"], [95, "Reference"], [97, "Reference"], [98, "Once-in-a-Sol"], [100, "Once-in-a-Sol"]]:
			farm.robots[ID] = _robot()
			var args: Array = [ID] if row[0] < 0 else [ID, row[0], ""]
			var answer: Dictionary = commands.execute(HOST, SETUP, args)
			if answer.get("unit_grade") != row[1] or answer.get("graded_name") != "Fern" or farm.robot_grade(ID) != row[1]:
				return "Wrong reveal at %s. Got %s" % [row, answer]
			var saved: Dictionary = farm.robots.duplicate(true)
			if saved[ID].graded_by != HOST or commands.execute(HOST, SETUP, [ID, 100]).ok or saved != farm.robots:
				return "A second setup changed the record."
		if before != [farm.credits, farm.lab_xp, farm.player_skill_xp, farm.quest_state, farm.cal_log, farm.farm_to_dict().sensors]:
			return "A setup changed pay, XP, quests or calibration."
		return "")


func test_only_assembled_at_the_bay() -> String:
	return _run(func(farm: Farm, commands: Commands) -> String:
		farm.robots[ID].state = "assembling"
		if commands.execute(HOST, SETUP, [ID]).ok or commands.execute(HOST, SETUP, ["missing"]).ok:
			return "Set up an unfinished or unknown robot."
		farm.robots[ID].state = "released"
		for who: String in [Farm.MANAGER_ID, ID, "autopilot"]:
			_park(farm, who)
			if commands.execute(who, SETUP, [ID]).ok:
				return "Accepted a non-player."
		farm.player_places[HOST] = [ZonePresence.DOME, 0]
		if commands.execute(HOST, SETUP, [ID]).ok:
			return "Set up from inside the dome."
		farm.player_places[HOST] = [ZonePresence.FARM, 0]
		farm.park_rover(Farm.ROVER, Transform3D.IDENTITY)
		if commands.execute(HOST, SETUP, [ID]).ok or farm.robot_grade(ID) != "Ungraded":
			return "Set up outside Bram's bay."
		_park(farm, HOST)
		commands.walkers.stand(HOST, RoverAutopilot.stop_position("bram_bay"))
		if commands.execute(HOST, SETUP, [ID]).ok:
			return "Wheel service and joint setup disagree on foot."
		commands.walkers.out.clear()
		farm.rover_routes[Farm.ROVER] = {"stops": ["bram_bay", "relay_dish"], "index": 0}
		if commands.execute(HOST, SETUP, [ID]).ok:
			return "Set up from autopilot."
		farm.rover_routes.clear()
		return "" if commands.execute(HOST, SETUP, [ID]).ok else "Release closed the offer.")


func test_sensor_wear_at_every_grade() -> String:
	return _run(func(farm: Farm, commands: Commands) -> String:
		farm.robots["TR-2"] = _robot("released")
		farm._sync_robot_sensors(farm.robots)
		var other: DriftingSensor = farm.get_sensor("robot_joint_encoder@TR-2")
		var untouched: float = other.error
		for row: Array in [[-2, 1.0], [-1, 1.0], [60, 0.97], [80, 0.94], [95, 0.90], [98, 0.85]]:
			farm.robots[ID] = _robot("released")
			if row[0] != -2 and not commands.execute(HOST, SETUP, [ID, row[0]]).ok:
				return "Could not set up for wear."
			for job: String in Farm.JOB_WEARS:
				var before: float = MechRules.condition(farm, "robot")
				for id: String in farm.robot_sensor_ids(ID):
					farm.get_sensor(id).error = 0.0
				farm._wear_robot(ID, job)
				if other.error != untouched or MechRules.condition(farm, "robot") != before - MechRules.ROBOT_WEAR_PER_JOB:
					return "Changed another robot or frame wear."
				for id: String in farm.robot_sensor_ids(ID):
					var sensor: DriftingSensor = farm.get_sensor(id)
					var expected: float = sensor.usage_drift() * row[1] if id.get_slice("@", 0) in Farm.JOB_WEARS[job] else 0.0
					if absf(sensor.error) != expected:
						return "Wrong wear on %s for %s at %s." % [id, job, farm.robot_grade(ID)]
		return "")


func test_day_zero_old_book_and_bad_values() -> String:
	return _run(func(farm: Farm, commands: Commands) -> String:
		var old: Dictionary = farm.farm_to_dict()
		commands.execute(HOST, SETUP, [ID, 95])
		var data: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var problem: String = farm.farm_from_dict(old)
		if problem != "" or farm.robot_grade(ID) != "Ungraded" or not commands.execute(HOST, SETUP, [ID]).ok:
			return "Old robot lost its try. " + problem
		problem = farm.farm_from_dict(data)
		if problem != "" or farm.robot_grade(ID) != "Reference" or farm.robots[ID].graded_name != "Fern":
			return "Lost a day zero grade. " + problem
		var good: Dictionary = data.robots[ID]
		data.robots[ID] = good.merged({"first_grade": MinigameScore.RARE, "overhaul": "pending"}, true)
		if not "grade" in farm.farm_from_dict(data):
			return "The top grade cannot have a pending overhaul."
		for pair: Array in [["first_grade", "Gold"], ["first_grade", 1], ["first_grade", "Ungraded"], ["graded_by", ID],
				["graded_by", ""], ["graded_by", 42], ["graded_by", "Manager"], ["graded_name", "x".repeat(65)], ["graded_name", []], ["graded_name", "bad\nname"],
				["graded_name", ""], ["overhaul", 1], ["overhaul", "again"], ["state", "assembling"],
				["first_grade", null], ["graded_name", null], ["graded_by", null], ["overhaul", null]]:
			var bad: Dictionary = good.duplicate()
			if pair[1] == null:
				bad.erase(pair[0])
			else:
				bad[pair[0]] = pair[1]
			data.robots[ID] = bad
			if not "grade" in farm.farm_from_dict(data) or farm.robots[ID] != good:
				return "Accepted or misreported %s." % [pair]
		return "")


func test_card_after_release_interlock_and_proposal() -> String:
	var panel: RobotPanel = RobotPanel.new()
	var kept: Dictionary = SaveGame.snapshot()
	var held: Dictionary = panel._globals()
	var ui: RobotsUI = panel._open_ui()
	var problem: String = _check_rows(panel, ui)
	ui.free()
	panel._put_back(held)
	var back: String = SaveGame.restore(kept)
	return problem if problem != "" else back


func _check_rows(panel: RobotPanel, ui: RobotsUI) -> String:
	GameState.build_robot("trellis")
	if ui._find_row(ID + " joints") != null:
		return "Early setup."
	GameClock.elapsed_days = 7.0
	GameState._finish_robot_builds(8)
	var joint: Button = ui._find_row(ID + " joints") as Button
	if joint == null or joint.text != "SET THE JOINTS" or joint.get_index() <= ui._find_row(ID).get_index():
		return "Release must come first."
	if panel._calibrate_all_sensors() != "" or GameState.release_robot(ID) != "":
		return "Release depended on setup."
	var loom: RobotsUI = panel._open_ui(true)
	var offered: bool = loom._find_row(ID + " joints") != null
	loom.free()
	if offered or panel._row_texts(ui).count("Grade: Ungraded") != 1:
		return "Wrong offer in the Loom or missing grade at the bay."
	var jig: Jig = Jig.new()
	jig._ready_robot(GameState)
	if jig._propose(GameState, 0.4).is_empty():
		return "No proposal."
	var sensor: DriftingSensor = GameState.get_sensor(Jig.GRIP)
	sensor.error = sensor.mpe * 2.0
	GameState.robots_changed.emit()
	var button: Control = ui._find_row(ID + " joints")
	for key: String in [" interlock", " how", " accept 1", " reject 1"]:
		var prior: Control = ui._find_row(ID + key)
		if prior == null or button == null or prior.get_index() >= button.get_index():
			return "Setup got in the way of" + key
	return ""


func test_torque_practice_watching_and_reveal() -> String:
	return await Spot.new()._on_the_farm(func(farm: Node, _stand: RobotStand) -> String:
		GameState.robots = {ID: _robot()}
		GameState._sync_robot_sensors(GameState.robots)
		CoopWalkers.out.clear()
		farm._rover.global_position = RoverAutopilot.stop_position("bram_bay")
		farm._bram_bay.rover_inside = true
		var ui: RobotsUI = farm._robots_ui
		ui.open()
		MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
		MinigameSettings._keep("practiced", [])
		(ui._find_row(ID + " joints") as Button).pressed.emit()
		var page: Page = ui._setup
		if page == null or page.proceed.has_focus() or not "First setup grades your robot. Skip for Standard. Below the top grade you can pay for one retry." in page.line.text or not "Standard" in page.line.text:
			return "No warning or unsafe focus."
		page.proceed.pressed.emit()
		var game: TorqueToSpec = page.game as TorqueToSpec
		if game == null or not game.is_playing() or not game.practice:
			return "No practice."
		game._finish(100)
		if game.practice or not game.is_playing() or GameState.robot_grade(ID) != "Ungraded":
			return "Practice settled the grade."
		var entry: Array = CoopWatch.entries.get(HOST, [])
		if not CoopWatch.is_sane(entry) or entry[1] != CoopWatch.BRAM_BAY or MinigameHelper.place_for_action(SETUP) != entry[1]:
			return "Lost the helper or spectators."
		game._finish(98)
		if not MinigameScore.RARE in page.line.text or not CoopUI.player_name(HOST) in page.line.text or page.line.get_theme_color(&"font_color") != PaperTheme.ink_of(MinigameScore.grade_color(MinigameScore.RARE)):
			return "Wrong reveal. " + page.line.text
		if ui._find_row(ID + " joints") != null or RobotPanel.new()._row_texts(ui).count("Grade: Once-in-a-Sol") != 1:
			return "The top grade must appear just once with no button."
		return "")


## Opens the joint card on a fresh commissioning robot, paid for a second try or not,
## and starts the round. Practice is over unless `practice` is set.
func _round(farm: Node, paid: bool, practice: bool) -> Page:
	GameState.robots = {ID: _robot()}
	GameState._sync_robot_sensors(GameState.robots)
	GameState.credits = 5000
	CoopWalkers.out.clear()
	farm._rover.global_position = RoverAutopilot.stop_position("bram_bay")
	farm._bram_bay.rover_inside = true
	_park(GameState, HOST)
	MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
	MinigameSettings._keep("practiced", [])
	if not practice:
		MinigameSettings.mark_practiced(MinigameScore.TORQUE_TO_SPEC)
	if paid:
		FarmCommands.execute(HOST, SETUP, [ID, 60])
		FarmCommands.execute(HOST, BUY, [ID])
		if GameState.robots[ID].get("overhaul") != "pending":
			return null
	var ui: RobotsUI = farm._robots_ui
	ui.open()
	(ui._find_row(ID + " joints") as Button).pressed.emit()
	var page: Page = ui._setup
	page.proceed.pressed.emit()
	return page


func test_setup_round_hint_tooltip_result_and_skip() -> String:
	return await Spot.new()._on_the_farm(func(farm: Node, _stand: RobotStand) -> String:
		for paid: bool in [false, true]:
			var page: Page = _round(farm, paid, false)
			if page == null:
				return "Could not pay for the try."
			var game: TorqueToSpec = page.game as TorqueToSpec
			if game == null or not game.is_playing() or game.practice:
				return "No real round."
			var said: String = MinigameScore.practice_hint(Page.PAID_SKIP if paid else Page.FIRST_SKIP, false)
			if not said in game._hint_label.text or game._skip_button.tooltip_text != said or "Bram" in game._hint_label.text + game._skip_button.tooltip_text:
				return "Wrong skip words. " + game._hint_label.text
			game._score = 98
			game._begin(TorqueToSpec.Stage.RESULT)
			if game._hint_label.text != "Score 98 of 100." or "XP" in game._hint_label.text or MinigameScore.RARE.to_upper() in game._hint_label.text.to_upper():
				return "The result gave away the grade or the XP. " + game._hint_label.text
			game._begin(TorqueToSpec.Stage.READY)
			game.skip()
			var grade: String = GameState.robot_grade(ID)
			if paid and (grade != MinigameScore.unit_grade(60) or GameState.robots[ID].overhaul != "used"):
				return "Esc on a paid try must keep the grade and use the try. " + grade
			if not paid and grade != MinigameScore.STANDARD_GRADE:
				return "Esc on a first setup must give Standard. " + grade
			page.free()
		return "")


func test_wheel_service_text_unchanged() -> String:
	var game: TorqueToSpec = load("res://ui/minigames/torque_to_spec.tscn").instantiate()
	Engine.get_main_loop().root.add_child(game)
	game.play(0.0, MinigameSettings.Mode.STANDARD, 5, "The rover's wheel nuts")
	var problem: String = ""
	if not "Bram do the nuts" in game._hint_label.text or not "Bram do the nuts" in game._skip_button.tooltip_text:
		problem = "The wheel service lost its skip words."
	game._score = 98
	game._begin(TorqueToSpec.Stage.RESULT)
	if problem == "" and game._hint_label.text != MinigameScore.service_text(98):
		problem = "The wheel service result changed."
	game.free()
	return problem


func test_leaving_the_bay_settles_nothing() -> String:
	return await Spot.new()._on_the_farm(func(farm: Node, _stand: RobotStand) -> String:
		for paid: bool in [false, true]:
			for practice: bool in [true, false]:
				var page: Page = _round(farm, paid, practice)
				if page == null:
					return "Could not pay for the try."
				var game: TorqueToSpec = page.game as TorqueToSpec
				if game == null or not game.is_playing() or game.practice != practice:
					return "No round to leave."
				farm._bram_bay.rover_inside = false
				game._finish(100 if practice else 98)
				if not page.is_queued_for_deletion() or GameState.robots[ID].has("first_grade") != paid:
					return "Leaving settled or kept the card. paid=%s practice=%s" % [paid, practice]
				if paid and GameState.robots[ID].overhaul != "pending":
					return "Leaving spent the paid try."
				page.free()
		return "")


func test_another_player_settles_while_the_card_is_open() -> String:
	return await Spot.new()._on_the_farm(func(farm: Node, _stand: RobotStand) -> String:
		var ui: RobotsUI = farm._robots_ui
		for running: bool in [false, true]:
			var page: Page
			if running:
				page = _round(farm, false, false)
			else:
				GameState.robots = {ID: _robot()}
				GameState._sync_robot_sensors(GameState.robots)
				farm._rover.global_position = RoverAutopilot.stop_position("bram_bay")
				farm._bram_bay.rover_inside = true
				_park(GameState, HOST)
				ui.open()
				(ui._find_row(ID + " joints") as Button).pressed.emit()
				page = ui._setup
			var answer: Variant = FarmCommands.execute(HOST, SETUP, [ID, 80])
			if page.is_queued_for_deletion() != not running:
				return "Wrong card after another player's setup. running=%s %s %s busy=%s" % [running, answer, GameState.robots[ID], page.busy]
			page.free()
		GameState.credits = 5000
		GameState.robots = {ID: _robot()}
		GameState._sync_robot_sensors(GameState.robots)
		if not FarmCommands.execute(HOST, SETUP, [ID, 80]).get("ok", false):
			return "The first setup was refused."
		ui.open()
		(ui._find_row(ID + " joints") as Button).pressed.emit()
		var buying: Page = ui._setup
		if FarmCommands.execute(HOST, BUY, [ID]) != "":
			return "The overhaul was refused."
		if not buying.is_queued_for_deletion():
			return "A card that offered PAY stayed after another player paid."
		buying.free()
		return "")


func test_load_and_removal_during_card_and_round() -> String:
	var size: TextSize = TextSize.new()
	return await size._on_a_farm(GameSettings.TEXT_SIZES.back(), func(holder: Node) -> String:
		GameState.player_places[HOST] = [ZonePresence.FARM, 0]
		_park(GameState, HOST)
		GameState.robots[ID] = _robot()
		GameState._sync_robot_sensors(GameState.robots)
		var book: Dictionary = GameState.farm_to_dict()
		var farm: Node = Spot.FarmScene.instantiate()
		holder.add_child(farm)
		var ui: RobotsUI = farm._robots_ui
		MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
		RoverController.input_blocked = false
		for load_book: bool in [false, true]:
			for playing: bool in [false, true]:
				GameState.robots[ID] = _robot()
				GameState._sync_robot_sensors(GameState.robots)
				CoopWalkers.out.clear()
				farm._bram_bay.rover_inside = true
				ui.open()
				(ui._find_row(ID + " joints") as Button).pressed.emit()
				var page: Page = ui._setup
				await size._frames()
				if size._outside(page) != "" or page.line.get_visible_line_count() != page.line.get_line_count():
					return "The warning does not fit."
				if playing:
					page.proceed.pressed.emit()
					if not RoverController.input_blocked or not page.game.is_playing():
						return "The round did not start."
				if load_book:
					var why: String = GameState.farm_from_dict(book)
					if why != "":
						return "Could not load the previous farm. " + why
				else:
					GameState.robots.clear()
					GameState._sync_robot_sensors(GameState.robots)
					GameState.robots_changed.emit()
				await size._frames()
				if is_instance_valid(page) or RoverController.input_blocked or (load_book and ui.visible):
					return "Stuck after closing the setup."
		GameState.robots.clear()
		GameState._sync_robot_sensors(GameState.robots)
		farm.free()
		return "")


func test_studs_and_clear_faces_on_every_body_after_refresh() -> String:
	var spot: Spot = Spot.new()
	return await spot._on_the_farm(func(farm: Node, stand: RobotStand) -> String:
		GameState.credential_state.robot = "TR-4"
		var loose: PackedStringArray = []
		var grades: Array[String] = ["Ungraded", "Standard", "Good", "Fine", "Reference", MinigameScore.RARE]
		for i: int in grades.size():
			for id: String in GameState.robots:
				GameState.robots[id] = _robot()
				if i > 0:
					GameState.robots[id].first_grade = grades[i]
			GameState.robots_changed.emit()
			stand.refresh()
			for k: int in RobotArt.KINDS.size():
				var unit: Node3D = stand.get_node("Robot_TR-%d" % (k + 1))
				var badge: MeshInstance3D = unit.get_node_or_null("GradeBadge")
				if i < 2:
					if badge != null:
						return "An ungraded or Standard robot got studs."
					continue
				if badge == null or badge.get_child_count() != i - 1 or badge.material_override.albedo_color != MinigameScore.grade_color(grades[i]):
					return "Wrong studs or enamel on %s." % unit.name
				var triangles: int = badge.mesh.get_faces().size() / 3
				for pin: MeshInstance3D in badge.get_children():
					triangles += pin.mesh.get_faces().size() / 3
					if i == grades.size() - 1:
						var front: String = spot._in_front_of(farm, pin.to_global(Vector3.UP * 0.02), badge)
						if front != "":
							return "%s hides a stud on %s." % [front, unit.name]
				if i == grades.size() - 1 and not _pinned(unit, badge):
					loose.append(unit.name)
				if triangles > 300:
					return "Badge too heavy."
				for part: String in (["Eyes", "Led", "Badge"] if k == RobotArt.SIGNER else ["Eyes", "Led"]):
					var mesh: MeshInstance3D = unit.get_node(part)
					var box: AABB = mesh.transform * mesh.get_aabb()
					if box.intersects(badge.transform * badge.get_aabb()):
						return "%s covers %s." % [unit.name, part]
		return "" if loose.is_empty() else "The plate floats off " + ", ".join(loose))


# The plate's middle must touch the robot, even on a curved panel.
func _pinned(unit: Node3D, badge: MeshInstance3D) -> bool:
	var half: Vector3 = badge.transform.basis.y * badge.get_aabb().size.y * 0.5
	for part: String in ["Body", "Frame"]:
		var mesh: MeshInstance3D = unit.get_node(part)
		var back: Transform3D = mesh.transform.affine_inverse()
		var faces: TriangleMesh = mesh.mesh.generate_triangle_mesh()
		if not faces.intersect_segment(back * (badge.position + half), back * (badge.position - half)).is_empty():
			return true
	return false


func test_overhaul_keeps_better_grade_and_signature() -> String:
	return _run(func(farm: Farm, commands: Commands) -> String:
		var price: int = DriftingSensor.overhaul_cost()
		for score: int in [100, 95, 80, 60, 0, -1]:
			farm.robots[ID] = _robot("released")
			farm.credits = 3 * price
			farm.player_loadouts[HOST].name = "Fern"
			commands.execute(HOST, SETUP, [ID, 80])
			farm.player_loadouts[HOST].name = "Sprout"
			if commands.execute(HOST, BUY, [ID]) != "" or commands.execute(HOST, BUY, [ID]) == "" or farm.credits != 2 * price:
				return "Wrong price or double charge."
			var book: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			if farm.farm_from_dict(book) != "" or farm.robots[ID].overhaul != "pending":
				return "Lost the paid try on load."
			farm.park_rover(Farm.ROVER, Transform3D.IDENTITY)
			if commands.execute(HOST, SETUP, [ID, score]).ok or farm.robots[ID].overhaul != "pending":
				return "A refusal spent the try."
			_park(farm, HOST)
			var answer: Dictionary = commands.execute(HOST, SETUP, [ID, score])
			var best: String = MinigameScore.unit_grade(maxi(score, 80))
			if answer.get("unit_grade") != best or farm.robot_grade(ID) != best or answer.grade_kept != (score <= 80):
				return "Wrong grade after %d. Got %s" % [score, answer]
			if answer.graded_name != ("Fern" if score <= 80 else "Sprout") or farm.robots[ID].overhaul != "used":
				return "Wrong signature or chance."
			if commands.execute(HOST, BUY, [ID]) == "" or commands.execute(HOST, SETUP, [ID, 100]).ok or farm.credits != 2 * price:
				return "A third try slipped through."
		return "")


func test_overhaul_refusals_are_free() -> String:
	return _run(func(farm: Farm, commands: Commands) -> String:
		var price: int = DriftingSensor.overhaul_cost()
		farm.credits = price
		if commands.execute(HOST, BUY, [ID]) == "" or commands.execute(HOST, BUY, ["missing"]) == "":
			return "Sold a first setup."
		commands.execute(HOST, SETUP, [ID, 100])
		if commands.execute(HOST, BUY, [ID]) == "" or farm.credits != price:
			return "Sold another try at the top."
		farm.robots[ID] = _robot()
		commands.execute(HOST, SETUP, [ID])
		farm.park_rover(Farm.ROVER, Transform3D.IDENTITY)
		if commands.execute(HOST, BUY, [ID]) == "" or farm.credits != price:
			return "Charged outside the bay."
		_park(farm, HOST)
		farm.credits -= 1
		var refusal: String = commands.execute(HOST, BUY, [ID])
		if not "%s CR" % SP811.integer(price) in refusal or farm.credits != price - 1 or farm.robots[ID].overhaul != "":
			return "Short funds lost the offer."
		return "")


func test_two_guests_race_and_a_late_joiner() -> String:
	var net: Net = Net.new()
	return net._play(func(farm: Farm, one: Node) -> String:
		farm.robots[ID] = _robot()
		farm._sync_robot_sensors(farm.robots)
		farm.robots_changed.emit()
		var two: Node = net._join()
		if two == null:
			return "Second guest could not join."
		CoopSession.players.assign(net._host_end.players)
		for link: Dictionary in net._host_end._links.values():
			link.tokens = float(net._host_end.BURST)
		var far: Dictionary = net._ask(one, SETUP, [ID, 100])
		if far.ok or not "bay" in far.reason:
			return "The host missed a distant guest."
		for guest: Node in [one, two]:
			_park(farm, guest.commands.state.local_player_id)
		var start: Dictionary = net._ask(one, &"start_minigame", [CoopWatch.BRAM_BAY, ""])
		if not start.ok:
			return "Could not start Torque to Spec."
		var replies: Array = net._race(one, two, SETUP, [ID, 95, ""])
		if replies.size() != 2 or replies[0].ok == replies[1].ok:
			return "Expected one winning setup. %s" % [replies]
		var winner: int = 0 if replies[0].ok else 1
		var who: String = [one, two][winner].commands.state.local_player_id
		if farm.robots[ID].graded_by != who or replies[winner].graded_name != CoopUI.player_name(who, farm) or not "already" in replies[1 - winner].reason:
			return "Wrong signer or silent refusal."
		var price: int = DriftingSensor.overhaul_cost()
		farm.credits = price * 2
		var buys: Array = net._race(one, two, BUY, [ID])
		if buys.count("") != 1 or farm.credits != price:
			return "Expected one payment. %s" % [buys]
		net._host_sync.tick(1000000)
		if not net._both(func() -> bool:
				return one.commands.state.robots == farm.robots and two.commands.state.robots == farm.robots and two.commands.state.credits == price):
			return "A guest missed the grade or payment."
		var other: Node = [two, one][winner]
		var upgraded: Dictionary = net._ask(other, SETUP, [ID, 98])
		var late: Node = net._join()
		if upgraded.get("unit_grade") != MinigameScore.RARE or farm.robots[ID].graded_by != other.commands.state.local_player_id:
			return "A different player could not improve the grade."
		return "" if late != null and late.commands.state.robots == farm.robots else "A late joiner missed the grade.")


func test_price_focus_paid_hint_and_largest_text() -> String:
	var size: TextSize = TextSize.new()
	return await size._on_a_farm(GameSettings.TEXT_SIZES.back(), func(holder: Node) -> String:
		GameState.player_places[HOST] = [ZonePresence.FARM, 0]
		CoopWalkers.out.clear()
		_park(GameState, HOST)
		GameState.robots[ID] = _robot()
		GameState.player_loadouts[HOST] = GameState.loadout_of(HOST)
		GameState.player_loadouts[HOST].name = "W".repeat(Loadout.MAX_NAME)
		var ui: RobotsUI = RobotsUI.new()
		holder.add_child(ui)
		ui.open()
		MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
		var price: int = DriftingSensor.overhaul_cost()
		var before: int = GameState.credits
		var first: bool = true
		for expected: String in ["SET THE JOINTS", "OVERHAUL", "SET THE JOINTS"]:
			await size._frames()
			var button: Button = ui._find_row(ID + " joints") as Button
			# A fresh card never lands on it; a card that just closed gives it back.
			if button == null or button.text != expected or button.has_focus() == first or button.size.y < button.get_combined_minimum_size().y or size._outside(ui) != "":
				return "Missing, clipped or unsafe " + expected
			button.pressed.emit()
			var page: Page = ui._setup
			await size._frames()
			if page.proceed.has_focus() or size._outside(page) != "":
				return "Unsafe or clipped confirmation."
			if expected == "OVERHAUL":
				if not "%s CR" % SP811.integer(price) in page.proceed.text or GameState.credits != before:
					return "Missing price or charged before confirmation."
				page.proceed.pressed.emit()
				page.proceed.pressed.emit()
				if page.proceed.text != "Use up retry and keep grade" or not page.line.text.begins_with("Skip uses your only retry."):
					return "The card must warn before the first skip."
				if GameState.credits != before - price or page.proceed.has_focus() or GameState.robots[ID].overhaul != "pending":
					return "A double tap spent the paid try."
			else:
				if GameState.credits < before:
					if GameState.robots[ID].overhaul != "pending" or page.proceed.text != "Use up retry and keep grade" \
							or page.line.text != "Skip uses your only retry. Close and turn games on to try for a better grade.":
						return "Lost the paid retry or its warning."
				page.proceed.pressed.emit()
				await size._frames()
				if not "Standard" in page.line.text or page.line.get_visible_line_count() != page.line.get_line_count() or size._outside(page) != "":
					return "Wrong or clipped reveal. " + page.line.text
			page.free()
			first = false
		if ui._find_row(ID + " joints") != null:
			return "Offered a third setup."
		var copy: Farm = Farm.new()
		copy.build_registry()
		var issue: String = copy.farm_from_dict(GameState.farm_to_dict())
		var kept: bool = issue == "" and copy.robot_grade(ID) == "Standard" and copy.robots[ID].overhaul == "used"
		copy.free()
		if not kept:
			return "Skipping must save Standard and spend the retry. " + issue
		return "" if ui._close_button.has_focus() else "With no joints button left, focus should go to CLOSE.")
