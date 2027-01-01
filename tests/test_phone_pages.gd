extends RefCounted
## Slice 791: the full phone's three calm pages (DRIVE, TASKS, COMMS),
## Bram's bay page area, fit/focus/animation rules, and reveal routing.

const HudScene: PackedScene = preload("res://ui/field_phone_hud.tscn")

var _kept_path: String


func _own(body: Callable) -> String:
	_kept_path = GameSettings.path
	GameSettings.path = "user://test_phone_pages_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	GameSettings._config().set_value("phone", "put_away", false)
	# A small window keeps a choice of its own.
	GameSettings._config().set_value("phone", "put_away_small", false)
	GameState.phone_forget_unread()
	var day: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 9.0)  # steering is on the phone from the first days on
	var gates: Array = GameState.lab_gates_kept.duplicate()
	GameState.lab_gates_kept.append(GameState.LOOM_GATE)
	var out: String = await body.call()
	GameClock.elapsed_days = day
	GameState.lab_gates_kept.assign(gates)
	GameState.phone_forget_unread()
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = _kept_path
	GameSettings.reset()
	return out


func _hud() -> FieldPhoneHUD:
	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	return hud


func _free(hud: FieldPhoneHUD) -> void:
	if is_instance_valid(hud):
		if hud.get_parent() != null:
			hud.get_parent().remove_child(hud)
		hud.free()


func _wait(frames: int = 2) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for _i: int in frames:
		await tree.process_frame


func _visible_children(box: Container) -> int:
	var count: int = 0
	for child: Node in box.get_children():
		if child is Control and (child as Control).visible:
			count += 1
	return count


func test_three_pages_strip_icons_and_keyboard_turn() -> String:
	return await _own(func() -> String:
		var hud: FieldPhoneHUD = _hud()
		hud.set_clock("DAY 2  09:30")
		hud.set_credits(240)
		await _wait()
		var problem: String = ""
		if hud._page_buttons.size() != 3:
			problem = "Expected 3 page buttons, got %d." % hud._page_buttons.size()
		for i: int in hud._page_buttons.size():
			var btn: Button = hud._page_buttons[i]
			var word := btn.find_child("Word", true, false) as Label
			if word == null or word.text != FieldPhoneHUD.PAGE_NAMES[i]:
				problem = "Page button %d missing word %s." % [i, FieldPhoneHUD.PAGE_NAMES[i]]
			if i >= hud._page_icons.size() or hud._page_icons[i] == null:
				problem = "Page button %d missing icon." % i
		if problem == "" and (not hud._clock_label.is_visible_in_tree() or not hud._weather_label.is_visible_in_tree() or not hud._credits_label.is_visible_in_tree()):
			problem = "Top strip must show clock, weather, and credits on DRIVE."
		# Keyboard / controller focus + ui_right turns pages without number keys 1/2/3.
		if problem == "":
			hud.enter_keys()
			var ev := InputEventAction.new()
			ev.action = &"ui_right"
			ev.pressed = true
			hud.get_viewport().push_input(ev)
			await _wait()
			if hud.current_page() != FieldPhoneHUD.Page.TASKS:
				problem = "ui_right from DRIVE did not turn to TASKS."
			elif not hud._clock_label.is_visible_in_tree() or not hud._weather_label.is_visible_in_tree() or not hud._credits_label.is_visible_in_tree():
				problem = "Top strip must stay visible on TASKS."
		if problem == "":
			hud._page_buttons[2].pressed.emit()
			await _wait()
			if hud.current_page() != FieldPhoneHUD.Page.COMMS:
				problem = "Pressing COMMS button did not turn to COMMS."
			elif not hud._clock_label.is_visible_in_tree() or not hud._weather_label.is_visible_in_tree() or not hud._credits_label.is_visible_in_tree():
				problem = "Top strip must stay visible on COMMS."
		# Max 4 blocks per page.
		if problem == "":
			for page_box: VBoxContainer in [hud._drive_page, hud._tasks_page, hud._comms_page]:
				if _visible_children(page_box) > 4:
					problem = "%s has more than 4 visible blocks." % page_box.name
		_free(hud)
		return problem)


func test_refresh_keeps_page_focus_and_scroll_until_farm_loaded() -> String:
	return await _own(func() -> String:
		var hud: FieldPhoneHUD = _hud()
		hud.set_page(FieldPhoneHUD.Page.TASKS, false)
		hud.set_credibility("TRUSTED, 40 % to ACCREDITED", "Calibrate 2 gauges", "Level 2")
		var offers: Array[Dictionary] = []
		for i: int in 6:
			offers.append({"id": "job_%d" % i, "text": "Job %d: Calibrate flow meter" % i, "disabled": false})
		hud.show_jobs(PackedStringArray(["Active job 1"]), offers, "")
		await _wait(3)
		hud.enter_keys()
		var focused_before: Control = hud.get_viewport().gui_get_focus_owner()
		hud._page_scroll.scroll_vertical = 24
		var scroll_before: int = hud._page_scroll.scroll_vertical
		# Live refreshes must not move page, focus, or scroll.
		hud.set_clock("DAY 2  10:15")
		hud.set_credits(310)
		hud.set_uplink(true, 0.9, 0.04)
		hud.set_speed(4.2)
		hud.set_battery(0.82)
		hud.set_fuel(12.0)
		hud.set_drift(0.25, DriftingSensor.Band.IN_BAND)
		hud.set_molt("WEBBING  45 %")
		await _wait(2)
		var problem: String = ""
		if hud.current_page() != FieldPhoneHUD.Page.TASKS:
			problem = "Live refresh turned page away from TASKS (now %d)." % int(hud.current_page())
		elif hud.get_viewport().gui_get_focus_owner() != focused_before:
			problem = "Live refresh moved focus off the TASKS button."
		elif hud._page_scroll.scroll_vertical != scroll_before:
			problem = "Live refresh moved scroll from %d to %d." % [scroll_before, hud._page_scroll.scroll_vertical]
		# Loading another farm resets back to DRIVE.
		if problem == "":
			GameState.farm_loaded.emit()
			await _wait()
			if hud.current_page() != FieldPhoneHUD.Page.DRIVE:
				problem = "farm_loaded did not reset phone back to DRIVE."
		_free(hud)
		return problem)


func test_guest_forecast_follows_a_clear_new_season() -> String:
	return await _own(func() -> String:
		var held := [GameState.world_seed, GameClock.elapsed_days, GameClock._host_days, GameClock._host_limit, FarmCommands.guest]
		FarmCommands.guest = true
		while Weather.storm_on(GameState.world_seed, 7) or Weather.storm_on(GameState.world_seed, 8):
			GameState.world_seed += 1
		GameClock.follow(6.9, GameClock.seconds_per_day, true)
		var hud := _hud()
		hud.set_storm_badge("")
		var before := hud._weather_label.text
		GameClock.follow(7.0, GameClock.seconds_per_day, true)
		GameClock._run_as_guest(0.0)
		hud.set_storm_badge("")
		var after := hud._weather_label.text
		_free(hud)
		GameState.world_seed = held[0]
		GameClock.elapsed_days = held[1]
		GameClock._host_days = held[2]
		GameClock._host_limit = held[3]
		FarmCommands.guest = held[4]
		return "" if before == "Spring · Clear" and after == "Summer · Clear" else "Guest forecast: %s to %s" % [before, after])


func test_warnings_show_on_other_pages() -> String:
	return await _own(func() -> String:
		var hud: FieldPhoneHUD = _hud()
		hud.set_uplink(true, 1.0, 0.02)
		hud.set_drift(4.8, DriftingSensor.Band.OUT_OF_TOLERANCE)
		hud.set_page(FieldPhoneHUD.Page.COMMS, false)
		await _wait()
		var problem: String = ""
		if not hud._warning_banner.is_visible_in_tree():
			problem = "Warning banner must be visible on COMMS when steering is out of band."
		elif not hud._warning_label.text.contains("Steering out of tolerance"):
			problem = "Warning banner text missing steering warning: %s" % hud._warning_label.text
		if problem == "":
			hud.set_page(FieldPhoneHUD.Page.TASKS, false)
			await _wait()
			if not hud._warning_banner.is_visible_in_tree():
				problem = "Warning banner must be visible on TASKS too."
		_free(hud)
		return problem)


func test_drive_band_meter_goal_toggle_footer_and_on_foot() -> String:
	return await _own(func() -> String:
		var hud: FieldPhoneHUD = _hud()
		hud.configure("RELAY-1", 1.5, 0.8)
		hud.set_uplink(true, 0.9, 0.03)
		hud.set_battery(0.9)
		hud.set_fuel(15.0)
		hud.set_speed(3.5)
		hud.set_drift(0.6, DriftingSensor.Band.IN_BAND)
		await _wait()
		var problem: String = ""
		if hud._drift_meter == null or not hud._drift_meter.is_visible_in_tree():
			problem = "DRIVE steering card must show BandMeter while driving."
		elif not is_equal_approx(hud._drift_meter.mpe, 1.5) or not is_equal_approx(hud._drift_meter.value, 0.6):
			problem = "BandMeter values not wired: mpe=%s value=%s." % [hud._drift_meter.mpe, hud._drift_meter.value]
		# Pressing goal card toggles show-the-way.
		if problem == "":
			var before_way: bool = GameSettings.show_the_way()
			hud._goal_button.pressed.emit()
			if GameSettings.show_the_way() == before_way:
				problem = "Pressing pinned goal card did not toggle show_the_way."
			GameSettings.set_show_the_way(before_way)
		# Footer shows ENTER DOME + exactly one context button (wrap > spool > loom).
		if problem == "":
			hud.set_encoder_wrap(false, false)
			hud.set_relay(false, false, "1", false)
			if not hud._loom_button.visible or hud._slot_spool_button.visible or hud._wrap_encoder_button.visible:
				problem = "Footer should show only Loom when wrap and spool are unavailable."
			hud.set_relay(false, false, "1", true)
			if not hud._slot_spool_button.visible or hud._loom_button.visible:
				problem = "Footer should switch to spool when spool can be slotted."
			hud.set_encoder_wrap(true, true)
			if not hud._wrap_encoder_button.visible or hud._slot_spool_button.visible or hud._loom_button.visible:
				problem = "Footer should switch to wrap when encoder wrap is open."
			# A wrap nobody can do yet never hides a key that works.
			hud.set_encoder_wrap(true, false)
			if not hud._slot_spool_button.visible or hud._wrap_encoder_button.visible:
				problem = "With no spool to wrap, a spool that can be slotted keeps the footer."
			hud.set_relay(false, false, "0", false)
			hud.set_loom("")
			if not hud._loom_button.visible or hud._wrap_encoder_button.visible:
				problem = "With nothing to wrap or slot, the footer is the Loom."
			hud.set_loom("Locked")
			if not hud._wrap_encoder_button.visible or hud._loom_button.visible:
				problem = "With nothing usable the open wrap shows, greyed."
		# On foot without a rover: steering card and rover telemetry are away, not empty.
		if problem == "":
			hud.set_rover_away()
			await _wait()
			if hud._drift_card.is_visible_in_tree() or hud._telemetry_card.is_visible_in_tree():
				problem = "On foot without a rover, steering card and telemetry card must be hidden."
		_free(hud)
		return problem)


func test_comms_newest_first_unread_dot_cap_99_and_old_save_no_time() -> String:
	return await _own(func() -> String:
		var hud: FieldPhoneHUD = _hud()
		hud.set_page(FieldPhoneHUD.Page.DRIVE, false)
		# Old save replay: must not invent timestamps.
		hud.replay_log(PackedStringArray(["BRAM: Old dispatch without time"]))
		await _wait()
		var problem: String = ""
		if hud._comms_entries.size() != 1 or str(hud._comms_entries[0]["time"]) != "":
			problem = "Replayed old save line must not invent a time: %s" % [hud._comms_entries]
		# Live message off-COMMS lights unread dot and carries game time.
		if problem == "":
			hud.push_log("LIN: Fresh signal check")
			await _wait()
			if not hud._comms_dot.visible:
				problem = "Unread dot must appear on COMMS button when a new message arrives off-COMMS."
			if str(hud._comms_entries[-1]["time"]) == "":
				problem = "Live message must carry game time."
			if str(hud._comms_entries[-1]["sender"]) != "Lin":
				problem = "Expected sender Lin, got %s." % str(hud._comms_entries[-1]["sender"])
		# Opening COMMS clears unread dot and shows newest first.
		if problem == "":
			hud.set_page(FieldPhoneHUD.Page.COMMS, false)
			await _wait()
			if hud._comms_dot.visible:
				problem = "Unread dot must go out once COMMS is read."
			var first_row: Node = hud._comms_list.get_child(0)
			var first_text: String = (first_row.get_child(1) as Label).text
			if not first_text.contains("Fresh signal check"):
				problem = "Newest message must be first in COMMS, got: %s" % first_text
		# Cap at 99 messages.
		if problem == "":
			for i: int in 110:
				hud.push_log("SYS: Entry %d" % i)
			await _wait()
			if hud._comms_entries.size() > FieldPhoneHUD.MAX_LOG_LINES or hud._log_lines.size() > FieldPhoneHUD.MAX_LOG_LINES:
				problem = "COMMS kept %d messages (max %d)." % [hud._comms_entries.size(), FieldPhoneHUD.MAX_LOG_LINES]
		_free(hud)
		return problem)


func test_brams_bay_page_area_back_and_reveal_routing() -> String:
	return await _own(func() -> String:
		var hud: FieldPhoneHUD = _hud()
		hud.show_bram("Bring ore for treads.", 4, 5, false)
		hud.show_wheel_service("Check lug nuts", true)
		hud.show_fuel_can()
		hud.show_standards([{"id": "std_1", "text": "BUY BLOCK 50 CR", "disabled": false}], "")
		await _wait()
		var problem: String = ""
		if not hud.is_bay_open() or not hud._bay_page.is_visible_in_tree():
			problem = "show_bram must open Bram's dedicated bay page area."
		elif hud._drive_page.is_visible_in_tree() or hud._tasks_page.is_visible_in_tree() or hud._comms_page.is_visible_in_tree():
			problem = "Bay page must not squeeze DRIVE, TASKS, or COMMS on screen at once."
		elif hud._bram_scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
			problem = "Bay page must not put a nested scrollbar inside PageScroll."
		elif hud._bay_title_label.text == "" or not hud._bay_back_button.is_visible_in_tree():
			problem = "Bay page must show a clear title and a BACK button."
		# Pressing BACK returns to DRIVE without hiding Bram's parked state.
		if problem == "":
			hud._bay_back_button.pressed.emit()
			await _wait()
			if hud.is_bay_open() or not hud._drive_page.is_visible_in_tree():
				problem = "BACK button did not return to DRIVE."
			elif not hud._bay_banner_button.is_visible_in_tree():
				problem = "DRIVE must offer a way back into Bram's bay while still parked."
		# Charging buttons must never accept focus by themselves.
		if problem == "":
			for btn: Button in [hud._trade_button, hud._wheels_button, hud._fuel_can_button]:
				if btn.focus_mode != Control.FOCUS_NONE:
					problem = "Charging button %s must have FOCUS_NONE." % btn.name
		# reveal(&"job") while put away must turn page to TASKS, and reveal(&"trade") must open Bay.
		if problem == "":
			hud.show_jobs(PackedStringArray(), [{"id": "j0", "text": "Check scale", "disabled": false}], "")
			hud.set_page(FieldPhoneHUD.Page.COMMS, false)
			GameSettings.toggle_phone()
			await _wait()
			if not hud.reveal(&"job", 0):
				problem = "reveal(&\"job\", 0) returned false."
			elif hud.current_page() != FieldPhoneHUD.Page.TASKS:
				problem = "reveal(&\"job\", 0) did not turn page to TASKS (at %d)." % int(hud.current_page())
		if problem == "":
			hud.finish_offer(&"job")
			await _wait()
			if not hud.reveal(&"trade"):
				problem = "reveal(&\"trade\") returned false."
			elif not hud.is_bay_open():
				problem = "reveal(&\"trade\") did not open Bram's bay page."
		if problem == "":
			hud.hide_bram()
			await _wait()
			if hud.is_bay_open() or hud._bay_page.is_visible_in_tree():
				problem = "hide_bram did not close Bram's bay page."
		_free(hud)
		return problem)


func test_fit_across_resolutions_and_scales_and_reduced_effects() -> String:
	return await _own(func() -> String:
		var hud: FieldPhoneHUD = _hud()
		hud.configure("RELAY-1", 1.5, 0.8)
		hud.set_clock("DAY 12  16:45")
		hud.set_credits(1420)
		hud.set_uplink(true, 0.8, 0.05)
		hud.set_battery(0.7)
		hud.set_fuel(9.5)
		hud.set_speed(5.2)
		hud.set_drift(3.2, DriftingSensor.Band.OUT_OF_TOLERANCE)
		hud.set_credibility("TRUSTED, 40 % to ACCREDITED", "Finish 2 jobs", "Level 2")
		hud.push_log("VANCE: Audit tomorrow morning.")
		var problem: String = ""
		var win: Window = (Engine.get_main_loop() as SceneTree).root
		var orig_size: Vector2i = win.size
		var orig_scale: float = win.content_scale_factor
		for res: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
			for scale: float in [1.0, 1.15, 1.25]:
				win.size = res
				win.content_scale_factor = scale
				for page: FieldPhoneHUD.Page in [FieldPhoneHUD.Page.DRIVE, FieldPhoneHUD.Page.TASKS, FieldPhoneHUD.Page.COMMS]:
					hud.set_page(page, false)
					await _wait(2)
					var view: Rect2 = hud.get_viewport_rect()
					var bezel_rect: Rect2 = hud._bezel.get_global_rect()
					if bezel_rect.end.x > view.size.x + 2.0 or bezel_rect.end.y > view.size.y + 2.0:
						problem = "Phone exceeded viewport at %s @ %.2fx on %s (bezel %s vs %s)." % [res, scale, FieldPhoneHUD.PAGE_NAMES[int(page)], bezel_rect, view.size]
						break
					for btn: Button in hud._page_buttons:
						if btn.get_global_rect().end.x > bezel_rect.end.x + 1.0:
							problem = "Page button %s overflowed phone at %s @ %.2fx." % [btn.name, res, scale]
							break
				if problem != "":
					break
			if problem != "":
				break
		win.size = orig_size
		win.content_scale_factor = orig_scale
		# Reduced effects disables page-turn and steering-pulse tweens.
		if problem == "":
			GameSettings._config().set_value("accessibility", "reduced_effects", true)
			hud.set_page(FieldPhoneHUD.Page.TASKS, true)
			hud._update_zero_pulse()
			if hud._pulse_tween != null:
				problem = "Steering pulse must not run with reduced_effects."
			if not is_equal_approx(hud._tasks_page.modulate.a, 1.0):
				problem = "Page turn must be instant with reduced_effects."
		_free(hud)
		return problem)


## How far apart two colours are in lightness; 4.5 is easy to read.
func _contrast(a: Color, b: Color) -> float:
	var light: Array[float] = []
	for color: Color in [a, b]:
		var c: Color = color.srgb_to_linear()
		light.append(0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b + 0.05)
	return maxf(light[0], light[1]) / minf(light[0], light[1])


func test_the_open_page_is_marked_and_paper_colours_read_well() -> String:
	return await _own(func() -> String:
		var hud: FieldPhoneHUD = _hud()
		var problem: String = ""
		for page: int in 3:
			hud.set_page(page as FieldPhoneHUD.Page, false)
			for i: int in 3:
				var button: Button = hud._page_buttons[i]
				var mark := button.find_child("Mark", true, false) as Control
				if (mark.modulate.a > 0.5) != (i == page):
					problem = "Only the open page has the bar under its word."
				var word := button.find_child("Word", true, false) as Label
				var box := button.get_theme_stylebox(&"normal") as StyleBoxFlat
				if not word.is_visible_in_tree() or _contrast(word.get_theme_color("font_color"), box.bg_color) < 4.5:
					problem = "%s cannot be read, open %s." % [word.text, i == page]
		for color: Color in [ScopeTheme.CARD_OK, ScopeTheme.CARD_WARN, ScopeTheme.CARD_ALERT, ScopeTheme.CARD_INK_MUTED, CertaintyUI.GREEN_ON_PAPER]:
			if _contrast(color, ScopeTheme.ENAMEL_TOP) < 4.5:
				problem = "#%s is too pale on a paper card: %.1f." % [color.to_html(false), _contrast(color, ScopeTheme.ENAMEL_TOP)]
		_free(hud)
		return problem)


func test_a_job_key_shows_the_row_before_it_takes_the_job() -> String:
	return await _own(func() -> String:
		var hud: FieldPhoneHUD = _hud()
		hud.show_jobs(PackedStringArray(), [{ "id": "a", "text": "Lin: a soil probe", "disabled": false }], "")
		var problem: String = ""
		for page: FieldPhoneHUD.Page in [FieldPhoneHUD.Page.DRIVE, FieldPhoneHUD.Page.COMMS]:
			hud.set_page(page, false)
			await _wait(4)
			if not hud.reveal(&"job", 0) or hud._page != FieldPhoneHUD.Page.TASKS or not hud._job_buttons[0].is_visible_in_tree():
				problem = "From another page the first press must only show the job."
			await _wait(4)
			if hud.reveal(&"job", 0):
				problem = "With the job on screen the key must act."
		hud.set_driving(false)
		if hud.takes_jobs() or not hud._job_buttons.is_empty():
			problem = "Only a driver takes jobs from the phone."
		_free(hud)
		return problem)


func test_unread_stays_until_the_messages_are_on_screen() -> String:
	return await _own(func() -> String:
		var hud: FieldPhoneHUD = _hud()
		hud.set_page(FieldPhoneHUD.Page.COMMS, false)
		hud.show_bram("Bring ore for treads.", 4, 5, false)
		hud.open_bay(false)
		hud.push_log("SYS: a line under Bram's page")
		var problem: String = ""
		if not hud._bay_open or not hud._comms_dot.visible:
			problem = "A line that lands behind Bram's page is unread."
		hud.set_page(FieldPhoneHUD.Page.TASKS, false)
		if not hud._comms_dot.visible:
			problem = "Another page must not clear the dot."
		hud.set_page(FieldPhoneHUD.Page.COMMS, false)
		if hud._comms_dot.visible:
			problem = "Seeing COMMS clears the dot."
		_free(hud)
		return problem)


func test_the_log_setting_empties_the_messages_page() -> String:
	return await _own(func() -> String:
		var hud: FieldPhoneHUD = _hud()
		hud.set_page(FieldPhoneHUD.Page.COMMS, false)
		hud.push_log("SYS: The bench is free.")
		var problem: String = ""
		if not hud._comms_list.is_visible_in_tree():
			problem = "The log is on by default."
		GameSettings.set_phone_card("log", false)
		await _wait()
		hud._attention.stop()
		hud._show_log()
		if hud._comms_list.visible or not hud._comms_empty_label.is_visible_in_tree():
			problem = "With the log off the page says so."
		_free(hud)
		return problem)
