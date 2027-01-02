extends RefCounted
## Slice 1071: late rows of the actions menu and the phone wait until they are close enough to be a
## goal. Every one of them must come out again, and nothing in use may be hidden.

const HOST: String = "player_1"
const GUEST: String = "player_2"
const PATH: String = "user://test_within_reach.save"
const PhoneScene: PackedScene = preload("res://ui/field_phone_hud.tscn")
const LESSON: String = "masa_pulling_to_starboard"


## Runs `body` on a brand new farm on the morning of day 1, then puts everything back.
func _new_farm(body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot().duplicate(true)
	var local: String = GameState.local_player_id
	var guest: bool = FarmCommands.guest
	var opened: bool = SaveGame.farm_open
	var settings: String = GameSettings.path
	GameSettings.path = "user://test_within_reach_settings.cfg"
	GameSettings.reset()
	GameState.local_player_id = HOST
	FarmCommands.guest = false
	var out: Variant = SaveGame.start_new(PATH)
	SaveGame.farm_open = false
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 9.0)
	if out == "":
		out = await body.call()
	SaveGame.restore(held)
	SaveGame.farm_open = opened
	GameState.local_player_id = local
	FarmCommands.guest = guest
	for file: String in [PATH, PATH + ".bak", PATH + ".tmp", GameSettings.path]:
		DirAccess.remove_absolute(file)
	GameSettings.path = settings
	GameSettings.reset()
	return out if out is String else "The test stopped early or did not return a String."


func _actions() -> Array[StringName]:
	var menu := ActionsMenuUI.new(ActionsMenuUI.farm_actions())
	var out: Array[StringName] = []
	for row: Dictionary in menu.rows():
		out.append(row.action)
	menu.free()
	return out


func _day(day: int) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 9.0)


func _lab(level: int) -> void:
	while GameState.lab_level() < level:
		GameState.lab_xp += 50


func _count(source: String, who: String = GUEST) -> void:
	GameState.action_counts.get_or_add(who, {})[source] = {"count": 1, "xp": 0}


func _ask(id: String, who: String = "", done_steps: Array = [], done: int = -1) -> void:
	var book: Dictionary = GameState.quest_state if who == "" else GameState.player_quest_state.get_or_add(who, {})
	book[id] = {"steps_done": done_steps, "done": done}


## A farm where every late row is out, for tests that are about the whole menu. The caller puts the farm back.
static func grow() -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 9.0)
	var counts: Dictionary = GameState.action_counts.get_or_add(GUEST, {})
	for source: String in ["place_structure", "check_with_block:length", GameState.BATTERY_CHECK_COUNT, "service_wheels", "slot_spool"]:
		counts[source] = {"count": 1, "xp": 0}
	GameState.lab_gates_kept.append_array(["robot_1", GameState.LOOM_GATE])
	GameState.quest_state[GameState.TERRACOTTA_KNEE] = {"steps_done": ["collect"], "done": -1}
	GameState.cal_log.append({})


## Group -> every way it comes out, each tried on its own.
func _unlocks() -> Dictionary[StringName, Dictionary]:
	return {
		&"build": {
			"day 4": _day.bind(4), "a stone": func() -> void: GameState.stone = 1,
			"a laid stone": func() -> void: GameState.stone_pieces[Vector2i.ZERO] = 0,
			"something built": func() -> void: GameState.structures[Vector2i.ZERO] = {},
			"something from the Long List": func() -> void: GameState.showpieces["farm_sign"] = {},
			"the other player placed one": _count.bind("place_structure")},
		&"blocks": {
			"a block": func() -> void: GameState.found_blocks[Vector2i.ZERO] = true,
			"the other player's quest": _ask.bind("missing_blocks", GUEST), "today's ask": _ask.bind("daily_odalys_block", HOST),
			"an earlier check": _count.bind("check_with_block:length")},
		&"battery": {
			"the meter": func() -> void: GameState.owned_standards[GameState.FM3_ID] = {},
			"Bram sells it": func() -> void: GameState.tier1_unlocked = true, "an earlier check": _count.bind(GameState.BATTERY_CHECK_COUNT)},
		&"fuel": {
			"day 3": _day.bind(3), "a can in hand": func() -> void: GameState.fuel_in_hand[GUEST] = 5.0,
			"a tank under half": func() -> void: GameState.rover_fuel["rover_1"] = 9.0, "an earlier dip": _count.bind(GameState.FUEL_DIP_COUNT)},
		&"wheels": {
			"half the distance": func() -> void: GameState.wheel_meters = 0.5 * GameState.wheel_service_due_m(),
			"today's ask": _ask.bind("daily_bram_wheels"), "the lab quest": _ask.bind("to_the_click"), "an earlier service": _count.bind("service_wheels")},
		&"robots": {
			"lab level 20": _lab.bind(20), "a robot": func() -> void: GameState.robots["robot_1"] = {},
			"an old save": func() -> void: GameState.lab_gates_kept.append("robot_1")},
		&"spool": {
			"a spool": func() -> void: GameState.optical_silk_spools = 1, "silk in the relay": func() -> void: GameState.relay_slotted = true,
			"a tank": func() -> void: GameState.enclosures["tank_1"] = {}, "the story quest": _ask.bind("masa_silk_in_the_uplink"),
			"the lab quest": _ask.bind("a_clean_line"), "an earlier spool": _count.bind("slot_spool")},
		&"wrap": {"Orin's silk is ready": _ask.bind(GameState.TERRACOTTA_KNEE, "", ["collect"])},
		&"loom": {
			"lab level 35": _lab.bind(35), "the Gossamer link": _ask.bind(GameState.GOSSAMER_QUEST_ID, "", [], 1),
			"an old save": func() -> void: GameState.lab_gates_kept.append(GameState.LOOM_GATE)},
		&"pets": {
			"day 3": _day.bind(3), "the other player's pet": func() -> void: GameState.player_pets[GUEST] = {"owned": {"hen_1": {}}},
			"Lin's hens": _ask.bind("daily_lin_hens"), "a fed hen": _count.bind("pet_feed_hen")},
		&"long_list": {
			"day 7": _day.bind(7), "half the money": func() -> void: GameState.credits = 750,
			"something from it": func() -> void: GameState.showpieces["farm_sign"] = {}},
		&"audit": {"day 3": _day.bind(3), "an audit": func() -> void: GameState.audit_log.append({})},
		&"reliability": {"a calibration": func() -> void: GameState.cal_log.append({})},
	}


func test_each_late_row_waits_and_then_comes_out() -> String:
	return await _new_farm(func() -> String:
		var fresh: Dictionary = SaveGame.snapshot().duplicate(true)
		var unlocks := _unlocks()
		for group: StringName in WithinReach.GROUPS.values():
			if not unlocks.has(group):
				return "No test brings out the %s rows." % group
		for group: StringName in unlocks:
			var late: Array = WithinReach.GROUPS.keys().filter(func(action: StringName) -> bool: return WithinReach.GROUPS[action] == group)
			for way: String in unlocks[group]:
				SaveGame.restore(fresh)
				_day(1)
				var before := _actions()
				for action: StringName in late:
					if action in before:
						return "%s shows on the first morning." % action
				unlocks[group][way].call()
				var after := _actions()
				for action: StringName in late:
					if action not in after:
						return "%s stays hidden with %s." % [action, way]
		return "")


## Build Mode can start before the first stone: whoever builds sees the keys for it.
func test_build_mode_brings_its_rows() -> String:
	return await _new_farm(func() -> String:
		var menu := ActionsMenuUI.new(ActionsMenuUI.farm_actions())
		var words: Array[String] = [""]
		menu.build_label = func() -> String: return words[0]
		var off: Array = menu.rows().map(func(row: Dictionary) -> StringName: return row.action)
		words[0] = "BUILD SHED"
		var on: Array = menu.rows().map(func(row: Dictionary) -> StringName: return row.action)
		menu.free()
		for action: StringName in [&"place_stone", &"build_mode", &"build_next", &"build_rotate", &"build_remove", &"build_repair"]:
			if action in off or action not in on:
				return "%s: %s without Build Mode, %s in it." % [action, action in off, action in on]
		return "")


## The same rows stand in the same order, with the late ones in their old places.
func test_the_rows_that_stay_keep_their_order() -> String:
	return await _new_farm(func() -> String:
		var first := _actions()
		for needed: StringName in [ActionsMenuUI.END_DAY, ActionsMenuUI.WHAT_NOW, &"survey", &"open_quests", &"open_notebook", &"open_skills", &"open_tags", &"inventory", ActionsMenuUI.FARM_MAP, ActionsMenuUI.PICTURE]:
			if needed not in first:
				return "%s went with the late rows." % needed
		for group: Dictionary in _unlocks().values():
			for way: Callable in group.values():
				way.call()
		_ask(GameState.TERRACOTTA_KNEE, "", ["collect"])
		var all := _actions()
		for action: StringName in WithinReach.GROUPS:
			if action not in all:
				return "%s is still hidden late in the game." % action
		var places: Array = first.map(func(action: StringName) -> int: return all.find(action))
		var sorted := places.duplicate()
		sorted.sort()
		return "" if places == sorted and -1 not in places else "The rows changed places: %s" % [places])


## A "first" is always open, so it says nothing about what the player is after. A finished quest asks for nothing.
func test_only_an_open_ask_brings_a_row_out() -> String:
	return await _new_farm(func() -> String:
		_ask("first_stone", HOST)
		_ask("to_the_click", "", [], 1)
		_ask("masa_silk_in_the_uplink", "", ["collect", "seat"])
		for action: StringName in [&"place_stone", &"wheel_service", &"install_spool"]:
			if action in _actions():
				return "%s came out for no reason." % action
		return "")


func test_the_phone_and_the_watch_leave_out_what_is_far_off() -> String:
	return await _new_farm(func() -> String:
		GameSettings._config().set_value("phone", "put_away", false)
		var hud: FieldPhoneHUD = PhoneScene.instantiate()
		(Engine.get_main_loop() as SceneTree).root.add_child(hud)
		hud.zero_steering_pressed.connect(func() -> void: pass)
		var out: String = _phone(hud)
		hud.free()
		return out)


func _phone(hud: FieldPhoneHUD) -> String:
	hud.set_relay(false, false, "0", false)
	hud.set_encoder_wrap(false, false)
	var locked: String = GameState.lab_gate_note(GameState.LOOM_GATE)
	hud.set_loom(locked)
	if hud._loom_button.visible:
		return "A Loom 39 levels off is on the phone."
	hud.set_loom("")
	if not hud._loom_button.visible:
		return "A Loom that works is not on the phone."
	_lab(35)
	hud.set_loom(locked)
	if not hud._loom_button.visible:
		return "A Loom five levels off is not on the phone."
	hud.configure("RELAY-1", 4.0, 0.8)
	hud.set_battery(0.9)
	hud.set_fuel(15.0)
	hud.set_driving(true)
	hud.set_drift(0.0, DriftingSensor.Band.IN_BAND)
	if hud._drift_card.visible:
		return "Good steering has a card on the first morning."
	GameSettings.toggle_phone()
	hud._refresh_strip()
	if hud.strip.band.visible or not hud.strip.battery.visible or not hud.strip.fuel.visible or hud.strip.battery.position.y > 75.0 or _watch_says(hud, "STEERING"):
		return "The watch talks about steering on the first morning, or lost the battery and fuel."
	hud.set_drift(3.9, DriftingSensor.Band.OUT_OF_TOLERANCE)
	hud._refresh_strip()
	if not hud._drift_card.visible or not hud.strip.band.visible or not _watch_says(hud, "ZERO STEERING"):
		return "Steering that has drifted must show, whatever the day: card %s, row %s, watch %s." % [hud._drift_card.visible, hud.strip.band.visible, hud.strip._hints]
	hud.set_drift(0.0, DriftingSensor.Band.IN_BAND)
	for way: Callable in [_day.bind(3), _ask.bind(LESSON, "", ["zero"]), func() -> void: GameState.cal_log.append({})]:
		_day(1)
		GameState.quest_state.erase(LESSON)
		way.call()
		hud.set_driving(false)
		hud.set_driving(true)
		hud._refresh_strip()
		if not hud._drift_card.visible or not hud.strip.band.visible or not _watch_says(hud, "ZERO STEERING"):
			return "The steering card did not come out: card %s, row %s, watch %s." % [hud._drift_card.visible, hud.strip.band.visible, hud.strip._hints]
	return ""


func _watch_says(hud: FieldPhoneHUD, words: String) -> bool:
	for i: int in 8:
		if hud.strip.hint.visible and hud.strip.hint.text.contains(words):
			return true
		hud.strip._next_hint()
	return false


## A new morning on a farm of always the same ground: the small games are dealt, and the game the day's
## idea names is returned, or "". Whoever visits is helped by the other player, so the farm learns it.
## A problem is put in `wrong`.
func _idea_of(day: int, wrong: Array[String]) -> String:
	_day(day)
	ShownFirst.dawn(GameState, day)
	var visit: Dictionary = ShownFirst.today(GameState)
	var game: String = str(WhatNow._game(GameState, HOST, day).get("id", "")).trim_prefix(TodaySpots.PREFIX)
	if game != "" and not ShownFirst.known(GameState, game) and game not in ShownFirst.visit(visit.get("id", "")).get("kinds", []):
		wrong.append("Day %d names %s, which nobody has shown yet." % [day, game])
	if game != "" and not ShownFirst.any_out(GameState, game):
		wrong.append("Day %d names %s, which is not out." % [day, game])
	var ideas: Array[Dictionary] = WhatNow.ideas(GameState, HOST)
	if ideas.is_empty() or ideas[0].id == "rest":
		wrong.append("Day %d has no idea at all." % day)
	for shown: String in ShownFirst.visit(visit.get("id", "")).get("kinds", []):
		GameState.set(shown, {"day": day, "done": {GUEST: [0]}})
	ShownFirst.notice(GameState)
	return game


func test_early_ideas_lead_somewhere() -> String:
	return await _new_farm(func() -> String:
		GameState.set_world_seed(384)
		var wrong: Array[String] = []
		for day: int in range(1, TodaySpots.GAMES.size() + 1):
			var game: String = _idea_of(day, wrong)
			if game == "core_halves" and day < 5:
				return "Drill cores came up on day %d, before anyone drills." % day
			# Nobody has visited on the first day. From then on there is always a game.
			if (game == "") != (day == 1):
				return "Day %d has the little game '%s'." % [day, game]
			if not wrong.is_empty():
				return wrong[0]
		_day(1)
		if _sand():
			return "The sand idea came up on the first morning."
		if not _sand("sand"):
			return "A chosen sandcastle was dropped."
		GameState.sand_castles = {"players": {GUEST: [1, 0]}, "plots": {}}
		if not _sand():
			return "The other player builds sandcastles already."
		GameState.sand_castles = {}
		_day(5)
		return "" if _sand() else "The sand idea never comes back.")


func _sand(chosen: String = "") -> bool:
	return WhatNow._little(GameState, HOST, GameClock.get_day_index(), ["sand"], chosen).get("id", "") == "sand"


func test_drill_cores_come_up_later() -> String:
	return await _new_farm(func() -> String:
		GameState.set_world_seed(384)
		var wrong: Array[String] = []
		var shown: int = 0
		# Three rounds of all the games, once somebody has shown this one.
		for day: int in range(1, 90):
			var knew: bool = ShownFirst.known(GameState, "core_halves")
			var game: String = _idea_of(day, wrong)
			if not wrong.is_empty():
				return wrong[0]
			if knew and game == "core_halves":
				return ""
			shown += int(knew)
			if shown > 3 * TodaySpots.GAMES.size():
				break
		return "Drill cores never come up again." if shown > 0 else "Nobody showed the drill cores.")


func test_where_seeds_are_picked_says_when_they_are_paid_for() -> String:
	return await _new_farm(func() -> String:
		var seed: String = GameState.current_seed()
		var price: String = SP811.integer(GameState.seed_cost(seed))
		if FarmTools.seed_price_line(seed) != "You pay %s CR for each seed when you plant it." % price:
			return "The seed slot says: " + FarmTools.seed_price_line(seed)
		GameState.elevator_state = {"seeds": 7}
		return "" if FarmTools.seed_price_line(ElevatorLasts.CROP) == "Seeds already paid for: 7." else "Ansel's seeds are free: " + FarmTools.seed_price_line(ElevatorLasts.CROP))
