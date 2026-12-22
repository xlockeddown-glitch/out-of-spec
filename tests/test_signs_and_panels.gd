extends RefCounted
## Slice 444: signs and panels a new player can read. The arrow, the main square, the notice
## board on foot, the dome's signs, the DOME label, the coffee timetable, zone names, the controls
## guide, Book Phobos, panels that hold the player still, the hint plate and the switch words.

const Mood: GDScript = preload("res://tests/test_spider_mood.gd")
const DomeScript: GDScript = preload("res://scripts/dome/dome_interior.gd")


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


# --- 2: the main square and the quiet dig target -----------------------------

func _soil_rover() -> Array:
	var grid := FarmGrid.new()
	grid.cell_size = Vector3(2.0, 0.2, 2.0)
	_root().add_child(grid)
	var rover := RoverController.new()
	rover.rover_id = "test_square_rover"
	rover.ground = TerrainGround.new()
	rover.soil_grid = grid
	_root().add_child(rover)
	return [grid, rover]


func _free_soil_rover(both: Array) -> void:
	var rover: RoverController = both[1]
	var id: String = rover.rover_id
	rover.ground.free()
	rover.free()
	(both[0] as Node).free()
	GameState.rover_transforms.erase(id)


func test_the_main_square_is_the_cell_under_the_tractor() -> String:
	var both: Array = _soil_rover()
	var grid: FarmGrid = both[0]
	var rover: RoverController = both[1]
	rover.global_position = Vector3(5.0, 0.0, 7.0)
	var cell: Vector3i = grid.world_to_cell(rover.global_position)
	grid.set_cell_item(cell, FarmGrid.Tile.SOIL_UNTILLED)
	var got: Vector3i = WorkSquare.cell_of(rover)
	var rock := Vector3i(cell.x + 40, cell.y, cell.z)
	var problem: String = ""
	if got != cell:
		problem = "The main square is %s, the cell under the tractor is %s" % [got, cell]
	elif WorkSquare.cell_of(null) != Vector3i(0, -1, 0):
		problem = "A missing rover must give no square"
	else:
		rover.global_position = grid.to_global(grid.map_to_local(rock))
		if WorkSquare.cell_of(rover) != Vector3i(0, -1, 0):
			problem = "Ground that is not soil must give no square"
	_free_soil_rover(both)
	return problem


func test_the_dig_target_is_quiet_and_the_main_square_is_not() -> String:
	if WorkSquare.FRAME_M < 2.0 * DigOutline.WIDTH_M:
		return "The main square's frame (%.2f m) must be at least twice as bold as the dig brackets (%.2f m)" % [WorkSquare.FRAME_M, DigOutline.WIDTH_M]
	if DigOutline.ARM_M * 2.0 >= float(Terrain.CELL_M):
		return "The dig brackets must be corners with gaps, not a full square"
	if DigOutline.ALPHA >= WorkSquare.FRAME_ALPHA:
		return "The dig target must be fainter than the main square"
	return ""


# --- 3: the notice board on foot ---------------------------------------------

func test_the_farm_notice_board_can_be_read_on_foot() -> String:
	if not CoopWalkers.ON_FOOT.has(&"read_farm_board"):
		return "read_farm_board is not allowed on foot"
	var board := Vector2(NoticeBoard.FARM_POSITION.x, NoticeBoard.FARM_POSITION.z)
	if not NoticeBoard.foot_near(board + Vector2(NoticeBoard.FOOT_REACH_M - 0.1, 0.0)):
		return "A player at the board cannot read it"
	if NoticeBoard.foot_near(board + Vector2(NoticeBoard.FOOT_REACH_M + 5.0, 0.0)):
		return "A player far from the board can read it"
	return ""


# --- 4: the dome's signs ------------------------------------------------------

func _label_box(camera: Camera3D, label: Label3D) -> Rect2:
	var at: Vector3 = camera.global_transform.affine_inverse() * label.global_position
	var scale: float = 540.0 / tan(deg_to_rad(camera.fov / 2.0)) / -at.z
	# The aabb of a billboard is a square of its widest turn, so the box is sized from the words.
	var glyph_m: float = label.font_size * label.pixel_size * label.global_transform.basis.get_scale().y
	var middle: Vector2 = camera.unproject_position(label.global_position)
	var box := Vector2(label.text.length() * 0.6, 1.2) * glyph_m * scale
	return Rect2(middle - box * 0.5, box)


func test_the_dome_signs_do_not_touch_and_stay_on_the_picture() -> String:
	return await Mood.new()._dome(func(dome: Node) -> String:
		await (Engine.get_main_loop() as SceneTree).process_frame
		var camera: Camera3D = dome.get_node("Camera3D")
		var panel: Control = dome.get_node("UI/StatusPanel")
		var screen := Rect2(0.0, 0.0, 1920.0, 1080.0)
		var found: Dictionary[String, Rect2] = {}
		for node: Node in dome.find_children("*", "Label3D", true, false):
			var label := node as Label3D
			if label.is_visible_in_tree() and label.text in ["TRADE", "FAB", "TRAYS", DomeScript.BENCH_SIGN, "HOUSE"]:
				found[label.text] = _label_box(camera, label)
		for need: String in ["TRADE", "FAB", "TRAYS", DomeScript.BENCH_SIGN]:
			if not found.has(need):
				return "The %s sign is not on show" % need
		var names: Array = found.keys()
		for i: int in names.size():
			var one: Rect2 = found[names[i]]
			if not screen.encloses(one):
				return "%s is cut by the edge of the picture: %s" % [names[i], one]
			if one.intersects(Rect2(panel.position, panel.size)):
				return "%s is under the status panel" % names[i]
			for j: int in range(i + 1, names.size()):
				if one.intersects(found[names[j]]):
					return "%s %s and %s %s touch" % [names[i], one, names[j], found[names[j]]]
		return "")


# --- 5: the DOME label clear of Bram -----------------------------------------

func test_the_dome_label_is_clear_of_bram() -> String:
	var camera := IsoCamera.new()
	var turned := Basis.from_euler(Vector3(deg_to_rad(camera.pitch_deg), deg_to_rad(camera.yaw_deg), 0.0))
	var glyph_m: float = TunnelLook.LABEL_FONT_SIZE * TunnelLook.LABEL_PIXEL_SIZE * clampf(camera.ortho_size_m / LabelZoom.REF_ORTHO_M, 1.0, LabelZoom.MAX_SCALE)
	camera.free()
	var words: String = PlaceLabels.DOME_NAME
	var label := Vector3(PlaceLabels.DOME_AT.x, PlaceLabels.DOME_HEIGHT_M, PlaceLabels.DOME_AT.y)
	var size := Vector2(words.length() * 0.6, 1.2) * glyph_m
	var box := Rect2(Vector2(label.dot(turned.x), label.dot(turned.y)) - size * 0.5, size)
	# Bram stands in his bay, about 2.2 m tall and 1 m across, feet on the ground.
	var bram: Rect2
	for i: int in 8:
		var corner := Vector3(16.0 + (0.5 if i & 1 else -0.5), 2.2 if i & 2 else 0.0, -2.0 + (0.5 if i & 4 else -0.5))
		var seen := Vector2(corner.dot(turned.x), corner.dot(turned.y))
		bram = Rect2(seen, Vector2.ZERO) if i == 0 else bram.expand(seen)
	if box.intersects(bram):
		return "The DOME label %s covers Bram %s" % [box, bram]
	return ""


# --- 6: coffee contrast -------------------------------------------------------

func _luminance(c: Color) -> float:
	var out: float = 0.0
	var weights: Array[float] = [0.2126, 0.7152, 0.0722]
	var channels: Array[float] = [c.r, c.g, c.b]
	for i: int in 3:
		var v: float = channels[i]
		out += weights[i] * (v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4))
	return out


func _ratio(a: Color, b: Color) -> float:
	var la: float = _luminance(a)
	var lb: float = _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func test_the_coffee_timetable_reads_at_4_5_to_1() -> String:
	for pair: Array in [[CoffeeTruckUI.ORANGE_ON_CREAM, "orange"], [CoffeeTruckUI.INK, "ink"]]:
		var ratio: float = _ratio(pair[0], CoffeeTruckUI.CREAM)
		if ratio < 4.5:
			return "The %s text on cream is only %.2f to 1" % [pair[1], ratio]
	return ""


# --- 7: every zone's name is its own ------------------------------------------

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


# --- 8: the controls guide keeps its rows in line -----------------------------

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
		for i: int in row.get_child_count():
			var label := row.get_child(i) as Label
			if not label.clip_text:
				problem = "Cell %d does not clip its text" % i
	short.free()
	long.free()
	guide.free()
	return problem


# --- 9: Book Phobos -----------------------------------------------------------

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


# --- 10: panels hold the player still ----------------------------------------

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


# --- 11: the hint plate --------------------------------------------------------

func test_the_hint_plate_fits_one_line_two_lines_and_nothing() -> String:
	var label := Label.new()
	label.size = Vector2(800.0, 60.0)
	label.add_theme_font_size_override(&"font_size", 22)
	label.text = ""
	if HintPlate.rect_for(label).size != Vector2.ZERO:
		label.free()
		return "Empty text must give no plate"
	label.text = "Press E to talk"
	var one: Rect2 = HintPlate.rect_for(label)
	label.text = "Press E to talk\nPress Q to leave"
	var two: Rect2 = HintPlate.rect_for(label)
	label.free()
	if one.size.x <= HintPlate.PAD_X * 2.0 or one.size.y <= HintPlate.PAD_Y * 2.0:
		return "The one-line plate has no room for words: %s" % one
	if two.size.y <= one.size.y:
		return "Two lines must make a taller plate (%s, %s)" % [one, two]
	return ""


# --- 12: switch words ------------------------------------------------------------

func test_a_switch_says_on_or_off_in_words() -> String:
	if ScopeTheme.switch_text("Reduced effects", true) != "Reduced effects: ON" or ScopeTheme.switch_text("Reduced effects", false) != "Reduced effects: OFF":
		return "A switch must end in ON or OFF"
	return ""
