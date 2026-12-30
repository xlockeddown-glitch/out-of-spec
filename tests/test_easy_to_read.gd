extends RefCounted
## Seven places the third playtest could see but not read: the coffee timetable, the dome's
## signs, the farm's DOME label, the cell Space works, the chip behind the farm's hint, north,
## and the pause menu's switches. Every global touched is put back.

const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
const DomeScene: PackedScene = preload("res://scenes/dome_interior.tscn")
const HOST: String = "player_1"
const SETTINGS_PATH: String = "user://test_easy_to_read_settings.cfg"
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080)]
## The canvas the status panel is laid out on.
const CANVAS := Vector2(1920, 1080)
const LEAST_CONTRAST: float = 4.5


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree().process_frame


## Runs `body` on day 1 at 11:00 of the farm as it is, then puts it all back.
func _apart(body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var open: bool = SaveGame.farm_open
	var before: Dictionary = {"guest": FarmCommands.guest, "paused": GameClock.paused, "local": GameState.local_player_id,
		"out": CoopWalkers.out.duplicate(true), "riding": CoopWalkers.riding.duplicate(true), "in_area": CoopWalkers.in_area.duplicate(true)}
	SaveGame.farm_open = false
	FarmCommands.guest = false
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 11.0)
	GameState.local_player_id = HOST
	GameState.tractor_job = GameState.TRACTOR_JOB_DONE
	CoopWalkers.out.clear()
	CoopWalkers.riding.clear()
	CoopWalkers.in_area.clear()
	var out: Variant = await body.call()
	SaveGame.restore(held)
	SaveGame.farm_open = open
	FarmCommands.guest = before["guest"]
	GameClock.paused = before["paused"]
	GameState.local_player_id = before["local"]
	CoopWalkers.out = before["out"]
	CoopWalkers.riding = before["riding"]
	CoopWalkers.in_area = before["in_area"]
	Clickable.hovered = null
	return out if out is String else "The test stopped early or did not return a String."


# --- The coffee timetable -----------------------------------------------------------

static func _light(color: Color) -> float:
	var c: Color = color.srgb_to_linear()
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


## The WCAG contrast of two colours, 1 to 21.
static func _contrast(a: Color, b: Color) -> float:
	var one: float = _light(a) + 0.05
	var two: float = _light(b) + 0.05
	return maxf(one, two) / minf(one, two)


func test_every_line_of_the_timetable_can_be_read_on_its_card() -> String:
	return await _apart(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 16.0)
		var ui := CoffeeTruckUI.new()
		ui.mode = "post"
		_tree().root.add_child(ui)
		var problem: String = ""
		var marked: Array[String] = []
		for row: Node in ui._table.get_children():
			var line := row as Label
			if line == null or line.is_queued_for_deletion():
				continue
			var color: Color = line.get_theme_color(&"font_color")
			if _contrast(color, CoffeeTruckUI.CREAM) < LEAST_CONTRAST:
				problem = "'%s' has %.1f to 1." % [line.text, _contrast(color, CoffeeTruckUI.CREAM)]
			if line.has_theme_font_override(&"font"):
				marked.append(line.text)
		ui.free()
		if problem == "" and (marked.size() != 2 or not marked[1].contains("here now")):
			problem = "The two lines about now should be bold: %s." % [marked]
		return problem)


# --- The dome's signs ---------------------------------------------------------------

## Where a label's words are on `camera`'s picture, px.
static func _on_picture(label: Label3D, camera: Camera3D) -> Rect2:
	var turned: Basis = label.global_basis
	if label.billboard == BaseMaterial3D.BILLBOARD_ENABLED:
		turned = camera.global_basis.orthonormalized().scaled_local(turned.get_scale())
	var out := Rect2()
	var first: bool = true
	for corner: Vector3 in label.generate_triangle_mesh().get_faces():
		var at: Vector2 = camera.unproject_position(label.global_position + turned * corner)
		out = Rect2(at, Vector2.ZERO) if first else out.expand(at)
		first = false
	return out


## Every sign that shows in the dome at `size`: its words -> its place there. The people's names
## and the certificates on their wall are no signs.
func _signs(size: Vector2i, body: Callable) -> String:
	var view := SubViewport.new()
	view.size = size
	view.own_world_3d = true
	_tree().root.add_child(view)
	var dome: Node = DomeScene.instantiate()
	view.add_child(dome)
	await _frames(3)
	var signs: Array[Array] = []
	for node: Node in dome.find_children("*", "Label3D", true, false):
		var label := node as Label3D
		if not label.is_visible_in_tree() or (dome.get_node("CertificateWall") as Node).is_ancestor_of(label) or (dome.get(&"_npc_view") as Node).is_ancestor_of(label):
			continue
		# The disc turns: its words are taken with it, below.
		if label.text == "CAL\nDUE":
			continue
		signs.append([label.text, _on_picture(label, view.get_camera_3d())])
	for sticker: Node in dome.find_children("*", "CalSticker", true, false):
		var at: Vector3 = (sticker as Node3D).global_position
		var side: Vector3 = view.get_camera_3d().global_basis.x * CalSticker.PIXEL * 32.0
		var middle: Vector2 = view.get_camera_3d().unproject_position(at)
		var half: float = view.get_camera_3d().unproject_position(at + side).distance_to(middle)
		signs.append(["CAL DUE", Rect2(middle - Vector2.ONE * half, Vector2.ONE * half * 2.0)])
	var problem: String = body.call(signs, dome)
	view.get_parent().remove_child(view)
	view.free()
	return "" if problem == "" else "%d x %d: %s" % [size.x, size.y, problem]


## No sign over another, off the picture or under the status panel.
func _apart_and_inside(size: Vector2i, signs: Array[Array], dome: Node) -> String:
	var picture := Rect2(Vector2.ZERO, size)
	var panel: Rect2 = (dome.get_node("UI/StatusPanel") as Control).get_global_rect()
	var part: float = size.x / CANVAS.x
	panel = Rect2(panel.position * part, panel.size * part)
	for i: int in signs.size():
		var box: Rect2 = signs[i][1]
		if not picture.encloses(box):
			return "%s is cut by the picture's edge: %s." % [signs[i][0], box]
		if panel.intersects(box):
			return "%s runs into the status panel: %s, %s." % [signs[i][0], box, panel]
		for j: int in range(i + 1, signs.size()):
			# The great tank stands before LOOM, and so does its sticker.
			if signs[i][0] == "LOOM" and signs[j][0] == "CAL DUE":
				continue
			if box.intersects(signs[j][1]):
				return "%s and %s touch: %s, %s." % [signs[i][0], signs[j][0], box, signs[j][1]]
	return ""


## The dome names one station at a time. Under the mouse each of them has its one sign, whole in
## the picture, off the status panel and large enough; every name of `wants` is there once.
func _one_at_a_time(size: Vector2i, dome: Node, wants: Array[String]) -> String:
	var walk: Node = dome.get(&"walk")
	var camera: Camera3D = dome.get_node(^"Camera3D")
	var words: Array[String] = []
	var problem: String = ""
	walk.mouse = true
	for click: Clickable in walk.stations:
		if not click.enabled or not click.is_visible_in_tree() or click.is_in_group(NpcView.CLICK_GROUP):
			continue
		Clickable.hovered = click
		dome.call(&"_update_verb_prompt")
		var sign: ZoomLabel = walk.sign
		if not sign.is_visible_in_tree() or sign.text != walk.station_name(click):
			problem = "%s has no sign under the mouse." % walk.station_name(click)
			break
		words.append(sign.text)
		var box: Rect2 = sign.box_on(camera)
		# 11.5 px of letters' box was what ANGLE had at 720 lines.
		if box.size.y < size.y * 0.025:
			problem = "%s is %.0f px high." % [sign.text, box.size.y]
		else:
			problem = _apart_and_inside(size, [[sign.text, box]] as Array[Array], dome)
		if problem != "":
			break
	Clickable.hovered = null
	if problem != "":
		return problem
	for want: String in wants:
		if words.count(want) != 1:
			return "%s stands %d times among %s." % [want, words.count(want), words]
	return ""


func test_the_domes_signs_stand_apart_on_the_first_day() -> String:
	return await _apart(func() -> String:
		GameState.new_farm()
		for size: Vector2i in SIZES:
			var problem: String = await _signs(size, func(signs: Array[Array], dome: Node) -> String:
				var problem: String = _one_at_a_time(size, dome, ["CALIBRATION BENCH", "FAB", "TRAYS", "TRADER", "HOUSE", "KITCHEN", "PAIRING TANK", "LOOM", "CERTIFICATE WALL"])
				if problem != "":
					return problem
				return _apart_and_inside(size, signs, dome))
			if problem != "":
				return problem
		return "")


## The largest lab with the longest names beside each other, the thermometer on the status panel,
## and the hygrometer's CAL DUE sticker over the bench.
func test_the_domes_signs_stand_apart_on_a_later_farm() -> String:
	return await _apart(func() -> String:
		GameState.new_farm()
		GameState.exposure_tier = 1
		GameState.lab_size = GameState.lab_sizes().size() - 1
		GameState.lab_areas = {"electrical": 1, "pressure": 1, "temperature": 1, "humidity": 1, "soil moisture": 2, "angle": 2}
		GameState.lab_layout.assign(["electrical", "pressure", "temperature", "humidity", "soil moisture", "soil moisture", "angle", "angle"])
		GameState.owned_standards[GameState.get_sensor(GameState.THERMOMETER_ID).calibrated_by] = 1
		GameClock.elapsed_days = GameClock.elapsed_at_hour(20, 9.5)
		for size: Vector2i in SIZES:
			var problem: String = await _signs(size, func(signs: Array[Array], dome: Node) -> String:
				if not signs.any(func(sign: Array) -> bool: return sign[0] == "CAL DUE"):
					return "The hygrometer's sticker should show."
				var problem: String = _one_at_a_time(size, dome, ["CALIBRATION BENCH", "CHILLED-MIRROR HYGROMETER", "DRY-WELL CALIBRATOR"])
				if problem != "":
					return problem
				if not (dome.get(&"_temp_label") as Label).visible:
					return "The thermometer should read on the panel."
				return _apart_and_inside(size, signs, dome))
			if problem != "":
				return problem
		return "")


# --- The DOME label -----------------------------------------------------------------

## Where `at` lands on the farm camera's picture (m right, m up).
static func _on_farm_picture(at: Vector3) -> Vector2:
	var camera := IsoCamera.new()
	var turned := Basis.from_euler(Vector3(deg_to_rad(camera.pitch_deg), deg_to_rad(camera.yaw_deg), 0.0))
	camera.free()
	return Vector2(at.dot(turned.x), at.dot(turned.y))


func test_nobody_stands_over_the_dome_label_like_its_owner() -> String:
	var none: Dictionary[Vector2i, int] = {}
	var dome: Dictionary = PlaceLabels.entries().filter(func(entry: Dictionary) -> bool: return entry["name"] == PlaceLabels.DOME_NAME)[0]
	var at: Vector2 = dome["at"]
	var label: Vector2 = _on_farm_picture(Vector3(at.x, Terrain.height(at, none) + float(dome["height_m"]), at.y))
	var middle: Vector2 = _on_farm_picture(Vector3(PlaceLabels.DOME_AT.x, 0.0, PlaceLabels.DOME_AT.y))
	if absf(label.x - middle.x) > 0.5 or label.y < middle.y or label.y > middle.y + 5.0:
		return "It is %s from the dome's middle, not on its front." % (label - middle)
	var checked: int = 0
	for person: Dictionary in DataManager.get_raw(&"npc_rounds")["characters"]:
		for stop: Dictionary in person["stops"]:
			var point: Array = person["route"][int(stop["point"])]
			if point[0] != "farm":
				continue
			checked += 1
			var spot := Vector2(point[1], point[2])
			var feet: Vector2 = _on_farm_picture(Vector3(spot.x, Terrain.height(spot, none), spot.y))
			# A name tag's place: under the feet, or on the figure (2 m).
			if absf(feet.x - label.x) < 2.0 and label.y > feet.y - 2.5 and label.y < feet.y + 2.5:
				return "%s's stop %s has it %s from the feet." % [person["name"], stop["point"], label - feet]
	return "" if checked >= 5 else "Only %d stops looked at." % checked


# --- The cell Space works -------------------------------------------------------------

## A lone rover over the middle of the plot's cell `cell`, with a till outline on it.
func _on_soil(body: Callable) -> String:
	return await _apart(func() -> String:
		GameState.new_farm()
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		GameState.local_player_id = HOST
		var top := Node3D.new()
		_tree().root.add_child(top)
		var grid := FarmGrid.new()
		grid.cell_size = Vector3(2.0, 0.2, 2.0)
		top.add_child(grid)
		var rover := RoverController.new()
		rover.rover_id = GameState.ROVER
		rover.soil_grid = grid
		top.add_child(rover)
		rover.set_physics_process(false)
		rover.global_position = Vector3(3.0, 0.0, 5.0)
		var outline := TillOutline.new()
		outline.rover = rover
		top.add_child(outline)
		await _frames()
		var out: Variant = await body.call(rover, outline, grid)
		_tree().root.remove_child(top)
		top.free()
		return out if out is String else "The test stopped early.")


func test_the_line_is_round_the_cell_that_space_works() -> String:
	return await _on_soil(func(rover: RoverController, outline: TillOutline, _grid: FarmGrid) -> String:
		var under: Vector3i = rover.cell_under()
		if not outline.visible or outline.shown_cell() != Vector2i(under.x, under.z):
			return "Over soil it shows round %s, the rover is on %s (shown: %s)." % [outline.shown_cell(), under, outline.visible]
		var box: AABB = outline.mesh.get_aabb()
		if not box.grow(0.01).encloses(AABB(Vector3(under.x * 2.0, box.position.y, under.z * 2.0), Vector3(2.0, 0.0, 2.0))) or box.size.x > 2.01:
			return "The line itself is at %s, the cell is %s." % [box, under]
		if outline.shown_cell() == rover.dig_target():
			return "The dig square is another cell: both are %s." % rover.dig_target()
		# Till, then plant, with the act itself: the cell the line was round is the one that changes.
		rover._till_under_rover("", 0)
		await _frames()
		if not GameState.tilled_cells.has(under) or not rover.space_works_soil():
			return "Space tills %s, and an empty tilled cell can be planted." % under
		if GameState.plant_crop(under, "", 0) != "":
			return "The test could not plant."
		if rover.space_works_soil():
			return "Over a crop still growing Space changes nothing."
		GameState.plantings[under]["days_grown"] = 99
		if not rover.space_works_soil():
			return "Over a ready crop Space harvests."
		return "")


func test_the_line_is_gone_where_space_does_something_else_or_nothing() -> String:
	return await _on_soil(func(rover: RoverController, outline: TillOutline, _grid: FarmGrid) -> String:
		var look := func() -> bool:
			outline._process(TillOutline.ASK_S)
			return outline.visible
		if not look.call():
			return "It should show first."
		rover.global_position = Vector3(300.0, 0.0, 5.0)
		if look.call():
			return "It shows on rock."
		rover.global_position = Vector3(3.0, 0.0, 5.0)
		CoopWalkers.out[HOST] = [3.0, 0.0, 9.0, 0.0, 0.0]
		if look.call():
			return "It shows for a player on foot."
		CoopWalkers.out.clear()
		GameState.rover_in_tunnels = true
		var away: bool = GameState.rover_is_away(rover.rover_id)
		var shown: bool = look.call()
		GameState.rover_in_tunnels = false
		if not away or shown:
			return "It shows while the rover is away (%s)." % away
		var root := Node3D.new()
		rover.get_parent().add_child(root)
		var fissure := OreFissure.new()
		fissure.fissure_id = &"test_easy_fissure"
		root.add_child(fissure)
		fissure.global_position = rover.global_position
		rover.ore_fissures_root = root
		if fissure.is_available() and look.call():
			return "Over a fissure Space drills."
		rover.ore_fissures_root = null
		if not fissure.is_available() or not look.call():
			return "With no fissure it comes back."
		return "")


## The rule looks at every fissure and boulder: not in every frame.
func test_the_rule_is_not_asked_every_frame() -> String:
	return await _on_soil(func(rover: RoverController, outline: TillOutline, _grid: FarmGrid) -> String:
		outline._process(TillOutline.ASK_S)
		CoopWalkers.out[HOST] = [3.0, 0.0, 9.0, 0.0, 0.0]
		outline._process(TillOutline.ASK_S * 0.25)
		if not outline.visible:
			return "It asked again at once."
		outline._process(TillOutline.ASK_S)
		if outline.visible:
			return "It never asked again."
		CoopWalkers.out.clear()
		rover.global_position.x += 2.0
		outline._process(0.0)
		var under: Vector3i = rover.cell_under()
		return "" if outline.visible and outline.shown_cell() == Vector2i(under.x, under.z) else "Another cell is asked about at once.")


# --- The farm's hint and north -----------------------------------------------------------

func test_the_farms_hint_has_a_chip_and_the_farm_a_north() -> String:
	return await _apart(func() -> String:
		CoopWalkers.out[HOST] = [0.0, Terrain.height(Vector2(0.0, 40.0), GameState.dug), 40.0, 0.0, 0.0]
		var farm: Node = FarmScene.instantiate()
		_tree().root.add_child(farm)
		await _tree().physics_frame
		await _frames(3)
		var problem: String = await _hint_and_north(farm)
		farm.get_parent().remove_child(farm)
		farm.free()
		return problem)


func _hint_and_north(farm: Node) -> String:
	var hint: Label = farm.get(&"_hover_hint")
	var chip := farm.find_child("HintChip", true, false) as HintChip
	if chip == null:
		return "The hint has nothing behind it."
	if chip.get_index() > hint.get_index():
		return "The chip is over the words."
	farm.set_process(false)
	for words: String in ["Press E", "A long line of hint text that has to break over two lines, because it says far more than one line of this size has room for on the farm's picture."]:
		hint.text = words
		await _frames()
		if not chip.visible or not chip.get_rect().encloses(chip.words_rect()) or chip.words_rect().size.x < 20.0:
			return "The chip %s should hold the words %s (shown: %s)." % [chip.get_rect(), chip.words_rect(), chip.visible]
		if chip.size.x > hint.size.x + 20.0 or chip.get_rect().end.y > hint.get_parent_area_size().y:
			return "The chip %s should stay by its line %s." % [chip.get_rect(), hint.get_rect()]
	if chip.size.y < hint.get_line_height() * 2.0 or hint.get_line_count() != 2:
		return "Two lines must fit: the chip is %.0f px high for %d lines." % [chip.size.y, hint.get_line_count()]
	hint.text = ""
	await _frames()
	if chip.visible:
		return "An empty line leaves its chip behind."
	var mark := farm.find_child("NorthMark", true, false) as NorthMark
	if mark == null:
		return "Nothing shows north."
	var camera: Camera3D = farm.get(&"_world_camera")
	var north := Vector2(5.0, -20.0)
	if PlaceBearing.bearing_word(Vector2(5.0, 5.0), north) != "N" or mark.way.distance_to(QuestGuide.screen_way(camera.global_basis, Vector2(5.0, 5.0), north)) > 0.01:
		return "N points %s, and north runs %s." % [mark.way, QuestGuide.screen_way(camera.global_basis, Vector2(5.0, 5.0), north)]
	var phone: FieldPhoneHUD = farm.get(&"_hud")
	var config: ConfigFile = GameSettings._config()
	var before: Variant = config.get_value("phone", "put_away", null)
	var problem: String = ""
	for away: bool in [false, true]:
		config.set_value("phone", "put_away", away)
		GameSettings.bus().phone_changed.emit()
		await _frames()
		var box: Rect2 = mark.get_global_rect()
		var beside: Rect2 = phone.strip.get_global_rect() if away else phone.get_global_rect()
		if phone.put_away != away or not mark.is_visible_in_tree() or not mark.get_viewport_rect().encloses(box) or box.intersects(beside) or box.intersects(hint.get_global_rect()) or (not away and box.end.x > beside.position.x):
			problem = "It should stand clear of the phone or watch and over the hint (away: %s): %s, %s, hint %s." % [away, box, beside, hint.get_global_rect()]
			break
	config.set_value("phone", "put_away", before)
	GameSettings.bus().phone_changed.emit()
	if problem != "":
		return problem
	var till := farm.find_child("TillOutline", true, false) as TillOutline
	if till == null or till.rover != farm.get(&"_rover"):
		return "The farm has no line round the cell under its rover."
	return ""


# --- The pause menu ---------------------------------------------------------------------

func test_the_switches_say_on_or_off() -> String:
	var path: String = GameSettings.path
	DirAccess.remove_absolute(SETTINGS_PATH)
	GameSettings.path = SETTINGS_PATH
	GameSettings.reset()
	GameSettings.set_reduced_effects(false)
	var blocked: bool = RoverController.input_blocked
	var pause := PauseUI.new()
	_tree().root.add_child(pause)
	var problem: String = ""
	for button: CheckButton in [pause._rows.reduced_effects]:
		for on: bool in [true, false]:
			button.button_pressed = on
			if not button.text.contains(": ON" if on else ": OFF"):
				problem = "'%s' while it is %s." % [button.text, "on" if on else "off"]
	# Changed elsewhere, it is right again when the menu opens.
	GameSettings.set_reduced_effects(true)
	pause.open()
	if problem == "" and not pause._rows.reduced_effects.text.ends_with(": ON"):
		problem = "Opened with it on: '%s'." % pause._rows.reduced_effects.text
	pause.close()
	pause.free()
	RoverController.input_blocked = blocked
	DirAccess.remove_absolute(SETTINGS_PATH)
	GameSettings.path = path
	GameSettings.reset()
	return problem


func test_photo_mode_puts_both_squares_away() -> String:
	var photo := PhotoMode.new()
	var view := SubViewport.new()
	_tree().root.add_child(view)
	photo._view = view
	var till := TillOutline.new()
	var dig := DigOutline.new()
	view.add_child(till)
	view.add_child(dig)
	var both: bool = photo._is_over_the_view(till) and photo._is_over_the_view(dig)
	photo._view = null
	view.free()
	# It never opened, so its own controls have no parent to free them.
	for property: Dictionary in photo.get_property_list():
		var held: Variant = photo.get(property["name"]) if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE else null
		if is_instance_valid(held) and held is Node:
			(held as Node).free()
	photo.free()
	return "" if both else "A square would be in the postcard."


## Slice 452: the LOOM and FAST TRAVEL signs are drawn over the terrarium in front of them; the cal
## pad's name floats above the hint.
func test_the_dome_console_signs_draw_over_the_tank_and_the_pad_sign_floats_high() -> String:
	for console: Node3D in [LoomConsole.new(), FastTravelConsole.new()]:
		# _ready builds the sign; a node outside the tree is not ready, so ask for it directly.
		console._ready()
		var sign3d: Label3D = console.find_children("*", "Label3D", false, false)[0]
		var problem := ""
		if not sign3d.no_depth_test:
			problem = "%s is hidden behind what stands in front of it." % sign3d.text
		console.free()
		if problem != "":
			return problem
	for entry: Dictionary in PlaceLabels.entries():
		if entry["name"] == "FIELD CAL PAD" and float(entry["height_m"]) < PlaceLabels.PAD_HEIGHT_M:
			return "The pad's name is low again."
	return ""


func test_space_drills_the_nearest_outcrop() -> String:
	var held_guest: bool = FarmCommands.guest
	var held_remote: Callable = FarmCommands.remote
	var held_mined: Dictionary = GameState.mined_fissures.duplicate(true)
	GameState.mined_fissures.clear()
	var asked: Array = []
	FarmCommands.cancel_wait()
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		asked.append([action, arguments.duplicate()])
		return true
	var rover := RoverController.new()
	rover.rover_id = "test_rover"
	_tree().root.add_child(rover)
	var root := Node3D.new()
	_tree().root.add_child(root)
	# The farther one comes first, so taking the first in reach would show.
	for spot: Array in [[&"FissureA", 1.5], [&"FissureB", 0.3]]:
		var fissure := OreFissure.new()
		fissure.fissure_id = spot[0]
		root.add_child(fissure)
		fissure.global_position = rover.global_position + Vector3(float(spot[1]), 0.0, 0.0)
	rover.ore_fissures_root = root
	rover._till_under_rover("", 0)
	var problem: String = ""
	if asked != [[&"mine_fissure", [&"FissureB"]]]:
		problem = "Space must drill the nearest outcrop: %s" % [asked]
	rover.free()
	root.free()
	GameState.mined_fissures.assign(held_mined)
	FarmCommands.remote = held_remote
	FarmCommands.guest = held_guest
	return problem
