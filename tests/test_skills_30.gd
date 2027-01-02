extends RefCounted
## Slice 319: 32 skills in six groups, each with a description and four
## milestones; Driving owns steering drift with Field Ops as its legacy skill;
## add_skill_xp; the shuttle, NPC, drive and building hooks; the skills view's
## scroll; a hello with every skill; the protocol pin. Every GameState is freed
## and the clock is put back.

## The skills with a small step at level 20 as well (slice 1147).
## The fieldwork and place skills with a small step at 45 (slice 1187).
const STEP_AT_45: Array[String] = ["field_ops", "earthworks", "driving", "piloting", "building", "spelunking",
	"climbing", "navigation", "suit_ops", "bypass", "electrics", "scavenging", "archaeology", "stamina",
	"relationships", "husbandry", "metrology_theory"]
const SMALL_STEP: Array[String] = ["piloting", "relationships", "bypass", "stamina", "climbing", "spelunking", "suit_ops", "scavenging"]
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const GROUPS: Array[String] = ["Lab", "Farm", "Field", "On foot", "Craft", "Social"]
const ME: String = "player_1"


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(515151)
	gs.local_player_id = ME
	gs.set_meta(&"saved_clock", GameClock.elapsed_days)
	GameClock.elapsed_days = 0.125
	return gs


func _done(gs: GameStateScript) -> void:
	GameClock.elapsed_days = float(gs.get_meta(&"saved_clock"))
	gs.free()


func _xp(source: String) -> int:
	return int(DataManager.get_record(&"skills", source, "xp_sources").get("xp", 0))


func test_thirty_two_skills_each_have_a_group_a_description_and_four_milestones() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	var ids: Array[String] = gs.skill_ids()
	var expected := "calibration uncertainty robotics metrology_theory husbandry agronomy hydroponics taming cooking fishing field_ops earthworks driving piloting prospecting hand_mining building spelunking climbing navigation suit_ops bypass electrics scavenging archaeology stamina mechanics fabrication smithing trading relationships decorating".split(" ")
	if PackedStringArray(ids) != expected:
		problems.append("Unexpected skill list: %s" % [ids])
	if gs.skill_groups() != GROUPS:
		problems.append("The six groups, in order: %s" % [gs.skill_groups()])
	var last_group: int = 0
	for id: String in ids:
		var skill: Dictionary = DataManager.get_record(&"skills", id, "skills")
		if skill.get("scope", "") != "player":
			problems.append("%s is not a player's own." % id)
		if not gs.skill_group(id) in GROUPS:
			problems.append("%s has group '%s'." % [id, gs.skill_group(id)])
		elif GROUPS.find(gs.skill_group(id)) < last_group:
			problems.append("%s is out of its group's order." % id)
		else:
			last_group = GROUPS.find(gs.skill_group(id))
		if gs.skill_description(id).strip_edges() == "":
			problems.append("%s has no description." % id)
		var levels: Array[int] = []
		for row: Dictionary in skill.get("milestones", []):
			levels.append(int(row.get("level", 0)))
			if str(row.get("text", "")).strip_edges() == "":
				problems.append("%s milestone %s has no text." % [id, row.get("level", 0)])
		var wanted: Array[int] = [10, 30, 60, 99]
		if id in SMALL_STEP:
			wanted.append(20)
		if id in STEP_AT_45:
			wanted.append(45)
		wanted.sort()
		if levels != wanted:
			problems.append("%s milestones are at %s." % [id, levels])
	_done(gs)
	return "\n".join(problems)


func test_an_old_save_loads_with_the_new_skills_at_zero_and_the_old_xp_kept() -> String:
	var gs: GameStateScript = _state()
	gs.player_skill_xp = { ME: { "calibration": 500, "field_ops": 300, "agronomy": 40 } }
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	# A save from before slice 319 has none of its keys.
	for key: String in ["_talked_on", "_built_paid", "_travel_m_left"]:
		if not data.erase(key):
			_done(gs)
			return "The fixture must start with %s to take it out." % key
	var other: GameStateScript = _state()
	var problem: String = other.farm_from_dict(data)
	if problem == "":
		if other.skill_xp("calibration", ME) != 500 or other.skill_xp("field_ops", ME) != 300 or other.skill_xp("agronomy", ME) != 40:
			problem = "The old XP changed on load: %s" % [other.player_skill_xp.get(ME, {})]
		for id: String in ["driving", "piloting", "building", "relationships", "stamina", "cooking"]:
			if other.skill_xp(id, ME) != 0 or other.skill_level(id, ME) != 1:
				problem = "New skill %s must start at 0 XP." % id
		if not other._talked_on.is_empty() or not other._built_paid.is_empty() or not other._walk_m_left.is_empty():
			problem = "An old save starts the new records empty."
		if problem == "":
			data["_walk_m_left"] = { ME: 40.0 }
			data["_drive_m_left"] = { ME: 20.0 }
			problem = other.farm_from_dict(data)
			if problem != "":
				problem = "A save with the two old distance records must load: %s" % problem
			elif other._walk_m_left != { ME: 40.0 } or other._drive_m_left != { ME: 20.0 }:
				problem = "The two old distance records must carry over."
	else:
		problem = "An old save must load: %s" % problem
	_done(other)
	_done(gs)
	return problem


func test_a_ten_level_save_keeps_its_field_ops_floor_for_steering() -> String:
	var gs: GameStateScript = _state()
	gs.player_skill_xp = { ME: { "field_ops": 500 } }
	gs._convert_old_skills()
	var problem: String = ""
	if gs.effect_floor("field_ops", ME) <= 0.0:
		problem = "The old Field Ops levels must keep a steering floor: %s" % [gs.skill_effect_floor]
	elif gs.skill_factor("steering_usage", ME) >= 1.0:
		problem = "The kept floor must still cut steering drift."
	_done(gs)
	return problem


func test_driving_and_field_ops_xp_split() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	var per_m: float = float(DataManager.get_record(&"skills", "drive_distance", "xp_sources").get("per_m", 0))
	if per_m != 50.0:
		problems.append("drive_distance is per 50 m: %s" % per_m)
	gs.add_rover_usage(per_m * 2.0 + 20.0, ME)
	if gs.skill_xp("driving", ME) != 2 * _xp("drive_distance") or gs.skill_xp("field_ops", ME) != 0:
		problems.append("120 m: driving %d, field ops %d" % [gs.skill_xp("driving", ME), gs.skill_xp("field_ops", ME)])
	gs.add_rover_usage(30.0, ME)
	if gs.skill_xp("driving", ME) != 3 * _xp("drive_distance"):
		problems.append("The 20 m left over must count toward the next: %d" % gs.skill_xp("driving", ME))
	gs.mine_fissure(gs.FISSURES[0], ME)
	if gs.skill_xp("field_ops", ME) != _xp("mine_fissure") or gs.skill_xp("driving", ME) != 3 * _xp("drive_distance"):
		problems.append("A fissure is Field Ops XP only.")
	gs.add_rover_usage(500.0, gs.MANAGER_ID)
	if gs.skill_xp("driving", gs.MANAGER_ID) != 0:
		problems.append("The manager earns no Driving XP.")
	gs.add_rover_usage(per_m, "player_2")
	if gs.skill_xp("driving", "player_2") != _xp("drive_distance") or gs.skill_xp("driving", ME) != 3 * _xp("drive_distance"):
		problems.append("A guest's driven metres are theirs: %d" % gs.skill_xp("driving", "player_2"))
	var wheels: float = gs.wheel_meters
	var left: float = float(gs._drive_m_left.get(ME, 0.0))
	gs.add_rover_usage(40.0, ME, "", false)
	if gs.skill_xp("driving", ME) != 3 * _xp("drive_distance") or not is_equal_approx(float(gs._drive_m_left.get(ME, 0.0)), left) \
			or not is_equal_approx(gs.wheel_meters, wheels + 40.0):
		problems.append("A shove that is not driving wears the rover and gives no Driving XP.")
	var before: Dictionary = gs._drive_m_left.duplicate()
	gs._award_distance_xp("not_a_source", 500.0, ME, gs._drive_m_left)
	if gs._drive_m_left != before:
		problems.append("A source with no per_m must not count metres.")
	var stops: Array[String] = RoverAutopilot.stop_ids()
	if stops.size() >= 2:
		gs.rover_routes[gs.ROVER] = { "stops": [stops[0], stops[1]], "index": 0 }
		gs.rover_transforms[gs.ROVER] = Transform3D.IDENTITY
		gs.step_autopilot(3.0)
		if gs.skill_xp("driving", ME) != 3 * _xp("drive_distance") or not is_equal_approx(float(gs._drive_m_left.get(ME, 0.0)), left):
			problems.append("Autopilot metres are not Driving XP.")
	_done(gs)
	return "\n".join(problems)


func test_walking_distance_is_personal_and_survives_a_save() -> String:
	var gs: GameStateScript = _state()
	gs.add_walk_distance(90.0, ME)
	gs.add_walk_distance(10.0, "guest")
	var saved: Dictionary = gs.farm_to_dict()
	_done(gs)
	gs = _state()
	var problem: String = gs.farm_from_dict(saved)
	gs.add_walk_distance(210.0, ME)
	if gs.skill_xp("stamina", ME) != 3 or gs.skill_xp("stamina", "guest") != 0:
		problem = "Each player earns one Stamina XP per 100 m walked."
	_done(gs)
	return problem


func test_the_skill_records_survive_the_real_save_file() -> String:
	var gs: GameStateScript = _state()
	gs.add_walk_distance(90.0, ME)
	gs.add_rover_usage(30.0, ME)
	gs.talk_to_npc("bram", ME)
	gs._pay_building("stone:3,4", ME)
	var kept: Array = [gs._walk_m_left.duplicate(true), gs._drive_m_left.duplicate(true), gs._talked_on.duplicate(true), gs._built_paid.duplicate(true)]
	var read: Dictionary = SaveGame.from_bytes(SaveGame.to_bytes({ "clock": { "elapsed_days": 0.25 }, "farm": gs.farm_to_dict() }), "test")
	_done(gs)
	if not read.has("data"):
		return "The save file must read back: %s" % read.get("problem", "")
	gs = _state()
	var problem: String = gs.farm_from_dict(read["data"]["farm"])
	if problem == "" and [gs._walk_m_left, gs._drive_m_left, gs._talked_on, gs._built_paid] != kept:
		problem = "The records changed in the file: %s vs %s" % [[gs._walk_m_left, gs._drive_m_left, gs._talked_on, gs._built_paid], kept]
	if problem == "":
		var building: int = gs.skill_xp("building", ME)
		var relationships: int = gs.skill_xp("relationships", ME)
		gs._pay_building("stone:3,4", ME)
		gs.talk_to_npc("bram", ME)
		if building == 0 or gs.skill_xp("building", ME) != building or gs.skill_xp("relationships", ME) != relationships:
			problem = "What was paid before the save is not paid again after it."
	_done(gs)
	return problem


func test_bad_skill_records_are_refused() -> String:
	var gs: GameStateScript = _state()
	var good: Dictionary = gs.farm_to_dict()
	var problems: Array[String] = []
	for bad: Array in [["_built_paid", { ME: { "stone:1,1": -1 } }], ["_built_paid", { ME: [1] }], ["_talked_on", { ME: { "lin": 1.5 } }],
			["_travel_m_left", { "walk": { ME: -1.0 }, "drive": {} }], ["_travel_m_left", { "walk": {}, "drive": { ME: INF } }],
			["_travel_m_left", { "walk": {} }], ["_travel_m_left", { "walk": {}, "drive": [] }],
			["_travel_m_left", { "walk": {}, "drive": {}, "swim": {} }], ["_travel_m_left", 5]]:
		var data: Dictionary = good.duplicate(true)
		data[bad[0]] = bad[1]
		if gs.farm_dict_problem(data) == "":
			problems.append("%s = %s must be refused." % bad)
	_done(gs)
	return "\n".join(problems)


func test_building_pays_once_per_cell_and_lab_space() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	gs.stone = 1000
	var built: Vector3i = Vector3i(0, -1, 0)
	for x: int in range(40, 120, 4):
		for z: int in [40, 60, 80]:
			if built.y == -1 and gs.place_stone(Vector3i(x, 0, z), StonePieces.CHANNEL, ME) == "":
				built = Vector3i(x, 0, z)
	var one: int = _xp("place_structure")
	if built.y == -1:
		problems.append("No free cell to build on.")
	else:
		for round: int in 3:
			gs.place_stone(built, StonePieces.TAKE_UP, ME)
			gs.place_stone(built, StonePieces.CHANNEL, ME)
		if gs.skill_xp("building", ME) != one:
			problems.append("Taking up and building again on one cell pays once: %d" % gs.skill_xp("building", ME))
		gs.place_stone(built, StonePieces.TAKE_UP, ME)
		if gs.place_stone(built, StonePieces.CHANNEL, "player_2") == "" and gs.skill_xp("building", "player_2") != one:
			problems.append("Another player's first piece there pays them.")
	# Olympus markers use the same once-per-cell record.
	gs._pay_building("marker:2:4,5", ME)
	gs._pay_building("marker:2:4,5", ME)
	if gs.skill_xp("building", ME) != 2 * one:
		problems.append("A marker cell pays once: %d" % gs.skill_xp("building", ME))
	# A lab area space pays once: clearing it and fitting again gives none.
	var next: Dictionary = gs.lab_next_size()
	gs.credits = int(next.get("credits", 0))
	gs.crystal_ore = int(next.get("ore", 0))
	gs.give_lab_xp(gs.xp_for_level(20))
	var grown: String = gs.start_lab_grow()
	if grown == "":
		gs._finish_lab_build(int(gs.lab_build["done_day"]))
	else:
		problems.append("Lab grow: %s" % grown)
	var discipline: String = ""
	for d: String in gs.job_disciplines():
		if discipline == "" and gs.lab_fit_problem(d) == "":
			discipline = d
	if discipline == "":
		problems.append("No lab area to fit.")
	else:
		var before: int = gs.skill_xp("building", ME)
		gs.fit_lab_area(discipline, ME)
		if gs.skill_xp("building", ME) != before + one:
			problems.append("A new lab space pays: %d" % (gs.skill_xp("building", ME) - before))
		gs.lab_areas[discipline] = int(gs.lab_areas[discipline]) - 1
		gs._sync_lab_layout()
		if gs.fit_lab_area(discipline, ME) == "" and gs.skill_xp("building", ME) != before + one:
			problems.append("Fitting a space it had before pays nothing.")
	gs._pay_building("stone:9,9", "player_2")
	gs.guest_ids["guestkey"] = "player_2"
	gs._forget_a_guest([ME])
	if gs._built_paid.has("player_2"):
		problems.append("A guest who leaves takes their Building record with them.")
	_done(gs)
	return "\n".join(problems)


func test_a_guest_gives_no_xp_and_talks_only_once_a_day() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	FarmCommands.guest = true
	gs.add_skill_xp(ME, "stamina", 5, "walk_on_foot")
	gs.add_walk_distance(500.0, ME)
	FarmCommands.guest = false
	if gs.skill_xp("stamina", ME) != 0:
		problems.append("A guest's copy of the farm gives no XP: %d" % gs.skill_xp("stamina", ME))
	if gs.talked_today("lin", ME):
		problems.append("Not talked yet.")
	gs.talk_to_npc("lin", ME)
	if not gs.talked_today("lin", ME) or gs.talked_today("bram", ME):
		problems.append("talked_today follows talk_to_npc, per NPC.")
	GameClock.elapsed_days += 1.0
	if gs.talked_today("lin", ME):
		problems.append("A new day, a new talk.")
	if FarmCommands.SIDE_ACTIONS.find(&"talk_to_npc") < 0:
		problems.append("talk_to_npc must have its own wait flag so it never blocks a trade.")
	gs.add_walk_distance(40.0, "player_2")
	gs.add_rover_usage(40.0, "player_2")
	gs.talk_to_npc("bram", "player_2")
	gs._pay_building("stone:1,1", "player_2")
	gs.guest_ids["guestkey"] = "player_2"
	gs._forget_a_guest([ME])
	if gs._walk_m_left.has("player_2") or gs._drive_m_left.has("player_2") or gs._talked_on.has("player_2") or gs._built_paid.has("player_2"):
		problems.append("A guest who leaves takes their skill records with them.")
	_done(gs)
	return "\n".join(problems)


func test_the_host_counts_walking_and_not_jumps() -> String:
	var gs: GameStateScript = _state()
	var walkers: Node = (load("res://scripts/autoload/CoopWalkers.gd") as GDScript).new()
	walkers.farm = gs
	walkers.session = CoopSession
	var problems: Array[String] = []
	# 3 m in one second at 4 m/s is walking. A flood (16 m at once, or a speed-0 snap) is not.
	walkers.out[ME] = [2.0, 0.0, 0.0, 0.0, 0.0]
	walkers._heard_at[ME] = 1000
	walkers._on_walked(ME, [5.0, 0.0, 0.0, 0.0, 4.0], 2000)
	if not is_equal_approx(float(gs._walk_m_left.get(ME, 0.0)), 3.0) or walkers.out[ME][0] != 5.0:
		problems.append("A 3 m step counts: %s at %s" % [gs._walk_m_left, walkers.out.get(ME, [])])
	walkers._on_walked(ME, [21.0, 0.0, 0.0, 0.0, 4.0], 2100)
	if not is_equal_approx(float(gs._walk_m_left.get(ME, 0.0)), 3.0) or walkers.out[ME][0] > 25.0:
		problems.append("A 16 m flood is not walked: %s at %s" % [gs._walk_m_left, walkers.out.get(ME, [])])
	walkers._on_walked(ME, [25.0, 0.0, 0.0, 0.0, 0.0], 4000)
	if not is_equal_approx(float(gs._walk_m_left.get(ME, 0.0)), 3.0) or walkers.out[ME][0] > 25.0:
		problems.append("A speed-0 snap is not walked: %s at %s" % [gs._walk_m_left, walkers.out.get(ME, [])])
	# The host's own walker in an on-foot area counts too.
	walkers.enter_area(ME, "test_area", [0.0, 0.0, 0.0, 0.0, 0.0])
	walkers.area_moved("test_area", Vector3(2.0, 0.0, 0.0), 0.0, 3.0)
	if not is_equal_approx(float(gs._walk_m_left.get(ME, 0.0)), 5.0):
		problems.append("An area step counts on the host: %s" % [gs._walk_m_left])
	# A guest's step is counted for that guest when the host accepts the pose.
	walkers.out["player_2"] = [2.0, 0.0, 0.0, 0.0, 0.0]
	walkers._heard_at["player_2"] = 1000
	walkers._on_walked("player_2", [4.0, 0.0, 0.0, 0.0, 4.0], 2000)
	if not is_equal_approx(float(gs._walk_m_left.get("player_2", 0.0)), 2.0):
		problems.append("A guest's walk is counted for them: %s" % [gs._walk_m_left])
	walkers.free()
	_done(gs)
	return "\n".join(problems)


func test_unlock_with_only_requires_shows_under_each_skill() -> String:
	var gs: GameStateScript = _state()
	var unlocks: Dictionary = DataManager._records[&"skills"]["unlocks"]
	unlocks["test_attic"] = { "id": "test_attic", "display_name": "Attic", "requires": { "building": 20, "decorating": 10 } }
	var problems: Array[String] = []
	if not gs.skill_effects_text("building", ME).contains("Level 20: Attic") or not gs.skill_effects_text("decorating", ME).contains("Level 10: Attic"):
		problems.append("Listed under each skill it needs: %s / %s" % [gs.skill_effects_text("building", ME), gs.skill_effects_text("decorating", ME)])
	if gs.skill_effects_text("cooking", ME).contains("Attic") or gs.has_skill_unlock("test_attic", ME):
		problems.append("Not under other skills, and not held at level 1.")
	unlocks.erase("test_attic")
	_done(gs)
	return "\n".join(problems)


func test_steering_improves_with_driving_and_with_legacy_field_ops() -> String:
	var problems: Array[String] = []
	var base: GameStateScript = _state()
	var plain: float = base.skill_factor("steering_usage", ME)
	_done(base)
	var by_driving: GameStateScript = _state()
	by_driving.give_skill_xp("driving", by_driving.xp_for_level(30), ME)
	var driving: float = by_driving.skill_factor("steering_usage", ME)
	_done(by_driving)
	var by_field: GameStateScript = _state()
	by_field.give_skill_xp("field_ops", by_field.xp_for_level(30), ME)
	var field: float = by_field.skill_factor("steering_usage", ME)
	by_field.give_skill_xp("driving", by_field.xp_for_level(60), ME)
	var both: float = by_field.skill_factor("steering_usage", ME)
	_done(by_field)
	if not is_equal_approx(plain, 1.0):
		problems.append("Level 1 drives at the full drift: %s" % plain)
	if driving >= plain:
		problems.append("Driving must cut steering drift: %s" % driving)
	if not is_equal_approx(field, driving):
		problems.append("Field Ops at the same level cuts it the same (legacy): %s vs %s" % [field, driving])
	if both >= field:
		problems.append("The larger share of the two counts: %s vs %s" % [both, field])
	return "\n".join(problems)


func test_add_skill_xp_gives_and_counts_and_ignores_bad_input() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	gs.add_skill_xp(ME, "stamina", 7, "walk_on_foot")
	if gs.skill_xp("stamina", ME) != 7:
		problems.append("add_skill_xp must give the XP: %d" % gs.skill_xp("stamina", ME))
	if gs.action_counts.get(ME, {}).get("walk_on_foot", {}) != { "count": 1, "xp": 7 }:
		problems.append("The source must be counted: %s" % [gs.action_counts.get(ME, {})])
	gs.add_skill_xp(ME, "cooking", 3)
	if gs.skill_xp("cooking", ME) != 3 or gs.action_counts.get(ME, {}).has(""):
		problems.append("No source: XP given, nothing counted.")
	var before: Dictionary = gs.player_skill_xp.duplicate(true)
	gs.add_skill_xp(ME, "stamina", 0, "walk_on_foot")
	gs.add_skill_xp(ME, "stamina", -5, "walk_on_foot")
	gs.add_skill_xp(ME, "no_such_skill", 5, "walk_on_foot")
	gs.add_skill_xp(gs.MANAGER_ID, "stamina", 5, "walk_on_foot")
	if gs.player_skill_xp != before or gs.action_counts.get(ME, {}).get("walk_on_foot", {}).get("count", 0) != 1:
		problems.append("Bad input must change nothing: %s" % [gs.player_skill_xp])
	_done(gs)
	return "\n".join(problems)


func test_shuttle_npc_and_building_hooks_give_xp() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	# The shuttle: a paid, open booking (as test_shuttle books Deimos).
	gs.credits = 500
	gs.shuttle_licensed = true
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, Vector3(Shuttle.TERMINAL_AT.x, 0.5, Shuttle.TERMINAL_AT.y))
	GameClock.elapsed_days = 3.0 / 24.0
	var booked: String = gs.book_shuttle(Shuttle.DEIMOS, [ME])
	if booked != "" or gs.skill_xp("piloting", ME) != _xp("shuttle_trip"):
		problems.append("A booked trip gives Piloting XP: '%s', %d" % [booked, gs.skill_xp("piloting", ME)])
	_done(gs)
	# Talking: once per NPC per day. Lin and Bram are at the bay, as Bram's own services are.
	gs = _state()
	gs.rover_zone = gs.TUNNELS_ZONE
	gs.rover_lent = true
	var away: String = gs.talk_to_npc("bram", ME)
	if away == "" or gs.skill_xp("relationships", ME) != 0:
		problems.append("No Relationships XP while the rover is away from the bay: '%s'" % away)
	gs.rover_lent = false
	var commands: Node = (load("res://scripts/autoload/FarmCommands.gd") as GDScript).new()
	commands.state = gs
	var walkers: Node = (load("res://scripts/autoload/CoopWalkers.gd") as GDScript).new()
	walkers.farm = gs
	walkers.session = CoopSession
	commands.walkers = walkers
	walkers.out[ME] = [2.0, 0.0, 0.0, 0.0, 0.0]
	var on_foot: String = commands.execute(ME, &"talk_to_npc", ["bram"])
	if on_foot != "" or gs.skill_xp("relationships", ME) != _xp("talk_npc"):
		problems.append("Talking on foot is allowed: '%s', %d" % [on_foot, gs.skill_xp("relationships", ME)])
	walkers.out.erase(ME)
	walkers.riding[ME] = gs.ROVER
	var riding: String = commands.execute(ME, &"talk_to_npc", ["lin"])
	if riding != "" or gs.skill_xp("relationships", ME) != 2 * _xp("talk_npc"):
		problems.append("Talking while riding is allowed: '%s'" % riding)
	walkers.free()
	commands.free()
	gs.talk_to_npc("lin", ME)
	gs.talk_to_npc("lin", ME)
	if gs.skill_xp("relationships", ME) != 2 * _xp("talk_npc"):
		problems.append("Talking twice in a day counts once: %d" % gs.skill_xp("relationships", ME))
	var saved: Dictionary = gs.farm_to_dict()
	_done(gs)
	gs = _state()
	var problem: String = gs.farm_from_dict(saved)
	if problem != "":
		problems.append(problem)
	gs.talk_to_npc("lin", ME)
	gs.talk_to_npc("bram", ME)
	GameClock.elapsed_days += 1.0
	gs.talk_to_npc("lin", ME)
	if gs.skill_xp("relationships", ME) != 3 * _xp("talk_npc"):
		problems.append("Another NPC, and the next day, count again: %d" % gs.skill_xp("relationships", ME))
	if _xp("gift_npc") <= 0 or DataManager.get_record(&"skills", "gift_npc", "xp_sources").get("skill", "") != "relationships":
		problems.append("gift_npc is a Relationships source.")
	_done(gs)
	# Building: a stone piece built somewhere free gives Building XP; taking it up gives none.
	gs = _state()
	gs.stone = 1000
	var built: Vector3i = Vector3i(0, -1, 0)
	for x: int in range(40, 120, 4):
		for z: int in [40, 60, 80]:
			if built.y == -1 and gs.place_stone(Vector3i(x, 0, z), StonePieces.CHANNEL) == "":
				built = Vector3i(x, 0, z)
	if built.y == -1:
		problems.append("No free cell to build on.")
	elif gs.skill_xp("building", ME) != _xp("place_structure"):
		problems.append("Building a piece gives Building XP: %d" % gs.skill_xp("building", ME))
	elif gs.place_stone(built, StonePieces.TAKE_UP) != "" or gs.skill_xp("building", ME) != _xp("place_structure"):
		problems.append("Taking a piece up gives no Building XP.")
	_done(gs)
	return "\n".join(problems)


func test_overnight_flights_give_piloting_once_per_flyer() -> String:
	var expedition := preload("res://tests/test_expeditions.gd").new()
	var gs: GameStateScript = expedition._state()
	var party: Array[String] = [ME, expedition.GUEST]
	expedition._take(gs, [ME] as Array[String])
	var why: String = expedition._book(gs, party, expedition._fitting_day())
	var problems: Array[String] = []
	for flyer: String in party:
		if why != "" or gs.skill_xp("piloting", flyer) != _xp("shuttle_trip"):
			problems.append("Expedition Piloting for %s: %d (%s)." % [flyer, gs.skill_xp("piloting", flyer), why])
	expedition._done(gs)
	var haul := preload("res://tests/test_long_haul_booking.gd").new()
	gs = haul._state()
	var day: float = haul._open_day()
	if haul._book(gs, day, 0) == "" or gs.skill_xp("piloting", ME) != 0:
		problems.append("A refused fare must give no Piloting XP.")
	why = haul._book(gs, day)
	if why != "" or gs.skill_xp("piloting", ME) != _xp("shuttle_trip"):
		problems.append("Belt haul Piloting: %d (%s)." % [gs.skill_xp("piloting", ME), why])
	haul._done(gs)
	return "\n".join(problems)


func test_ways_to_train_come_from_the_data() -> String:
	var problems: Array[String] = []
	if "brush out old shapes" not in GameState.skill_ways_text("archaeology"):
		problems.append("Missing brush lesson.")
	var earthworks: String = GameState.skill_ways_text("earthworks")
	if GameState.skill_ways_text("husbandry").count("adjust an egg catcher") != 1:
		problems.append("Expected one nest lesson.")
	if GameState.skill_ways_text("relationships").count("return a lost mug") != 1:
		problems.append("Expected one mug lesson.")
	if earthworks.count("open a knock-knock stone") != 1:
		problems.append("Expected one knock-knock stone lesson.")
	var grouped: Dictionary = DataManager.get_value(&"skills", "ways_groups")
	for skill: Dictionary in DataManager.get_records(&"skills", "skills"):
		if grouped.has(skill.id):
			continue
		var ways: String = GameState.skill_ways_text(skill.id).trim_prefix("Ways to train: ")
		var listed: PackedStringArray = ways.split(", ")
		for way: String in listed:
			if way.ends_with(".") or way.ends_with("common)") or way.ends_with("rare)") or way.ends_with("legendary)") or way.left(1) != way.left(1).to_lower():
				problems.append("%s lists %s." % [skill.id, way])
	if GameState.skill_ways_text("made_up") != "Ways to train: coming soon":
		problems.append("A skill with no source: %s" % GameState.skill_ways_text("made_up"))
	if GameState.skill_ways_text("driving") != "Ways to train: ride a board or scooter on paths, drive the rovers, drive down to level 2 of the Olympus Mons caves (once a day from level 30), drive down to level 4 of the Colony Mine (once a day from level 30)":
		problems.append("Driving: %s" % GameState.skill_ways_text("driving"))
	if not GameState.skill_ways_text("relationships").contains("give gifts") or GameState.skill_ways_text("relationships").contains("coming soon"):
		problems.append("Relationships: %s" % GameState.skill_ways_text("relationships"))
	# Every skill with an XP source shows a real line, from the source's own how text.
	for source: Dictionary in DataManager.get_records(&"skills", "xp_sources"):
		if str(source.get("how", "")) == "":
			problems.append("Source %s has no how text." % source.get("id", "?"))
		elif not grouped.has(source["skill"]) and not GameState.skill_ways_text(str(source["skill"])).contains(GameState.skill_way(source)):
			problems.append("%s's ways miss %s." % [source["skill"], source["how"]])
	if not GameState.skill_milestone_text("cooking", "nobody_here").begins_with("Level 10: "):
		problems.append("The next milestone at level 1 is level 10's: %s" % GameState.skill_milestone_text("cooking", "nobody_here"))
	return "\n".join(problems)


func test_clear_icefish_is_named_once_with_the_other_fish() -> String:
	var ways := GameState.skill_ways_text("fishing")
	for line: String in ways.split(TrainingWays.DOT):
		if line.begins_with("Land a fish with a name of its own") and line.contains("a clear icefish") and ways.to_lower().count("icefish") == 1:
			return ""
	return "Check the clear icefish in the fishing list: " + ways


## A skill with many ways shows a line for each kind of activity. Every way has its kind, and every
## kind has a way.
func test_many_ways_to_train_come_in_groups() -> String:
	var problems: Array[String] = []
	var grouped: Dictionary = DataManager.get_value(&"skills", "ways_groups")
	for id: String in ["taming", "hand_mining", "fishing", "fabrication", "decorating"]:
		if not grouped.has(id):
			problems.append("%s has no groups." % id)
	for id: String in grouped:
		var text: String = GameState.skill_ways_text(id)
		var lines: PackedStringArray = text.split("\n")
		if lines[0] != "Ways to train:" or lines.size() < 4 or lines.size() > 12:
			problems.append("%s needs a few lines: %s" % [id, text])
		var used: Dictionary[int, bool] = {}
		for source: Dictionary in DataManager.get_records(&"skills", "xp_sources"):
			if source["skill"] != id:
				continue
			var way: String = GameState.skill_way(source)
			var kind: int = (grouped[id] as Array).find_custom(func(group: Dictionary) -> bool:
				return RegEx.create_from_string(group["like"]).search(way) != null)
			used[kind] = true
			if kind < 0:
				problems.append("%s: no group takes \"%s\"." % [id, way])
				continue
			var found: RegExMatch = RegEx.create_from_string(grouped[id][kind]["like"]).search(way)
			var start: String = str(grouped[id][kind]["say"]).replace("{place}", found.get_string("place"))
			var said: bool = false
			for line: String in lines:
				var what: String = found.get_string("what")
				said = said or (line.contains(start) and (what == "" or line.contains(what)))
			if not said:
				problems.append("%s misses \"%s\"." % [id, way])
		for kind: int in (grouped[id] as Array).size():
			if not used.has(kind):
				problems.append("%s: nothing is in \"%s\"." % [id, grouped[id][kind]["say"]])
	var mining: String = GameState.skill_ways_text("hand_mining")
	if not mining.contains("Mine in the singing cave: drip stone, humming quartz, bell crystal, echo stone\n"):
		problems.append("Hand Mining: %s" % mining)
	# A way that no group knows keeps a line of its own.
	var lines: PackedStringArray = TrainingWays.lines(["mine ice", "sing a song"], [{ "say": "Mine", "like": "^mine (?<what>.+)$" }])
	if lines != PackedStringArray(["Mine: ice", "Sing a song"]):
		problems.append("An unknown way: %s" % [lines])
	return "\n".join(problems)


func test_skills_view_has_thirty_one_cards_in_a_scroll() -> String:
	var kept: Dictionary = SaveGame.snapshot()
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var view := SkillsUI.new()
	root.add_child(view)
	view.open()
	var problem: String = ""
	var cards: Array[PanelContainer] = []
	var headers: int = 0
	for child: Node in view._rows.get_children():
		if child is PanelContainer:
			cards.append(child as PanelContainer)
		elif child is Label and str(child.name).begins_with("Group_"):
			headers += 1
	if cards.size() != 33:
		problem = "The lab card and 32 skill cards (33): %d" % cards.size()
	elif headers != 6:
		problem = "A header per group: %d" % headers
	elif not view._scroll is ScrollContainer or not view._scroll.is_ancestor_of(view._rows):
		problem = "The cards sit in a ScrollContainer."
	elif view._scroll.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		problem = "The scroll is vertical only."
	elif view._scroll.is_ancestor_of(view._close_button) or view._scroll.is_ancestor_of(view._spend_row):
		problem = "CLOSE and SPEND sit outside the scroll."
	elif cards.any(func(card: PanelContainer) -> bool: return card.focus_mode != Control.FOCUS_ALL or card.get_node_or_null("FocusRing") == null):
		problem = "Every card takes focus with a ring."
	elif view.find_child("TotalLevelLabel", true, false) == null:
		problem = "TotalLevelLabel must still be there."
	elif view._scroll.custom_minimum_size.y > root.get_visible_rect().size.y * 0.75:
		problem = "The scroll is at most about 70 %% of the screen: %s" % view._scroll.custom_minimum_size.y
	root.remove_child(view)
	view.free()
	var back: String = SaveGame.restore(kept)
	return problem if problem != "" else back


func test_a_hello_with_every_skill_passes() -> String:
	var skills: Dictionary = {}
	for id: String in GameState.skill_ids():
		skills[id] = 1000
	if not CoopProfile.are_skills(skills):
		return "A hello with all %d skills must pass CoopProfile.are_skills." % skills.size()
	if CoopProfile.MOST_SKILLS < 40:
		return "MOST_SKILLS must leave room: %d" % CoopProfile.MOST_SKILLS
	# A real hello with the most skills the profile allows, ids as long as a text can be.
	var forty: Dictionary = {}
	for i: int in CoopProfile.MOST_SKILLS:
		forty[("%d_" % i).rpad(CoopSession.MAX_TEXT, "s")] = CoopProfile.MOST_XP
	if not CoopProfile.are_skills(forty):
		return "A profile of %d long-named skills must be valid." % forty.size()
	var message: Array = CoopSession.hello({ "key": "k".repeat(CoopProfile.KEY_BYTES), "skills": forty }, CoopProfile.no_record())
	var bytes: int = var_to_bytes(message).size()
	if bytes > CoopSession.MAX_HELLO_BYTES:
		return "A 40-skill hello with the largest record is %d bytes, over %d." % [bytes, CoopSession.MAX_HELLO_BYTES]
	if not message[4] is Dictionary or not CoopProfile.is_record(message[4]):
		return "The hello carries a record: %s" % [message[4]]
	if message[3] != forty:
		return "The hello carries the 40 skills."
	return ""


func test_protocol_is_bumped_for_the_new_skills() -> String:
	return "" if CoopSession.PROTOCOL >= 128 else "PROTOCOL must be at least 128: %d" % CoopSession.PROTOCOL


func test_every_skill_has_a_training_table_of_known_sources() -> String:
	var problems: Array[String] = []
	var warned: int = 0
	for id: String in GameState.skill_ids():
		var table: Variant = DataManager.get_record(&"skills", id, "skills").get("training")
		if not table is Array:
			problems.append("%s has no training table." % id)
			continue
		var last: int = 0
		for tier: Variant in table:
			var row: Dictionary = tier
			var source: Dictionary = DataManager.get_record(&"skills", str(row.get("source", "")), "xp_sources")
			if source.is_empty() or source.get("skill", "") != id:
				problems.append("%s training names source '%s' that is not its own." % [id, row.get("source", "")])
			elif not is_equal_approx(float(row.get("xp", 0)), float(source.get("xp", -1))):
				problems.append("%s training xp for %s is %s, the source is %s." % [id, row.get("source", ""), row.get("xp", ""), source.get("xp", "")])
			if int(row.get("min_level", 0)) < last or int(row.get("min_level", 0)) < 1 or float(row.get("xp", 0)) <= 0.0:
				problems.append("%s training row is out of order or has no XP." % id)
			last = int(row.get("min_level", 0))
		if not GameState.training_gaps(id).is_empty():
			warned += 1
	# Ryan's rule (a new activity every 2 to 5 levels, never ten of the same)
	# is a warning while the skills are still coming soon.
	if warned > 0:
		print("  [warn] %d of %d skills have a ten-level band with fewer than two training sources." % [warned, GameState.skill_ids().size()])
	return "\n".join(problems)


func test_training_gaps_flag_a_band_with_one_source() -> String:
	var two: Array = [{ "min_level": 1, "xp": 5, "source": "a" }, { "min_level": 1, "xp": 5, "source": "b" }]
	var late: Array = [{ "min_level": 1, "xp": 5, "source": "a" }, { "min_level": 25, "xp": 9, "source": "b" }]
	var one: Array = [{ "min_level": 1, "xp": 5, "source": "a" }]
	if not GameState.training_gaps_in(two).is_empty():
		return "Two sources from level 1 leave no gap."
	if GameState.training_gaps_in(late) != (["1-10", "11-20"] as Array[String]):
		return "A second source from level 25 leaves bands 1-10 and 11-20: %s" % [GameState.training_gaps_in(late)]
	if GameState.training_gaps_in(one).size() != 10 or GameState.training_gaps_in([]).size() != 10:
		return "One source or none leaves all ten bands."
	return ""


func test_an_unlock_can_need_two_skills() -> String:
	var gs: GameStateScript = _state()
	var unlocks: Dictionary = DataManager._records[&"skills"]["unlocks"]
	unlocks["test_loft"] = { "id": "test_loft", "display_name": "Loft", "skill": "building", "level": 50, "requires": { "building": 50, "decorating": 30 } }
	var problem: String = ""
	gs.player_skill_xp = { ME: {} }
	gs.give_skill_xp("building", gs.xp_for_level(50), ME)
	if gs.has_skill_unlock("test_loft", ME):
		problem = "Building 50 alone opened the loft."
	gs.give_skill_xp("decorating", gs.xp_for_level(30), ME)
	if problem == "" and not gs.has_skill_unlock("test_loft", ME):
		problem = "Building 50 and Decorating 30 did not open it."
	if problem == "" and gs.skills_meet({ "no_such_skill": 1 }, ME):
		problem = "An unknown skill held."
	unlocks.erase("test_loft")
	_done(gs)
	return problem


## Every way of a grouped skill fits one group and no more. A group that takes anything would swallow
## a new row without anyone seeing, so no group takes a made-up way: one nobody has written, alone or
## after a first word that two of the skill's groups share.
func test_no_group_of_ways_swallows_a_new_row() -> String:
	var problems: Array[String] = []
	var grouped: Dictionary = DataManager.get_value(&"skills", "ways_groups")
	for id: String in ["scavenging", "cooking", "husbandry", "mechanics", "trading", "prospecting", "hydroponics"]:
		if not grouped.has(id):
			problems.append("%s has no groups." % id)
	for id: String in grouped:
		var likes: Array[RegEx] = []
		for group: Dictionary in grouped[id]:
			likes.append(RegEx.create_from_string(str(group["like"])))
		var firsts: Dictionary[String, Dictionary] = {}
		for source: Dictionary in DataManager.get_records(&"skills", "xp_sources"):
			if source["skill"] != id:
				continue
			var way: String = GameState.skill_way(source)
			var taken: Array[int] = []
			for kind: int in likes.size():
				if likes[kind].search(way) != null:
					taken.append(kind)
			if taken.size() != 1:
				problems.append("%s: \"%s\" is in %d groups." % [id, way, taken.size()])
				continue
			var first: String = way.get_slice(" ", 0)
			if not firsts.has(first):
				firsts[first] = {}
			firsts[first][taken[0]] = true
		var made_up: Array[String] = ["zzqx", "zzqx: zzqx"]
		for first: String in firsts:
			if firsts[first].size() > 1:
				for rest: String in ["zzqx", "a zzqx", "the zzqx", "up zzqx"]:
					made_up.append("%s %s" % [first, rest])
		for way: String in made_up:
			for kind: int in likes.size():
				if likes[kind].search(way) != null:
					problems.append("%s: \"%s\" takes anything, such as \"%s\"." % [id, grouped[id][kind]["say"], way])
	return "\n".join(problems)
