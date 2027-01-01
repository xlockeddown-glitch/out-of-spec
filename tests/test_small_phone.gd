extends RefCounted

const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const Commands: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const Photo: GDScript = preload("res://tests/test_photo_mode.gd")
const Wide: GDScript = preload("res://tests/test_wide_screens.gd")
const Parity: GDScript = preload("res://tests/test_phone_pad_parity.gd")
const Phone: PackedScene = preload("res://ui/field_phone_hud.tscn")
var tree: SceneTree = Engine.get_main_loop() as SceneTree

const WALKERS: Array[String] = ["out", "in_zone", "riding", "asking"]


## Every test here runs on a settings file of its own, so a card, put_away or reduced effects set
## inside it can never reach the player's file or the next test. The live keys, who walks or rides
## and the pause go back too, also when a test stops early.
func _own(body: Callable) -> String:
	var keys: Array[Dictionary] = [KeyBindings._changes[0].duplicate(), KeyBindings._changes[1].duplicate()]
	var walkers: Dictionary = {}
	for what: String in WALKERS:
		var now: Variant = CoopWalkers.get(what)
		walkers[what] = now.duplicate(true) if now is Dictionary else now
	var paused: bool = tree.paused
	var kept_path: String = GameSettings.path
	GameSettings.path = "user://test_small_phone_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	var out: Variant = await body.call()
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = kept_path
	GameSettings.reset()
	for kind: int in keys.size():
		KeyBindings._change_to(kind, keys[kind])
	for what: String in WALKERS:
		CoopWalkers.set(what, walkers[what])
	tree.paused = paused
	return out if out is String else "The test stopped early."


func test_own_puts_live_state_back() -> String:
	var me: String = GameState.local_player_id
	var before: Array = _live()
	var path: String = GameSettings.path
	var problem: String = await _own(func() -> String:
		var key := InputEventKey.new()
		key.keycode = KEY_END
		KeyBindings.apply_plan(KeyBindings.plan(KeyBindings.Kind.KEY, &"phone_toggle", key))
		CoopWalkers.riding[me] = "rover_kept"
		CoopWalkers.in_zone["player_kept"] = {}
		tree.paused = not tree.paused
		var set_up: Array = _live()
		if set_up == before: return "Test setup: nothing changed."
		await _own(func() -> String:
			KeyBindings.reset_all()
			CoopWalkers.riding.clear()
			CoopWalkers.in_zone.clear()
			tree.paused = not tree.paused
			return "")
		return "" if _live() == set_up else "A test left live state behind: %s, not %s" % [_live(), set_up])
	if problem == "" and GameSettings.path != path: problem = "The settings file did not go back: %s" % GameSettings.path
	return problem


func _live() -> Array:
	return [Controls.key_label(&"phone_toggle"), CoopWalkers.riding.duplicate(), CoopWalkers.in_zone.duplicate(), tree.paused]


## True if every letter of `part` is drawn: inside its label, on a line that is shown, on the case.
func _drawn(strip: Node, label: Label, part: String) -> bool:
	var from: int = label.text.find(part)
	if from < 0 or not label.is_visible_in_tree() or not strip.face.get_global_rect().grow(1).encloses(label.get_global_rect()):
		return false
	for i: int in part.length():
		var box: Rect2 = label.get_character_bounds(from + i)
		if not box.has_area() or not Rect2(Vector2.ZERO, label.size).grow(1).encloses(box):
			return false
	return true



func _home(echo: bool = false) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_HOME
	key.pressed = true
	key.echo = echo
	tree.root.push_input(key)


func _toggle_and_click_the_world() -> String:
	GameSettings.toggle_phone()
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
		if menu.buttons()[2].text != "PHONE: TAKE OUT": return "Missing phone action."
		menu.buttons()[2].pressed.emit()
		if hud.put_away: return "Menu did not take out the phone."
		menu.open()
		if menu.buttons()[2].text != "PHONE: PUT AWAY": return "Wrong phone action."
		menu.buttons()[2].pressed.emit()
		hud.push_log("A picture")
		var mode: PhotoMode = PhotoMode.open_from(farm)
		if hud.strip.get_global_transform_with_canvas().origin.length() < 3000:
			return "Photo left the strip in view."
		mode.close()
		return "" if hud.strip.visible and not hud._bezel.visible else "Photo lost the strip.")


func _restart_and_change_place() -> String:
	GameSettings._config().set_value("phone", "put_away", "false")
	if not GameSettings.put_away(): return "A broken setting must read as the default, the phone put away."
	GameSettings.toggle_phone()
	GameSettings.reset()
	if GameSettings.put_away(): return "Taking the phone out was not kept."
	for path: String in [SceneSwitcher.TUNNELS_SCENE, SceneSwitcher.ICE_SCENE]:
		var problem: String = await Photo.new()._in_scene(path, func(zone: Node) -> String:
			GameState.farm_loaded.emit()
			await tree.process_frame
			return "" if not zone._hud.strip.visible and zone._hud._bezel.visible else "Lost setting in " + path)
		if problem != "": return problem
	GameSettings.toggle_phone()
	return ""


func _refusal_survives_ten_lines() -> String:
	if not GameSettings.put_away(): GameSettings.toggle_phone()
	var hud: FieldPhoneHUD = Phone.instantiate()
	tree.root.add_child(hud)
	var refused: String = "JOB NOT ACCEPTED: stop first."
	hud.push_log(refused)
	for i: int in 10:
		hud.push_log("Chat %d" % i)
	hud.push_log("Chat 9")
	var problem: String = ""
	if hud.strip.sender.text != "JOB NOT ACCEPTED" or hud.strip.body.text != "stop first.":
		problem = "Chat pushed out a refusal."
	elif hud.strip.unread != 11 or hud.strip.badge.text != "11":
		problem = "Unread count lost lines."
	for words: String in ["stop first.", "Chat 8", "Chat 9"]:
		hud.strip._process(4.9)
		if not hud.strip.body.visible or hud.strip.body.text != words: problem = "Lost " + words
		hud.strip._process(0.2)
	if hud.strip.is_processing() or hud.strip.body.visible: problem = "Toasts stayed."
	GameSettings.toggle_phone()
	if hud._log_label.text.split("\n").size() != 11 or not hud._log_label.text.ends_with(refused):
		problem = "Lost log entries."
	GameSettings.toggle_phone()
	hud.push_log("The lender says no.", true)
	for i: int in 10:
		hud.push_log("Chat %d" % i)
	if hud.strip.body.text != "The lender says no.": problem = "Lost a marked refusal."
	GameSettings.toggle_phone()
	hud.free()
	return problem


func _first_job_press_does_not_accept() -> String:
	var check: Parity = Parity.new()
	return check._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
		var hud: FieldPhoneHUD = farm._hud
		GameState.job_board.clear()
		for i: int in ActionsMenuUI.JOB_ACTIONS.size():
			GameState.job_board.append(GameState._job_templates()[0].duplicate(true))
		farm._refresh_jobs_hud()
		# Which offers can be taken depends on the lab and the standards; the test needs them open.
		var open: Array[Dictionary] = []
		for i: int in GameState.job_board.size():
			open.append({"id":GameState.job_board[i].id, "text":"Offer %d" % i, "disabled":false})
		hud.show_jobs([], open, "")
		hud.show_bram("Trade", 4, 4, false)
		for action: StringName in ActionsMenuUI.JOB_ACTIONS:
			if not hud.put_away: GameSettings.toggle_phone()
			if not hud.strip.offers.contains("Jobs"): return "Jobs not announced."
			check._asked.clear()
			farm._unhandled_input(check._press(action))
			hud._show_jobs()
			if not check._asked.is_empty() or hud.put_away or not hud._jobs_scroll.is_visible_in_tree():
				return "First press accepted or hid " + action
		farm._unhandled_input(check._press(&"accept_job_1"))
		return "" if check._asked.has([&"accept_job", [0, GameState.job_board[0].id]]) else "Second press did not act.")


func _standard_sale(request: Array) -> String:
	var host: Farm = Farm.new()
	host.build_registry()
	host.tier1_unlocked = true
	host.lab_xp = host.xp_for_level(99)
	host.credits = 99999
	host.crystal_ore = 99
	var id: String = request[1][0]
	var before: int = host.credits
	var price: int = host.standard_price_credits(id)
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var problem: String = host.buy_standard(id)
	FarmCommands.guest = guest
	if problem == "" and (not host.owned_standards.has(id) or host.credits != before - price):
		problem = "The confirmed purchase should pay for one standard."
	host.free()
	return problem


func _bay_and_spool_keys() -> String:
	var check: Parity = Parity.new()
	return check._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
		var hud: FieldPhoneHUD = farm._hud
		GameState.tier1_unlocked = true
		var ore: int = GameState.crystal_ore
		var credits: int = GameState.credits
		GameState.crystal_ore = 99
		GameState.credits = 99999
		var lab_xp: int = GameState.lab_xp
		GameState.lab_xp = GameState.xp_for_level(99)
		farm._rover.global_position = RoverAutopilot.stop_position("bram_bay")
		farm._bram_bay.rover_inside = true
		farm._refresh_bram()
		var shelf: Callable = func() -> void:
			farm._refresh_bram()
			hud.show_wheel_service("Due", true)
			hud.set_relay(false, false, "1", true)
			hud.set_encoder_wrap(true, true)
		shelf.call()
		var cases: Dictionary = {&"interact":"Bram", &"wheel_service":"wheels", &"fuel_can":"fuel can", &"install_spool":"Silk spool", &"wrap_encoder":"Wrap"}
		var standards: Dictionary = {}
		# A BUY row that is shut keeps its key's old answer (Bram's reason); only open rows are tested.
		for i: int in mini(GameState.bram_catalog().size(), 9):
			var row: Button = hud._standards_box.get_child(i) as Button if i < hud._standards_box.get_child_count() else null
			if row != null and not row.disabled:
				cases[ActionsMenuUI.BUY_ACTIONS[i]] = "standards"
				standards[ActionsMenuUI.BUY_ACTIONS[i]] = GameState.bram_catalog()[i]
		var problem: String = "Test setup: no standard for sale." if standards.is_empty() else ""
		for action: StringName in cases:
			if not hud.put_away: GameSettings.toggle_phone()
			shelf.call()
			if not hud.strip.offers.contains(cases[action]):
				problem = "No notice for " + action
				break
			farm._armed_standard = ""
			check._asked.clear()
			farm._unhandled_input(check._press(action))
			if action == &"interact":
				if not farm._stall.visible or hud.put_away or not check._asked.is_empty():
					problem = "E must open the stall and phone without spending."
					break
				farm._stall.close()
				farm._reveal_row(&"trade")
			if hud.put_away or farm._armed_standard != "" or not check._asked.is_empty():
				problem = "First press must only show " + action
				break
			if standards.has(action):
				# A standard asks twice: with the phone out one press arms it, the next one buys it.
				farm._unhandled_input(check._press(action))
				if farm._armed_standard != standards[action] or not check._asked.is_empty():
					problem = "%s must arm %s and not buy it yet: %s" % [action, standards[action], check._asked]
					break
				farm._unhandled_input(check._press(action))
				if check._asked != [[&"buy_standard", [standards[action]]]] or farm._armed_standard != "":
					problem = "%s must then buy %s: %s" % [action, standards[action], check._asked]
					break
				problem = _standard_sale(check._asked[0])
				if problem != "":
					break
				continue
			# The phone is out now, so the same key does what its button does, or says why not.
			if action == &"interact":
				hud._trade_button.pressed.emit()
				if check._asked != [[&"buy_wide_treads", []]]:
					problem = "The phone's trade button must still ask for treads."
					break
			elif not _acts(check, farm, action):
				problem = "Second press of %s gave no command and no words." % action
				break
		GameState.crystal_ore = ore
		GameState.credits = credits
		GameState.lab_xp = lab_xp
		return problem)


func _warnings_binding_and_fit() -> String:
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
	var kept_pad: bool = Controls.pad_present_override
	var kept_device: Controls.Device = Controls.last_device
	var key := InputEventKey.new()
	key.keycode = KEY_END
	KeyBindings.apply_plan(KeyBindings.plan(KeyBindings.Kind.KEY, &"phone_toggle", key))
	hud._refresh_strip()
	var problem: String = ""
	if hud.strip.priority.text != "4 warnings: Steering out of tolerance":
		problem = "Warnings were not the first and a count: " + hud.strip.priority.text
	if not hud.strip.key.text.ends_with("End"): problem = "Old binding."
	Controls.pad_present_override = true
	Controls.last_device = Controls.Device.PAD
	hud._refresh_keys()
	if not hud.strip.key.text.ends_with(ActionsMenuUI.CHORD_TEXT): problem = "Missing pad chord."
	Controls.pad_present_override = kept_pad
	Controls.last_device = kept_device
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
	hud.strip.clear()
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
				var boxes: Array[Rect2] = []
				for label: Label in hud.strip.face.get_children():
					if not label.visible: continue
					var box: Rect2 = label.get_global_rect()
					if not face.encloses(box) or boxes.any(func(other: Rect2) -> bool: return other.intersects(box)): return "Overlap: %s %s" % [label.text, box]
					boxes.append(box)
				return "")
			if issue != "": problem = issue
	tree.root.content_scale_factor = scale
	if hud._fit_runs != fits or hud.strip.is_processing(): problem = "Idle strip kept laying out the case."
	hud.set_storm_badge("")
	hud.set_battery(1)
	hud.set_fuel(30)
	hud.set_drift(0, DriftingSensor.Band.IN_BAND)
	if hud.strip.priority.text != hud._pinned_label.text: problem = "Warning stayed: " + hud.strip.priority.text
	hud.free()
	GameSettings.toggle_phone()
	return problem


func _on_foot_readings_and_lesson() -> String:
	GameSettings.toggle_phone()
	var hud: FieldPhoneHUD = Phone.instantiate()
	tree.root.add_child(hud)
	hud.set_speed(1)
	hud.set_uplink(true, 1, 0)
	hud.set_relay(false, false, "0", false)
	hud.set_driving(false)
	var problem: String = ""
	for row: Control in [hud._speed_label, hud._lag_label, hud._relay_status_label, hud._drift_card, hud._spool_label, hud._comms_list]:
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
	# With a goal pinned, its card is on the first page, right under the readings and the steering.
	hud._pinned_label.show()
	hud._goal_card.show()
	if hud._page != FieldPhoneHUD.Page.DRIVE or hud._goal_card.get_index() != hud._drift_card.get_index() + 1 or not hud._pinned_label.is_visible_in_tree() or hud._pinned_label.get_theme_font_size("font_size") <= hud._log_label.get_theme_font_size("font_size"):
		problem = "Step must lead and be larger than the log."
	hud.free()
	return problem


func test_toggle_and_click_the_world() -> String:
	return await _own(_toggle_and_click_the_world)

func test_restart_and_change_place() -> String:
	return await _own(_restart_and_change_place)

func test_refusal_survives_ten_lines() -> String:
	return await _own(_refusal_survives_ten_lines)

func test_first_job_press_does_not_accept() -> String:
	return await _own(_first_job_press_does_not_accept)

func test_bay_and_spool_keys() -> String:
	return await _own(_bay_and_spool_keys)

func test_warnings_binding_and_fit() -> String:
	return await _own(_warnings_binding_and_fit)

func test_on_foot_readings_and_lesson() -> String:
	return await _own(_on_foot_readings_and_lesson)


func test_slide_tween_returns_home() -> String:
	return await _own(_slide_tween_returns_home)


## The slide moves the phone by `position.x`; with effects ON it must end where it started, both
## ways, and never leave the glass off screen.
func _slide_tween_returns_home() -> String:
	GameSettings.set_reduced_effects(false)
	return await Photo.new()._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
		var hud: FieldPhoneHUD = farm._hud
		await tree.process_frame
		var screen: Rect2 = hud.get_viewport_rect()
		if hud.put_away: GameSettings.toggle_phone()
		await tree.create_timer(0.4).timeout
		var left: float = hud.offset_left
		var right: float = hud.offset_right
		var out_rect: Rect2 = hud.get_global_rect()
		for step: String in ["put away", "take out"]:
			GameSettings.toggle_phone()
			if hud._slide == null or not hud._slide.is_running(): return "No slide on " + step
			await tree.process_frame
			await tree.process_frame
			if is_equal_approx(hud.offset_left, left): return "The slide never moved on " + step
			await tree.create_timer(0.4).timeout
			if not is_equal_approx(hud.offset_left, left) or not is_equal_approx(hud.offset_right, right):
				return "Slide ended off its place on %s: %s, %s" % [step, hud.offset_left, hud.offset_right]
			if not screen.grow(1).encloses(hud.get_global_rect()) and not hud.put_away:
				return "The phone left the screen after " + step
		if not hud.get_global_rect().is_equal_approx(out_rect): return "The phone came back somewhere else."
		return "")


## One press of `action` on the farm: true if it asked the host for something or said something.
func _acts(check: Parity, farm: Node, action: StringName) -> bool:
	check._asked.clear()
	farm._hud._log_lines.clear()
	farm._unhandled_input(check._press(action))
	return not check._asked.is_empty() or not farm._hud._log_lines.is_empty()


func test_spool_key_says_when_it_cannot() -> String:
	return await _own(_spool_key_says_when_it_cannot)


## With the phone away and no spool to put in, the key shows nothing to unfold and still answers.
func _spool_key_says_when_it_cannot() -> String:
	var check: Parity = Parity.new()
	return check._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
		var hud: FieldPhoneHUD = farm._hud
		var spools: int = GameState.optical_silk_spools
		GameState.optical_silk_spools = 0
		FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant: return false
		hud.set_relay(false, false, "0", false)
		if not hud.put_away: GameSettings.toggle_phone()
		_acts(check, farm, &"install_spool")
		var out: String = "" if hud.put_away and str(hud._log_lines).contains("No silk spool") else "No answer to a spool key with no spool: %s" % [hud._log_lines]
		GameState.optical_silk_spools = spools
		return out)


func test_spool_key_gives_the_true_reason() -> String:
	return await _own(_spool_key_gives_the_true_reason)


## In both scenes: the stock is only called empty when it is, and a host that says no and one that
## does not answer are told apart.
func _spool_key_gives_the_true_reason() -> String:
	var no: Callable = func(_action: StringName, _arguments: Array) -> Variant: return false
	var silent: Callable = func(_action: StringName, _arguments: Array) -> Variant: return null
	var kept: Dictionary = {}
	for what: String in ["optical_silk_spools", "_spool_species", "_spool_damaged", "relay_slotted", "slotted_spool_species", "slotted_spool_damaged", "slotted_spool_fade_pct"]:
		var now: Variant = GameState.get(what)
		kept[what] = now.duplicate() if now is Array else now
	var problem: String = ""
	for path: String in [SceneSwitcher.FARM_SCENE, SceneSwitcher.TUNNELS_SCENE]:
		# What it is, the spools held, silk in the relay, the host, the words.
		for case: Array in [
			["none held", 0, false, no, "No silk spool to install."],
			["none better", 1, true, no, "Your spools are no better than the one in the relay."],
			["host refusal", 1, false, no, "The spool was not installed."],
			["missing reply", 1, false, silent, FarmCommands.MAYBE_DONE_TEXT],
			["missing reply, none held", 0, false, silent, FarmCommands.MAYBE_DONE_TEXT],
			["no link", 1, false, Callable(), "Not connected to the host."],
		]:
			var issue: String = Parity.new()._in_scene(path, func(scene: Node) -> String:
				GameState.optical_silk_spools = 0
				GameState._spool_species.clear()
				GameState._spool_damaged.clear()
				for i: int in case[1]: GameState._add_spool(&"")
				GameState.relay_slotted = case[2]
				GameState.slotted_spool_species = &""
				GameState.slotted_spool_damaged = false
				GameState.slotted_spool_fade_pct = 0.0
				FarmCommands.remote = case[3]
				scene._hud._log_lines.clear()
				scene._on_slot_spool_pressed()
				var said: String = str(scene._hud._log_lines)
				return "" if said.contains(case[4]) and scene._hud._log_lines.size() == 1 else "said " + said)
			if issue != "": problem = "Spool key, %s, %s: %s" % [path.get_file(), case[0], issue]
	for what: String in kept:
		GameState.set(what, kept[what])
	return problem


func test_guest_can_button_and_key_retry_at_the_new_price() -> String:
	return await _own(_guest_can_prices)


func _guest_can_prices() -> String:
	var held: Dictionary = {"local_player_id": GameState.local_player_id, "credits": GameState.credits, "phone_unread_log": GameState.phone_unread_log}
	for field: String in ["rover_transforms", "rover_fuel", "rover_cans", "fuel_in_hand", "_fuel_kind_day", "player_places", "_phone_unread"]:
		held[field] = GameState.get(field).duplicate()
	var gs: Farm = Farm.new()
	gs.build_registry()
	gs.set_world_seed(7)
	var host: Commands = Commands.new()
	host.state = gs
	var who: String = "player_2"
	var rid: String = gs.ensure_player_rover(who)
	var bay := Transform3D(Basis.IDENTITY, RoverAutopilot.stop_position("bram_bay"))
	gs.rover_transforms[rid] = bay
	gs.rover_fuel[rid] = 0.0
	gs.rover_cans[rid] = 0.0
	var check: Parity = Parity.new()
	var problem: String = check._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
		GameState.local_player_id = who
		GameState.player_places[who] = [ZonePresence.FARM, 0]
		GameState.rover_transforms[rid] = bay
		GameState.rover_fuel[rid] = 0.0
		GameState.rover_cans[rid] = 0.0
		GameState.fuel_in_hand.erase(who)
		GameState._fuel_kind_day.erase(who)
		CoopWalkers.out.erase(who)
		CoopWalkers.riding.erase(who)
		CoopWalkers.in_zone.erase(who)
		FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
			check._asked.append([action, args.duplicate()])
			FarmCommands.guest = false
			var answer: Variant = host.execute(who, action, args)
			FarmCommands.guest = true
			return answer
		if not farm._hud.put_away: GameSettings.toggle_phone()
		for via: String in ["button", "key"]:
			for shown: int in [0, 30]:
				var issue: String = _can_price_change(farm, check, gs, via, shown)
				if issue != "": return issue
		# A failed pour has no bearing on a visible buy offer.
		var hud: FieldPhoneHUD = farm._hud
		GameState.credits = 0
		farm._refresh_bram()
		hud.reveal(&"can")
		GameState.credits = 100
		check._asked.clear()
		hud._log_lines.clear()
		farm._use_fuel_can(false, {"action": &"pour_fuel", "args": [rid]})
		if check._asked != [[&"pour_fuel", [rid]]] or hud._log_lines.is_empty() or not "FREE" in hud._fuel_can_button.text:
			return "A refused pour must log its reason and leave the can offer alone."
		hud._check_credits(100)
		if not "30 CR" in hud._fuel_can_button.text:
			return "A visible can must follow the balance."
		hud.hide_bram()
		GameState.credits = 0
		hud._check_credits(0)
		if not hud._fuel_can_button.visible or not "30 CR" in hud._fuel_can_button.text or hud.fuel_can_offer() != 0:
			return "A hidden row must stay untouched and supply no stale price."
		return "")
	host.free()
	gs.free()
	for field: String in held:
		GameState.set(field, held[field])
	return problem


func _can_price_change(farm: Node, check: Parity, gs: Farm, via: String, shown: int) -> String:
	var who: String = GameState.local_player_id
	var hud: FieldPhoneHUD = farm._hud
	var button: Button = hud._fuel_can_button
	var press: Callable = func() -> void:
		if via == "button": button.pressed.emit()
		else: farm._unhandled_input(check._press(&"fuel_can"))
	gs.fuel_in_hand.clear()
	gs._fuel_kind_day.clear()
	gs.credits = shown
	GameState.credits = shown
	farm._refresh_bram()
	var label: String = "FREE" if shown == 0 else "30 CR"
	if not hud.reveal(&"can") or not button.is_visible_in_tree() or not label in button.text:
		return "%s must show %s before buying, got %s." % [via, label, button.text]
	# The balance changed on both farms before the button was redrawn.
	var balance: int = 100 if shown == 0 else 0
	gs.credits = balance
	GameState.credits = balance
	var price: int = 30 if shown == 0 else 0
	var next_label: String = "30 CR" if price == 30 else "FREE"
	check._asked.clear()
	hud._log_lines.clear()
	press.call()
	if check._asked != [[&"buy_fuel_can", [shown]]] or gs.credits != balance or gs.fuel_can_in_hand(who) != 0.0 or gs._fuel_kind_day.has(who):
		return "%s must send %s and leave the sale untouched, got %s." % [via, label, check._asked]
	if not str(hud._log_lines).contains("Ask again"):
		return "%s did not show the host's price refusal, got %s." % [via, hud._log_lines]
	if hud.put_away or not button.is_visible_in_tree() or not next_label in button.text:
		return "%s must offer %s after refusal, got %s." % [via, next_label, button.text]
	check._asked.clear()
	press.call()
	if check._asked != [[&"buy_fuel_can", [price]]] or not hud.put_away:
		return "%s must retry once at %s and close, got %s." % [via, next_label, check._asked]
	var liters: float = RoverFuel.CAN_L if price > 0 else RoverFuel.KIND_CAN_L
	var stamp: int = -1 if price > 0 else GameClock.get_day_index()
	if gs.credits != balance - price or gs.fuel_can_in_hand(who) != liters or gs._fuel_kind_day.get(who, -1) != stamp:
		return "%s retry at %s gave the wrong balance, can or kindness day." % [via, next_label]
	return ""


func test_keys_need_a_real_row() -> String:
	return await _own(_keys_need_a_real_row)


func _keys_need_a_real_row() -> String:
	var check: Parity = Parity.new()
	return check._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
		var hud: FieldPhoneHUD = farm._hud
		GameState.tier1_unlocked = true
		var ore: int = GameState.crystal_ore
		var credits: int = GameState.credits
		var me: String = GameState.local_player_id
		var places: Dictionary = GameState.player_places.duplicate(true)
		var parked: Dictionary = GameState.rover_transforms.duplicate()
		var hand: Dictionary = GameState.fuel_in_hand.duplicate()
		var problem: String = ""
		farm._rover.global_position = RoverAutopilot.stop_position("bram_bay")
		farm._bram_bay.rover_inside = true
		GameState.crystal_ore = 0
		GameState.credits = 0
		farm._refresh_bram()
		hud.show_wheel_service("Due", true)
		if not hud.put_away: GameSettings.toggle_phone()
		# 1. A row that cannot be pressed does not take the phone out.
		if hud.reveal(&"trade") or hud.reveal(&"buy", 0) or not hud.put_away:
			problem = "A shut row took the phone out."
		# 2. A row that is not on screen (no spool button, no fuel can) does not either.
		hud._fuel_can_button.hide()
		hud._slot_spool_button.hide()
		if hud.reveal(&"can") or hud.reveal(&"spool") or hud.reveal(&"job", 3):
			problem = "A hidden row took the phone out."
		# 3. An open panel keeps the key.
		GameState.crystal_ore = 99
		farm._refresh_bram()
		var panel := Control.new()
		panel.add_to_group(QuestsUI.MODAL_GROUP)
		hud.add_child(panel)
		if hud.reveal(&"trade") or not hud.put_away: problem = "The key got through an open panel."
		panel.free()
		# 4. The open row does bring it out, and a second press then acts.
		if not hud.reveal(&"trade") or hud.put_away: problem = "An open row did not bring the phone out."
		if not hud.put_away: GameSettings.toggle_phone()
		GameState.credits = 99999
		hud.show_fuel_can()
		hud.set_relay(false, false, "1", true)
		var open: Array[Dictionary] = []
		for i: int in 3:
			open.append({"text": "Offer %d" % i, "disabled": false})
		GameState.job_board.clear()
		for i: int in 3:
			GameState.job_board.append(GameState._job_templates()[0].duplicate(true))
		hud.show_jobs([], open, "")
		var buy: Callable = func(asked_now: Array) -> bool: return asked_now.any(func(one: Array) -> bool: return one[0] == &"buy_fuel_can")
		farm._unhandled_input(check._press(&"fuel_can"))
		if hud.put_away or not check._asked.is_empty(): problem = "The fuel can key did not only show the row."
		check._asked.clear()
		# A refusal, or no answer at all, keeps the offer up so the player can try again.
		check._reply = "Walk to Bram's bay."
		farm._unhandled_input(check._press(&"fuel_can"))
		if not buy.call(check._asked) or hud.put_away: problem = "A refused can closed the phone: %s" % [check._asked]
		check._reply = null
		farm._unhandled_input(check._press(&"fuel_can"))
		if hud.put_away: problem = "A can with no answer closed the phone."
		check._asked.clear()
		check._reply = ""
		farm._unhandled_input(check._press(&"fuel_can"))
		if not buy.call(check._asked) or not hud.put_away: problem = "Fuel can did not buy and close: %s" % [check._asked]
		check._reply = null
		# 5. On foot, or riding, the farm keeps its own refusal: the key does not bring the phone out
		# and it still gives its command or its words.
		# The can is Bram's to sell to whoever is really at his bay: a walker standing there, or a
		# passenger whose driver parked there. The player's own rover is far away in both.
		var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
		var far: Vector3 = bay + Vector3(200, 0, 0)
		farm._rover.global_position = far
		GameState.player_places[me] = [ZonePresence.FARM, 0]
		GameState.fuel_in_hand.erase(me)
		for who: String in ["on foot", "riding"]:
			for at: Vector3 in [far + Vector3(0, 0, 50), bay]:
				if who == "riding":
					CoopWalkers.riding[me] = "rover_other"
					GameState.rover_transforms["rover_other"] = Transform3D(Basis.IDENTITY, at)
				else:
					CoopWalkers.out[me] = [at.x, at.y, at.z, 0.0, 0.0]
				var plan: StringName = GameState.fuel_can_plan(me).get("action", &"")
				if plan != (&"buy_fuel_can" if at == bay else &""): problem = "%s at %s: the can key plans '%s'." % [who, at, plan]
			if not hud.put_away: GameSettings.toggle_phone()
			if not hud._fuel_can_button.visible: problem = "Test setup: no fuel can row."
			check._asked.clear()
			farm._unhandled_input(check._press(&"fuel_can"))
			if check._asked != [[&"buy_fuel_can", [30]]] or not hud.put_away:
				problem = "%s: the can key asked %s, phone away %s." % [who, check._asked, hud.put_away]
			for action: StringName in [&"install_spool", &"accept_job_1", &"fuel_can", &"wheel_service"]:
				if not hud.put_away: GameSettings.toggle_phone()
				if not _acts(check, farm, action): problem = "%s: %s gave no command and no words." % [who, action]
				if not hud.put_away: problem = "%s: %s took the phone out." % [who, action]
			farm._unhandled_input(check._press(&"interact"))
			if hud.put_away == farm._stall.visible: problem = who + ": Phone did not follow the stall."
			if farm._stall.visible != (who == "on foot"): problem = who + ": wrong stall access."
			farm._stall.close()
			CoopWalkers.riding.erase(me)
			CoopWalkers.out.erase(me)
		GameState.player_places = places
		GameState.rover_transforms = parked
		GameState.fuel_in_hand = hand
		GameState.crystal_ore = ore
		GameState.credits = credits
		return problem)


func test_tunnels_keys_on_foot() -> String:
	return await _own(_tunnels_keys_on_foot)


func _tunnels_keys_on_foot() -> String:
	var check: Parity = Parity.new()
	return check._in_scene(SceneSwitcher.TUNNELS_SCENE, func(zone: Node) -> String:
		var hud: FieldPhoneHUD = zone._hud
		var me: String = GameState.local_player_id
		var problem: String = ""
		# With the rover on the farm nobody here is driving: the phone has no job rows, and the key says so.
		zone._try_accept_job(0)
		if hud.takes_jobs() or not check._asked.is_empty() or not str(hud._log_lines).contains(FieldPhoneHUD.BOARD_ONLY):
			problem = "Tunnels: a job was taken with no rover here."
		hud.set_driving(true)
		GameState.job_board.clear()
		for i: int in 3:
			GameState.job_board.append(GameState._job_templates()[0].duplicate(true))
		var open: Array[Dictionary] = []
		for i: int in 3:
			open.append({"text": "Offer %d" % i, "disabled": false})
		hud.show_jobs([], open, "")
		hud.set_relay(false, false, "1", true)
		# Seated: the first press shows the row, the second takes the job or installs the spool.
		for action: StringName in [&"accept_job_1", &"install_spool"]:
			if not hud.put_away: GameSettings.toggle_phone()
			check._asked.clear()
			zone._unhandled_input(check._press(action))
			if hud.put_away or not check._asked.is_empty(): problem = "Tunnels: %s must only show the row first." % action
			zone._unhandled_input(check._press(action))
			var want: StringName = &"accept_job" if action == &"accept_job_1" else &"slot_spool_into_relay"
			if not check._asked.any(func(one: Array) -> bool: return one[0] == want):
				problem = "Tunnels: the second %s press did not ask: %s" % [action, check._asked]
		# On foot in the zone: no key takes the phone out and each gives the refusal.
		CoopWalkers.in_zone[me] = { "zone": ZoneDepth.ZONE, "depth": 0, "pose": [0.0, 0.0, 0.0, 0.0, 0.0] }
		if not CoopWalkers.is_in_zone(me) or not zone._on_foot(): problem = "Test setup: not on foot in the zone."
		for action: StringName in [&"accept_job_1", &"install_spool"]:
			if not hud.put_away: GameSettings.toggle_phone()
			hud._log_lines.clear()
			check._asked.clear()
			zone._unhandled_input(check._press(action))
			if not hud.put_away: problem = "Tunnels: on foot %s took the phone out." % action
			if not check._asked.is_empty() or not str(hud._log_lines).contains(CoopWalkers.REFUSAL):
				problem = "Tunnels: on foot %s gave %s, %s." % [action, check._asked, hud._log_lines]
		return problem)


func test_strip_keeps_warnings_and_jobs() -> String:
	return await _own(_strip_keeps_warnings_and_jobs)


func _strip_keeps_warnings_and_jobs() -> String:
	if not GameSettings.put_away(): GameSettings.toggle_phone()
	var hud: FieldPhoneHUD = Phone.instantiate()
	tree.root.add_child(hud)
	var problem: String = ""
	hud.set_uplink(false, 0.0, 0.0)
	if not hud.strip.priority.text.contains("Link"): problem = "Link blocked hidden."
	hud.set_uplink(true, 1.0, 0.0)
	if hud.strip.priority.text.contains("Link"): problem = "Link warning stayed."
	hud.set_glitch("Steering pulls left")
	if not hud.strip.priority.text.contains("pulls left"): problem = "Glitch hidden."
	hud.set_glitch("")
	if hud.strip.priority.text.contains("pulls"): problem = "Glitch stayed."
	hud._status_color = FieldPhoneHUD.COLOR_WARN
	hud._refresh_strip()
	if not hud.strip.priority.text.contains("Steering"): problem = "Near-limit steering hidden."
	hud._status_color = FieldPhoneHUD.COLOR_OK
	hud._refresh_strip()
	var shut: Array[Dictionary] = [{"text":"Offer", "disabled":true}]
	hud.show_jobs([], shut, "")
	if hud.strip.offers.contains("Jobs"): problem = "Jobs hinted with every offer shut."
	hud.strip.clear()
	hud.show_jobs(PackedStringArray(["Fix a gauge", "Other"]), shut, "")
	if not hud.strip.body.text.contains("Fix a gauge") or not hud.strip.body.text.contains("2 jobs") or not hud.strip.body.visible: problem = "Active jobs hidden."
	hud.show_jobs([], [{"text":"Offer", "disabled":false}], "")
	if not hud.strip.offers.contains("Jobs"): problem = "Open job not hinted."
	hud.free()
	return problem


func test_strip_renders_job_and_warnings() -> String:
	return await _own(_strip_renders_job_and_warnings)


## A long pin yields to the warning, and an accepted job still gets its preview.
func _strip_renders_job_and_warnings() -> String:
	if not GameSettings.put_away(): GameSettings.toggle_phone()
	var hud: FieldPhoneHUD = Phone.instantiate()
	tree.root.add_child(hud)
	hud.set_battery(0.01)
	hud.set_fuel(0.1)
	hud.set_drift(1, DriftingSensor.Band.OUT_OF_TOLERANCE)
	hud.set_storm_badge("STORM TODAY")
	hud.set_uplink(false, 0.0, 0.0)
	hud.set_glitch("Steering pulls left")
	hud._pinned_label.text = "A long step with many words in it. ".repeat(12)
	hud._pinned_label.show()
	hud.show_jobs([], [], "")  # the first look at the board is silent
	hud.strip.clear()
	hud.show_jobs(PackedStringArray(["Fix a gauge", "Other"]), [], "")
	await tree.process_frame
	await tree.process_frame
	var strip: Node = hud.strip
	var face: Rect2 = strip.face.get_global_rect()
	var problem: String = ""
	if not strip.body.is_visible_in_tree() or strip.body.get_visible_line_count() < 1 or not face.grow(1).encloses(strip.body.get_global_rect()):
		problem = "The taken job is not on the case."
	if strip.priority.get_visible_line_count() > 1: problem = "The priority took more than one line."
	if strip.priority.get_line_count() != 1 or strip.priority.text != "6 warnings: Steering pulls left":
		problem = "Warnings were not one line and a count: %s" % strip.priority.text
	hud.free()
	return problem


func test_counts_stay_on_the_strip() -> String:
	return await _own(_counts_stay_on_the_strip)


## The longest real job and the longest real warning cut off their own ends, never the count.
func _counts_stay_on_the_strip() -> String:
	if not GameSettings.put_away(): GameSettings.toggle_phone()
	var job: String = ""
	for template: Dictionary in GameState._job_templates():
		var one: Dictionary = template.duplicate(true)
		one.merge({"job_id": "J-1234", "due_day": 1234, "pay": 1234}, true)
		var line: String = GameState.active_job_text(one)
		if line.length() > job.length(): job = line
	var hud: FieldPhoneHUD = Phone.instantiate()
	tree.root.add_child(hud)
	hud.set_battery(0.01)
	hud.set_glitch("WARNING: left and right are about to swap. The steering encoder is due. " + "A step ".repeat(20))
	hud.show_jobs([], [], "")  # the first look at the board is silent
	hud.strip.clear()
	hud.show_jobs(PackedStringArray([job, "Other", "Third"]), [], "")
	var problem: String = ""
	var scale: float = tree.root.content_scale_factor
	for factor: float in GameSettings.TEXT_SIZES:
		tree.root.content_scale_factor = factor
		for size: Vector2i in [Wide.TALL, Vector2i(1920, 1080), Wide.WIDE]:
			var issue: String = await Wide.new()._shaped(size, func() -> String:
				await Wide.new()._frames()
				if hud.strip.body.get_line_count() < 2 or hud.strip.priority.get_line_count() < 3: return "Test setup: the lines are too short to be cut."
				if not _drawn(hud.strip, hud.strip.body, "3 jobs: "): return "The job count is cut off."
				if not _drawn(hud.strip, hud.strip.priority, "2 warnings: "): return "The warning count is cut off."
				return "")
			if issue != "": problem = "At %s, %s: %s" % [factor, size, issue]
	tree.root.content_scale_factor = scale
	hud.free()
	return problem


func test_warnings_come_by_urgency() -> String:
	return await _own(_warnings_come_by_urgency)


## Clearing the first warning brings up the next most urgent one.
func _warnings_come_by_urgency() -> String:
	if not GameSettings.put_away(): GameSettings.toggle_phone()
	var hud: FieldPhoneHUD = Phone.instantiate()
	tree.root.add_child(hud)
	hud.set_storm_badge(StormForecast.BADGE_TOMORROW)
	hud.set_fuel(0.1)
	hud.set_battery(0.01)
	hud.set_uplink(false, 0.0, 0.0)
	hud.set_drift(1, DriftingSensor.Band.OUT_OF_TOLERANCE)
	hud.set_glitch("L = R")
	var seen: PackedStringArray = []
	for clear: Callable in [hud.set_glitch.bind(""), hud.set_drift.bind(0, DriftingSensor.Band.IN_BAND),
			hud.set_uplink.bind(true, 1.0, 0.0), hud.set_battery.bind(1.0), hud.set_fuel.bind(30.0), hud.set_storm_badge.bind("")]:
		seen.append(hud.strip.priority.text.get_slice(": ", 1) if hud.strip.priority.text.contains(": ") else hud.strip.priority.text)
		clear.call()
	var want: PackedStringArray = ["L = R", "Steering out of tolerance", "Link blocked", "Low battery", "Low fuel", PlayerText.glue(StormForecast.BADGE_TOMORROW)]
	var problem: String = "" if seen == want else "Warnings came as %s" % [seen]
	hud.set_storm_badge(StormForecast.BADGE_TODAY)
	hud.set_battery(0.01)
	if not hud.strip.priority.text.contains("Low battery"): problem = "Storm today came before a low battery."
	# With reduced effects the glitch line stands all day: it waits behind what is wrong now.
	GameSettings.set_reduced_effects(true)
	hud.set_storm_badge("")
	hud.set_glitch(SteerGlitch.line("Steering encoder", SteerGlitch.Phase.WAITING, true))
	if hud.strip.priority.text != "2 warnings: Low battery": problem = "A standing line hid a low battery: %s" % hud.strip.priority.text
	hud.set_battery(1.0)
	if not hud.strip.priority.text.contains("is due"): problem = "The standing line was lost: %s" % hud.strip.priority.text
	hud.free()
	return problem


func test_replayed_lines_are_not_new() -> String:
	return await _own(_replayed_lines_are_not_new)


func _replayed_lines_are_not_new() -> String:
	if not GameSettings.put_away(): GameSettings.toggle_phone()
	GameSettings.set_phone_card("log", false)
	var hud: FieldPhoneHUD = Phone.instantiate()
	tree.root.add_child(hud)
	var problem: String = ""
	hud.replay_log(PackedStringArray(["JOB NOT ACCEPTED: stop first.", "AUDIT DAY: coming"]))
	if not hud._attention.is_stopped() or hud.strip.is_processing(): problem = "Replay raised attention."
	hud.push_log("Plain chat")
	if not hud._attention.is_stopped(): problem = "Plain chat raised attention."
	# A live notice with the log card off: the log comes up for a while, with the phone out.
	GameSettings.toggle_phone()
	hud.push_log("AUDIT DAY: today")
	if hud._attention.is_stopped(): problem = "A live urgent notice did not raise attention."
	if not hud._log_scroll.is_visible_in_tree(): problem = "The log did not come up for the notice."
	hud._attention.stop()
	hud._attention.timeout.emit()
	hud.free()
	return problem


func test_slips_rules() -> String:
	return await _own(_slips_rules)


func _slips_rules() -> String:
	if not GameSettings.put_away(): GameSettings.toggle_phone()
	var hud: FieldPhoneHUD = Phone.instantiate()
	tree.root.add_child(hud)
	var problem: String = ""
	GameSettings.set_phone_card("log", false)
	# "On foot." is a status line, not a refusal.
	hud.push_log("On foot. Lin gets back in the rover.")
	for i: int in 6:
		hud.push_log("Chat %d" % i)
	if hud.strip._lines.any(func(item: Dictionary) -> bool: return item.text.begins_with("On foot")):
		problem = "A status line was kept as a refusal."
	# The same line again renews its time.
	hud.strip.clear()
	hud.strip.post("Same words", false)
	hud.strip._process(4.0)
	hud.strip.post("Same words", false)
	hud.strip._process(4.0)
	if not hud.strip.body.visible or hud.strip.body.text != "Same words" or hud.strip.unread != 1:
		problem = "A repeat did not renew the slip."
	# Both refusals stay ahead of the chat.
	hud.strip.clear()
	hud.push_log("Stop one.", true)
	hud.push_log("Stop two.", true)
	hud.push_log("Plain chat")
	if hud.strip.body.text == "Plain chat" or hud.strip.unread != 3 or not hud.strip._lines[1].urgent:
		problem = "Plain chat pushed out a refusal."
	# A loaded farm clears slips and attention.
	if hud._attention.is_stopped(): problem = "Test setup: attention never started."
	GameState.farm_loaded.emit()
	if hud.strip.body.visible or not hud.strip._lines.is_empty() or not hud._attention.is_stopped():
		problem = "Old slips survived a load."
	hud.free()
	return problem


func test_prompt_keeps_clear_of_slips() -> String:
	return await _own(_prompt_keeps_clear_of_slips)


func _prompt_keeps_clear_of_slips() -> String:
	if not GameSettings.put_away(): GameSettings.toggle_phone()
	var hud: FieldPhoneHUD = Phone.instantiate()
	tree.root.add_child(hud)
	await tree.process_frame
	GameSettings.set_reduced_effects(false)
	var bare: Rect2 = hud.strip.corner_rect()
	hud.push_log("A long refusal that makes a slip.", true)
	var problem: String = ""
	if hud.strip._growth == null or hud.strip.size.y != bare.size.y: problem = "No gradual growth."
	await tree.create_timer(0.25).timeout
	var with_slip: Rect2 = hud.strip.corner_rect()
	if with_slip.end.y <= bare.end.y: problem = "The corner ignores slips."
	var prompt := VerbPrompt.new()
	tree.root.add_child(prompt)
	prompt.limit = Vector2(1280, 720)
	prompt.corner = with_slip
	prompt.point_at(with_slip.get_center(), "Open")
	if Rect2(prompt.position, prompt.size).intersects(with_slip): problem = "The prompt sits on a slip."
	# Where there is no room under the case, it goes beside it, not off the screen.
	prompt.corner = Rect2(900, 0, 360, 690)
	prompt.point_at(Vector2(1000, 300), "Open")
	var box := Rect2(prompt.position, prompt.size)
	if box.intersects(prompt.corner) or box.position.x < 0.0: problem = "The prompt had no clear place."
	prompt.free()
	hud.free()
	return problem


func test_hud_connections_end_with_it() -> String:
	return await _own(_hud_connections_end_with_it)


func _hud_connections_end_with_it() -> String:
	var bus: Object = GameSettings.bus()
	var before: Array[int] = [bus.phone_changed.get_connections().size(), bus.cards_changed.get_connections().size(), GameClock.day_started.get_connections().size(), GameState.farm_loaded.get_connections().size()]
	var hud: FieldPhoneHUD = Phone.instantiate()
	tree.root.add_child(hud)
	hud.free()
	var after: Array[int] = [bus.phone_changed.get_connections().size(), bus.cards_changed.get_connections().size(), GameClock.day_started.get_connections().size(), GameState.farm_loaded.get_connections().size()]
	if before != after: return "A freed phone left connections: %s then %s" % [before, after]
	bus.phone_changed.emit()
	bus.cards_changed.emit()
	GameState.farm_loaded.emit()
	return ""
