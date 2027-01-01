extends RefCounted
## Headless click and input tests for FastTravelUI (scripts/ui/fast_travel_ui.gd).

const ZONE_TUBES: String = "lava_tubes"
const ZONE_AQUIFER: String = "flooded_aquifer"
const ZONE_MINE: String = "colony_mine"
const ZONE_POLAR: String = "polar_caps"


class _Gate:
	extends RefCounted
	signal replied(answer: Variant)


## Notes that SceneSwitcher finished a swap, so a test can poll for it with a cap instead of awaiting the signal forever.
class _Swap:
	extends RefCounted
	var done: bool = false

	func on_swapped(_path: String) -> void:
		done = true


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
		"scene": _tree().current_scene,
		"zone_depth": [ZoneDepth.local_zone, ZoneDepth.local_depth, ZoneDepth.local_layout.duplicate(true), ZoneDepth.arrive_at, ZoneDepth.arrive_pending],
	}


## True when the snapshots match. The game clock runs on its own while a test waits, so it is left out.
func _same(a: Dictionary, b: Dictionary) -> bool:
	return _diff(a, b) == "changed: "


## The snapshot keys whose values differ, for a failure message.
func _diff(before: Dictionary, after: Dictionary) -> String:
	var keys: Array[String] = []
	for key: Variant in before:
		if key != "elapsed_days" and before[key] != after.get(key):
			keys.append(str(key))
	return "changed: %s" % ", ".join(keys)


## The one way a test presses a button: it must exist, be enabled and be on screen, as it would for a player.
func _click(btn: Button, problems: Array[String], label: String) -> bool:
	if btn == null or not is_instance_valid(btn):
		problems.append("%s: button is missing" % label)
		return false
	if btn.disabled:
		problems.append("%s: button is disabled" % label)
		return false
	if not btn.is_visible_in_tree():
		problems.append("%s: button is not visible" % label)
		return false
	btn.pressed.emit()
	return true


func _expect_nonempty(text: String, label: String, problems: Array[String]) -> bool:
	if text.strip_edges() == "":
		problems.append("%s should not be empty (a missing key would make the check vacuous)" % label)
		return false
	return true


func _watch_swap() -> _Swap:
	var swap := _Swap.new()
	SceneSwitcher.scene_swapped.connect(swap.on_swapped)
	return swap


func _unwatch_swap(swap: _Swap) -> void:
	if SceneSwitcher.scene_swapped.is_connected(swap.on_swapped):
		SceneSwitcher.scene_swapped.disconnect(swap.on_swapped)


## Polls once a frame until `done` is true or `timeout_ms` of real time passes.
func _wait_until(done: Callable, timeout_ms: int = 5000) -> bool:
	var deadline: int = Time.get_ticks_msec() + timeout_ms
	while not bool(done.call()) and Time.get_ticks_msec() < deadline:
		await _tree().process_frame
	return bool(done.call())


## Waits for the watched swap, then for SceneSwitcher to be idle, so no fade is still running when the test tears down.
func _wait_swap(swap: _Swap) -> bool:
	var finished: bool = await _wait_until(func() -> bool: return swap.done)
	await _wait_until(func() -> bool: return not SceneSwitcher._busy)
	return finished


func _restore(held: Dictionary) -> void:
	# A test that never travelled leaves the runner's scene alone; only a scene the test loaded is unloaded.
	if _tree().current_scene != null and _tree().current_scene != held["scene"]:
		_tree().unload_current_scene()
	GameState.zones_unlocked.assign(held["zones_unlocked"])
	GameState.lab_xp = int(held["lab_xp"])
	GameState.lab_gates_kept.assign(held["lab_gates_kept"])
	GameState.player_places = held["player_places"]
	GameState.rover_zone = str(held["rover_zone"])
	CoopWalkers.in_zone.clear()  # a trip to the tubes goes on foot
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
	var depth: Array = held["zone_depth"]
	ZoneDepth.local_zone = str(depth[0])
	ZoneDepth.local_depth = int(depth[1])
	ZoneDepth.local_layout = depth[2]
	ZoneDepth.arrive_at = depth[3]
	ZoneDepth.arrive_pending = bool(depth[4])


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
	CoopWalkers.in_zone.clear()  # an earlier on-foot trip (slice 762) must not leave this player walking below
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
	_click(ui._close_button, problems, "Close")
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


## A place is found by its name first. Its picture and color help, so no two places share both.
func test_each_place_has_its_own_picture_and_words_that_can_be_read() -> String:
	var held: Dictionary = _snap()
	var ids: Array[String] = []
	ids.assign(ZoneData.ids().map(func(id: StringName) -> String: return String(id)))
	_setup_dome_day(ids, 5)
	var problems: Array[String] = []
	var ui := _open_ui()
	var seen: Array = []
	for place: Dictionary in ui._shown:
		var look: Array = FastTravelUI.PICTURES.get(place["id"], [])
		if look.is_empty() or look in seen:
			problems.append("%s needs a picture and color of its own." % place["name"])
			continue
		seen.append(look)
		var strip: Color = PaperTheme.pastel_box(look[1]).bg_color
		var row := ui._rows.get_child(seen.size() - 1)
		if not (row.get_child(0) as Node).get_children().any(func(one: Node) -> bool: return one is PaperSticker):
			problems.append("%s shows no picture." % place["name"])
		if _contrast((row.get_child(0) as Label).get_theme_color(&"font_color"), strip) < 4.5:
			problems.append("%s is hard to read on its strip." % place["name"])
	for box: Node in ui.find_children("*", "PanelContainer", true, false):
		if box.get_child_count() == 1 and box.get_child(0) is Label:
			var words := box.get_child(0) as Label
			if _contrast(words.get_theme_color(&"font_color"), ((box as Control).get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color) < 4.5:
				problems.append("'%s' is hard to read." % words.text)
	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)


func _contrast(ink: Color, background: Color) -> float:
	var a: float = ink.srgb_to_linear().get_luminance() + 0.05
	var b: float = background.srgb_to_linear().get_luminance() + 0.05
	return maxf(a, b) / minf(a, b)


func test_travel_direct_destination_updates_state_and_scene() -> String:
	var held: Dictionary = _snap()
	_setup_dome_day([ZONE_TUBES], 5)
	var ui := _open_ui()
	var problems: Array[String] = []
	var swap: _Swap = _watch_swap()
	if _click(_go_button(ui, "Lava Tubes"), problems, "Lava Tubes Go"):
		if not await _wait_swap(swap):
			problems.append("Direct travel never reached scene_swapped")
		if ui.visible or FastTravel.pending:
			problems.append("Direct travel should close UI and clear pending")
		# Rover epoch, depth and place are GameState rules (test_fast_travel.gd); only the host's yes is checked here.
		if GameState.rover_zone != ZONE_TUBES:
			problems.append("The host command should have started the rover in lava_tubes: zone=%s" % GameState.rover_zone)
		if SceneSwitcher.outside != SceneSwitcher.TUNNELS_SCENE:
			problems.append("SceneSwitcher.outside should be %s, got %s" % [SceneSwitcher.TUNNELS_SCENE, SceneSwitcher.outside])
		if _tree().current_scene == null or _tree().current_scene.scene_file_path != SceneSwitcher.TUNNELS_SCENE:
			problems.append("Current scene should be %s" % SceneSwitcher.TUNNELS_SCENE)
	_unwatch_swap(swap)
	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)


func test_travel_soft_gated_destination_warns_then_goes() -> String:
	var held: Dictionary = _snap()
	_setup_dome_day([ZONE_TUBES, ZONE_AQUIFER], 5)  # aquifer band starts at 8
	var ui := _open_ui()
	var problems: Array[String] = []
	var warning: String = ZoneData.warning_text(&"flooded_aquifer", 5)
	var expected_warn: String = "%s %s" % [warning, FastTravel.text("warn_again")]
	_expect_nonempty(warning, "aquifer warning at level 5", problems)
	_expect_nonempty(FastTravel.text("warn_again"), "warn_again text", problems)
	var go: Button = _go_button(ui, "Flooded Aquifer")
	var swap: _Swap = _watch_swap()
	var before: Dictionary = _snap()
	if _click(go, problems, "first Aquifer Go"):
		if not ui.visible or ui._status.text != expected_warn:
			problems.append("First press under band should warn: '%s'" % ui._status.text)
		if not _same(_snap(), before) or swap.done:
			problems.append("Warning press must not change state or start a swap: %s" % _diff(before, _snap()))
		if _click(go, problems, "second Aquifer Go"):
			if not await _wait_swap(swap):
				problems.append("Second press never reached scene_swapped")
			if ui.visible:
				problems.append("Second press should close the panel")
			if GameState.rover_zone != ZONE_AQUIFER:
				problems.append("Second press should travel to flooded_aquifer: zone=%s" % GameState.rover_zone)
			if _tree().current_scene == null or _tree().current_scene.scene_file_path != SceneSwitcher.AQUIFER_SCENE:
				problems.append("Current scene should be %s" % SceneSwitcher.AQUIFER_SCENE)
	_unwatch_swap(swap)
	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)


func test_travel_repark_field_rover_goes_to_the_zone_scene() -> String:
	var held: Dictionary = _snap()
	_setup_dome_day([ZONE_MINE], 12)
	GameState.rover_zone = ZONE_MINE
	GameState.rover_depth = 1
	GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Vector3(0.0, -20.0, 0.0))
	var ui := _open_ui()
	var problems: Array[String] = []
	var swap: _Swap = _watch_swap()
	if _click(_go_button(ui, "Abandoned Colony Mine"), problems, "Colony Mine Go"):
		if not await _wait_swap(swap):
			problems.append("Re-park travel never reached scene_swapped")
		# The re-park's depth reset and epoch bump are GameState rules (test_fast_travel.gd).
		if ui.visible or FastTravel.pending:
			problems.append("Re-park travel should close the panel and clear pending")
		if _tree().current_scene == null or _tree().current_scene.scene_file_path != SceneSwitcher.MINE_SCENE:
			problems.append("Scene should move to %s" % SceneSwitcher.MINE_SCENE)
	_unwatch_swap(swap)
	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)


## One refused Go press: the status says `expected`, the whole snapshot is as it was, and the panel is still open.
func _refuse_go(ui: FastTravelUI, zone_name: String, expected: String, label: String, problems: Array[String]) -> void:
	if not _expect_nonempty(expected, "%s expected text" % label, problems):
		return
	ui._status.text = ""
	var before: Dictionary = _snap()
	if not _click(_go_button(ui, zone_name), problems, label):
		return
	var after: Dictionary = _snap()
	if ui._status.text != expected:
		problems.append("%s: status '%s', expected '%s'" % [label, ui._status.text, expected])
	if not _same(after, before):
		problems.append("%s: refusal changed state: %s" % [label, _diff(before, after)])
	if not ui.visible or ui._going:
		problems.append("%s: panel should stay open and not be waiting" % label)


func test_all_travel_refusals_leave_gamestate_unchanged() -> String:
	var held: Dictionary = _snap()
	var me: String = GameState.local_player_id
	var problems: Array[String] = []

	# 1. Away from the dome (on farm).
	_setup_dome_day([ZONE_TUBES, ZONE_AQUIFER], 10)
	GameState.player_places[me] = [ZonePresence.FARM, 0]
	var ui := _open_ui()
	_refuse_go(ui, "Lava Tubes", FastTravel.text("console_in_dome"), "Farm refusal", problems)

	# 2. Closed hours (03:00) for a place above the player's level: the warning is skipped, the shut mouth refuses.
	GameState.player_places[me] = [ZonePresence.DOME, 0]
	GameState.lab_xp = GameState.xp_for_level(1)
	GameClock.elapsed_days = TunnelRecall.at_hour(1, 3.0)
	_expect_nonempty(ZoneData.warning_text(&"flooded_aquifer", GameState.lab_level()), "aquifer warning at the test's level", problems)
	_refuse_go(ui, "Flooded Aquifer", TunnelRecall.text("closed_text"), "Closed-hours refusal", problems)

	# 3. Another zone's field rover is out.
	GameClock.elapsed_days = TunnelRecall.at_hour(1, 12.0)
	GameState.lab_xp = GameState.xp_for_level(10)
	GameState.rover_zone = ZONE_TUBES
	_refuse_go(ui, "Flooded Aquifer", FastTravel.text("field_rover_out"), "Other-zone field rover refusal", problems)

	# 4. Someone driving the rover during RE_PARK.
	GameState.rover_depth = 1
	GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Vector3(0.0, -20.0, 0.0))
	CoopRovers._drivers[GameState.TUNNEL_ROVER] = ["player_2", 1 << 60]
	_refuse_go(ui, "Lava Tubes", FastTravel.text("someone_driving"), "Someone-driving refusal", problems)
	CoopRovers._drivers.clear()
	GameState.rover_zone = ""
	GameState.rover_depth = 0

	# 5. Zone locked/removed while panel is open.
	GameState.zones_unlocked.erase(ZONE_TUBES)
	_refuse_go(ui, "Lava Tubes", FastTravel.text("no_zone"), "Locked-zone refusal", problems)
	GameState.zones_unlocked.append(ZONE_TUBES)

	# 6. On foot.
	CoopWalkers.stand(me, Vector3.ZERO)
	_refuse_go(ui, "Lava Tubes", CoopWalkers.REFUSAL, "On-foot refusal", problems)
	CoopWalkers.out.erase(me)

	# 7. Away on a moon.
	GameState.player_places[me] = [Shuttle.PHOBOS, 0]
	_refuse_go(ui, "Lava Tubes", FarmCommands.MOON_REFUSAL, "On-moon refusal", problems)
	GameState.player_places[me] = [ZonePresence.DOME, 0]

	# 8. Airlock pending: the press is ignored, with no status at all.
	ui._status.text = ""
	SceneSwitcher._airlock_pending = true
	var before: Dictionary = _snap()
	if _click(_go_button(ui, "Lava Tubes"), problems, "Airlock-pending press"):
		if ui._status.text != "" or not _same(_snap(), before) or ui._going:
			problems.append("Airlock-pending guard failed: '%s' %s" % [ui._status.text, _diff(before, _snap())])

	# Not refusals of this command: fast_travel() has no check on rover_lent, SceneSwitcher._busy (go_to waits
	# for a swap) or _in_transit (arrival erases it), so there is nothing to refuse there.
	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)


func test_lab_sitter_book_days_reward_cancel_and_refusals() -> String:
	var held: Dictionary = _snap()
	_setup_dome_day([ZONE_TUBES], 5)
	var me: String = GameState.local_player_id
	GameState.give_one_use(GameState.ONE_USE_SITTER, GameState.FARM_HOLDER)
	GameState.credits = 50
	var ui := _open_ui()
	var problems: Array[String] = []
	var free_text: String = LabSitter.text("free_text")
	_expect_nonempty(free_text, "free_text", problems)
	_expect_nonempty(LabSitter.text("cancel_hint"), "cancel_hint", problems)

	if not ui._sitter_label.text.contains(free_text):
		problems.append("1 day with reward should show free_text: '%s'" % ui._sitter_label.text)
	if not ui._cancel_button.disabled:
		problems.append("Cancel should be disabled when nothing is booked")
	if GameState.one_use_count(GameState.ONE_USE_SITTER) != 1:
		problems.append("Setup should hold one sitter reward")

	# Pick 2 days: reward does not apply, 2 * 40 = 80 CR > 50 CR -> short refusal.
	ui._sitter_days.select(1)
	ui._sitter_days.item_selected.emit(1)
	if ui._sitter_label.text.contains(free_text) or not ui._sitter_label.text.contains(SP811.integer(LabSitter.total_fee(2))):
		problems.append("2 days should show total fee 80, not the free day: '%s'" % ui._sitter_label.text)
	var short_text: String = LabSitter.text("short") % [SP811.integer(LabSitter.total_fee(2)), SP811.integer(50)]
	_refuse_sitter(ui, ui._sitter_button, short_text, "Short wallet booking", problems)

	# Away from dome refusal.
	GameState.player_places[me] = [ZonePresence.FARM, 0]
	_refuse_sitter(ui, ui._sitter_button, LabSitter.text("console_in_dome"), "Away-from-dome booking", problems)
	GameState.player_places[me] = [ZonePresence.DOME, 0]

	# Day rolled over while panel open. Credits are enough, so only the stale-day guard can refuse.
	# Note: the button always sends the day it reads at press time (_sitter_day()), so it can never
	# send a stale day itself; the guard is reached only by a request made before the roll. That is
	# why this calls GameState directly. The guard is also covered in test_fast_travel.gd.
	GameState.credits = 200
	var shown_day: int = ui._sitter_day()
	GameClock.elapsed_days += 1.0
	var before: Dictionary = _snap()
	var stale: String = GameState.book_lab_sitter(shown_day, 2)
	if stale != LabSitter.text("new_day") or not _same(_snap(), before):
		problems.append("Stale day must refuse sitter booking with '%s': '%s' %s" % [LabSitter.text("new_day"), stale, _diff(before, _snap())])
	GameClock.elapsed_days -= 1.0

	# Book 2 days with enough credits: the reward is for one day only, so it stays held.
	ui._status.text = "stale"
	if _click(ui._sitter_button, problems, "2-day Book"):
		if GameState.credits != 120 or LabSitter.day_count(GameState.lab_sitter) != 2:
			problems.append("2-day booking failed: %d CR, %s" % [GameState.credits, GameState.lab_sitter])
		if GameState.one_use_count(GameState.ONE_USE_SITTER) != 1:
			problems.append("A 2-day booking must not use the one-day reward")
		if not ui._sitter_button.disabled or not ui._sitter_days.disabled or ui._cancel_button.disabled:
			problems.append("Booked state should disable book/days and enable cancel")
		if not ui._sitter_label.text.contains(LabSitter.text("cancel_hint")):
			problems.append("Booked future days should show cancel hint: '%s'" % ui._sitter_label.text)
		if ui._status.text != "":
			problems.append("A successful booking should clear the status: '%s'" % ui._status.text)

	# Cancel refusal: the player has walked out of the dome with the booking still on.
	GameState.player_places[me] = [ZonePresence.FARM, 0]
	_refuse_sitter(ui, ui._cancel_button, LabSitter.text("console_in_dome"), "Away-from-dome cancel", problems)
	GameState.player_places[me] = [ZonePresence.DOME, 0]

	ui._status.text = "stale"
	if _click(ui._cancel_button, problems, "2-day Cancel"):
		if not GameState.lab_sitter.is_empty() or GameState.credits != 200:
			problems.append("Cancel should clear booking and refund 80 CR: %d CR, %s" % [GameState.credits, GameState.lab_sitter])
		if ui._status.text != "":
			problems.append("A successful cancel should clear the status: '%s'" % ui._status.text)
		if ui._sitter_button.disabled or ui._sitter_days.disabled or not ui._cancel_button.disabled:
			problems.append("After cancel, book/days re-enable and cancel disables")

	# One day with the reward: free, the reward is used up, and cancelling gives no credits back.
	ui._sitter_days.select(0)
	ui._sitter_days.item_selected.emit(0)
	if _click(ui._sitter_button, problems, "Free-day Book"):
		if GameState.credits != 200 or LabSitter.day_count(GameState.lab_sitter) != 1:
			problems.append("The free day should cost nothing: %d CR, %s" % [GameState.credits, GameState.lab_sitter])
		if GameState.one_use_count(GameState.ONE_USE_SITTER) != 0:
			problems.append("Booking the free day should use up the reward")
		if not ui._sitter_label.text.contains(LabSitter.text("no_fee_text")):
			problems.append("A free booking should say there is no fee: '%s'" % ui._sitter_label.text)
	ui._status.text = "stale"
	if _click(ui._cancel_button, problems, "Free-day Cancel"):
		# A free reward day is never refunded as credits (book_lab_sitter / cancel_lab_sitter docs).
		if not GameState.lab_sitter.is_empty() or GameState.credits != 200:
			problems.append("Cancelling the free day should clear it and refund no credits: %d CR, %s" % [GameState.credits, GameState.lab_sitter])
		if ui._status.text != "":
			problems.append("A successful cancel should clear the status: '%s'" % ui._status.text)

	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)


## One refused sitter press (book or cancel): the status is the host's text and nothing else moved.
func _refuse_sitter(ui: FastTravelUI, button: Button, expected: String, label: String, problems: Array[String]) -> void:
	if not _expect_nonempty(expected, "%s expected text" % label, problems):
		return
	ui._status.text = ""
	var before: Dictionary = _snap()
	if not _click(button, problems, label):
		return
	var after: Dictionary = _snap()
	if ui._status.text != expected:
		problems.append("%s: status '%s', expected '%s'" % [label, ui._status.text, expected])
	if not _same(after, before):
		problems.append("%s: refusal changed state: %s" % [label, _diff(before, after)])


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
	var refusal: String = FastTravel.text("console_in_dome")
	_expect_nonempty(refusal, "guest refusal text", problems)
	var scene_before: Node = _tree().current_scene
	var start: Dictionary = _snap()

	# Guest fast-travel click enters waiting state and sends via FarmCommands.remote.
	var go: Button = _go_button(ui, "Lava Tubes")
	if _click(go, problems, "guest Go"):
		if not FastTravel.pending or not SceneSwitcher.trip_holds_dome(SceneSwitcher.DOME_SCENE):
			problems.append("Guest request should set FastTravel.pending and hold dome")
		if not ui._going or not ui._sitter_button.disabled or not ui._sitter_days.disabled:
			problems.append("Waiting state should lock UI controls")
		if recorded != [[&"fast_travel", [ZONE_TUBES]]]:
			problems.append("Expected remote fast_travel call, got %s" % [recorded])
		_click(go, problems, "guest Go again")
		if recorded.size() != 1:
			problems.append("Second click while waiting must not send again")

		gate.replied.emit(refusal)
		await _tree().process_frame
		if FastTravel.pending or ui._going or ui._sitter_button.disabled:
			problems.append("Host reply should clear pending and waiting state")
		if not ui.visible or ui._status.text != refusal:
			problems.append("Host refusal should stay open and show status: '%s'" % ui._status.text)
		# The guest's own copy is the host's to change: a refusal leaves it, and the screen, alone.
		ui._status.text = ""
		if not _same(_snap(), start) or _tree().current_scene != scene_before or SceneSwitcher.is_busy():
			problems.append("A refused guest trip must change no local state and start no swap: %s" % _diff(start, _snap()))

	# Guest sitter booking also goes through FarmCommands.remote.
	recorded.clear()
	ui._status.text = ""
	var before: Dictionary = _snap()
	if _click(ui._sitter_button, problems, "guest Book"):
		if not ui._booking or not ui._sitter_button.disabled:
			problems.append("Sitter booking should enter waiting state")
		if recorded != [[&"book_lab_sitter", [ui._sitter_day(), 1]]]:
			problems.append("Expected remote book_lab_sitter call, got %s" % [recorded])
		gate.replied.emit("")
		await _tree().process_frame
		if ui._booking or ui._sitter_button.disabled:
			problems.append("Sitter reply should clear waiting state")
		if ui._status.text != "" or not _same(_snap(), before):
			problems.append("Guest sitter booking must not touch local state and must clear status: '%s' %s" % [ui._status.text, _diff(before, _snap())])

	# A guest sitter refusal from the host is shown as it came, with nothing sent twice.
	recorded.clear()
	var new_day: String = LabSitter.text("new_day")
	_expect_nonempty(new_day, "new_day text", problems)
	if _click(ui._sitter_button, problems, "guest Book (refused)"):
		gate.replied.emit(new_day)
		await _tree().process_frame
		if recorded.size() != 1 or ui._status.text != new_day or not _same(_snap(), before):
			problems.append("Guest sitter refusal should show host text via one remote call: %s '%s'" % [recorded, ui._status.text])

	# Guest cancel: the copy of the booking shows a future day, the cancel goes to the host, the copy stays.
	GameState.lab_sitter = LabSitter.new_booking(ui._sitter_day(), 1)
	GameState.lab_sitter_changed.emit()
	recorded.clear()
	before = _snap()
	if _click(ui._cancel_button, problems, "guest Cancel"):
		if not ui._booking or recorded != [[&"cancel_lab_sitter", [GameClock.get_day_index()]]]:
			problems.append("Expected one remote cancel_lab_sitter call and a waiting state, got %s" % [recorded])
		gate.replied.emit("")
		await _tree().process_frame
		if ui._booking or ui._status.text != "" or not _same(_snap(), before):
			problems.append("Guest cancel must not touch local state: '%s' %s" % [ui._status.text, _diff(before, _snap())])
		recorded.clear()
		if _click(ui._cancel_button, problems, "guest Cancel (refused)"):
			gate.replied.emit(refusal)
			await _tree().process_frame
			if recorded.size() != 1 or ui._status.text != refusal or not _same(_snap(), before):
				problems.append("Guest cancel refusal should show host text via one remote call: %s '%s'" % [recorded, ui._status.text])

	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)


## The host's side is the real command table: the guest's request goes to FarmCommands.execute as this
## player (a loopback, so one GameState stands for both copies), and the guest's screen then follows the synced zone.
func test_coop_guest_travels_after_the_host_says_yes() -> String:
	var held: Dictionary = _snap()
	_setup_dome_day([ZONE_TUBES], 5)
	var me: String = GameState.local_player_id
	FarmCommands.guest = true
	var recorded: Array = []
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		if action != &"report_place":  # the screen's own presence report is not under test
			recorded.append([action, arguments.duplicate()])
		await _tree().process_frame
		return FarmCommands.execute(me, action, arguments)
	var ui := _open_ui()
	var problems: Array[String] = []
	var swap: _Swap = _watch_swap()
	if _click(_go_button(ui, "Lava Tubes"), problems, "guest Go"):
		if not await _wait_swap(swap):
			problems.append("Guest travel never reached scene_swapped")
		if recorded != [[&"fast_travel", [ZONE_TUBES]]]:
			problems.append("Expected one remote fast_travel call, got %s" % [recorded])
		if ui.visible or ui._going or FastTravel.pending:
			problems.append("Guest travel should close the panel and clear the wait")
		if GameState.rover_zone != ZONE_TUBES:
			problems.append("The host's yes should have set rover_zone: '%s'" % GameState.rover_zone)
		if _tree().current_scene == null or _tree().current_scene.scene_file_path != SceneSwitcher.TUNNELS_SCENE:
			problems.append("Guest should end in %s" % SceneSwitcher.TUNNELS_SCENE)
	_unwatch_swap(swap)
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
	var problems: Array[String] = []
	var no_zone: String = FastTravel.text("no_zone")
	_expect_nonempty(no_zone, "no_zone text", problems)
	var scene_before: Node = _tree().current_scene
	var before: Dictionary = _snap()
	if _click(_go_button(ui, "Lava Tubes"), problems, "guest Go"):
		# The UI's own wait is 3 s of the engine's timer; poll frames up to a cap instead of sleeping.
		var done: bool = await _wait_until(func() -> bool: return not ui._going, int(FastTravelUI.WAIT_S * 1000.0) + 3000)
		if not done:
			problems.append("The wait never ended")
		if recorded != [[&"fast_travel", [ZONE_TUBES]], [&"report_place", [ZonePresence.DOME, 0]]]:
			problems.append("A timed-out console trip must confirm the dome: %s" % [recorded])
		if FastTravel.pending or ui._going or ui._sitter_button.disabled:
			problems.append("Timeout should clear pending and waiting state")
		if not ui.visible or ui._status.text != no_zone:
			problems.append("Missing rover_zone sync should show no_zone: '%s'" % ui._status.text)
		ui._status.text = ""
		if not _same(_snap(), before) or _tree().current_scene != scene_before or SceneSwitcher.is_busy():
			problems.append("A timed-out guest trip must change no local state and start no swap: %s" % _diff(before, _snap()))
	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)


## A guest hears no day_started, only the host's time (slice 1028). The row used to keep yesterday's offer, so
## Book asked for another day than it showed.
func test_a_guests_sitter_row_follows_the_hosts_midnight() -> String:
	var held: Dictionary = _snap()
	_setup_dome_day([ZONE_TUBES])
	FarmCommands.guest = true
	var ui := _open_ui()
	var problems: Array[String] = []
	GameClock.elapsed_days += 1.0
	GameClock.guest_time_shown.emit()
	var offer: String = LabSitter.days_text(LabSitter.new_booking(ui._sitter_day()))
	if not ui._sitter_label.text.contains(offer):
		problems.append("After midnight the row should offer %s: '%s'" % [offer, ui._sitter_label.text])
	# Her last day has begun, so there is nothing left to cancel.
	GameState.lab_sitter = LabSitter.new_booking(ui._sitter_day())
	ui._refresh_sitter()
	if ui._cancel_button.disabled:
		problems.append("A day that has not begun can be cancelled")
	GameClock.elapsed_days += 1.0
	GameClock.guest_time_shown.emit()
	if not ui._cancel_button.disabled:
		problems.append("A day that has begun can't be cancelled, so the button should be grey")
	_free_ui(ui)
	_restore(held)
	return "\n".join(problems)
