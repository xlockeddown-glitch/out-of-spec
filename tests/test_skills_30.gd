extends RefCounted
## Slice 319: thirty skills in six groups, each with a description and four
## milestones; Driving owns steering drift with Field Ops as its legacy skill;
## add_skill_xp; the shuttle, NPC, drive and building hooks; the skills view's
## scroll; a hello with every skill; the protocol pin. Every GameState is freed
## and the clock is put back.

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


func test_thirty_skills_each_have_a_group_a_description_and_four_milestones() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	var ids: Array[String] = gs.skill_ids()
	var expected := "calibration uncertainty robotics metrology_theory husbandry agronomy hydroponics taming cooking fishing field_ops earthworks driving piloting prospecting hand_mining building spelunking climbing navigation suit_ops bypass electrics scavenging archaeology stamina mechanics fabrication trading relationships".split(" ")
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
		if levels != ([10, 30, 60, 99] as Array[int]):
			problems.append("%s milestones are at %s." % [id, levels])
	_done(gs)
	return "\n".join(problems)


func test_an_old_save_loads_with_the_new_skills_at_zero_and_the_old_xp_kept() -> String:
	var gs: GameStateScript = _state()
	gs.player_skill_xp = { ME: { "calibration": 500, "field_ops": 300, "agronomy": 40 } }
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var other: GameStateScript = _state()
	var problem: String = other.farm_from_dict(data)
	if problem == "":
		if other.skill_xp("calibration", ME) != 500 or other.skill_xp("field_ops", ME) != 300 or other.skill_xp("agronomy", ME) != 40:
			problem = "The old XP changed on load: %s" % [other.player_skill_xp.get(ME, {})]
		for id: String in ["driving", "piloting", "building", "relationships", "stamina", "cooking"]:
			if other.skill_xp(id, ME) != 0 or other.skill_level(id, ME) != 1:
				problem = "New skill %s must start at 0 XP." % id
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
	# Talking: once per NPC per day.
	gs = _state()
	gs.talk_to_npc("lin", ME)
	gs.talk_to_npc("lin", ME)
	if gs.skill_xp("relationships", ME) != _xp("talk_npc"):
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


func test_ways_to_train_come_from_the_data() -> String:
	var problems: Array[String] = []
	if GameState.skill_ways_text("cooking") != "Ways to train: coming soon":
		problems.append("A skill with no source: %s" % GameState.skill_ways_text("cooking"))
	if GameState.skill_ways_text("driving") != "Ways to train: drive the rovers":
		problems.append("Driving: %s" % GameState.skill_ways_text("driving"))
	if not GameState.skill_ways_text("relationships").contains("give gifts"):
		problems.append("Relationships: %s" % GameState.skill_ways_text("relationships"))
	if not GameState.skill_milestone_text("cooking", "nobody_here").begins_with("Level 10: "):
		problems.append("The next milestone at level 1 is level 10's: %s" % GameState.skill_milestone_text("cooking", "nobody_here"))
	return "\n".join(problems)


func test_skills_view_has_thirty_cards_in_a_scroll() -> String:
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
	if cards.size() != 31:
		problem = "The lab card and 30 skill cards: %d" % cards.size()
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
	return ""


func test_protocol_is_bumped_for_the_new_skills() -> String:
	return "" if CoopSession.PROTOCOL == 115 else "PROTOCOL must be 115: %d" % CoopSession.PROTOCOL
