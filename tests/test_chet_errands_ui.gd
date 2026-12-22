extends "res://tests/test_certainty_ui.gd"
## Chet Delivers on screen: the second button at the bench, and his crates behind the radio.

const Errands: GDScript = preload("res://tests/test_chet_errands.gd")


# The call's own run in their own file.
func test_play_it_through_at_1280_by_720() -> String:
	return ""


func test_keys_move_and_cancel_closes() -> String:
	return ""


func test_the_same_radio_and_his_notebook_behind_it() -> String:
	return ""


func test_his_notebook_says_the_storm_is_over_once_the_company_has_called() -> String:
	return ""


func test_the_phone_and_the_tag_panel() -> String:
	return ""


func _at_720(body: Callable, scale: Vector2i = Vector2i(1280, 720)) -> String:
	return await _with_state(func() -> void:
		var old_size: Vector2i = _tree.root.content_scale_size
		var old_window: Vector2i = _tree.root.size
		var pod: bool = GameState.drop_pod_present
		var away: Dictionary = GameState.at_oirm.duplicate(true)
		_tree.root.content_scale_size = scale
		_tree.root.size = Vector2i(1280, 720)
		GameState.at_oirm.clear()
		await body.call()
		GameState.at_oirm.clear()
		GameState.at_oirm.merge(away)
		GameState.drop_pod_present = pod
		_tree.root.content_scale_size = old_size
		_tree.root.size = old_window)


func _send_key(key: String) -> void:
	for on: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = key
		event.pressed = on
		_tree.root.push_input(event)
	await _tree.process_frame


func _need(ok: bool, said: String) -> void:
	if not ok:
		_problems.append(said)


func _find_screen() -> void:
	_screen = null
	for node: Node in _tree.get_nodes_in_group(CertaintyUI.GROUP):
		if not node.is_queued_for_deletion():
			_screen = node as CertaintyUI


func _bench_check(bench: CalBenchUI, when: String) -> void:
	await _tree.process_frame
	await _tree.process_frame
	var view := Rect2(Vector2.ZERO, bench.get_viewport().get_visible_rect().size)
	var panel: Rect2 = (bench.get_node("Panel") as Control).get_global_rect()
	_need(view.encloses(panel), "The bench overflows at %s: %s." % [when, panel])
	_need(panel.encloses(bench._chet_button.get_global_rect()), "His button is outside at %s." % when)


func test_the_bench_has_both_ways() -> String:
	return await _at_720(func() -> void:
		var dome: Node = DOME.instantiate()
		_tree.root.add_child(dome)
		var bench: CalBenchUI = dome.get_node("%CalBenchUI")
		Errands.stock(GameState)
		bench.open("rotary_table")
		await _tree.process_frame
		_need(bench._send_button.visible and not bench._chet_button.visible, "Only the usual way before he calls.")
		bench.close()
		Errands.open(GameState)
		bench.open("rotary_table")
		await _bench_check(bench, "the choice")
		var fee: String = SP811.integer(ChetErrands.fee(GameState))
		_need(bench._chet_button.visible and not bench._chet_button.disabled, "His button is there.")
		_need(bench._chet_button.text.contains(fee) and bench._chet_button.text.contains(SP811.integer(ChetErrands.return_day(GameState))), "What it costs and when: " + bench._chet_button.text)
		_need(bench.get_viewport().gui_get_focus_owner() != bench._chet_button, "The usual way comes first.")
		bench._send_button.grab_focus()
		await _send_key("ui_down")
		_need(bench.get_viewport().gui_get_focus_owner() == bench._chet_button, "Down reaches it.")
		for key: String in ["ui_down", "ui_left", "ui_right"]:
			await _send_key(key)
			_need(bench.get_viewport().gui_get_focus_owner() == bench._chet_button, "%s keeps the focus." % key)
		await _send_key("ui_up")
		_need(bench.get_viewport().gui_get_focus_owner() == bench._send_button, "Up goes back.")
		await _send_key("ui_down")
		GameState.certainty_changed.emit()
		await _tree.process_frame
		_need(bench.get_viewport().gui_get_focus_owner() == bench._chet_button, "A friend's change keeps the focus.")
		await _send_key("ui_accept")
		await _bench_check(bench, "sent")
		_need(ChetErrands.state_of(GameState).out == "rotary_table", "Accept sends it.")
		_need(bench._chet_button.disabled and bench._chet_button.text.contains(SP811.integer(ChetErrands.back_day(GameState))), "He is out: " + bench._chet_button.text)
		var owner: Control = bench.get_viewport().gui_get_focus_owner()
		_need(owner != null and bench.is_ancestor_of(owner) and not (owner is Button and owner.disabled), "The focus stays at the bench: %s" % owner)
		bench.open("torque_standard")
		await _bench_check(bench, "out")
		_need(not bench._send_button.disabled, "The usual way is open.")
		bench.close()
		dome.free(), Vector2i(1920, 1080))  # The bench's own canvas, shown at 1280 by 720.


func test_his_crates_at_1280_by_720() -> String:
	return await _at_720(func() -> void:
		_fold()
		CertaintyUI.open_for(_holder)
		_find_screen()
		if _screen != null:
			_need(_screen.button_for("crates") == null, "No crates before he calls.")
			_screen.free()
		_need(not ChetErrandsUI.open_for(_holder), "Nothing to open before he calls.")
		Errands.open(GameState)
		CertaintyUI.open_for(_holder)
		_find_screen()
		if _screen == null:
			_problems.append("The radio doesn't open.")
			return
		await _check("the radio")
		await _press("crates", false)
		_find_screen()
		if not _screen is ChetErrandsUI:
			_problems.append("His crates don't open from the radio.")
			return
		await _check("no crates")
		_screen.free()
		for no: int in range(1, 13):
			Errands.carry(GameState)
			if no == 12:
				GameState.send_with_chet("multi_source_calibrator")
			ChetErrandsUI.open_for(_holder)
			_find_screen()
			await _check("crate %d" % no)
			var log: Array = ChetErrands.state_of(GameState).log
			var text: String = _text()
			_need(text.contains("Inside his own give-or-take: %d of %d" % [ChetErrands.inside(GameState), log.size()]), "The count at %d." % no)
			for one: Dictionary in log:
				_need(text.contains(ChetErrands.log_line(one).replace("\u00a0", " ")), "Crate %d is in the log at %d." % [one.no, no])
			_need(text.contains(ChetErrands.statement(log[-1]).replace("\u00a0", " ")) and text.contains(ChetErrands.scale_text(log[-1]).replace("\u00a0", " ")), "The card has both at %d." % no)
			_need(text.contains(ChetErrands.line("sora").replace("\u00a0", " ")) == (no == 10), "Sora-7 speaks at the tenth: %d." % no)
			if no < 12:
				_screen.free()
		await _press("radio", false)
		_find_screen()
		_need(_screen != null and not _screen is ChetErrandsUI, "Back to the radio.")
		if _screen != null:
			await _check("the radio again")
			await _send_key("ui_cancel")
			_find_screen()
			_need(_screen == null, "Cancel closes it.")
			if _screen != null:
				_screen.free())


func _fold() -> void:
	Errands.Behalf.folded(GameState)
