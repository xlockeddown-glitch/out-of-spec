extends RefCounted
## The small jobs on a side quest's page: press in time, hold and let go, keep steady, start and stop.

const Keys := preload("res://tests/test_frostline_clock.gd")
const Click := preload("res://tests/helpers/click.gd")
const Mode := MinigameSettings.Mode
const PLAYED: Array[int] = [Mode.STANDARD, Mode.RELAXED, Mode.SHARP]


class Page extends SideCardUI:
	var sent: Array = []

	func _send(_action: StringName, arg: Variant) -> void:
		sent.append(arg)
		await get_tree().process_frame


static func of(page: SideCardUI) -> HandWork:
	for node: Node in page._actions.get_children():
		if node is HandWork and not node.is_queued_for_deletion():
			return node
	return null


## Does the job on the page the way a careful player would, and waits for the farm's answer.
static func finish(page: SideCardUI) -> String:
	var work := of(page)
	if work == null or not work.key:
		return "There is no job on the page."
	page._hold_until = 0
	_play(work)
	if not _is_over(work):
		return "The job '%s' can't be finished." % work.job.key
	for i: int in 4:
		await page.get_tree().process_frame
	return "" if not is_instance_valid(work) or work.is_queued_for_deletion() else "The farm refused '%s'." % work.job.key


static func _is_over(work: HandWork) -> bool:
	return work._done or work.is_queued_for_deletion()


static func _play(work: HandWork) -> void:
	var place := work.band()
	match work.job.kind:
		"press":
			while work.value < place.x or work.value > place.y:
				work.tick(0.01, false)
			work._pressed()
		"run":
			work._pressed()
			while work.value < place.x:
				work.tick(0.01, false)
			work._pressed()
		"hold":
			while work.value < (place.x + place.y) / 2.0:
				work.tick(0.01, true)
			work.tick(0.01, false)
		"keep":
			for i: int in 4000:
				if _is_over(work):
					break
				work.tick(0.02, work.value < (place.x + place.y) / 2.0)


func _job(kind: String) -> Dictionary:
	return {"id": kind, "kind": kind, "key": "Do it", "run_key": "Stop it", "from": 4.0, "to": 6.0, "top": 10.0, "rate": 0.25,
		"low": "Too low.", "high": "Too high.", "seconds": 1.0, "read": 3, "art": func(_c: Control, _v: float) -> void: pass}


func _with(job: Dictionary, mode: int, body: Callable) -> String:
	var path := MinigameSettings.path
	MinigameSettings.path = "user://test_hand_work.cfg"
	MinigameSettings.set_mode(mode)
	# Without a window the screen has no size, and then no mouse can reach the key.
	var root := (Engine.get_main_loop() as SceneTree).root
	var kept := root.size
	root.size = Vector2i(1280, 720)
	var page := Page.new()
	page.quest = RulerQuest.ID
	page.describe = func(_row: Dictionary) -> Dictionary: return {"title": "Job", "lines": ["A line."], "choices": {}, "bench": job}
	root.add_child(page)
	page._hold_until = 0
	await page.get_tree().process_frame
	var why: String = await body.call(page, of(page))
	page.free()
	root.size = kept
	MinigameSettings.set_mode(Mode.STANDARD)
	MinigameSettings.path = path
	return why


## Every job in the five quests can be done on each setting, with time to react.
func test_every_job_has_a_fair_place() -> String:
	var bolts: Dictionary = DataManager.get_value(&"side_quests", "swing")
	var speed: Dictionary = DataManager.get_value(&"side_quests", "speedometer")
	var jobs := {"lay": RulerQuest.tune().lay, "pull": bolts.pull, "watch": DataManager.get_value(&"side_quests", "warmer/watch"),
		"roll": speed.roll, "drive": speed.drive}
	var goal := {"lay": 10.0, "pull": bolts.target_nm, "watch": 3.0, "roll": speed.turns, "drive": speed.dial_kmh}
	for name: String in jobs:
		var job: Dictionary = jobs[name]
		if goal[name] < job.from or goal[name] > job.to or job.to > job.top:
			return "%s: the place doesn't hold %s." % [name, goal[name]]
		for mode: int in PLAYED:
			var half: float = (job.to - job.from) / 2.0 * MinigameSettings.sweet_factor(mode)
			var middle: float = (job.to + job.from) / 2.0
			var seconds: float = half * 2.0 / (job.rate * job.top * MinigameSettings.speed_factor(mode))
			if name == "lay":  # It swings, and it is fastest in the middle.
				seconds /= PI
			if middle - half <= 0.0 or (name != "watch" and middle + half >= job.top) or seconds < 0.15:
				return "%s can't be done on setting %d: %.2f s." % [name, mode, seconds]
	return ""


func test_each_kind_on_each_setting() -> String:
	for kind: String in ["press", "hold", "keep", "run"]:
		for mode: int in PLAYED:
			var why := await _with(_job(kind), mode, func(page: Page, work: HandWork) -> String:
				var note := page._shell.note
				match kind:
					"press":
						work.value = 0.0
						work._pressed()
						if note.text != "Too low." or not page.sent.is_empty():
							return "An early press counted."
						work.value = 10.0
						work._pressed()
						if note.text != "Too high." or not page.sent.is_empty():
							return "A late press counted."
					"hold":
						work.tick(0.1, true)
						var reached := work.value
						work.tick(0.1, false)
						if note.text != "Too low." or work.value != reached:
							return "Letting go early should keep what was done."
						work.tick(20.0, true)
						work.tick(0.1, false)
						if note.text != "Too high." or work.value != 0.0 or not page.sent.is_empty():
							return "Going too far should start the job again."
					"keep":
						while work.kept < 0.5:
							work.tick(0.02, work.value < 5.0)
						work.tick(20.0, true)
						if note.text != "Too high." or work.kept != 0.0 or not page.sent.is_empty():
							return "Too fast should start the count again."
						work.tick(20.0, false)
						if work.value != 0.0:
							return "It should slow down when the key is up."
					"run":
						work._pressed()
						work.tick(0.1, false)
						work._pressed()
						if note.text != "Too low." or not page.sent.is_empty() or not work._going:
							return "Stopping early should let the clock run on."
				_play(work)
				await page.get_tree().process_frame
				return "" if page.sent == [3] else "Sent %s." % [page.sent])
			if why != "":
				return "%s on setting %d: %s" % [kind, mode, why]
	return ""


func test_the_clock_stops_by_itself() -> String:
	return await _with(_job("run"), Mode.STANDARD, func(page: Page, work: HandWork) -> String:
		work._pressed()
		work.tick(60.0, false)
		await page.get_tree().process_frame
		return "" if page.sent == [3] else "Nobody pressed and the job never ended.")


func test_one_press_with_the_games_off() -> String:
	for kind: String in ["press", "hold", "keep", "run"]:
		var why := await _with(_job(kind), Mode.OFF, func(page: Page, work: HandWork) -> String:
			work.tick(0.0, false)
			work.key.pressed.emit()
			await page.get_tree().process_frame
			return "" if page.sent == [3] else "One press did not finish '%s'." % kind)
		if why != "":
			return why
	return ""


func _input(device: String, key: Button, down: bool) -> void:
	var event: InputEvent
	match device:
		"keys":
			event = InputEventKey.new()
			event.keycode = KEY_ENTER
			event.physical_keycode = KEY_ENTER
		"pad":
			event = InputEventJoypadButton.new()
			event.button_index = JOY_BUTTON_A
		"mouse":
			Click.half(key.get_global_rect().get_center(), down)
			return
		"touch":
			event = InputEventScreenTouch.new()
	event.pressed = down
	if device == "touch":
		event.position = key.get_tree().root.get_stretch_transform() * key.get_global_rect().get_center()
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## A held key, button, mouse or finger all move the work, and letting go ends it.
func test_holding_on_every_device() -> String:
	var touch := Input.emulate_mouse_from_touch
	Input.emulate_mouse_from_touch = true
	var why := ""
	for device: String in ["keys", "pad", "mouse", "touch"]:
		if why == "":
			why = await _with(_job("hold"), Mode.STANDARD, func(page: Page, work: HandWork) -> String:
				work.key.grab_focus()
				for i: int in 3:
					await page.get_tree().process_frame
				_input(device, work.key, true)
				for i: int in 5:
					await page.get_tree().process_frame
				var held := work.value
				_input(device, work.key, false)
				for i: int in 3:
					await page.get_tree().process_frame
				if held <= 0.0 or page._shell.note.text != "Too low.":
					return "Holding with %s gave %s and '%s': the key at %s, the mouse over %s." % [device, held, page._shell.note.text,
						work.key.get_global_rect(), page.get_tree().root.gui_get_hovered_control()]
				return "")
	Input.emulate_mouse_from_touch = touch
	return why


## The press that opened the page must not start the job.
func test_the_opening_press_does_not_count() -> String:
	return await _with(_job("hold"), Mode.STANDARD, func(page: Page, work: HandWork) -> String:
		work._was_down = true
		work.key.grab_focus()
		_input("keys", work.key, true)
		for i: int in 4:
			await page.get_tree().process_frame
		var moved := work.value
		_input("keys", work.key, false)
		return "" if moved == 0.0 else "The job started by itself.")
