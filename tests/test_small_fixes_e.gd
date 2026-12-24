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
	var strip := ElevatorSheetUI.Strip.new()
	strip.size = Vector2(960, 116)
	var problem: String = ""
	for mars: bool in [false, true]:
		for step: int in range(50, 101):
			strip.lay(step / 100.0, mars)
			var pieces: Array[Vector2] = strip.share_lines()
			if pieces.is_empty() or not is_zero_approx(pieces[0].x) or not is_equal_approx(pieces[-1].y, strip.size.y):
				problem = "The share line should reach both ticks."
				break
			for piece: Vector2 in pieces:
				for band: Rect2 in strip.text_bands():
					if piece.x < band.end.y and piece.y > band.position.y:
						problem = "The share line crosses a text row."
	strip.free()
	return problem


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
				state.second_at = "" if capacity == 8 else ElevatorRooms.LOBBY_ID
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
