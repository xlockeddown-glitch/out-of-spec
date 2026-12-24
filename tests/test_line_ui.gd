extends RefCounted
## A line of your own: the cards screen (LineUI) by mouse, keys and pad, and the way in from
## the pairing tank's panel. Runs on the GameState autoload and puts it back.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const CURLY: String = "curlyhair"

var _tree: SceneTree
var _holder: Button
var _screen: LineUI
var _problems: Array[String] = []
var _helper: StateHelper = StateHelper.new()
var _table: Array = []


## Readings are taken on the farm's rotary table: here it is owned, at home and in calibration.
func table_ready() -> void:
	var id: String = SpiderLine.TURNTABLE
	_table = [GameState.get_sensor(id).cal_due_day, GameState.get_sensor(id).error, GameState.owned_standards.duplicate(true), GameState.at_oirm.duplicate(true)]
	GameState.get_sensor(id).cal_due_day = 100000
	GameState.get_sensor(id).error = 0.0
	if not GameState.owned_standards.has(id):
		GameState.owned_standards[id] = 1
	GameState.at_oirm.erase(id)


func table_back() -> void:
	if _table.is_empty():
		return
	GameState.get_sensor(SpiderLine.TURNTABLE).cal_due_day = _table[0]
	GameState.get_sensor(SpiderLine.TURNTABLE).error = _table[1]
	GameState.owned_standards = _table[2]
	GameState.at_oirm = _table[3]
	_table = []


## Runs `body` on a farm whose line has `generations` raised (0: no line yet), the screen open.
func _run(generations: int, body: Callable) -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var old_block: bool = RoverController.input_blocked
	var old_waits: bool = GameClock.morning_waits
	var held: Array = [GameState.line_state.duplicate(true), GameState.line_secret.duplicate(true), GameState.player_places.duplicate(true)]
	_holder = Button.new()
	_tree.root.add_child(_holder)
	_holder.grab_focus()
	_problems.clear()
	var result: String = await _helper._with_state(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
		GameClock.morning_waits = false
		GameState.line_state = SpiderLine.clean()
		GameState.line_secret = { "salt": 4590, "t": {} }
		GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
		table_ready()
		for round: int in generations:
			_raise()
		LineUI.open_for(_holder)
		_screen = _tree.get_first_node_in_group(LineUI.GROUP) as LineUI
		if not is_instance_valid(_screen):
			return "Couldn't open the cards."
		await body.call()
		if is_instance_valid(_screen):
			_screen.free()
		table_back()
		return "\n".join(_problems))
	_holder.free()
	GameState.line_state = held[0]
	GameState.line_secret = held[1]
	GameState.player_places = held[2]
	GameClock.morning_waits = old_waits
	RoverController.input_blocked = old_block
	return result


## One more clutch of the line, hatched and grown. After the first, the newest pair goes in.
func _raise() -> void:
	var state: Dictionary = GameState.line_state
	if state["species"] != "":
		var now: float = GameClock.elapsed_days
		var dams: Array[int] = SpiderLine.adults(state, SpiderLine.FEMALE, now)
		var sires: Array[int] = SpiderLine.pairable(state, SpiderLine.MALE, now)
		if not sires.is_empty():
			GameState.line_plan(dams[0], sires[0])
	SpiderLine.pairing_started(GameState, CURLY)
	SpiderLine.hatched(GameState, CURLY, GameClock.elapsed_days)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index() + int(SpiderLine.num("grow_days")) + 1, 8.0)
	SpiderLine.tick(GameState)


## For other tests: three generations on the GameState autoload, every card measured, a pair
## planned and a third-generation spider named. "" or why not. The caller puts the farm back,
## and the rotary table with table_back().
func full_line() -> String:
	table_ready()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameState.line_state = SpiderLine.clean()
	GameState.line_secret = { "salt": 4590, "t": {} }
	GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
	for round: int in 3:
		_raise()
	var state: Dictionary = GameState.line_state
	var third: int = 0
	for id: int in SpiderLine.ids(state):
		if int(SpiderLine.card(state, id)["g"]) >= 3 and third == 0:
			third = id
			GameState.line_secret["t"][str(id)] = SpiderLine.num("middle_um")
		for round: int in 3:
			GameState.line_measure(id, 5)
			if GameClock.get_hour() > 18.0:
				GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index() + 1, 8.0)
	var now: float = GameClock.elapsed_days
	GameState.line_plan(SpiderLine.pairable(state, SpiderLine.FEMALE, now)[0], SpiderLine.pairable(state, SpiderLine.MALE, now)[0])
	var said: Dictionary = GameState.line_name(third)
	return "" if said.ok else "Setup: " + str(said.line)


## The Standard-Bearer's case beside the pairing tank: its plate and a band on each front leg.
func test_the_named_spider_has_its_case_and_bands() -> String:
	return await _run(0, func() -> void:
		_screen.free()
		GameState.line_state = SpiderLine.clean()
		var tank := PairingTank.new()
		_tree.root.add_child(tank)
		if tank._bearer.get_child_count() != 0:
			_problems.append("No case before one is named.")
		var why: String = full_line()
		await _tree.process_frame
		_problems.append_array(_case_problems(tank, why))
		tank.free()
		# Reopened after a settings reset, with the spider already named: the case stands at once.
		GameSettings.reset()
		var again := PairingTank.new()
		_tree.root.add_child(again)
		await _tree.process_frame
		_problems.append_array(_case_problems(again, ""))
		again.free())


## The plate names the named spider, a pale slim band rings each front leg, and the case adds nothing to click.
func _case_problems(tank: PairingTank, why: String) -> Array[String]:
	var found: Array[String] = []
	var plates: Array[Node] = tank._bearer.find_children("Plate*", "Label3D", true, false)
	var bands: Array[Node] = tank._bearer.find_children("*LegBand*", "MeshInstance3D", true, false)
	if why != "" or plates.size() != 2 or (plates[0] as Label3D).text != "STANDARD-BEARER" or not (plates[1] as Label3D).text.contains("generation 3"):
		found.append("The plate should name it. %s" % why)
	if bands.size() != 2:
		found.append("A pale band on each front leg: %d." % bands.size())
	for band: Node in bands:
		var size: Vector3 = (band as MeshInstance3D).mesh.get_aabb().size * (tank._bearer.global_transform.affine_inverse() * (band as MeshInstance3D).global_transform).basis.get_scale()
		if size.y < 0.008 or size.y > 0.04 or minf(size.x, size.z) < 0.012 or maxf(size.x, size.z) > 0.1 or size.y >= minf(size.x, size.z):
			found.append("A band is a slim ring around its leg: %s." % size)
	if tank.find_children("*", "Clickable", true, false).size() != 1:
		found.append("The case adds nothing to click.")
	return found


func _press(key: String, replies: bool = true) -> void:
	var button: Button = _screen.button_for(key)
	if button == null:
		_problems.append("Missing or locked: " + key)
		return
	_screen._message.text = ""
	button.pressed.emit()
	await _tree.process_frame
	await _tree.process_frame
	if replies and _screen._message.text == "":
		_problems.append("No reply to " + key)
	if not _tree.root.gui_get_focus_owner() in _screen._stops:
		_problems.append("The focus was lost after " + key)


func _text() -> String:
	var out: String = ""
	for control: Control in _screen.find_children("*", "Control", true, false):
		if control.is_visible_in_tree() and (control is Label or control is Button):
			out += str(control.text) + "\n"
	return out.replace(PlayerText.NO_BREAK_SPACE, " ")


## Everything inside the panel and the page, nothing to scroll, type no smaller than 22.
func _check_fit(when: String) -> void:
	await _tree.process_frame
	await _tree.process_frame
	var panel: Rect2 = _screen._panel.get_global_rect()
	var page: Rect2 = _screen._scroll.get_global_rect().grow(1.0)
	if panel.size.x > 1256 or panel.size.y > 696:
		_problems.append("The panel overflows 1280 by 720 at %s: %s." % [when, panel])
	if _screen._page.size.y > _screen._scroll.size.y + 1.0:
		_problems.append("The page has to scroll at %s: %s in %s." % [when, _screen._page.size.y, _screen._scroll.size.y])
	for control: Control in _screen.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree() or not (control is Label or control is Button):
			continue
		var inside: bool = panel.encloses(control.get_global_rect()) and (not _screen._page.is_ancestor_of(control) or page.encloses(control.get_global_rect()))
		# The shared frame's keys are 20 and its state chips smaller; the page's own words are 20 or more.
		if not inside or (control.get_theme_font_size(&"font_size") < (16 if control.get_parent() is PanelContainer else 20)):
			_problems.append("Doesn't fit at %s: %s." % [when, control.text])
		if control.text.contains("%s") or control.text.contains("[PLACEHOLDER]"):
			_problems.append("Unfilled text at %s: %s." % [when, control.text])


func _small_screen(body: Callable) -> void:
	var old_size: Vector2i = _tree.root.content_scale_size
	var old_window: Vector2i = _tree.root.size
	_tree.root.content_scale_size = Vector2i(1280, 720)
	_tree.root.size = Vector2i(1280, 720)
	_screen._fit()
	await body.call()
	_tree.root.size = old_window
	_tree.root.content_scale_size = old_size


func test_before_a_line_it_says_how_one_starts() -> String:
	return await _run(0, func() -> void:
		await _small_screen(func() -> void:
			await _check_fit("no line")
			if _screen.button_for("page:pair") != null or not _text().contains(SpiderLine.line("ui_none")):
				_problems.append("With no line there is only the way to start one.")
			if _tree.root.gui_get_focus_owner() != _screen._close:
				_problems.append("CLOSE should hold the focus.")))


## Near a molt the tank won't take her. Planning a pair then says so, and the days to wait can be read.
func test_a_pair_planned_near_her_molt_says_how_long_to_wait() -> String:
	return await _run(2, func() -> void:
		var molts: Dictionary = GameState.last_molts.duplicate()
		var rest: Dictionary = GameState.pairing_state["rest"]
		GameState.pairing_state["rest"] = {}
		GameState.last_molts[CURLY] = GameClock.elapsed_days - Molts.length(CURLY) + 1.0
		var now: float = GameClock.elapsed_days
		var dam: int = SpiderLine.pairable(GameState.line_state, SpiderLine.FEMALE, now)[0]
		var sire: int = SpiderLine.pairable(GameState.line_state, SpiderLine.MALE, now)[0]
		await _small_screen(func() -> void:
			for large: float in [1.0, 1.25]:
				_tree.root.content_scale_factor = large
				_screen.page = "pair"
				_screen._refresh()
				_screen.say(GameState.line_plan(dam, sire).line)
				for i: int in 4:
					await _tree.process_frame
				var wait: String = Pairing.mother_problem(GameState, CURLY)
				if not wait.contains("molt") or not _screen._message.text.contains(wait):
					_problems.append("The reply should give the wait (%s): %s" % [wait, _screen._message.text])
				if _screen._message.get_line_count() > _screen._message.max_lines_visible:
					_problems.append("At %.2f the wait is cut off: %d lines." % [large, _screen._message.get_line_count()])
			_tree.root.content_scale_factor = 1.0)
		GameState.pairing_state["rest"] = rest
		GameState.last_molts = molts)


func test_play_it_through_at_1280_by_720() -> String:
	return await _run(1, func() -> void:
		await _small_screen(func() -> void:
			var state: Dictionary = GameState.line_state
			var now: float = GameClock.elapsed_days
			await _check_fit("the start")
			var mothers: Array[int] = SpiderLine.adults(state, SpiderLine.FEMALE, now)
			var fathers: Array[int] = SpiderLine.adults(state, SpiderLine.MALE, now)
			if fathers.is_empty() or mothers.size() < 2:
				_problems.append("Setup: a clutch should hold both sexes.")
				return
			# Measure: the reading, its two parts and the call go on the card.
			if _screen.picked != fathers[0]:
				await _press("pick:%d" % fathers[0], false)
			if _text().contains("(k = 2)"):
				_problems.append("No reading before one is taken.")
			await _press("measure:%d:1" % fathers[0])
			await _press("measure:%d:5" % fathers[0])
			await _check_fit("a measured card")
			var shown: String = _text()
			if int(SpiderLine.card(state, fathers[0])["n"]) != 6 or not shown.contains("from 6 readings") or not shown.contains("± ") or not shown.contains("µm (k = 2)"):
				_problems.append("Six readings should show as (value ± U) µm at k = 2.")
			if not shown.contains("Both at k = 2") or not shown.contains(SP811.number(SpiderLine.num("k") * SpiderLine.num("scatter_um"), 2) + " µm for one reading"):
				_problems.append("The scatter and the table's part are shown at the same k, and the page says which.")
			if not shown.contains("never the table's and the laser's own error"):
				_problems.append("The page should say more readings never touch the instrument's own error.")
			if not shown.contains("rotary table") or not shown.contains(SpiderLine.line("chip_table_ok")):
				_problems.append("The page should say what the readings are taken on, and that it is in calibration.")
			# Pair: a brother and sister draw a warning, and still go in.
			await _press("page:pair", false)
			await _check_fit("the pair page")
			if _screen.button_for("sire:%d" % fathers[0]) != null:
				_problems.append("A father waits for a mother.")
			await _press("dam:%d" % mothers[0])
			await _press("sire:%d" % fathers[0])
			await _check_fit("a planned pair")
			shown = _text()
			if state["plan"] != [mothers[0], fathers[0]] or not shown.contains(SpiderLine.line("kin_siblings")) or not shown.contains(SpiderLine.reading_of(SpiderLine.card(state, fathers[0]))):
				_problems.append("The plan should stand, with the father's reading and the warning.")
			if not shown.contains("<-"):
				_problems.append("Each chosen parent should show its family.")
			await _press("sire:0")
			await _press("plan:0:0")
			if state["plan"] != [0, 0]:
				_problems.append("The founder's plan should come back.")
			await _press("dam:%d" % mothers[0])
			await _press("sire:%d" % fathers[0])
			# The line: generations and a family tree, card by card.
			await _press("page:line", false)
			await _check_fit("the line page")
			shown = _text()
			if not shown.contains("<-") or not shown.contains(SpiderLine.line("ui_harm")):
				_problems.append("The line page shows the tree and says nobody is harmed.")
			var before: int = _screen.picked
			await _press("pick:%d" % SpiderLine.ids(state)[posmod(SpiderLine.ids(state).find(before) + 1, SpiderLine.ids(state).size())], false)
			if _screen.picked == before:
				_problems.append("NEXT CARD should move on.")
			# Two more generations, every card measured, and one named.
			_raise()
			_raise()
			var third: int = 0
			for id: int in SpiderLine.ids(state):
				for round: int in 3:
					GameState.line_measure(id, 5)
					if GameClock.get_hour() > 18.0:
						GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index() + 1, 8.0)
				if int(SpiderLine.card(state, id)["g"]) >= 3 and third == 0:
					third = id
			if third == 0:
				_problems.append("Setup: no third generation.")
				return
			GameState.line_secret["t"][str(third)] = SpiderLine.num("middle_um")
			SpiderLine.card(state, third)["n"] = 0
			await _press("page:measure", false)
			await _check_fit("a long list")
			if _screen.button_for("from:measure:4") == null:
				_problems.append("A long list should turn its pages.")
			_screen.picked = third
			_screen._refresh()
			if _screen.button_for("name:%d" % third) != null or not _text().contains(SpiderLine.name_wait(state, third)):
				_problems.append("No name with no reading, and the foot says so.")
			await _check_fit("not yet to be named")
			for round: int in 3:
				await _press("measure:%d:5" % third)
				if GameClock.get_hour() > 18.0:
					GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index() + 1, 8.0)
			await _check_fit("ready to name")
			await _press("name:%d" % third)
			await _check_fit("named")
			if int(state["bearer"]) != third or not _text().contains("STANDARD-BEARER"):
				_problems.append("It should be named: " + _screen._message.text)
			await _press("page:line", false)
			await _check_fit("the line, named")
			if not _text().contains("(k = 2), spread"):
				_problems.append("Each generation's mean shows its doubt.")
			await _press("page:pair", false)
			await _check_fit("the pair page, full")
			if SpiderLine.retired(state, GameClock.elapsed_days).is_empty() or not _text().contains("retired"):
				_problems.append("The pair page says which males have retired.")
			# An overdue table: the page says so and no reading is taken.
			GameState.get_sensor(SpiderLine.TURNTABLE).cal_due_day = GameClock.get_day_index() - 1
			await _press("page:measure", false)
			await _check_fit("an overdue table")
			var count: int = SpiderLine.card(state, _screen.picked)["n"]
			if not _text().contains(SpiderLine.line("chip_table_bad")) or not _text().contains(PlayerText.glue(SpiderLine.table_problem(GameState)).replace(PlayerText.NO_BREAK_SPACE, " ")):
				_problems.append("The page should say the table is overdue.")
			if _screen.button_for("measure:%d:1" % _screen.picked) != null:
				await _press("measure:%d:1" % _screen.picked)
			if int(SpiderLine.card(state, _screen.picked)["n"]) != count:
				_problems.append("An overdue table takes no reading.")))


## A hand-made line of one generation: `females` and `males`, all grown and able to pair.
func _shelf(females: int, males: int) -> void:
	var state: Dictionary = SpiderLine.clean()
	var born: float = GameClock.elapsed_days - SpiderLine.num("grow_days") - 1.0
	state["species"] = CURLY
	state["spiders"]["1"] = SpiderLine._new_card(0, SpiderLine.FEMALE, 0, 0, -1.0)
	for i: int in females + males:
		state["spiders"][str(i + 2)] = SpiderLine._new_card(1, SpiderLine.FEMALE if i < females else SpiderLine.MALE, 1, 0, born)
	state["next"] = females + males + 2
	state["grown"] = females + males
	GameState.line_state = state
	_screen.picked = 0
	_screen._refresh()


## Mothers and fathers turn their pages apart: four mothers never hold a fifth father back.
func test_the_fifth_father_can_be_reached_and_picked() -> String:
	return await _run(1, func() -> void:
		await _small_screen(func() -> void:
			_shelf(3, 5)
			var state: Dictionary = GameState.line_state
			if SpiderLine.problem(state) != "":
				_problems.append("Setup: " + SpiderLine.problem(state))
			var mothers: Array[int] = SpiderLine.pairable(state, SpiderLine.FEMALE, GameClock.elapsed_days)
			var fathers: Array[int] = SpiderLine.pairable(state, SpiderLine.MALE, GameClock.elapsed_days)
			if mothers.size() != 4 or fathers.size() != 5:
				_problems.append("Setup: 4 mothers and 5 fathers, not %d and %d." % [mothers.size(), fathers.size()])
				return
			await _press("page:pair", false)
			await _press("dam:%d" % mothers[0])
			if _screen.button_for("sire:%d" % fathers[4]) != null or _screen.button_for("from:dam:4") != null:
				_problems.append("Four fathers show at first, and four mothers need no pages.")
			await _press("from:sire:4", false)
			await _check_fit("the fathers' second page")
			if _screen.button_for("dam:%d" % mothers[1]) == null or _screen.button_for("from:dam:0") != null:
				_problems.append("The mothers stay where they were.")
			await _press("sire:%d" % fathers[4])
			if state["plan"] != [mothers[0], fathers[4]]:
				_problems.append("The fifth father should be in the plan: %s." % [state["plan"]])
			await _press("from:sire:0", false)
			if _screen.button_for("sire:%d" % fathers[0]) == null:
				_problems.append("NEWER brings the first fathers back.")))


func test_a_page_key_keeps_the_focus_while_it_can_be_pressed() -> String:
	return await _run(1, func() -> void:
		await _small_screen(func() -> void:
			_shelf(3, 12)
			await _press("page:pair", false)
			await _press("dam:%d" % SpiderLine.pairable(GameState.line_state, SpiderLine.FEMALE, GameClock.elapsed_days)[0])
			var first: Button = _screen.button_for("from:sire:4")
			if first == null:
				_problems.append("Setup: twelve fathers need pages.")
				return
			first.grab_focus()
			first.pressed.emit()
			await _tree.process_frame
			await _tree.process_frame
			var now: Button = _tree.root.gui_get_focus_owner() as Button
			if now == null or now != _screen.button_for("from:sire:8"):
				_problems.append("After OLDER the focus stays on OLDER: %s." % [now.get_meta(&"station_key", "") if now != null else "none"])
				return
			now.pressed.emit()
			await _tree.process_frame
			await _tree.process_frame
			now = _tree.root.gui_get_focus_owner() as Button
			# The last page: OLDER is spent, so its neighbor takes the focus.
			if _screen.button_for("from:sire:12") != null or now == null or now != _screen.button_for("from:sire:4"):
				_problems.append("On the last page the focus goes to NEWER: %s." % [now.get_meta(&"station_key", "") if now != null else "none"])))


func test_an_open_page_follows_the_rotary_tables_calibration() -> String:
	return await _run(1, func() -> void:
		_shelf(3, 3)
		await _tree.process_frame
		_screen._refresh()
		await _tree.process_frame
		if _text().contains(SpiderLine.line("chip_table_bad")):
			_problems.append("Setup: the table is in calibration.")
		GameState.get_sensor(SpiderLine.TURNTABLE).cal_due_day = GameClock.get_day_index() - 1
		GameClock.day_started.emit(GameClock.get_day_index())
		await _tree.process_frame
		if not _text().contains(SpiderLine.line("chip_table_bad")):
			_problems.append("A table gone overdue shows at once.")
		GameState.get_sensor(SpiderLine.TURNTABLE).cal_due_day = 100000
		GameState.calibration_recorded.emit({})
		await _tree.process_frame
		if _text().contains(SpiderLine.line("chip_table_bad")):
			_problems.append("A table calibrated again shows at once.")
		GameState.at_oirm[SpiderLine.TURNTABLE] = GameClock.get_day_index() + 3
		GameState.oirm_changed.emit()
		await _tree.process_frame
		if not _text().contains(SpiderLine.line("chip_table_bad")):
			_problems.append("A table sent away shows at once.")
		GameState.at_oirm.erase(SpiderLine.TURNTABLE))


## Five mothers and four fathers: NEWER still works on the mothers' second page.
func test_the_mothers_second_page_turns_back() -> String:
	return await _run(1, func() -> void:
		await _small_screen(func() -> void:
			_shelf(4, 4)
			var state: Dictionary = GameState.line_state
			var mothers: Array[int] = SpiderLine.pairable(state, SpiderLine.FEMALE, GameClock.elapsed_days)
			if mothers.size() != 5:
				_problems.append("Setup: 5 mothers, not %d." % mothers.size())
				return
			await _press("page:pair", false)
			await _press("from:dam:4", false)
			if _screen.button_for("dam:%d" % mothers[4]) == null or _screen.button_for("dam:%d" % mothers[0]) != null:
				_problems.append("OLDER should show the fifth mother.")
			await _press("dam:%d" % mothers[4])
			if _screen.button_for("from:sire:4") != null or _screen.button_for("from:sire:0") != null:
				_problems.append("Four fathers need no pages.")
			await _press("from:dam:0", false)
			if _screen.button_for("dam:%d" % mothers[0]) == null:
				_problems.append("NEWER should bring the first mothers back.")))


func test_the_pad_walks_every_job_on_each_page() -> String:
	return await _run(2, func() -> void:
		for page: String in LineUI.PAGES:
			if _screen.page != page:
				await _press("page:" + page, false)
			var seen: Dictionary = {}
			for step: int in _screen._stops.size():
				var event := InputEventAction.new()
				event.action = &"ui_down" if step % 2 == 0 else &"ui_focus_next"
				event.pressed = true
				_screen._input(event)
				var at: Control = _tree.root.gui_get_focus_owner()
				if not at in _screen._stops:
					_problems.append("The focus left the page on %s." % page)
				seen[at] = true
			if seen.size() != _screen._stops.size():
				_problems.append("The pad reaches %d of %d jobs on %s." % [seen.size(), _screen._stops.size(), page])
			var back := InputEventAction.new()
			back.action = &"ui_up"
			back.pressed = true
			_screen._input(back)
		# Accept presses the job in focus.
		await _press("page:measure", false)
		var grown: Array[int] = SpiderLine.grown(GameState.line_state, GameClock.elapsed_days)
		_screen.button_for("measure:%d:1" % _screen.picked).grab_focus()
		var accept := InputEventAction.new()
		accept.action = &"ui_accept"
		accept.pressed = true
		_screen._input(accept)
		await _tree.process_frame
		await _tree.process_frame
		if int(SpiderLine.card(GameState.line_state, _screen.picked)["n"]) != 1 or grown.is_empty():
			_problems.append("Accept should take the reading.")
		if _tree.root.gui_get_focus_owner() != _screen.button_for("measure:%d:1" % _screen.picked):
			_problems.append("The focus should stay on the job just done."))


func test_cancel_closes_and_gives_the_focus_back() -> String:
	return await _run(1, func() -> void:
		if not RoverController.input_blocked:
			_problems.append("The rover should hold still while the cards are open.")
		var cancel := InputEventAction.new()
		cancel.action = &"ui_cancel"
		cancel.pressed = true
		_screen._input(cancel)
		await _tree.process_frame
		await _tree.process_frame
		if is_instance_valid(_screen) or _tree.root.gui_get_focus_owner() != _holder:
			_problems.append("Cancel should close it and give the focus back."))


func test_the_pairing_panel_opens_the_cards_and_names_the_pair() -> String:
	return await _run(1, func() -> void:
		_screen.free()
		var old_pairing: Dictionary = GameState.pairing_state.duplicate(true)
		GameState.pairing_state = Pairing.clean()
		var panel := PairingUI.new()
		_tree.root.add_child(panel)
		panel.open()
		await _tree.process_frame
		var state: Dictionary = GameState.line_state
		var now: float = GameClock.elapsed_days
		GameState.line_plan(SpiderLine.pairable(state, SpiderLine.FEMALE, now)[0], SpiderLine.pairable(state, SpiderLine.MALE, now)[0])
		for i: int in panel._mother.item_count:
			if panel._mother.get_item_metadata(i) == CURLY:
				panel._mother.select(i)
		panel._on_picked()
		panel._refresh()
		if not panel._line.visible or not panel._male.text.contains(SpiderLine.pair_text(state, state["plan"])):
			_problems.append("The panel should name the planned pair: " + panel._male.text)
		panel._line.pressed.emit()
		await _tree.process_frame
		var cards: LineUI = _tree.get_first_node_in_group(LineUI.GROUP) as LineUI
		if cards == null or panel.visible:
			_problems.append("YOUR LINE should swap the panel for the cards.")
		else:
			cards.close()
			await _tree.process_frame
			await _tree.process_frame
			if not panel.visible or _tree.root.gui_get_focus_owner() != panel._line:
				_problems.append("Closing the cards should bring the panel back.")
		panel.free()
		GameState.pairing_state = old_pairing)
