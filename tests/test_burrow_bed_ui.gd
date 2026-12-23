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


func test_the_chosen_kind_stands_out_when_the_focus_moves_on() -> String:
	return await _in_the_house("beds", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var screen: BurrowBedUI = await _use(world, scene, "bays")
		if screen == null:
			return "The beds did not open."
		var id: String = BurrowSoil.KINDS[1]
		var why: String = await _press(world, screen, "bay_" + id)
		if why != "":
			return why
		world._tree().root.push_input(world._press(KEY_RIGHT))
		await world._frames(3)
		var next: Button = screen._buttons["bay_" + BurrowSoil.KINDS[2]]
		if not next.has_focus() or screen.kind != id:
			return "An arrow key moves the focus and leaves the kind: %s" % screen.kind
		for each: String in BurrowSoil.KINDS:
			if screen._buttons["bay_" + each].button_pressed != (each == id):
				return "Only the chosen kind is down, not %s." % each
		var bay: Button = screen._buttons["bay_" + id]
		var plain := next.get_theme_stylebox(&"normal") as StyleBoxFlat
		for state: StringName in [&"pressed", &"hover_pressed"]:
			var chosen := bay.get_theme_stylebox(state) as StyleBoxFlat
			if absf(chosen.bg_color.get_luminance() - plain.bg_color.get_luminance()) < 0.4:
				return "The chosen kind looks like the others (%s)." % state
			if absf(chosen.bg_color.get_luminance() - bay.get_theme_color("font_%s_color" % state).get_luminance()) < 0.5:
				return "The chosen kind can't be read (%s)." % state
		return "")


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


func _focus_key(screen: BurrowBedUI) -> String:
	return str(screen._buttons.find_key(screen.get_viewport().gui_get_focus_owner()))


## Enter once more, wherever the focus is now.
func _enter_again(world: ClaimWorld) -> void:
	world._tree().root.push_input(world._press(KEY_ENTER))
	await world._frames(3)


func test_a_second_enter_after_a_read_does_no_harm() -> String:
	return await _in_the_house("met", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		for lead: int in BurrowSoil.LEADS:
			GameState.burrow_end_state["probes"][lead] = { "depth": 10 + 10 * lead, "from": GameClock.elapsed_days - 1.0 }
		var screen: BurrowBedUI = await _use(world, scene, "bench")
		if screen == null:
			return "The bench did not open."
		var depth: int = screen.bench_depth()
		for lead: int in [0, 2]:
			var why: String = await _press(world, screen, "read_%d" % lead)
			if why != "" or _focus_key(screen) != "bury_%d" % lead:
				return "After reading lead %d the focus is on %s. %s" % [lead, _focus_key(screen), why]
			await _enter_again(world)
			if not is_instance_valid(screen) or screen.bench_depth() != depth:
				return "A second Enter closed the page or moved the dial."
		# A friend reads the lead I am on.
		screen.button_for("read_1").grab_focus()
		GameState.burrow_end_state["probes"][1] = {}
		GameState.burrow_end_changed.emit()
		await world._frames(3)
		return "" if _focus_key(screen) == "bury_1" else "A friend's reading sent the focus to %s." % _focus_key(screen))


func test_a_second_enter_after_a_dig_does_no_harm() -> String:
	return await _in_the_house("probes", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var screen: BurrowBedUI = await _use(world, scene, "bays")
		if screen == null:
			return "The beds did not open."
		var right: Dictionary = SoilTest.new()._bed(CURLY)
		for want: String in ["bed/shallow", "bed/right"]:
			if want == "bed/right":
				screen.dials().merge(right, true)
				screen._refresh()
			var why: String = await _press(world, screen, "dig")
			if why != "" or not _said(screen, BurrowCase.line(want)) or _focus_key(screen) != "bay_" + CURLY:
				return "After '%s' the focus is on %s: %s %s" % [want, _focus_key(screen), why, screen._message.text]
			var mine: Dictionary = screen.dials().duplicate()
			var from: float = GameClock.elapsed_days
			await _enter_again(world)
			if not is_instance_valid(screen) or screen.dials() != mine or screen.kind != CURLY or (GameClock.elapsed_days - from) * 24.0 > 0.5:
				return "A second Enter after '%s' closed the page, moved a dial or dug." % want
			if want == "bed/shallow" and not _said(screen, BurrowCase.line(want)):
				return "A second Enter lost the hint: %s" % screen._message.text
		# A friend finishes the bay whose dial I am on.
		var other: String = BurrowSoil.KINDS[1]
		await _press(world, screen, "bay_" + other)
		await _press(world, screen, "water_1")
		GameState.burrow_end_state["bays"][other] = SoilTest.new()._bed(other)
		GameState.burrow_end_changed.emit()
		await world._frames(3)
		return "" if _focus_key(screen) == "bay_" + other else "A friend's bed sent the focus to %s." % _focus_key(screen))


func test_a_second_enter_keeps_the_good_news() -> String:
	return await _in_the_house("probes", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var soil := SoilTest.new()
		for want: String in ["bed/right", "bed/all"]:
			GameState.burrow_end_state["bays"] = {}
			if want == "bed/all":
				for id: String in BurrowSoil.KINDS.slice(1):
					GameState.burrow_end_state["bays"][id] = soil._bed(id)
			var screen: BurrowBedUI = await _use(world, scene, "bays")
			if screen == null:
				return "The beds did not open."
			screen.dials().merge(soil._bed(CURLY), true)
			screen._refresh()
			var why: String = await _press(world, screen, "dig")
			if why != "" or not _said(screen, BurrowCase.line(want)):
				return "Setup, '%s': %s %s" % [want, why, screen._message.text]
			await _enter_again(world)
			if not _said(screen, BurrowCase.line(want)):
				return "A second Enter lost '%s': '%s'" % [want, screen._message.text]
			await _press(world, screen, "bay_" + BurrowSoil.KINDS[1])
			if screen._message.text != "":
				return "Another bay clears it: %s" % screen._message.text
		return "")


## A friend's doing, as the farm shows it.
func _friend_puts(lead: int, depth: int) -> void:
	GameState.burrow_end_state["probes"][lead] = { "depth": depth, "from": GameClock.elapsed_days }
	GameState.burrow_end_changed.emit()


## Presses the lead's Bury or Move: refused once, the lead still at `depth`, then moved to the dial's depth.
func _refused_once(world: ClaimWorld, screen: BurrowBedUI, lead: int, depth: int) -> String:
	var probes: Array = GameState.burrow_end_state["probes"]
	await _press(world, screen, "bury_%d" % lead)
	if not _said(screen, BurrowCase.line("probe/changed")) or probes[lead].get("depth") != depth:
		return "The first press should be refused: %s '%s'" % [probes, screen._message.text]
	await _press(world, screen, "bury_%d" % lead)
	if not _said(screen, BurrowCase.line("probe/moved") % screen.bench_depth()) or probes[lead].get("depth") != screen.bench_depth():
		return "The next press should move it: %s '%s'" % [probes, screen._message.text]
	return ""


func test_a_friends_new_bury_is_refused_once() -> String:
	return await _in_the_house("met", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var probes: Array = GameState.burrow_end_state["probes"]
		probes[1] = { "depth": 20, "from": GameClock.elapsed_days - 1.0 }
		var screen: BurrowBedUI = await _use(world, scene, "bench")
		if screen == null:
			return "The bench did not open."
		# My bury is refused, I read another lead, then a friend buries at the depth I had asked for.
		await _press(world, screen, "bury_0")
		if not _said(screen, BurrowCase.line("probe/taken")):
			return "Setup: the depth is taken: '%s'" % screen._message.text
		await _press(world, screen, "read_1")
		if not probes[1].is_empty():
			return "Setup: the other lead is read: '%s'" % screen._message.text
		_friend_puts(0, 20)
		await _press(world, screen, "depth_5")
		var why: String = await _refused_once(world, screen, 0, 20)
		if why != "":
			return why
		# The focus is on Bury after a read, and a friend buries before the second Enter.
		probes[1] = { "depth": 10, "from": GameClock.elapsed_days - 1.0 }
		GameState.burrow_end_changed.emit()
		await _press(world, screen, "read_1")
		_friend_puts(1, 45)
		await _enter_again(world)
		if probes[1].get("depth") != 45 or not _said(screen, BurrowCase.line("probe/changed")):
			return "A second Enter moved the friend's lead: %s '%s'" % [probes, screen._message.text]
		# A page opened since has seen it all.
		_friend_puts(2, 50)
		screen = await _use(world, scene, "bench")
		await _press(world, screen, "bury_2")
		return "" if probes[2].get("depth") == screen.bench_depth() else "A page opened again starts clean: '%s'" % screen._message.text)


func test_alone_a_lead_never_asks_twice() -> String:
	return await _in_the_house("met", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var probes: Array = GameState.burrow_end_state["probes"]
		var screen: BurrowBedUI = await _use(world, scene, "bench")
		if screen == null:
			return "The bench did not open."
		for step: String in ["in", "moved", "moved", "read", "in"]:
			if step == "read":
				GameClock.elapsed_days += 1.0
				await world._frames(3)
				await _press(world, screen, "read_0")
				if not probes[0].is_empty():
					return "The lead should be read: '%s'" % screen._message.text
				continue
			await _press(world, screen, "depth_5")
			await _press(world, screen, "bury_0")
			if not _said(screen, BurrowCase.line("probe/" + step) % screen.bench_depth()) or probes[0].get("depth") != screen.bench_depth():
				return "One press should do ('%s'): %s '%s'" % [step, probes[0], screen._message.text]
		return "")


## Runs `body` on a guest's page. The host's book is `host[0]`; the page's is only brought up to date by _show.
## With `host[1]` false the host does what it is asked, but its answer is lost.
func _as_guest(body: Callable) -> String:
	return await _in_the_house("met", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var host: Array = [GameState.burrow_end_state.duplicate(true), true]
		host[0]["probes"][1] = { "depth": 10, "from": GameClock.elapsed_days - 1.0 }
		_show(host)
		var screen: BurrowBedUI = await _use(world, scene, "bench")
		if screen == null:
			return "The bench did not open."
		var remote: Callable = FarmCommands.remote
		FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
			var page: Dictionary = GameState.burrow_end_state
			GameState.burrow_end_state = host[0]
			FarmCommands.guest = false
			var answer: Variant = FarmCommands.execute(GameState.local_player_id, action, args)
			FarmCommands.guest = true
			GameState.burrow_end_state = page
			return answer if host[1] else null
		FarmCommands.guest = true
		var why: String = await body.call(world, screen, host)
		FarmCommands.guest = false
		FarmCommands.remote = remote
		return why)


func _show(host: Array) -> void:
	GameState.burrow_end_state = host[0].duplicate(true)
	GameState.burrow_end_changed.emit()


func test_a_guests_own_late_bury_never_asks_twice() -> String:
	return await _as_guest(func(world: ClaimWorld, screen: BurrowBedUI, host: Array) -> String:
		for late: bool in [true, false, true]:
			await _press(world, screen, "depth_5")
			await _press(world, screen, "bury_0")
			if host[0]["probes"][0].get("depth") != screen.bench_depth():
				return "My own lead asked twice: %s '%s'" % [host[0]["probes"], screen._message.text]
			if not late:
				_show(host)
		return "")


func test_a_friends_move_after_a_lost_answer_is_refused_once() -> String:
	return await _as_guest(func(world: ClaimWorld, screen: BurrowBedUI, host: Array) -> String:
		host[1] = false
		await _press(world, screen, "bury_0")
		host[1] = true
		if host[0]["probes"][0].get("depth") != 20 or not _said(screen, FarmCommands.MAYBE_DONE_TEXT):
			return "Setup: buried, and no answer: %s '%s'" % [host[0]["probes"], screen._message.text]
		host[0]["probes"][0] = { "depth": 40, "from": GameClock.elapsed_days }
		_show(host)
		await _press(world, screen, "read_1")
		if not host[0]["probes"][1].is_empty():
			return "Setup: the other lead is read: '%s'" % screen._message.text
		await _press(world, screen, "bury_0")
		if host[0]["probes"][0]["depth"] != 40 or not _said(screen, BurrowCase.line("probe/changed")):
			return "The friend's lead was moved: %s '%s'" % [host[0]["probes"], screen._message.text]
		await _press(world, screen, "bury_0")
		return "" if host[0]["probes"][0]["depth"] == 20 else "The next press should move it: '%s'" % screen._message.text)


func test_a_paid_hint_is_there_again_and_the_dials_give_none() -> String:
	return await _in_the_house("probes", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var hint: String = BurrowCase.line("bed/shallow")
		GameState.burrow_end_state["bays"][CURLY] = { "depth": 5, "water": 0, "pipe": 26 }
		var screen: BurrowBedUI = await _use(world, scene, "bays")
		if screen == null or not _said(screen, hint):
			return "Opened again, the page should give the standing bed's hint."
		# The hint is the bed's: dials that would earn another one, or none, change nothing.
		for press: String in ["pipe_5", "pipe_5"]:
			await _press(world, screen, press)
			if not _said(screen, hint):
				return "The dials changed the hint: %s" % screen._message.text
		await _press(world, screen, "bay_" + BurrowSoil.KINDS[1])
		await _press(world, screen, "pipe_5")
		if screen._message.text != "":
			return "An undug bay has no hint: %s" % screen._message.text
		await _press(world, screen, "bay_" + CURLY)
		if not _said(screen, hint):
			return "Chosen again, the bay should give its hint: %s" % screen._message.text
		# A friend digs it anew: another wrong bed, then a right one.
		GameState.burrow_end_state["bays"][CURLY] = { "depth": 5, "water": 0, "pipe": 38 }
		GameState.burrow_end_changed.emit()
		if not _said(screen, BurrowCase.line("bed/pipe")):
			return "A friend's wrong bed has its own hint: %s" % screen._message.text
		GameState.burrow_end_state["bays"][CURLY] = SoilTest.new()._bed(CURLY)
		GameState.burrow_end_changed.emit()
		return "" if screen._message.text == "" else "A right bed has no hint: %s" % screen._message.text)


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
