extends RefCounted

const GameStateScript = preload("res://scripts/autoload/GameState.gd")


func test_rover_on_a_bank() -> String:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	gs.local_player_id = "player_1"
	var held: Dictionary = CoopWalkers.out
	CoopWalkers.out = {}
	var problem: String = _bank_problem(gs)
	if problem == "":
		problem = _pucker_bank_problem(gs)
	CoopWalkers.out = held
	gs.free()
	return problem


func _bank_problem(gs: Node) -> String:
	for z: int in range(WestRiver.AREA.position.y, WestRiver.AREA.end.y):
		for x: int in range(WestRiver.AREA.position.x, WestRiver.AREA.end.x):
			var at := Vector2(x + 0.5, z + 0.5)
			if WestRiver.shore_m(at) > WestRiver.REACH_M or Terrain.clear_of_deep(at) != at or RiverPumpSite.covers(at, Terrain.ROVER_REACH_M):
				continue
			var centre: float = Terrain.height(at, gs.dug)
			var pose := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(at.x, centre, at.y))
			var high: float = Terrain.highest_under(pose, gs.dug)
			if high - centre <= RiverSave.OFF_GROUND_M:
				continue
			var ground := TerrainGround.new()
			ground._dug = gs.dug
			var live: float = ground.highest_under(pose, Terrain.ROVER_HALF_LENGTH_M, Terrain.ROVER_HALF_WIDTH_M)
			ground.free()
			# Both use one formula now, so it is worked out here once more.
			var by_hand: float = -INF
			for along: float in [-1.2, -0.6, 0.0, 0.6, 1.2]:
				for across: float in [-0.8, -0.4, 0.0, 0.4, 0.8]:
					var under: Vector3 = pose * Vector3(across, 0.0, along)
					by_hand = maxf(by_hand, Terrain.height(Vector2(under.x, under.z), gs.dug))
			if not is_equal_approx(live, high) or not is_equal_approx(by_hand, high):
				return "The saved and live rover heights differ."
			for lift: float in [0.0, 1.0, -1.0]:
				pose.origin.y = high + lift
				gs.rover_transforms[gs.ROVER] = pose
				var count: int = RiverSave.settle(gs)
				var wanted: float = high if lift == 0.0 else high + 0.05
				if count != int(lift != 0.0) or not is_equal_approx(gs.rover_transforms[gs.ROVER].origin.y, wanted):
					return "Rover on bank, lift %s: moved %d, pose %s." % [lift, count, gs.rover_transforms[gs.ROVER]]
			CoopWalkers.out = {"friend": [at.x, high, at.y, 0.0, 0.0]}
			RiverSave.settle(gs)
			if not is_equal_approx(CoopWalkers.spot(CoopWalkers.out.friend).y, high):
				return "River settlement moved a walker."
			CoopWalkers.out.clear()
			return ""
	return "No steep bank found."


func _pucker_bank_problem(gs: Node) -> String:
	# At the lake walkers still use the height at their feet.
	for z: int in range(int(PuckerLake.BOUNDS.position.y) * 4, int(PuckerLake.BOUNDS.end.y) * 4):
		for x: int in range(int(PuckerLake.BOUNDS.position.x) * 4, int(PuckerLake.BOUNDS.end.x) * 4):
			var at := Vector2(x, z) * 0.25
			if not PuckerLake.barren(at) or PuckerLake.gap_m(at) < Terrain.ROVER_HALF_WIDTH_M - 0.05:
				continue
			var centre: float = Terrain.height(at, gs.dug)
			var pose := Transform3D(Basis.IDENTITY, Vector3(at.x, centre, at.y))
			var high: float = Terrain.highest_under(pose, gs.dug)
			if high - centre <= RiverSave.OFF_GROUND_M:
				continue
			pose.origin.y = high
			gs.rover_transforms[gs.ROVER] = pose
			CoopWalkers.out = {"friend": [at.x, high, at.y, 0.0, 0.0]}
			var count: int = RiverSave.settle(gs)
			if count != 1 or gs.rover_transforms[gs.ROVER] != pose or not is_equal_approx(CoopWalkers.spot(CoopWalkers.out.friend).y, centre):
				return "Lake settlement should lower the walker alone."
			return ""
	return "No steep lake bank found."


func test_hush_cancels_a_pending_close() -> String:
	var helper = load("res://tests/test_farm_sounds_two.gd").new()
	var sounds = helper._listening()
	var screen: Control = helper._screen()
	sounds._watch_screens()
	screen.free()
	sounds._watch_screens()
	var pending: bool = not sounds._gone.is_empty()
	sounds._hush()
	# End the audio hush before the delayed close would be due.
	sounds._hush_s = 0.0
	var problem: String = ""
	for i: int in sounds.CLOSE_FRAMES + 1:
		sounds._watch_screens()
	if not pending or not sounds._gone.is_empty() or sounds._close_in != 0 or not sounds._wanted.is_empty():
		problem = "A pending close survived the hush."
	sounds._on_answered(&"plant_deliver", [], {"ok": true})
	if problem == "" and not sounds._wanted.is_empty():
		problem = "Delivery without arguments asked for a sound."
	sounds._watch_screens()
	if problem == "" and (not sounds._screens.is_empty() or not sounds._gone.is_empty() or not sounds._wanted.is_empty()):
		problem = "An empty screen frame changed the sounds."
	# With a sound waiting there is something for that frame to change.
	sounds._watch_screens()
	sounds.ask(&"sell")
	sounds._watch_screens()
	if problem == "" and (not sounds._screens.is_empty() or not sounds._gone.is_empty() or sounds._wanted.size() != 1 or not sounds._wanted.has(&"sell")):
		problem = "An empty screen frame changed what was waiting: %s." % [sounds._wanted.keys()]
	sounds.free()
	return problem


func test_picker_offer_until_apply() -> String:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.local_player_id = "player_2"
	var checks: Array[bool] = [PickerUI.should_offer_for_guest(gs, true)]
	gs.player_loadouts[gs.local_player_id] = {"name": "", "parts": {}}
	checks.append(PickerUI.should_offer_for_guest(gs, true))
	checks.append(not PickerUI.should_offer_for_guest(gs, false))
	gs.player_loadouts[gs.local_player_id]["name"] = "Quill"
	checks.append(not PickerUI.should_offer_for_guest(gs, true))
	gs.player_loadouts[gs.local_player_id]["name"] = ""
	gs.player_loadouts[gs.local_player_id]["parts"] = {Loadout.HEAD: &"sun_brim_hat"}
	checks.append(not PickerUI.should_offer_for_guest(gs, true))
	gs.player_loadouts.clear()
	checks.append(gs.set_loadout("", Loadout.encode({Loadout.HEAD: &"sun_brim_hat"})) == "")
	checks.append(not PickerUI.should_offer_for_guest(gs, true))
	gs.free()
	return "" if not checks.has(false) else "Picker offer checks: %s" % [checks]


## Keys go in at the root window, as they do in play. It hands them to the open list.
func test_alt_enter_with_a_dropdown_open() -> String:
	var helper = load("res://tests/test_screen_settings.gd").new()
	return await helper._apart(func(fake) -> String:
		GameSettings.set_full_screen(false)
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var layer := CanvasLayer.new()
		var option := OptionButton.new()
		option.add_item("One")
		option.add_item("Two")
		layer.add_child(option)
		root.add_child(layer)
		# The list is there before the listener, the window at the end comes after it.
		GameSettings.start_screen()
		await helper._frames()
		var picked: Array[int] = [0]
		var presses: Array[int] = [0]
		option.item_selected.connect(func(_index: int) -> void: picked[0] += 1)
		option.pressed.connect(func() -> void: presses[0] += 1)
		var problem: String = ""
		for code: Key in [KEY_ENTER, KEY_KP_ENTER]:
			option.grab_focus()
			option.show_popup()
			option.get_popup().set_focused_item(1)
			await helper._frames()
			if not option.get_popup().visible:
				problem = "The dropdown did not open for key %d." % code
				break
			var before: bool = GameSettings.full_screen()
			var said: int = fake.said.size()
			helper._enter(true, code)
			var echo := InputEventKey.new()
			echo.keycode = code
			echo.alt_pressed = true
			echo.pressed = true
			echo.echo = true
			root.push_input(echo)
			if GameSettings.full_screen() == before or fake.said.size() != said + 1 or picked[0] != 0 or presses[0] != 0:
				problem = "Dropdown open, key %d: full %s to %s, told %d times, %d picked, %d pressed." % [code, before, GameSettings.full_screen(), fake.said.size() - said, picked[0], presses[0]]
				break
			option.get_popup().hide()
			await helper._frames()
			helper._enter(true, code)
			if GameSettings.full_screen() != before or fake.said.size() != said + 2 or presses[0] != 0:
				problem = "Dropdown closed again, it must still switch once."
				break
		# Enter alone still picks from the list.
		if problem == "":
			option.show_popup()
			option.get_popup().set_focused_item(1)
			await helper._frames()
			var held: bool = GameSettings.full_screen()
			helper._enter(false)
			if picked[0] != 1 or GameSettings.full_screen() != held:
				problem = "Enter alone picked %d times." % picked[0]
		# A window with a button in it: the button must not take the key either.
		if problem == "":
			var window := Popup.new()
			var button := Button.new()
			window.add_child(button)
			layer.add_child(window)
			button.pressed.connect(func() -> void: presses[0] += 1)
			window.popup(Rect2i(0, 0, 200, 100))
			button.grab_focus()
			await helper._frames()
			var was: bool = GameSettings.full_screen()
			presses[0] = 0
			helper._enter(true)
			if GameSettings.full_screen() == was or presses[0] != 0:
				problem = "Button in a window: full %s to %s, %d presses." % [was, GameSettings.full_screen(), presses[0]]
		layer.free()
		return problem)


func _lockers(many: int, wide: float) -> Mesh:
	var parent := Node3D.new()
	BShiftProps.lockers(parent, many, wide, Vector3.ZERO)
	var mesh: Mesh = (parent.get_node("Lockers") as MeshInstance3D).mesh
	parent.free()
	return mesh


func _cards(board: Vector2, years: int, crew: int) -> Mesh:
	var parent := Node3D.new()
	BShiftProps.card_wall(parent, board, years, crew, Vector3.ZERO)
	var mesh: Mesh = (parent.get_node("Cards") as MeshInstance3D).mesh
	parent.free()
	return mesh


static func _triangles(mesh: Mesh) -> int:
	var count: int = 0
	for i: int in mesh.get_surface_count():
		count += (mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return count


## The points and normals of `mesh` within `reach` of `middle`.
static func _near(mesh: Mesh, middle: Vector3, reach: float) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for i: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for j: int in points.size():
			if points[j].distance_to(middle) < reach:
				out[0].append(points[j] - middle)
				out[1].append((arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)[j])
	return out


## How many of the eight corners of a box `size` big have a point right on them.
static func _sharp_corners(points: PackedVector3Array, size: Vector3) -> int:
	var count: int = 0
	for i: int in 8:
		var corner: Vector3 = size * 0.5 * Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
		for p: Vector3 in points:
			if p.distance_to(corner) < 0.002:
				count += 1
				break
	return count


static func _slanted(normals: PackedVector3Array) -> int:
	var count: int = 0
	for n: Vector3 in normals:
		if n.abs()[n.abs().max_axis_index()] < 0.98:
			count += 1
	return count


func test_round_kit_cache_separates_sizes() -> String:
	var many: int = BShiftProps.OPEN_LOCKER + 2
	var board := Vector2(2, 1)
	var lockers: Mesh = _lockers(many, 0.8)
	var cards: Mesh = _cards(board, 3, 2)
	if _lockers(many, 0.8) != lockers or _cards(board, 3, 2) != cards:
		return "The same size must share its mesh."
	var others: Array[Mesh] = [_lockers(many, 1.0), _lockers(many + 1, 0.8), _cards(Vector2(3, 1), 3, 2), _cards(Vector2(2, 2), 3, 2), _cards(board, 4, 2), _cards(board, 3, 3)]
	for i: int in others.size():
		if others[i] == lockers or others[i] == cards:
			return "Size %d reused the mesh of another size." % i
	# The lockers stand side by side with 3 cm between; the rack is 24 cm larger than its board.
	for row: Array in [[lockers, many * 0.8 - 0.03, -1.0], [others[0], many * 1.0 - 0.03, -1.0], [others[1], (many + 1) * 0.8 - 0.03, -1.0],
			[cards, 2.24, 1.24], [others[2], 3.24, 1.24], [others[3], 2.24, 2.24], [others[4], 2.24, 1.24], [others[5], 2.24, 1.24]]:
		var size: Vector3 = (row[0] as Mesh).get_aabb().size
		if absf(size.x - row[1]) > 0.005 or (row[2] > 0.0 and absf(size.y - row[2]) > 0.005):
			return "Drawn %s large, wanted %s." % [size, row.slice(1)]
	for mesh: Mesh in [lockers, cards]:
		if mesh.get_surface_count() != 1:
			return "Painted wood and steel are one surface, got %d." % mesh.get_surface_count()
	# Cards and rails are square boxes of 16 triangles: one more year is a card each, one more in the crew a rail and three cards.
	var more: Array[int] = [_triangles(others[4]) - _triangles(cards), _triangles(others[5]) - _triangles(cards)]
	return "" if more == ([32, 64] as Array[int]) else "Cards and rails must stay square boxes: %s more triangles." % [more]


## A square box is for that one box: what the kit draws next is rounded again, also when it had nothing to draw.
func test_a_square_box_leaves_the_next_shape_rounded() -> String:
	var kit := RoundKit.new()
	kit.box(Vector3.ONE, Color.WHITE, Vector3(-5, 0, 0))
	kit.square_box(Vector3.ONE, Color.WHITE, Vector3.ZERO)
	kit.box(Vector3.ONE, Color.WHITE, Vector3(5, 0, 0))
	kit.ball(Vector3.ONE, Color.WHITE, Vector3(-10, 0, 0), Vector3.ZERO, 12)
	kit.square_box(Vector3.ZERO, Color.WHITE, Vector3.ZERO)
	kit.ball(Vector3.ONE, Color.WHITE, Vector3(10, 0, 0), Vector3.ZERO, 12)
	var other := RoundKit.new()
	other.box(Vector3.ONE, Color.WHITE, Vector3(15, 0, 0))
	var mesh: Mesh = kit.mesh()
	var square: Array[PackedVector3Array] = _near(mesh, Vector3.ZERO, 1.0)
	var alone := RoundKit.new()
	alone.square_box(Vector3.ONE, Color.WHITE)
	var sides: int = _triangles(alone.mesh())
	if _sharp_corners(square[0], Vector3.ONE) != 8 or sides != 16 or _slanted(square[1]) != 0:
		return "A square box has 8 sharp corners and flat sides: %d, %d triangles, %d slanted." % [_sharp_corners(square[0], Vector3.ONE), sides, _slanted(square[1])]
	for x: float in [-5.0, 5.0, 15.0]:
		var near: Array[PackedVector3Array] = _near(other.mesh() if x == 15.0 else mesh, Vector3(x, 0, 0), 1.0)
		if near[0].is_empty() or _sharp_corners(near[0], Vector3.ONE) != 0 or _slanted(near[1]) == 0:
			return "The box at %f must be rounded: %d sharp corners, %d slanted." % [x, _sharp_corners(near[0], Vector3.ONE), _slanted(near[1])]
	for x: float in [-10.0, 10.0]:
		var ball: Array[PackedVector3Array] = _near(mesh, Vector3(x, 0, 0), 1.0)
		var ways: Dictionary[int, bool] = {}
		for i: int in ball[0].size():
			var p: Vector3 = ball[0][i]
			if absf(p.y) < 0.01:
				ways[roundi(rad_to_deg(atan2(p.z, p.x)))] = true
			# A soft ball is lit straight out from its middle, within 11 degrees; flat faces are 20 off at their corners.
			if p.normalized().dot(ball[1][i]) < 0.98:
				return "The ball at %f must be lit softly, not face by face." % x
		if ways.size() != 12:
			return "The ball at %f was asked for with 12 sides and has %d." % [x, ways.size()]
	return ""


## Without its model file a prop is a box of its own size, standing where the model would.
func test_a_missing_model_leaves_a_box() -> String:
	var size := Vector3(0.8, 0.4, 0.6)
	var stage := Node3D.new()
	GroundfallCamp._prop(stage, "no_such_model", size, Color.RED)
	var room := QuietHouseRoom.new()
	room._model("no_such_model", Vector3(1, 0, 2), size, Color.RED)
	var problem: String = ""
	for row: Array in [[stage, Vector3.ZERO], [room, Vector3(1, 0, 2)]]:
		var parts: Array[Node] = (row[0] as Node).find_children("*", "MeshInstance3D", true, false)
		var box: AABB = (parts[0] as MeshInstance3D).transform * (parts[0] as MeshInstance3D).get_aabb() if parts.size() == 1 else AABB()
		if not box.is_equal_approx(AABB(row[1] - Vector3(0.4, 0, 0.3), size)):
			problem = "%d parts, %s." % [parts.size(), box]
	for child: Node in stage.get_children():
		child.free()
	GroundfallCamp._prop(stage, "cute_fill_toolbox", size, Color.RED)
	if problem == "" and (stage.get_child_count() != 1 or stage.get_child(0) is MeshInstance3D or stage.get_child(0).find_children("*", "MeshInstance3D", true, false).is_empty()):
		problem = "With its file there, the model is drawn and no box."
	stage.free()
	room.free()
	return problem


func test_letters_cap_large_rows_and_keep_the_newest() -> String:
	var long_text: String = "a".repeat(100000)
	var huge: Dictionary = {"day": 1, "who": long_text, "text": long_text, "owner": ""}
	var cleaned: Array[Dictionary] = Letters.clean([huge])
	if cleaned.size() != 1 or cleaned[0].who.length() != Letters.TEXT_MAX or cleaned[0].text.length() != Letters.TEXT_MAX:
		return "A huge letter was not capped."
	var rows: Array[Dictionary] = [
		{"day": -1, "who": "Rick", "text": "Yesterday's.", "owner": ""},
		{"day": 12, "who": "Dispatch", "text": "[HR & Morale] Smile. Warmly, Dispatch.", "owner": ""},
		{"day": 12, "who": "Roz", "text": "Today's.", "owner": ""},
	]
	if Letters.clean(rows) != rows:
		return "An ordinary letter changed."
	for i: int in Letters.MOST:
		rows.append({"day": i, "who": "Rick", "text": "One.", "owner": ""})
	if Letters.clean(rows) != rows.slice(3):
		return "The newest letters were not kept in order."
	var gs: Node = GameStateScript.new()
	var kept: bool = Letters.keep(gs, "RICK: " + long_text)
	var good: bool = kept and gs.letters.size() == 1 and gs.letters[0].text.length() == Letters.TEXT_MAX
	gs.free()
	return "" if good else "A new letter was not capped."


func _dial_key(dial: CurioWheels, code: Key, unicode: int, shift: bool = false) -> bool:
	var event := InputEventKey.new()
	event.keycode = code
	event.unicode = unicode
	event.shift_pressed = shift
	event.pressed = true
	return dial.type_key(event, dial.get_viewport().gui_get_focus_owner() as Button)


func test_curio_typed_signs_and_decimal_comma() -> String:
	var dial := CurioWheels.new({"signed_whole": 2, "decimals": 1})
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	root.add_child(dial)
	dial.keys[0].text = SP811.MINUS
	dial.keys[0].grab_focus()
	var checks: Array[bool] = []
	checks.append(_dial_key(dial, KEY_EQUAL, 43, true) and dial.keys[0].text == "+")
	checks.append(_dial_key(dial, KEY_NONE, 45) and dial.keys[0].text == SP811.MINUS)
	checks.append(_dial_key(dial, KEY_2, 50))
	checks.append(_dial_key(dial, KEY_KP_PERIOD, 44) and dial.keys[dial._point].has_focus())
	checks.append(_dial_key(dial, KEY_5, 53) and is_equal_approx(dial.answer(), -2.5))
	dial.retry()
	checks.append(_dial_key(dial, KEY_PLUS, 0) and dial.keys[0].text == "+")
	checks.append(_dial_key(dial, KEY_COMMA, 44) and dial.keys[dial._point].has_focus())
	# The comma left the focus on the point, so the period starts from elsewhere.
	dial.keys[0].grab_focus()
	checks.append(dial.keys[0].has_focus())
	checks.append(_dial_key(dial, KEY_PERIOD, 0) and dial.keys[dial._point].has_focus())
	dial.free()
	return "" if not checks.has(false) else "Curio key checks: %s" % [checks]
