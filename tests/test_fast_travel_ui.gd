extends RefCounted
## Headless click and input tests for FastTravelUI (scripts/ui/fast_travel_ui.gd).

const ZONE_TUBES: String = "lava_tubes"
const ZONE_AQUIFER: String = "flooded_aquifer"
const ZONE_MINE: String = "colony_mine"
const ZONE_POLAR: String = "polar_caps"


class _Gate:
	extends RefCounted
	signal replied(answer: Variant)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _snap() -> Dictionary:
	return {
		"zones_unlocked": GameState.zones_unlocked.duplicate(),
		"lab_xp": GameState.lab_xp,
		"lab_gates_kept": GameState.lab_gates_kept.duplicate(),
		"player_places": GameState.player_places.duplicate(true),
		"rover_zone": GameState.rover_zone,
		"rover_depth": GameState.rover_depth,
		"rover_lent": GameState.rover_lent,
		"rover_lent_from": GameState.rover_lent_from,
		"rover_epoch": GameState.rover_epoch,
		"rover_transforms": GameState.rover_transforms.duplicate(true),
		"trip_players": GameState._trip_players.duplicate(true),
		"console_arrivals": GameState._console_arrivals.duplicate(true),
		"in_transit": GameState._in_transit.duplicate(true),
		"credits": GameState.credits,
		"lab_sitter": GameState.lab_sitter.duplicate(true),
		"one_use_held": GameState.one_use_held.duplicate(true),
		"phone_log": GameState.phone_log.duplicate(),
		"phone_count": GameState.phone_count,
		"action_counts": GameState.action_counts.duplicate(true),
		"elapsed_days": GameClock.elapsed_days,
		"pending": FastTravel.pending,
		"guest": FarmCommands.guest,
		"remote": FarmCommands.remote,
		"waiting": FarmCommands._waiting,
		"drivers": CoopRovers._drivers.duplicate(true),
		"walkers_out": CoopWalkers.out.duplicate(true),
		"walkers_riding": CoopWalkers.riding.duplicate(true),
		"outside": SceneSwitcher.outside,
		"busy": SceneSwitcher._busy,
		"airlock_pending": SceneSwitcher._airlock_pending,
	}


## The parts of GameState a refused command must leave alone.
func _state_key() -> Array:
	return [GameState.credits, GameState.lab_sitter.duplicate(true), GameState.one_use_held.duplicate(true), GameState.rover_zone,
		GameState.rover_depth, GameState.rover_lent, GameState.rover_epoch, GameState.player_places.duplicate(true),
		GameState.phone_count, GameState.phone_log.duplicate()]


func _restore(held: Dictionary) -> void:
	if _tree().current_scene != null:
		_tree().unload_current_scene()
	GameState.zones_unlocked.assign(held["zones_unlocked"])
	GameState.lab_xp = int(held["lab_xp"])
	GameState.lab_gates_kept.assign(held["lab_gates_kept"])
	GameState.player_places = held["player_places"]
	GameState.rover_zone = str(held["rover_zone"])
	GameState.rover_depth = int(held["rover_depth"])
	GameState.rover_lent = bool(held["rover_lent"])
	GameState.rover_lent_from = str(held["rover_lent_from"])
	GameState.rover_epoch = int(held["rover_epoch"])
	GameState.rover_transforms = held["rover_transforms"]
	GameState._trip_players = held["trip_players"]
	GameState._console_arrivals = held["console_arrivals"]
	GameState._in_transit = held["in_transit"]
	GameState.credits = int(held["credits"])
	GameState.lab_sitter = held["lab_sitter"]
	GameState.one_use_held = held["one_use_held"]
	GameState.phone_log.assign(held["phone_log"])
	GameState.phone_count = int(held["phone_count"])
	GameState.action_counts = held["action_counts"]
	GameClock.elapsed_days = float(held["elapsed_days"])
	FastTravel.pending = bool(held["pending"])
	FarmCommands.guest = bool(held["guest"])
	FarmCommands.remote = held["remote"]
	FarmCommands._waiting = bool(held["waiting"])
	CoopRovers._drivers = held["drivers"]
	CoopWalkers.out = held["walkers_out"]
	CoopWalkers.riding = held["walkers_riding"]
	SceneSwitcher.outside = str(held["outside"])
	SceneSwitcher._busy = bool(held["busy"])
	SceneSwitcher._airlock_pending = bool(held["airlock_pending"])
	ZoneDepth.set_local(0, {})


func _setup_dome_day(unlocked: Array[String], level: int = 5) -> void:
	var me: String = GameState.local_player_id
	GameState.zones_unlocked.assign(unlocked)
	GameState.lab_xp = GameState.xp_for_level(level)
	GameState.player_places[me] = [ZonePresence.DOME, 0]
	GameState.rover_zone = ""
	GameState.rover_depth = 0
	GameState.rover_lent = false
	GameState.rover_lent_from = ""
	GameState._trip_players.clear()
	GameState._console_arrivals.clear()
	GameState._in_transit.clear()
	GameState.lab_sitter = {}
	GameState.one_use_held = {}
	GameState.credits = 500
	GameClock.elapsed_days = TunnelRecall.at_hour(1, 12.0)
	FastTravel.pending = false
	FarmCommands.guest = false
	FarmCommands.remote = Callable()
	FarmCommands._waiting = false
	CoopRovers._drivers.clear()
	CoopWalkers.out.clear()
	CoopWalkers.riding.clear()
	SceneSwitcher._busy = false
	SceneSwitcher._airlock_pending = false


func _open_ui() -> FastTravelUI:
	var ui := FastTravelUI.new()
	_tree().root.add_child(ui)
	ui.open()
	return ui


func _free_ui(ui: FastTravelUI) -> void:
	if is_instance_valid(ui):
		if ui.get_parent() != null:
			ui.get_parent().remove_child(ui)
		ui.free()


func _row_names(ui: FastTravelUI) -> Array[String]:
	var names: Array[String] = []
	for child: Node in ui._rows.get_children():
		if child is HBoxContainer and not child.is_queued_for_deletion():
			for sub: Node in child.get_children():
				if sub is Label:
					names.append((sub as Label).text)
	return names


func _go_button(ui: FastTravelUI, zone_name: String) -> Button:
	for child: Node in ui._rows.get_children():
		if child is HBoxContainer and not child.is_queued_for_deletion():
			var label_match: bool = false
			var btn: Button = null
			for sub: Node in child.get_children():
				if sub is Label and (sub as Label).text == zone_name:
					label_match = true
				elif sub is Button:
					btn = sub as Button
			if label_match:
				return btn
	return null


func _all_texts(node: Node) -> Array[String]:
	var out: Array[String] = []
	if node is Label:
		out.append((node as Label).text)
	elif node is Button:
		out.append((node as Button).text)
	for child: Node in node.get_children():
		if not child.is_queued_for_deletion():
			out.append_array(_all_texts(child))
	return out


func _press_esc() -> void:
	var ev := InputEventAction.new()
	ev.action = &"ui_cancel"
	ev.pressed = true
	_tree().root.push_input(ev)


func test_starts_hidden_in_modal_group_and_blocked_by_other_modal() -> String:
	var held: Dictionary = _snap()
	_setup_dome_day([ZONE_TUBES])
	var problems: Array[String] = []
	var ui := FastTravelUI.new()
	_tree().root.add_child(ui)
	if ui.visible:
		problems.append("FastTravelUI should start hidden")
	if not ui.is_in_group(QuestsUI.MODAL_GROUP):
		problems.append("FastTravelUI should join MODAL_GROUP")
	var blocker := Control.new()
	blocker.add_to_group(QuestsUI.MODAL_GROUP)
	blocker.show()
	_tree().root.add_child(blocker)
	ui.open()
	if ui.visible:
		problems.append("open() should not open while another modal panel is visible")
	blocker.get_parent().remove_child(blocker)
	blocker.free()
	ui.open()
	if not ui.visible or not ui._close_button.has_focus():
		problems.append("open() should show the panel and focus the close button")
	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)


func test_open_close_button_esc_and_focus_restore() -> String:
	var held: Dictionary = _snap()
	_setup_dome_day([ZONE_TUBES])
	var problems: Array[String] = []
	var prior := Button.new()
	prior.focus_mode = Control.FOCUS_ALL
	_tree().root.add_child(prior)
	prior.grab_focus()
	var ui := _open_ui()
	if not ui._close_button.has_focus() or ui._status.text != "":
		problems.append("open() should focus close button and clear status")
	ui._status.text = "stale"
	ui._close_button.pressed.emit()
	if ui.visible or not prior.has_focus():
		problems.append("Close button should hide panel and restore focus")
	ui.open()
	if ui._status.text != "":
		problems.append("Reopening should clear stale status text")
	_press_esc()
	if ui.visible or not prior.has_focus():
		problems.append("Esc (ui_cancel) should hide panel and restore focus")
	_press_esc()
	if ui.visible:
		problems.append("Esc while hidden should keep panel hidden")
	prior.get_parent().remove_child(prior)
	prior.free()
	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)


func test_lists_real_destinations_and_player_facing_text() -> String:
	var held: Dictionary = _snap()
	_setup_dome_day([], 5)
	var problems: Array[String] = []
	var ui := _open_ui()
	if not _row_names(ui).is_empty():
		problems.append("Empty zones_unlocked should have no destination rows: %s" % [_row_names(ui)])
	var texts_empty: Array[String] = _all_texts(ui)
	if not texts_empty.has(FastTravel.text("none")):
		problems.append("Empty state should show '%s'" % FastTravel.text("none"))
	_free_ui(ui)

	_setup_dome_day([ZONE_POLAR, ZONE_TUBES, ZONE_AQUIFER, Shuttle.PHOBOS], 5)
	ui = _open_ui()
	var expected_names: Array[String] = ["Lava Tubes", "Flooded Aquifer", "Polar caps"]
	if _row_names(ui) != expected_names:
		problems.append("Expected table-ordered playable destinations %s, got %s" % [expected_names, _row_names(ui)])
	for name: String in expected_names:
		var btn: Button = _go_button(ui, name)
		if btn == null or btn.text != FastTravel.text("go") or btn.disabled:
			problems.append("Destination '%s' should have an enabled Go button" % name)
	var all_text: String = "\n".join(_all_texts(ui))
	for forbidden: String in [ZONE_TUBES, ZONE_AQUIFER, ZONE_POLAR, "phobos", "ui_cancel", "fast_travel", "book_lab_sitter", "cancel_lab_sitter", "one_use_sitter"]:
		if forbidden in all_text:
			problems.append("Internal key '%s' leaked into player-facing text" % forbidden)
	if not ui._close_button.text.contains("Esc"):
		problems.append("Close button should name Esc: %s" % ui._close_button.text)
	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)


func test_travel_direct_destination_updates_state_and_scene() -> String:
	var held: Dictionary = _snap()
	_setup_dome_day([ZONE_TUBES], 5)
	var me: String = GameState.local_player_id
	var epoch_before: int = GameState.rover_epoch
	var ui := _open_ui()
	var go: Button = _go_button(ui, "Lava Tubes")
	var problems: Array[String] = []
	if go == null:
		problems.append("Missing Lava Tubes Go button")
	else:
		go.pressed.emit()
		await SceneSwitcher.scene_swapped
		if ui.visible or FastTravel.pending:
			problems.append("Direct travel should close UI and clear pending")
		if GameState.rover_zone != ZONE_TUBES or GameState.rover_lent or GameState.rover_depth != 0:
			problems.append("Field rover not started in lava_tubes: zone=%s lent=%s depth=%d" % [GameState.rover_zone, GameState.rover_lent, GameState.rover_depth])
		if GameState.rover_epoch != epoch_before + 1:
			problems.append("Starting field rover should bump rover_epoch")
		if GameState.place_of(me) != ZONE_TUBES:
			problems.append("Player place should be lava_tubes, got %s" % GameState.place_of(me))
		if SceneSwitcher.outside != SceneSwitcher.TUNNELS_SCENE:
			problems.append("SceneSwitcher.outside should be %s, got %s" % [SceneSwitcher.TUNNELS_SCENE, SceneSwitcher.outside])
		if _tree().current_scene == null or _tree().current_scene.scene_file_path != SceneSwitcher.TUNNELS_SCENE:
			problems.append("Current scene should be %s" % SceneSwitcher.TUNNELS_SCENE)
	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)


func test_travel_soft_gated_destination_warns_then_goes() -> String:
	var held: Dictionary = _snap()
	_setup_dome_day([ZONE_TUBES, ZONE_AQUIFER], 5)  # aquifer band starts at 8
	var me: String = GameState.local_player_id
	var ui := _open_ui()
	var go: Button = _go_button(ui, "Flooded Aquifer")
	var problems: Array[String] = []
	if go == null:
		problems.append("Missing Flooded Aquifer Go button")
	else:
		go.pressed.emit()
		var expected_warn: String = "%s %s" % [ZoneData.warning_text(&"flooded_aquifer", 5), FastTravel.text("warn_again")]
		if not ui.visible or ui._status.text != expected_warn:
			problems.append("First press under band should warn: '%s'" % ui._status.text)
		if GameState.rover_zone != "" or GameState.place_of(me) != ZonePresence.DOME:
			problems.append("Warning press must not change GameState")
		go.pressed.emit()
		await SceneSwitcher.scene_swapped
		if ui.visible or GameState.rover_zone != ZONE_AQUIFER or GameState.place_of(me) != ZONE_AQUIFER:
			problems.append("Second press should travel to flooded_aquifer: zone=%s place=%s" % [GameState.rover_zone, GameState.place_of(me)])
		if _tree().current_scene == null or _tree().current_scene.scene_file_path != SceneSwitcher.AQUIFER_SCENE:
			problems.append("Current scene should be %s" % SceneSwitcher.AQUIFER_SCENE)
	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)


func test_travel_repark_field_rover_updates_depth_and_scene() -> String:
	var held: Dictionary = _snap()
	_setup_dome_day([ZONE_MINE], 12)
	var me: String = GameState.local_player_id
	GameState.rover_zone = ZONE_MINE
	GameState.rover_depth = 1
	GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Vector3(0.0, -20.0, 0.0))
	var epoch_before: int = GameState.rover_epoch
	var ui := _open_ui()
	var go: Button = _go_button(ui, "Abandoned Colony Mine")
	var problems: Array[String] = []
	if go == null:
		problems.append("Missing Abandoned Colony Mine Go button")
	else:
		go.pressed.emit()
		await SceneSwitcher.scene_swapped
		if GameState.rover_zone != ZONE_MINE or GameState.rover_depth != 0 or GameState.rover_epoch != epoch_before + 1:
			problems.append("Re-park should reset depth to 0 and bump epoch: depth=%d epoch=%d" % [GameState.rover_depth, GameState.rover_epoch])
		if GameState.place_of(me) != ZONE_MINE or _tree().current_scene == null or _tree().current_scene.scene_file_path != SceneSwitcher.MINE_SCENE:
			problems.append("Player and scene should move to colony_mine")
	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)


func test_all_travel_refusals_leave_gamestate_unchanged() -> String:
	var held: Dictionary = _snap()
	var me: String = GameState.local_player_id
	var problems: Array[String] = []

	# 1. Away from the dome (on farm).
	_setup_dome_day([ZONE_TUBES, ZONE_AQUIFER], 10)
	GameState.player_places[me] = [ZonePresence.FARM, 0]
	var ui := _open_ui()
	var before: Array = _state_key()
	_go_button(ui, "Lava Tubes").pressed.emit()
	if ui._status.text != FastTravel.text("console_in_dome") or _state_key() != before or GameState.place_of(me) != ZonePresence.FARM:
		problems.append("Farm refusal failed: '%s'" % ui._status.text)

	# 2. Closed hours (03:00), even when under band (warning skipped during closed hours).
	ui._status.text = ""
	GameState.player_places[me] = [ZonePresence.DOME, 0]
	GameState.lab_xp = GameState.xp_for_level(1)
	GameClock.elapsed_days = TunnelRecall.at_hour(1, 3.0)
	before = _state_key()
	_go_button(ui, "Lava Tubes").pressed.emit()
	if ui._status.text != TunnelRecall.text("closed_text") or _state_key() != before or GameState.place_of(me) != ZonePresence.DOME:
		problems.append("Closed-hours refusal failed: '%s'" % ui._status.text)

	# 3. Another zone's field rover is out.
	ui._status.text = ""
	GameClock.elapsed_days = TunnelRecall.at_hour(1, 12.0)
	GameState.lab_xp = GameState.xp_for_level(10)
	GameState.rover_zone = ZONE_TUBES
	before = _state_key()
	_go_button(ui, "Flooded Aquifer").pressed.emit()
	if ui._status.text != FastTravel.text("field_rover_out") or _state_key() != before or GameState.rover_zone != ZONE_TUBES or GameState.place_of(me) != ZonePresence.DOME:
		problems.append("Other-zone field rover refusal failed: '%s'" % ui._status.text)

	# 4. Someone driving the rover during RE_PARK.
	ui._status.text = ""
	GameState.rover_depth = 1
	CoopRovers._drivers[GameState.TUNNEL_ROVER] = ["player_2", 1 << 60]
	before = _state_key()
	_go_button(ui, "Lava Tubes").pressed.emit()
	if ui._status.text != FastTravel.text("someone_driving") or _state_key() != before or GameState.rover_depth != 1 or GameState.place_of(me) != ZonePresence.DOME:
		problems.append("Someone-driving refusal failed: '%s'" % ui._status.text)
	CoopRovers._drivers.clear()
	GameState.rover_zone = ""
	GameState.rover_depth = 0

	# 5. Zone locked/removed while panel is open.
	ui._status.text = ""
	GameState.zones_unlocked.erase(ZONE_TUBES)
	before = _state_key()
	_go_button(ui, "Lava Tubes").pressed.emit()
	if ui._status.text != FastTravel.text("no_zone") or _state_key() != before:
		problems.append("Locked-zone refusal failed: '%s'" % ui._status.text)
	GameState.zones_unlocked.append(ZONE_TUBES)

	# 6. On foot.
	ui._status.text = ""
	CoopWalkers.stand(me, Vector3.ZERO)
	before = _state_key()
	_go_button(ui, "Lava Tubes").pressed.emit()
	if ui._status.text != CoopWalkers.REFUSAL or _state_key() != before:
		problems.append("On-foot refusal failed: '%s'" % ui._status.text)
	CoopWalkers.out.erase(me)

	# 7. Away on a moon.
	ui._status.text = ""
	GameState.player_places[me] = [Shuttle.PHOBOS, 0]
	before = _state_key()
	_go_button(ui, "Lava Tubes").pressed.emit()
	if ui._status.text != FarmCommands.MOON_REFUSAL or _state_key() != before:
		problems.append("On-moon refusal failed: '%s'" % ui._status.text)
	GameState.player_places[me] = [ZonePresence.DOME, 0]

	# 8. Airlock pending ignores click.
	ui._status.text = ""
	SceneSwitcher._airlock_pending = true
	before = _state_key()
	_go_button(ui, "Lava Tubes").pressed.emit()
	if ui._status.text != "" or _state_key() != before:
		problems.append("Airlock-pending guard failed: '%s'" % ui._status.text)

	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)


func test_lab_sitter_book_days_reward_cancel_and_refusals() -> String:
	var held: Dictionary = _snap()
	_setup_dome_day([ZONE_TUBES], 5)
	GameState.give_one_use(GameState.ONE_USE_SITTER, GameState.FARM_HOLDER)
	GameState.credits = 50
	var ui := _open_ui()
	var problems: Array[String] = []

	if not ui._sitter_label.text.contains(LabSitter.text("free_text")):
		problems.append("1 day with reward should show free_text: '%s'" % ui._sitter_label.text)
	if not ui._cancel_button.disabled:
		problems.append("Cancel should be disabled when nothing is booked")

	# Pick 2 days: reward does not apply, 2 * 40 = 80 CR > 50 CR -> short refusal.
	ui._sitter_days.select(1)
	ui._sitter_days.item_selected.emit(1)
	if not ui._sitter_label.text.contains(SP811.integer(LabSitter.total_fee(2))):
		problems.append("2 days should show total fee 80: '%s'" % ui._sitter_label.text)
	ui._status.text = ""
	var before: Array = _state_key()
	ui._sitter_button.pressed.emit()
	var short_text: String = LabSitter.text("short") % [SP811.integer(LabSitter.total_fee(2)), SP811.integer(50)]
	if ui._status.text != short_text or _state_key() != before:
		problems.append("Short wallet must refuse 2-day booking with '%s': '%s', %d CR" % [short_text, ui._status.text, GameState.credits])

	# Away from dome refusal.
	ui._status.text = ""
	GameState.player_places[GameState.local_player_id] = [ZonePresence.FARM, 0]
	before = _state_key()
	ui._sitter_button.pressed.emit()
	if ui._status.text != LabSitter.text("console_in_dome") or _state_key() != before:
		problems.append("Away from dome must refuse sitter booking: '%s'" % ui._status.text)
	GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]

	# Day rolled over while panel open. Credits are enough, so only the stale-day guard can refuse.
	# BUG?: the button always sends the day it reads at press time (_sitter_day()), so it can
	# never send a stale day itself; the guard is reached only by a request made before the roll.
	ui._status.text = ""
	GameState.credits = 200
	var shown_day: int = ui._sitter_day()
	GameClock.elapsed_days += 1.0
	before = _state_key()
	var stale: String = GameState.book_lab_sitter(shown_day, 2)
	if stale != LabSitter.text("new_day") or _state_key() != before:
		problems.append("Stale day must refuse sitter booking with '%s': '%s'" % [LabSitter.text("new_day"), stale])
	GameClock.elapsed_days -= 1.0

	# Book 2 days with enough credits, then cancel.
	ui._status.text = "stale"
	ui._sitter_button.pressed.emit()
	if GameState.credits != 120 or LabSitter.day_count(GameState.lab_sitter) != 2:
		problems.append("2-day booking failed: %d CR, %s" % [GameState.credits, GameState.lab_sitter])
	if not ui._sitter_button.disabled or not ui._sitter_days.disabled or ui._cancel_button.disabled:
		problems.append("Booked state should disable book/days and enable cancel")
	if not ui._sitter_label.text.contains(LabSitter.text("cancel_hint")):
		problems.append("Booked future days should show cancel hint: '%s'" % ui._sitter_label.text)
	if ui._status.text != "":
		problems.append("A successful booking should clear the status: '%s'" % ui._status.text)

	ui._status.text = "stale"
	ui._cancel_button.pressed.emit()
	if not GameState.lab_sitter.is_empty() or GameState.credits != 200:
		problems.append("Cancel should clear booking and refund 80 CR: %d CR, %s" % [GameState.credits, GameState.lab_sitter])
	if ui._sitter_button.disabled or ui._sitter_days.disabled or not ui._cancel_button.disabled:
		problems.append("After cancel, book/days re-enable and cancel disables")

	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)


func test_coop_guest_sends_through_remote_and_shows_waiting_state() -> String:
	var held: Dictionary = _snap()
	_setup_dome_day([ZONE_TUBES], 5)
	FarmCommands.guest = true
	var recorded: Array = []
	var gate := _Gate.new()
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		recorded.append([action, arguments.duplicate()])
		return await gate.replied
	var ui := _open_ui()
	var problems: Array[String] = []

	# Guest fast-travel click enters waiting state and sends via FarmCommands.remote.
	var go: Button = _go_button(ui, "Lava Tubes")
	go.pressed.emit()
	if not FastTravel.pending or not SceneSwitcher.trip_holds_dome(SceneSwitcher.DOME_SCENE):
		problems.append("Guest request should set FastTravel.pending and hold dome")
	if not ui._going or not ui._sitter_button.disabled or not ui._sitter_days.disabled:
		problems.append("Waiting state should lock UI controls")
	if recorded != [[&"fast_travel", [ZONE_TUBES]]]:
		problems.append("Expected remote fast_travel call, got %s" % [recorded])
	go.pressed.emit()
	if recorded.size() != 1:
		problems.append("Second click while waiting must not send again")

	gate.replied.emit("The fast-travel console is in the dome.")
	await _tree().process_frame
	if FastTravel.pending or ui._going or ui._sitter_button.disabled:
		problems.append("Host reply should clear pending and waiting state")
	if not ui.visible or ui._status.text != "The fast-travel console is in the dome.":
		problems.append("Host refusal should stay open and show status: '%s'" % ui._status.text)

	# Guest sitter booking also goes through FarmCommands.remote.
	recorded.clear()
	ui._status.text = ""
	var before: Array = _state_key()
	ui._sitter_button.pressed.emit()
	if not ui._booking or not ui._sitter_button.disabled:
		problems.append("Sitter booking should enter waiting state")
	if recorded != [[&"book_lab_sitter", [ui._sitter_day(), 1]]]:
		problems.append("Expected remote book_lab_sitter call, got %s" % [recorded])
	gate.replied.emit("")
	await _tree().process_frame
	if ui._booking or ui._sitter_button.disabled:
		problems.append("Sitter reply should clear waiting state")
	if ui._status.text != "" or _state_key() != before:
		problems.append("Guest sitter booking must not touch local state and must clear status: '%s'" % ui._status.text)

	# A guest sitter refusal from the host is shown as it came, with nothing sent twice.
	recorded.clear()
	ui._sitter_button.pressed.emit()
	gate.replied.emit(LabSitter.text("new_day"))
	await _tree().process_frame
	if recorded.size() != 1 or ui._status.text != LabSitter.text("new_day") or _state_key() != before:
		problems.append("Guest sitter refusal should show host text via one remote call: %s '%s'" % [recorded, ui._status.text])

	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)


func test_coop_guest_timeout_without_rover_zone_sync_clears_wait_and_shows_no_zone() -> String:
	var held: Dictionary = _snap()
	_setup_dome_day([ZONE_TUBES], 5)
	FarmCommands.guest = true
	var recorded: Array = []
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		recorded.append([action, arguments.duplicate()])
		return ""
	var ui := _open_ui()
	_go_button(ui, "Lava Tubes").pressed.emit()
	await _tree().create_timer(FastTravelUI.WAIT_S + 0.25).timeout
	var problems: Array[String] = []
	if recorded != [[&"fast_travel", [ZONE_TUBES]]]:
		problems.append("Expected remote fast_travel call, got %s" % [recorded])
	if FastTravel.pending or ui._going or ui._sitter_button.disabled:
		problems.append("Timeout should clear pending and waiting state")
	if not ui.visible or ui._status.text != FastTravel.text("no_zone"):
		problems.append("Missing rover_zone sync should show no_zone: '%s'" % ui._status.text)
	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)
