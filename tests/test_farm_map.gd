extends RefCounted
## Slice 822 tests: farm map panel, leading, priority order, phone integration, and controls.

const Guide: GDScript = preload("res://tests/test_quest_guide.gd")
const Text: GDScript = preload("res://tests/test_text_size.gd")
const PhoneKeys: GDScript = preload("res://tests/test_phone_keys.gd")
const Phones: GDScript = preload("res://tests/test_phone_readable.gd")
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


## Opens the map and hands it to `body`, then takes it away.
func _with_map(body: Callable) -> String:
	var host := Control.new()
	_tree().root.add_child(host)
	var ui: FarmMapUI = FarmMapUI.open_for(host)
	await _frames(4)
	var problem: String = "Could not open FarmMapUI." if ui == null else await body.call(ui)
	if is_instance_valid(ui):
		ui.free()
	host.free()
	return problem


func test_ground_worked_out_and_drawn_once() -> String:
	return await _clean(func() -> String:
		GameState.player_places = {HOST: [ZonePresence.FARM, 0]}
		var made: Dictionary = FarmMapGround.shapes()
		for part: String in ["lands", "water", "roads", "marks"]:
			if made[part].is_empty():
				return "The ground has no %s." % part
		var builds: int = FarmMapGround.builds
		return await _with_map(func(ui: FarmMapUI) -> String:
			var draws: int = FarmMapGround.draws
			for i: int in 25:
				ui._process(0.3)
				await _tree().process_frame
			if FarmMapGround.builds != builds:
				return "The ground was worked out again while the map was open."
			if FarmMapGround.draws != draws:
				return "The ground was drawn again %d times in 25 frames." % (FarmMapGround.draws - draws)
			return ""))


func test_ground_names_no_hidden_road_end() -> String:
	var hidden: Array[String] = ["the_maybe", "colony_ruin", "satellite_relay"]
	var shown: int = 0
	for row: Dictionary in PathNetwork.paths():
		if FarmMapGround.shows_road(row):
			shown += 1
			if str(row["from"]) in hidden or str(row["to"]) in hidden:
				return "The map draws the road %s to %s." % [row["from"], row["to"]]
	return "" if shown > 5 else "The map draws only %d roads." % shown


func test_legend_words_stand_on_one_line() -> String:
	return await _clean(func() -> String:
		GameState.player_places = {HOST: [ZonePresence.FARM, 0]}
		var root: Window = _tree().root
		var kept: Vector2i = root.size
		var kept_base: Vector2i = root.content_scale_size
		var kept_aspect: Window.ContentScaleAspect = root.content_scale_aspect
		for one: Array in [[1.0, Vector2i(1920, 1080)], [1.25, Vector2i(1920, 1080)], [1.5, Vector2i(1920, 1080)], [1.25, Vector2i(960, 1080)], [1.0, Vector2i(960, 1080)]]:
			root.size = one[1]
			var problem: String = await Text.new()._at(one[0], func() -> String:
				GameSettings.fill(root)
				return await _with_map(_legend_fits))
			root.size = kept
			root.content_scale_size = kept_base
			root.content_scale_aspect = kept_aspect
			if problem != "":
				return "Text %s, window %s: %s" % [one[0], one[1], problem]
		return "")


func _legend_fits(ui: FarmMapUI) -> String:
	var late: String = await Phones._until_the_phone_looks([ui])
	if late != "":
		return late
	if ui._legend_words.size() != FarmMapUI.KINDS.size():
		return "The legend has %d words." % ui._legend_words.size()
	var row_y: float = ui._legend_words[0].global_position.y
	for word: Label in ui._legend_words:
		if word.get_line_count() != 1 or word.size.x < word.size.y:
			return "%s stands on %d lines, %s." % [word.text, word.get_line_count(), word.size]
		if not is_equal_approx(word.global_position.y, row_y):
			return "%s is on another row." % word.text
	var units: Vector2 = _tree().root.get_visible_rect().size
	var room := Rect2(Vector2.ZERO, units).grow(1.0)
	# In a small window PhoneZoom makes the words larger, and its arrows move a page that is too high.
	var zoom: PhoneZoom = PhoneZoom._shown
	if is_instance_valid(zoom) and zoom._keys.visible and zoom._panel == ui._shell.panel:
		var missed: String = await Phones.ends_missed(zoom)
		if missed != "":
			return missed
		room.end.y = INF
	if not room.encloses(ui._shell.panel.get_global_rect()):
		return "The panel %s leaves the screen %s." % [ui._shell.panel.get_global_rect(), units]
	var px: float = minf(_tree().root.size.x / units.x, _tree().root.size.y / units.y)
	var high: float = ui._legend_words[0].get_theme_font_size(&"font_size") * px
	return "" if high >= 12.0 else "The words are only %.1f pixels high." % high


func test_picked_row_is_shown_whole() -> String:
	return await _clean(func() -> String:
		GameState.player_places = {HOST: [ZonePresence.FARM, 0]}
		return await _with_map(func(ui: FarmMapUI) -> String:
			for id: String in ["lake_shore", "home_plot", "pad_terminal"]:
				ui.select_place(id)
				if ui.selected_id != id:
					continue
				await _frames(4)
				for row: Button in ui._row_buttons:
					if row.has_focus() and not ui._scroll.get_global_rect().grow(1.0).encloses(row.get_global_rect()):
						return "%s is cut off in the list." % row.text
			return "" if ui._scroll.get_v_scroll_bar().max_value > ui._scroll.size.y else "Test setup: the list does not scroll."))


func test_right_stick_scrolls_to_the_last_row() -> String:
	return await _clean(func() -> String:
		GameState.player_places = {HOST: [ZonePresence.FARM, 0]}
		return await _with_map(func(ui: FarmMapUI) -> String:
			var kept_list: Callable = Pads.list
			Pads.list = func() -> Array[int]: return [0]
			var picked: String = ui.selected_id
			var last: Button = ui._row_buttons.back()
			var shown: Callable = func() -> bool: return ui._scroll.get_global_rect().grow(1.0).encloses(last.get_global_rect())
			var problem: String = "Test setup: the last row already shows." if shown.call() else ""
			Input.parse_input_event(_stick(JOY_AXIS_RIGHT_Y, 1.0))
			Input.flush_buffered_events()
			for i: int in 60:
				ui._process(0.1)
			await _frames()
			if problem == "" and not shown.call():
				problem = "The right stick must scroll to the last row."
			elif problem == "" and ui.selected_id != picked:
				problem = "Scrolling must keep the picked place."
			Input.parse_input_event(_stick(JOY_AXIS_RIGHT_Y, 0.0))
			Input.flush_buffered_events()
			Pads.list = kept_list
			return problem))


func test_back_from_the_keys_returns_to_the_picked_place() -> String:
	return await _clean(func() -> String:
		GameState.player_places = {HOST: [ZonePresence.FARM, 0]}
		return await _with_map(func(ui: FarmMapUI) -> String:
			for back: StringName in [&"ui_up", &"ui_left"]:
				ui.select_place("lake_shore")
				ui._on_row_pressed("lake_shore")
				if not ui._lead_button.has_focus():
					return "Test setup: a pick must move to the lead key."
				_tree().root.push_input(_action(back))
				await _frames()
				var owner: Control = _tree().root.gui_get_focus_owner()
				if ui.selected_id != "lake_shore" or owner == null or owner.get_meta(&"place_id", "") != "lake_shore":
					return "%s from the lead key must return to the picked row, not %s." % [back, ui.selected_id]
			return ""))


func test_another_farm_starts_without_the_map_choice() -> String:
	return await _clean(func() -> String:
		# As on the title: no phone and no guide is there to hear a farm load.
		var open: bool = SaveGame.farm_open
		var bytes: PackedByteArray = FarmSync.capture()
		var held: Dictionary = SaveGame.snapshot()
		var ways: Dictionary = {
			"A new farm": func() -> String:
				GameState.new_farm()
				GameState.gem_state.erase(ShownFirst.KEY)
				return "",
			"Continue": func() -> String: return SaveGame.restore(held),
			"Joining a friend": func() -> String:
				var guest: bool = FarmCommands.guest
				FarmCommands.guest = true
				var problem: String = FarmSync.join(bytes)
				FarmCommands.guest = guest
				return problem,
		}
		for way: String in ways:
			QuestGuide.lead_to("bram_bay")
			var problem: String = ways[way].call()
			SaveGame.farm_open = open
			if problem != "":
				return "%s: %s" % [way, problem]
			if QuestGuide.map_target() != "":
				return "%s kept the last farm's map choice." % way
			if QuestGuide.active_target(GameState, GameState.local_player_id, {}).get("source") == "map":
				return "%s still leads to the map choice." % way
		return "")


func test_errand_first_on_phone_and_arrow() -> String:
	return await Guide.new()._on_farm(func(farm: Node, guide: QuestGuide) -> String:
		var hud: FieldPhoneHUD = farm._hud
		QuestGuide.lead_to("bram_bay")
		GameState.tractor_job = GameState.TRACTOR_JOB_PICK_UP
		GameState.tractor_job_changed.emit()
		await _frames()
		guide._process(0.05)
		var bram: String = str(QuestGuide.where_is("bram_bay")["name"])
		var errand: String = QuestGuide.errand_words()
		var words: String = hud._pinned_label.text.replace("\u00a0", " ")
		var problem: String = ""
		if not str(QuestGuide.showing("bram_bay", Vector2(0, 40)).get("text", "")).begins_with(errand) or not guide._label.text.begins_with(errand):
			problem = "The arrow must follow the errand: %s" % guide._label.text
		elif words.find(errand) < 0 or words.find(bram) < words.find(errand) or words.contains("MAP:"):
			problem = "The goal card must name the errand, then the map place: %s" % words
		elif not hud._stop_map_button.visible or hud._stop_map_button.text != FarmMapUI.SKIP_TEXT % bram:
			problem = "Stop must say what it drops: %s" % hud._stop_map_button.text
		if problem == "":
			problem = await _with_map(func(ui: FarmMapUI) -> String:
				return "" if ui._stop_button.text == FarmMapUI.SKIP_TEXT % bram else "The map's Stop key says %s." % ui._stop_button.text)
		# The errand done, the place has its turn.
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		GameState.tractor_job_changed.emit()
		await _frames()
		guide._process(0.05)
		words = hud._pinned_label.text.replace("\u00a0", " ")
		if problem == "" and (not words.begins_with("MAP: " + bram) or not guide._label.text.begins_with(bram) or hud._stop_map_button.text != FarmMapUI.STOP_TEXT):
			problem = "After the errand the map place must lead: %s / %s / %s" % [words, guide._label.text, hud._stop_map_button.text]
		# Skipping it in the errand drops only the place.
		GameState.tractor_job = GameState.TRACTOR_JOB_PICK_UP
		GameState.tractor_job_changed.emit()
		hud._stop_map_button.pressed.emit()
		await _frames()
		guide._process(0.05)
		if problem == "" and (QuestGuide.map_target() != "" or hud._stop_map_button.visible or not guide._label.text.begins_with(errand)):
			problem = "Skip must drop the place and keep the errand: %s" % guide._label.text
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		GameState.tractor_job_changed.emit()
		return problem)


func test_drive_can_stop_leading_with_the_pad() -> String:
	var keys: PhoneKeys = PhoneKeys.new()
	var place: String = QuestGuide.map_target()
	var idea: Dictionary = GameState._idea_choice
	return await keys._in_view(Vector2i(1920, 1080), func(hud: FieldPhoneHUD) -> String:
		QuestGuide.lead_to("bram_bay")
		await _frames()
		hud.enter_keys()
		for i: int in hud._stops().size():
			if hud._stop_map_button.has_focus():
				break
			keys._pad(hud, JOY_BUTTON_DPAD_DOWN)
		var reached: bool = hud._stop_map_button.has_focus()
		if reached:
			keys._pad(hud, JOY_BUTTON_A)
		var stopped: bool = QuestGuide.map_target() == ""
		hud.leave_keys()
		QuestGuide.lead_to(place)
		GameState._idea_choice = idea
		return "" if reached and stopped and hud._stop_map_button.focus_mode == Control.FOCUS_NONE else "D-pad down and A must stop leading on Drive.")


func test_show_the_way_off_after_leading() -> String:
	return await Guide.new()._on_farm(func(farm: Node, guide: QuestGuide) -> String:
		var hud: FieldPhoneHUD = farm._hud
		var before: bool = GameSettings.show_the_way()
		GameSettings.set_show_the_way(true)
		QuestGuide.lead_to("bram_bay")
		guide._process(0.05)
		var problem: String = "" if guide.visible else "The arrow must show first."
		GameSettings.set_show_the_way(false)
		await _frames()
		guide._process(0.05)
		if problem == "" and guide.visible:
			problem = "The arrow must hide when Show the way is turned off."
		if problem == "" and (not hud._pinned_label.text.contains("Bram") or not hud._stop_map_button.visible):
			problem = "The phone must still name the place and offer Stop: %s" % hud._pinned_label.text
		hud._stop_map_button.pressed.emit()
		if problem == "" and (QuestGuide.map_target() != "" or hud._stop_map_button.visible):
			problem = "Stop must still end it."
		GameSettings.set_show_the_way(before)
		return problem)


func test_person_leaves_while_map_is_open() -> String:
	return await _clean(func() -> String:
		GameState.player_places = {HOST: [ZonePresence.FARM, 0]}
		var who: String = ""
		var gone_at: float = 0.0
		var here_at: float = 0.0
		for person: String in ["kestrel", "rick", "odile", "roz"]:
			for hour: int in 24 * 12:
				GameClock.elapsed_days = GameClock.elapsed_at_hour(1 + hour / 24, hour % 24)
				GameState.npc_rounds = {}
				if QuestGuide.where_is(person).has("at"):
					here_at = GameClock.elapsed_days
				else:
					gone_at = GameClock.elapsed_days
				if here_at > 0.0 and gone_at > 0.0:
					who = person
					break
			if who != "":
				break
			here_at = 0.0
			gone_at = 0.0
		if who == "":
			return "Nobody on the map's list ever comes and goes."
		GameClock.elapsed_days = here_at
		GameState.npc_rounds = {}
		return await _with_map(func(ui: FarmMapUI) -> String:
			ui.select_place(who)
			if ui.selected_id != who:
				return "Could not pick %s." % who
			GameClock.elapsed_days = gone_at
			GameState.npc_rounds = {}
			ui._process(0.3)
			await _frames()
			var row: Button = null
			for btn: Button in ui._row_buttons:
				if str(btn.get_meta(&"place_id")) == who:
					row = btn
			if row == null or not row.disabled or not row.text.contains(FarmMapUI.NOT_HERE):
				return "%s left, but the open map still offers them." % who
			var owner: Control = _tree().root.gui_get_focus_owner()
			if ui.selected_id == who or not owner is Button or str(owner.get_meta(&"place_id", "")) != ui.selected_id:
				return "The pick must go back to the list: %s, focus %s." % [ui.selected_id, owner]
			ui._on_lead_pressed()
			return "" if QuestGuide.map_target() != who else "The map leads to somebody who left."))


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


const DEW := "today/dew_trays"


func test_today_has_its_own_outline_and_legend_word() -> String:
	if FarmMapUI.KINDS != ["quest", "home", "work", "travel", "water", "people", "today"] or FarmMapUI.KIND_LABELS.today != "Today":
		return "Keep the signs in order, your quest first and Today last."
	var square := FarmMapUI._MapCanvas.outline("today")
	if square.size() != 4 or not Geometry2D.is_point_in_polygon(Vector2(0.8, 0.8), square):
		return "Today's square needs four corners."
	for kind: String in FarmMapUI.KINDS:
		if kind != "today" and FarmMapUI._MapCanvas.outline(kind) == square:
			return "The square also means " + kind
	return ""


func _today_farm() -> void:
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	GameState.set_world_seed(384)
	GameState.tractor_job = GameState.TRACTOR_JOB_DONE
	GameState.quest_state = {}
	GameState.player_quest_state = {}
	GameState.player_places = {HOST: [ZonePresence.FARM, 0]}
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 11)
	Guide.new()._stand(Vector2.ZERO)


func _heading_count(ui: FarmMapUI, words: String) -> int:
	var count := 0
	for child: Node in ui._list_box.get_children():
		if child is Label and child.text == words:
			count += 1
	return count


func test_today_tracks_books_and_morning_without_losing_the_pick() -> String:
	return await _clean(func() -> String:
		_today_farm()
		return await _with_map(func(ui: FarmMapUI) -> String:
			ui.select_place(DEW)
			await _frames(4)
			var first := ui._selected_row()
			if first.id != DEW or first.left < 2 or _heading_count(ui, "Today") != 1:
				return "Expected the open trays under one heading."
			var calls := TodaySpots.place_calls
			var pages := TodaySpots.builds
			for i: int in 12:
				ui._process(0.26)
			if calls != TodaySpots.place_calls or pages != TodaySpots.builds:
				return "An unchanged quarter-second look dealt the games again."
			var slot: int = first.places.keys()[0]
			GameState.dew_trays = {"day": 3, "done": {HOST: [slot]}}
			GameState.dew_trays_changed.emit()
			ui._process(0.26)
			await _frames(4)
			var picked := ui._selected_row()
			var owner: Button = _tree().root.gui_get_focus_owner() as Button
			if ui.selected_id != DEW or owner == null or owner.get_meta(&"place_id", "") != DEW:
				return "The remaining trays lost focus."
			if owner.text != "Dew trays, %d of %d left" % [first.left - 1, first.total] or slot in picked.places:
				return "A finished tray kept its mark or count."
			if ui._status_label.text != picked.line or not ui._scroll.get_global_rect().grow(1).encloses(owner.get_global_rect()):
				return "The picked tray or its line disappeared."
			GameClock.elapsed_days += 1.0
			ui._process(0.26)
			await _frames(4)
			picked = ui._selected_row()
			if picked.id != DEW or picked.places == first.places or picked.places != TodaySpots.row(GameState, HOST, 4, DEW).places:
				return "The marks did not move with the day."
			for game: Dictionary in TodaySpots.read(GameState, HOST, 4).rows:
				GameState.set(game.id.trim_prefix(TodaySpots.PREFIX), {"day": 4, "done": {HOST: game.places.keys()}})
			ui._process(0.26)
			await _frames(4)
			owner = _tree().root.gui_get_focus_owner() as Button
			if owner == null or owner.disabled or owner.get_meta(&"place_id", "") != ui.selected_id or ui.selected_id == DEW:
				return "Finishing the last game stranded focus."
			if _heading_count(ui, FarmMapUI.ALL_DONE) != 1 or _heading_count(ui, "Today") != 1:
				return "The last turn needs a warm word."
			ui._refresh({"rows": [], "finished": false})
			return "" if not _heading_count(ui, "Today") else "Nothing opened, but Today has a heading."))


func test_today_mark_picks_the_row_but_gives_way_to_a_place() -> String:
	return await _clean(func() -> String:
		_today_farm()
		return await _with_map(func(ui: FarmMapUI) -> String:
			var rect := FarmMapGround.land_rect(ui._canvas.size)
			var home: Dictionary = ui._rows[0]
			var free := Vector2(95, 95)
			var sample := {"id": DEW, "kind": "today", "present": true, "name": "Dew trays",
				"places": {0: home.at, 1: free}, "line": "Tilt the dew tray."}
			ui._rows.assign([home, sample])
			ui._rebuild_list()
			ui._canvas._pick_near(FarmMapUI.world_to_map(free, rect))
			if ui.selected_id != DEW:
				return "The second mark did not pick the trays."
			ui._canvas._pick_near(FarmMapUI.world_to_map(home.at, rect))
			return "" if ui.selected_id == home.id else "A tray hid the farm."))


func test_lead_keeps_the_map_open_for_a_missing_pose_or_closed_game() -> String:
	return await _clean(func() -> String:
		_today_farm()
		if not QuestGuide.lead_to("bram_bay"):
			return "Could not start the earlier lead."
		return await _with_map(func(ui: FarmMapUI) -> String:
			ui.select_place(DEW)
			if ui.selected_id != DEW or ui._lead_button.disabled:
				return "No tray to lead to."
			CoopWalkers.out.erase(HOST)
			GameState.rover_transforms.erase(GameState.rover_for(HOST))
			ui._lead_button.pressed.emit()
			if ui._closing or ui.selected_id != DEW or QuestGuide.map_target() != "bram_bay":
				return "Without a pose the map must wait for another try."
			Guide.new()._stand(Vector2.ZERO)
			GameState.dew_trays = {"day": 3, "done": {HOST: ui._selected_row().places.keys()}}
			ui._lead_button.pressed.emit()
			if ui._closing or ui.selected_id == DEW or ui._rows.any(func(row: Dictionary) -> bool: return row.id == DEW):
				return "Lead closed the map or kept the stale row."
			if QuestGuide.map_target() != "bram_bay" or not ui._stop_button.visible:
				return "The earlier lead must still be available to stop."
			return ""))


func test_today_nearest_at_press_then_arrival_completion_or_morning() -> String:
	return await _clean(func() -> String:
		_today_farm()
		var cam := IsoCamera.new()
		var walker := Node3D.new()
		_tree().root.add_child(walker)
		_tree().root.add_child(cam)
		cam.target = walker
		var guide := QuestGuide.make(null, cam)
		_tree().root.add_child(guide)
		var problem := await _with_map(func(ui: FarmMapUI) -> String:
			var game := TodaySpots.row(GameState, HOST, 3, DEW)
			var slots: Array = game.places.keys()
			var a: Vector2 = game.places[slots[0]]
			var b: Vector2 = game.places[slots[1]]
			Guide.new()._stand(a)
			ui.select_place(DEW)
			Guide.new()._stand(b)
			ui._on_lead_pressed()
			if QuestGuide.map_target() != DEW or QuestGuide.where_is(DEW).get("at") != b:
				return "Lead used the position at selection."
			Guide.new()._stand(a)
			walker.position = Vector3(a.x, 0, a.y)
			await _frames()
			guide._process(0.05)
			if QuestGuide.where_is(DEW).get("at") != b or QuestGuide.map_target() == "" or not guide.visible:
				return "The arrow jumped to a nearer tray."
			walker.position = Vector3(b.x, 0, b.y)
			guide._process(0.05)
			if QuestGuide.map_target() != "" or guide.visible:
				return "The arrow stayed after arrival."
			QuestGuide.lead_to(DEW)
			GameState.dew_trays = {"day": 3, "done": {FRIEND_A: [slots[0]]}}
			guide._process(0.05)
			if QuestGuide.map_target() != DEW:
				return "A friend's own turn took ours away."
			GameState.dew_trays.done[HOST] = [slots[0]]
			GameState.dew_trays_changed.emit()
			guide._process(0.05)
			if QuestGuide.map_target() != "" or guide.visible:
				return "A finished slot sent us to another one."
			# A friend's cart can close our chosen pot without changing our book.
			QuestGuide.lead_to("today/pollen_puffs")
			var pot := QuestGuide.where_is(QuestGuide.map_target())
			if not pot.has("at"):
				return "No pot to cover."
			walker.position = Vector3(pot.at.x + 12.0, 0, pot.at.y)
			GameState.carts[FRIEND_A] = {"at": Transform3D(Basis.IDENTITY, GolfCart.ground(GameState, pot.at)), "used": 0.0}
			GameState.carts_changed.emit()
			guide._process(0.05)
			if QuestGuide.map_target() != "" or guide.visible:
				return "The arrow stayed on the covered pot."
			GameState.carts.clear()
			GameState.carts_changed.emit()
			QuestGuide.lead_to(DEW)
			if QuestGuide.where_is(DEW).get("at") == a:
				return "Lead picked the closest finished tray."
			GameClock.elapsed_days += 1.0
			guide._process(0.05)
			return "" if QuestGuide.map_target() == "" and not guide.visible else "Yesterday's arrow stayed.")
		guide.free()
		cam.free()
		walker.free()
		return problem)


func test_today_phone_size_keys_and_stick() -> String:
	return await _clean(func() -> String:
		_today_farm()
		var root := _tree().root
		var kept := root.size
		var base := root.content_scale_size
		var aspect := root.content_scale_aspect
		root.size = Vector2i(960, 540)
		var problem: String = await Text.new()._at(1.25, func() -> String:
			GameSettings.fill(root)
			var kept_list := Pads.list
			Pads.list = func() -> Array[int]: return [0]
			Input.parse_input_event(_stick(JOY_AXIS_LEFT_Y, 0.85))
			Input.parse_input_event(_stick(JOY_AXIS_LEFT_X, 0.85))
			Input.flush_buffered_events()
			var issue := await _with_map(_today_keys)
			Input.parse_input_event(_stick(JOY_AXIS_LEFT_Y, 0.0))
			Input.parse_input_event(_stick(JOY_AXIS_LEFT_X, 0.0))
			Input.flush_buffered_events()
			Pads.list = kept_list
			return issue)
		root.size = kept
		root.content_scale_size = base
		root.content_scale_aspect = aspect
		return problem)


func _today_keys(ui: FarmMapUI) -> String:
	var picked := ui.selected_id
	var focused := ui.get_viewport().gui_get_focus_owner()
	ui._input(_stick(JOY_AXIS_LEFT_Y, 0.95))
	ui._input(_stick(JOY_AXIS_LEFT_X, 0.95))
	if ui.selected_id != picked or focused == null or not focused.has_focus():
		return "A stick held at open moved the pick or the focus."
	ui._input(_stick(JOY_AXIS_LEFT_Y, 0.0))
	ui._input(_stick(JOY_AXIS_LEFT_X, 0.0))
	var issue := await _legend_fits(ui)
	if issue != "":
		return issue
	for pad: bool in [false, true]:
		ui._focus_first()
		for i: int in ui._row_buttons.size():
			if pad:
				ui._input(_stick(JOY_AXIS_LEFT_Y, 0.85))
				ui._input(_stick(JOY_AXIS_LEFT_Y, 0.0))
			else:
				ui._input(_action(&"ui_down"))
		await _frames(5)
		var last: Button = ui._row_buttons.back()
		var screen := Rect2(Vector2.ZERO, ui.get_viewport().get_visible_rect().size).grow(1)
		if not last.has_focus() or not ui.selected_id.begins_with(TodaySpots.PREFIX):
			return "Could not reach the last game."
		if not ui._scroll.get_global_rect().grow(1).encloses(last.get_global_rect()):
			return "The last game is cut off."
		if ui._status_label.text != ui._selected_row().line or ui._status_label.get_visible_line_count() < ui._status_label.get_line_count():
			return "The game's line is missing or cut off."
		for item: Control in [last, ui._status_label, ui._lead_button, ui._close_button]:
			if not screen.encloses(item.get_global_rect()):
				return "Off the small screen: " + str(item.name)
			if item is Button:
				var ring := item.get_theme_stylebox(&"focus") as StyleBoxFlat
				if ring == null or ring.draw_center or ring.shadow_size:
					return "The focus ring must leave the words clear."
		for key: Button in [ui._lead_button, ui._close_button]:
			if pad:
				ui._input(_stick(JOY_AXIS_LEFT_X, 0.85))
				ui._input(_stick(JOY_AXIS_LEFT_X, 0.0))
			else:
				ui._input(_action(&"ui_right"))
			if not key.has_focus():
				return "Could not reach " + key.text
	return ""


## The dome's picture is larger than a marker: it stands between the roads, never on one.
func test_the_dome_hides_no_road() -> String:
	var foot: Vector2 = FarmMapGround._dome_foot()
	var wide: float = FarmMapGround.DOME_M
	var half: float = FarmMapGround.ROAD_M * 0.5 + FarmMapGround.ROAD_EDGE_M
	var base := Rect2(foot + Vector2(-wide - 1.0, -0.6), Vector2(wide * 2.0 + 2.0, 2.4))
	for line: PackedVector2Array in FarmMapGround.shapes()["roads"]:
		for i: int in line.size() - 1:
			for step: int in 9:
				var at: Vector2 = line[i].lerp(line[i + 1], step / 8.0)
				if at.distance_to(at.clamp(base.position, base.end)) < half or (at.y <= foot.y and at.distance_to(foot) < wide + half):
					return "The dome is drawn over a road at %s." % at
	return ""


## With the day's small marks all around the field, the picked name still keeps off the field and the dome.
func test_the_picked_name_covers_neither_field_nor_dome() -> String:
	return await _clean(func() -> String:
		_today_farm()
		var was: Vector2i = _tree().root.size
		var out: String = ""
		for window: Vector2i in [Vector2i(844, 390), Vector2i(1280, 720)]:
			_tree().root.size = window
			GameSettings.fill(_tree().root)
			var problem: String = await _with_map(func(ui: FarmMapUI) -> String:
				ui.select_place("farm")
				var late: String = await Phones._until_the_phone_looks([ui])
				if late != "":
					return late
				var canvas: FarmMapUI._MapCanvas = ui._canvas
				if canvas.last_label_rects.is_empty():
					return "The map names nothing."
				var name_box: Rect2 = canvas.last_label_rects[0]
				for picture: Rect2 in canvas._pictures:
					if picture.grow(-0.5).intersects(name_box):
						return "At %s the name at %s covers the picture at %s." % [window, name_box, picture]
				return "" if Rect2(Vector2.ZERO, canvas.size).encloses(name_box) else "The name leaves the map at %s." % window)
			if problem != "":
				out = problem
				break
		_tree().root.size = was
		GameSettings.fill(_tree().root)
		return out)
