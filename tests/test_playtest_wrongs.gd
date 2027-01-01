extends RefCounted
## Wrongs from playtest round 3: the shuttle terminal's focus, and words that named the wrong
## key or left something out.

const Trips: GDScript = preload("res://tests/test_shuttle_ui_rows.gd")


# --- The shuttle terminal -------------------------------------------------------------------

func test_focus_leaves_a_long_haul_that_goes_grey() -> String:
	var trips: RefCounted = Trips.new()
	var held: Dictionary = trips._globals()
	GameState.lab_gates_kept.append("expedition_permit")
	GameClock.elapsed_days = trips._open_haul_day(Shuttle.BELT)
	var ui: ShuttleUI = trips._open_panel()
	var book: Button = trips._book_button(ui, Shuttle.BELT)
	var lit: bool = not book.disabled
	book.grab_focus()
	GameState.credits = 0
	ui._refresh()
	var moved: bool = book.disabled and ui._close_button.has_focus()
	trips._close_panel(ui)
	trips._put_back(held)
	if not lit:
		return "Setup: the long haul should be bookable."
	return "" if moved else "The focus should leave the grey long-haul button for Close."


# --- Words ----------------------------------------------------------------------------------

func test_build_mode_names_the_player_s_own_repair_key() -> String:
	var farm: GDScript = preload("res://scripts/main_farm.gd")
	var device: Controls.Device = Controls.last_device
	var pad: Variant = Controls.pad_present_override
	var events: Array[InputEvent] = InputMap.action_get_events(&"build_remove")
	Controls.last_device = Controls.Device.KEY
	Controls.pad_present_override = false
	Controls.reset_shown()
	var said: Array[String] = [farm._repair_words()]
	var other := InputEventKey.new()
	other.keycode = KEY_F
	InputMap.action_erase_events(&"build_remove")
	said.append(farm._repair_words())
	InputMap.action_add_event(&"build_remove", other)
	said.append(farm._repair_words())
	Controls.last_device = Controls.Device.PAD
	Controls.pad_present_override = true
	Controls.reset_shown()
	said.append(farm._repair_words())
	InputMap.action_erase_events(&"build_remove")
	for event: InputEvent in events:
		InputMap.action_add_event(&"build_remove", event)
	Controls.last_device = device
	Controls.pad_present_override = pad
	Controls.reset_shown()
	var menu_way: String = "To repair: %s, then REPAIR STRUCTURE"
	var with_keys: String = menu_way % OS.get_keycode_string(KEY_F2)
	return "" if said == ["Shift+Backspace repairs", with_keys, "Shift+F repairs", menu_way % ActionsMenuUI.CHORD_TEXT] else "Default, no key, F and a pad: %s." % [said]


func test_the_thermometer_s_tag_names_the_spider_it_stops() -> String:
	# test_vent_spider.gd shows that the tag stops the cup; this is what the player reads first.
	return "" if TagOut.STOPS["terrarium_thermometer"].contains("No Thermal-Vent spider can be caught.") else "The tag's words leave the cup out."
