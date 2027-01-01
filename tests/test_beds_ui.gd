extends RefCounted
## Forty-Eight Beds (slice 423) with its buttons, and how the house looks and sounds at each point.

const Ui: GDScript = preload("res://tests/test_quiet_ui.gd")
const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const SET: Dictionary = { "step": 13, "met": true, "fed": true, "letters": true, "asks": 2, "watch": true, "m4": true, "m2": true, "m1": true, "dead": 200, "most": 5000, "alarm": 4000 }
const HEARD: Dictionary = { "places": 34, "philippa": true, "bertram": true, "hush": true, "plan": "", "b_shift": false, "night": 0, "given": false }
var _ui: RefCounted = Ui.new()


func _state(card: Dictionary) -> Dictionary:
	return SET.merged({ BedsCase.KEY: HEARD.merged(card, true) })


func _in_the_room(state: Dictionary, body: Callable) -> String:
	return await _ui._in_the_room(state, func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		GameState.quest_state[BedsCase.QUEST] = { "accepted": 0, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
		GameState.quiet_changed.emit()
		var problem: String = await body.call(world, scene, scene.find_child("QuietHouseRoom", true, false))
		GameState.quest_state.erase(BedsCase.QUEST)
		return problem
	)


func _show(card: Dictionary) -> void:
	GameState.quiet_state = _state(card)
	GameState.quiet_changed.emit()


func test_the_quest_can_be_played_with_the_buttons() -> String:
	return await _in_the_room(SET, func(world: ClaimWorld, scene: WalkAreaScene, room: QuietHouseRoom) -> String:
		var screen: QuietUI = await _ui._open(world, scene, "sign")
		var dial: Array = _ui._dial_keys("places")
		var plans: Array = ["plan_one", "plan_two"]
		var why: String = _ui._fits(screen, "opening", ["beds"])
		if why == "":
			why = await _ui._press(world, screen, "beds", dial)
		if why == "" and screen._dial_labels.places.text != PlayerText.glue(BedsCase.line("ui_places").format({ "n": "48" })):
			why = "The dial starts at the sign's 48: %s" % screen._dial_labels.places.text
		if why == "":
			why = await _ui._press(world, screen, "places", dial)
		if why != "" or screen._message.text != PlayerText.glue(BedsCase.line("places_beds")):
			return "48 are beds: %s %s" % [why, screen._message.text]
		for press: String in ["places_-10", "places_-1", "places_-1", "places_-1", "places_-1"]:
			if why == "":
				why = await _ui._press(world, screen, press, dial)
		if why == "":
			why = await _ui._press(world, screen, "places", [])
		if why != "" or room._places[0].text != QuietCase.line("sign_places") % "34" or not room._people_not_beds.visible:
			return "The sign should say 34 now: %s %s" % [why, room._places[0].text]
		for who: String in BedsCase.HEARD:
			screen = await _ui._open(world, scene, who)
			why = await _ui._press(world, screen, "hear_" + who, ["ask"] if who == "hush" else [])
			if why != "":
				return why
		# The first press only says what it means, and pressing the other plan starts again.
		screen = await _ui._open(world, scene, "sign")
		for press: String in ["plan_one", "plan_two"]:
			why = await _ui._press(world, screen, press, plans)
			if why != "" or GameState.beds_plan != "" or screen._message.text != PlayerText.glue(BedsCase.line("ui_armed")) or screen.button_for(press).text != BedsCase.line("ui_sure"):
				return "One press shouldn't choose: %s" % why
		why = await _ui._press(world, screen, "plan_two", ["ready"])
		if why != "" or GameState.beds_plan != "two":
			return "Two presses choose: " + why
		why = await _ui._press(world, screen, "ready", ["next"])
		for scene_no: int in range(2, BedsCase.SCENES + 1):
			if why == "" and (not screen._said.text.length() > 20 or not room._shelter.visible):
				why = "The night should show."
			if why == "":
				why = await _ui._press(world, screen, "next", ["next"])
		if why == "":
			why = await _ui._press(world, screen, "next", [])
		if why != "" or GameState.beds_stage != "morning" or room._shelter.visible:
			return "The morning should come: " + why
		screen = await _ui._open(world, scene, "post")
		why = await _ui._press(world, screen, "hand_out", [])
		return "" if why == "" and GameState.beds_stage == "settled" else "The letters should be out: " + why
	)


## Somebody else's step clears a plan that was pressed once.
func test_a_change_from_somebody_else_disarms_the_plan() -> String:
	return await _in_the_room(_state({}), func(world: ClaimWorld, scene: WalkAreaScene, _room: QuietHouseRoom) -> String:
		var screen: QuietUI = await _ui._open(world, scene, "sign")
		var why: String = await _ui._press(world, screen, "plan_one", ["plan_one", "plan_two"])
		_show({ "plan": "two" })
		await world._frames(2)
		if why == "":
			why = _ui._fits(screen, "somebody chose", ["ready"])
		return "" if why == "" and screen._armed == "" and GameState.beds_plan == "two" else "The screen should follow the farm: " + why
	)


func test_every_page_fits_the_window() -> String:
	return await _in_the_room(SET, func(world: ClaimWorld, scene: WalkAreaScene, _room: QuietHouseRoom) -> String:
		var cards: Array = [{ "places": 0, "philippa": false, "bertram": false, "hush": false }, { "philippa": false, "bertram": false, "hush": false }, {}]
		for plan: String in BedsCase.PLANS:
			for night: int in BedsCase.SCENES + 2:
				cards.append({ "plan": plan, "night": night, "b_shift": plan == "two" })
			cards.append({ "plan": plan, "night": BedsCase.SCENES + 1, "given": true })
		for card: Dictionary in cards:
			_show(card)
			for station: String in QuietHouse.CELLS:
				var screen: QuietUI = await _ui._open(world, scene, station)
				var why: String = _ui._fits(screen, "%s at %s" % [station, GameState.beds_stage], _ui._live(screen))
				var extent: Vector2 = screen.get_viewport().get_visible_rect().size
				if why == "" and not Rect2(Vector2.ZERO, extent).encloses(screen._panel.get_global_rect()):
					why = "%s at %s leaves the window: %s" % [station, GameState.beds_stage, screen._panel.get_global_rect()]
				if why != "":
					return why
		return ""
	)


# --- The house itself ---------------------------------------------------------

## [shelter shown, plain, post room door on, true bell, lounge words] for each state. A room
## built on that state, as after a load, looks the same as one that got there.
func test_the_house_keeps_each_ending_after_a_load() -> String:
	var night: int = BedsCase.SCENES + 1
	var looks: Array = [[{ "plan": "one", "night": 1 }, [true, false, true, false]], [{ "plan": "one", "night": 2 }, [true, true, true, false]], [{ "plan": "two", "night": 3 }, [true, false, true, true]],
		[{ "plan": "one", "night": night, "given": true }, [false, true, true, false]], [{ "plan": "two", "night": night }, [false, false, true, true]], [{ "plan": "two", "night": night, "given": true }, [false, false, false, true]]]
	for case: Array in looks:
		var why: String = await _in_the_room(_state(case[0]), func(world: ClaimWorld, scene: WalkAreaScene, room: QuietHouseRoom) -> String:
			var built: Array = _look(room)
			if built != case[1]:
				return "%s should look like %s, not %s." % [case[0], case[1], built]
			GameState.quiet_state = SET.duplicate()
			GameState.quiet_changed.emit()
			if _look(room) != [false, false, true, false] or not room._people["philippa"].visible:
				return "Before the count it is the old lounge: %s" % [_look(room)]
			_show(case[0])
			if _look(room) != built:
				return "A change should end in the same look as a load."
			var plan: String = case[0].plan
			var folk: int = room._folk.filter(func(who: Node3D) -> bool: return who.visible).size() + 1 + int(room._people["philippa"].visible)
			if BedsCase.is_night(GameState.quiet_state) and folk != (41 if plan == "one" else 30):
				return "Plan %s has %d people in the shelter." % [plan, folk]
			for sign_on_wall: Label3D in room._places:
				if sign_on_wall.text != QuietCase.line("sign_places") % ("45" if plan == "one" else "34"):
					return "The sign should say the places: %s" % sign_on_wall.text
			await world._frames(2)
			var hint: String = (scene._interactions["quiet_house:hush"][1] as Clickable).hint
			if hint.contains(BedsCase.line("station_night")) != BedsCase.is_night(GameState.quiet_state):
				return "The key's hint is wrong: %s" % hint
			var board: QuietUI = await _ui._open(world, scene, "board")
			if board._title.text != PlayerText.glue(BedsCase.line("ui_night" if BedsCase.is_night(GameState.quiet_state) else "ui_board_" + plan)):
				return "The board's page has the wrong title: %s" % board._title.text
			return ""
		)
		if why != "":
			return why
	return ""


func _look(room: QuietHouseRoom) -> Array:
	return [room._shelter.visible and not room._lounge.visible, room._plain.visible and not room._soft.visible, room._post_door.visible, room._true_bell.visible]


## The house opens quicker without the shelter, so it is built when the storm sends everyone down.
func test_the_shelter_is_built_on_the_night_it_is_needed() -> String:
	return await _in_the_room(_state({ "plan": "one" }), func(_world: ClaimWorld, _scene: WalkAreaScene, room: QuietHouseRoom) -> String:
		if room._shelter.get_child_count() > 0:
			return "The shelter was built before the storm."
		_show({ "plan": "one", "night": 2 })
		var parts: int = room._shelter.get_child_count()
		var seats: int = roundi(QuietCase.num("PLATES")) - QuietCase.PEOPLE.size()
		if room._folk.size() != seats or room._folk.any(func(one: Node3D) -> bool: return one.get_parent() != room._shelter or not one.is_visible_in_tree()):
			return "%d people sit in the shelter, not %d." % [room._folk.size(), seats]
		if room._places.any(func(sign_on_wall: Label3D) -> bool: return sign_on_wall.text == ""):
			return "A sign in the shelter is blank."
		_show({ "plan": "one", "night": 3 })
		return "" if room._shelter.get_child_count() == parts and room._folk.size() == seats else "The shelter was built twice."
	)


func test_the_house_sounds_like_its_ending() -> String:
	for case: Array in [[SET, ["Music"]], [_state({ "plan": "one", "night": 1 }), ["Music", "Storm"]], [_state({ "plan": "one", "night": 2 }), ["Fan", "Storm"]], [_state({ "plan": "two", "night": 2 }), ["Music", "Storm"]],
			[_state({ "plan": "one", "night": 6, "given": true }), ["Fan"]], [_state({ "plan": "two", "night": 6, "given": true }), ["Music"]]]:
		if QuietHouseSounds.playing(case[0]) != case[1]:
			return "%s should play %s, not %s." % [case[0], case[1], QuietHouseSounds.playing(case[0])]
	return await _in_the_room(_state({ "plan": "one", "night": 2 }), func(_world: ClaimWorld, _scene: WalkAreaScene, room: QuietHouseRoom) -> String:
		var sounds := room.get_node("QuietHouseSounds") as QuietHouseSounds
		sounds._process(10.0)
		for loop: String in QuietHouseSounds.LOOPS:
			var wav := QuietHouseSounds.LOOPS[loop] as AudioStreamWAV
			if wav.loop_mode != AudioStreamWAV.LOOP_FORWARD or sounds._shares[loop] != (0.0 if loop == "Music" else 1.0):
				return "%s should loop, and only the fan and the storm play now." % loop
		return ""
	)


## The day may end with a player in the shelter, or with nobody there: the night is where it was.
func test_a_day_may_end_in_the_night() -> String:
	return await _in_the_room(_state({ "plan": "two", "night": 3 }), func(world: ClaimWorld, scene: WalkAreaScene, room: QuietHouseRoom) -> String:
		var held: Dictionary = GameState.quiet_state.duplicate(true)
		var screen: QuietUI = await _ui._open(world, scene, "bertram")
		var day: int = GameClock.get_day_index()
		GameClock.advance(26.0 / GameClock.HOURS_PER_DAY)
		await world._frames(3)
		if GameClock.get_day_index() == day or GameState.quiet_state != held or not room._shelter.visible or not is_instance_valid(screen):
			return "The night should wait through the morning."
		var why: String = await _ui._press(world, screen, "next", ["next"])
		while why == "" and GameState.beds_stage == "night":
			why = await _ui._press(world, screen, "next", ["next"] if GameState.quiet_state[BedsCase.KEY].night < BedsCase.SCENES else [])
		if why != "" or GameState.beds_stage != "morning":
			return "The player goes on from there: " + why
		screen.close()
		await world._frames(2)
		var exits: Array = []
		scene.change_scene = func(path: String) -> void: exits.append(path)
		scene.walker.position = scene.area.cell_to_world(scene.area.hatch_cell)
		scene.use_nearest()
		await world._frames(2)
		return "" if exits.size() == 1 else "The way out should be open."
	)


func test_the_door_outside_shows_the_ending() -> String:
	for case: Array in [[SET, "", 0.7], [_state({ "plan": "one", "night": 6 }), "", 0.7], [_state({ "plan": "one", "night": 6, "given": true }), "one", 0.35], [_state({ "plan": "two", "night": 6, "given": true }), "two", 1.0]]:
		var why: String = await _ui._on_the_farm(func(_world: ClaimWorld, farm: Node) -> String:
			var door := farm.find_child("QuietHouseDoor", true, false) as QuietHouseDoor
			if door == null:
				return "There is no house."
			var wanted: String = QuietCase.line("sign_door_small") if case[1] == "" else BedsCase.line("sign_door_small_" + case[1])
			if door._small_sign.text != PlayerText.glue(wanted) or door._windows.size() != 2:
				return "The small sign should say '%s', not '%s'." % [wanted, door._small_sign.text]
			return "" if door._windows[0].material_override == TunnelLook.glow_mat(QuietHouseDoor.GLOW, case[2]) else "The windows should glow at %s." % case[2]
		, func() -> void:
			_ui._invite()
			GameState.quiet_state = (case[0] as Dictionary).duplicate(true)
		)
		if why != "":
			return why
	return ""
