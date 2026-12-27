extends RefCounted
## Slice 822 tests: farm map panel, leading, priority order, phone integration, and controls.

const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
const Guide: GDScript = preload("res://tests/test_quest_guide.gd")
const Text: GDScript = preload("res://tests/test_text_size.gd")
const PhoneKeys: GDScript = preload("res://tests/test_phone_keys.gd")
const HOST: String = "player_1"
const FRIEND_A: String = "player_2"
const FRIEND_B: String = "player_3"
const FRIEND_C: String = "player_4"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(n: int = 2) -> void:
	for i: int in n:
		await _tree().process_frame


func _action(name: StringName) -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = name
	ev.pressed = true
	return ev


func _stick(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	return ev


func _clean(body: Callable) -> String:
	return await Guide.new()._apart(func() -> String:
		var saved: Dictionary = SaveGame.snapshot()
		var kept_players: Array[String] = CoopSession.players.duplicate()
		var kept_places: Dictionary = GameState.player_places.duplicate(true)
		var kept_rovers: Dictionary = GameState.rover_transforms.duplicate(true)
		var kept_blocked: bool = RoverController.input_blocked
		QuestGuide.stop_leading()
		var problem: String = await body.call()
		QuestGuide.stop_leading()
		for node: Node in _tree().get_nodes_in_group(FarmMapUI.GROUP):
			node.free()
		CoopSession.players.assign(kept_players)
		GameState.player_places = kept_places
		GameState.rover_transforms = kept_rovers
		RoverController.input_blocked = kept_blocked
		SaveGame.restore(saved)
		return problem)


func test_coords_and_north_up() -> String:
	var rect := Rect2(Vector2(20, 30), Vector2(360, 360))
	var half: float = float(Terrain.HALF_M)
	var samples: Array[Vector2] = [
		Vector2.ZERO,
		Vector2(-half, -half),
		Vector2(half, -half),
		Vector2(-half, half),
		Vector2(half, half),
		Vector2(42.5, -73.25),
	]
	for p: Vector2 in samples:
		var px: Vector2 = FarmMapUI.world_to_map(p, rect)
		var back: Vector2 = FarmMapUI.map_to_world(px, rect)
		if back.distance_to(p) > 0.01:
			return "Round-trip failed for %s -> %s -> %s" % [p, px, back]
	if not FarmMapUI.world_to_map(Vector2.ZERO, rect).is_equal_approx(rect.get_center()):
		return "Center did not map to rect center."
	if not FarmMapUI.world_to_map(Vector2(-half, -half), rect).is_equal_approx(rect.position):
		return "NW corner did not map to top-left."
	if not FarmMapUI.world_to_map(Vector2(half, half), rect).is_equal_approx(rect.end):
		return "SE corner did not map to bottom-right."
	var north_pt := Vector2(0, -60)
	var south_pt := Vector2(0, 60)
	if PlaceBearing.bearing_word(Vector2.ZERO, north_pt) != "N":
		return "PlaceBearing north assumption changed."
	if FarmMapUI.world_to_map(north_pt, rect).y >= FarmMapUI.world_to_map(south_pt, rect).y:
		return "North (-z) must be above south (+z) on the map."
	return ""


func test_farm_map_data_valid_and_no_secrets() -> String:
	var entries: Array[Dictionary] = FarmMapUI.map_entries()
	if entries.is_empty():
		return "farm_map.json has no places."
	var table: Dictionary = DataManager.get_raw(QuestGuide.TABLE)
	var finds: Dictionary = table.get("finds", {})
	var forbidden: Array[String] = [
		"nought_hatch", "hill_crack", "b_shift_hatch", "quiet_house_door", "burrow_end_door",
		"nana_cave", "nana_home", "nana_next", "laundry_pod", "on_behalf_next", "gnats", "sand",
	]
	for row: Dictionary in entries:
		var id: String = str(row.get("id", ""))
		var kind: String = str(row.get("kind", ""))
		if id == "" or not kind in FarmMapUI.KINDS:
			return "Bad row in farm_map.json: %s" % [row]
		if id in forbidden:
			return "Secret/puzzle place leaked onto farm_map.json: %s" % id
		for qid: String in finds:
			if id == qid:
				return "Finds quest leaked onto farm_map.json: %s" % id
		var where: Dictionary = QuestGuide.where_is(id)
		if where.is_empty() or str(where.get("name", "")) == "":
			return "Unknown place in farm_map.json: %s" % id
		var has_spot: bool = where.has("at") and (where["at"] as Vector2).is_finite()
		if not has_spot and kind != "people":
			return "Non-person place has no spot: %s" % id
	return ""


func test_ground_image_built_once_over_many_frames() -> String:
	return await _clean(func() -> String:
		var tex: ImageTexture = FarmMapUI.ground_texture()
		if tex == null or tex.get_width() != FarmMapUI.MAP_PX or tex.get_height() != FarmMapUI.MAP_PX:
			return "Ground texture wrong size."
		var builds_before: int = FarmMapUI.ground_builds
		var host := Node.new()
		_tree().root.add_child(host)
		var ui: FarmMapUI = FarmMapUI.open_for(host)
		if ui == null:
			host.free()
			return "Could not open FarmMapUI."
		for i: int in 25:
			ui._process(0.1)
			ui._canvas.queue_redraw()
			await _tree().process_frame
		var builds_after: int = FarmMapUI.ground_builds
		ui.free()
		host.free()
		if builds_after != builds_before:
			return "Ground image was rebuilt during frames (%d -> %d)." % [builds_before, builds_after]
		return "")


func test_you_and_friends_on_farm_vs_tunnels() -> String:
	return await _clean(func() -> String:
		GameState.local_player_id = HOST
		CoopSession.players.assign([HOST, FRIEND_A, FRIEND_B, FRIEND_C])
		GameState.player_places = {
			HOST: [ZonePresence.FARM, 0],
			FRIEND_A: [ZonePresence.FARM, 0],
			FRIEND_B: [ZonePresence.FARM, 0],
			FRIEND_C: [GameState.TUNNELS_ZONE, 1],
		}
		CoopWalkers.out[HOST] = [10.0, 0.0, -20.0, 0.0, 0.0]
		CoopWalkers.out[FRIEND_A] = [-30.0, 0.0, 15.0, 0.0, 0.0]
		CoopWalkers.out.erase(FRIEND_B)
		CoopWalkers.out.erase(FRIEND_C)
		var b_rid: String = GameState.rover_for(FRIEND_B)
		GameState.rover_transforms[b_rid] = Transform3D(Basis.IDENTITY, Vector3(45.0, 0.0, -12.0))
		var c_rid: String = GameState.rover_for(FRIEND_C)
		GameState.rover_transforms[c_rid] = Transform3D(Basis.IDENTITY, Vector3(20.0, 0.0, 20.0))
		var me: Dictionary = FarmMapUI.local_player_pose()
		if not me.has("at") or not (me["at"] as Vector2).is_equal_approx(Vector2(10.0, -20.0)):
			return "Local player pose wrong: %s" % [me]
		var friends: Array[Dictionary] = FarmMapUI.friends_on_farm()
		var by_id: Dictionary = {}
		for f: Dictionary in friends:
			by_id[f["id"]] = f["at"]
		if not by_id.has(FRIEND_A) or not (by_id[FRIEND_A] as Vector2).is_equal_approx(Vector2(-30.0, 15.0)):
			return "Friend on foot missing or wrong spot: %s" % [friends]
		if not by_id.has(FRIEND_B) or not (by_id[FRIEND_B] as Vector2).is_equal_approx(Vector2(45.0, -12.0)):
			return "Friend driving missing or wrong spot: %s" % [friends]
		if by_id.has(FRIEND_C):
			return "Friend in tunnels must NOT show on the farm map."
		# Local player away in tunnels: map opens, says not on farm, no local arrow, cannot lead.
		GameState.player_places[HOST] = [GameState.TUNNELS_ZONE, 1]
		if not FarmMapUI.local_player_pose().is_empty():
			return "Away player must have no farm pose."
		var host := Node.new()
		_tree().root.add_child(host)
		var ui: FarmMapUI = FarmMapUI.open_for(host)
		var problem: String = ""
		if ui == null:
			problem = "Map must still open away from the farm."
		elif not ui._status_label.text.contains("not on the farm") or not ui._lead_button.disabled:
			problem = "Away map must say not on the farm and disable leading."
		if ui != null:
			ui.free()
		host.free()
		return problem)


func test_absent_person_unpickable_and_leaving_logs() -> String:
	return await _clean(func() -> String:
		GameState.player_places = {HOST: [ZonePresence.FARM, 0]}
		GameState.npc_rounds = {}
		# Force Kestrel absent (not a flare night).
		var kestrel_where: Dictionary = QuestGuide.where_is("kestrel")
		if kestrel_where.has("at"):
			GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 11)
			GameState.npc_rounds = {}
			kestrel_where = QuestGuide.where_is("kestrel")
		var host := Node.new()
		_tree().root.add_child(host)
		var ui: FarmMapUI = FarmMapUI.open_for(host)
		var kestrel_btn: Button = null
		for btn: Button in ui._row_buttons:
			if str(btn.get_meta(&"place_id")) == "kestrel":
				kestrel_btn = btn
				break
		var problem: String = ""
		if kestrel_btn == null:
			problem = "Kestrel row missing."
		elif not kestrel_where.has("at") and (not kestrel_btn.disabled or not kestrel_btn.text.contains(FarmMapUI.NOT_HERE)):
			problem = "Absent person must be disabled and say not here now: %s" % kestrel_btn.text
		ui.free()
		host.free()
		if problem != "":
			return problem
		# Person leaving the farm while being led ends leading and posts one log line.
		var logged: Array[String] = []
		var on_msg: Callable = func(line: String) -> void: logged.append(line)
		GameState.phone_message.connect(on_msg)
		var guide: QuestGuide = QuestGuide.make(null, null)
		var cam := IsoCamera.new()
		var target := Node3D.new()
		target.position = Vector3(0, 0, 40)
		_tree().root.add_child(target)
		_tree().root.add_child(cam)
		cam.target = target
		guide._camera = cam
		_tree().root.add_child(guide)
		QuestGuide.lead_to("kestrel")
		guide._process(0.05)
		GameState.phone_message.disconnect(on_msg)
		guide.free()
		cam.free()
		target.free()
		if QuestGuide.map_target() != "":
			return "Leading did not end when person was absent."
		if logged.size() != 1 or not logged[0].contains("Kestrel"):
			return "Expected one short log line when person left: %s" % [logged]
		return "")


func test_leading_lifecycle_and_stop_and_new_farm() -> String:
	return await Guide.new()._on_farm(func(farm: Node, guide: QuestGuide) -> String:
		QuestGuide.stop_leading()
		var hud: FieldPhoneHUD = farm._hud
		hud._map_key.pressed.emit()
		await _frames()
		var ui: FarmMapUI = _tree().get_first_node_in_group(FarmMapUI.GROUP) as FarmMapUI
		if ui == null:
			return "MAP key did not open FarmMapUI."
		ui.select_place("bram_bay")
		ui._lead_button.pressed.emit()
		await _frames()
		if is_instance_valid(ui):
			return "Lead me there did not close FarmMapUI."
		if QuestGuide.map_target() != "bram_bay" or guide._place != "bram_bay":
			return "QuestGuide did not start leading to bram_bay."
		guide._process(0.05)
		if not guide.visible or not guide._label.text.contains("Bram"):
			return "Guide arrow did not show Bram's bay: %s" % guide._label.text
		if not hud._pinned_label.text.contains("Bram") or not hud._stop_map_button.visible:
			return "Phone did not show map destination and Stop leading me."
		# Arrival within within_m ends leading.
		var bay: Vector2 = QuestGuide.where_is("bram_bay")["at"]
		farm._walkers._own.global_position = Vector3(bay.x, 0.0, bay.y)
		guide._process(0.05)
		if QuestGuide.map_target() != "":
			return "Leading did not end on arrival within within_m."
		# Stop leading me button ends leading.
		farm._walkers._own.global_position = Vector3(0.0, 0.0, 40.0)
		QuestGuide.lead_to("bram_bay")
		hud._stop_map_button.pressed.emit()
		if QuestGuide.map_target() != "":
			return "Stop leading me button did not end leading."
		# Loading a new farm ends leading.
		QuestGuide.lead_to("bram_bay")
		GameState.farm_loaded.emit()
		if QuestGuide.map_target() != "":
			return "farm_loaded did not end leading."
		return "")


func test_priority_order_every_pair() -> String:
	return await _clean(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 11)
		GameState.quest_state = {"first_water": Guide.new()._entry(), "read_the_probe": Guide.new()._entry()}
		var keys: PhoneKeys = PhoneKeys.new()
		var hud: FieldPhoneHUD = keys._hud()
		var guide: QuestGuide = QuestGuide.make(hud, null)
		hud.add_child(guide)
		# 1. Opening quest when nothing else is active.
		var t: Dictionary = QuestGuide.active_target(GameState, HOST, {})
		if t.get("source") != "opening":
			keys._free(hud)
			return "Expected opening quest first, got %s" % [t]
		# 2. Pinned quest beats opening quests.
		QuestPin.pin("read_the_probe")
		t = QuestGuide.active_target(GameState, HOST, {})
		if t.get("source") != "pin" or t.get("place") != "soil_probe":
			keys._free(hud)
			return "Pinned quest must beat opening quest: %s" % [t]
		# 3. Map choice beats pinned quest.
		QuestGuide.lead_to("bram_bay")
		t = QuestGuide.active_target(GameState, HOST, {})
		if t.get("source") != "map" or t.get("place") != "bram_bay" or guide._place != "bram_bay":
			var gp: String = guide._place
			keys._free(hud)
			return "Map choice must beat pinned quest: %s (guide=%s)" % [t, gp]
		# 4. Tractor errand beats map choice.
		GameState.tractor_job = GameState.TRACTOR_JOB_PICK_UP
		t = QuestGuide.active_target(GameState, HOST, {})
		if t.get("source") != "errand":
			keys._free(hud)
			return "Tractor errand must beat map choice: %s" % [t]
		# 5. Tractor errand beats What Now idea.
		QuestGuide.stop_leading()
		var sample_idea: Dictionary = {"id": "talk/bram", "kind": "Little", "place": "bram", "text": "Say hi", "why": ""}
		t = QuestGuide.active_target(GameState, HOST, sample_idea)
		if t.get("source") != "errand":
			keys._free(hud)
			return "Tractor errand must beat What Now idea: %s" % [t]
		# 6. Choosing What Now idea lets go of map place, and choosing map place lets go of What Now idea.
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		QuestPin.unpin()
		GameClock.elapsed_days += 1.0
		hud._refresh_ideas()
		var idx: int = hud._ideas.find_custom(func(row: Dictionary) -> bool: return row.kind != "Rest")
		if idx < 0:
			keys._free(hud)
			return "No selectable What Now idea found."
		QuestGuide.lead_to("bram_bay")
		hud._choose(idx)
		if QuestGuide.map_target() != "" or hud._choice.is_empty():
			keys._free(hud)
			return "Choosing What Now idea must let go of map place."
		QuestGuide.lead_to("bram_bay")
		if not hud._choice.is_empty() or QuestGuide.map_target() != "bram_bay":
			keys._free(hud)
			return "Choosing map place must let go of What Now idea."
		keys._free(hud)
		return "")


func test_show_the_way_off_and_map_setting() -> String:
	return await _clean(func() -> String:
		GameState.player_places = {HOST: [ZonePresence.FARM, 0]}
		if not GameSettings.phone_card("map"):
			return "Map phone card must default to on."
		var keys: PhoneKeys = PhoneKeys.new()
		var hud: FieldPhoneHUD = keys._hud()
		if not hud._map_key.visible:
			keys._free(hud)
			return "MAP key must show by default."
		GameSettings.set_phone_card("map", false)
		if hud._map_key.visible:
			keys._free(hud)
			return "MAP key did not hide when Map card was turned off."
		GameSettings.set_phone_card("map", true)
		if not hud._map_key.visible:
			keys._free(hud)
			return "MAP key did not return when Map card was turned on."
		GameSettings.set_show_the_way(false)
		var ui: FarmMapUI = FarmMapUI.open_for(hud)
		var problem: String = ""
		if ui == null:
			problem = "Map did not open with Show the way off."
		elif not ui._lead_button.disabled or not ui._lead_button.text.contains("Settings"):
			problem = "Lead me there must be disabled and say why when Show the way is off: %s" % ui._lead_button.text
		if ui != null:
			ui.free()
		keys._free(hud)
		return problem)


func test_keyboard_controller_focus_and_fit_125() -> String:
	return await _clean(func() -> String:
		GameState.player_places = {HOST: [ZonePresence.FARM, 0]}
		return await Text.new()._at(1.25, func() -> String:
			var host := Control.new()
			_tree().root.add_child(host)
			var prior := Button.new()
			prior.text = "Prior"
			host.add_child(prior)
			prior.grab_focus()
			RoverController.input_blocked = false
			# Keyboard-only open, navigate, pick, lead, close.
			var ui: FarmMapUI = FarmMapUI.open_for(host)
			await _frames()
			if ui == null or not RoverController.input_blocked:
				host.free()
				return "Opening map did not block rover input."
			var vp: Vector2 = _tree().root.get_visible_rect().size
			var rect: Rect2 = ui._shell.panel.get_global_rect()
			if rect.size.x > vp.x + 1.0 or rect.size.y > vp.y + 1.0:
				ui.free()
				host.free()
				return "FarmMapUI overflowed viewport at 1.25: panel=%s vp=%s" % [rect.size, vp]
			var first_sel: String = ui.selected_id
			_tree().root.push_input(_action(&"ui_down"))
			await _frames()
			if ui.selected_id == first_sel:
				ui.free()
				host.free()
				return "Keyboard ui_down did not move selection."
			var picked_id: String = ui.selected_id
			_tree().root.push_input(_action(&"ui_right"))
			await _frames()
			_tree().root.push_input(_action(&"ui_accept"))
			await _frames()
			if is_instance_valid(ui) or QuestGuide.map_target() != picked_id:
				if is_instance_valid(ui):
					ui.free()
				host.free()
				return "Keyboard lead did not start leading and close."
			if RoverController.input_blocked or not prior.has_focus():
				host.free()
				return "Closing map did not restore input_blocked and focus."
			# Controller-only: stick step down, B to close.
			var pad_ui: FarmMapUI = FarmMapUI.open_for(host)
			await _frames()
			var start_sel: String = pad_ui.selected_id
			_tree().root.push_input(_stick(JOY_AXIS_LEFT_Y, 0.8))
			await _frames()
			var after_stick: String = pad_ui.selected_id
			_tree().root.push_input(_stick(JOY_AXIS_LEFT_Y, 0.0))
			var b_btn := InputEventJoypadButton.new()
			b_btn.button_index = JOY_BUTTON_B
			b_btn.pressed = true
			_tree().root.push_input(b_btn)
			await _frames()
			var closed: bool = not is_instance_valid(pad_ui)
			if not closed:
				pad_ui.free()
			host.free()
			if after_stick == start_sel:
				return "Controller stick did not move selection."
			if not closed:
				return "Controller B did not close FarmMapUI."
			return ""))
