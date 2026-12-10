extends "res://tests/coop_net.gd"
## Slice 261: Odalys's story quest "The Station's Last Log" (docs/design/zones.md section 10.3):
## offered once a player has reached Phobos, done by reading the old log on the research
## desk in the Phobos hub (GameState.read_station_log, a farm command a player on a moon may use).

const HOST: String = "player_1"
const GUEST: String = "player_2"
const QUEST: String = "stations_last_log"


func _state(place: String) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(261261)
	gs.local_player_id = HOST
	gs.player_places[HOST] = [place, 0]
	return gs


func _reached(gs: GameStateScript, who: String) -> void:
	gs.action_counts[who] = { "reached_phobos": { "count": 1, "xp": 0 } }


func _offered(gs: GameStateScript) -> bool:
	return gs.quest_state.has(QUEST)


func test_the_quest_is_data_that_passes() -> String:
	if not DataManager.has_record(&"quests", &"stations_last_log", "quests"):
		return "data/quests.json has no stations_last_log."
	var quest: Dictionary = DataManager.get_record(&"quests", &"stations_last_log", "quests")
	var problem: String = QuestEngine.data_problem(quest)
	if problem != "":
		return "Data problem: %s" % problem
	if str(quest.get("kind", "")) != "story" or str(quest.get("giver", "")) != "odalys" or str(quest.get("zone", "")) != "phobos":
		return "A Phobos story quest from Odalys."
	var steps: Array = quest.get("steps", [])
	if steps.size() != 1 or str((steps[0] as Dictionary).get("counter", "")) != "read_station_log":
		return "One read_station_log step."
	var rewards: Dictionary = quest.get("rewards", {})
	if int(rewards.get("quest_points", 0)) != 1 or int(rewards.get("lab_xp", 0)) <= 0:
		return "It pays a quest point and lab XP."
	for line: String in [str(quest.get("offer_line", "")), str(rewards.get("phone", ""))]:
		if line == "" or QuestEngine.phone_line(line) == line:
			return "The line '%s' is not in dialogue_dispatches.json." % line
	return ""


func test_offered_only_after_reaching_phobos() -> String:
	var gs: GameStateScript = _state(Shuttle.PHOBOS)
	var present: Array[String] = [HOST]
	QuestEngine.update(gs, present)
	var before: bool = _offered(gs)
	_reached(gs, HOST)
	QuestEngine.update(gs, present)
	var after: bool = _offered(gs)
	gs.free()
	if before:
		return "Not offered before a player has reached Phobos."
	if not after:
		return "Offered once a player has reached Phobos."
	return ""


func test_the_log_is_refused_off_phobos_and_counts_nothing() -> String:
	var gs: GameStateScript = _state(ZonePresence.FARM)
	var farm: String = gs.read_station_log(HOST)
	gs.player_places[HOST] = [Shuttle.DEIMOS, 0]
	var deimos: String = gs.read_station_log(HOST)
	var counted: int = gs.action_count("read_station_log", HOST)
	gs.free()
	if farm == "" or deimos == "":
		return "Refused off Phobos: '%s' '%s'" % [farm, deimos]
	if counted != 0:
		return "A refused read counts nothing."
	return ""


func test_reading_on_phobos_finishes_the_quest_and_pays_once() -> String:
	var gs: GameStateScript = _state(Shuttle.PHOBOS)
	var present: Array[String] = [HOST]
	_reached(gs, HOST)
	QuestEngine.update(gs, present)
	var problem: String = ""
	var xp_before: int = gs.lab_xp
	if QuestEngine.is_done(gs, QUEST):
		problem = "Not done before a read."
	else:
		var why: String = gs.read_station_log(HOST)
		QuestEngine.update(gs, present)
		if why != "" or gs.action_count("read_station_log", HOST) != 1:
			problem = "The read counts for the reader: '%s'" % why
		elif not QuestEngine.is_done(gs, QUEST):
			problem = "The read finishes the quest."
		elif gs.lab_xp - xp_before <= 0 or QuestEngine.points_of(gs, HOST) != 1:
			problem = "It pays lab XP and 1 quest point: %d XP, %d points" % [gs.lab_xp - xp_before, QuestEngine.points_of(gs, HOST)]
		else:
			var paid: int = gs.lab_xp - xp_before
			gs.read_station_log(HOST)
			QuestEngine.update(gs, present)
			if gs.lab_xp - xp_before != paid or QuestEngine.points_of(gs, HOST) != 1:
				problem = "It is paid once."
	gs.free()
	return problem


func test_the_desk_is_in_the_hub_and_keeps_its_distance() -> String:
	var scene: PackedScene = load(SceneSwitcher.PHOBOS_SCENE) as PackedScene
	var hub: PhobosHub = scene.instantiate() as PhobosHub
	(Engine.get_main_loop() as SceneTree).root.add_child(hub)
	var problem: String = ""
	if hub.desk_click == null or hub.desk_click.verb != "Read" or hub.desk_click.hint == "":
		problem = "The hub has a research desk to Read, with a hover line."
	elif hub.get_node_or_null("ResearchDesk") == null or hub.get_node_or_null("ResearchScreen") == null:
		problem = "The desk has a look: a body and a screen."
	else:
		var at: Vector3 = PhobosHub.SPOTS["Desk"]
		for other: String in PhobosHub.SPOTS:
			if other != "Desk" and Vector2(at.x - PhobosHub.SPOTS[other].x, at.z - PhobosHub.SPOTS[other].z).length() < 5.0:
				problem = "The desk is within 5 m of %s." % other
		if problem == "" and PhobosHub.DESK_LOG.ends_with("."):
			problem = "The last log entry stops mid-sentence."
	(Engine.get_main_loop() as SceneTree).root.remove_child(hub)
	hub.free()
	return problem


func test_it_is_a_command_for_a_player_on_a_moon_and_on_foot() -> String:
	if not &"read_station_log" in FarmCommands.ACTIONS or not &"read_station_log" in FarmCommands.ON_A_MOON:
		return "read_station_log must be a farm command a player on a moon may use."
	if not &"read_station_log" in CoopWalkers.ON_FOOT:
		return "read_station_log is on the on-foot list beside read_probe."
	if FarmCommands.problem(&"read_station_log", []) != "":
		return "read_station_log takes no arguments."
	return ""


func test_a_guests_read_goes_through_the_host() -> String:
	var host: Node = _host()
	var farm: GameStateScript = host.commands.state
	var guest: Node = _guest(host)
	farm.player_places[GUEST] = [Shuttle.PHOBOS, 0]
	var problem: String = ""
	var got: Array = _request(guest, &"read_station_log")
	_until(func() -> bool: return not got.is_empty())
	if got != [""] or farm.action_count("read_station_log", GUEST) != 1:
		problem = "The host counts the guest's read: %s" % [got]
	else:
		farm.player_places[GUEST] = [ZonePresence.FARM, 0]
		var away: Array = _request(guest, &"read_station_log")
		_until(func() -> bool: return not away.is_empty())
		if away.is_empty() or away == [""] or farm.action_count("read_station_log", GUEST) != 1:
			problem = "A guest not on Phobos is refused: %s" % [away]
	return _finish(problem)
