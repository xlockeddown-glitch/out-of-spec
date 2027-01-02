extends RefCounted

const Small: GDScript = preload("res://tests/test_small_phone.gd")
const Wide: GDScript = preload("res://tests/test_wide_screens.gd")
const Photo: GDScript = preload("res://tests/test_photo_mode.gd")
var tree: SceneTree = Engine.get_main_loop() as SceneTree


func test_pocket_default() -> String:
	return await Small.new()._own(func() -> String:
		if FileAccess.file_exists(GameSettings.path) or not GameSettings.put_away():
			return "No choice should start in the pocket."
		for away: bool in [false, true]:
			GameSettings.toggle_phone()
			GameSettings.reset()
			if GameSettings.put_away() != away: return "Forgot saved choice %s." % away
		return "")


func _with_watch(body: Callable) -> String:
	return await Small.new()._own(func() -> String:
		GameSettings.set_reduced_effects(true)
		var day: float = GameClock.elapsed_days
		GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 9.0)  # steering is on the watch from the first days on
		var hud: FieldPhoneHUD = Small.Phone.instantiate()
		tree.root.add_child(hud)
		var result: Variant = await body.call(hud)
		hud.free()
		GameClock.elapsed_days = day
		return result if result is String else "Watch check stopped.")


## The pocket watch says why the clock is guessing, whole, on a phone-wide window.
func test_the_clock_reason_is_readable_on_a_phone() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		var root: Window = tree.root
		var held: Array = [root.size, root.content_scale_size]
		root.size = Vector2i(844, 390)
		root.content_scale_size = GameSettings.units_for(Vector2i(844, 390))
		await tree.process_frame
		await tree.process_frame
		var problem: String = ""
		for id: String in ["relay_timebase", "pressure_controller"]:
			hud.strip.clear()
			hud._clock_noted_day = -1
			hud._clock_cause = ""
			hud._hedge_for(id)
			await tree.process_frame
			await tree.process_frame
			var words: Label = hud.strip.body
			var note: String = Glitches.clock_note(GameState, id).trim_prefix("CLOCK: ")
			if words.text != PlayerText.glue(PlayerText.clean(note)) or not words.is_visible_in_tree():
				problem = "The watch did not show the clock's reason for %s." % id
				break
			hud._clock_check_msec = Time.get_ticks_msec() + 100000
			hud.set_clock("DAY 188  23:59")
			await tree.process_frame
			var top: Label = hud.strip.heading
			var wide: float = top.get_theme_font(&"font").get_string_size(top.text, HORIZONTAL_ALIGNMENT_LEFT, -1, top.get_theme_font_size(&"font_size")).x
			if not top.text.ends_with("probably") or wide > top.size.x + 1.0:
				problem = "The guessed time '%s' is cut off: %d px in %d." % [top.text, wide, top.size.x]
				break
			var screen := Rect2(Vector2.ZERO, root.get_visible_rect().size)
			var face: Rect2 = hud.strip.face.get_global_rect()
			if words.get_visible_line_count() < words.get_line_count() or not face.grow(1.0).encloses(words.get_global_rect()):
				problem = "'%s' is cut off (%d lines, %d shown)." % [words.text, words.get_line_count(), words.get_visible_line_count()]
				break
			if not screen.grow(1.0).encloses(face):
				problem = "The watch runs off the phone: %s on %s." % [face, screen.size]
				break
		root.size = held[0]
		root.content_scale_size = held[1]
		return problem)


## The words are laid out a frame after a slip arrives. That must not make the watch jump to size.
func test_the_clock_slip_keeps_growing_when_its_words_are_laid_out() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		GameSettings.set_reduced_effects(false)
		hud.strip.clear()
		await tree.process_frame
		var closed: float = hud.strip.face.size.y
		hud.strip.post(Glitches.clock_note(GameState, "pressure_controller"), true)
		hud.strip._body_laid()
		if hud.strip._growth == null or not hud.strip._growth.is_running() or hud.strip.face.size.y != closed:
			return "The watch jumped from %s to %s." % [closed, hud.strip.face.size.y]
		return "")


func test_offer_returns() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		for kind: StringName in [&"trade", &"buy", &"wheels", &"can", &"job"]:
			for manual: bool in [false, true]:
				hud.show_bram("Trade", 1, 2, false)
				hud.show_wheel_service("Due", true)
				hud.show_fuel_can()
				hud.show_standards([{"id":"one", "text":"Buy", "disabled":false}], "")
				hud.show_jobs([], [{"id":"one", "text":"Check", "disabled":false}], "")
				if not hud.reveal(kind) or hud.put_away or not hud._bezel.visible:
					return "Did not show %s." % kind
				if GameSettings._config().has_section_key("phone", "put_away"):
					return "An offer wrote the preference."
				if manual:
					hud._toggle()
					if not hud.put_away: return "Could not pocket %s." % kind
					hud._toggle()
				match kind:
					&"job": hud.show_jobs([], [], "")
					&"wheels": hud.show_wheel_service("Done", false)
					_: hud.hide_bram()
				if hud.put_away == manual: return "Wrong return after %s, manual %s." % [kind, manual]
				if manual:
					hud._toggle()
					GameSettings._config().erase_section_key("phone", "put_away")
		return "")


func test_sheet_lifetime_and_player_key() -> String:
	return await Small.new()._own(func() -> String:
		return await Photo.new()._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
			for sheet: OfferSheet in [farm._stall, farm._job_board]:
				sheet.show()
				if farm._hud.put_away: return "Sheet left the phone away."
				sheet.hide()
				if not farm._hud.put_away: return "Sheet left the phone out."
				sheet.show()
				Small.new()._home()
				if not farm._hud.put_away: return "Sheet ate Home."
				Small.new()._home()
				sheet.hide()
				if farm._hud.put_away: return "Close undid Home."
				GameSettings.toggle_phone()
			return ""))


func test_line_and_driving() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		var watch: Control = hud.strip
		hud.set_driving(false)
		hud.set_relay(false, false, "0", false)
		hud.set_encoder_wrap(false, false)
		hud._pinned_label.hide()
		hud._refresh_strip()
		if watch.priority.visible or watch.band.visible or watch.fuel.visible or watch.battery.visible:
			return "Filler or tractor readings on foot."
		var foot: float = watch.size.y
		hud.set_driving(true)
		hud.set_battery(0.8)
		hud.set_fuel(20.0)
		hud.set_drift(0, DriftingSensor.Band.IN_BAND)
		if watch.size.y <= foot or not watch.band.visible or not watch.battery.text.contains("V") or not watch.fuel.text.contains("L"):
			return "Missing driving readings."
		hud._pinned_label.text = "PINNED: Find Bram"
		hud._pinned_label.show()
		hud._refresh_strip()
		if watch.priority.text != hud._pinned_label.text: return "No goal."
		hud.show_jobs([], [], "")
		hud.show_jobs([], [{"id":"a", "text":"Check", "disabled":false}], "")
		if watch.priority.text != hud._pinned_label.text or watch.hint.text != "Offers: Jobs" or watch.body.text != "Check": return "No job preview or offer."
		hud.set_battery(0.01)
		if watch.priority.text != "Low battery" or watch.body.text != "Low battery": return "No alert."
		hud.set_clock(Glitches.hedge("DAY 6  12:31"))
		if not watch.heading.text.contains("probably") or watch.weather.text == "": return "Clock or weather missing."
		return "")


func test_new_job_behind_an_active_one() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		hud.show_jobs(["First"], [], "")
		hud.strip.clear()
		hud.show_jobs(["First", "Second"], [], "")
		hud.show_jobs(["Second"], [], "")
		return "" if hud.strip.unread == 1 and hud.strip.body.text == "2 jobs: Second" else "Preview missed the new job.")


func test_alert_first() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		var watch: Control = hud.strip
		var height: float = watch.size.y
		hud.push_log("BRAM: Hello.")
		hud.push_log("BRAM: Hello.")
		if watch._growth != null or watch.size.y <= height or watch.unread != 1 or watch.body.text != "Hello.": return "Repeat or slow growth."
		hud.push_log("Stop.", true)
		for i: int in 5: hud.push_log("Chat %d" % i)
		if watch.body.text != "Stop." or watch.unread != 7: return "Lost the alert or count."
		watch._process(4.9)
		if watch.body.text != "Stop.": return "Short preview."
		for expected: String in ["Chat 3", "Chat 4"]:
			watch._process(0.2)
			if watch.body.text != expected: return "Expected " + expected
			watch._process(4.9)
		watch._process(0.2)
		if watch.size.y != height or watch.badge.text != "7" or watch.is_processing(): return "Did not shrink and count."
		hud._toggle()
		if watch.unread: return "Opening left a count."
		hud._toggle()
		hud.push_log("Again.")
		GameState.farm_loaded.emit()
		if watch.unread or watch.body.visible: return "Old news after load."
		return "")


func test_letters_and_click() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		var watch: Control = hud.strip
		var held: Array[Dictionary] = GameState.letters.duplicate()
		for owner: String in ["another", GameState.local_player_id]:
			GameState.letters.append({"day":1, "who":"Lin", "text":"Words. ".repeat(20), "owner":owner})
			GameState.letters_changed.emit()
		GameState.letters = held
		await tree.process_frame
		if watch.unread != 1 or watch.sender.text != "Lin" or watch.body.get_visible_line_count() != 2:
			return "Wrong recipient, sender or line count."
		Wide.new()._click(watch.global_position + Vector2.ONE)
		if not hud.put_away or watch.focus_mode != Control.FOCUS_NONE: return "Outside click or focus."
		Wide.new()._click(watch.body.get_global_rect().get_center())
		return "" if not hud.put_away and watch.unread == 0 else "Preview click missed.")


func test_cave() -> String:
	return await Small.new()._own(func() -> String:
		return await Photo.new()._in_scene(SceneSwitcher.ICE_SCENE, func(zone: Node) -> String:
			zone._hud.push_log("Ice.")
			return "" if zone._hud.strip.corner_rect().has_area() and zone._hud.strip.unread > 0 else "No cave news."))


func test_farm_neighbours() -> String:
	return await Small.new()._own(func() -> String:
		GameSettings.set_reduced_effects(true)
		return await Photo.new()._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
			var factor: float = tree.root.content_scale_factor
			var issue: String = ""
			for scale: float in GameSettings.TEXT_SIZES:
				tree.root.content_scale_factor = scale
				for pixels: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
					var problem: String = await Wide.new()._shaped(pixels, _layout.bind(farm))
					if problem != "": issue = "%s at %s: %s" % [pixels, scale, problem]
			tree.root.content_scale_factor = factor
			return issue))


func _layout(farm: Node) -> String:
	var watch: Control = farm._hud.strip
	await Wide.new()._frames()
	watch.clear()
	farm._hud.set_driving(true)
	var rest: Rect2 = watch.corner_rect()
	print("Watch ", tree.root.size, " ", tree.root.content_scale_factor, " ", rest.size)
	if rest.size.x > 260 or rest.size.y > 175: return "Too big."
	watch.post("Long name ".repeat(10) + ": " + "Long preview ".repeat(20), false)
	var box: Rect2 = watch.corner_rect()
	if box.size.y <= rest.size.y or not watch.get_viewport_rect().encloses(box): return "Preview outside."
	await tree.process_frame
	if watch.sender.get_visible_line_count() != 1 or watch.body.get_visible_line_count() != 2: return "Long preview did not fit."
	var guide: QuestGuide = farm.find_child("QuestGuide", true, false)
	guide._stand_by_phone()
	var prompt: VerbPrompt = farm._verb_prompt
	prompt.corner = box
	prompt.point_at(box.get_center(), "Open")
	for item: Control in [guide, farm.find_child("NorthMark", true, false), farm._toolbar, prompt]:
		if box.intersects(item.get_global_rect()): return "Covered " + item.name
	var fish: FishingUI = FishingUI.open_log(farm._hud.get_parent())
	await Wide.new()._frames()
	var overlap: bool = box.intersects((fish.get_child(0).get_child(0) as Control).get_global_rect())
	fish.free()
	farm._robots_ui.open()
	await Wide.new()._frames()
	overlap = overlap or box.intersects(farm._robots_ui._shell.panel.get_global_rect())
	farm._robots_ui._close()
	return "Panel overlap." if overlap else ""


## An alert that began while the phone was out is still on the watch after it goes back in the pocket.
func test_alert_begun_while_out_survives_closing() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		hud._toggle()
		hud.set_battery(0.01)
		hud._toggle()
		var watch: Control = hud.strip
		if watch.priority.text != "Low battery" or watch.body.text != "Low battery" or watch.unread != 1:
			return "The alert was lost on closing: %s / %s / %d" % [watch.priority.text, watch.body.text, watch.unread]
		return "")


func test_save_leaves_no_temp_file() -> String:
	return await Small.new()._own(func() -> String:
		var real: String = GameSettings.path
		var folder: String = "user://watch_blocked.cfg"
		DirAccess.make_dir_recursive_absolute(folder)
		GameSettings.path = folder
		GameSettings.toggle_phone()
		var left: bool = FileAccess.file_exists(folder + ".tmp")
		GameSettings.path = real
		DirAccess.remove_absolute(folder)
		return "A failed save left its temp file." if left else "")


func test_watch_keeps_the_readings_words() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		hud.set_driving(true)
		hud.set_battery(0.0)
		hud.set_fuel(0.0, true)
		var watch: Control = hud.strip
		if not watch.fuel.text.contains("EMPTY") or not watch.fuel.text.contains("+CAN"): return "Fuel words lost: " + watch.fuel.text
		if not watch.battery.text.contains("EMPTY"): return "Battery words lost: " + watch.battery.text
		hud.set_clock(Glitches.hedge("DAY 6  12:31"))
		if not watch.heading.text.contains("about"): return "The clock lost its about."
		var scale: float = tree.root.content_scale_factor
		for factor: float in GameSettings.TEXT_SIZES:
			tree.root.content_scale_factor = factor
			# Other readings first, so the long ones are drawn again at this size.
			hud.set_battery(0.8)
			hud.set_fuel(20.0)
			await tree.process_frame
			hud.set_battery(0.0)
			hud.set_fuel(0.0, true)
			for label: Label in [watch.battery, watch.fuel]:
				var room: float = 84.0 if label == watch.battery else 94.0
				var wide: float = label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
				if not label.text.contains("EMPTY") or wide * label.scale.x > room + 0.1:
					tree.root.content_scale_factor = scale
					return "%s runs past its place at %.2f." % [label.text, factor]
		tree.root.content_scale_factor = scale
		return "")


func test_notices_only_for_new_things() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		var watch: Control = hud.strip
		# The first look at the board is silent, whatever it holds.
		hud.show_jobs(["Active one"], [{"id":"a", "text":"Offer A", "disabled":false}, {"id":"b", "text":"Offer B", "disabled":false}], "")
		if watch.unread != 0 or hud._log_lines.size() != 0: return "First board told %d." % watch.unread
		# The same board again, and a refresh, say nothing.
		hud.show_jobs(["Active one"], [{"id":"a", "text":"Offer A", "disabled":false}, {"id":"b", "text":"Offer B", "disabled":false}], "")
		hud._refresh_strip()
		if watch.unread != 0: return "A refresh told again."
		# One new offer is one notice, with its words glued.
		hud.show_jobs(["Active one"], [{"id":"a", "text":"Offer A", "disabled":false}, {"id":"c", "text":"Offer C", "disabled":false}], "")
		if watch.unread != 1 or hud._log_lines.size() != 1: return "New offer counted %d / %d." % [watch.unread, hud._log_lines.size()]
		hud.show_jobs(["Active one"], [{"id":"a", "text":"Offer A", "disabled":false}, {"id":"c", "text":"Offer C", "disabled":false}], "")
		if watch.unread != 1: return "The same offer told twice."
		watch.clear()
		hud._log_lines.clear()
		# Empty words never make a notice; a repeated line is told once.
		hud.set_exposure("")
		hud.set_molt("")
		hud.set_build("")
		if watch.unread != 0: return "Empty words made a notice."
		# Every reason the ground gives is told once, however often the cursor crosses it.
		var whys: Array[String] = ["Too steep to build.", "A boulder is in the way.", "Needs Building 3.", "Someone is standing there."]
		for turn: int in 2:
			for why: String in whys:
				hud.set_build("BUILD MODE: Shed  ·  " + why, why)
				hud.set_build("BUILD MODE: Shed")
		if hud._log_lines.size() != whys.size() or watch.unread != whys.size() or watch.body.text != whys[-1]:
			return "Refusals told %d, last '%s'." % [hud._log_lines.size(), watch.body.text]
		return "")


## The way back to the skylight changes with every metre: it is on the watch, and it is never news.
func test_a_heading_is_a_reading() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		var watch: Control = hud.strip
		hud.set_molt("SILK READY: take it from the tank")
		hud.show_jobs([], [{"id":"a", "text":"Check", "disabled":false}], "")
		watch.clear()
		var told: int = hud._log_lines.size()
		var words: String = ""
		for metres: int in range(40, 3, -1):
			words = PlayerText.glue(OlympusDepth.heading_text(Vector3.ZERO, Vector3(metres, 0, -metres)))
			hud.set_molt(words, true)
			if metres == 20: watch._next_hint()
		if watch.unread != 0 or hud._log_lines.size() != told: return "The heading told %d, logged %d." % [watch.unread, hud._log_lines.size() - told]
		if watch.hint.text != "Offers: Jobs": return "A new metre started the turns again: " + watch.hint.text
		watch._next_hint()
		if watch.hint.text != words: return "The heading is not on the watch: " + watch.hint.text
		var wide: float = watch.hint.get_theme_font("font").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, watch.hint.get_theme_font_size("font_size")).x
		if wide * watch.hint.scale.x > 226.1: return "The heading's metres are cut off."
		# Back up in the hall the molt line is the one already told.
		hud.set_molt("SILK READY: take it from the tank")
		return "" if watch.unread == 0 and watch.hint.text == "Offers: Jobs" else "Old news on the way up.")


## Nothing on the row is a first line too: the molt that ends after it is news, once per farm.
func test_the_first_molt_after_an_empty_row_is_told() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		var ready: String = "SILK READY: take it from the tank"
		hud.set_molt("")
		hud.set_molt(ready)
		if hud._log_lines.size() != 1: return "The first molt was told %d times." % hud._log_lines.size()
		# The loaded farm's row reads the same: old news there, and the next change is new.
		hud._forget_farm()
		hud.set_molt(ready)
		if hud._log_lines.size() != 1: return "The loaded farm's row was told as news."
		hud.set_molt("MOLT PAUSED: too dry")
		return "" if hud._log_lines.size() == 2 else "The change after a load was not told.")


func test_an_offer_that_opens_again_is_not_new() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		var board: Callable = func(shut: bool) -> void: hud.show_jobs([], [{"id":"a", "text":"Check", "disabled":shut}], "")
		hud.show_jobs([], [], "")
		for shut: bool in [false, true, false, true, false]: board.call(shut)
		if hud._log_lines.size() != 1: return "The offer was told %d times." % hud._log_lines.size()
		# Taken down and put up on a later day, it is an offer again.
		hud.show_jobs([], [], "")
		board.call(false)
		return "" if hud._log_lines.size() == 2 else "An offer put up again was not told.")


func test_the_unread_log_has_an_end() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		for i: int in FieldPhoneHUD.MAX_UNREAD_LINES + 20:
			hud.push_log("Line %d" % i)
			hud._news("News %d" % i)
		if hud._log_lines.size() != FieldPhoneHUD.MAX_UNREAD_LINES or hud._log_lines[-1] != "News %d" % (FieldPhoneHUD.MAX_UNREAD_LINES + 19):
			return "The log kept %d lines." % hud._log_lines.size()
		return "")


func test_a_load_is_not_exposure_news() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		var tier: int = GameState.exposure_tier
		GameState.exposure_tier = 0
		hud._refresh_exposure()
		var told: int = hud._log_lines.size()
		GameState.exposure_tier = 2
		GameState.farm_loaded.emit()
		var loaded: int = hud._log_lines.size() - told
		GameState.exposure_tier = 3
		hud._refresh_exposure()
		var rose: int = hud._log_lines.size() - told
		GameState.exposure_tier = tier
		if loaded != 0: return "The new farm's exposure was logged as news."
		return "" if rose == 1 else "A rise after the load was told %d times." % rose)


## A failed rename can take the real file first. Then the copy is kept, and read next time.
func test_the_last_copy_of_the_settings_stays() -> String:
	return await Small.new()._own(func() -> String:
		var temp: String = GameSettings.path + ".tmp"
		GameSettings.toggle_phone()
		var chosen: bool = GameSettings.put_away()
		DirAccess.rename_absolute(GameSettings.path, temp)
		GameSettings._drop_temp(temp, false)
		GameSettings.reset()
		var kept: bool = FileAccess.file_exists(temp) and GameSettings.put_away() == chosen
		# The next save puts the copy back first, so a write that fails cannot spoil it.
		if GameSettings._restore_copy(temp) != OK or not FileAccess.file_exists(GameSettings.path) or FileAccess.file_exists(temp):
			return "The only copy was not put back."
		DirAccess.rename_absolute(GameSettings.path, temp)
		GameSettings.toggle_phone()
		var left: bool = FileAccess.file_exists(temp)
		DirAccess.remove_absolute(temp)
		if not kept: return "The only copy of the settings was lost."
		return "The next save left the copy behind." if left else "")


func test_priority_goal_and_hidden_controls() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		var watch: Control = hud.strip
		var seen: Array = []
		hud.zero_steering_pressed.connect(func() -> void: seen.append(1))
		hud.enter_dome_pressed.connect(func() -> void: seen.append(2))
		hud.set_driving(true)
		hud._pinned_label.text = "PINNED: Find Bram"
		hud._pinned_label.show()
		hud._refresh_strip()
		if watch.priority.text != "PINNED: Find Bram": return "The goal was not first."
		hud.set_battery(0.01)
		if watch.priority.text != "Low battery": return "The alert was not first."
		hud.set_battery(1.0)
		hud.set_lights(true)
		var words: PackedStringArray = []
		for i: int in 8:
			words.append(watch.hint.text)
			watch._next_hint()
		var joined: String = " | ".join(words)
		if not joined.contains("LIGHTS"): return "Lights not on the watch: " + joined
		if not joined.contains("ZERO STEERING"): return "ZERO STEERING not on the watch: " + joined
		return "")


func test_watch_rows_spacing_and_scroll() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		var watch: Control = hud.strip
		if watch.mouse_force_pass_scroll_events: return "The watch eats the mouse wheel."
		hud.set_driving(true)
		hud.set_battery(0.8)
		hud.set_fuel(20.0)
		for pinned: bool in [true, false]:
			hud._pinned_label.visible = pinned
			hud._pinned_label.text = "PINNED: Find Bram"
			hud._refresh_strip()
			watch._flow()
			var rows: Array[Control] = [watch.band, watch.battery, watch.key]
			if watch.battery.position.y + 18.0 > watch.key.position.y: return "The PHONE row sits on the readings."
			if not pinned and watch.band.position.y - (watch.heading.position.y + 18.0) > 40.0: return "A gap above the steering row."
		return "")


func test_strip_slips() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		var watch: Control = hud.strip
		watch.notify_line("A", "Same")
		watch._process(6.0)
		watch.notify_line("A", "Same")
		if watch.unread != 2: return "A line could not come again after it ran out."
		# An arriving alert leaves the other slips' time alone.
		watch.clear()
		watch.notify_line("B", "One")
		watch.notify_line("C", "Two")
		watch._process(2.0)
		watch.notify_line("D", "Alert", true)
		var two: Dictionary = watch._lines[watch._lines.size() - 1]
		if two.text != "Two" or two.left < 4.9: return "An alert reset the other timers."
		# Three alerts fill the strip: plain news is neither shown nor counted.
		watch.clear()
		for i: int in 3: watch.notify_line("W", "Alert %d" % i, true)
		watch.notify_line("L", "Plain")
		if watch.unread != 3: return "Dropped news was counted: %d." % watch.unread
		watch.clear()
		for i: int in 120: watch.notify_line("W", "Slip %d" % i, true)
		if watch.badge.text != "99+": return "Badge showed " + watch.badge.text
		return "")


func test_two_sheets_and_a_load() -> String:
	return await _with_watch(func(hud: FieldPhoneHUD) -> String:
		var one := OfferSheet.new()
		var two := OfferSheet.new()
		tree.root.add_child(one)
		tree.root.add_child(two)
		one.show()
		hud.follow_sheet(one)
		two.show()
		hud.follow_sheet(two)
		one.hide()
		hud.follow_sheet(one)
		var open: bool = not hud.put_away
		one.free()
		two.free()
		if not open: return "One sheet closing took the other's phone away."
		return "")
