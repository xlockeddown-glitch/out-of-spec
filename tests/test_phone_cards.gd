extends RefCounted

const Phone: PackedScene = preload("res://ui/field_phone_hud.tscn")
const Page: GDScript = preload("res://scripts/ui/phone_cards.gd")
const Photo: GDScript = preload("res://tests/test_photo_mode.gd")
var tree: SceneTree = Engine.get_main_loop() as SceneTree
var _kept_path: String


## Settings go to a file of this test's own and the player's file is never touched.
func _own(body: Callable) -> String:
	_kept_path = GameSettings.path
	GameSettings.path = "user://test_phone_cards_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	GameSettings._config().set_value("phone", "put_away", false)
	var blocked: bool = RoverController.input_blocked
	var out: String = await body.call()
	RoverController.input_blocked = blocked
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = _kept_path
	GameSettings.reset()
	return out


func _stick(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_Y
	event.axis_value = value
	tree.root.push_input(event)


func _page() -> Page:
	var page: Page = Page.new()
	tree.root.add_child(page)
	return page




func _every_card_off_and_broken_settings() -> String:
	GameSettings._config().set_value("phone", "power", 0)
	GameSettings._config().set_value("phone", "unknown", false)
	if not GameSettings.phone_card("power") or not GameSettings.phone_card("unknown"):
		return "Bad settings must use defaults."
	for id: String in GameSettings.PHONE_CARDS:
		GameSettings.set_phone_card(id, false)
	GameSettings.reset()
	var hud: FieldPhoneHUD = Phone.instantiate()
	tree.root.add_child(hud)
	var problem: String = ""
	hud.set_speed(1)
	hud.set_relay(false, false, "1", false)
	hud.set_battery(1)
	hud.set_fuel(30)
	hud.set_storm_badge("")
	hud.push_log("A chat")
	hud.show_jobs([], [], "No jobs")
	# Slice 822: the MAP shortcut also follows its "map" phone card setting.
	for row: Control in [hud._pinned_label, hud._battery_label, hud._fuel_label, hud._drift_card, hud._speed_label, hud._spool_label, hud._comms_page, hud._jobs_scroll, hud._message, hud._map_key, hud._weather_label]:
		if row.is_visible_in_tree(): problem = "Still showing " + row.name
	hud.set_battery(0)
	hud.set_fuel(0)
	hud.set_storm_badge("STORM TODAY")
	hud.set_drift(1, DriftingSensor.Band.OUT_OF_TOLERANCE)
	hud.set_relay(false, false, "1", true)
	hud.show_jobs([], [{"text":"Check", "disabled":false}], "")
	hud.push_log("Stop first.", true)
	for row: Control in [hud._clock_label, hud._credits_label, hud._storm_badge_label, hud._battery_label, hud._fuel_label, hud._drift_card, hud._slot_spool_button, hud._page_scroll]:
		if not row.is_visible_in_tree(): problem = "Lost " + row.name
	hud.set_page(FieldPhoneHUD.Page.TASKS, false)
	if problem == "" and not hud._jobs_scroll.is_visible_in_tree(): problem = "Lost " + hud._jobs_scroll.name
	hud.set_page(FieldPhoneHUD.Page.COMMS, false)
	if problem == "" and not hud._comms_list.is_visible_in_tree(): problem = "Lost " + hud._comms_list.name
	hud.set_page(FieldPhoneHUD.Page.DRIVE, false)
	GameSettings.reset_phone_cards()
	if not hud._speed_label.visible or not GameSettings.phone_card("messages") or not GameSettings.phone_card("map"): problem = "Reset failed."
	hud.free()
	return problem


func _shortcuts_ring_and_menu() -> String:
	return await Photo.new()._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
		var hud: FieldPhoneHUD = farm._hud
		GameState.letters.append({"day":1, "who":"Lin", "text":"Hello.", "owner":""})
		GameState.letters_changed.emit()
		if not hud._message.text.contains("Hello."): return "Missing letter."
		hud._phone_key.pressed.emit()
		var page: Page = tree.get_first_node_in_group(&"phone_page")
		if page == null or not RoverController.input_blocked: return "Shortcut failed."
		var first: Control = tree.root.gui_get_focus_owner()
		tree.root.push_input(Photo.new()._action(&"phone_toggle"))
		if hud.put_away: return "Farm heard Home."
		if tree.root.gui_get_focus_owner() != first: return "Focus moved."
		tree.root.push_input(Photo.new()._action(&"ui_down"))
		tree.root.push_input(Photo.new()._action(&"ui_accept"))
		if GameSettings.phone_card("power"): return "A did not switch the card."
		page.reset.pressed.emit()
		tree.root.push_input(Photo.new()._action(&"ui_cancel"))
		await tree.process_frame
		if is_instance_valid(page) or not GameSettings.phone_card("power"): return "Reset or close failed."
		var menu: ActionsMenuUI = Photo.new()._menu(farm)
		menu.open()
		menu.buttons()[2].pressed.emit()
		page = tree.get_first_node_in_group(&"phone_page")
		if page == null: return "Actions did not open PHONE."
		page.free()
		hud._messages_key.pressed.emit()
		var messages: MessagesUI = tree.get_first_node_in_group(MessagesUI.GROUP)
		if messages == null: return "Missing MESSAGES."
		messages.free()
		hud._map_key.pressed.emit()
		var farm_map: FarmMapUI = tree.get_first_node_in_group(FarmMapUI.GROUP)
		if farm_map == null: return "Missing MAP."
		farm_map.free()
		return "")


func _pause_settings_and_esc() -> String:
	var pause := PauseUI.new()
	tree.root.add_child(pause)
	pause.open()
	var phone := pause._rows.find_child("Phone", true, false) as Button
	phone.grab_focus()
	phone.pressed.emit()
	await tree.process_frame
	var page: Page = tree.get_first_node_in_group(&"phone_page")
	var problem: String = ""
	if page == null or not page.stops[0].has_focus(): problem = "Settings must open PHONE while paused."
	var esc := InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	tree.root.push_input(esc)
	await tree.process_frame
	if is_instance_valid(page) or not pause.visible or not phone.has_focus(): problem = "Esc must return to settings."
	pause.close()
	pause.free()
	return problem


func test_every_card_off_and_broken_settings() -> String:
	return await _own(_every_card_off_and_broken_settings)

func test_shortcuts_ring_and_menu() -> String:
	return await _own(_shortcuts_ring_and_menu)

func test_pause_settings_and_esc() -> String:
	return await _own(_pause_settings_and_esc)


func test_stick_steps_once_per_push() -> String:
	return await _own(_stick_steps_once_per_push)


func _stick_steps_once_per_push() -> String:
	var page: Page = _page()
	var problem: String = ""
	var at: Callable = func() -> int: return page.stops.find(tree.root.gui_get_focus_owner())
	var start: int = at.call()
	# Pushed in the same frame as opening: a weak lean is not a push.
	for lean: float in [0.2, 0.4, 0.55]:
		_stick(lean)
	if at.call() != start: problem = "A weak lean moved the ring."
	_stick(0.7)
	if at.call() != start + 1: problem = "A real push did not move once."
	_stick(0.8)
	_stick(1.0)
	if at.call() != start + 1: problem = "A held stick repeated."
	_stick(0.1)
	_stick(0.7)
	if at.call() != start + 2: problem = "A second push did not move."
	_stick(0.1)
	_stick(-0.7)
	if at.call() != start + 1: problem = "Up did not step back."
	page.free()
	return problem


func test_close_once_and_hand_back() -> String:
	return await _own(_close_once_and_hand_back)


func _close_once_and_hand_back() -> String:
	var problem: String = ""
	RoverController.input_blocked = false
	var page: Page = _page()
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_B
	pad.pressed = true
	tree.root.push_input(pad)
	if tree.get_first_node_in_group(&"phone_page") != null: problem = "B left the page in its group."
	# Cancel and the CLOSE key in one frame close it once.
	var again: Page = _page()
	tree.root.push_input(Photo.new()._action(&"ui_cancel"))
	again.stops.back().pressed.emit()
	tree.root.push_input(Photo.new()._action(&"ui_accept"))
	await tree.process_frame
	await tree.process_frame
	if is_instance_valid(page) or is_instance_valid(again): problem = "A page stayed."
	if RoverController.input_blocked: problem = "The rover stayed blocked."
	# Something else holding the rover when this closes keeps its say.
	RoverController.input_blocked = true
	var held: Page = _page()
	RoverController.input_blocked = false
	held.free()
	if RoverController.input_blocked: problem = "Closing re-blocked the rover."
	return problem


func test_close_follows_the_pause_underneath() -> String:
	return await _own(_close_follows_the_pause_underneath)


## A pause open under the page needs the block only while others are connected, and that can
## change while the page is open. Closing the page leaves what the pause needs now.
func _close_follows_the_pause_underneath() -> String:
	var problem: String = ""
	var kept_players: Array[String] = CoopSession.players.duplicate()
	var kept_guest: bool = CoopSession._accepted
	var kept_paused: bool = tree.paused
	CoopSession._accepted = false
	for joins: bool in [true, false]:
		CoopSession.players.assign(["player_1"] if joins else ["player_1", "player_2"])
		var pause := PauseUI.new()
		pause.saver = func() -> String: return ""
		tree.root.add_child(pause)
		pause.open()
		var page: Page = _page()
		CoopSession.players.assign(["player_1", "player_2"] if joins else ["player_1"])
		pause._on_players_changed()
		page.free()
		if RoverController.input_blocked != joins:
			problem = "After %s, closing the page left input_blocked=%s." % ["a join" if joins else "a leave", RoverController.input_blocked]
		pause.close()
		pause.free()
		tree.paused = kept_paused
	CoopSession.players.assign(kept_players)
	CoopSession._accepted = kept_guest
	return problem
