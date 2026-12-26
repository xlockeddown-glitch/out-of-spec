extends RefCounted

const Photo: GDScript = preload("res://tests/test_photo_mode.gd")
const Wide: GDScript = preload("res://tests/test_wide_screens.gd")
const Parity: GDScript = preload("res://tests/test_phone_pad_parity.gd")
const Phone: PackedScene = preload("res://ui/field_phone_hud.tscn")
var tree: SceneTree = Engine.get_main_loop() as SceneTree


func _home(echo: bool = false) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_HOME
	key.pressed = true
	key.echo = echo
	tree.root.push_input(key)


func test_toggle_and_click_the_world() -> String:
	GameSettings.set_reduced_effects(true)
	return await Photo.new()._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
		var hud: FieldPhoneHUD = farm._hud
		var view: PhoneWorldView = farm.get_node("WorldView")
		var old: float = view.clear_rect().size.x
		var ear := Wide.Ear.new()
		view._viewport.add_child(ear)
		_home()
		_home(true)
		if not hud.put_away or hud._bezel.visible or not hud.strip.visible or hud._slide != null:
			return "Home must switch immediately, exactly once."
		if view.clear_rect().size.x <= old or view.clear_rect().size != view.shown_size():
			return "The world kept the old edge."
		await tree.process_frame
		var at := Vector2(old + 90, view.shown_size().y * 0.6)
		Wide.new()._click(at)
		if ear.heard.distance_to(at) > 1.5 or not is_zero_approx(view._viewport.get_camera_3d().h_offset):
			return "The world missed a click below the strip or stayed off centre."
		Wide.new()._click(hud.strip.face.get_global_rect().get_center())
		if hud.put_away: return "The strip did not open."
		await tree.process_frame
		Wide.new()._click((hud._shortcuts.get_child(0) as Button).get_global_rect().get_center())
		if not hud.put_away: return "The case key did not put the phone away."
		var menu: ActionsMenuUI = Photo.new()._menu(farm)
		menu.open()
		if menu.buttons()[1].text != "PHONE: TAKE OUT": return "Missing phone action."
		menu.buttons()[1].pressed.emit()
		if hud.put_away: return "Menu did not take out the phone."
		menu.open()
		if menu.buttons()[1].text != "PHONE: PUT AWAY": return "Wrong phone action."
		menu.buttons()[1].pressed.emit()
		hud.push_log("A picture")
		var mode: PhotoMode = PhotoMode.open_from(farm)
		if hud.strip.get_global_transform_with_canvas().origin.length() < 3000:
			return "Photo left the strip in view."
		mode.close()
		return "" if hud.strip.visible and not hud._bezel.visible else "Photo lost the strip.")


func test_restart_and_change_place() -> String:
	GameSettings._config().set_value("phone", "put_away", "false")
	if GameSettings.put_away(): return "Broken setting hid the phone."
	GameSettings.toggle_phone()
	GameSettings.reset()
	for path: String in [SceneSwitcher.TUNNELS_SCENE, SceneSwitcher.ICE_SCENE]:
		var problem: String = await Photo.new()._in_scene(path, func(zone: Node) -> String:
			GameState.farm_loaded.emit()
			await tree.process_frame
			return "" if zone._hud.strip.visible and not zone._hud._bezel.visible else "Lost setting in " + path)
		if problem != "": return problem
	GameSettings.toggle_phone()
	return ""


func test_refusal_survives_ten_lines() -> String:
	if not GameSettings.put_away(): GameSettings.toggle_phone()
	var hud: FieldPhoneHUD = Phone.instantiate()
	tree.root.add_child(hud)
	var refused: String = "JOB NOT ACCEPTED: stop first."
	hud.push_log(refused)
	for i: int in 10:
		hud.push_log("Chat %d" % i)
	hud.push_log("Chat 9")
	var problem: String = ""
	if hud.strip.slips[1].text != refused or hud.strip.slips[0].text != "Chat 9":
		problem = "Chat pushed out a refusal."
	elif hud.strip.missed != 9 or not hud.strip.heading.text.contains("+9"):
		problem = "Nine lines never reached the screen."
	hud.strip._process(4.9)
	if not hud.strip.slips[0].visible: problem = "Too short."
	hud.strip._process(0.2)
	if hud.strip.is_processing() or hud.strip.slips[0].visible: problem = "Toasts stayed."
	GameSettings.toggle_phone()
	if hud._log_label.text.split("\n").size() != 11 or not hud._log_label.text.ends_with(refused):
		problem = "Lost log entries."
	GameSettings.toggle_phone()
	hud.push_log("The lender says no.", true)
	for i: int in 10:
		hud.push_log("Chat %d" % i)
	if hud.strip.slips[1].text != "The lender says no.": problem = "Lost a marked refusal."
	GameSettings.toggle_phone()
	hud.free()
	return problem


func test_first_job_press_does_not_accept() -> String:
	var check: Parity = Parity.new()
	return check._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
		var hud: FieldPhoneHUD = farm._hud
		GameState.job_board.clear()
		for i: int in ActionsMenuUI.JOB_ACTIONS.size():
			GameState.job_board.append(GameState._job_templates()[0].duplicate(true))
		farm._refresh_jobs_hud()
		hud.show_bram("Trade", 4, 4, false)
		for action: StringName in ActionsMenuUI.JOB_ACTIONS:
			if not hud.put_away: GameSettings.toggle_phone()
			if not hud.strip.choice.text.contains("Jobs"): return "Jobs not announced."
			check._asked.clear()
			farm._unhandled_input(check._press(action))
			hud._show_jobs()
			if not check._asked.is_empty() or hud.put_away or not hud._jobs_scroll.is_visible_in_tree():
				return "First press accepted or hid " + action
		farm._unhandled_input(check._press(&"accept_job_1"))
		return "" if check._asked.has([&"accept_job", [0]]) else "Second press did not act.")


func test_bay_and_spool_keys() -> String:
	var check: Parity = Parity.new()
	return check._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
		var hud: FieldPhoneHUD = farm._hud
		GameState.tier1_unlocked = true
		farm._rover.global_position = RoverAutopilot.stop_position("bram_bay")
		farm._bram_bay.rover_inside = true
		farm._refresh_bram()
		hud.show_wheel_service("Due", true)
		hud.set_relay(false, false, "1", true)
		hud.set_encoder_wrap(true, true)
		var cases: Dictionary = {&"interact":"Bram", &"wheel_service":"wheels", &"fuel_can":"fuel can", &"install_spool":"Silk spool", &"wrap_encoder":"Wrap"}
		for i: int in mini(GameState.bram_catalog().size(), 9):
			cases[ActionsMenuUI.BUY_ACTIONS[i]] = "standards"
		for action: StringName in cases:
			if not hud.put_away: GameSettings.toggle_phone()
			if not hud.strip.choice.text.contains(cases[action]): return "No notice for " + action
			farm._unhandled_input(check._press(action))
			if hud.put_away or farm._armed_standard != "" or not check._asked.is_empty():
				return "First press must only show " + action
		return "")


func test_warnings_binding_and_fit() -> String:
	if not GameSettings.put_away(): GameSettings.toggle_phone()
	var hud: FieldPhoneHUD = Phone.instantiate()
	tree.root.add_child(hud)
	hud.set_battery(0.01)
	hud.set_fuel(0.1)
	hud.set_drift(1, DriftingSensor.Band.OUT_OF_TOLERANCE)
	hud.set_storm_badge("STORM TODAY")
	hud.set_relay(false, false, "1", true)
	hud._pinned_label.text = "A step ".repeat(40)
	hud._pinned_label.show()
	var key := InputEventKey.new()
	key.keycode = KEY_END
	KeyBindings.apply_plan(KeyBindings.plan(KeyBindings.Kind.KEY, &"phone_toggle", key))
	hud._refresh_strip()
	var problem: String = ""
	for word: String in ["battery", "fuel", "tolerance", "STORM"]:
		if not hud.strip.warning.text.contains(word): problem = "Missing " + word
	if not hud.strip.choice.text.ends_with("End"): problem = "Old binding."
	Controls.pad_present_override = true
	Controls.last_device = Controls.Device.PAD
	hud._refresh_keys()
	if not hud.strip.choice.text.ends_with(ActionsMenuUI.CHORD_TEXT): problem = "Missing pad chord."
	Controls.pad_present_override = false
	Controls.last_device = Controls.Device.KEY
	KeyBindings.reset_all()
	hud._refresh_keys()
	hud._pinned_label.text = "A step ".repeat(40)
	hud._pinned_label.show()
	hud.show_bram("Trade", 4, 4, false)
	hud.show_wheel_service("Due", true)
	hud.show_fuel_can()
	hud.show_standards([{"id":"a", "text":"Buy", "disabled":false}], "")
	hud.show_jobs([], [{"text":"Offer", "disabled":false}], "")
	hud.set_encoder_wrap(true, true)
	var fits: int = hud._fit_runs
	var scale: float = tree.root.content_scale_factor
	for factor: float in GameSettings.TEXT_SIZES:
		tree.root.content_scale_factor = factor
		for size: Vector2i in [Wide.TALL, Vector2i(1920, 1080), Wide.WIDE]:
			var issue: String = await Wide.new()._shaped(size, func() -> String:
				await Wide.new()._frames()
				var face: Rect2 = hud.strip.face.get_global_rect()
				var screen: Rect2 = hud.get_viewport_rect()
				var share: float = face.get_area() / screen.get_area()
				print("Strip ", screen.size, " ", share)
				if not screen.grow(1).encloses(face) or share > 0.06: return "Strip outside budget."
				var last: float = face.position.y
				for label: Label in hud.strip.rows.get_children():
					if label.visible:
						if label.global_position.y < last or label.get_global_rect().end.y > face.end.y: return "Overlap."
						last = label.get_global_rect().end.y
				return "")
			if issue != "": problem = issue
	tree.root.content_scale_factor = scale
	if hud._fit_runs != fits or hud.strip.is_processing(): problem = "Idle strip kept laying out the case."
	hud.set_storm_badge("")
	hud.set_battery(1)
	hud.set_fuel(30)
	hud.set_drift(0, DriftingSensor.Band.IN_BAND)
	if hud.strip.warning.visible: problem = "Warning stayed."
	hud.free()
	GameSettings.toggle_phone()
	return problem


func test_on_foot_readings_and_lesson() -> String:
	var hud: FieldPhoneHUD = Phone.instantiate()
	tree.root.add_child(hud)
	hud.set_speed(1)
	hud.set_uplink(true, 1, 0)
	hud.set_relay(false, false, "0", false)
	hud.set_driving(false)
	var problem: String = ""
	for row: Control in [hud._speed_label, hud._lag_label, hud._relay_status_label, hud._drift_card, hud._spool_label, hud._log_scroll]:
		if row.is_visible_in_tree(): problem = "Idle row " + row.name
	hud.set_drift(1, DriftingSensor.Band.OUT_OF_TOLERANCE)
	hud.set_uplink(false, 0, 1)
	if not hud._drift_card.visible or not hud._lag_label.visible: problem = "Missing warning."
	hud.set_drift(0, DriftingSensor.Band.IN_BAND)
	var saved: Dictionary = GameState.quest_state.duplicate(true)
	GameState.quest_state["masa_pulling_to_starboard"] = {"done":-1, "steps_done":[]}
	hud._refresh_pinned()
	if not hud._zero_button.is_visible_in_tree(): problem = "The lesson needs ZERO STEERING."
	GameState.quest_state = saved
	if hud._pinned_label.get_index() != hud._clock_label.get_parent().get_parent().get_parent().get_index() + 1 or hud._pinned_label.get_theme_font_size("font_size") <= hud._log_label.get_theme_font_size("font_size"):
		problem = "Step must lead and be larger than the log."
	hud.free()
	return problem
