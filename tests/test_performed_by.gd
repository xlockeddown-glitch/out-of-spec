extends RefCounted
## Calibration records name the player by id (co-op groundwork); the screen
## shows "You" only for the local player.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")


func _make_state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	return gs


func test_records_hold_player_ids() -> String:
	var saved: float = GameClock.elapsed_days
	var gs: GameStateScript = _make_state()
	gs.local_player_id = "player_2"
	var by_default: Dictionary = gs.calibrate(gs.STEERING_ID, "", false)
	var by_other: Dictionary = gs.calibrate(gs.STEERING_ID, "player_1", false)
	var at_bench: Dictionary = gs.calibrate_at_bench(gs.HYGROMETER_ID)
	var at_bench_other: Dictionary = gs.calibrate_at_bench(gs.HYGROMETER_ID, "player_1")
	GameClock.elapsed_days = saved
	gs.free()
	if by_default.get("performed_by", "") != "player_2" or at_bench.get("performed_by", "") != "player_2":
		return "With no player named, the local player's id must be recorded: %s, %s" % [by_default, at_bench]
	if by_other.get("performed_by", "") != "player_1" or at_bench_other.get("performed_by", "") != "player_1":
		return "A named player's id must be recorded: %s, %s" % [by_other, at_bench_other]
	return ""


func test_performer_names() -> String:
	var gs: GameStateScript = _make_state()
	gs.local_player_id = "player_2"
	var names: Array[String] = []
	for id: String in ["player_2", "player_1", gs.MANAGER_ID, "You", ""]:
		names.append(gs.performer_name(id))
	gs.free()
	if names != ["You", "PLAYER 1", "Manager", "You", "You"]:
		return "Only the local player and old records read 'You', got %s" % [names]
	return ""


## Scenes that call GameState must say whose action it is: in co-op the state may
## be another machine's. FarmCommands does so for the screens.
func test_callers_name_the_player() -> String:
	var actions: Dictionary = {}
	for method: Dictionary in GameStateScript.get_script_method_list():
		var args: Array = method["args"].map(func(arg: Dictionary) -> String: return arg["name"])
		if not "player_id" in args and not "performed_by" in args:
			continue
		# These only read, including other players when drawing their pets. The standard_* price and
		# discount readers take the player to price for: callers must pass the acting
		# player (a guest's own discount), not leave it as "" (the host).
		if not str(method["name"]) in ["performer_name", "ride_charge", "calibration_budget", "skill_xp", "skill_level", "skill_factor",
				"has_skill_unlock", "skill_text", "skill_effects_text", "skill_milestone_text", "robot_build_problem", "robot_card_slots",
				"robot_job_gate", "robot_calibrate_targets", "robot_calibrate_gaps", "job_bench_problem",
				"job_minutes", "job_finish_day", "lin_pays", "harvest_bin_value",
				"held_xp_certificates", "standard_price_credits", "standard_price_text", "standard_purchase_problem", "standard_discount_pct", "level_with_xp", "xp_certificate_problem", "has_had_xp_certificate", "loadout_of", "finish_worn", "rover_for", "preview_structure", "place_of", "active_pet", "pet_out_allowed", "standing_at", "lab_coat_color", "poncho"]:
			actions[str(method["name"])] = args.find("player_id") if "player_id" in args else args.find("performed_by")
	var call_site: RegEx = RegEx.create_from_string(r"GameState\.(\w+)(?:\.bind)?\(")
	var comment: RegEx = RegEx.create_from_string(r"(?m)(^|\s)#.*$")
	var problems: PackedStringArray = []
	for dir: String in ["res://scripts", "res://scripts/camera", "res://scripts/dome", "res://scripts/rover", "res://scripts/ui", "res://scripts/world"]:
		for file: String in DirAccess.get_files_at(dir):
			if not file.ends_with(".gd"):
				continue
			var text: String = comment.sub(FileAccess.get_file_as_string(dir + "/" + file), "", true)
			for found: RegExMatch in call_site.search_all(text):
				if not actions.has(found.get_string(1)):
					continue
				# The arguments, up to the closing parenthesis. A bracket or comma
				# inside a string isn't told apart, so it could only fail the test.
				var end: int = found.get_end()
				var depth: int = 1
				var passed: PackedStringArray = [""]
				while end < text.length():
					if text[end] in "([{":
						depth += 1
					elif text[end] in ")]}":
						depth -= 1
					if depth == 0:
						break
					if text[end] == "," and depth == 1:
						passed.append("")
					else:
						passed[-1] += text[end]
					end += 1
				var index: int = actions[found.get_string(1)]
				if index >= passed.size() or passed[index].strip_edges() != "GameState.local_player_id":
					problems.append("%s: %s%s)" % [file, found.get_string(), ",".join(passed)])
	if actions.size() < 6:
		return "It found only %d functions, so it checks nothing." % actions.size()
	return "\n".join(problems)


func test_the_case_records_the_player_who_put_in_the_stone() -> String:
	var gs := _make_state()
	gs.local_player_id = "player_2"
	var row := {"gem": "opal", "carat_tenths": 30, "clarity": 500, "place": "valles_crawl", "day": 2,
		"named": "opal", "clean": true, "cut_tenths": 18, "cut_grade": 95}
	gs.player_places[gs.local_player_id] = [ZonePresence.DOME, 0]
	gs.gem_state[gs.local_player_id] = {"stones": [row]}
	var reply := gs.gem_case_put(Gems.stamp(row))
	var by: String = GemCase.stone(gs, "opal").get("by", "")
	gs.free()
	return "" if reply == "" and by == "player_2" else "The gem case recorded the wrong player."


func test_gem_order_records_the_local_player() -> String:
	var gs := _make_state()
	var walkers := (preload("res://scripts/autoload/CoopWalkers.gd") as GDScript).new() as Node
	gs.walkers_node = walkers
	gs.local_player_id = "player_2"
	var order: Dictionary = GemOrders.board(gs.world_seed, GameClock.get_day_index())[0]
	var row := (preload("res://tests/test_gem_orders.gd") as GDScript).stone(order.gem) as Dictionary
	var at := Fishing.counter(gs)
	walkers.stand(gs.local_player_id, Vector3(at.x, 0.0, at.y))
	gs.gem_state[gs.local_player_id] = {"stones": [row]}
	var reply := gs.fill_gem_order("diner", order.id, Gems.stamp(row))
	var by: String = gs.gem_orders_filled.get(order.id, "")
	walkers.free()
	gs.free()
	return "" if reply.ok and by == "player_2" else "The order recorded the wrong player: %s" % str(reply)


func test_the_forge_records_the_local_player() -> String:
	var saved: float = GameClock.elapsed_days
	var gs := _make_state()
	gs.set_world_seed(2026)
	gs.reset_credibility()
	gs.credits = 5000
	gs.crystal_ore = 50
	gs.stone = 50
	gs.tier1_unlocked = true
	gs.lab_xp = gs.xp_for_level(20)
	gs.local_player_id = "player_2"
	gs.player_places[gs.local_player_id] = [ZonePresence.DOME, 0]
	var bought: String = gs.buy_standard(Smithing.STANDARD_ID)
	gs.calibrate(Smithing.ID)
	var reply := gs.forge_tool("hoe", 795, 332, 80)
	var rack: Array = Smithing.rows(gs, "player_2")
	var ok: bool = bought == "" and Smithing.worked(reply) and rack.size() == 1 and rack[0].maker == "player_2"
	GameClock.elapsed_days = saved
	gs.free()
	return "" if ok else "The forge recorded the wrong player: '%s' '%s' %s" % [bought, reply, rack]


func test_the_hardness_tester_records_the_local_player() -> String:
	var saved: float = GameClock.elapsed_days
	var gs := _make_state()
	gs.set_world_seed(2026)
	gs.reset_credibility()
	gs.credits = 5000
	gs.crystal_ore = 50
	gs.stone = 50
	gs.tier1_unlocked = true
	gs.lab_xp = gs.xp_for_level(20)
	gs.local_player_id = "player_2"
	gs.player_places[gs.local_player_id] = [ZonePresence.DOME, 0]
	var bought: String = gs.buy_standard(Smithing.STANDARD_ID)
	gs.calibrate(Smithing.ID)
	gs.get_sensor(Smithing.ID).error = 0.0
	var block: String = gs.buy_standard(Smithing.BLOCK_ID)
	gs.get_sensor(Smithing.TESTER_ID).error = 0.0
	gs.forge_tool("hoe", 795, 332, 80)
	var reply := gs.test_tool(1)
	var rack: Array = Smithing.rows(gs, "player_2")
	var counted: bool = gs.gem_state.get(Smithing.KEY, {}).get(Smithing.TESTED, {}).has("player_2")
	var ok: bool = bought == "" and block == "" and Smithing.worked(reply) and rack.size() == 1 \
			and rack[0].maker == "player_2" and rack[0].get("tested_tenths") == 520 and counted \
			and gs.skill_xp("smithing", "player_1") == 0
	GameClock.elapsed_days = saved
	gs.free()
	return "" if ok else "The tester recorded the wrong player: '%s' '%s' %s" % [block, reply, rack]
