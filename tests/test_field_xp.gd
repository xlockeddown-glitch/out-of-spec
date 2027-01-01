extends "res://tests/coop_farm.gd"
## The bigger ways to train that open at level 30, paid once a day for each player (FieldXp), and the
## small perks at level 45 (slice 1187).

const HOST: String = GameState.HOST_PLAYER_ID
const GUEST: String = "player_2"
const Lamps: GDScript = preload("res://scripts/world/lamp_strings.gd")
const Mine: GDScript = preload("res://tests/test_colony_mine.gd")
const Lava: GDScript = preload("res://tests/test_lava_loose_basalt.gd")
const Aquifer: GDScript = preload("res://tests/test_flooded_aquifer.gd")
const Olympus: GDScript = preload("res://tests/test_olympus.gd")
const Pairs: GDScript = preload("res://tests/test_pairing.gd")
const Tank: GDScript = preload("res://tests/test_sentinel_tank.gd")
## The skills that got two bigger ways to train and a step at 45. The rest had a ladder already.
const SKILLS: Array[String] = ["field_ops", "earthworks", "driving", "piloting", "building", "spelunking",
	"climbing", "navigation", "suit_ops", "bypass", "electrics", "scavenging", "archaeology", "stamina",
	"relationships", "husbandry", "metrology_theory"]
## Every find a zone's floors can hold, for the events named "find:<zone>:<kind>".
var _finds: Dictionary = {
	"deimos": DeimosDepth.KINDS, "phobos": PhobosDepth.KINDS, "flooded_aquifer": AquiferDepth.KINDS_DEEP,
	"ice_caves": IceDepth.KINDS + IceDepth.DEEP_KINDS, "olympus_caves": OlympusDepth.KINDS,
	"colony_mine": MineDepth.KINDS + [MineDepth.CHARGE_FIND_KIND, MineDepth.CASE], "valles_marineris": VallesDepth.KINDS,
}

## How deep each zone goes.
var _depths: Dictionary = {
	"lava_tubes": ZoneDepth.MAX_DEPTH, "olympus_caves": OlympusDepth.MAX_DEPTH, "colony_mine": MineDepth.MAX_DEPTH,
	"flooded_aquifer": AquiferDepth.MAX_DEPTH, "valles_marineris": VallesDepth.MAX_DEPTH,
}


func _far_rows() -> Array:
	return DataManager.get_records(&"skills", "xp_sources").filter(func(row: Dictionary) -> bool: return row.has("on"))


func _farm(level: int = 30, who: Array = [HOST]) -> GameStateScript:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(384)
	farm.local_player_id = HOST
	_all_at(farm, level, who)
	return farm


func _all_at(farm: GameStateScript, level: int, who: Array = [HOST]) -> void:
	for id: String in who:
		var own: Dictionary = {}
		for skill: String in SKILLS:
			own[skill] = farm.xp_for_level(level)
		farm.player_skill_xp[id] = own


## Runs `body` on the morning of day `day`, as the host, and puts the clock back.
func _on(day: int, body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	var guest: bool = FarmCommands.guest
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 9.0)
	FarmCommands.guest = false
	var out: Variant = body.call()
	GameClock.elapsed_days = held
	FarmCommands.guest = guest
	return out if out is String else "The test stopped early."


## How often `source` was paid to `who` since `before` (XP of its skill), from the XP itself.
func _paid(farm: GameStateScript, source: String, who: String, before: int) -> bool:
	var row: Dictionary = DataManager.get_record(&"skills", source, "xp_sources")
	return farm.skill_xp(row.skill, who) - before >= int(row.xp)


func _xp(farm: GameStateScript, source: String, who: String = HOST) -> int:
	return farm.skill_xp(DataManager.get_record(&"skills", source, "xp_sources").skill, who)


## Makes `event` happen the way the game does, for the events that need no place set up.
func _happen(farm: GameStateScript, event: String, who: String) -> void:
	var part: PackedStringArray = event.replace("*", "1").split(":")
	match part[0]:
		"depth":
			farm._note_player_depth(who, part[1], int(part[2]))
		"drive":
			farm._note_zone_depth(part[1], int(part[2]), who)
		"fly":
			var party: Array[String] = [who]
			farm._fly_party(party, part[1], GameClock.elapsed_days + 1.0, false)
		"walk_into":
			farm.visit_walk_area(part[1], who)
		"walk_level":
			WalkAreaXp._level(farm, who, farm.walk_area_state(part[1]), int(part[2]), GameClock.get_day_index())
		"find", "probe_depth", "open_deimos_crate", "mine_crawl_stone_seam":
			farm._count_quest_action(who, ":".join(part))
		_:
			farm._award_xp(event, who)


# --- The data ------------------------------------------------------------------------

func test_each_flat_skill_has_two_new_ways_that_the_game_can_pay() -> String:
	var errors: Array[String] = []
	var ways: Dictionary = {}
	var ids: Array = DataManager.get_records(&"skills", "xp_sources").map(func(row: Dictionary) -> String: return row.id)
	var own: Array = ["shore_room", "clear_basalt", "aquifer_pump", "olympus_marker", "caught_spool", "start_pairing",
		"talk:hullabaloo", "talk:friend", "open_deimos_crate", "mine_crawl_stone_seam", "probe_depth:ice_caves:*"]
	for row: Dictionary in _far_rows():
		ways[row.skill] = ways.get(row.skill, 0) + 1
		if not str(row.how).ends_with("(once a day from level 30)"):
			errors.append("%s does not say when it pays: %s" % [row.id, row.how])
		var tiers: Array = DataManager.get_record(&"skills", row.skill, "skills").training.filter(
			func(tier: Dictionary) -> bool: return tier.source == row.id)
		if tiers.size() != 1 or int(tiers[0].min_level) != 30 or int(tiers[0].xp) != int(row.xp):
			errors.append("%s has the training rows %s." % [row.id, tiers])
		for event: String in row.on:
			var part: PackedStringArray = event.split(":")
			var real: bool = event in own or event in ids
			match part[0]:
				"find":
					real = part[2] == "*" or part[2] in _finds.get(part[1], [])
				"depth", "drive":
					real = int(part[2]) <= _depths.get(part[1], 0)
				"fly":
					real = part[1] in [Shuttle.DEIMOS, Shuttle.BELT, Shuttle.OUTER_MOONS]
				"walk_into", "walk_level":
					var area: WalkArea = WalkArea.get_area(part[1])
					real = area != null and (part.size() < 3 or int(part[2]) < area.levels.size())
			if not real:
				errors.append("%s waits for '%s', which never happens." % [row.id, event])
	for skill: String in SKILLS:
		if ways.get(skill, 0) != 2:
			errors.append("%s has %d new ways." % [skill, ways.get(skill, 0)])
	if ways.size() != SKILLS.size():
		errors.append("New ways for %s." % [ways.keys()])
	return "\n".join(errors)


# --- Paid once a day, from level 30 ---------------------------------------------------

func test_each_way_pays_once_a_day_from_level_30() -> String:
	var errors: Array[String] = []
	# These need a place set up and have their own tests below.
	var elsewhere: Array = ["far_shore_room", "far_basalt", "far_pump", "far_marker", "far_dome_spool", "far_pairing",
		"far_show_talk", "far_friend_talk"]
	for row: Dictionary in _far_rows():
		if row.id in elsewhere:
			continue
		for event: String in row.on:
			var farm: GameStateScript = _farm(29, [HOST, GUEST])
			for step: Array in [[10, 29, false], [10, 30, true], [10, 30, false], [11, 30, true], [12, 29, false]]:
				var run: String = _on(step[0], func() -> String:
					_all_at(farm, step[1], [GUEST])
					var before: int = _xp(farm, row.id, GUEST)
					var host: int = _xp(farm, row.id, HOST)
					# The area pays each level once a day, so the second try must not come from its own book.
					farm.walk_areas.clear()
					_happen(farm, event, GUEST)
					if _paid(farm, row.id, GUEST, before) != step[2]:
						errors.append("%s on %s, day %d at level %d: %d XP." % [row.id, event, step[0], step[1], _xp(farm, row.id, GUEST) - before])
					if _xp(farm, row.id, HOST) != host:
						errors.append("%s paid the host for the guest." % row.id)
					return "")
				if run != "":
					errors.append(run)
			farm.free()
	return "\n".join(errors)


func test_a_lift_past_a_level_counts_it_and_walking_is_not_driving() -> String:
	return _on(10, func() -> String:
		var farm: GameStateScript = _farm()
		var errors: Array[String] = []
		farm._note_zone_depth("olympus_caves", 3, HOST)
		if farm.action_count("today:far_drive_olympus", HOST) != 10:
			errors.append("Driving to level 3 did not count level 2.")
		farm.trip_on_foot = true
		farm._note_zone_depth("colony_mine", 5, HOST)
		if farm.action_counts[HOST].has("today:far_drive_mine"):
			errors.append("A trip on foot trained Driving.")
		farm.trip_on_foot = false
		farm._note_zone_depth("colony_mine", 3, HOST)
		if farm.action_counts[HOST].has("today:far_drive_mine"):
			errors.append("Level 3 paid for level 4.")
		FieldXp.note(farm, GameState.MANAGER_ID, "aquifer_pump")
		if farm.action_counts.has(GameState.MANAGER_ID):
			errors.append("The manager was paid.")
		FarmCommands.guest = true
		FieldXp.note(farm, GUEST, "aquifer_pump")
		FarmCommands.guest = false
		if farm.action_counts.has(GUEST):
			errors.append("A guest's own copy paid.")
		farm.free()
		return "\n".join(errors))


## The jobs themselves, done in their places: each pays its skill, and doing nothing does not.
func test_the_jobs_pay_where_they_are_done() -> String:
	var errors: Array[String] = []
	var tell: Callable = func(farm: GameStateScript, source: String, problem: String, before: int) -> void:
		if problem != "" or not _paid(farm, source, HOST, before):
			errors.append("%s: '%s', %d XP." % [source, problem, _xp(farm, source) - before])
	var mine: RefCounted = Mine.new()
	var spot: Array = mine._blocked_find(4)
	errors.append(_on(4, func() -> String:
		var gs: GameStateScript = mine._state()
		_all_at(gs, 30)
		gs.mine_props = 2
		mine._rover_at(gs, 1, MineDepth.rockfall_position(MineDepth.rockfall_in(MineDepth.layout(Mine.SEED, 1, 4), spot[2])))
		var before: int = _xp(gs, "far_shore_room")
		gs.shore_room("r9", 4, HOST)
		if _paid(gs, "far_shore_room", HOST, before):
			errors.append("A refused prop paid.")
		tell.call(gs, "far_shore_room", gs.shore_room(spot[2], 4, HOST), before)
		gs.free()
		return ""))
	var lava: RefCounted = Lava.new()
	var day: int = lava._day_with_fall(4, 2)
	errors.append(_on(day, func() -> String:
		var gs: GameStateScript = lava._state()
		_all_at(gs, 30)
		var data: Dictionary = ZoneDepth.layout(Lava.SEED, Lava.ZONE, 4, day)
		lava._rover_at(gs, 4, TunnelRock.at_in(data["grid"], data["fall"]["beside"]))
		var before: int = _xp(gs, "far_basalt")
		tell.call(gs, "far_basalt", gs.clear_loose_basalt(day, HOST), before)
		gs.free()
		return ""))
	var aquifer: RefCounted = Aquifer.new()
	errors.append(_on(4, func() -> String:
		var gs: GameStateScript = aquifer._state()
		_all_at(gs, 30)
		var at: Vector2 = AquiferDepth.pool_metres(AquiferDepth.pool_in(AquiferDepth.layout(Aquifer.SEED, 1, 4), "p0")).get_center()
		aquifer._rover_at(gs, 1, Vector3(at.x, 0.0, at.y))
		gs.pump_owned = true
		var before: int = _xp(gs, "far_pump")
		tell.call(gs, "far_pump", gs.use_pump("p0", 4, HOST), before)
		gs.free()
		return ""))
	errors.append(_on(4, func() -> String:
		var gs: GameStateScript = Olympus.new()._state()
		_all_at(gs, 30)
		gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, GameState.OLYMPUS_PAD)
		gs.move_rover_olympus(true, HOST)
		gs.rover_depth = 1
		gs.player_places[HOST] = [Olympus.ZONE, 1]
		var before: int = _xp(gs, "far_marker")
		tell.call(gs, "far_marker", gs.place_marker(HOST), before)
		gs.free()
		return ""))
	return "\n".join(errors.filter(func(line: String) -> bool: return line != ""))


func test_silk_from_a_tank_pays_the_player_but_not_for_a_robot() -> String:
	return Tank.new()._run(func(gs: GameStateScript) -> String:
		for robot: bool in [true, false]:
			_all_at(gs, 30)
			gs.enclosures.clear()
			gs.catch_species(Tank.SENTINEL)
			gs._tick_molt(gs.molt_days() * 1.1)
			var before: int = _xp(gs, "far_dome_spool")
			if not gs.collect_enclosure_spool(Tank.SENTINEL, HOST, robot):
				return "No spool."
			if _paid(gs, "far_dome_spool", HOST, before) == robot:
				return "A spool taken by %s gave %d XP." % ["a robot" if robot else "hand", _xp(gs, "far_dome_spool") - before]
		return "")


func test_talks_pay_with_the_show_s_people_and_with_a_friend() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		_all_at(farm, 30, [HOST, who])
		# Bram is no friend yet, then he is.
		for friend: bool in [false, true]:
			var before: int = _xp(farm, "far_friend_talk", who)
			farm._talked_on.clear()
			if farm.talk_to_npc("bram", who) != "":
				return "Bram is out of reach."
			if _paid(farm, "far_friend_talk", who, before) != friend:
				return "A chat with Bram, friend %s, gave %d XP." % [friend, _xp(farm, "far_friend_talk", who) - before]
			farm.npc_bonds[who]["bram"]["friendship"] = 50
		if farm.action_counts[who].has("today:far_show_talk"):
			return "Bram is not with the show."
		farm.player_places[who] = [Shuttle.HULLABALOO, 0]
		FieldXp._rows.clear()
		for id: String in Hullabaloo.PEOPLE:
			if farm.npc_reach_problem(id, who) == "":
				return "" if farm.talk_to_npc(id, who) == "" and farm.action_counts[who].has("today:far_show_talk") else "%s paid nothing." % id
		return "No one of the show is in reach.")


# --- Co-op and saves ------------------------------------------------------------------

func test_a_guest_who_starts_a_pair_is_paid_and_the_host_is_not() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		for id: String in farm.standard_ids():
			farm.get_sensor(id).error = 0.0
			farm.get_sensor(id).cal_due_day = 90
			farm.certificates[id] = { "id": "TEST-1", "standard_id": id, "day": 1, "due_day": 90 }
		farm.catch_species("cobalt_sentinel")
		for id: String in [HOST, who]:
			farm.player_places[id] = [ZonePresence.DOME, 0]
		for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
			farm.calibrate(id, HOST)
			farm.get_sensor(id).cal_due_day = 60
		_all_at(farm, 30, [HOST, who])
		var pairs: RefCounted = Pairs.new()
		var args: Array = [Pairs.CURLY, pairs._middle(Pairs.CURLY, Pairing.TEMPERATURE), pairs._middle(Pairs.CURLY, Pairing.HUMIDITY)]
		var before: Array[int] = [_xp(farm, "far_pairing", HOST), _xp(farm, "far_pairing", who)]
		var answer: Variant = _ask(guest, &"start_pairing", args)
		if answer != "":
			return "The guest's pair was refused: %s" % [answer]
		if not _paid(farm, "far_pairing", who, before[1]) or _xp(farm, "far_pairing", HOST) != before[0]:
			return "Guest %d XP, host %d XP." % [_xp(farm, "far_pairing", who) - before[1], _xp(farm, "far_pairing", HOST) - before[0]]
		var copy: GameStateScript = guest.commands.state
		_host_sync.send_farm()
		return "" if _both(func() -> bool: return copy.skill_xp("husbandry", who) == farm.skill_xp("husbandry", who)) else "The guest's copy has other XP.")


func test_a_save_keeps_what_was_paid_today() -> String:
	return _on(10, func() -> String:
		var farm: GameStateScript = _farm()
		farm._note_player_depth(HOST, "lava_tubes", 4)
		var other: GameStateScript = _farm(1)
		var problem: String = other.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
		if problem == "":
			var before: int = other.skill_xp("spelunking", HOST)
			if before != farm.skill_xp("spelunking", HOST):
				problem = "The save lost XP."
			other._note_player_depth(HOST, "lava_tubes", 4)
			if _paid(other, "far_lava_deep", HOST, before):
				problem = "Loading the game paid the same day twice."
		farm.free()
		other.free()
		return problem)


# --- The perks at 45 ------------------------------------------------------------------

func test_perks_at_45_do_what_they_say() -> String:
	return _on(10, func() -> String:
		var errors: Array[String] = []
		for level: int in [44, 45]:
			var late: bool = level == 45
			var farm: GameStateScript = _farm(level)
			farm.credits = 1000
			var rid: String = farm.rover_for(HOST)
			var liters: float = farm.rover_fuel_liters(rid)
			var charge: float = farm.rover_charge(rid)
			var plain: GameStateScript = _farm(1)
			var drop: Array = [RoverBattery.drained(charge, 1000.0 * (0.95 if late else 1.0)), RoverFuel.drained(liters, 1000.0 * (0.95 if late else 1.0), farm.rover_capacity(rid, HOST))]
			farm.add_rover_usage(1000.0, HOST, rid)
			if not is_equal_approx(farm.rover_charge(rid), drop[0]) or not is_equal_approx(farm.rover_fuel_liters(rid), drop[1]):
				errors.append("Level %d: battery %f, fuel %f, not %s." % [level, farm.rover_charge(rid), farm.rover_fuel_liters(rid), drop])
			for gs: GameStateScript in [farm, plain]:
				gs.set_meta(&"was", MechRules.condition(gs, "rover", gs.rover_for(HOST)))
				gs._wear_own_rover(HOST, 10.0)
				gs.set_meta(&"worn", float(gs.get_meta(&"was")) - MechRules.condition(gs, "rover", gs.rover_for(HOST)))
			if absf(float(farm.get_meta(&"worn")) - float(plain.get_meta(&"worn")) * (0.9 if late else 1.0)) > 0.001:
				errors.append("Level %d: digging wore %s, a beginner %s." % [level, farm.get_meta(&"worn"), plain.get_meta(&"worn")])
			var builds: RefCounted = load("res://tests/test_structures.gd").new()
			var scan: String = builds._scan()
			if scan != "":
				return scan
			var cell: Vector3i = builds._at(builds._room_cell())
			var site: Node = builds._make()
			_all_at(site, level)
			site.stone = 80
			site.credits = 200
			if site.place_structure(cell, "fence", 0) != "":
				errors.append("No fence.")
			site.structures[builds._room_cell()]["wear"] = 12
			_all_at(site, level)
			var credits: int = site.credits
			var why: String = site.repair_structure(cell, HOST)
			var price: int = maxi(1, roundi(Structures.repair_cost("fence") * (0.75 if late else 1.0)))
			if why != "" or credits - site.credits != price or (late and price == Structures.repair_cost("fence")):
				errors.append("Level %d: the repair cost %d, not %d. %s" % [level, credits - site.credits, price, why])
			site.free()
			for bed: Array in [["frontier_moss", 27, 30], ["rust_sand", 18, 20]]:
				var had: int = farm.credits
				var said: String = farm.buy_substrate(bed[0], HOST)
				if said != "" or had - farm.credits != bed[1 if late else 2]:
					errors.append("Level %d: %s cost %d. %s" % [level, bed[0], had - farm.credits, said])
			plain.free()
			farm.free()
		return "\n".join(errors))


func test_one_more_touch_is_neat_at_45() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		preload("res://tests/test_twelve_hundred_tall.gd").stand(farm, who, Lamps.AT)
		var day: int = GameClock.get_day_index()
		for row: Array in [[44, 0, "neat"], [44, 1, "done"], [45, 1, "neat"], [45, 2, "done"]]:
			farm.lamp_strings = {}
			_all_at(farm, row[0], [who])
			var job: Lamps = Lamps.new(Lamps.draw(farm.world_seed, day, 0))
			for i: int in 6 * job.faults + row[1]:
				job.touch(1)
			for lamp: int in job.dead.duplicate():
				job.swap(lamp)
			var reply: Dictionary = _ask(guest, &"mend_lamps", [day, 0, job.history, "neat"])
			if reply.get("grade") != row[2]:
				return "Electrics %d with %d touches over: %s." % [row[0], row[1], reply]
		return "")


## The sand bed's glimmer uses the better rate at once, at 45 and again at 60.
func test_the_sand_bed_takes_each_better_rate() -> String:
	var xp: Dictionary = GameState.player_skill_xp
	GameState.player_skill_xp = {}
	var who: String = GameState.local_player_id
	var view := OldShapesView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	var error: String = ""
	for row: Array in [[44, 1.0], [45, 1.25], [59, 1.25], [60, 1.5]]:
		GameState.give_skill_xp("archaeology", GameState.xp_for_level(row[0]) - GameState.skill_xp("archaeology", who), who)
		if view.rare_rate != row[1]:
			error = "At level %d the bed uses %s." % [row[0], view.rare_rate]
			break
	view.free()
	GameState.player_skill_xp = xp
	return error
