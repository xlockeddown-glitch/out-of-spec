extends RefCounted
## The four moon hubs' notice boards: under its own notice each lists the quests of its place
## (data/quests.json, `zone`) as the Lava Tubes' board does, then one line of the day. The
## same on the host's screen and a guest's. The farm, the clock and the guest flag are put back.

const HOST: String = "player_1"
const GUEST: String = "player_2"
## scene, the place's zone, the text key of its own notice, the key of its lines of the day.
const BOARDS: Array[Array] = [
	[SceneSwitcher.PHOBOS_SCENE, "phobos", "hub_board_log", "phobos_board_news"],
	[SceneSwitcher.DEIMOS_SCENE, "deimos", "deimos_board_notice", "deimos_board_news"],
	[SceneSwitcher.BELT_SCENE, "asteroid_belt", "belt_board_notice", "belt_board_news"],
	[SceneSwitcher.MOON_HUB_SCENE, "outer_moons", "moon_board_notice", "moon_board_news"],
]


## Runs `body` with each hub on screen; what it returns is told with the hub's zone.
func _on_each(body: Callable) -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var held: Dictionary = { "farm": GameState.quest_state, "own": GameState.player_quest_state, "local": GameState.local_player_id,
		"seed": GameState.world_seed, "days": GameClock.elapsed_days, "guest": FarmCommands.guest, "picking": root.physics_object_picking }
	var problems: PackedStringArray = []
	for board: Array in BOARDS:
		GameState.quest_state = {}
		GameState.player_quest_state = {}
		GameState.local_player_id = HOST
		var hub: PhobosHub = (load(board[0]) as PackedScene).instantiate() as PhobosHub
		root.add_child(hub)
		var out: Variant = await body.call(hub, board)
		root.remove_child(hub)
		hub.free()
		if not out is String:
			problems.append("%s: the test stopped early." % board[1])
		elif out != "":
			problems.append("%s: %s" % [board[1], out])
	GameState.quest_state = held["farm"]
	GameState.player_quest_state = held["own"]
	GameState.local_player_id = held["local"]
	GameState.world_seed = held["seed"]
	GameClock.elapsed_days = held["days"]
	FarmCommands.guest = held["guest"]
	root.physics_object_picking = held["picking"]
	return "\n".join(problems)


## Without the daily asks, which are up only while a player holds one.
func _quests_of(zone: String) -> Array[Dictionary]:
	return QuestEngine.quests().filter(func(quest: Dictionary) -> bool: return str(quest.get("zone", "")) == zone and not QuestEngine.is_daily(quest))


func _entry(quest: Dictionary, done: bool) -> Dictionary:
	return { "accepted": 1, "steps_done": [str(quest["steps"][0]["id"])] if done else [], "base": {}, "shown": {}, "players": [], "done": 2 if done else -1 }


## Puts every quest of `zone` under way, or done, for `player`: the farm's and their own.
func _set_all(zone: String, player: String, done: bool) -> void:
	GameState.quest_state = {}
	GameState.player_quest_state = { player: {} }
	for quest: Dictionary in _quests_of(zone):
		var own: bool = str(quest["scope"]) == QuestEngine.SCOPE_PLAYER
		(GameState.player_quest_state[player] if own else GameState.quest_state)[str(quest["id"])] = _entry(quest, done)


func test_each_board_lists_its_place_s_quests_as_they_stand() -> String:
	return await _on_each(func(hub: PhobosHub, board: Array) -> String:
		var quests: Array[Dictionary] = _quests_of(board[1])
		if quests.is_empty():
			return "The place has quests to list."
		for player: String in [HOST, GUEST]:
			GameState.local_player_id = player
			FarmCommands.guest = player == GUEST
			GameState.quest_state = {}
			GameState.player_quest_state = {}
			var text: String = hub._board_text()
			if not text.begins_with(Shuttle.text(board[2])):
				return "Its own notice comes first: %s" % text
			for quest: Dictionary in quests:
				if not text.contains("BOARD: %s. Not offered yet" % quest["title"]):
					return "%s is not offered yet: %s" % [quest["title"], text]
			_set_all(board[1], player, false)
			text = hub._board_text()
			for quest: Dictionary in quests:
				if not text.contains("BOARD: %s. Accepted. Next: %s" % [quest["title"], QuestEngine.step_text(quest["steps"][0])]):
					return "%s is under way, with its next step: %s" % [quest["title"], text]
			_set_all(board[1], player, true)
			text = hub._board_text()
			for quest: Dictionary in quests:
				if not text.contains("BOARD: %s. Done." % quest["title"]):
					return "%s is done: %s" % [quest["title"], text]
			if text.count("BOARD:") != quests.size():
				return "Only this place's quests: %s" % text
			# Another player's own quests are not this player's.
			_set_all(board[1], "player_9", true)
			GameState.quest_state = {}
			if hub._board_text().contains("Done."):
				return "A friend's own quests are not on this player's board."
		return "")


func test_a_board_shows_the_landing_ask_a_player_holds_today() -> String:
	return await _on_each(func(hub: PhobosHub, board: Array) -> String:
		GameClock.elapsed_days = 4.3
		for quest: Dictionary in QuestEngine.daily_quests():
			if str(quest.get("zone", "")) != board[1]:
				continue
			var line: String = "BOARD: %s." % quest["title"]
			if hub._board_text().contains(line):
				return "%s is not on the board while nobody asked it." % quest["title"]
			var entry: Dictionary = _entry(quest, false)
			GameState.player_quest_state = { HOST: { str(quest["id"]): entry } }
			entry["accepted"] = 4
			if hub._board_text().contains(line):
				return "Yesterday's ask is off the board."
			entry["accepted"] = 5
			if not hub._board_text().contains("%s Accepted. Next: %s" % [line, QuestEngine.step_text(quest["steps"][0])]):
				return "Today's ask is up with its step: %s" % hub._board_text()
			entry["done"] = 5
			if not hub._board_text().contains(line + " Done."):
				return "Done, the board says so."
			GameState.player_quest_state = {}
		return "")


func test_each_board_has_a_line_of_the_day() -> String:
	return await _on_each(func(hub: PhobosHub, board: Array) -> String:
		var lines: Variant = DataManager.get_value(Shuttle.TABLE, Shuttle.PATH + str(board[3]), [])
		if not lines is Array or (lines as Array).size() < 5:
			return "It has lines to choose from: %s" % [lines]
		GameState.world_seed = 77
		var before: String = ""
		var seen: Dictionary = {}
		for day: int in range(1, (lines as Array).size() + 1):
			GameClock.elapsed_days = float(day - 1) + 0.3
			var said: String = hub._board_text().get_slice(Shuttle.text("hub_board_today") % "", 1)
			if not said in lines or said == before:
				return "Day %d has a line of its own, not yesterday's: '%s'" % [day, said]
			GameClock.elapsed_days += 0.5
			if not hub._board_text().ends_with(said):
				return "The line is the day's, morning and evening."
			before = said
			seen[said] = true
		if seen.size() != (lines as Array).size():
			return "Every line comes round: %d of %d." % [seen.size(), (lines as Array).size()]
		return "")


func test_two_farms_and_two_moons_start_on_different_lines() -> String:
	var starts: Dictionary = {}
	for world_seed: int in range(1, 13):
		starts[PhobosHub.board_news("phobos_board_news", "phobos", world_seed, 1)] = true
	if starts.size() < 3:
		return "The seed picks where the lines start: %s" % [starts.keys()]
	return "" if PhobosHub.board_news("no_such_key", "phobos", 1, 1) == "" else "No lines, no news."


## The panel is painted once, so nothing on it may change.
func test_the_painted_board_never_changes() -> String:
	return await _on_each(func(hub: PhobosHub, board: Array) -> String:
		var painted: String = hub._board_painted()
		_set_all(board[1], HOST, true)
		GameClock.elapsed_days += 1.0
		return "" if painted == Shuttle.text(board[2]) and hub._board_painted() == painted else "The panel holds the short notice alone: %s" % painted)


## The board is read in the hint line at the foot of the screen, which grows up as the lines need.
func test_a_long_board_stays_on_the_screen() -> String:
	return await _on_each(func(hub: PhobosHub, board: Array) -> String:
		_set_all(board[1], HOST, false)
		hub.walker.global_position = hub._spots()["Board"]
		hub._read_notices()  # With a job open, the board shows its card first.
		var hint: Label = hub._hint
		if hint.text != hub._board_text():
			return "The board is read."
		await (Engine.get_main_loop() as SceneTree).process_frame
		await (Engine.get_main_loop() as SceneTree).process_frame
		var foot: float = hint.get_viewport_rect().size.y
		var rect: Rect2 = hint.get_global_rect()
		if hint.get_minimum_size().y <= 64.0:
			return "The test needs more lines than the hint's usual two."
		return "" if rect.end.y <= foot + 0.5 and rect.position.y >= 0.0 else "The lines run off the screen: %s of %f." % [rect, foot])


func test_a_row_behind_a_permit_says_which_lab_level_it_needs() -> String:
	var quest: Dictionary = { "id": "deimos_survey", "title": "Deimos Survey", "zone": "deimos", "gates": { "lab_gate": "expedition_permit" }, "offer": { "when": "always" } }
	var lines: Array[String] = NoticeBoard.lines([quest], {}, {}, "zone", "deimos")
	var level: int = GameState.lab_gate_level("expedition_permit")
	if level <= 0:
		return "The permit needs a lab level."
	var want: String = "BOARD: Deimos Survey. Not offered yet (lab level %d)." % level
	return "" if lines == [want] else "Got %s, wanted %s" % [lines, want]
