extends RefCounted
## The Long Recal on screen: the bench's button and refusal, the panel at every stage and at
## 1280 by 720, and the phone's one line.

const Glitch: GDScript = preload("res://tests/test_bench_glitches.gd")
const Recal: GDScript = preload("res://tests/test_long_recal.gd")
const HUD: PackedScene = preload("res://ui/field_phone_hud.tscn")

var _glitch: Glitch = Glitch.new()


## The real bench on the real farm, put back after. The farm has let everything lapse.
func _at_bench(body: Callable) -> String:
	var places: Dictionary = GameState.player_places.duplicate(true)
	var out: String = await _glitch._at_bench(func() -> void:
		GameState.recal_state = RecoveryChain.clean()
		GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
		GameClock.elapsed_days = GameClock.elapsed_at_hour(Recal.DAY, 8.0)
		Recal.let_slide(GameState), body)
	GameState.player_places = places
	return out


func _frames(count: int = 3) -> void:
	for i: int in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


func test_the_bench_offers_it_and_the_panel_plays_it() -> String:
	return await _at_bench(func(bench: CalBenchUI) -> String:
		var panel: LongRecalUI = bench._recal
		if not bench._recal_button.visible or panel.visible or bench._calibrate_button.disabled:
			return "The button shows, the panel does not, and the bench is as it was."
		bench._recal_button.pressed.emit()
		await _frames()
		if not panel.visible or panel.button_for("start") == null or not panel.is_ancestor_of(panel.get_viewport().gui_get_focus_owner()):
			return "The panel opens with the offer and takes the focus."
		var row: Button = panel.button_for("tag:" + Recal.PROBE)
		if row == null or not row.text.begins_with("TAG OUT"):
			return "The soil probe has a row."
		row.pressed.emit()
		await _frames()
		if not panel.button_for("tag:" + Recal.PROBE).text.begins_with("LEAVE IN USE"):
			return "Pressed, it stays in use."
		panel.button_for("start").pressed.emit()
		await _frames()
		if GameState.recal_stage != "running" or GameState.is_tagged(Recal.PROBE) or not GameState.is_tagged(Recal.HYGRO):
			return "It is taken on, without a tag on the probe."
		if not bench._calibrate_button.disabled or not bench._result_label.text.contains("Calibrate that one first."):
			return "The bench says where to start, before any game: %s" % bench._result_label.text
		if panel.button_for("ask") == null or not panel.button_for("ask").disabled:
			return "The audit waits."
		panel.button_for("send").pressed.emit()
		await _frames()
		if GameState.at_oirm.is_empty() or panel.button_for("send") != null:
			return "The standards are away."
		panel.button_for("stop").pressed.emit()
		await _frames()
		if GameState.recal_stage != "running":
			return "Calling it off asks twice."
		panel.close()
		await _frames()
		if panel.visible or not bench.visible or not bench.is_ancestor_of(bench.get_viewport().gui_get_focus_owner()):
			return "Back at the bench."
		GameState._receive_oirm_returns(Recal.today() + 1)
		if bench._calibrate_button.disabled:
			return "With its standard back the hygrometer can be done: %s" % bench._result_label.text
		return "")


func test_the_pad_walks_over_the_button_to_close() -> String:
	return await _at_bench(func(bench: CalBenchUI) -> String:
		var button: Button = bench._recal_button
		var close: Button = bench._close_button
		if button.get_node(button.focus_neighbor_right) != close or close.get_node(close.focus_neighbor_left) != button:
			return "LONG RECAL sits next to CLOSE in the pad's row."
		if bench._calibrate_button.get_node(bench._calibrate_button.focus_neighbor_right) == close:
			return "Right from CALIBRATE stops at LONG RECAL first."
		GameState.recal_state = RecoveryChain.clean()
		GameState.recal_changed.emit()
		await _frames()
		return "" if not button.visible and close.get_node(close.focus_neighbor_left) != button else "Once it is over the button leaves the row.")


func test_the_panel_fits_at_every_stage() -> String:
	return await _at_bench(func(bench: CalBenchUI) -> String:
		var panel: LongRecalUI = bench._recal
		# The most it can hold: every standard owned, so every unit is in service.
		for id: String in GameState.all_standard_ids():
			GameState.owned_standards[id] = Recal.today()
		Recal.let_slide(GameState)
		var held: Array = [
			["offered", func() -> void: pass],
			["running", func() -> void: GameState.recal_start([])],
			["running", func() -> void: GameState.recal_state.found = [{ "id": Recal.HYGRO, "text": "x ".repeat(90), "fine": 50 }]],
			["asked", func() -> void: GameState.recal_state.audit = Recal.today() + 1],
			["stamped", func() -> void: GameState.recal_state = RecoveryChain.clean().merged({ "stamps": [212] }, true)]]
		var screen: Vector2 = bench.get_viewport_rect().size
		for step: Array in held:
			(step[1] as Callable).call()
			GameState.recal_changed.emit()
			panel.open()
			await _frames()
			if GameState.recal_stage != step[0]:
				return "It should be %s, not %s." % [step[0], GameState.recal_stage]
			var box: Rect2 = (panel.get_child(0).get_child(0) as Control).get_global_rect()
			if box.size.y > screen.y or box.size.x > screen.x:
				return "%s: the panel is %s on a screen of %s." % [step[0], box.size, screen]
			for label: Node in panel.find_children("*", "Label", true, false) + panel.find_children("*", "Button", true, false):
				if label.get_parent() == panel._rows and (label as Control).focus_mode != Control.FOCUS_ALL:
					return "%s: a pad can't reach a line." % step[0]
				if str(label.get("text")).contains("%s") or str(label.get("text")).contains("[PLACEHOLDER]"):
					return "%s: a line is not filled in: %s" % [step[0], label.get("text")]
			var last: Control = panel._rows.get_child(-1)
			last.grab_focus()
			await _frames()
			if panel._rows.size.y > panel._scroll.size.y and panel._scroll.scroll_vertical == 0:
				return "%s: walking down should scroll." % step[0]
			panel.close()
		return "")


func test_the_phone_has_one_line_for_it() -> String:
	return await _at_bench(func(bench: CalBenchUI) -> String:
		var hud: FieldPhoneHUD = HUD.instantiate()
		bench.get_tree().root.add_child(hud)
		await _frames()
		var seen: Array[String] = [hud._recal_label.text]
		GameState.recal_start([])
		seen.append(hud._recal_label.text)
		var posted: int = GameState.phone_count
		GameState._receive_oirm_returns(Recal.today())
		for id: String in GameState.standard_ids():
			GameState.oirm_calibrate(id, Recal.today())
		seen.append(hud._recal_label.text)
		GameState.calibrate(Recal.HYGRO)
		seen.append(hud._recal_label.text)
		GameState.recal_state = RecoveryChain.clean()
		GameState.recal_changed.emit()
		var gone: bool = not hud._recal_label.visible
		hud.queue_free()
		if not seen[0].contains("open") or not seen[1].contains("standards ") or not seen[1].contains("suspect 1") or not seen[2].contains("standards in order") or seen[3] == seen[2] or not seen[3].contains("not requested"):
			return "It should follow the farm: %s" % [seen]
		return "" if gone and posted > 0 else "With nothing under way there is no line.")


## Press and release at the same spot, through the viewport's normal inputs.
func _zone_press(panel: LongRecalUI, how: String, at: Vector2) -> void:
	for down: bool in [true, false]:
		var event: InputEvent
		match how:
			"key":
				var key := InputEventKey.new()
				key.keycode = KEY_ENTER
				key.physical_keycode = KEY_ENTER
				key.pressed = down
				event = key
			"pad":
				var pad := InputEventJoypadButton.new()
				pad.button_index = JOY_BUTTON_A
				pad.pressed = down
				event = pad
			"mouse":
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.position = at
				click.global_position = at
				click.pressed = down
				event = click
		panel.get_viewport().push_input(event, true)
	await _frames(4)


func _zone_answers(panel: LongRecalUI, host: Node) -> String:
	for how: String in ["key", "pad", "mouse"]:
		for reply: String in ["held", "count", "master", "already_up", "already_down", "up", "down"]:
			host.burrow_end_state = BurrowCase.clean()
			host.burrow_end_state["rogue_mornings"] = ZoneSign.MORNINGS
			if reply in ["down", "already_down"]:
				host.burrow_end_state["sign"] = Recal.today()
				host.burrow_end_state["rogue_mornings"] = 0
			host.audit_held_day = Recal.today() if reply == "held" else 0
			host.master_audit["status"] = "booked" if reply == "master" else ""
			GameState.burrow_end_state = host.burrow_end_state.duplicate(true)
			GameState.burrow_end_changed.emit()
			panel.open()
			await _frames()
			var first: Button = panel.button_for("zone")
			var yes: Button = panel.button_for("zone_yes")
			var spot: Rect2 = first.get_global_rect()
			if first.disabled or not yes.disabled:
				return "The first press must be deliberate."
			first.grab_focus()
			await _zone_press(panel, how, spot.get_center())
			yes = panel.button_for("zone_yes")
			if yes.disabled or panel.button_for("zone").get_global_rect() != spot:
				return "Yes must have a fixed separate spot."
			yes.grab_focus()
			var at: Vector2 = yes.get_global_rect().get_center()
			# The host may change before the guest sees the next update.
			match reply:
				"count":
					host.burrow_end_state["rogue_mornings"] = 4
				"already_up":
					host.burrow_end_state["sign"] = Recal.today()
					host.burrow_end_state["rogue_mornings"] = 0
				"already_down":
					host.burrow_end_state["sign"] = 0
			await _zone_press(panel, how, at)
			var message: String = panel._note.text
			var expected: String = ZoneSign.line(reply) % [4, ZoneSign.MORNINGS] if reply == "count" else ZoneSign.line(reply)
			if message != PlayerText.glue(expected) or not panel.button_for("zone_yes").disabled:
				return "%s: wrong answer or live Yes: %s." % [reply, message]
			var book: Dictionary = host.burrow_end_state.duplicate(true)
			await _zone_press(panel, how, at)
			if host.burrow_end_state != book or panel._note.text != message or not panel.visible or RecoveryChain.is_running(host):
				return "%s second %s changed the farm or the answer." % [reply, how]
			# A moment later the key works again: Close isn't dead.
			panel._eaten_ms = -LongRecalUI.BURST_MS
			if how != "mouse":
				await _zone_press(panel, how, at)
				if panel.visible:
					return "%s: Close stayed dead for the %s." % [reply, how]
			panel.close()
	return ""


func test_sign_answers_do_not_repeat_solo_or_guest() -> String:
	return await _at_bench(func(bench: CalBenchUI) -> String:
		GameState.set_world_seed(514)
		var remote: Callable = FarmCommands.remote
		var host: Node = preload("res://scripts/autoload/GameState.gd").new()
		host.build_registry()
		host.set_world_seed(514)
		var why: String = await _zone_answers(bench._recal, GameState)
		if why == "":
			FarmCommands.guest = true
			FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
				await _frames(1)
				FarmCommands.guest = false
				var answer: Variant = host.callv(action, args)
				FarmCommands.guest = true
				return answer
			why = await _zone_answers(bench._recal, host)
		FarmCommands.guest = false
		FarmCommands.remote = remote
		host.free()
		return why)


func test_sign_friend_change_and_layout() -> String:
	return await _at_bench(func(bench: CalBenchUI) -> String:
		GameState.set_world_seed(514)
		var panel: LongRecalUI = bench._recal
		var root: Window = bench.get_tree().root
		var held_size: Vector2i = root.content_scale_size
		var held_factor: float = root.content_scale_factor
		root.content_scale_size = Vector2i(1536, 864)
		var why: String = ""
		for factor: float in [1.0, 1.15, 1.25]:
			root.content_scale_factor = factor
			GameState.burrow_end_state = BurrowCase.clean()
			GameState.burrow_end_state["rogue_mornings"] = ZoneSign.MORNINGS
			GameState.burrow_end_changed.emit()
			panel.open()
			await _frames()
			panel.button_for("zone").pressed.emit()
			await _frames()
			if panel.button_for("zone_yes").disabled:
				why = "Yes should be armed."
				break
			GameState.burrow_end_state["sign"] = Recal.today()
			GameState.burrow_end_state["rogue_mornings"] = 0
			GameState.burrow_end_changed.emit()
			await _frames()
			if not panel.button_for("zone_yes").disabled or panel._note.text != ZoneSign.line("friend"):
				why = "The friend's sign must disarm Yes."
				break
			panel.button_for("zone").pressed.emit()
			await _frames()
			GameState.burrow_end_state["sign"] = 0
			GameState.burrow_end_changed.emit()
			await _frames()
			if not panel.button_for("zone_yes").disabled or panel._note.text != ZoneSign.line("friend"):
				why = "A friend taking it down must disarm Yes."
				break
			if not panel.get_viewport_rect().encloses(panel._panel.get_global_rect()):
				why = "The panel does not fit at %s." % factor
				break
			panel.close()
		panel.close()
		root.content_scale_size = held_size
		root.content_scale_factor = held_factor
		return why)


func test_a_guests_start_under_the_sign_keeps_its_answer() -> String:
	return await _at_bench(func(bench: CalBenchUI) -> String:
		Recal.let_slide(GameState)
		var panel: LongRecalUI = bench._recal
		GameState.burrow_end_state["sign"] = Recal.today()
		panel.open()
		await _frames()
		var texts: String = " ".join(panel.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text))
		for part: String in ["stops", "cost"]:
			if not PlayerText.glue(ZoneSign.line(part)) in texts and not ZoneSign.line(part) in texts:
				return "The page should say '%s'." % part
		if not "take it down on any day" in texts.replace("\u00a0", " "):
			return "The page should say that it can come down."
		var remote: Callable = FarmCommands.remote
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant:
			await _frames(1)
			return { "ok": true, "line": "Started." }
		await panel._job("start")
		# The farm's news comes after the answer.
		GameState.burrow_end_state["sign"] = 0
		GameState.burrow_end_changed.emit()
		await _frames()
		FarmCommands.guest = false
		FarmCommands.remote = remote
		return "" if panel._note.text == "Started." else "The answer was wiped: %s" % panel._note.text)


func test_a_burrow_change_leaves_the_bench_row() -> String:
	return await _at_bench(func(bench: CalBenchUI) -> String:
		bench._result_label.text = "A result."
		GameState.burrow_end_changed.emit()
		await _frames()
		return "" if bench._result_label.text == "A result." else "A friend's burrow work wiped the bench's result.")


## Presses the focused or answered button once: at once after an answer it is swallowed, long after it works.
func test_a_press_long_after_an_answer_works() -> String:
	return await _at_bench(func(bench: CalBenchUI) -> String:
		GameState.set_world_seed(514)
		var panel: LongRecalUI = bench._recal
		for job: String in ["zone_yes", "start"]:
			for how: String in ["key", "pad", "mouse"]:
				for late: bool in [false, true]:
					GameState.recal_state = RecoveryChain.clean()
					Recal.let_slide(GameState)
					GameState.burrow_end_state = BurrowCase.clean()
					GameState.burrow_end_state["rogue_mornings"] = ZoneSign.MORNINGS
					GameState.burrow_end_changed.emit()
					panel.open()
					await _frames()
					if job == "zone_yes":
						panel.button_for("zone").pressed.emit()
						await _frames()
					var at: Vector2 = panel._close_button.get_global_rect().get_center()
					panel._last_click = at
					panel.button_for(job).pressed.emit()
					await _frames()
					if panel._note.text == "" or not (ZoneSign.is_up(GameState) if job == "zone_yes" else RecoveryChain.is_running(GameState)):
						return "%s should be answered: %s" % [job, panel._note.text]
					if late:
						await bench.get_tree().create_timer(LongRecalUI.BURST_MS / 1000.0 + 0.1, true, false, true).timeout
					panel._close_button.grab_focus()
					await _zone_press(panel, how, at)
					if panel.visible == late:
						return "%s, %s: one press %s should %s." % [job, how, "long after" if late else "at once", "close the page" if late else "do nothing"]
					panel.close()
		return "")


func test_the_bench_stays_out_of_focus_behind_the_page() -> String:
	return await _at_bench(func(bench: CalBenchUI) -> String:
		GameState.set_world_seed(514)
		GameState.recal_state = RecoveryChain.clean()
		GameState.lab_xp = maxi(GameState.lab_xp, GameState.xp_for_level(60))
		GameState.credibility = 100000
		GameState.clean_audit_streak = 99
		GameState.audit_held_day = 0
		GameState.master_audit = { "status": "" }
		GameState.master_audit_passed = false
		var panel: LongRecalUI = bench._recal
		var button: Button = bench._master_audit_button
		var behind: Callable = func() -> String:
			for control: Control in [button, bench._calibrate_button, bench._larder_crate_button, bench._recal_button, bench._close_button, bench._instrument_option]:
				if control.focus_mode != Control.FOCUS_NONE:
					return "%s can take the focus behind the page." % control.name
			return "" if panel.is_ancestor_of(panel.get_viewport().gui_get_focus_owner()) else "The page lost the focus."
		# A friend's change, then one's own take-down.
		for own: bool in [false, true]:
			GameState.burrow_end_state = BurrowCase.clean()
			GameState.burrow_end_state["sign"] = Recal.today()
			GameState.burrow_end_changed.emit()
			if not button.disabled or button.focus_mode != Control.FOCUS_NONE:
				return "Under the sign the master audit is shut."
			bench._recal_button.pressed.emit()
			await _frames()
			var why: String = behind.call()
			if why != "":
				return "Opened: " + why
			if own:
				panel.button_for("zone").pressed.emit()
				await _frames()
				panel.button_for("zone_yes").pressed.emit()
			else:
				GameState.burrow_end_state["sign"] = 0
				GameState.burrow_end_changed.emit()
			await _frames()
			if button.disabled:
				return "With the sign down it can be asked for: %s" % GameState.master_audit_problem()
			GameState.credibility_changed.emit(GameState.credibility)
			bench._on_master_audit_state_changed()
			await _frames()
			why = behind.call()
			if why != "":
				return "Own %s, down: %s" % [own, why]
			panel.close()
			await _frames()
			if button.focus_mode != Control.FOCUS_ALL or bench._close_button.focus_mode != Control.FOCUS_ALL:
				return "Closed, the button takes the focus again."
		return "")


func test_the_bench_says_no_pod_day_under_the_sign() -> String:
	return await _at_bench(func(bench: CalBenchUI) -> String:
		GameState.set_world_seed(514)
		GameState.drop_pod_present = false
		GameState.at_oirm.clear()
		var top: String = ""
		for id: String in GameState.standard_ids():
			if not GameState.has_bench_reference(id) and not GameState.is_relay_disciplined(id):
				top = id
		if top == "":
			return "No standard without a reference here."
		GameState.burrow_end_state = BurrowCase.clean()
		bench.open(top)
		for up: bool in [false, true, false]:
			GameState.burrow_end_state["sign"] = Recal.today() if up else 0
			GameState.burrow_end_changed.emit()
			await _frames()
			var said: String = bench._result_label.text.replace("\u00a0", " ")
			if said.contains("wait for the pod on day %d" % GameState.next_audit_day(Recal.today())) == up or said.contains("No drop pod while") != up:
				return "Sign %s, the bench: %s" % [up, said]
		return "")
