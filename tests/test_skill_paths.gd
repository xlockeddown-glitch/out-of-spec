extends RefCounted

const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST := "player_1"
const FRIEND := "player_2"


func _check(body: Callable) -> String:
	var farm: Farm = Farm.new()
	var saved: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	farm.build_registry()
	farm.set_world_seed(764)
	var result: Variant = body.call(farm)
	farm.free()
	GameClock.elapsed_days = saved
	return result if result is String else "The check stopped early."


func test_points_and_books() -> String:
	return _check(func(farm: Farm) -> String:
		farm.player_skill_xp[HOST] = {"driving": farm.xp_for_level(3), "agronomy": farm.xp_for_level(2)}
		farm.player_skill_xp[FRIEND] = {"uncertainty": farm.xp_for_level(99)}
		var data: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		data.erase("skill_picks")
		if farm.farm_from_dict(data) != "" or SkillPaths.left(farm, HOST) != 1 or SkillPaths.earned(farm, FRIEND) != 21:
			return "Old books earn one point per three levels, capped separately."
		for bad: Dictionary in [{FRIEND: ["stride"]}, {HOST: [1]}, {HOST: {}}, {HOST: ["stride", "stride"]}, {HOST: ["sweet"]}]:
			data.skill_picks = bad
			if farm.farm_dict_problem(data) == "":
				return "Accepted damaged picks %s" % bad
		data.skill_picks = {HOST: ["gone", "stride", "forage_", "hand_mining"]}
		if farm.farm_from_dict(data) != "" or farm.skill_picks != {HOST: ["stride"]}:
			return "Keep just the affordable steps left in the book."
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		farm.skill_picks = {}
		if farm.farm_from_dict(saved) != "" or SkillPaths.left(farm, HOST) != 0:
			return "Lost the chosen step."
		return "")


func test_floors_after_stacking() -> String:
	return _check(func(farm: Farm) -> String:
		farm.player_skill_xp[HOST] = {"calibration": farm.xp_for_level(99), "mechanics": farm.xp_for_level(99)}
		farm.skill_picks = {HOST: ["as_left_residual", "dig_wear", "upgrade_cost", "rover_wear", "repair_cost"]}
		if farm.skill_factor("as_left_residual") != 0.5 or farm.skill_factor("repair_cost") != 0.65:
			return "Multiplying a path broke a skill floor."
		return "")


func test_calibration_is_still_a_measurement() -> String:
	return _check(func(farm: Farm) -> String:
		farm.skill_picks = {FRIEND: SkillPaths.book().paths[0].steps.duplicate()}
		var job: Dictionary = {"job_id": "board", "pay": 119, "discipline": "angle", "due_day": 2}
		if farm.job_minutes({"bench_minutes": 100}, FRIEND) != 95.0 or farm.job_minutes({"bench_minutes": 100}, HOST) != 100.0:
			return "Bench minutes belong to the operator."
		if farm.skill_factor("as_left_residual", FRIEND) != 0.9 or farm.skill_factor("as_left_residual", HOST) != 1.0:
			return "Only the operator improves the residual."
		for who: String in [HOST, FRIEND]:
			farm.active_jobs.append(job.duplicate())
			if farm.complete_job("board", who).get("pay") != (126 if who == FRIEND else 119):
				return "Round the operator's job pay down."
		var sensor: DriftingSensor = farm.steering
		sensor.error = sensor.mpe * 3
		sensor.next_score = 0
		farm.get_sensor(sensor.calibrated_by).cal_due_day = -1
		var record: Dictionary = farm.calibrate(farm.STEERING_ID, FRIEND)
		if record.get("result") != "fail" or record.has("grade") or record.get("traceable", true):
			return "A bad reading, poor grade or expired reference was excused."
		return "")


func test_live_bands() -> String:
	var saved: Dictionary = GameState.skill_picks
	GameState.skill_picks = {GameState.local_player_id: ["as_left_residual", "sweet"]}
	var zero := SetTheZero.new()
	var hold := HoldTheReading.new()
	var wider: bool = is_equal_approx(zero.sweet_half(), 0.03 * 1.06) and is_equal_approx(hold.band(), 0.18 * 1.06)
	GameState.skill_picks = {FRIEND: ["as_left_residual", "sweet"]}
	var plain: bool = zero.sweet_half() == 0.03 and hold.band() == 0.18
	zero.free()
	hold.free()
	GameState.skill_picks = saved
	return "" if wider and plain else "The same games must lose their wider bands immediately."


func test_work_and_trade() -> String:
	return _check(func(farm: Farm) -> String:
		var paths: Array = SkillPaths.book().paths
		farm.skill_picks = {FRIEND: paths[2].steps + paths[4].steps + paths[5].steps}
		for sample: Array in [["hydro_tend_top_up", 40, 42], ["hydro_harvest_greens", 25, 27],
				["trade_sell_greens", 25, 26], ["trade_buy_stone", 40, 42], ["trade_barter_ore_ice", 99, 105],
				["forage_ore", 8, 9], ["harvest_in_spec", 25, 27]]:
			for who: String in [HOST, FRIEND]:
				farm._award_xp(sample[0], who, 100.0 if sample[0] == "harvest_in_spec" else 1.0)
				if farm.action_counts[who][sample[0]].xp != sample[1 if who == HOST else 2]:
					return "Wrong XP for %s on %s" % [who, sample[0]]
		for who: String in [HOST, FRIEND]:
			farm.add_walk_distance(96.0, who)
			if farm.skill_xp("stamina", who) != int(who == FRIEND):
				return "Walking progress crossed players."
			farm.gear_condition["suit"] = 100.0
			HandMining.award(farm, HandMining.nodes_for("mine_crawl")[0], who)
			if farm.skill_xp("hand_mining", who) != (27 if who == FRIEND else 25) or not is_equal_approx(farm.gear_condition.suit, 99.06 if who == FRIEND else 99.0):
				return "Wrong suit wear or XP for the miner."
		for entry: Dictionary in [{"crop_id": "biscuit_reed", "in_spec": true}, {"gift_id": "gift", "gift_price": 24}]:
			if farm.lin_pays(entry, HOST) != 24 or farm.lin_pays(entry, FRIEND) != 25:
				return "Round down only the seller's extra produce pay."
		var bought: Array = []
		var given: Array = []
		for line: Dictionary in DataManager.get_records(&"trade_rates", "lines"):
			if line.kind == "buy":
				bought.append(line.good)
			else:
				given.append(line.good)
		if bought.is_empty() or given.is_empty() or given.any(func(good: String) -> bool: return good in bought):
			return "A bought good can go straight back for credits or barter."
		return "")


func test_driving_and_workshop() -> String:
	return _check(func(farm: Farm) -> String:
		var paths: Array = SkillPaths.book().paths
		farm.skill_picks = {FRIEND: paths[1].steps + paths[3].steps}
		farm.ensure_player_rover(FRIEND)
		farm.owned_standards["reference_gauge"] = 1
		for who: String in [HOST, FRIEND]:
			var rid: String = farm.rover_for(who)
			var skilled: bool = who == FRIEND
			var tire: DriftingSensor = farm.get_sensor(farm.TIRE_ID)
			var before: float = tire.error
			var steer: float = farm.steering.error
			var liters: float = farm.rover_fuel_liters(rid)
			farm.add_rover_usage(100.0, who, rid)
			var distance: float = 94.0 if skilled else 100.0
			if not is_equal_approx(absf(farm.steering.error - steer), distance * farm.steering.usage_drift()) or not is_equal_approx(absf(tire.error - before), distance * tire.usage_drift()):
				return "Gauge drift for %s: steering %f, tire %f." % [who, absf(farm.steering.error - steer) / farm.steering.usage_drift(), absf(tire.error - before) / tire.usage_drift()]
			if farm.rover_charge(rid) != RoverBattery.drained(1, distance) or farm.rover_fuel_liters(rid) != RoverFuel.drained(liters, 93 if skilled else 100, farm.rover_capacity(rid, who)):
				return "Battery or fuel used the wrong driver."
			farm._wear_own_rover(who, 1.0)
			if not is_equal_approx(MechRules.condition(farm, "rover", rid), 98.955 if skilled else 98.9):
				return "Digging and driving wear must both use the driver."
			for repair: bool in [true, false]:
				if MechRules.credit_cost(farm, {"credits": 25}, who, repair) != (23 if skilled else 25):
					return "Only the mechanic gets the lower cost."
		return "")
