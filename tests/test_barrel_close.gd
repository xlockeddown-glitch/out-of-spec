extends RefCounted
## Barrel screen: a job still waiting for the host's answer must do nothing more once its
## screen has closed (slice 403). test_barrel_ui.gd has the slow answer, after the screen is gone.

const BarrelTests: GDScript = preload("res://tests/test_barrel_ui.gd")

signal _answered(answer: Dictionary)

var _ui: BarrelTests = BarrelTests.new()
var _asked: int = 0


## Runs `body` with the screen open as a guest's, whose host answers only when _answer is called.
func _as_guest(body: Callable) -> String:
	_asked = 0
	var problem: String = await _ui._run(func() -> void:
		await _ui._press("setup")
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Dictionary:
			_asked += 1
			return await _answered
		await body.call()
		_answer())  # So a job left waiting never locks the next test's.
	if problem == "" and FarmCommands._waiting:
		problem = "The late answer should free the next press."
	return problem


## The host's answer, there and then: whatever waits for it runs before this returns.
func _answer() -> void:
	_answered.emit({ "ok": true, "line": "Too late." })


func _wrong(what: String) -> void:
	_ui._problems.append(what)


## Starts the pump job, and leaves it waiting on the host.
func _start_job() -> void:
	_ui._screen._message.text = "Before."
	_ui._screen.button_for("pump").pressed.emit()
	if _asked != 1 or not _ui._screen._busy:
		_wrong("The job should be waiting on the host.")


## What the screen shows, for comparing before and after the answer.
func _face() -> Array:
	var screen: BarrelUI = _ui._screen
	var locked: Array[bool] = []
	for key: String in screen._buttons:
		locked.append(screen._buttons[key].disabled)
	return [screen._message.text, screen._busy, screen.shown.duplicate(true), screen._reading.text, locked]


## The answer lands in the same frame as the close, while the screen is still in the tree.
func test_an_answer_in_the_closing_frame_changes_nothing() -> String:
	for way: String in ["button", "cancel", "walk"]:
		var why: String = await _as_guest(_close_then_answer.bind(way))
		if why != "":
			return "%s: %s" % [way, why]
	return ""


func _close_then_answer(way: String) -> void:
	var screen: BarrelUI = _ui._screen
	_start_job()
	match way:
		"button":
			screen._close.pressed.emit()
		"cancel":
			_ui._action(&"ui_cancel")
		"walk":
			_ui._stand(WellUI.spot() + Vector2.RIGHT * (WellRig.REACH_M + 2.0))
			screen._process(0.0)
	if not screen._closing or not screen.is_inside_tree():
		_wrong("The screen should be closing, and not gone yet.")
	var before: Array = _face()
	# So a refresh would show.
	GameState.barrel_state.reads = 123.0
	_answer()
	if _face() != before:
		_wrong("The job went on after the close: %s, was %s." % [_face(), before])
	await _ui._tree.process_frame
	await _ui._tree.process_frame
	if is_instance_valid(screen) or RoverController.input_blocked or _ui._tree.root.gui_get_focus_owner() != _ui._holder:
		_wrong("The close should end as usual.")


## Changing scene takes the screen out of the tree before it is freed.
func test_an_answer_to_a_screen_out_of_the_tree_changes_nothing() -> String:
	return await _as_guest(func() -> void:
		var screen: BarrelUI = _ui._screen
		_start_job()
		screen.get_parent().remove_child(screen)
		var before: Array = _face()
		GameState.barrel_state.reads = 123.0
		_answer()
		if screen._closing or _face() != before:
			_wrong("The job went on out of the tree: %s, was %s." % [_face(), before]))


func test_a_closing_screen_starts_no_job() -> String:
	return await _as_guest(func() -> void:
		_ui._screen.close()
		_ui._screen.button_for("pump").pressed.emit()
		_ui._action(&"ui_accept")
		if _asked != 0:
			_wrong("A closing screen asked the host for a job."))
