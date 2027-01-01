extends RefCounted
## What a controller player can read without a mouse to hover: prices, what a switch does, the
## phone's words, and hints that name no mouse.

const BENCH: PackedScene = preload("res://ui/cal_bench_ui.tscn")


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Runs `body` as a player holding a controller, or a keyboard.
func _holding(pad: bool, body: Callable) -> Variant:
	var held: Array = [Controls.pad_present_override, Controls.last_device, Controls.settle_text]
	Controls.pad_present_override = pad
	Controls.last_device = Controls.Device.PAD if pad else Controls.Device.KEY
	Controls.settle_text = false
	Controls.reset_shown()
	var out: Variant = body.call()
	Controls.pad_present_override = held[0]
	Controls.last_device = held[1]
	Controls.settle_text = held[2]
	Controls.reset_shown()
	return out


func test_the_plan_board_shows_what_clear_one_costs() -> String:
	var board := PlanBoardUI.new()
	_tree().root.add_child(board)
	board.open()
	var wanted: String = "CLEAR ONE costs %s." % GameState.lab_refit_text()
	var said: bool = board.find_children("*", "Label", true, false).any(func(node: Node) -> bool:
		return (node as Label).is_visible_in_tree() and (node as Label).text.contains(wanted))
	board.free()
	return "" if said else "The board does not show '%s'." % wanted


func test_the_careful_switch_and_close_say_what_they_do_on_a_controller() -> String:
	var bench: CalBenchUI = BENCH.instantiate()
	_tree().root.add_child(bench)
	var pairs: Array = [[bench._careful_check, bench._careful_help], [bench._round_close, bench._close_help]]
	bench._careful_check.tooltip_text = "What CAREFUL does."
	bench._round_close.tooltip_text = "What CLOSE does."
	var problem: String = ""
	for pair: Array in pairs:
		var control: Control = pair[0]
		var help: Label = pair[1]
		_holding(true, func() -> void: control.focus_entered.emit())
		if not help.visible or help.text != control.tooltip_text:
			problem += "A controller does not read '%s'. " % control.tooltip_text
		control.focus_exited.emit()
		if help.visible:
			problem += "The words stayed after the focus left. "
		_holding(false, func() -> void: control.focus_entered.emit())
		if help.visible:
			problem += "A keyboard got the words too. "
		control.focus_exited.emit()
	bench.free()
	return problem


func test_the_guide_explains_drift_and_certainty() -> String:
	var held: Dictionary = GameState.certainty_state.duplicate(true)
	GameState.certainty_state.clear()
	var before: Array[String] = ControlsGuideUI.terms()
	GameState.certainty_state.merge({"subscribed": true, "heard": true})
	var after: Array[String] = ControlsGuideUI.terms()
	GameState.certainty_state.clear()
	GameState.certainty_state.merge(held)
	if not before.has(FieldPhoneHUD.EXPOSURE_TERM):
		return "The guide does not explain DRIFT."
	if before.has(ControlsGuideUI.CERTAINTY_TERM):
		return "The guide names Certainty Plus before the lab has it."
	return "" if after.has(ControlsGuideUI.CERTAINTY_TERM) else "The guide does not explain Certainty Plus."


func test_hints_name_no_mouse_to_a_controller() -> String:
	if TortoiseSunUI.HELP.contains("drag"):
		return "The tortoise hint says drag."
	var pad: String = _holding(true, GemCaseUI.turn_words)
	var keys: String = _holding(false, GemCaseUI.turn_words)
	if pad.to_lower().contains("drag") or not pad.contains("right stick"):
		return "A controller reads: %s" % pad
	return "" if keys.contains("Drag the gem") else "A mouse reads: %s" % keys
