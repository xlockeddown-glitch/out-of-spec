extends RefCounted
## The page of a house call and the stand it opens at (slice 1190): E opens it on the real farm, one
## player alone gets through it with the keys on it, a gamepad reaches every key, a phone can read it,
## and the stand is in nobody's way.

const FarmTest: GDScript = preload("res://tests/test_groundfall_ui.gd")
const Calls: GDScript = preload("res://tests/test_house_call.gd")
const PadTest: GDScript = preload("res://tests/test_panel_pad.gd")
const PhoneTest: GDScript = preload("res://tests/test_phone_readable.gd")
const HOST: String = GameState.HOST_PLAYER_ID
## Half of what the stand takes up, with its turn.
const STAND_HALF_M: float = 1.6


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int) -> void:
	for i: int in count:
		await _tree().process_frame


## Opens `id` at a seeded draw, with the local player at the gauges.
func _begin(id: String) -> void:
	GameState.lab_xp = 1000000
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	HouseCall.start(GameState, id, GameClock.get_day_index())
	CoopWalkers.riding.erase(GameState.local_player_id)
	Calls.stand(GameState, GameState.local_player_id, HouseCall.spot(HouseCall.row(id)))


func _page(holder: Node) -> HouseCallUI:
	var page := HouseCallUI.new()
	holder.add_child(page)
	return page


func _settle(page: HouseCallUI) -> void:
	GameState.house_call_still_at = 0
	page._left_s = 0.0
	page._show_reading()
	page._refresh()


## Steps the number to `value` with the four keys, as a finger would.
func _dial_in(page: HouseCallUI, value: float) -> void:
	for i: int in 400:
		var off: float = value - page._value
		if absf(off) < 0.04:
			return
		var jumps: Array[float] = page._jumps()
		var big: bool = absf(off) >= jumps[3] - 0.01
		page._steps[(3 if big else 2) if off > 0.0 else (0 if big else 1)].pressed.emit()


func _press(page: HouseCallUI, id: String) -> String:
	var key: Button = page._keys[id]
	if not key.is_visible_in_tree() or key.disabled:
		return "%s can't be pressed (%s)." % [id, page._todo.text]
	key.pressed.emit()
	await _frames(3)
	return ""


## Reads and writes every point with the page's own keys.
func _read_all(page: HouseCallUI) -> String:
	for i: int in HouseCall.points(HouseCall.row_of(GameState)).size():
		_settle(page)
		_dial_in(page, page._shows)
		for id: String in ["write", "next"]:
			var problem: String = await _press(page, id)
			if problem != "":
				return "Point %d: %s" % [i + 1, problem]
	return "" if HouseCall.is_judging(GameState) else "After the last point there is nothing to decide."


func test_one_player_gets_through_it_with_the_keys_on_the_page() -> String:
	return await PadTest.new()._on_a_farm(func(holder: Node) -> String:
		for id: String in ["river_intake", "claim_hook", "pucker_bath"]:
			_begin(id)
			var page: HouseCallUI = _page(holder)
			if not page.open():
				return "%s did not open." % id
			await _frames(3)
			if not page._dial.visible or page._lab.visible or page._keys["friend"].visible or not page._keys["write"].disabled:
				return "%s: alone you start at the friend's gauge and wait for it to settle." % id
			page._process(9.0)
			if _tree().root.gui_get_focus_owner() != page._keys["write"]:
				return "%s: once it has settled Enter should write the number down." % id
			var problem: String = await _read_all(page)
			if problem != "":
				return "%s: %s" % [id, problem]
			if page._stepper.visible or not page._answers.visible or not page._chart.visible or page._chart._bands:
				return "%s: when all is read the page asks for the answer and does not color it in." % id
			if _tree().root.gui_get_focus_owner() in [page._keys["pass"], page._keys["close"], page._keys["fail"]]:
				return "%s: a second press of Enter would give an answer." % id
			var before: int = GameState.credits
			problem = await _press(page, Calls.right_job(GameState))
			if problem != "" or GameState.credits <= before:
				return "%s: the right answer should be paid. %s" % [id, problem]
			if not page.visible or not page._ended.visible or not page._chart._bands or page._answers.visible or page._keys["next"].visible:
				return "%s: the page should stay and show how it ended." % id
			page._keys["leave"].pressed.emit()
			if page.visible or page.can_open():
				return "%s: it is over." % id
			page.free()
		return "")


func test_closing_it_frees_the_gauge_and_walking_off_closes_it() -> String:
	return await PadTest.new()._on_a_farm(func(holder: Node) -> String:
		_begin("river_intake")
		var page: HouseCallUI = _page(holder)
		page.open()
		await _frames(3)
		if HouseCall.side_of(GameState, GameState.local_player_id) == "":
			return "Opening it takes a gauge."
		page._keys["leave"].pressed.emit()
		await _frames(2)
		if HouseCall.side_of(GameState, GameState.local_player_id) != "":
			return "Closing it frees the gauge."
		page.open()
		await _frames(3)
		Calls.stand(GameState, GameState.local_player_id, Calls.AWAY)
		await _frames(3)
		if page.visible or HouseCall.side_of(GameState, GameState.local_player_id) != "":
			return "Walking off closes it and frees the gauge."
		page.free()
		return "")


## A host that answers when the test says so, as over a slow line. The page reads the farm of this game,
## which stands for a guest's own copy: it changes only when the test changes it.
class SlowHost extends Node:
	signal answered(answer: Variant)
	var asked: Array = []

	func request(action: StringName, arguments: Array) -> Variant:
		asked.append([action] + arguments)
		return await answered

	func last() -> String:
		return str(asked[-1][1]) if not asked.is_empty() else ""


## The page of a guest with its first question on the way.
func _far_page(holder: Node, slow: SlowHost) -> HouseCallUI:
	_begin("river_intake")
	var page: HouseCallUI = _page(holder)
	holder.add_child(slow)
	page.set_farm(GameState, slow)
	page.open()
	return page


static func _said(side: String, shows: float, seen: int) -> Dictionary:
	return { "ok": true, "line": "", "side": side, "seen": seen, "shows": shows, "still_ms": 0 }


## The host's news of who reads what reaches this copy.
static func _news(side: String) -> void:
	HouseCall._seat(GameState, side, GameState.local_player_id)
	GameState.second_changed.emit()


func test_closing_before_the_host_answers_still_frees_the_gauge() -> String:
	return await PadTest.new()._on_a_farm(func(holder: Node) -> String:
		var slow := SlowHost.new()
		var page: HouseCallUI = _far_page(holder, slow)
		var seen: int = HouseCall.seen_of(GameState) + 1
		page.hide()
		slow.answered.emit(_said("ref", 20.0, seen))
		await _frames(1)
		if slow.last() != "leave" or int(slow.asked[-1][2]) < seen:
			return "It asked %s." % [slow.asked]
		# Nothing came back at all, and the news says the gauge is theirs.
		slow.answered.emit(null)
		_news("ref")
		page._process(2.0)
		if slow.asked.size() != 3 or slow.last() != "leave" or int(slow.asked[-1][2]) < HouseCall.seen_of(GameState):
			return "A lost answer: it asked %s." % [slow.asked]
		page.free()
		slow.free()
		return "")


func test_an_old_reading_can_not_be_written_down() -> String:
	return await PadTest.new()._on_a_farm(func(holder: Node) -> String:
		var slow := SlowHost.new()
		var page: HouseCallUI = _far_page(holder, slow)
		slow.answered.emit({ "ok": false, "line": "Busy." })
		page._process(2.0)
		if slow.asked.size() != 2 or slow.last() != "open":
			return "A page that got no gauge asks again: %s" % [slow.asked]
		slow.answered.emit(_said("ref", 20.0, HouseCall.seen_of(GameState) + 1))
		_news("ref")
		if page._keys["write"].disabled:
			return "The first reading can't be written down."
		HouseCall.call_of(GameState).point = 1  # The partner went on.
		HouseCall._raise(GameState)
		GameState.second_changed.emit()
		if slow.last() != "look" or not page._keys["write"].disabled:
			return "The old reading can be written at the new point, asked %s." % [slow.asked]
		slow.answered.emit(null)
		if not page._keys["write"].disabled or not is_nan(page._shows):
			return "After a lost answer the old reading is still there: %s" % page._shows
		var asked: int = slow.asked.size()
		page._process(2.0)
		if slow.asked.size() != asked + 1 or slow.last() != "look":
			return "It does not ask again: %s" % [slow.asked]
		slow.answered.emit(_said("ref", 100.0, HouseCall.seen_of(GameState)))
		if page._keys["write"].disabled or page._shows != 100.0:
			return "The new reading can't be written down."
		page.free()
		slow.free()
		return "")


func test_a_gauge_never_held_is_not_said_to_be_taken_over() -> String:
	return await PadTest.new()._on_a_farm(func(holder: Node) -> String:
		var slow := SlowHost.new()
		var page: HouseCallUI = _far_page(holder, slow)
		slow.answered.emit({ "ok": false, "line": "Busy." })
		HouseCall._raise(GameState)  # Something moved, so the refusal is put away.
		GameState.second_changed.emit()
		if page._todo.text.contains("take over"):
			return "Nobody took a gauge from them: %s" % page._todo.text
		page._process(2.0)
		slow.answered.emit(_said("ref", 20.0, HouseCall.seen_of(GameState) + 1))
		_news("ref")
		HouseCall._seat(GameState, "ref", "")  # The partner let the friend read.
		GameState.second_changed.emit()
		if not page._todo.text.contains("take over"):
			return "A gauge that was taken is not said: %s" % page._todo.text
		page.free()
		slow.free()
		return "")


func test_the_changed_sheet_line_goes_away_on_its_own() -> String:
	return await PadTest.new()._on_a_farm(func(holder: Node) -> String:
		var slow := SlowHost.new()
		var page: HouseCallUI = _far_page(holder, slow)
		slow.answered.emit(_said("ref", 20.0, HouseCall.seen_of(GameState) + 1))
		_news("ref")
		page._step("next")
		slow.answered.emit({ "ok": false, "line": HouseCall.line("moved_on") })
		if not page._todo.text.contains("Something changed"):
			return "The refusal is not shown: %s" % page._todo.text
		page._process(1.0)
		if not page._todo.text.contains("Something changed"):
			return "It went before one could read it: %s" % page._todo.text
		page._process(HouseCall.num("changed_note_s"))
		if page._todo.text.contains("Something changed"):
			return "The line still shows."
		page.free()
		slow.free()
		return "")


func test_the_end_shows_this_call_before_the_farm_has_heard_of_it() -> String:
	return await PadTest.new()._on_a_farm(func(holder: Node) -> String:
		for later: bool in [false, true]:
			var slow := SlowHost.new()
			GameState.house_call_state.ended = { "id": "pucker_bath", "verdict": "pass", "worst": 0.1, "pay": 111, "day": 1 }
			var page: HouseCallUI = _far_page(holder, slow)
			slow.answered.emit(_said("ref", 20.0, HouseCall.seen_of(GameState) + 1))
			_news("ref")
			var ended: Dictionary = { "id": "river_intake", "verdict": "fail", "worst": 7.5, "pay": 222, "day": 7 }
			if later:  # The partner decided, and the next call was open before this page heard of either.
				GameState.house_call_state.ended = ended
				HouseCall.start(GameState, "claim_hook", 10)
			else:
				page._step("fail")
				slow.answered.emit({ "ok": true, "line": "Done.", "ended": ended })
			if not page._ended.visible or not page._ended.text.contains("222") or page._todo.text != PlayerText.glue(HouseCall.end_line(ended)):
				return "It shows: %s %s" % [page._todo.text, page._ended.text]
			page.free()
			slow.free()
		return "")


func test_the_page_says_which_number_was_copied_wrong() -> String:
	return await PadTest.new()._on_a_farm(func(holder: Node) -> String:
		_begin("river_intake")
		var page: HouseCallUI = _page(holder)
		page.open()
		await _frames(3)
		var problem: String = await _read_all(page)
		if problem != "":
			return problem
		HouseCall.call_of(GameState).rows[2].gauge += 4.0
		problem = await _press(page, "pass")
		if problem != "" or int(HouseCall.call_of(GameState).point) != 2 or not page._todo.text.contains("row 3"):
			return "%s The page says: %s" % [problem, page._todo.text]
		page.free()
		return "")


## Every state of the page, for the two checks below.
func _each_state(holder: Node, check: Callable) -> String:
	for id: String in ["river_intake", "claim_hook", "pucker_bath"]:
		_begin(id)
		var page: HouseCallUI = _page(holder)
		page.open()
		await _frames(4)
		_settle(page)
		var wrong: String = await check.call(page, "the gauge")
		if wrong == "":
			GameState.house_call_step("swap", Calls._seen(GameState))
			await _frames(4)
			_settle(page)
			wrong = await check.call(page, "the reference")
		if wrong == "":
			wrong = await _read_all(page)
		if wrong == "":
			page._step(Calls.wrong_job(GameState))
			await _frames(4)
			if not page._todo.text.begins_with("Look again"):
				return "%s: a wrong answer should say so, not: %s" % [id, page._todo.text]
			wrong = await check.call(page, "the answer")
		if wrong == "":
			page._step(Calls.right_job(GameState))
			await _frames(4)
			wrong = await check.call(page, "the end")
		page.free()
		if wrong != "":
			return "%s: %s" % [id, wrong]
	return ""


func test_a_pad_reaches_every_key() -> String:
	var pad: RefCounted = PadTest.new()
	return await pad._on_a_farm(func(holder: Node) -> String:
		return await _each_state(holder, func(page: HouseCallUI, state: String) -> String:
			page._focus_on("write")
			return await pad._reaches_all(page, state)))


func test_a_phone_can_read_and_press_it() -> String:
	var phone: RefCounted = PhoneTest.new()
	return await phone._on_a_phone(func(zoom: PhoneZoom) -> String:
		return await _each_state(_tree().root, func(page: HouseCallUI, state: String) -> String:
			var late: String = await PhoneTest._until_the_phone_looks([page])
			if late != "":
				return "%s: %s" % [state, late]
			var pages: Array[Node] = [page]
			var wrong: String = await phone._wrong(pages, zoom)
			return "" if wrong == "" else "%s: %s" % [state, wrong]))


# --- The stand -------------------------------------------------------------------

func test_e_opens_it_on_the_real_farm_and_the_stand_comes_and_goes() -> String:
	return await FarmTest.new()._on_the_farm(func(world: RefCounted, farm: Node) -> String:
		GameState.lab_xp = 1000000
		var stand := farm.find_child("HouseCallProps", true, false) as HouseCallProps
		var page := farm.find_child("HouseCallUI", true, false) as HouseCallUI
		if stand == null or page == null or stand.get_child_count() > 0:
			return "The farm has the stand and the page, and nothing stands there without a call."
		for place: Dictionary in HouseCall.rows():
			await world._stand(HouseCall.spot(place) + Vector2(1.0, 1.0))
			HouseCall.start(GameState, place.id, GameClock.get_day_index())
			await world._frames(2)
			if stand.get_child_count() < 4 or Vector2(stand.position.x, stand.position.z).distance_to(HouseCall.spot(place)) > 0.01:
				return "%s: nothing stands there." % place.id
			var verb: Dictionary = farm.verb_target()
			if not verb.has("house_call"):
				return "%s: E should be the house call, not %s." % [place.id, verb]
			# The nearest thing gets E, so nothing may be nearer than the gauges from any side.
			for turn: int in 8:
				await world._stand(HouseCall.spot(place) + Vector2.from_angle(TAU * (turn + 1) / 8.0) * 1.9)
				if not farm.verb_target().has("house_call"):
					return "%s: from side %d, E goes to %s." % [place.id, turn, farm.verb_target()]
			await world._stand(HouseCall.spot(place) + Vector2(1.0, 1.0))
			_tree().root.push_input(world._press(KEY_E))
			await world._frames(4)
			if not page.visible or HouseCall.side_of(GameState, HOST) != HouseCall.GAUGE:
				return "%s: E did not open it." % place.id
			page.hide()
			await world._frames(2)
			# The friend beside it keeps their own E.
			await world._stand(HouseCall.spot(place) + Vector2(9.0, 0.0))
			# The walker itself moves on the next physics step.
			for i: int in 3:
				await _tree().physics_frame
			await world._frames()
			if farm.verb_target().has("house_call") or not farm._house_call_hint().begins_with(HouseCall.line("hint")):
				return "%s: from 9 m it is only a hint, got %s." % [place.id, farm._house_call_hint()]
			GameState.house_call_state = HouseCall.clean()
			GameState.second_changed.emit()
			await world._frames(2)
			if stand.get_child_count() > 0:
				return "%s: the stand should be packed up." % place.id
		return "")


func test_the_stand_is_in_nobodys_way() -> String:
	var standing: Array[Vector2] = []
	for id: String in NpcRounds.ids():
		for stop: Dictionary in NpcRounds.stops(id):
			if stop["zone"] == NpcRounds.FARM:
				standing.append(stop["at"])
	for place: Dictionary in HouseCall.rows():
		var wrong: String = _in_the_way(HouseCall.spot(place), standing)
		if wrong != "":
			return "%s: %s" % [place.id, wrong]
	return ""


static func _in_the_way(at: Vector2, standing: Array[Vector2]) -> String:
	for usable: Vector2 in _usable():
		if usable.distance_to(at) < HouseCall.num("reach_m") + 1.6:
			return "something else to use stands at %s." % usable
	for turn: int in 17:
		var p: Vector2 = at if turn == 16 else at + Vector2.from_angle(TAU * turn / 16.0) * STAND_HALF_M
		if BiomeData.on_road(p) or DrawnPaths.on_drawn_path(p, 0.3):
			return "%s is on a road." % p
		if WestRiver.shore_m(p) < 0.5 or PuckerLake.shore_m(p) < 0.5:
			return "%s is at the water's edge." % p
		if absf(Terrain.height(p, {}) - Terrain.height(at, {})) > 0.3:
			return "%s is on a slope: %.2f m off." % [p, Terrain.height(p, {}) - Terrain.height(at, {})]
		for box: Vector4 in BiomeData.spots(7) + BiomeData.SCENE_SPOTS:
			if Rect2(box.x - box.z, box.y - box.w, 2.0 * box.z, 2.0 * box.w).grow(0.3).has_point(p):
				return "%s is inside the solid %s." % [p, box]
		for world: int in range(1, 31):
			if OrePocket.cells(world).has(Terrain.cell_at(p)):
				OrePocket.reset()
				return "seed %d has an ore pocket at %s." % [world, p]
		for person: Vector2 in standing:
			if person.distance_to(p) < 1.2:
				return "%s is too near whoever stands at %s." % [p, person]
	OrePocket.reset()
	return ""


## The stands, doors and trays that have a prompt of their own and never move.
static func _usable() -> Array[Vector2]:
	var out: Array[Vector2] = [LandMeasure.AIRLOCK, SurveyNails.POST, SurveyNails.BOARD, HonestyTin.AT, Fishing.RACK, Fishing.BENCH, Fishing.DINER]
	for row: Array in MugTrays.POINTS + EggRuns.POINTS + WashLine.POINTS:
		out.append_array(row)
	return out
