extends RefCounted
## One push of the left stick is one step on a page, however many events the push sends.
## Each page is its own script on a bare node, given seven buttons and a tall list, so
## only the reading of the stick is tried.

const PAGES: Array[String] = [
	"audit_report_ui", "bridge_ui", "burrow_bed_ui", "burrow_book_ui", "certainty_ui", "chet_radio_ui",
	"claim_ui", "clock_ui", "door_grease_ui", "form_c1_ui", "hygrometer_case_ui", "line_ui", "maybe_ui",
	"messages_ui", "old_standards_ui", "ping_ui", "project_board_ui", "quiet_ui", "reliability_ui",
	"river_pump_ui", "short_ui", "star_ui", "sticks_ui", "survey_ui", "transfer_ui", "vote_ui",
	"water_plant_ui", "well_ui",
]
## What one push of a real stick sends on its way out, every value past the dead zone.
const PUSH: Array[float] = [0.5, 0.6, 0.75, 0.9, 1.0]


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _stick(page: Node, axis: JoyAxis, values: Array[float]) -> void:
	for value: float in values:
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = value
		page.call(&"_input", event)


func _back(values: Array[float]) -> Array[float]:
	var out: Array[float] = []
	for value: float in values:
		out.append(-value)
	return out


## {page, stops, scroll}: the page's own script, with our buttons and list in place of its own.
func _open(file: String) -> Dictionary:
	var script: GDScript = load("res://scripts/ui/%s.gd" % file)
	var page: Node = ClassDB.instantiate(script.get_instance_base_type())
	_tree().root.add_child(page)
	page.set_script(script)  # after it is in the tree, so _ready() does not run
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(240, 400)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(200, 2000)
	scroll.add_child(column)
	page.add_child(scroll)
	var stops: Array[Button] = []
	for i: int in 7:
		var button := Button.new()
		button.text = str(i)
		column.add_child(button)
		stops.append(button)
	if &"_scroll" in page:
		(page.get(&"_scroll") as Node).free()
		page.set(&"_scroll", scroll)
	if &"_stops" in page:
		page.set(&"_stops", stops)
	# The claim page's up and down read its notes when it has them, so it goes without here.
	if &"_side" in page and file != "claim_ui":
		page.set(&"_side", scroll)
	if &"_close" in page:
		page.set(&"_close", stops[6])
	return {"page": page, "stops": stops, "scroll": scroll}


func _focus_at(stops: Array[Button]) -> int:
	return stops.find(_tree().root.gui_get_focus_owner() as Button)


func _try(file: String) -> String:
	var made: Dictionary = _open(file)
	var page: Node = made.page
	var stops: Array[Button] = made.stops
	var scroll: ScrollContainer = made.scroll
	for i: int in 2:
		await _tree().process_frame
	var said: String = ""
	if &"_stops" in page:
		stops[0].grab_focus()
		_stick(page, JOY_AXIS_LEFT_Y, PUSH)
		var one: int = _focus_at(stops)
		_stick(page, JOY_AXIS_LEFT_Y, [0.5, 0.95, 0.4, 1.0])  # wobbles, never back to rest
		var held: int = _focus_at(stops)
		_stick(page, JOY_AXIS_LEFT_Y, [0.5, 0.0])
		_stick(page, JOY_AXIS_LEFT_Y, PUSH)
		var two: int = _focus_at(stops)
		_stick(page, JOY_AXIS_LEFT_Y, _back(PUSH))  # straight across to the other side
		var back: int = _focus_at(stops)
		if [one, held, two, back] != [1, 1, 2, 1]:
			said = "%s: focus went to %s, not [1, 1, 2, 1]. " % [file, [one, held, two, back]]
	else:
		var step: int = roundi(float((page.get_script() as GDScript).get_script_constant_map()["STEP"]))
		_stick(page, JOY_AXIS_LEFT_Y, PUSH)
		if scroll.scroll_vertical != step:
			said = "%s: one push scrolled %d, not %d. " % [file, scroll.scroll_vertical, step]
	page.free()
	return said


func test_one_push_is_one_step_on_every_page() -> String:
	var said: String = ""
	for file: String in PAGES:
		said += await _try(file)
	return said


func test_one_push_changes_the_pump_speed_once() -> String:
	var made: Dictionary = _open("river_pump_ui")
	var page: Node = made.page
	page.set(&"_speed_sending", true)  # a change is on its way: more are counted up
	page.set(&"_speed_pending", 0)
	_stick(page, JOY_AXIS_LEFT_X, PUSH)
	var pending: int = page.get(&"_speed_pending")
	page.free()
	return "" if pending == 1 else "One push right asked for %d steps of speed, not 1." % pending


func test_a_stick_already_held_when_a_page_opens_is_not_a_push() -> String:
	var list: Callable = Pads.list
	Pads.list = func() -> Array[int]: return [0] as Array[int]
	var held := InputEventJoypadMotion.new()
	held.axis = JOY_AXIS_LEFT_Y
	held.axis_value = 1.0
	Input.parse_input_event(held)
	Input.flush_buffered_events()
	var stick := Controls.Stick.new()
	var again: bool = stick.repeat(held)
	held.axis_value = 0.0
	Input.parse_input_event(held)
	Input.flush_buffered_events()
	Pads.list = list
	return "" if again else "A stick held from before the page opened counted as a push."


class Playing extends Control:
	func is_playing() -> bool:
		return true


func test_a_stick_let_go_during_form_c1_s_game_is_seen() -> String:
	var made: Dictionary = _open("form_c1_ui")
	var page: Node = made.page
	var stops: Array[Button] = made.stops
	for i: int in 2:
		await _tree().process_frame
	stops[0].grab_focus()
	_stick(page, JOY_AXIS_LEFT_Y, PUSH)
	var game := Playing.new()
	page.add_child(game)
	page.set(&"_game", game)
	_stick(page, JOY_AXIS_LEFT_Y, [0.0])
	page.set(&"_game", null)
	_stick(page, JOY_AXIS_LEFT_Y, PUSH)
	var two: int = _focus_at(stops)
	page.free()
	return "" if two == 2 else "After the game, the next push left the focus on %d, not 2." % two
