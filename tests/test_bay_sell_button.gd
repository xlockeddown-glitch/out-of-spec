extends RefCounted
## Slice 1071-D: one clear SELL button at the top of Bram's bay on the phone.

const State := preload("res://tests/test_planboard_kestrel_ui.gd")
const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(844, 390)]
const DEVICES: Array[String] = ["mouse", "touch", "keyboard", "controller", "sell key"]

var _root: Window = (Engine.get_main_loop() as SceneTree).root
var _who: String = GameState.local_player_id
var _pages: RefCounted = preload("res://tests/test_phone_pages.gd").new()
var _sent: Array[StringName] = []


func _wait(frames: int = 6) -> void:
	await _pages._wait(frames)


func _crop(id: String = "dust_turnip") -> Dictionary:
	return {"crop_id": id, "in_spec": true}


## The real farm on a screen of `size`, the rover parked in Bram's bay and the phone out.
func _in_bay(size: Vector2i, body: Callable) -> String:
	var kept: Array = [_root.size, _root.content_scale_size, Input.emulate_mouse_from_touch, RoverController.input_blocked,
		CoopWalkers.out.duplicate(true), CoopWalkers.riding.duplicate(true), Controls.last_device]
	# The game's own one is not there in a test run; on a phone-sized screen it enlarges the phone.
	var zoom: PhoneZoom = null
	if _root.find_children("*", "CanvasLayer", true, false).all(func(it: Node) -> bool: return not it is PhoneZoom):
		zoom = PhoneZoom.new()
		_root.add_child(zoom)
	var problem: String = await _pages._own(func() -> String:
		return await State.new()._with_state(func() -> String:
			_root.size = size
			_root.content_scale_size = GameSettings.units_for(size)
			Input.emulate_mouse_from_touch = true
			CoopWalkers.out.clear()
			CoopWalkers.riding.clear()
			GameState.player_places[_who] = [ZonePresence.FARM, 0]
			GameState.harvest_bin.assign([_crop()])
			var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
			_root.add_child(farm)
			await _wait()
			CoopWalkers.out.clear()
			var rover: Node3D = farm.get(&"_rover")
			rover.global_position = BramBay.pose().origin + Vector3.UP * 0.6
			GameState.rover_transforms[GameState.rover_for(_who)] = rover.global_transform
			farm.get(&"_bram_bay").set(&"rover_inside", true)
			await farm.call(&"_on_rover_entered_bay")
			await _wait(20)
			FarmCommands.answered.connect(_record)
			var hud: FieldPhoneHUD = farm.get(&"_hud")
			var out: Variant = await body.call(hud)
			FarmCommands.answered.disconnect(_record)
			_root.remove_child(farm)
			farm.free()
			return out if out is String else "The check stopped early."))
	if zoom != null:
		zoom.free()
	_root.size = kept[0]
	_root.content_scale_size = kept[1]
	Input.emulate_mouse_from_touch = kept[2]
	RoverController.input_blocked = kept[3]
	CoopWalkers.out = kept[4]
	CoopWalkers.riding = kept[5]
	Controls.last_device = kept[6]
	return problem


func _record(action: StringName, _arguments: Array, _answer: Variant) -> void:
	_sent.append(action)


func _plain(text: String) -> String:
	return text.replace(PlayerText.NO_BREAK_SPACE, " ")


func _sell(hud: FieldPhoneHUD) -> Button:
	return hud.find_child("SellButton", true, false) as Button


func _event(button: Button, device: String, down: bool) -> void:
	var center: Vector2 = button.get_global_transform_with_canvas() * (button.size / 2.0)
	match device:
		"mouse":
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = center
			click.pressed = down
			_root.push_input(click, true)
		"touch":
			var tap := InputEventScreenTouch.new()
			tap.position = _root.get_stretch_transform() * center
			tap.pressed = down
			Input.parse_input_event(tap)
			Input.flush_buffered_events()
		"keyboard", "sell key":
			var key := InputEventKey.new()
			key.keycode = KEY_ENTER if device == "keyboard" else KEY_L
			key.physical_keycode = key.keycode
			key.pressed = down
			_root.push_input(key, true)
		"controller":
			var pad := InputEventJoypadButton.new()
			pad.button_index = JOY_BUTTON_A
			pad.pressed = down
			_root.push_input(pad, true)


## Presses the button as `device` does. Keys and pad first walk to it from BACK.
func _use(hud: FieldPhoneHUD, button: Button, device: String) -> String:
	if device in ["keyboard", "controller"]:
		hud.enter_keys()
		if _root.gui_get_focus_owner() != hud._bay_back_button:
			return "The keys must start on BACK, not on a key that sells."
		hud._move_stop(1)
		if _root.gui_get_focus_owner() != button:
			return "One step down from BACK must reach the SELL button by %s." % device
	_event(button, device, true)
	await _wait(2)
	_event(button, device, false)
	await _wait(8)
	hud.leave_keys()
	return ""


func test_it_is_at_the_top_and_says_what_it_sells_for_how_much() -> String:
	for size: Vector2i in SIZES:
		var problem: String = await _in_bay(size, func(hud: FieldPhoneHUD) -> String:
			var button: Button = _sell(hud)
			if button == null or not button.is_visible_in_tree():
				return "There is no SELL button in Bram's bay."
			GameState.harvest_bin.assign([_crop(), _crop("lensberry"), _crop(), {"gift_id": "egg"}])
			GameState.crops_changed.emit()
			await _wait()
			var total: String = SP811.integer(GameState.harvest_bin_value(_who))
			if button.disabled or not button.text.begins_with("SELL TO LIN FOR %s CR" % total):
				return "It must give the price of the lot, %s CR: %s" % [total, button.text]
			if not _plain(button.text).ends_with("\n2 × Dust Turnip, 1 × Lensberry, 1 × Egg"):
				return "It must name the goods: %s" % button.text
			var at: Rect2 = button.get_global_rect()
			for other: Node in hud._bram_panel.find_children("*", "Button", true, false):
				if (other as Button).is_visible_in_tree() and (other as Button).get_global_rect().position.y < at.end.y:
					return "'%s' must be below the SELL button." % (other as Button).text
			var window: Rect2 = hud._page_scroll.get_global_rect().grow(1.0)
			if not window.encloses(at):
				return "It must be in view as the bay opens: %s in %s." % [at, window]
			var on_screen: float = button.get_global_transform_with_canvas().get_scale().y * button.size.y * _root.get_stretch_transform().get_scale().y
			if on_screen < 47.5:
				return "It is %s pixels high, and a finger needs 48." % on_screen
			for other: Button in [hud._trade_button, hud._wheels_button]:
				if button.size.y <= other.size.y or button.get_theme_font_size(&"font_size") <= other.get_theme_font_size(&"font_size"):
					return "It must be larger than '%s'." % other.text
			return "")
		if problem != "":
			return "%s: %s" % [size, problem]
	return ""


func test_each_way_of_pressing_sells_the_bin_once_for_the_same_pay() -> String:
	for size: Vector2i in [SIZES[1], SIZES[2]]:
		var problem: String = await _in_bay(size, func(hud: FieldPhoneHUD) -> String:
			var button: Button = _sell(hud)
			if button == null:
				return "There is no SELL button in Bram's bay."
			for device: String in DEVICES:
				GameState.harvest_bin.assign([_crop(), _crop("lensberry")])
				GameState.crops_changed.emit()
				await _wait()
				var pays: int = GameState.harvest_bin_value(_who)
				var had: int = GameState.credits
				var xp: int = GameState.skill_xp("agronomy", _who)
				_sent.clear()
				var trouble: String = await _use(hud, button, device)
				if trouble != "":
					return trouble
				if _sent.count(&"sell_harvest_to_lin") != 1 or not GameState.harvest_bin.is_empty():
					return "By %s the bin must be sold once, not %s." % [device, _sent]
				if GameState.credits - had != pays or GameState.skill_xp("agronomy", _who) <= xp:
					return "By %s the sale pays %d CR and farming XP, not %d CR." % [device, pays, GameState.credits - had]
				if not button.disabled or not button.text.begins_with("NOTHING TO SELL"):
					return "After the sale by %s the button must say that nothing is left: %s" % [device, button.text]
			return "")
		if problem != "":
			return "%s: %s" % [size, problem]
	return ""


func test_an_empty_bin_says_so_and_does_nothing() -> String:
	return await _in_bay(SIZES[2], func(hud: FieldPhoneHUD) -> String:
		var button: Button = _sell(hud)
		if button == null:
			return "There is no SELL button in Bram's bay."
		GameState.harvest_bin.clear()
		GameState.crops_changed.emit()
		await _wait()
		if button.get_theme_color(&"font_disabled_color").a < 1.0:
			return "The words on the shut button must stay easy to read."
		if not button.disabled or button.text != "NOTHING TO SELL\nYour bin is empty. Harvest a ripe crop and bring it here.":
			return "It must say plainly that the bin is empty: " + button.text
		_sent.clear()
		var messages: int = GameState.phone_log.size()
		for device: String in DEVICES.slice(0, 4):
			var trouble: String = await _use(hud, button, device)
			if trouble != "":
				return trouble
		return "" if _sent.is_empty() and GameState.phone_log.size() == messages else "A press must do nothing: %s" % [_sent])


func test_out_of_the_seat_it_says_what_to_do_first() -> String:
	return await _in_bay(SIZES[1], func(hud: FieldPhoneHUD) -> String:
		var button: Button = _sell(hud)
		if button == null:
			return "There is no SELL button in Bram's bay."
		for seat: Array in [[CoopWalkers.out, "Get in the rover first."], [CoopWalkers.riding, CoopWalkers.RIDING_REFUSAL]]:
			seat[0][_who] = "rover_9"
			button.call(&"refresh")
			var said: String = button.text
			var shut: bool = button.disabled
			seat[0].erase(_who)
			if not shut or not said.ends_with("\n" + str(seat[1])):
				return "It must be shut and say '%s': %s" % [seat[1], said]
		button.call(&"refresh")
		return "" if not button.disabled and button.text.begins_with("SELL TO LIN") else "Back in the seat it sells again: " + button.text)


func test_a_full_bin_keeps_the_button_short() -> String:
	return await State.new()._with_state(func() -> String:
		GameState.harvest_bin.assign([_crop(), _crop("lensberry"), _crop("bubble_pods"), _crop("biscuit_reed"), _crop("biscuit_reed"), {"gift_id": "egg"}])
		var said: String = _plain(SellKey.goods())
		return "" if said == "1 × Dust Turnip, 1 × Lensberry, 1 × Bubble Pods and 3 more" else said)
