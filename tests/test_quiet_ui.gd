extends RefCounted
## The Quiet House (slice 422) on the real farm scene and in the lounge: the prompt, E, the way
## in and out, every station, and the honest dial played with its buttons.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const FRESH: Dictionary = { "step": 1, "met": false, "fed": false, "letters": false, "asks": 0, "watch": false,
	"m4": false, "m2": false, "m1": false, "dead": 0, "most": 0, "alarm": 0 }
const ASKED: Dictionary = { "step": 6, "met": true, "fed": true, "letters": true, "asks": 2, "watch": false,
	"m4": false, "m2": false, "m1": false, "dead": 0, "most": 0, "alarm": 0 }


func _held() -> Array:
	return [WalkAreaScene.area_id, WalkAreaScene.arrive_cell, ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from]


func _put_back(held: Array) -> void:
	WalkAreaScene.area_id = held[0]
	WalkAreaScene.arrive_cell = held[1]
	ZoneDepth.arrive_at = held[2]
	ZoneDepth.arrive_pending = held[3]
	ZoneDepth.arrive_from = held[4]


func _invite() -> void:
	for quest: String in [QuietCase.QUEST, QuietCase.METER_QUEST]:
		GameState.quest_state[quest] = { "accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
	GameState.quests_changed.emit()


func _on_the_farm(body: Callable, before: Callable = Callable()) -> String:
	var world: ClaimWorld = ClaimWorld.new()
	var saved: Dictionary = world._saved()
	var waits: bool = GameClock.morning_waits
	var held: Array = _held()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	GameState.quiet_state = {}
	GameState.quest_state.erase(QuietCase.QUEST)
	if before.is_valid():
		before.call()
	var farm: Node = await world._open_farm()
	var problem: String = await body.call(world, farm)
	GameState.quiet_state = {}
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.morning_waits = waits
	_put_back(held)
	return problem


# --- On the farm --------------------------------------------------------------

func test_the_house_shows_and_asks_you_in_after_the_invitation() -> String:
	return await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		var site: QuietHouseDoor = farm._quiet_house_door
		await world._stand(QuietCase.HATCH_AT)
		if farm.verb_target().has("quiet") or site._site.visible:
			return "Nothing stands there before the invitation."
		_invite()
		await world._frames(3)
		if not site._site.visible or farm.verb_target().get("verb", "") != QuietCase.line("verb"):
			return "After it there is a house with a door: %s" % farm.verb_target()
		await world._stand(QuietCase.HATCH_AT + Vector2(0, 12))
		return "" if not farm.verb_target().has("quiet") else "The door is out of reach."
	)


func test_a_player_who_comes_out_stands_by_the_door_and_the_rover_stays() -> String:
	var parked := Transform3D(Basis(Vector3.UP, 0.4), Vector3(70, 1.0, -20))
	return await _on_the_farm(func(_world: ClaimWorld, farm: Node) -> String:
		var foot: Vector2 = ClaimCase.foot_of(GameState, "player_1")
		if not foot.is_finite() or foot.distance_to(QuietCase.DOOR_AT) > 0.6:
			return "The player should stand by the door, not at %s." % foot
		var at: Vector3 = (farm.get(&"_rover") as Node3D).global_position
		if Vector2(at.x - parked.origin.x, at.z - parked.origin.z).length() > 0.6:
			return "The rover should be where it was parked, not at %s." % at
		return "" if not ZoneDepth.arrive_pending and farm.verb_target().has("quiet") else "They should be able to go in again."
	, func() -> void:
		_invite()
		ZoneDepth.arrive_at = parked
		ZoneDepth.arrive_pending = true
		ZoneDepth.arrive_from = QuietHouse.ID
	)


func test_a_rover_parked_on_the_ground_is_not_trapped() -> String:
	return await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		var tree: SceneTree = world._tree()
		var wall: StaticBody3D = farm._quiet_house_door._solids[0]
		if wall.collision_layer != 0:
			return "Nothing is solid before the invitation."
		await world._park(farm, QuietHouseDoor.HOUSE_AT)
		await tree.physics_frame
		await tree.physics_frame
		_invite()
		for i: int in 10:
			await tree.physics_frame
		if wall.collision_layer != 0:
			return "The house should wait for the rover on its spot."
		await world._park(farm, QuietHouseDoor.HOUSE_AT + Vector2(-30, 20))
		for i: int in 10:
			await tree.physics_frame
		return "" if wall.collision_layer == BigScatter.WORLD_LAYER else "The house should be solid now."
	)


# --- In the lounge ------------------------------------------------------------

func _in_the_room(state: Dictionary, body: Callable) -> String:
	var world: ClaimWorld = ClaimWorld.new()
	var saved: Dictionary = world._saved()
	var held: Array = _held()
	var waits: bool = GameClock.morning_waits
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	_invite()
	GameState.quiet_state = state.duplicate()
	WalkAreaScene.begin(QuietHouse.ID, Transform3D(Basis.IDENTITY, Vector3(70, 0, -20)))
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	world._tree().root.add_child(scene)
	await world._frames(3)
	var problem: String = await body.call(world, scene)
	for screen: Node in world._tree().get_nodes_in_group(QuietUI.GROUP):
		screen.free()
	scene.free()
	GameState.quiet_state = {}
	GameClock.morning_waits = waits
	world._put_back(saved)
	_put_back(held)
	return problem


func _screen(world: ClaimWorld) -> QuietUI:
	return world._tree().get_first_node_in_group(QuietUI.GROUP) as QuietUI


func _open(world: ClaimWorld, scene: WalkAreaScene, station: String) -> QuietUI:
	for old: Node in world._tree().get_nodes_in_group(QuietUI.GROUP):
		old.free()
	QuietUI.open_for(scene, station)
	await world._frames(3)
	return _screen(world)


func _live(screen: QuietUI) -> Array:
	return screen._buttons.keys().filter(func(key: String) -> bool: return screen.button_for(key) != null)


## Presses `key`: "" when the screen then offers `live`, keeps the focus and fits the window.
func _press(world: ClaimWorld, screen: QuietUI, key: String, live: Array) -> String:
	var button: Button = screen.button_for(key)
	if button == null:
		return "'%s' can't be pressed; live: %s" % [key, _live(screen)]
	button.grab_focus()
	button.pressed.emit()
	await world._frames(3)
	return _fits(screen, key, live)


func _fits(screen: QuietUI, key: String, live: Array) -> String:
	if _live(screen) != live:
		return "After %s these are live: %s, not %s. (%s)" % [key, _live(screen), live, screen._message.text]
	if screen.get_viewport().gui_get_focus_owner() not in screen._stops:
		return "After %s the focus is lost." % key
	for stop: Button in screen._stops:
		var face := stop.get_theme_stylebox(&"normal") as StyleBoxFlat
		var ring := stop.get_theme_stylebox(&"focus") as StyleBoxFlat
		if face.border_color != PaperPanel.STAMP or face.bg_color == PaperPanel.BUTTON or stop.get_theme_color(&"font_color") != PaperPanel.INK:
			return "Missing paper button on " + stop.text
		if ring.bg_color.a > 0 or ring.shadow_size > 0 or ring.border_color != PaperPanel.RING:
			return "The focus ring must leave the words clear on " + stop.text
	var extent: Vector2 = screen.get_viewport().get_visible_rect().size
	if screen._panel.size.x > extent.x or screen._panel.size.y > extent.y:
		return "After %s the screen is larger than the window: %s in %s" % [key, screen._panel.size, extent]
	return ""


func test_the_room_is_safe_and_every_station_can_be_reached() -> String:
	return await _in_the_room({}, func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var area: WalkArea = scene.area
		if area.id != QuietHouse.ID or area.problem() != "" or area.needs_suit() or scene._torch.visible or scene.readout_text() != "":
			return "The lounge is lit and has no hazards: %s" % area.problem()
		if not CoopWalkers.is_in_area("player_1", QuietHouse.ID) or CoopWalkers.is_out("player_1"):
			return "The player should be inside, not on the farm."
		scene.tick_hazards(WalkAreaState.AIR_LIMIT_S + 1.0)
		if scene.state.air_used_s != 0.0:
			return "Standing here should cost no suit air."
		var seen: Dictionary = scene.state.reachable(area.spawn_cell)
		for cell: Vector2i in seen:
			if not scene.state.reachable(cell).has(area.hatch_cell):
				return "No way back to the door from %s." % cell
		if scene.find_child("QuietHouseRoom", true, false) == null:
			return "The room has nothing in it."
		for station: String in QuietHouse.CELLS:
			var cell: Vector2i = QuietHouse.CELLS[station]
			if not seen.has(cell):
				return "Can't walk to %s." % station
			scene.walker.position = area.cell_to_world(cell)
			scene.use_nearest()
			await world._frames(2)
			var screen: QuietUI = _screen(world)
			if screen == null or screen.station != station or not RoverController.input_blocked:
				return "E at %s opened %s." % [station, "nothing" if screen == null else screen.station]
			screen.close()
			await world._frames(2)
		var exits: Array = []
		scene.change_scene = func(path: String) -> void: exits.append(path)
		scene.walker.position = area.cell_to_world(area.hatch_cell)
		scene.use_nearest()
		await world._frames(2)
		return "" if exits == [SceneSwitcher.FARM_SCENE] and ZoneDepth.arrive_from == QuietHouse.ID else "The door should lead to the farm: %s" % [exits]
	)


func test_the_visit_can_be_played_with_the_buttons() -> String:
	return await _in_the_room({}, func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		for case: Array in [["board", "look", []], ["philippa", "meet", []], ["bertram", "eat", []], ["post", "count", []], ["hush", "ask", ["ask"]], ["hush", "ask", ["ask"]]]:
			var screen: QuietUI = await _open(world, scene, case[0])
			var why: String = _fits(screen, "opening", [case[1]])
			if why == "":
				why = await _press(world, screen, case[1], case[2])
			if why != "" or screen._message.text == "":
				return "%s: %s" % [case[0], why]
			if case[0] == "hush" and screen._buttons.ask.text != QuietUI.line("ui_ask_again"):
				return "Hush can be asked again."
		if GameState.quiet_stage != "asked":
			return "The visit should be over: %s" % GameState.quiet_state
		# Arrows walk the focus round without losing it, and Escape closes.
		var screen: QuietUI = await _open(world, scene, "hush")
		for key: Key in [KEY_DOWN, KEY_DOWN, KEY_UP, KEY_RIGHT, KEY_TAB]:
			world._tree().root.push_input(world._press(key))
			await world._frames(1)
			if screen.get_viewport().gui_get_focus_owner() not in screen._stops:
				return "The focus went astray."
		world._tree().root.push_input(world._press(KEY_ESCAPE))
		await world._frames(3)
		return "" if not is_instance_valid(screen) and not RoverController.input_blocked else "Escape should close the panel."
	)


func _dial_keys(question: String) -> Array:
	return QuietUI.NUDGES[question].map(func(by: int) -> String: return "%s_%d" % [question, by]) + [question]


func test_the_meter_can_be_worked_out_with_the_buttons() -> String:
	return await _in_the_room(ASKED, func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var room := scene.find_child("QuietHouseRoom", true, false) as QuietHouseRoom
		var screen: QuietUI = await _open(world, scene, "meter")
		var why: String = _fits(screen, "opening", ["watch"])
		for case: Array in [["watch", ["m4", "m2", "m1"]], ["m4", ["m2", "m1"]], ["m2", ["m1"]], ["m1", _dial_keys("dead")]]:
			if why == "":
				why = await _press(world, screen, case[0], case[1])
		if why != "":
			return why
		if not screen._rows["m1"].text.contains(SP811.number(3810, 0)):
			return "The reading at 1 m should be on the screen: %s" % screen._rows["m1"].text
		# A wrong answer costs an hour once. The same one again is free.
		var from: float = GameClock.elapsed_days
		why = await _press(world, screen, "dead", _dial_keys("dead"))
		var paid: float = GameClock.elapsed_days
		var hint: String = screen._message.text
		if why == "":
			why = await _press(world, screen, "dead", _dial_keys("dead"))
		if why != "" or absf((paid - from) * GameClock.HOURS_PER_DAY - 1.0) > 0.01 or (GameClock.elapsed_days - paid) * GameClock.HOURS_PER_DAY > 0.01 or screen._message.text != hint:
			return "The same wrong answer should cost once: %s, %s h then %s h" % [why, (paid - from) * GameClock.HOURS_PER_DAY, (GameClock.elapsed_days - paid) * GameClock.HOURS_PER_DAY]
		for press: String in ["dead_50", "dead_50", "dead_50", "dead_50"]:
			if why == "":
				why = await _press(world, screen, press, _dial_keys("dead"))
		if why != "" or not screen._rows["m1"].text.contains(SP811.number(4.0, 2)) or not is_equal_approx(screen._plot.dead, 200.0):
			return "At 200 µs the last halving should read 4.00: %s %s" % [why, screen._rows["m1"].text]
		why = await _press(world, screen, "dead", _dial_keys("most"))
		for press: String in ["most_-1000", "most_-1000", "most_-1000", "most_-1000", "most_-1000"]:
			if why == "":
				why = await _press(world, screen, press, _dial_keys("most"))
		if why == "":
			why = await _press(world, screen, "most", _dial_keys("alarm"))
		if why != "":
			return why
		# The old setting can't be reached: Hush says so, and the bell stays as it is.
		if screen._truth.text != PlayerText.glue(QuietUI.line("ui_alarm_unknown")):
			return "Above the top of the dial nobody knows the truth: %s" % screen._truth.text
		why = await _press(world, screen, "alarm", _dial_keys("alarm"))
		if why != "" or screen._message.text != PlayerText.glue(QuietCase.line("alarm_never")) or room._bell_ready.visible:
			return "6000 can't be said: %s %s" % [why, screen._message.text]
		for press: String in ["alarm_-1000", "alarm_-1000"]:
			if why == "":
				why = await _press(world, screen, press, _dial_keys("alarm"))
		if why == "" and not screen._truth.text.contains(SP811.number(20000, 0)):
			why = "4000 on the dial is a true 20 000: %s" % screen._truth.text
		if why == "":
			why = await _press(world, screen, "alarm", [])
		if why != "" or GameState.quiet_stage != "alarm_set" or GameState.quiet_state.alarm != 4000:
			return "4000 should ring: %s %s" % [why, GameState.quiet_state]
		return "" if room._bell_ready.visible and screen._said.text.contains(SP811.number(4000, 0)) else "The room and the page should show the new bell."
	)


## Bigger text and a full page must still fit, at every station.
func test_every_page_fits_the_window() -> String:
	return await _in_the_room(FRESH, func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var done: Dictionary = ASKED.merged({ "step": 12, "watch": true, "m4": true, "m2": true, "m1": true, "dead": 200, "most": 5000, "alarm": 4000 }, true)
		for state: Dictionary in [{}, FRESH, FRESH.merged({ "met": true, "fed": true }, true), ASKED, done]:
			GameState.quiet_state = state.duplicate()
			GameState.quiet_changed.emit()
			for station: String in QuietHouse.CELLS:
				var screen: QuietUI = await _open(world, scene, station)
				var why: String = _fits(screen, "%s at %s" % [station, GameState.quiet_stage], _live(screen))
				if why != "" or screen._said.text == "":
					return why + " " + station
		return ""
	)


func test_bertrams_station_opens_the_bean_card_and_keeps_his_talk() -> String:
	return await _in_the_room({}, func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var fixture := preload("res://tests/test_load_offers.gd")
		fixture._before_bertram_beans(GameState)
		GameState.side_quests()
		var at := scene.area.cell_to_world(QuietHouse.CELLS["bertram"])
		scene.walker.position = at
		CoopWalkers.enter_area(GameState.local_player_id, QuietHouse.ID, [at.x, at.y, at.z, 0.0, 0.0])
		scene.use_nearest()
		await world._frames(3)
		var cards := scene.find_children("*", "CanvasLayer", false, false).filter(func(node: Node) -> bool:
			return node is SideCardUI and node.quest == BertramBeansQuest.ID)
		if cards.size() != 1:
			return "Bertram's usual station didn't open his bean card."
		var card := cards[0] as SideCardUI
		card._hold_until = 0
		card._again.pressed.emit()
		await world._frames(3)
		var ordinary := _screen(world)
		return "" if ordinary != null and ordinary.station == "bertram" else "Bertram's everyday talk disappeared.")
