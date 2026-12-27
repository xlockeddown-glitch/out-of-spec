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
		var hud: FieldPhoneHUD = Small.Phone.instantiate()
		tree.root.add_child(hud)
		var result: Variant = await body.call(hud)
		hud.free()
		return result if result is String else "Watch check stopped.")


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
		hud.show_jobs([], [{"text":"Check", "disabled":false}], "")
		if watch.priority.text != "Jobs" or watch.body.text != "Check": return "No job preview or offer."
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
	if rest.size.x > 260 or rest.size.y > 150: return "Too big."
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
