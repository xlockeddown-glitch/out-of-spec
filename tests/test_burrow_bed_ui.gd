extends RefCounted
## Slice 511: Taddy's two pages in the real Burrow End scene, worked by keys.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const SoilTest = preload("res://tests/test_burrow_soil.gd")
const CURLY: String = "curlyhair"


func _held() -> Array:
	return [WalkAreaScene.area_id, WalkAreaScene.arrive_cell, ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from]


func _put_back(held: Array) -> void:
	WalkAreaScene.area_id = held[0]
	WalkAreaScene.arrive_cell = held[1]
	ZoneDepth.arrive_at = held[2]
	ZoneDepth.arrive_pending = held[3]
	ZoneDepth.arrive_from = held[4]


func _in_the_house(stage: String, body: Callable) -> String:
	var world: ClaimWorld = ClaimWorld.new()
	var saved: Dictionary = world._saved()
	var state: Dictionary = GameState.burrow_end_state.duplicate(true)
	var held: Array = _held()
	var waits: bool = GameClock.morning_waits
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	GameState.burrow_end_state = SoilTest.new()._book(stage)
	GameState.set_world_seed(512)
	WalkAreaScene.begin(BurrowEnd.ID, Transform3D(Basis.IDENTITY, Vector3(70, 0, -20)))
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	world._tree().root.add_child(scene)
	await world._frames(3)
	var problem: String = await body.call(world, scene)
	for screen: Node in world._tree().get_nodes_in_group(BurrowBedUI.GROUP):
		screen.free()
	scene.free()
	GameClock.morning_waits = waits
	world._put_back(saved)
	GameState.burrow_end_state = state
	_put_back(held)
	return problem


func _screen(world: ClaimWorld) -> BurrowBedUI:
	return world._tree().get_first_node_in_group(BurrowBedUI.GROUP) as BurrowBedUI


## Walks to the station and uses it.
func _use(world: ClaimWorld, scene: WalkAreaScene, station: String) -> BurrowBedUI:
	for old: Node in world._tree().get_nodes_in_group(BurrowBedUI.GROUP):
		old.free()
	scene.walker.position = scene.area.cell_to_world(BurrowEnd.CELLS[station])
	await world._frames(2)
	scene.use_nearest()
	await world._frames(3)
	return _screen(world)


func _live(screen: BurrowBedUI) -> Array:
	return screen._buttons.keys().filter(func(key: String) -> bool: return screen.button_for(key) != null)


## Presses `key` with Enter. "" when the focus is kept and the page fits the window.
func _press(world: ClaimWorld, screen: BurrowBedUI, key: String) -> String:
	var button: Button = screen.button_for(key)
	if button == null:
		return "'%s' can't be pressed; live: %s" % [key, _live(screen)]
	button.grab_focus()
	world._tree().root.push_input(world._press(KEY_ENTER))
	await world._frames(3)
	return _fits(screen, key)


func _fits(screen: BurrowBedUI, after: String) -> String:
	for label: Node in screen.find_children("*", "Label", true, false):
		if (label as Label).text.contains("%s") or (label as Label).text.contains("%d"):
			return "After %s a line is not filled in: %s" % [after, (label as Label).text]
	if screen.get_viewport().gui_get_focus_owner() not in screen._stops:
		return "After %s the focus is lost." % after
	var extent: Vector2 = screen.get_viewport().get_visible_rect().size
	if screen._panel.size.x > extent.x or screen._panel.size.y > extent.y:
		return "After %s the page is larger than the window: %s in %s" % [after, screen._panel.size, extent]
	return ""


func _said(screen: BurrowBedUI, text: String) -> bool:
	return screen._message.text == PlayerText.glue(text)


func test_the_pages_open_from_the_bench_and_bays_from_met_on() -> String:
	return await _in_the_house("open", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		for station: String in BurrowEnd.CELLS:
			var early: BurrowBedUI = await _use(world, scene, station)
			if early != null:
				return "Before the first visit %s only says its line." % station
		GameState.burrow_end_state = SoilTest.new()._book("met")
		for station: String in BurrowEnd.CELLS:
			var screen: BurrowBedUI = await _use(world, scene, station)
			var wanted: bool = station in [BurrowBedUI.BENCH, BurrowBedUI.BAYS]
			if (screen != null) != wanted or (wanted and (screen.station != station or not RoverController.input_blocked)):
				return "At %s the wrong thing opened." % station
		return "")


func test_every_bench_button_works_by_key() -> String:
	return await _in_the_house("met", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var screen: BurrowBedUI = await _use(world, scene, "bench")
		if screen == null:
			return "The bench did not open."
		for press: Array in [["depth_10", 30], ["depth_5", 35], ["depth_-10", 25], ["depth_-5", 20]]:
			var why: String = await _press(world, screen, press[0])
			if why != "" or screen.bench_depth() != press[1]:
				return "%s gave %d cm. %s" % [press[0], screen.bench_depth(), why]
		var depths: Array = [20, 30, 35]
		for lead: int in BurrowSoil.LEADS:
			if screen.button_for("read_%d" % lead) != null:
				return "A lead on the bench has nothing to read."
			if lead == 1:
				await _press(world, screen, "depth_10")
			elif lead == 2:
				await _press(world, screen, "depth_5")
			var why: String = await _press(world, screen, "bury_%d" % lead)
			if why != "" or GameState.burrow_end_state["probes"][lead].get("depth") != depths[lead] \
					or not _said(screen, BurrowCase.line("probe/in") % depths[lead]):
				return "Burying lead %d: %s %s" % [lead, why, screen._message.text]
		var early: String = await _press(world, screen, "read_0")
		if early != "" or not _said(screen, BurrowCase.line("probe/wait") % 24):
			return "An early read says the time left: %s %s" % [early, screen._message.text]
		GameClock.elapsed_days += 1.0
		await world._frames(3)
		for lead: int in BurrowSoil.LEADS:
			var why: String = await _press(world, screen, "read_%d" % lead)
			if why != "" or not GameState.burrow_end_state["records"].has(str(depths[lead])) \
					or screen.button_for("read_%d" % lead) != null:
				return "Reading lead %d: %s %s" % [lead, why, screen._message.text]
		if screen._records.text != PlayerText.glue(BurrowBedUI.records_text(GameState.burrow_end_state["records"])):
			return "The readings are not on the page."
		for key: Key in [KEY_DOWN, KEY_DOWN, KEY_UP, KEY_RIGHT, KEY_LEFT, KEY_TAB]:
			world._tree().root.push_input(world._press(key))
			await world._frames(1)
			if screen.get_viewport().gui_get_focus_owner() not in screen._stops:
				return "The focus went astray."
		world._tree().root.push_input(world._press(KEY_ESCAPE))
		await world._frames(3)
		return "" if not is_instance_valid(screen) and not RoverController.input_blocked else "Escape should close the page.")


func test_every_bed_button_works_by_key() -> String:
	return await _in_the_house("probes", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var room: Node = scene.find_child("BurrowEndRoom", true, false)
		var dug := room.get_node("Bay1/Dug") as Node3D
		var tag := room.get_node("Bay1/Tag") as Node3D
		if dug.visible or tag.visible:
			return "An undug bay is bare soil."
		var screen: BurrowBedUI = await _use(world, scene, "bays")
		if screen == null:
			return "The beds did not open."
		for id: String in BurrowSoil.KINDS.slice(1) + [CURLY]:
			var why: String = await _press(world, screen, "bay_" + id)
			if why != "" or screen.kind != id:
				return "Choosing %s: %s" % [id, why]
		for press: Array in [["depth_10", "depth", 15], ["depth_5", "depth", 20], ["depth_-10", "depth", 10], ["depth_-5", "depth", 5],
				["water_4", "water", 4], ["water_1", "water", 5], ["water_-4", "water", 1], ["water_-1", "water", 0],
				["pipe_5", "pipe", 31], ["pipe_1", "pipe", 32], ["pipe_-5", "pipe", 27], ["pipe_-1", "pipe", 26]]:
			var why: String = await _press(world, screen, press[0])
			if why != "" or screen.dials()[press[1]] != press[2]:
				return "%s gave %s. %s" % [press[0], screen.dials(), why]
		var from: float = GameClock.elapsed_days
		var why: String = await _press(world, screen, "dig")
		if why != "" or not _said(screen, BurrowCase.line("bed/shallow")) or absf((GameClock.elapsed_days - from) * 24.0 - 1.0) > 0.01:
			return "A wrong bed: %s %s" % [why, screen._message.text]
		if screen.button_for("dig") != null or not dug.visible or tag.visible:
			return "A tried bed waits for a dial to move and shows as dug."
		for key: String in ["depth_10", "depth_10", "depth_5", "water_4", "water_4", "water_4", "water_4", "water_4",
				"water_4", "water_4", "water_4", "pipe_-1", "pipe_-1", "dig"]:
			why = await _press(world, screen, key)
			if why != "":
				return why
		if not _said(screen, BurrowCase.line("bed/right")) or not tag.visible:
			return "A right bed is tagged: %s %s" % [screen._message.text, GameState.burrow_end_state["bays"]]
		var live: Array = _live(screen)
		if live != BurrowSoil.KINDS.map(func(id: String) -> String: return "bay_" + id):
			return "A right bed is left alone, got %s." % [live]
		var label: String = screen._buttons["bay_" + CURLY].text
		return "" if label.ends_with(BurrowBedUI.line("right")) else "The bay should read right: %s" % label)


func test_before_three_records_the_beds_only_say_so() -> String:
	return await _in_the_house("met", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var screen: BurrowBedUI = await _use(world, scene, "bays")
		if screen == null or not screen._before.visible or screen._hidden_until_probes.visible:
			return "There are no dials yet."
		return "" if screen.button_for("dig") == null and screen.button_for("depth_5") == null else "Nothing can be dug yet.")


func test_the_buttons_wait_while_asking() -> String:
	return await _in_the_house("probes", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var screen: BurrowBedUI = await _use(world, scene, "bays")
		if screen == null:
			return "The beds did not open."
		var tree: SceneTree = world._tree()
		screen._ask(func() -> Dictionary:
			await tree.create_timer(0.2).timeout
			return { "ok": true, "line": "Answered." })
		if not _live(screen).is_empty():
			return "While asking, nothing can be pressed: %s" % [_live(screen)]
		# A friend's doing does not wake them.
		GameState.burrow_end_changed.emit()
		if not _live(screen).is_empty():
			return "A change woke the buttons: %s" % [_live(screen)]
		await tree.create_timer(0.4).timeout
		return "" if screen.button_for("dig") != null and _said(screen, "Answered.") else "The answer should free them.")


func test_a_friends_reading_appears_and_the_dials_stay() -> String:
	return await _in_the_house("probes", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var screen: BurrowBedUI = await _use(world, scene, "bays")
		if screen == null:
			return "The beds did not open."
		await _press(world, screen, "depth_10")
		await _press(world, screen, "water_4")
		var mine: Dictionary = screen.dials().duplicate()
		var before: String = screen._records.text
		GameState.burrow_end_state["records"]["30"] = SoilTest.new()._record()
		GameState.burrow_end_state["bays"][CURLY] = { "depth": 50, "water": 2, "pipe": 20 }
		GameState.burrow_end_changed.emit()
		await world._frames(3)
		if screen._records.text == before \
				or screen._records.text != PlayerText.glue(BurrowBedUI.records_text(GameState.burrow_end_state["records"])):
			return "The friend's reading should be on the page: %s" % screen._records.text
		if screen.dials() != mine or screen.kind != CURLY:
			return "My dials moved: %s, not %s." % [screen.dials(), mine]
		screen = await _use(world, scene, "bench")
		await _press(world, screen, "depth_5")
		GameState.burrow_end_state["probes"][0] = { "depth": 40, "from": GameClock.elapsed_days }
		GameState.burrow_end_changed.emit()
		await world._frames(3)
		return "" if screen.bench_depth() == 25 and screen.button_for("read_0") != null else "The friend's lead should show, my depth stay.")


## Every depth read is the longest the readings card gets.
func test_full_pages_fit_the_window() -> String:
	return await _in_the_house("beds", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		for depth: int in range(5, 56, 5):
			GameState.burrow_end_state["records"][str(depth)] = SoilTest.new()._record(depth < 50)
		for lead: int in BurrowSoil.LEADS:
			GameState.burrow_end_state["probes"][lead] = { "depth": 45 + lead * 5, "from": GameClock.elapsed_days }
		for station: String in ["bench", "bays"]:
			var screen: BurrowBedUI = await _use(world, scene, station)
			var why: String = "The %s did not open." % station if screen == null else _fits(screen, station)
			if why != "":
				return why
		return "")


func test_home_buttons_confirm_and_update_the_rack() -> String:
	return await _in_the_house("beds", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		GameState.pairing_state["slings"] = { CURLY: 4 }
		GameState.burrow_end_changed.emit()
		var screen: BurrowBedUI = await _use(world, scene, "bays")
		if screen == null or screen.button_for("settle") == null:
			return "An empty bay with rack slings should offer settle."
		var warning: String = BurrowCase.line("home/ask") % [4, Substrates.species_name(CURLY), Pairing.sling_credits(CURLY)]
		if not screen._ask_says.is_visible_in_tree() or screen._ask_says.text != PlayerText.glue(warning) \
				or not warning.contains("for good") or not warning.contains("12 CR") or not warning.contains("No topping up"):
			return "Before the first press the page must say what the rack gives up: %s." % screen._ask_says.text
		var why: String = await _press(world, screen, "settle")
		if why != "" or GameState.burrow_end_state["homes"].has(CURLY):
			return "The first press should explain the home and ask again."
		why = await _press(world, screen, "settle")
		if why != "" or GameState.burrow_end_state["homes"].get(CURLY, {}).get("count", 0) != 4 or GameState.pairing_state["slings"].has(CURLY):
			return "The second press should settle the whole group: %s." % GameState.burrow_end_state
		if screen.button_for("watch") == null or screen.button_for("walk") == null:
			return "A home should offer Watch and the walk action."
		return "")


## Gives `button` the focus and pushes `event`. Does not look at the page, which may close.
func _push(world: ClaimWorld, screen: BurrowBedUI, key: String, event: InputEvent) -> bool:
	var button: Button = screen.button_for(key)
	if button == null:
		return false
	button.grab_focus()
	world._tree().root.push_input(event)
	await world._frames(3)
	return true


func _pad(button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	return event


func _home_page(world: ClaimWorld, scene: WalkAreaScene) -> String:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	var other: String = BurrowSoil.KINDS[1]
	GameState.burrow_end_state = SoilTest.new()._book("beds")
	GameState.pairing_state["slings"] = { CURLY: 6, other: 6, "crystal_weaver": 2 }
	GameState.burrow_end_changed.emit()
	var screen: BurrowBedUI = await _use(world, scene, "bays")
	if screen == null:
		return "The beds did not open."
	await _press(world, screen, "bay_" + CURLY)
	var why: String = await _press(world, screen, "fewer")
	GameState.pairing_state["slings"][CURLY] = 3
	GameState.pairing_changed.emit()
	await world._frames(2)
	if screen.button_for("settle") != null or screen._count() != 5:
		return "A smaller rack must not settle a different count."
	GameState.pairing_state["slings"][CURLY] = 6
	GameState.pairing_changed.emit()
	await world._frames(2)
	if why != "" or screen._count_says.text != PlayerText.glue(BurrowBedUI.line("count") % 5):
		return "A redraw moved my count: %s %s" % [why, screen._count_says.text]
	for press: int in 2:
		why = await _press(world, screen, "settle")
		if why != "":
			return why
	await _press(world, screen, "bay_" + other)
	for press: int in 2:
		if not await _push(world, screen, "settle", _pad(JOY_BUTTON_A)):
			return "The pad finds no Settle."
		why = _fits(screen, "settle by pad")
		if why != "":
			return why
	var homes: Dictionary = GameState.burrow_end_state["homes"]
	if homes.get(CURLY, {}).get("count") != 5 or homes.get(other, {}).get("count") != 6:
		return "Settled by key and pad: %s." % homes
	why = await _press(world, screen, "walk")
	if why != "" or not _said(screen, BurrowCase.line("home/next_day")):
		return "On the first day they stay: %s %s" % [why, screen._message.text]
	# Watch, and back with the pad.
	var camera: IsoCamera = scene.camera
	var was: Vector3 = camera.position
	var target: Node3D = camera.target
	if not await _push(world, screen, "watch", world._press(KEY_ENTER)) or is_instance_valid(screen) or camera.target == target:
		return "Watch closes the page and moves the camera from %s." % was
	world._tree().root.push_input(_pad(JOY_BUTTON_B))
	await world._frames(3)
	if camera.target != target:
		return "The pad's cancel puts the camera back."
	# The walk from the page.
	GameState.burrow_end_state["homes"][CURLY]["day"] = 6
	for quarter: int in 96:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, quarter / 4.0 + 0.05)
		if SpiderHabits.part_now(CURLY) == SpiderHabits.Part.DUSK:
			break
	screen = await _use(world, scene, "bays")
	await _press(world, screen, "bay_" + CURLY)
	var stove: Vector3 = scene.area.cell_to_world(BurrowEnd.CELLS["stove"])
	CoopWalkers.in_area["player_2"] = { "area": BurrowEnd.ID, "pose": [stove.x, stove.y, stove.z, 0.0, 0.0] }
	var asked: bool = await _push(world, screen, "walk", _pad(JOY_BUTTON_A))
	CoopWalkers.in_area.erase("player_2")
	if not asked or not is_instance_valid(screen) or not _said(screen, BurrowCase.line("home/company") % CoopUI.player_name("player_2")):
		return "The first press should name the friend at the stove."
	why = _fits(screen, "company")
	if why != "" or not await _push(world, screen, "begin", _pad(JOY_BUTTON_A)):
		return "'Begin without them' should show and fit: %s" % why
	if GameState.burrow_end_state["homes"][CURLY]["walk"] < 0.0 or is_instance_valid(screen) or camera.target == target:
		return "The walk begins and whoever is at the beds watches: %s." % GameState.burrow_end_state["homes"]
	world._tree().root.push_input(world._press(KEY_ESCAPE))
	await world._frames(3)
	if camera.target != target:
		return "Escape puts the camera back."
	screen = await _use(world, scene, "bays")
	return "The beds did not open again." if screen == null else _fits(screen, "the walk")


func test_the_home_page_works_by_key_and_pad_at_every_text_size() -> String:
	return await _in_the_house("beds", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var root: Window = world._tree().root
		var was: float = root.content_scale_factor
		var rack: Dictionary = GameState.pairing_state.duplicate(true)
		var problem: String = ""
		for size: float in [1.0, 1.15, 1.25]:
			root.content_scale_factor = size
			problem = await _home_page(world, scene)
			if problem != "":
				problem = "At text size %s: %s" % [size, problem]
				break
		root.content_scale_factor = was
		GameState.pairing_state = rack
		return problem)
