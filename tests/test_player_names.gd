extends "res://tests/coop_net.gd"
## The name each player picked on the character screen, wherever a player is named.

const TWO: Array[String] = ["player_1", "player_2"]


## Runs `check` with these players in and these names picked on the real farm.
func _named(names: Dictionary, check: Callable) -> String:
	var players: Array[String] = CoopSession.players.duplicate()
	var loadouts: Dictionary = GameState.player_loadouts.duplicate(true)
	CoopSession.players.assign(names.keys())
	GameState.player_loadouts = {}
	for player_id: String in names:
		if names[player_id] != "":
			GameState.player_loadouts[player_id] = { "name": names[player_id], "parts": {} }
	var problem: String = check.call()
	CoopSession.players.assign(players)
	GameState.player_loadouts = loadouts
	return problem


func test_a_picked_name_is_shown_and_the_number_until_then() -> String:
	return _named({ "player_1": "Ada", "player_2": "" }, func() -> String:
		var got: Array[String] = [CoopUI.player_name("player_1"), CoopUI.player_name("player_2"), CoopUI.player_name("rover_1"), CoopUI.player_name("player_9")]
		if got != (["Ada", "PLAYER 2", "ROVER 1", "PLAYER 9"] as Array[String]):
			return "Got %s" % [got]
		var in_bed: Array[String] = ["player_2"]
		var strip: String = CoopUI.strip_text(TWO, "player_2", false, false, in_bed)
		var driving: String = CoopUI.strip_text(TWO, "player_2", false, false, [] as Array[String], "player_1")
		var roster: String = CoopUI.players_text(TWO, "player_2", {}, false, null)
		if not "STILL UP: ADA" in strip or not "ADA IS DRIVING" in driving or roster != "ADA  HOST\nPLAYER 2  YOU":
			return "Got %s | %s | %s" % [strip, driving, roster]
		return "" if Cosmetics.name_tag_text(GameState, "player_1").begins_with("Ada") and Cosmetics.name_tag_text(GameState, "player_2").begins_with("PLAYER 2") else "The tag says the same")


func test_two_players_with_one_name_can_be_told_apart() -> String:
	return _named({ "player_1": "Ada", "player_2": "ada", "player_3": "Bo" }, func() -> String:
		var got: Array[String] = [CoopUI.player_name("player_1"), CoopUI.player_name("player_2"), CoopUI.player_name("player_3")]
		return "" if got == (["Ada (1)", "ada (2)", "Bo"] as Array[String]) else "Got %s" % [got])


func test_a_name_can_not_pass_for_another_player() -> String:
	for name: String in ["PLAYER 1", "player_1", "Player  1", "player1"]:
		var problem: String = _named({ "player_1": "", "player_2": name }, func() -> String:
			return "" if CoopUI.player_name("player_2") == "PLAYER 2" else "'%s' gave %s" % [name, CoopUI.player_name("player_2")])
		if problem != "":
			return problem
	return _named({ "player_2": "Player One" }, func() -> String: return "" if CoopUI.player_name("player_2") == "Player One" else "That is a name")


## Typed by a stranger: markup, format marks, line breaks, far too long, or nothing.
func test_a_hostile_name_is_only_ever_text() -> String:
	return _named({ "player_1": "", "player_2": "[b]%s %d{0}\n\u2028\u202E" + "x".repeat(200) }, func() -> String:
		var shown: String = CoopUI.player_name("player_2")
		if shown.length() > Loadout.MAX_NAME or "[" in shown or "\n" in shown or "\u2028" in shown or "\u202E" in shown or not "%s %d" in shown:
			return "Not made safe: '%s'" % shown
		var farm: Node = GameStateScript.new()
		farm.build_registry()
		farm.player_loadouts = GameState.player_loadouts
		var said: Array[String] = []
		farm.phone_message.connect(func(text: String) -> void: said.append(text))
		var scenes: Node = load("res://scripts/autoload/CoopScenes.gd").new()
		scenes.farm = farm
		scenes._say("player_2", scenes.JOINED_LINE)
		scenes.free()
		farm.free()
		var lines: Dictionary = {
			"line": said[0], "strip": CoopUI.strip_text(TWO, "player_1", true, false, [] as Array[String], "player_2"),
			"roster": CoopUI.players_text(TWO, "player_1", {}, true, null),
			"watch": CoopWatch.label_text(shown, ["", 0, 0.5, "", false]),
			"shuttle": "\n".join(ShuttleUI.lines(1.0, true, [shown] as Array[String])),
			"auditors": GameState.master_audit_auditors_text(TWO),
		}
		for where: String in lines:
			if not shown.to_upper() in str(lines[where]).to_upper():
				return "%s must hold the name as typed: %s" % [where, lines[where]]
		return "")


func test_the_farm_gives_the_name_and_a_returning_friend_keeps_it() -> String:
	var host: Node = _host()
	var farm: Node = host.commands.state
	var scenes: Node = load("res://scripts/autoload/CoopScenes.gd").new()
	scenes.start(host, farm)
	var said: Array[String] = []
	farm.phone_message.connect(func(text: String) -> void: said.append(text))
	var guest: Node = _guest(host)
	var got: Array = _request(guest, &"set_loadout", ["Ada", Loadout.encode(Loadout.default_parts())])
	_until(func() -> bool: return not got.is_empty())
	guest.leave()
	_until(func() -> bool: return host.players.size() == 1)
	guest.join(LOCAL, host.port())
	_until(func() -> bool: return host.players.size() == 2)
	var same: bool = guest.commands.state.local_player_id == "player_2" and host.players == TWO
	scenes.free()
	return _finish("" if got == [""] and same and said == (["PLAYER 2 joined.", "Ada left.", "Ada joined."] as Array[String]) else "Got %s, %s, %s" % [got, said, host.players])
