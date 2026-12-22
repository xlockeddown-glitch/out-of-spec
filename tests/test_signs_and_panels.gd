extends RefCounted
## Slice 444: signs and panels a new player can read. The arrow, the notice
## board on foot, zone names, the controls guide, Book Phobos, panels that hold the player still
## and the switch words. The signs, the hint's chip and the worked cell are in test_easy_to_read.gd.


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


# --- 1: the arrow ------------------------------------------------------------

func test_the_arrow_has_a_clear_head_and_a_thin_stem() -> String:
	var shape: PackedVector2Array = QuestGuide.arrow_shape()
	var tip: Vector2 = shape[0]
	var widest: float = 0.0
	var stem: float = INF
	var tail: float = INF
	for point: Vector2 in shape:
		if point.x > tip.x:
			return "Another point lies ahead of the tip"
		tail = minf(tail, point.x)
		if point.x > 0.0:
			widest = maxf(widest, absf(point.y))
		else:
			stem = minf(stem, absf(point.y)) if stem != INF else absf(point.y)
	if widest < 2.0 * stem:
		return "The head (%.2f) is not twice the stem's half width (%.2f)" % [widest, stem]
	if tail > -0.5:
		return "The stem is too short, tail at %.2f" % tail
	return ""


func test_the_arrow_points_the_way_in_all_eight_directions() -> String:
	for i: int in 8:
		var way := Vector2.from_angle(TAU * i / 8.0)
		var tip: Vector2 = QuestGuide.arrow_shape()[0].rotated(way.angle())
		if tip.distance_to(way) > 0.001:
			return "Direction %d: the tip lands at %s, wanted %s" % [i, tip, way]
	return ""


# --- 2: the notice board on foot ---------------------------------------------

func test_the_farm_notice_board_can_be_read_on_foot() -> String:
	if not CoopWalkers.ON_FOOT.has(&"read_farm_board"):
		return "read_farm_board is not allowed on foot"
	var board := Vector2(NoticeBoard.FARM_POSITION.x, NoticeBoard.FARM_POSITION.z)
	if not NoticeBoard.foot_near(board + Vector2(NoticeBoard.FOOT_REACH_M - 0.1, 0.0)):
		return "A player at the board cannot read it"
	if NoticeBoard.foot_near(board + Vector2(NoticeBoard.FOOT_REACH_M + 5.0, 0.0)):
		return "A player far from the board can read it"
	return ""


# --- 3: every zone's name is its own ------------------------------------------

func test_every_zones_beacon_names_its_own_zone() -> String:
	var seen: Dictionary[String, String] = {}
	var expect: Dictionary[String, String] = {"basalt_tunnels": "TUNNEL", "colony_mine": "MINE", "flooded_aquifer": "AQUIFER",
		"ice_caves": "ICE", "olympus_caves": "OLYMPUS", "polar_caps": "POLAR", "valles_marineris": "VALLES"}
	for zone: String in expect:
		var text: String = FileAccess.get_file_as_string("res://scenes/%s.tscn" % zone)
		var at: int = text.find("relay_name = \"")
		if at < 0:
			return "%s has no relay name" % zone
		var name: String = text.substr(at + 14, text.find("\"", at + 14) - at - 14)
		if not name.begins_with(expect[zone]):
			return "%s shows '%s'" % [zone, name]
		if seen.has(name):
			return "%s and %s both show '%s'" % [zone, seen[name], name]
		seen[name] = zone
	return ""


# --- 4: the controls guide keeps its rows in line -----------------------------

func test_a_controls_row_keeps_its_key_in_line_even_with_the_longest_key_names() -> String:
	var guide := ControlsGuideUI.new()
	_root().add_child(guide)
	var short: HBoxContainer = guide._line("Use", "E", "A", Color.WHITE, 20)
	var long: HBoxContainer = guide._line("Use what is in front of you and then some more words to run on and on",
		"Ctrl+Shift+Alt+Page Down or Numpad Enter", "Right Shoulder + Left Trigger + D-pad Up", Color.WHITE, 20)
	var problem: String = ""
	if not is_equal_approx(short.get_combined_minimum_size().x, long.get_combined_minimum_size().x):
		problem = "A long key name widens its row (%.0f against %.0f)" % [long.get_combined_minimum_size().x, short.get_combined_minimum_size().x]
	for row: HBoxContainer in [short, long]:
		_root().add_child(row)
		row.size = row.get_combined_minimum_size()
	await (Engine.get_main_loop() as SceneTree).process_frame
	for row: HBoxContainer in [short, long]:
		for i: int in row.get_child_count():
			var label := row.get_child(i) as Label
			if label.clip_text or label.get_visible_line_count() < label.get_line_count() or label.get_minimum_size().y > label.size.y:
				problem = "Cell %d does not show all of '%s'" % [i, label.text]
		if fmod(row.size.y, ControlsGuideUI.ROW_H) != 0.0:
			problem = "A row is %.0f px tall, not whole rows: the list would stop on half a line" % row.size.y
	if problem == "" and short.size.y != ControlsGuideUI.ROW_H:
		problem = "A short row is %.0f px tall" % short.size.y
	short.free()
	long.free()
	guide.free()
	return problem


# --- 5: Book Phobos -----------------------------------------------------------

func test_a_closed_window_is_said_in_a_sentence() -> String:
	var checked: int = 0
	for step: int in 80:
		var day: float = step * 0.25
		for place: String in Shuttle.HAULS:
			if Shuttle.haul_open(place, day):
				continue
			var line: String = Shuttle.haul_window_line(place, day)
			if line.contains("window out down"):
				return "Still telling it as 'window out down': %s" % line
			if not line.contains("closed"):
				return "The line does not say the window is closed: %s" % line
			checked += 1
	return "" if checked > 0 else "No closed window was found to check"


# --- 6: panels hold the player still ----------------------------------------

func test_two_panels_never_leave_the_player_stuck() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var one := Control.new()
	var two := Control.new()
	one.add_to_group(QuestsUI.MODAL_GROUP)
	two.add_to_group(QuestsUI.MODAL_GROUP)
	_root().add_child(one)
	_root().add_child(two)
	var problem: String = ""
	if not RoverController.panel_has_stick(tree):
		problem = "An open panel must hold the stick"
	one.hide()
	if problem == "" and not RoverController.panel_has_stick(tree):
		problem = "The second panel must still hold the stick"
	two.hide()
	if problem == "" and RoverController.panel_has_stick(tree):
		problem = "With both shut the player must have control back"
	one.free()
	two.free()
	if problem == "" and RoverController.panel_has_stick(tree):
		problem = "Freeing panels must give control back"
	return problem


# --- 7: switch words ------------------------------------------------------------

func test_a_switch_says_on_or_off_in_words() -> String:
	if ScopeTheme.switch_text("Reduced effects", true) != "Reduced effects: ON" or ScopeTheme.switch_text("Reduced effects", false) != "Reduced effects: OFF":
		return "A switch must end in ON or OFF"
	return ""
