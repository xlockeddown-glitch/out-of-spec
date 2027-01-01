extends RefCounted
## One look for the dome's panels: kitchen, plan board, robots, Loom, fast travel, pairing tank and
## trays share one sheet of notebook paper, say their state in a word, and fit at every text size
## at their fullest.

const PadStays: GDScript = preload("res://tests/test_pad_stays.gd")
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const PairingTest: GDScript = preload("res://tests/test_pairing_ui.gd")
## The seven panels of this look.
var _seven: Array[GDScript] = [CookingUI, PlanBoardUI, RobotsUI, LoomUI, FastTravelUI, PairingUI, HydroTrayUI]
const FRIEND: String = "player_7"
const COBALT: String = "cobalt_sentinel"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for i: int in count:
		await _tree().process_frame


func _open(kind: GDScript, holder: Node) -> Control:
	var panel: Control = kind.new()
	holder.add_child(panel)
	panel.call(&"open")
	return panel


## Runs `body(holder)` on the late farm of test_pad_stays.gd, the window at text size `size`.
func _on_a_farm(size: float, body: Callable) -> String:
	return await TextSize.new()._at(size, func() -> String: return await PadStays.new()._on_a_late_farm(body))


## Every part of `panel` that shows with this ScopeTheme variation.
func _with_look(panel: Node, variation: StringName) -> Array[Control]:
	var out: Array[Control] = []
	for node: Node in panel.find_children("*", "Control", true, false):
		if (node as Control).theme_type_variation == variation and (node as Control).is_visible_in_tree():
			out.append(node as Control)
	return out


## The words of the state chips in `node`, top to bottom. A chip is a small box with one line.
func _chips(node: Node) -> Array[String]:
	var out: Array[String] = []
	for found: Node in node.find_children("*", "PanelContainer", true, false):
		var box := found as PanelContainer
		if box.theme_type_variation == &"" and box.visible and box.get_child_count() == 1 and box.get_child(0) is Label:
			out.append((box.get_child(0) as Label).text)
	return out


## The card that `control` stands on.
func _card_of(control: Node) -> Control:
	var node: Node = control
	while node != null and not (node is PanelContainer and (node as Control).theme_type_variation == ScopeTheme.CARD):
		node = node.get_parent()
	return node as Control


func _button(panel: Node, words: String) -> Button:
	for node: Node in panel.find_children("*", "Button", true, false):
		if (node as Button).text.begins_with(words):
			return node as Button
	return null


## The kind of picture that stands by the panel's title, "" when it has none.
func _title_picture(panel: Node) -> String:
	for title: Control in _with_look(panel, ScopeTheme.TITLE):
		for beside: Node in title.get_parent().get_children():
			if beside is PaperSticker:
				return String((beside as PaperSticker)._kind)
	return ""


func test_the_seven_panels_share_one_frame() -> String:
	return await _on_a_farm(1.0, func(holder: Node) -> String:
		var problems: PackedStringArray = []
		var pictures: PackedStringArray = []
		for kind: GDScript in _seven:
			var panel: Control = _open(kind, holder)
			await _frames()
			var what: String = kind.get_global_name()
			if panel.theme != PaperTheme.theme():
				problems.append("%s needs the paper theme." % what)
			var picture: String = _title_picture(panel)
			if picture == "" or pictures.has(picture):
				problems.append("%s needs a title picture of its own, has '%s'." % [what, picture])
			pictures.append(picture)
			for look: StringName in [ScopeTheme.SHELL, ScopeTheme.HEADER, ScopeTheme.TITLE, ScopeTheme.GLASS]:
				if _with_look(panel, look).size() != 1:
					problems.append("%s needs one %s, has %d." % [what, look, _with_look(panel, look).size()])
			if _with_look(panel, ScopeTheme.CARD).is_empty():
				problems.append("%s needs a card." % what)
			if _chips(panel).is_empty():
				problems.append("%s says no state." % what)
			for node: Node in panel.find_children("*", "Button", true, false):
				var face := (node as Button).get_theme_stylebox(&"normal") as StyleBoxFlat
				if (node as Button).is_visible_in_tree() and (face == null or face.bg_color.a < 1.0 or face.border_width_bottom < 2):
					problems.append("%s: '%s' has no face." % [what, (node as Button).text])
			panel.free()
		return "\n".join(problems))


func test_close_stands_in_the_same_corner_with_its_key() -> String:
	return await _on_a_farm(1.0, func(holder: Node) -> String:
		var problems: PackedStringArray = []
		var corner: Vector2 = Vector2.INF
		for kind: GDScript in _seven:
			var panel: Control = _open(kind, holder)
			await _frames()
			var close: Button = _button(panel, "CLOSE")
			var shells: Array[Control] = _with_look(panel, ScopeTheme.SHELL)
			if close == null or shells.is_empty() or not close.text.contains(Controls.key_label(&"ui_cancel")):
				problems.append("%s needs a CLOSE with its key." % kind.get_global_name())
			else:
				var at: Vector2 = shells[0].get_global_rect().end - close.get_global_rect().end
				if corner == Vector2.INF:
					corner = at
				if not at.is_equal_approx(corner):
					problems.append("%s: CLOSE is %s from the corner, not %s." % [kind.get_global_name(), at, corner])
				close.pressed.emit()
				if panel.visible:
					problems.append("%s: CLOSE must close it." % kind.get_global_name())
			panel.free()
		return "\n".join(problems))


func test_the_kitchen_shows_what_can_be_cooked_first() -> String:
	return await _on_a_farm(1.0, func(holder: Node) -> String:
		var panel: Control = _open(CookingUI, holder)
		await _frames()
		var said: Array[String] = []
		var grey: bool = false
		for node: Node in panel.find_children("*", "Button", true, false):
			var button := node as Button
			if button.text != "COOK" or button == panel._tab_buttons[0]:
				continue
			if button.disabled:
				grey = true
			elif grey:
				said.append("a dish that can be cooked stands under one that can't")
			if _chips(button.get_parent()) != (["NOT ENOUGH"] if button.disabled else ["READY"]):
				said.append("the chip beside COOK says %s, disabled is %s" % [_chips(button.get_parent()), button.disabled])
		if not grey or not _chips(panel).has("READY"):
			said.append("test setup: some dishes can be cooked and some can't")
		panel._show_tab(CookingUI.TAB_BOOK)
		if not _chips(panel).has("KNOWN"):
			said.append("the recipe book must say KNOWN")
		return ", ".join(said))


func test_each_robot_has_its_own_card_and_state() -> String:
	return await _on_a_farm(1.0, func(holder: Node) -> String:
		GameState.robots["TR-8"] = { "frame": "trellis", "name": "Trellis TR-8", "state": "assembling", "done_day": 99, "ordered_by": GameState.local_player_id }
		GameState.robots["TR-9"] = { "frame": "trellis", "name": "Trellis TR-9", "state": "commissioning", "done_day": 1, "ordered_by": GameState.local_player_id }
		GameState._sync_robot_sensors(GameState.robots)
		var panel: Control = _open(RobotsUI, holder)
		await _frames()
		var build: Control = _card_of(_button(panel, "BUILD "))
		var working: Control = _card_of(_button(panel, "REMOVE CARD 1"))
		var waiting: Control = _card_of(_button(panel, "RELEASE Trellis TR-9"))
		if build == null or working == null or waiting == null or build == working or working == waiting or build == waiting:
			return "Ordering, TR-1 and TR-9 need a card each."
		if not _chips(working).has("RELEASED"):
			return "TR-1 must say RELEASED: %s" % [_chips(working)]
		if not _chips(waiting).has("COMMISSIONING") or _chips(waiting).count("NOT READY") != GameState.robot_sensor_ids("TR-9").size():
			return "TR-9 must say COMMISSIONING, and NOT READY for each sensor: %s" % [_chips(waiting)]
		if not _chips(panel).has("ASSEMBLING"):
			return "TR-8 must say ASSEMBLING."
		var sensor: DriftingSensor = GameState.get_sensor(GameState.robot_sensor_ids("TR-1")[0])
		sensor.error = sensor.mpe * 2.0
		GameState.robots_changed.emit()
		if not _chips(_card_of(_button(panel, "OVERRIDE INTERLOCK"))).has("HOLDING"):
			return "A robot with a sensor out of tolerance must say HOLDING: %s" % [_chips(panel)]
		return "")


func test_the_loom_says_which_rover_and_bench_can_be_used() -> String:
	return await _on_a_farm(1.0, func(holder: Node) -> String:
		GameState.get_sensor(GameState.HYGROMETER_ID).cal_due_day = 900
		var panel: Control = _open(LoomUI, holder)
		await _frames()
		if _with_look(panel, ScopeTheme.CARD).size() != 3:
			return "Rovers, benches and robots are three cards."
		var bench: Button = panel._bench_buttons[GameState.HYGROMETER_ID]
		if _chips(panel._drive_buttons[GameState.TUNNEL_ROVER].get_parent()) != ["AWAY"]:
			return "The field rover is away: %s" % [_chips(panel._drive_buttons[GameState.TUNNEL_ROVER].get_parent())]
		if _chips(bench.get_parent()) != ["READY"]:
			return "The hygrometer can be calibrated: %s" % [_chips(bench.get_parent())]
		GameState.get_sensor(GameState.HYGROMETER_ID).cal_due_day = -5
		panel._refresh()
		if _chips(bench.get_parent()) != ["OVERDUE"]:
			return "Past its day it must say OVERDUE: %s" % [_chips(bench.get_parent())]
		return "")


func test_a_tray_says_where_it_stands() -> String:
	return await _on_a_farm(1.0, func(holder: Node) -> String:
		var panel: Control = _open(HydroTrayUI, holder)
		await _frames()
		var said: Array = [_chips(panel)]
		var held: Dictionary = GameState.hydro_trays.duplicate(true)
		await panel._do_plant()
		said.append(_chips(panel))
		(GameState.player_skill_xp[GameState.local_player_id] as Dictionary)["hydroponics"] = 0
		panel._slots.select(panel._slots.item_count - 1)
		panel._refresh()
		said.append(_chips(panel))
		GameState.hydro_trays = held
		return "" if said == [["EMPTY"], ["IN USE"], ["LOCKED"]] else "A tray must say EMPTY, IN USE, LOCKED: %s, %s" % [said, panel._result.text])


## Money comes in all the time while people work. It must not build the rows again.
func test_money_leaves_the_plan_boards_rows_alone() -> String:
	return await _on_a_farm(1.0, func(holder: Node) -> String:
		var panel: Control = _open(PlanBoardUI, holder)
		await _frames()
		var row: Node = panel._areas_box.get_child(0)
		GameState.credits += 7
		GameState.credits_changed.emit(GameState.credits)
		if panel._areas_box.get_child(0) != row:
			return "Credits must not rebuild the area rows."
		if not (panel._size_label.text as String).contains("%s CR" % SP811.integer(GameState.credits)):
			return "The money line must follow: %s" % panel._size_label.text
		return "")


## Left and right move a slider, so down must lead a pad from one gauge to the other and on.
func test_a_pad_goes_from_gauge_to_gauge() -> String:
	return await _on_a_farm(1.0, func(holder: Node) -> String:
		var said: String = PairingTest.new()._calibrated()
		if said != "":
			return said
		var panel: Control = _open(PairingUI, holder)
		await _frames()
		var way: Array[Control] = [panel._mother, panel._gauges[Pairing.HUMIDITY]["slider"], panel._gauges[Pairing.TEMPERATURE]["slider"], panel._start]
		var pads: Object = PadStays.PanelPad.new()
		way[0].grab_focus()
		for i: int in range(1, way.size()):
			pads._pad(JOY_BUTTON_DPAD_DOWN)
			if pads._focus() != way[i]:
				return "Down %d times must reach %s, got %s." % [i, way[i], pads._focus()]
		for i: int in range(way.size() - 2, -1, -1):
			pads._pad(JOY_BUTTON_DPAD_UP)
			if pads._focus() != way[i]:
				return "Up must go back to %s, got %s." % [way[i], pads._focus()]
		return "")


## Every panel at its fullest, at normal text and at the largest. What stands in a list may scroll.
func test_the_panels_fit_at_their_fullest() -> String:
	var problems: PackedStringArray = []
	for size: float in [1.0, GameSettings.TEXT_SIZES.back()]:
		var said: String = await _on_a_farm(size, func(holder: Node) -> String: return await _all_full(holder))
		if said != "":
			problems.append("At %s: %s" % [size, said])
	return "\n".join(problems)


func _all_full(holder: Node) -> String:
	var players: Array[String] = CoopSession.players.duplicate()
	var routes: Dictionary = GameState.rover_routes.duplicate(true)
	var zones: Array[String] = GameState.zones_unlocked.duplicate()
	CoopSession.players.assign([GameState.local_player_id, FRIEND])
	GameState.player_places[FRIEND] = [ZonePresence.DOME, 0]
	GameState.lab_xp = 900000
	for id: String in GameState.all_standard_ids():
		GameState.owned_standards[id] = GameClock.get_day_index()
	for zone: StringName in ZoneData.ids():
		if not GameState.zones_unlocked.has(String(zone)):
			GameState.zones_unlocked.append(String(zone))
	var long: String = "An answer that goes on for a good while and then a little more. ".repeat(3)
	var out: PackedStringArray = []
	for kind: GDScript in _seven:
		var panel: Control = _open(kind, holder)
		if panel is CookingUI:
			panel._pick_friend("reed_stew")
			panel._note.text = long
		elif panel is LoomUI:
			var own: String = GameState.rover_for(GameState.local_player_id)
			for stop: String in ["dome_door", "bram_bay", "crop_fields", "relay_dish"]:
				panel._pick_stop(own, stop)
			GameState.rover_routes[own] = { "stops": ["dome_door", "bram_bay"], "index": 0 }
			panel._refresh()
			(panel._status_labels[own] as Label).text += "\nFlare: autopilot holding\nA scene change is in progress."
			panel.set_process(false)
			panel._route_note.text = long.left(90)
			panel._bench_note.text = long.left(90)
		elif panel is FastTravelUI:
			panel._status.text = long
		elif panel is PairingUI:
			out.append(PairingTest.new()._calibrated())
			GameState.catch_species(COBALT)
			PairingTest.new()._pick(panel, COBALT)
			PairingTest.new()._slider(panel, Pairing.HUMIDITY).value = 80.0
			panel._result.text = long
		else:
			(panel._result if &"_result" in panel else panel._result_label).text = long
		await _frames()
		var shell: Control = _with_look(panel, ScopeTheme.SHELL)[0] if not _with_look(panel, ScopeTheme.SHELL).is_empty() else panel
		print("%s at its fullest: %s on %s" % [kind.get_global_name(), shell.get_global_rect(), panel.get_viewport_rect().size])
		var problem: String = TextSize.new()._outside(panel)
		if problem != "":
			out.append("%s: %s" % [kind.get_global_name(), problem])
		panel.free()
	CoopSession.players.assign(players)
	GameState.rover_routes = routes
	GameState.zones_unlocked.assign(zones)
	return "\n".join(out.duplicate()).strip_edges()
