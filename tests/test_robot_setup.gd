extends RefCounted

const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const Commands: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const Walkers: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const ID: String = "TR-1"
const SETUP: StringName = &"setup_robot"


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
		for pair: Array in [["first_grade", "Gold"], ["first_grade", 1], ["first_grade", "Ungraded"], ["graded_by", ID],
				["graded_by", ""], ["graded_by", "Manager"], ["graded_name", []], ["graded_name", "bad\nname"],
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
