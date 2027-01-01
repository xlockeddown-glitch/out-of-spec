extends RefCounted
## Form T-4 on screen: the tray, Odalys and her mug in the dome, and the panel at 1280 by 720.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")

var _tree: SceneTree
var _problems: Array[String] = []
var _helper: StateHelper = StateHelper.new()


## Runs `body` on the real farm, put back after.
func _run(body: Callable) -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var held: Dictionary = {}
	for field: String in ["transfer_state", "quest_state", "player_places", "credibility", "audit_grace_used", "odalys_mug_sent", "phone_log", "phone_count"]:
		var value: Variant = GameState.get(field)
		held[field] = value.duplicate(true) if value is Dictionary or value is Array else value
	var blocked: bool = RoverController.input_blocked
	var waits: bool = GameClock.morning_waits
	_problems.clear()
	var result: String = await _helper._with_state(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
		GameClock.morning_waits = false
		GameState.transfer_state = {}
		GameState.odalys_mug_sent = false
		GameState.credibility = 100
		GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
		await body.call()
		return "\n".join(_problems))
	for field: String in held:
		GameState.set(field, held[field])
	GameState.transfer_changed.emit()
	RoverController.input_blocked = blocked
	GameClock.morning_waits = waits
	return result


func _need(ok: bool, what: String) -> void:
	if not ok:
		_problems.append(what)


func _go(stage: String) -> void:
	if GameState.transfer_state.is_empty():
		GameState.transfer_state = TransferCase.begin()
	GameState.transfer_state.merge({ "stage": stage, "signed": [GameState.local_player_id], "signed_day": 7, "arrive_day": 10 }, true)
	if stage in ["certified", "arrived", "resident"]:
		GameState.transfer_state.reads = { "ice": 0.02, "gallium": 29.78 }
	GameState.transfer_changed.emit()


func test_the_dome_at_every_stage() -> String:
	return await _run(func() -> void:
		var dome: Node = DOME.instantiate()
		_tree.root.add_child(dome)
		await _tree.process_frame
		var spot: TransferSpot = dome._transfer
		_need(not spot._tray.visible and not spot.tray_click.enabled and spot.odalys == null and not spot.mug.visible, "Nothing of it shows before the form.")
		GameState.audit_grace_used = true
		for stage: String in TransferCase.STAGES:
			_go(stage)
			await _tree.process_frame
			var here: bool = stage in ["arrived", "resident"]
			_need(spot._tray.visible and spot.tray_click.enabled == (stage != "arrived"), "The tray at %s." % stage)
			_need((spot.odalys != null and spot.odalys.visible) == here and spot.mug.visible == here and spot._light.visible == here, "Odalys at %s." % stage)
			_need(dome._mug_ring.visible and dome._mug_ring_click.enabled == not here, "The ring at %s." % stage)
			for click: Clickable in [spot.tray_click, spot.odalys_click]:
				_need(click == null or not click.enabled or (click.hint != "" and click.verb != "" and not click.hint.contains("%")), "A click with no words at %s." % stage)
		_need(spot.odalys_click.verb == TransferCase.line("verb_talk"), "A resident is talked to.")
		# Both mugs at once: hers on the ring, the lab-99 one beside it.
		GameState.odalys_mug_sent = true
		await _tree.process_frame
		var apart: float = dome._odalys_mug.position.distance_to(spot._mug_rest())
		_need(dome._odalys_mug.visible and apart > 0.12 and apart < 0.4, "Two mugs side by side, %.2f m apart." % apart)
		_need(Vector2(spot._mug_rest().x - dome._mug_ring.position.x, spot._mug_rest().z - dome._mug_ring.position.z).length() < 0.01, "Hers goes on the ring.")
		# Loading a farm without her takes her away.
		GameState.transfer_state = {}
		GameState.transfer_changed.emit()
		_need(not spot._tray.visible and not spot.odalys.visible and not spot.odalys_click.enabled and not spot.mug.visible, "Another farm has none of it.")
		dome.queue_free()
		await _tree.process_frame)


## The ring stood inside the TRAYS box, where nobody could see it or her mug.
func test_the_ring_is_clear_of_what_stands_on_the_bench() -> String:
	return await _run(func() -> void:
		var dome: Node = DOME.instantiate()
		_tree.root.add_child(dome)
		await _tree.process_frame
		var ring: Vector3 = dome._mug_ring.global_position
		for named: String in ["HydroponicTrays", "FabricationBench"]:
			var click: Node3D = dome.find_child(named, true, false)
			for shape: CollisionShape3D in click.find_children("*", "CollisionShape3D", false, false) if click != null else []:
				var half: Vector3 = (shape.shape as BoxShape3D).size / 2.0
				var off: Vector3 = (ring - shape.global_position).abs()
				_need(off.x > half.x + 0.03 or off.z > half.z + 0.03, "The ring is under %s." % named)
		_need(dome.find_child("HydroponicTrays", true, false) != null, "The trays have moved: check this test.")
		dome.queue_free()
		await _tree.process_frame)


func test_the_kettle_is_one_click() -> String:
	return await _run(func() -> void:
		_go("arrived")
		var dome: Node = DOME.instantiate()
		_tree.root.add_child(dome)
		await _tree.process_frame
		var spot: TransferSpot = dome._transfer
		_need(spot.odalys_click.verb == "Put the kettle on", "The only prompt.")
		_need(not TransferUI.open_for(dome), "There's no panel while she waits.")
		_need(spot.mug.position.distance_to(spot._mug_rest()) > 0.2, "The mug is still in the air.")
		spot.odalys_click.activate()
		await _tree.process_frame
		_need(GameState.transfer_stage == "resident", "One click does it.")
		_need(dome._toast_text.contains("“"), "She says something: %s" % dome._toast_text)
		_need(spot.mug.position.is_equal_approx(spot._mug_rest()) or spot.mug.position.distance_to(spot._mug_rest()) < 0.6, "The mug is on its way down.")
		spot.odalys_click.activate()
		_need(dome._toast_text == TransferCase.talk_line(GameState, GameClock.get_day_index()), "Then she talks.")
		dome.queue_free()
		await _tree.process_frame)


func _screen() -> TransferUI:
	return _tree.get_first_node_in_group(TransferUI.GROUP) as TransferUI


func _press(key: String) -> void:
	var button: Button = _screen().button_for(key)
	if button == null:
		_problems.append("Missing: " + key)
		return
	_screen()._message.text = ""
	button.pressed.emit()
	await _tree.process_frame
	await _tree.process_frame
	_need(_screen()._message.text != "", "No reply to " + key)


func _check_fit(when: String) -> void:
	await _tree.process_frame
	await _tree.process_frame
	var panel: Rect2 = _screen()._panel.get_global_rect()
	_need(panel.size.x <= 1256 and panel.size.y <= 700, "The panel overflows 1280 by 720 at %s: %s." % [when, panel])
	for control: Control in _screen().find_children("*", "Control", true, false):
		if control.is_visible_in_tree() and (control is Label or control is Button):
			_need(panel.encloses(control.get_global_rect()), "Doesn't fit at %s: %s." % [when, control.text])
			_need(not control.text.contains("%s") and not control.text.contains("[PLACEHOLDER]"), "Unfilled text at %s: %s." % [when, control.text])
	_need(_tree.root.gui_get_focus_owner() in _screen()._stops, "Nothing has the focus at %s." % when)


func test_play_it_through_at_1280_by_720() -> String:
	return await _run(func() -> void:
		var old_scale: Vector2i = _tree.root.content_scale_size
		var old_size: Vector2i = _tree.root.size
		_tree.root.content_scale_size = Vector2i(1280, 720)
		_tree.root.size = Vector2i(1280, 720)
		var from := Node.new()
		_tree.root.add_child(from)
		_need(not TransferUI.open_for(from), "Nothing to open before the form.")
		GameState.transfer_state = TransferCase.begin()
		TransferUI.open_for(from)
		await _check_fit("the form")
		await _press("sign")
		_need(GameState.transfer_stage == "signed" and _screen().button_for("sign") == null, "Signed once.")
		await _check_fit("signed")
		_go("case")
		await _check_fit("the case")
		await _press("adjust")
		_need(GameState.transfer_state.reads.is_empty() and _screen()._message.text == TransferCase.line("adjust_first"), "As-found first.")
		_need(_screen().button_for("call:in") == null, "No verdict yet.")
		await _press("read:ice")
		await _check_fit("one point")
		await _press("read:gallium")
		await _press("call:out")
		await _check_fit("a wrong call")
		await _press("call:in")
		_need(GameState.transfer_stage == "certified", "It ends certified.")
		await _check_fit("certified")
		_go("arrived")
		await _tree.process_frame
		_need(_screen() == null or _screen().is_queued_for_deletion(), "The panel closes when she comes.")
		_go("resident")
		var due: Dictionary = {}
		for id: String in GameState.unit_ids() + GameState.standard_ids():
			due[id] = GameState.get_sensor(id).cal_due_day
			GameState.get_sensor(id).cal_due_day = 40
		TransferUI.open_for(from)
		await _check_fit("nothing overdue")
		for id: String in GameState.unit_ids():
			GameState.get_sensor(id).cal_due_day = 1
		GameState.transfer_changed.emit()
		await _check_fit("everything overdue")
		await _press("leave:" + GameState.HYGROMETER_ID)
		_need(GameState.transfer_state.tonight == GameState.HYGROMETER_ID, "It is left out.")
		await _check_fit("left out")
		await _press("leave:")
		_need(GameState.transfer_state.tonight == "", "It is taken back.")
		for id: String in due:
			GameState.get_sensor(id).cal_due_day = due[id]
		_screen().free()
		from.free()
		_tree.root.content_scale_size = old_scale
		_tree.root.size = old_size)
