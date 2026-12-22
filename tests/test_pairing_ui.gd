extends RefCounted
## The pairing tank as the player meets it: the tank in the dome, its panel, who is home, and
## Kestrel's sell button. Runs on the GameState autoload and puts it back.

const StateHelper = preload("res://tests/test_planboard_kestrel_ui.gd")
const CURLY: String = "curlyhair"
const COBALT: String = "cobalt_sentinel"
const RUNNER: String = "banded_regolith_runner"


func _calibrated() -> String:
	GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
	GameState.pairing_state = Pairing.clean()
	GameState.enclosures = {}
	GameState.owned_standards["field_meter_dc"] = 1
	for id: String in GameState.standard_ids():
		GameState.get_sensor(id).error = 0.0
		GameState.get_sensor(id).cal_due_day = 900
		GameState.certificates[id] = { "id": "TEST-1", "standard_id": id, "day": 1, "due_day": 900 }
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


func test_the_tank_and_its_panel_from_click_to_sac() -> String:
	return await StateHelper.new()._with_state(_check_dome)


func _check_dome() -> String:
	var problem: String = _calibrated()
	if problem != "":
		return problem
	GameState.catch_species(COBALT)
	GameState.catch_species(RUNNER)
	var dome: Node = (load("res://scenes/dome_interior.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(dome)
	var out: String = await _in_dome(dome)
	dome.free()
	return out


func _in_dome(dome: Node) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var tank: PairingTank = dome.get_node("PairingTank")
	var panel: PairingUI = dome.get_node("UI/PairingUI")
	var rig: Node3D = dome.get_node("SentinelTank/Tarantula/Rig")
	if panel.visible or tank._sac.visible or tank._pair.get_child_count() != 0 or not rig.visible:
		return "An empty tank shows nobody."
	tank.click.activate()
	if not panel.visible or panel._pair() != [CURLY, COBALT] or not panel._first.has_focus():
		return "The click opens the panel on the first pair to try, got %s." % [panel._pair()]
	if not _all_text(panel).contains("Dr. Lin: Start with the Curlyhair") or not _all_text(panel).contains("Window (75.9 to 78.1) %"):
		return "The panel must show Dr. Lin's word and the window: %s" % _all_text(panel)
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
	(panel._gauges[Pairing.HUMIDITY]["slider"] as HSlider).value = 77.0
	(panel._gauges[Pairing.TEMPERATURE]["slider"] as HSlider).value = 25.0
	if (panel._gauges[Pairing.HUMIDITY]["title"] as Label).get_theme_color(&"font_color") != PairingUI.TEAL:
		return "A reading inside the window turns teal."
	# No window: the Sentinel and the Banded Runner on a plain calibration.
	panel._second.select(range(panel._second.item_count).filter(func(i: int) -> bool: return panel._second.get_item_metadata(i) == RUNNER)[0])
	panel._first.select(range(panel._first.item_count).filter(func(i: int) -> bool: return panel._first.get_item_metadata(i) == COBALT)[0])
	panel._on_pair_picked()
	if not _all_text(panel).contains("No window is left. A better calibration opens one."):
		return "A pair without a window must say what would open one."
	panel._first.select(0)
	panel._second.select(range(panel._second.item_count).filter(func(i: int) -> bool: return panel._second.get_item_metadata(i) == COBALT)[0])
	panel._on_pair_picked()
	(panel._gauges[Pairing.HUMIDITY]["slider"] as HSlider).value = 77.0
	(panel._gauges[Pairing.TEMPERATURE]["slider"] as HSlider).value = 25.0
	panel._start.pressed.emit()
	await tree.process_frame
	if GameState.pairing_state["stage"] != Pairing.COURTING or GameState.pairing_state["set_humidity_pct"] != 77.0:
		return "Inside both windows the press starts it: '%s' %s." % [panel._result.text, GameState.pairing_state]
	if panel._start.visible or not panel._first.disabled or (panel._gauges[Pairing.HUMIDITY]["slider"] as HSlider).editable or not _all_text(panel).contains("Egg sac in 2.0 d"):
		return "A running pairing can't be changed, and shows the days left."
	if rig.visible or tank._pair.get_child_count() != 2 or not tank.click.hint.contains("Egg sac in"):
		return "The two are in the pairing tank and not at home."
	var main_spider: Node3D = dome.get_node("Terrarium").get(&"tarantula")
	if main_spider.get_children().any(func(part: Node) -> bool: return part is Node3D and (part as Node3D).visible):
		return "The Curlyhair is not in its own tank either."
	GameState.pairing_state["stage"] = Pairing.SAC
	GameState.pairing_changed.emit()
	if not tank._sac.visible:
		return "The egg sac must show."
	GameState.pairing_state.merge({ "stage": "", "parents": [], "slings": { "cobalt_sentinel+curlyhair": 6 } }, true)
	GameState.pairing_changed.emit()
	if tank._sac.visible or tank._pair.get_child_count() != 0 or tank._tray.get_child_count() != 6 or not rig.visible:
		return "After the hatching everyone is home and six slings are in the tray."
	if not main_spider.get_children().any(func(part: Node) -> bool: return part is Node3D and (part as Node3D).visible):
		return "The Curlyhair must be back in its own tank."
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	tree.root.push_input(esc)
	return "" if not panel.visible else "Esc closes the panel."


func test_the_panel_without_a_second_tarantula() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		var problem: String = _calibrated()
		var panel := PairingUI.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(panel)
		panel.open()
		if problem == "" and (not panel._start.disabled or not _all_text(panel).contains("can't do this alone") or not _all_text(panel).contains("Pick two different")):
			problem = "One tarantula can't pair, and Dr. Lin says where to find another: %s" % _all_text(panel)
		panel.free()
		return problem)


func test_every_species_has_a_look_in_the_tank() -> String:
	for id: String in Array(GameState.CATCHABLE).map(func(name: StringName) -> String: return String(name)) + [CURLY]:
		var spider: Node3D = PairingTank.spider(id)
		var plain: bool = id == COBALT or id == "rime_carapace_spinner"
		if spider == null or (not plain and spider is TarantulaRig):
			return "%s needs its own look." % id
		spider.free()
	return ""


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
		GameState.pairing_state["slings"] = { "cobalt_sentinel+curlyhair": 6 }
		GameState.pairing_changed.emit()
		var credits: int = GameState.credits
		if not case_ui._sell_button.visible or case_ui._sell_button.text != "SELL 6 SLINGS FROM YOUR PAIRING TANK  (120 CR)":
			return "The slings must be on offer: '%s'." % case_ui._sell_button.text
		case_ui._sell_button.grab_focus()  # as a click or a pad does
		var refused: String = await helper._press(case_ui._sell_button)
		if refused != "" or GameState.credits != credits or not case_ui._sell_button.text.begins_with("PRESS AGAIN") or not case_ui._sell_button.has_focus():
			return "The first press only arms it: %s '%s'." % [refused, case_ui._sell_button.text]
		refused = await helper._press(case_ui._sell_button)
		if refused != "" or GameState.credits != credits + 120 or case_ui._sell_button.visible or Pairing.sling_count(GameState) != 0:
			return "The second press sells them all: %s, %d CR." % [refused, GameState.credits - credits]
		return "")
