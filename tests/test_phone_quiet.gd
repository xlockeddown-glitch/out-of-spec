extends RefCounted
## The farm tells the phone its battery, its fuel and the tanks' webbing many times a second. Hearing
## the same thing again must not rebuild, restyle or lay out anything.

const Cards: GDScript = preload("res://tests/test_phone_cards.gd")
const TIMES: int = 100
const SPIDER: String = "cobalt_sentinel"
const OTHER: String = "terracotta_knee"


class CountingPhone extends FieldPhoneHUD:
	var laid_out: int = 0

	func _show_readings() -> void:
		laid_out += 1
		super()


## `body` gets a phone that counts, with the settings, tanks and tags put back afterwards.
func _phone(body: Callable) -> String:
	return await Cards.new()._own(func() -> String:
		var tanks: Dictionary = GameState.enclosures
		var tags: Array[String] = GameState.tagged_instruments
		var gauge: DriftingSensor = GameState.get_sensor(GameState.FUEL_GAUGE_ID)
		var due: int = gauge.cal_due_day
		GameState.enclosures = {}
		GameState.tagged_instruments = []
		gauge.cal_due_day = GameClock.get_day_index() + 10
		var scene: FieldPhoneHUD = preload("res://ui/field_phone_hud.tscn").instantiate()
		# The original script creates these before _ready attaches them to the scene.
		for loose: Node in [scene._attention, scene._shortcuts, scene._readings]:
			loose.free()
		scene.set_script(CountingPhone)
		(Engine.get_main_loop() as SceneTree).root.add_child(scene)
		var out: String = body.call(scene as CountingPhone)
		scene.free()
		GameState.enclosures = tanks
		GameState.tagged_instruments = tags
		gauge.cal_due_day = due
		return out)


## How often `signal_name` of `from` comes while `body` runs.
func _count(from: Object, signal_name: StringName, body: Callable) -> int:
	var heard: Array[int] = [0]
	var hear: Callable = func() -> void: heard[0] += 1
	from.connect(signal_name, hear)
	body.call()
	from.disconnect(signal_name, hear)
	return heard[0]


func _tank(progress: float) -> Dictionary:
	return {"molt_progress": progress, "molt_stage": int(GameState.MoltStage.PRE_MOLT), "exuvia_until_day": 0}


func test_a_tank_row_is_kept_and_only_its_words_change() -> String:
	return await _phone(func(phone: CountingPhone) -> String:
		GameState.enclosures[SPIDER] = _tank(0.10)
		GameState.enclosures_changed.emit()
		var box: Node = phone._extra_tanks_box
		if box.get_child_count() != 1:
			return "One tank gave %d rows." % box.get_child_count()
		var row := box.get_child(0) as Label
		for i: int in TIMES:
			GameState.enclosures[SPIDER]["molt_progress"] = 0.10 + 0.005 * i
			GameState.enclosures_changed.emit()
			if box.get_child_count() != 1 or box.get_child(0) != row:
				return "The tank's row was built again on call %d." % (i + 1)
		if row.text != PlayerText.glue(GameState.enclosure_text(SPIDER)) or not "60" in row.text:
			return "The row fell behind: '%s'." % row.text
		GameState.enclosures[OTHER] = _tank(0.50)
		GameState.enclosures_changed.emit()
		if box.get_child_count() != 2 or box.get_child(0) != row or (box.get_child(1) as Label).text != PlayerText.glue(GameState.enclosure_text(OTHER)):
			return "A second tank must get a row of its own."
		GameState.enclosures.erase(SPIDER)
		GameState.enclosures_changed.emit()
		if box.get_child_count() != 1 or (box.get_child(0) as Label).text != PlayerText.glue(GameState.enclosure_text(OTHER)):
			return "With the first tank gone, only the second belongs on the card."
		GameState.enclosures.clear()
		GameState.enclosures_changed.emit()
		return "" if box.get_child_count() == 0 else "No tanks must give no rows.")


func test_the_same_battery_and_fuel_lay_out_nothing() -> String:
	return await _phone(func(phone: CountingPhone) -> String:
		GameState.get_sensor(GameState.FUEL_GAUGE_ID).cal_due_day = GameClock.get_day_index() - 1
		phone.set_battery(0.0)
		phone.set_fuel(3.0)
		if not phone._battery_label.text.ends_with("  EMPTY") or not phone._fuel_label.text.ends_with(" ?"):
			return "The rows must say EMPTY and ?: '%s', '%s'." % [phone._battery_label.text, phone._fuel_label.text]
		var before: int = phone.laid_out
		var again: Callable = func() -> void:
			for i: int in TIMES:
				phone.set_battery(0.0)
				phone.set_fuel(3.0)
		var shaped: int = _count(phone._battery_label, &"minimum_size_changed", again) + _count(phone._fuel_label, &"minimum_size_changed", again)
		if shaped != 0:
			return "The same rows were shaped %d times." % shaped
		return "" if phone.laid_out == before else "The cards were laid out %d times for nothing." % (phone.laid_out - before))


func test_no_reading_restyles_and_moves_nothing() -> String:
	return await _phone(func(phone: CountingPhone) -> String:
		phone.set_battery_away()
		phone.set_fuel_away()
		var before: int = phone.laid_out
		var away: Callable = func() -> void:
			for i: int in TIMES:
				phone.set_battery_away()
				phone.set_fuel_away()
		var styled: int = _count(phone._battery_label, &"theme_changed", away) + _count(phone._fuel_label, &"theme_changed", away)
		if styled != 0 or phone.laid_out != before:
			return "Rows with no reading were restyled %d times and laid out %d times." % [styled, phone.laid_out - before]
		GameState.tagged_instruments.append(GameState.FUEL_GAUGE_ID)
		phone.set_battery(1.0)
		phone.set_fuel(3.0)
		if not phone._fuel_label.visible or phone._fuel_label.text != "FUEL  --":
			return "A tagged gauge keeps its row with no number."
		before = phone.laid_out
		var blinks: int = _count(phone._fuel_label, &"visibility_changed", func() -> void:
			for i: int in TIMES: phone.set_fuel(3.0))
		return "" if blinks == 0 and phone.laid_out == before else "A tagged gauge's row went away and came back %d times." % blinks)


func test_the_cards_still_follow() -> String:
	return await _phone(func(phone: CountingPhone) -> String:
		phone.set_driving(true)
		phone.set_battery(1.0)
		phone.set_fuel(30.0)
		phone.set_speed(1.0)
		if not (phone._battery_label.visible and phone._fuel_label.visible and phone._speed_label.visible and phone._telemetry_card.visible):
			return "A rover being driven shows all three rows."
		var ok: Color = phone._battery_label.get_theme_color(&"font_color")
		GameSettings.set_phone_card("power", false)
		phone.set_battery(1.0)
		phone.set_fuel(30.0)
		if phone._battery_label.visible or phone._fuel_label.visible:
			return "With the power card off, good readings stay away."
		phone.set_battery(0.0)
		if not phone._battery_label.visible or phone._battery_label.get_theme_color(&"font_color") == ok:
			return "An empty battery must come out in its own color."
		phone.set_rover_away()
		if phone._battery_label.visible or phone._fuel_label.visible or phone._speed_label.is_visible_in_tree():
			return "With no rover here there is nothing to read."
		phone.set_driving(true)
		phone.set_battery(0.0)
		phone.set_speed(1.0)
		if not phone._battery_label.visible or not phone._speed_label.visible:
			return "The rover's rows must come back with it."
		# What has no signal to the phone is looked at again within a quarter of a second.
		var before: int = phone.laid_out
		for i: int in 60:
			phone._process(1.0 / 60.0)
		var looked: int = phone.laid_out - before
		return "" if looked >= 3 and looked <= 5 else "The cards were looked at %d times in a second." % looked)
