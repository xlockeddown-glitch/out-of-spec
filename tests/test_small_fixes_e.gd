extends RefCounted

const Books = preload("res://tests/test_elevator_case.gd")
const Sheet = preload("res://tests/test_elevator_sheet.gd")

var _books := Books.new()
var _sheet := Sheet.new()


func test_unwritten_height_has_its_own_free_hint() -> String:
	return _sheet._with(func() -> String:
		var state: Dictionary = GameState.elevator_state
		state.stage = "ordered"
		state.matched = true
		state.readings = _books._rows()
		var heights: Dictionary = _books._sheet()
		heights.erase("f2")
		var slip: Dictionary = ElevatorCase.sheet_slip(state, heights)
		var hint: String = ElevatorCase.hint("sheet", slip)
		if slip != { "slip": "no_height", "place": "f2" } or not hint.contains(ElevatorPage.floor_name("f2")) or slip.slip not in ElevatorSheet.HOW:
			return "An unwritten Floor 2 height gave %s and '%s'." % [slip, hint]
		_sheet._at(ElevatorRooms.LOBBY_ID, "card")
		var before: String = _sheet._all()
		var answer: Dictionary = _sheet._answer("sheet", heights)
		if answer.ok or answer.get("cost", false) or _sheet._all() != before:
			return "Sending an incomplete sheet changed the clock or book."
		state.readings.clear()
		slip = ElevatorCase.sheet_slip(state, heights)
		if slip.slip != "missing" or "height" in ElevatorCase.hint("sheet", slip).to_lower():
			return "A missing pair should ask only for air."
		return ""
	)


func test_share_line_reaches_both_ticks_and_skips_the_words() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var kept: Array = [root.size, root.content_scale_size, root.content_scale_factor]
	# Measure desktop geometry with the strip's theme and window scaling applied.
	var desktop := Vector2i(1920, 1080)
	root.size = desktop
	root.content_scale_size = GameSettings.units_for(desktop)
	root.content_scale_factor = 1.0
	var strip := ElevatorSheetUI.Strip.new()
	strip.size = Vector2(960, 116)
	root.add_child(strip)
	var deadline: SceneTreeTimer = root.get_tree().create_timer(2.0)
	var ready := false
	while deadline.time_left > 0.0:
		var font: Font = strip.get_theme_default_font()
		if root.size == desktop and not PhoneZoom.is_small() and font != null and font.get_height(18) > 1.0:
			ready = true
			break
		await root.get_tree().process_frame
	if not ready:
		strip.free()
		root.size = kept[0]
		root.content_scale_size = kept[1]
		root.content_scale_factor = kept[2]
		return "The share line's desktop window or font was not ready within two seconds."
	var problem: String = ""
	for mars: bool in [false, true]:
		for step: int in range(50, 101):
			strip.lay(step / 100.0, mars)
			var pieces: Array[Vector2] = strip.share_lines()
			if pieces.is_empty() or not is_zero_approx(pieces[0].x) or not is_equal_approx(pieces[-1].y, strip.size.y):
				problem = "The share line should reach both ticks."
				break
			for piece: Vector2 in pieces:
				for word: Dictionary in strip.words():
					var box: Rect2 = strip.word_box(word)
					var x: float = strip.x_of(strip.share)
					if x + 2.0 > box.position.x and x - 2.0 < box.end.x and piece.x < box.end.y and piece.y > box.position.y:
						problem = "At %.2f the share line crosses '%s'." % [strip.share, word.said]
		# Beside the heading the line runs on through the middle, and is not only a tick at each edge.
		var title: Rect2 = Rect2()
		for word: Dictionary in strip.words():
			if word.said == strip.heading():
				title = strip.word_box(word).grow(strip.LINE_WIDE)
		for k: int in range(500, 1001):
			strip.lay(k / 1000.0, mars)
			var x: float = strip.x_of(strip.share)
			var longest: float = 0.0
			for piece: Vector2 in strip.share_lines():
				longest = maxf(longest, piece.y - piece.x)
			if (x < title.position.x or x > title.end.x) and longest < strip.size.y * 0.25:
				problem = "At %.3f the share line's longest piece is only %.0f px." % [strip.share, longest]
	strip.free()
	root.size = kept[0]
	root.content_scale_size = kept[1]
	root.content_scale_factor = kept[2]
	return problem


func test_matched_words_allow_for_barometer_scatter() -> String:
	var nominal: float = ElevatorCase.num("air/second_offset_pa")
	var differences: Dictionary = {}
	for seed_value: int in [13, 443, 8041]:
		for minute: int in 200:
			var first: int = ElevatorCase.read_pa(seed_value, ElevatorCase.LOBBY, ElevatorCase.FIRST, true, minute, -1)
			var second: int = ElevatorCase.read_pa(seed_value, ElevatorCase.LOBBY, ElevatorCase.SECOND, true, minute, -1)
			var difference: int = second - first
			if absf(difference - nominal) > 3.0:
				return "The same-minute readings differed by %d Pa." % difference
			differences[difference] = true
	if differences.size() < 2:
		return "The second meter always read exactly the same amount higher."
	return "" if "about" in ElevatorSheet.line("matched").to_lower() else "The match claims an exact difference."


func test_floor_piece_uses_the_first_matching_marker() -> String:
	var floor_props := ElevatorFloorProps.new()
	floor_props._set_down(["luggage_desk", Vector3(2, 0, 1), 0.0])
	floor_props._set_down(["luggage_desk", Vector3(-2, 0, 1), 0.0])
	floor_props._set_down(["bell_case", Vector3.ZERO, 0.0, "Case"])
	var first: Node = floor_props.pieces[0].get_node("Case")
	var hangs_on_first: bool = floor_props.pieces[2].get_parent() == first
	floor_props.free()
	return "" if hangs_on_first else "The bell case missed the first desk's marker."


func test_open_rack_keeps_its_draft_when_asked_to_open_again() -> String:
	var rack: RefCounted = load("res://tests/test_elevator_rack_ui.gd").new()
	return await rack._in_room("called", func(scene: WalkAreaScene) -> String:
		var page: ElevatorRackUI = await rack._open(scene)
		if page == null:
			return "The rack page did not open."
		await rack._press(page, "more")
		var draft: int = page._total
		ElevatorRackUI.open_for(scene)
		var pages: Array[Node] = scene.get_children().filter(func(child: Node) -> bool: return child is ElevatorRackUI)
		return "" if pages == [page] and page._total == draft else "A second open changed the rack page or its draft."
	)


func test_host_and_guest_set_the_rack_in_the_same_moment() -> String:
	var coop: RefCounted = load("res://tests/test_elevator_coop.gd").new()
	var net: RefCounted = coop._net
	return net._play(func(farm: Node, guest: Node) -> String:
		coop._start(farm)
		farm.elevator_state = ElevatorCase.clean()
		farm.elevator_state.stage = "called"
		var quest: String = ElevatorQuests.QUEST_ID
		farm.quest_state[quest] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [farm.local_player_id], "done": -1 }
		for who: String in [farm.local_player_id, coop._id(guest)]:
			coop._stand_at(who, ElevatorRooms.LOBBY_ID, "rack")
		# The first wrong total costs an hour and a miss. The same current wrong total is free.
		var now: float = GameClock.elapsed_days
		var wrong: Array = coop._send(net._host_end, &"elevator_weigh", [1500])
		var repeat: Array = coop._send(guest, &"elevator_weigh", [1500])
		if not net._both(func() -> bool: return wrong.size() == 1 and repeat.size() == 1):
			return "The two wrong totals did not both get replies."
		if wrong[0].ok or repeat[0].ok or wrong[0].line != repeat[0].line or farm.elevator_state.miss != 1 \
			or not is_equal_approx(GameClock.elapsed_days - now, ElevatorQuests.HOUR):
			return "Repeating the current wrong total should count as one mistake."
		var changes: Array[int] = []
		farm.elevator_changed.connect(func() -> void: changes.append(1))
		var set: Array = coop._send(net._host_end, &"elevator_weigh", [ElevatorCase.WEIGHT_RIGHT])
		var already: Array = coop._send(guest, &"elevator_weigh", [ElevatorCase.WEIGHT_RIGHT])
		if not net._both(func() -> bool: return set.size() == 1 and already.size() == 1):
			return "The two right totals did not both get replies."
		var steps: Array = farm.quest_state[quest].steps_done
		if changes.size() != 1 or steps.count("weight") != 1 or farm.elevator_state.stage != "running":
			return "The gate and its quest step should count once, got %s and %s." % [changes, steps]
		return "" if set[0].ok and already[0].ok and already[0].line == ElevatorQuests.line("already_set") else "The second player should hear that the rack is already set."
	)


func test_the_car_sleeper_keeps_the_mark_while_a_friend_is_up() -> String:
	var top: RefCounted = load("res://tests/test_elevator_top_coop.gd").new()
	return top._play(func(farm: Node, guest: Node, beds: Node) -> String:
		var host: String = farm.local_player_id
		var friend: String = top._b._id(guest)
		farm._set_place(friend, ZonePresence.FARM, 0)
		if not top._doze(top._net._host_end) or beds.still_up() != [friend]:
			return "The host should be asleep in the car, with the friend still up."
		var step: float = 1.0 / 1440.0
		GameClock.advance(step)
		farm._on_time_advanced(step)
		if not farm._car_sleepers.has(host):
			return "The clock dropped the sleeping host's mark while the friend was up."
		if beds.go_to_bed(friend) != "":
			return "The friend could not go to bed."
		return "" if farm.elevator_stage == ElevatorCase.TOP and farm._walkers().is_in_area(host, ElevatorRooms.CAR_ID) else "The car sleeper missed the ride at dawn."
	)


func test_port_rows_keep_the_buttons_still() -> String:
	var ui: RefCounted = load("res://tests/test_elevator_ui.gd").new()
	return await ui._text._at(1.0, func() -> String:
		return await ui._in_room(ElevatorRooms.LOBBY_ID, "ordered", func(scene: WalkAreaScene) -> String:
			var state: Dictionary = GameState.elevator_state
			state.readings.clear()
			var page := await ui._open(scene, "port") as ElevatorPortUI
			if page == null:
				return "The lobby port did not open."
			for capacity: int in [8, 4]:
				state.readings.clear()
				state.second_at = "" if capacity == 8 else ElevatorCase.LOBBY
				state.matched = capacity == 8
				page._refresh()
				await ui._world._frames(3)
				if page._empty_row_lines().size() != capacity:
					return "The empty list should show %d ruled rows." % capacity
				var buttons: Dictionary = {}
				for key: String in page._buttons:
					var button: Button = page._buttons[key]
					if button.is_visible_in_tree():
						buttons[key] = button.get_global_rect()
				var panel := page._title.get_parent().get_parent() as Control
				var height: float = panel.size.y
				for count: int in [1, 4, 8, 9]:
					while state.readings.size() < count:
						state.readings.append(_books._row(ElevatorCase.LOBBY, ElevatorCase.FIRST, state.readings.size()))
					page._refresh()
					await ui._world._frames(3)
					if not is_equal_approx(panel.size.y, height):
						return "At %d readings with %d rows, the page changed height." % [count, capacity]
					for key: String in buttons:
						if not (buttons[key] as Rect2).is_equal_approx(page._buttons[key].get_global_rect()):
							return "At %d readings with %d rows, '%s' moved." % [count, capacity, key]
			var players: Array[String] = CoopSession.players.duplicate()
			CoopSession.players.assign([GameState.local_player_id, "another_reader"])
			state.second_at = GameState.local_player_id
			page._refresh()
			await ui._world._frames(3)
			var fits: bool = page._match_title.get_line_count() == 1 and page._hold_status.get_line_count() == 1
			state.second_at = ElevatorCase.LOBBY
			CoopSession.players.assign(players)
			return "" if fits else "The port's match title or holding status wraps at normal text size."
		)
	)


## The cells have no place yet when the list is first drawn: its lines must be drawn again after that.
func test_the_empty_rows_are_ruled_as_soon_as_the_page_opens() -> String:
	var ui: RefCounted = load("res://tests/test_elevator_ui.gd").new()
	return await ui._in_room(ElevatorRooms.LOBBY_ID, "ordered", func(scene: WalkAreaScene) -> String:
		GameState.elevator_state.readings.clear()
		var drawn: Array = []
		scene.child_entered_tree.connect(func(child: Node) -> void:
			if child is ElevatorPortUI:
				child.ready.connect(func() -> void:
					child._grid.draw.connect(func() -> void: drawn.assign(child._empty_row_lines()))))
		var page := await ui._open(scene, "port") as ElevatorPortUI
		if page == null:
			return "The lobby port did not open."
		await ui._world._frames(3)
		var apart: Dictionary = {}
		for y: float in drawn:
			apart[roundi(y)] = true
		return "" if apart.size() == ElevatorPortUI.ROWS else "The page drew its %d free rows at %s." % [ElevatorPortUI.ROWS, drawn]
	)


func test_dial_needle_stays_inside_the_numbers() -> String:
	var dial := ElevatorPortUI.Dial.new()
	dial.size = Vector2(380, 250)
	var problem: String = ""
	for pa: int in range(0, 1201, 100):
		dial.show_pa(pa)
		var stroke: PackedVector2Array = dial.needle_line()
		for mark: int in 13:
			var box: Rect2 = dial.number_box(mark).grow(2.0)
			var bounds := AABB(Vector3(box.position.x, box.position.y, -1), Vector3(box.size.x, box.size.y, 2))
			if bounds.intersects_segment(Vector3(stroke[0].x, stroke[0].y, 0), Vector3(stroke[1].x, stroke[1].y, 0)) != null:
				problem = "At %d Pa the needle crosses the %d Pa number." % [pa, mark * 100]
	dial.free()
	return problem


func test_stool_line_follows_dusk_without_moving_focus() -> String:
	var ui: RefCounted = load("res://tests/test_elevator_ui.gd").new()
	return await ui._in_room(ElevatorRooms.CAR_ID, ElevatorCase.TOP, func(scene: WalkAreaScene) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 17.0 + 59.0 / 60.0)
		ElevatorCarUI.open_for(scene)
		var page: ElevatorCarUI
		for child: Node in scene.get_children():
			if child is ElevatorCarUI:
				page = child
		if page == null:
			return "The lever page did not open."
		page._close.grab_focus()
		for hour: float in [17.0 + 59.0 / 60.0, 18.0, 20.0]:
			GameClock.advance(maxf(0.0, GameClock.elapsed_at_hour(7, hour) - GameClock.elapsed_days))
			await ui._world._frames(2)
			var words: String = ElevatorLasts.line("stool") if is_equal_approx(hour, 18.0) else ElevatorTop.line("lever")
			if page._lever_line.text != PlayerText.glue(words) or ui._focus() != page._close:
				return "At %s the lever has '%s' or moved the focus." % [hour, page._lever_line.text]
		# A guest's clock moves without a step of time: only its own signal tells the page.
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 18.0)
		GameClock.guest_time_shown.emit()
		if page._lever_line.text != PlayerText.glue(ElevatorLasts.line("stool")):
			return "A guest's page did not follow the clock."
		return ""
	)


func test_desk_repeats_own_paid_words_after_a_friends_answer() -> String:
	var desk: RefCounted = load("res://tests/test_elevator_desk_ui.gd").new()
	var players: Array[String] = CoopSession.players.duplicate()
	var result: String = await desk._in_room(ElevatorSwap.ROOM_ID, func(scene: WalkAreaScene) -> String:
		var page := await desk._t._open(scene, "desk") as ElevatorDeskUI
		if page == null:
			return "The desk page did not open."
		if await desk._press(page, "give", "key") != "":
			return "The first number could not be given."
		var state: Dictionary = GameState.elevator_state
		var first: int = page._value
		if state.swap_wrong != first or state.miss != 1:
			return "The first number should have been paid for."
		var own_words: String = PlayerText.glue(ElevatorDeskUI.paid_text(state))
		var friend: String = "other_reader"
		CoopSession.players.append(friend)
		GameState._set_place(friend, VallesDepth.ZONE, 0)
		var spot: Vector3 = scene.area.cell_to_world(ElevatorRooms.CELLS[ElevatorSwap.ROOM_ID]["desk"])
		CoopWalkers.enter_area(friend, ElevatorSwap.ROOM_ID, [spot.x, spot.y, spot.z, 0.0, 0.0])
		var answer: Dictionary = FarmCommands.execute(friend, &"elevator_answer", ["swap", str(first + 100)])
		if not answer.get("cost", false) or state.miss != 2 or page._message.text == own_words:
			return "The friend should have paid for a different answer and put it on the page."
		var now: float = GameClock.elapsed_days
		if await desk._press(page, "give", "key") != "":
			return "The first number could not be pressed again."
		if not is_equal_approx(GameClock.elapsed_days, now) or state.miss != 2 or state.swap_wrong != first + 100:
			return "Repeating the first number changed the clock or the saved wrong answer."
		return "" if page._message.text == own_words else "The page kept the friend's words over the player's own hint."
	)
	CoopSession.players.assign(players)
	return result


func test_the_hotel_name_changes_on_open_pages_and_in_the_room() -> String:
	var ui: RefCounted = load("res://tests/test_elevator_ui.gd").new()
	var hotel: String = ElevatorSwap.ROOM_ID
	var problem: String = await ui._in_room(hotel, "measured", func(scene: WalkAreaScene) -> String:
		var port := await ui._open(scene, "port") as ElevatorPortUI
		if port == null or "SUMMIT HOTEL" not in scene.area.title or "Floor 2" not in port._where.text:
			return "The room and port should start with the old names."
		GameState.elevator_state.stage = "agreed"
		GameState.elevator_changed.emit()
		await ui._world._frames(3)
		if "HALFWAY HOTEL" not in scene.area.title or "Halfway Hotel" not in port._where.text:
			return "The room or its open port page kept the old name."
		port.free()
		ElevatorSheetUI.open_for(scene)
		var sheet := ui._page(scene) as ElevatorSheetUI
		if sheet == null or "Halfway Hotel" not in sheet._buttons["f2"].text:
			return "The sheet kept the old hotel name."
		sheet.free()
		ElevatorTapeUI.open_for(scene)
		var tape := ui._page(scene) as ElevatorTapeUI
		return "" if tape != null and "Halfway Hotel" in tape._buttons["f2"].text else "The tape kept the old hotel name."
	)
	if problem != "":
		return problem
	return await ui._in_room(ElevatorRooms.CAR_ID, "measured", func(scene: WalkAreaScene) -> String:
		ElevatorCarUI.open_for(scene)
		var page: ElevatorCarUI
		for child: Node in scene.get_children():
			if child is ElevatorCarUI:
				page = child
		if page == null or page._buttons["f2"].text != "Floor 2":
			return "The car should have the old floor name before the agreement."
		GameState.elevator_state.stage = "agreed"
		GameState.elevator_changed.emit()
		return "" if page._buttons["f2"].text == "Halfway Hotel" else "The car kept its old notch name."
	)


func _projected_mesh(camera: Camera3D, mesh: MeshInstance3D) -> Rect2:
	var bounds: AABB = mesh.get_aabb()
	var box := Rect2(camera.unproject_position(mesh.to_global(bounds.position)), Vector2.ZERO)
	for corner: int in range(1, 8):
		box = box.expand(camera.unproject_position(mesh.to_global(bounds.get_endpoint(corner))))
	return box


func test_lobby_exit_words_clear_the_rack_and_wall() -> String:
	var ui: RefCounted = load("res://tests/test_elevator_ui.gd").new()
	return await ui._text._at(1.0, func() -> String:
		return await ui._in_room(ElevatorRooms.LOBBY_ID, "running", func(scene: WalkAreaScene) -> String:
			var camera: Camera3D = scene.camera
			var hatch: ZoomLabel
			for child: Node in scene._root.get_children():
				if child is ZoomLabel and child.text == scene.area.exit_text.to_upper():
					hatch = child
			if hatch == null:
				return "The lobby has no canyon exit sign."
			var sign_box: Rect2 = hatch.box_on(camera)
			var rack_box: Rect2 = _projected_mesh(camera, scene._elevator.rack.parts["body"])
			for mesh: Node in scene._elevator.rack.find_children("*", "MeshInstance3D", true, false):
				if mesh.is_visible_in_tree():
					rack_box = rack_box.merge(_projected_mesh(camera, mesh))
			var dx: float = maxf(maxf(sign_box.position.x - rack_box.end.x, rack_box.position.x - sign_box.end.x), 0.0)
			var dy: float = maxf(maxf(sign_box.position.y - rack_box.end.y, rack_box.position.y - sign_box.end.y), 0.0)
			var pixels: Vector2 = Vector2(1600, 900) / camera.get_viewport().get_visible_rect().size
			var gap: float = (Vector2(dx, dy) * pixels).length()
			var half: Vector2 = Vector2(scene.area.width() - 2, scene.area.height() - 2) * WalkArea.CELL_M / 2.0
			var left: float = camera.unproject_position(Vector3(-half.x, 0.0, half.y)).x
			var inside: float = (sign_box.position.x - left) * pixels.x
			return "" if gap >= 20.0 and inside >= 0.0 else "Rack gap %.1f px, sign %.1f px inside the left wall at 1600 × 900." % [gap, inside]
		)
	)


func _shaft_peeks_over_wall(camera: Camera3D, parts: Array[Node], wall: Vector3) -> String:
	var edge: Vector2 = camera.unproject_position(wall)
	var along: Vector2 = camera.unproject_position(wall + Vector3.RIGHT) - edge
	for mesh: MeshInstance3D in parts:
		if not mesh.is_visible_in_tree():
			continue
		var box: AABB = mesh.get_aabb()
		for corner: int in 8:
			var screen: Vector2 = camera.unproject_position(mesh.to_global(box.get_endpoint(corner)))
			var wall_y: float = edge.y + along.y * (screen.x - edge.x) / along.x
			if screen.y < wall_y - 0.5:
				return "%s rises %.1f pixels above the wall." % [mesh.name, wall_y - screen.y]
	return ""


func _shaft_covers_gap(camera: Camera3D, parts: Array[Node], gate_z: float, xs: Array, ys: Array) -> String:
	for x: float in xs:
		for y: float in ys:
			var point := Vector3(x, y, gate_z)
			var direction: Vector3 = camera.project_ray_normal(camera.unproject_position(point))
			var covered: bool = false
			for mesh: MeshInstance3D in parts:
				if mesh.is_visible_in_tree() and _hits_mesh(mesh, point, point + direction * 5.0):
					covered = true
					break
			if not covered:
				return "The open gate ray from %s misses the shaft." % point
	return ""


func _hits_mesh(part: MeshInstance3D, start: Vector3, end: Vector3) -> bool:
	var a: Vector3 = part.to_local(start)
	var b: Vector3 = part.to_local(end)
	if part.get_aabb().intersects_segment(a, b) == null:
		return false
	var faces: PackedVector3Array = part.mesh.get_faces()
	for i: int in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(a, b, faces[i], faces[i + 1], faces[i + 2]) != null:
			return true
	return false


func test_the_lobby_shaft_is_hidden_above_the_gate() -> String:
	var ui: RefCounted = load("res://tests/test_elevator_ui.gd").new()
	return await ui._in_room(ElevatorRooms.LOBBY_ID, "running", func(scene: WalkAreaScene) -> String:
		var half: float = (scene.area.height() - 2) * WalkArea.CELL_M / 2.0
		var backing: Node = scene._elevator.get_node_or_null("ShaftBacking")
		if backing == null:
			# The original backing was the third mesh on the room itself.
			backing = scene._elevator.get_child(3)
		var parts: Array[Node] = [backing] if backing is MeshInstance3D else backing.find_children("*", "MeshInstance3D", true, false)
		var problem: String = _shaft_peeks_over_wall(scene.camera, parts, Vector3(0, ElevatorRoom.WALL_M, -half))
		if problem != "":
			return problem
		return _shaft_covers_gap(scene.camera, parts, -half, [-1.05, -0.5, 0.0, 0.5, 1.05], [0.85, 1.15, 1.45])
	)


func test_the_car_shaft_stays_under_the_wall_through_the_ride() -> String:
	var ui: RefCounted = load("res://tests/test_elevator_ui.gd").new()
	return await ui._in_room(ElevatorRooms.CAR_ID, "running", func(scene: WalkAreaScene) -> String:
		var room: ElevatorRoom = scene._elevator
		var parts: Array[Node] = room.shaft.find_children("*", "MeshInstance3D", true, false)
		var now: float = GameClock.elapsed_days
		var trip: Dictionary = { "from": ElevatorCase.LOBBY, "to": ElevatorCase.TOP, "left": now }
		var state: Dictionary = GameState.elevator_state.duplicate()
		state.car = trip
		var duration: float = ElevatorCase.ride_days(trip.from, trip.to)
		var moved: bool = false
		var first: Mesh = room.shaft._rock[0].mesh
		var wall_top: float = room.car.parts["body"].get_aabb().end.y
		# 211 does not divide evenly into courses, so every step meets the rock at another place.
		for step: int in range(212):
			room.update_car(state, now + duration * step / 211.0, 0.0)
			moved = moved or room.shaft._rock[0].mesh != first
			var problem: String = _shaft_peeks_over_wall(scene.camera, parts, Vector3(0, wall_top, -2.95))
			if problem == "":
				problem = _shaft_covers_gap(scene.camera, parts, ElevatorProps.GATE_Z, [-1.4, -1.05, -0.5, 0.0, 0.5, 1.05, 1.4], [0.85, 1.45, 1.9, 2.3])
			if problem != "":
				return "At %s m, %s" % [room.shaft.height_m, problem]
		return "" if moved and is_equal_approx(room.shaft.height_m, ElevatorCase.height_of(ElevatorCase.TOP)) else "The rock did not move from the lobby to the top."
	)
