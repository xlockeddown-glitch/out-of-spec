extends RefCounted
## The pairing tank as the player meets it: the tank in the dome, its panel, who is home, and
## Kestrel's sell button. Runs on the GameState autoload and puts it back.

const StateHelper = preload("res://tests/test_planboard_kestrel_ui.gd")
const CURLY: String = "curlyhair"
const COBALT: String = "cobalt_sentinel"
const WEAVER: String = "crystal_weaver"


func test_needle_tips_read_on_both_gauge_cards() -> String:
	const Paper := preload("res://tests/test_paper_pages.gd")
	if Paper._contrast(PairingUI.ClimateStrip.NEEDLE_ON_TRACK, PairingUI.ClimateStrip.TRACK) < Paper.READS:
		return "The needle needs to show on the dark track."
	for face: Color in [PaperTheme.PEACH, PaperTheme.BLUE]:
		var paper := PaperTheme.pastel_box(face).bg_color
		if Paper._contrast(PairingUI.ClimateStrip.NEEDLE, paper) < Paper.READS:
			return "The end of the needle disappears against the gauge card."
	return ""


func _calibrated() -> String:
	GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
	GameState.pairing_state = Pairing.clean()
	GameState.enclosures = {}
	GameState.owned_standards["field_meter_dc"] = 1
	for id: String in GameState.standard_ids():
		GameState.get_sensor(id).error = 0.0
		GameState.get_sensor(id).cal_due_day = 900
		GameState.certificates[id] = { "id": "TEST-1", "standard_id": id, "day": 1, "due_day": 900 }
	GameState.last_molts.clear()
	for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
		if not GameState.calibrate(id).get("traceable", false):
			return "Setup: the %s must calibrate." % id
		GameState.get_sensor(id).cal_due_day = 900
	return ""


## Everything the panel shows as text.
func _all_text(node: Node) -> String:
	var out: String = ""
	for child: Node in node.find_children("*", "", true, false):
		if child is Label or child is Button:
			out += str(child.get("text")) + "\n"
	return out.replace(PlayerText.NO_BREAK_SPACE, " ")


func _pick(panel: PairingUI, id: String) -> void:
	for i: int in panel._mother.item_count:
		if panel._mother.get_item_metadata(i) == id:
			panel._mother.select(i)
	panel._on_picked()


## Beside the pairing page the dome's reading card is paper, and the old dark panel comes back after.
func test_the_readings_match_the_paper_while_pairing_is_open() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		var problem: String = _calibrated()
		if problem != "":
			return problem
		GameState.catch_species(COBALT)
		GameState.catch_species(WEAVER)
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var held: Array = [root.size, root.content_scale_size]
		root.size = Vector2i(844, 390)
		root.content_scale_size = GameSettings.units_for(Vector2i(844, 390))
		var dome: Node = (load("res://scenes/dome_interior.tscn") as PackedScene).instantiate()
		root.add_child(dome)
		for i: int in 4:
			await root.get_tree().process_frame
		var card := dome.get_node("UI/StatusPanel") as PanelContainer
		var panel := dome.get_node("UI/PairingUI") as PairingUI
		var original: StyleBox = card.get_theme_stylebox(&"panel")
		var clock := dome.get_node("UI/StatusPanel/VBox/ClockLabel") as Label
		var original_ink: Color = clock.get_theme_color(&"font_color")
		panel.open()
		for i: int in 4:
			await root.get_tree().process_frame
		var opened: bool = panel.is_visible_in_tree()
		var paper := card.get_theme_stylebox(&"panel") as StyleBoxFlat
		var light: bool = paper != null and paper.bg_color == NotebookPaper.PAPER
		var bright: String = ""
		for node: Node in card.find_children("*", "Label", true, false):
			var ink: Color = (node as Label).get_theme_color(&"font_color")
			if ink.get_luminance() > 0.45:
				bright = (node as Label).text.left(40)
				break
		panel.hide()
		for i: int in 3:
			await root.get_tree().process_frame
		var restored: bool = card.get_theme_stylebox(&"panel") == original and clock.get_theme_color(&"font_color") == original_ink
		dome.free()
		root.size = held[0]
		root.content_scale_size = held[1]
		if not opened:
			return "The pairing page did not open."
		if not light:
			return "The card stays dark beside the pairing page."
		if bright != "":
			return "Bright ink on the paper card: %s" % bright
		return "" if restored else "The reading card did not recover its style after the page closed.")


func test_the_tank_and_its_panel_from_click_to_sac() -> String:
	return await StateHelper.new()._with_state(_check_dome)


func _check_dome() -> String:
	var problem: String = _calibrated()
	if problem != "":
		return problem
	GameState.catch_species(COBALT)
	GameState.catch_species(WEAVER)
	var dome: Node = (load("res://scenes/dome_interior.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(dome)
	var out: String = await _in_dome(dome)
	dome.free()
	return out


func _in_dome(dome: Node) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var tank: PairingTank = dome.get_node("PairingTank")
	var panel: PairingUI = dome.get_node("UI/PairingUI")
	# The plush stands in for the scene's rig, which stays hidden behind it.
	var rig: Node3D = dome.get_node("SentinelTank/Tarantula/Rig")
	var sentinel := dome.get_node_or_null("SentinelTank/Tarantula/PlushSpider") as PlushSpider
	if sentinel == null or rig.visible:
		return "The Sentinel's tank shows its plush, and only that."
	if panel.visible or tank._sac.visible or tank._pair.get_child_count() != 0 or not sentinel.is_visible_in_tree():
		return "An empty tank shows nobody."
	tank.click.activate()
	if not panel.visible or panel._picked() != CURLY or not panel._mother.has_focus():
		return "The click opens the panel on the dome's own tarantula, got %s." % panel._picked()
	if not _all_text(panel).contains("Dr. Lin: Yours are all girls") or not _all_text(panel).contains("Window (66.8 to 69.2) %") or not _all_text(panel).contains("Window (24.2 to 26.8) °C"):
		return "The panel must show Dr. Lin's word and the window: %s" % _all_text(panel)
	if not _all_text(panel).contains("a mate of her own kind") or not _all_text(panel).contains("with a male on loan"):
		return "It says how real ones do it: %s" % _all_text(panel)
	# The true climate is nowhere on it: a hidden error changes no word.
	var before: String = _all_text(panel)
	GameState.hygrometer.error += 1.4
	panel._refresh()
	if _all_text(panel) != before or not before.contains("U = 0.82 percentage points (k = 2)"):
		return "The panel must show the reading and U, and nothing that moves with the true error."
	GameState.hygrometer.error -= 1.4
	GameState.set_tag_out(GameState.HYGROMETER_ID, true)
	if not _all_text(panel).contains("RELATIVE HUMIDITY   reading --") or not _all_text(panel).contains("is tagged DO NOT USE"):
		return "A tagged hygrometer has no reading to show: %s" % _all_text(panel)
	GameState.set_tag_out(GameState.HYGROMETER_ID, false)
	panel._start.pressed.emit()
	if GameState.pairing_state["stage"] != "" or not panel._result.text.contains("inside its window"):
		return "The sliders start outside the window, so the first press must be refused: '%s'." % panel._result.text
	(panel._gauges[Pairing.HUMIDITY]["slider"] as HSlider).value = 68.0
	(panel._gauges[Pairing.TEMPERATURE]["slider"] as HSlider).value = 25.5
	if (panel._gauges[Pairing.HUMIDITY]["title"] as Label).get_theme_color(&"font_color") != PairingUI.TEAL:
		return "A reading inside the window turns teal."
	# No window: the Crystal Weaver on a plain calibration.
	_pick(panel, WEAVER)
	if not _all_text(panel).contains("No window is left. A better calibration opens one."):
		return "One without a window must say what would open it."
	_pick(panel, CURLY)
	(panel._gauges[Pairing.HUMIDITY]["slider"] as HSlider).value = 68.0
	(panel._gauges[Pairing.TEMPERATURE]["slider"] as HSlider).value = 25.5
	panel._start.pressed.emit()
	await tree.process_frame
	if GameState.pairing_state["stage"] != Pairing.COURTING or not is_equal_approx(GameState.pairing_state["set_humidity_pct"], 68.0):
		return "Inside both windows the press starts it: '%s' %s." % [panel._result.text, GameState.pairing_state]
	if panel._start.visible or not panel._mother.disabled or (panel._gauges[Pairing.HUMIDITY]["slider"] as HSlider).editable or not _all_text(panel).contains("Mating, 6 hours left"):
		return "A running pairing can't be changed, and shows the days left."
	if not sentinel.is_visible_in_tree() or rig.visible or tank._pair.get_child_count() != 2 or not tank.click.hint.contains("Mating"):
		return "She and the male on loan are in the pairing tank, and the farm's Sentinel is at home."
	if not tank._pair.get_children().all(func(one: Node) -> bool: return one is PlushSpider and (one as PlushSpider).is_visible_in_tree()):
		return "Both in the pairing tank are plush ones, and in sight."
	var him: Node3D = tank._pair.get_child(1)
	if him.scale.x >= (tank._pair.get_child(0) as Node3D).scale.x:
		return "A grown male is the slighter one."
	var main_spider: Node3D = dome.get_node("Terrarium").get(&"tarantula")
	if main_spider.get_children().any(func(part: Node) -> bool: return part is Node3D and (part as Node3D).visible):
		return "The Curlyhair is not in its own tank either."
	GameState.pairing_state["stage"] = Pairing.GRAVID
	GameState.pairing_changed.emit()
	if tank._pair.get_child_count() != 1 or tank._sac.visible or not _all_text(panel).contains("he has gone home") or not _all_text(panel).contains("A molt would shed it"):
		return "Once they have mated he leaves, and she has the tank: %s" % _all_text(panel)
	if not tank._pair.get_child(0) is PlushSpider or not (tank._pair.get_child(0) as PlushSpider).is_visible_in_tree():
		return "She is in sight in the pairing tank when he has gone home."
	GameState.pairing_state["stage"] = Pairing.SAC
	GameState.pairing_changed.emit()
	if not tank._sac.visible or tank._pair.get_child_count() != 1 or not _all_text(panel).contains("She guards it and turns it"):
		return "The egg sac must show."
	if not tank._pair.get_child(0) is PlushSpider or not (tank._pair.get_child(0) as PlushSpider).is_visible_in_tree():
		return "She is in sight beside her egg sac."
	GameState.pairing_state.merge({ "stage": "", "parents": [], "slings": { CURLY: 2, "cobalt_sentinel+curlyhair": 4 } }, true)
	GameState.pairing_changed.emit()
	if tank._sac.visible or tank._pair.get_child_count() != 0 or not tank._shelf.visible or _on_the_shelf(tank._shelf) != 6 or not sentinel.is_visible_in_tree() or rig.visible:
		return "After the hatching she is home and six young are on the shelf."
	if not main_spider.get_children().any(func(part: Node) -> bool: return part is Node3D and (part as Node3D).visible):
		return "The Curlyhair must be back in its own tank."
	var back: Array[Node] = main_spider.get_children().filter(func(part: Node) -> bool: return part is Node3D and (part as Node3D).visible)
	if back.size() != 1 or not back[0] is PlushSpider or not (back[0] as PlushSpider).is_visible_in_tree():
		return "One spider is back in the Curlyhair's tank, her plush, not %s." % str(back)
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	tree.root.push_input(esc)
	return "" if not panel.visible else "Esc closes the panel."


## Nobody needs a second tarantula: the first one is enough.
func test_the_panel_with_the_first_tarantula_alone() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		var problem: String = _calibrated()
		var panel := PairingUI.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(panel)
		panel.open()
		if problem == "" and (panel._start.disabled or panel._mother.item_count != 1):
			problem = "The Curlyhair can have a clutch from the start: %s" % _all_text(panel)
		panel.free()
		return problem)


func test_every_species_has_a_look_in_the_tank() -> String:
	for id: String in Array(GameState.CATCHABLE).map(func(name: StringName) -> String: return String(name)) + [CURLY]:
		var spider: Node3D = PairingTank.spider(id)
		if not spider is PlushSpider or not PlushLooks.has_look(id) or (spider as PlushSpider).species != id:
			return "%s needs its own look." % id
		spider.free()
	return ""


func _open_panel() -> PairingUI:
	var panel := PairingUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(panel)
	panel.open()
	return panel


func _slider(panel: PairingUI, quantity: String) -> HSlider:
	return panel._gauges[quantity]["slider"]


## Another player starts her clutch while this panel is open on a different slider.
func test_a_panel_left_open_shows_the_set_points_when_a_clutch_starts() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		var problem: String = _calibrated()
		if problem != "":
			return problem
		var panel: PairingUI = _open_panel()
		_slider(panel, Pairing.HUMIDITY).value = 67.0
		GameState.pairing_changed.emit()
		if not is_equal_approx(_slider(panel, Pairing.HUMIDITY).value, 67.0):
			panel.free()
			return "Nothing has started, so the slider the player is choosing stays put."
		problem = GameState.start_pairing(CURLY, 25.5, 68.0)
		var out: String = ""
		if problem != "":
			out = "Setup: " + problem
		elif not is_equal_approx(_slider(panel, Pairing.HUMIDITY).value, 68.0) or not is_equal_approx(_slider(panel, Pairing.TEMPERATURE).value, 25.5):
			out = "The panel must show the set points, got %s and %s." % [_slider(panel, Pairing.HUMIDITY).value, _slider(panel, Pairing.TEMPERATURE).value]
		elif not _all_text(panel).contains("reading 68.0 %") or not _all_text(panel).contains("reading 25.5 °C"):
			out = "The titles must read the set points: %s" % _all_text(panel)
		panel.free()
		return out)


## The hygrometer's drift can end a choosy clutch, so the panel says by when to calibrate again.
func test_the_panel_says_when_to_calibrate_again_for_a_choosy_mother() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		var problem: String = _calibrated()
		if problem != "":
			return problem
		GameState.catch_species(COBALT)
		var panel: PairingUI = _open_panel()
		var line: String = "It drifts about 0.30 percentage points a day, so calibrate it again %s."
		var hygrometer: DriftingSensor = GameState.get_sensor(GameState.HYGROMETER_ID)
		var today: int = hygrometer.last_cal_day
		var now: float = GameClock.elapsed_days
		var out: String = ""
		_pick(panel, CURLY)
		if _all_text(panel).contains("drifts about"):
			out = "Her clutch outlasts the drift: no line for the Curlyhair."
		_pick(panel, COBALT)
		_slider(panel, Pairing.HUMIDITY).value = 80.0
		# The drift counts from the calibration, not from the start of the clutch.
		for row: Array in [[0, "by about day %d" % (today + 4)], [2, "by about day %d" % (today + 4)], [5, "now"]]:
			GameClock.elapsed_days = now + float(row[0])
			panel._refresh()
			if out == "" and not _all_text(panel).contains(line % row[1]):
				out = "Calibrated %d days ago, the Cobalt Sentinel's panel must say '%s': %s" % [row[0], line % row[1], _all_text(panel)]
		GameClock.elapsed_days = now
		# The game's canvas is 1920 x 1080 whatever the window; a 1280 x 720 window scales it down.
		panel.size = Vector2(1920, 1080)
		await (Engine.get_main_loop() as SceneTree).process_frame
		await (Engine.get_main_loop() as SceneTree).process_frame
		var box: Control = panel.get_child(0).get_child(0)
		if out == "" and not Rect2(0, 0, 1920, 1080).encloses(box.get_global_rect()):
			out = "The panel must fit the canvas, got %s." % box.get_global_rect()
		panel.free()
		return out)


func test_the_tank_stands_clear_of_the_rounds_and_the_other_props() -> String:
	var dome: Node = (load("res://scenes/dome_interior.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(dome)
	var tank: Node3D = dome.get_node("PairingTank")
	var spot := Rect2(tank.position.x - PairingTank.STAND_SIZE.x / 2.0, tank.position.z - PairingTank.STAND_SIZE.z / 2.0, PairingTank.STAND_SIZE.x, PairingTank.STAND_SIZE.z)
	var problem: String = ""
	if spot.position.y < -3.85 or not spot.intersection(Rect2(-6.85, -3.85, 13.7, 9.7)).is_equal_approx(spot):
		problem = "The tank must stand inside the walls: %s." % spot
	for who: Dictionary in DataManager.get_raw(&"npc_rounds")["characters"]:
		var route: Array = who["route"]
		for i: int in route.size():
			var next: Array = route[(i + 1) % route.size()]
			if route[i][0] != "dome" or next[0] != "dome":
				continue
			for step: int in 21:
				var at := Vector2(route[i][1], route[i][2]).lerp(Vector2(next[1], next[2]), step / 20.0)
				if spot.grow(0.35).has_point(at):
					problem = "Someone's rounds pass through the tank at %s." % at
	dome.free()
	return problem


func test_kestrels_sell_button() -> String:
	var helper := StateHelper.new()
	return await helper._with_kestrel(func(case_ui: KestrelUI) -> String:
		GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
		GameState.pairing_state = Pairing.clean()
		case_ui.open()
		if case_ui._sell_button.visible:
			return "With no slings there is nothing to sell."
		GameState.pairing_state["slings"] = { CURLY: 6 }
		GameState.pairing_changed.emit()
		var credits: int = GameState.credits
		if not case_ui._sell_button.visible or case_ui._sell_button.text != "SELL 6 SLINGS FROM YOUR PAIRING TANK  (72 CR)":
			return "The slings must be on offer: '%s'." % case_ui._sell_button.text
		case_ui._sell_button.grab_focus()  # as a click or a pad does
		var refused: String = await helper._press(case_ui._sell_button)
		if refused != "" or GameState.credits != credits or not case_ui._sell_button.text.begins_with("PRESS AGAIN") or not case_ui._sell_button.has_focus():
			return "The first press only arms it: %s '%s'." % [refused, case_ui._sell_button.text]
		refused = await helper._press(case_ui._sell_button)
		if refused != "" or GameState.credits != credits + 72 or case_ui._sell_button.visible or Pairing.sling_count(GameState) != 0:
			return "The second press sells them all: %s, %d CR." % [refused, GameState.credits - credits]
		return "")


## Ryan, Dec 22: three times her leg span, along the ground for one that lives on it, upward for a climber.
func test_every_mother_has_room_for_three_leg_spans() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		var tank := PairingTank.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(tank)
		var problem: String = ""
		for species: Dictionary in DataManager.get_records(GameState.SPECIES_TABLE):
			for stage: String in [Pairing.COURTING, Pairing.SAC]:
				GameState.pairing_state.merge({ "stage": stage, "parents": [species["id"]] }, true)
				tank.refresh()
				# The home drawn now: the last one goes at the end of the frame.
				var glass: Node3D = (tank.get_node("TankModel") as ModelSlot)._model
				var walls: AABB = _box(glass, ["glass"])
				var bed: float = _box(glass, ["substrate"]).end.y
				var climbs: bool = TankRoom.habit_of(species["id"]) == TankRoom.Habit.TREE
				var room: float = walls.end.y - bed if climbs else _box(glass, ["substrate"]).size.x
				for i: int in tank._pair.get_child_count():
					var one: Node3D = tank._pair.get_child(i)
					# Measured as she stands flat.
					var turned: Vector3 = one.rotation
					one.rotation = Vector3.ZERO
					var span: float = TankRoom.leg_span(one)
					one.rotation = turned
					if span <= 0.1 or room < span * 3.0 - 0.001:
						problem = "%s, %s: %.2f leg spans of room." % [species["id"], "she" if i == 0 else "he", room / span]
					var body: AABB = _box(one)
					if not walls.grow(0.001).encloses(AABB(Vector3(body.position.x, walls.position.y, body.position.z), Vector3(body.size.x, 0.01, body.size.z))):
						problem = "%s reaches out of the tank: %s in %s." % [species["id"], body, walls]
					if climbs and i == 0:
						# She lies on its ridges, so the highest one behind her counts.
						var bark: float = -INF
						for across: float in [0.1, 0.3, 0.5, 0.7, 0.9]:
							var seen: Vector3 = _first(glass, "hide", Vector3(body.position.x + body.size.x * across, body.get_center().y, 9.0), Vector3.FORWARD)
							if seen.is_finite():
								bark = maxf(bark, seen.z)
						if absf(body.position.z - bark) > 0.012 or body.position.y < bed + 0.1 or body.end.y > walls.end.y:
							problem = "%s belongs on her cork: she is at %s, the bark ends at %s." % [species["id"], body, bark]
					elif not climbs or i == 1:
						# The soil right under the middle of it: snow and moss stand up along the glass.
						var soil: float = _first(glass, "substrate", body.get_center() + Vector3.UP, Vector3.DOWN).y
						if absf(body.position.y - soil) > 0.008:
							problem = "%s must stand on the bed: the feet are at %.3f m, the bed at %.3f m." % [species["id"], body.position.y, soil]
				if climbs != TankRoom.is_tree(tank._tank) or not walls.encloses(_box(tank._sac)):
					problem = "%s: bark for climbers only, and the sac inside the tank." % species["id"]
				if tank._pair.get_child_count() == 2 and _box(tank._pair.get_child(0)).intersects(_box(tank._pair.get_child(1)).grow(-0.02)):
					problem = "%s: the two stand in each other." % species["id"]
		tank.free()
		return problem)


## Where a look from `from` first meets this part of the tank. Worked out in the drawing's own voxels: in
## the world its triangles are too small for the ray test.
func _first(glass: Node3D, part: String, from: Vector3, way: Vector3) -> Vector3:
	var mesh := glass.find_child(part, true, false) as MeshInstance3D
	var faces: PackedVector3Array = mesh.mesh.get_faces()
	var start: Vector3 = mesh.to_local(from)
	var along: Vector3 = mesh.to_local(from + way) - start
	var out: Vector3 = Vector3.INF
	for i: int in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(start, along, faces[i], faces[i + 1], faces[i + 2])
		if hit is Vector3 and from.distance_to(mesh.to_global(hit)) < from.distance_to(out):
			out = mesh.to_global(hit)
	return out


## The box around what `node` draws, in the world: every part, or the ones named.
func _box(node: Node3D, only: Array[String] = []) -> AABB:
	var out := AABB()
	var first: bool = true
	for part: Node in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
		if (part as MeshInstance3D).mesh == null or not (only.is_empty() or String(part.name) in only):
			continue
		# Its own corners: a model's stored box can be larger than what it draws.
		for corner: Vector3 in (part as MeshInstance3D).mesh.get_faces():
			var at: Vector3 = (part as MeshInstance3D).global_transform * corner
			out = AABB(at, Vector3.ZERO) if first else out.expand(at)
			first = false
	return out


## How many young the shelf shows.
func _on_the_shelf(shelf: BabyShelf) -> int:
	var count: int = 0
	for batch: MultiMeshInstance3D in shelf.find_children("*", "MultiMeshInstance3D", true, false):
		count += batch.multimesh.instance_count
	return count
