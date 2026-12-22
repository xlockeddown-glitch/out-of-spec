extends RefCounted
## A line of your own: the cards screen (LineUI) by mouse, keys and pad, and the way in from
## the pairing tank's panel. Runs on the GameState autoload and puts it back.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const Look: GDScript = preload("res://tests/helpers/look.gd")
const CURLY: String = "curlyhair"

var _tree: SceneTree
var _holder: Button
var _screen: LineUI
var _problems: Array[String] = []
var _helper: StateHelper = StateHelper.new()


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
		for round: int in generations:
			_raise()
		LineUI.open_for(_holder)
		_screen = _tree.get_first_node_in_group(LineUI.GROUP) as LineUI
		if not is_instance_valid(_screen):
			return "Couldn't open the cards."
		await body.call()
		if is_instance_valid(_screen):
			_screen.free()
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
		var sires: Array[int] = SpiderLine.adults(state, SpiderLine.MALE, now)
		if not sires.is_empty():
			GameState.line_plan(dams[0], sires[0])
	SpiderLine.pairing_started(GameState, CURLY)
	SpiderLine.hatched(GameState, CURLY, GameClock.elapsed_days)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index() + int(SpiderLine.num("grow_days")) + 1, 8.0)
	SpiderLine.tick(GameState)


## For other tests: three generations on the GameState autoload, every card measured, a pair
## planned and a third-generation spider named. "" or why not. The caller puts the farm back.
func full_line() -> String:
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
	GameState.line_plan(SpiderLine.adults(state, SpiderLine.FEMALE, now)[0], SpiderLine.adults(state, SpiderLine.MALE, now)[0])
	var said: Dictionary = GameState.line_name(third)
	return "" if said.ok else "Setup: " + str(said.line)


## The Standard-Bearer's case beside the pairing tank: its plate and a band on each front leg.
func test_the_named_spider_has_its_case_and_bands_in_both_looks() -> String:
	return await _run(0, func() -> void:
		_screen.free()
		for cute: bool in [true, false]:
			var was: int = CuteLook._forced
			CuteLook._forced = int(cute)
			Look.forget_models()
			GameState.line_state = SpiderLine.clean()
			var tank := PairingTank.new()
			_tree.root.add_child(tank)
			var look: String = "cute" if cute else "classic"
			if tank._bearer.get_child_count() != 0:
				_problems.append("No case before one is named (%s)." % look)
			var why: String = full_line()
			await _tree.process_frame
			var plates: Array[Node] = tank._bearer.find_children("Plate*", "Label3D", true, false)
			var bands: Array[Node] = tank._bearer.find_children("*LegBand*", "MeshInstance3D", true, false)
			if why != "" or plates.size() != 2 or (plates[0] as Label3D).text != "STANDARD-BEARER" or not (plates[1] as Label3D).text.contains("generation 3"):
				_problems.append("The plate should name it (%s). %s" % [look, why])
			if bands.size() != 2:
				_problems.append("A pale band on each front leg (%s): %d." % [look, bands.size()])
			for band: Node in bands:
				var size: Vector3 = ((band as MeshInstance3D).mesh as BoxMesh).size
				if minf(size.x, minf(size.y, size.z)) < 0.03 or maxf(size.x, maxf(size.y, size.z)) > 0.16:
					_problems.append("A band should be seen and stay on its leg (%s): %s." % [look, size])
			if tank.find_children("*", "Clickable", true, false).size() != 1:
				_problems.append("The case adds nothing to click (%s)." % look)
			tank.free()
			CuteLook._forced = was
			Look.forget_models())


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
		if not inside or control.get_theme_font_size(&"font_size") < 22:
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
			if not shown.contains("never the comparator's own error"):
				_problems.append("The page should say more readings never touch the gauge's own error.")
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
			await _press("name:%d" % third)
			if int(state["bearer"]) != 0:
				_problems.append("No name with no reading.")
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
			await _press("page:pair", false)
			await _check_fit("the pair page, full")))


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
		GameState.line_plan(SpiderLine.adults(state, SpiderLine.FEMALE, now)[0], SpiderLine.adults(state, SpiderLine.MALE, now)[0])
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
