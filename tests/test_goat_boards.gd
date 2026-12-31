extends RefCounted

const TownTest := preload("res://tests/test_hullabaloo_town.gd")
const Keys := preload("res://tests/test_side_card_ui.gd")
const Solo := preload("res://tests/test_goat_print.gd")
const G := preload("res://scripts/quest/goat_print.gd")
const Town := preload("res://scripts/world/hullabaloo_town.gd")
var town := TownTest.new()

func _go(hub: HullabalooHub, at: Vector2) -> void:
	hub.walker.global_position = Town.spot(at, 0.05)
	hub.camera.global_position = hub.camera._desired_position()
	CoopWalkers.moon_moved(Shuttle.HULLABALOO, hub.walker.global_position, 0, 0)

func _ray(hub: HullabalooHub, click: Clickable, at: Vector3) -> bool:
	var pixel := hub.camera.unproject_position(at)
	var origin := hub.camera.project_ray_origin(pixel)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + hub.camera.project_ray_normal(pixel) * 200, 8)
	query.collide_with_areas = true
	return hub.get_world_3d().direct_space_state.intersect_ray(query).get("collider") == click

func _words(page: SideCardUI) -> String:
	var said: Array[String] = []
	for label: Label in page._lines.get_children():
		said.append(label.text)
	return "\n".join(said)

func _page(hub: HullabalooHub) -> SideCardUI:
	for node: Node in hub.get_children():
		if node is SideCardUI:
			return node
	return null

func _start(hub: HullabalooHub) -> bool:
	Solo.Offers._before_goat(GameState)
	GameState.side_quests()
	_go(hub, HullabalooHub.PRU_AT + Vector2.RIGHT)
	hub.person_clicks[Hullabaloo.PRU].activate()
	return GameState.side_state[G.ID].stage == "loose"

func test_field() -> String:
	var reduced := GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(true)
	var issue: String = await town._on(_field)
	GameSettings.set_reduced_effects(reduced)
	return issue

func _field(hub: HullabalooHub, _left: Array[String]) -> String:
	var field := hub.goat_boards
	if not _start(hub) or not hub.place_clicks.Goat.hint.contains("Footnotes"):
		return "Pru or pen."
	for q: int in 3:
		var from := field.goat.global_position
		var sign: StaticBody3D = field.signs[q]
		var h := (field.boards[q].get_node("Face") as MeshInstance3D).mesh.get_aabb().size.y
		var s := (sign.get_node("Face") as MeshInstance3D).mesh.get_aabb().size.y
		if absf(sign.global_basis.z.dot(hub.camera.global_basis.z)) < 0.4:
			return "Sign edge-on to the camera."
		for body: StaticBody3D in [sign, field.boards[q]]:
			var base := body.get_child(0) as MeshInstance3D
			var label := body.get_node("Height") as Label3D
			var face := body.get_node("Face") as MeshInstance3D
			if absf(base.mesh.get_aabb().position.y) > 0.01 or label.position.y <= face.position.y + face.mesh.get_aabb().end.y or not label.text.ends_with(" meters"):
				return "Floating support or hidden height at %d." % q
		var d := from.distance_to(sign.global_position)
		if not sign.visible or not is_equal_approx(h, [0.5, 0.8, 1.2][q]) or not is_equal_approx(s, [1.2, 1.2, 0.8][q]) or not is_equal_approx(d, [12, 9, 5][q]):
			return "Wrong faces at %d." % q
		if field.pads[2 * q].global_position.distance_to(field.pads[2 * q + 1].global_position) <= 2 * (G.REACH + 0.5):
			return "The host accepts both marks from one spot."
		for i: int in 2:
			var station := q * 2 + i
			var click := field.clicks[station]
			var offset := field.pads[station].global_position - from
			var dist := Vector2(offset.x, offset.z).length()
			if not is_equal_approx(dist, [[4, 6], [7, 5], [7, 8]][q][i]):
				return "Misplaced mark %d." % station
			var words: String = " ".join(G.card(GameState.side_state[G.ID], station).lines)
			if not click.enabled or not words.contains("%.1f meters tall" % h) or not words.contains("%.1f meters tall at %.0f meters" % [s, d]) \
					or not words.contains("%s at %.0f meters" % ["AB"[i], dist]) or (h / dist > s / d) != (Solo.RIGHT[q] == 10 * (q + 1) + i + 1):
				return "Card disagrees with ground at %d." % station
		for code: float in [Solo.WRONG[q][0], Solo.RIGHT[q]]:
			var i := int(code) % 10 - 1
			var click := field.clicks[2 * q + i]
			var at: Vector2 = G.PADS[q][i]
			var cells: Dictionary = await town._walkable(hub, true)
			var approach := at.move_toward(G.START[q], 0.78)
			var step := (approach * 2).round() / 2
			if not cells.has(step):
				return "No approach to %s." % code
			_go(hub, approach)
			if Clickable.hovered != null:
				Clickable.hovered.set_hover(false)
			if hub._keyboard_pick() != click or not _ray(hub, click, click.global_position):
				return "Lost target %s." % code
			click.set_hover(true)
			click.activate()
			var card := _page(hub)
			if card == null:
				return "Missing roll."
			(card._stops.back() as Button).pressed.emit()
			card.free()
			if code != Solo.RIGHT[q]:
				if not field.bite.visible or not field.boards[q].global_position.is_equal_approx(Town.spot(at)):
					return "Same-stage miss not drawn."
				cells = await town._walkable(hub, true)
				_go(hub, approach)
				var ask := PhysicsShapeQueryParameters3D.new()
				ask.shape = Walker.capsule()
				ask.exclude = [hub.walker.get_rid()]
				for side: Vector2 in [approach, at * 2 - approach]:
					_go(hub, side)
					ask.transform = Transform3D(Basis.IDENTITY, Town.spot(side, 0.81))
					# Rounding the precise stance can put a half-meter cell inside
					# the wheel. Check the path one step out and the capsule here.
					var path_cell := ((at + (side - at).normalized() * 1.1) * 2).round() / 2
					if not cells.has(path_cell) or not hub.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty() \
							or not _ray(hub, click, field.boards[q].get_node("Face").global_position) or not hub._can_prompt(click) or click.verb != "Roll it back":
						return "Blocked rollback at %s from %s." % [code, side]
				click.activate()
				card = _page(hub)
				if card == null or (card._stops.back() as Button).text != "Roll it back":
					return "Lost undo."
				if not " ".join(G.card(GameState.side_state[G.ID], 2 * q + i).lines).contains(Solo.SUMS[q][0]):
					return "Lost the paid sum."
				(card._stops.back() as Button).pressed.emit()
				card.free()
				if field.bite.visible or not click.verb.begins_with("Check mark") or field.boards[q].global_position.is_equal_approx(Town.spot(at)):
					return "Same-stage rollback not drawn."
			click.set_hover(false)
	if field.goat.transform != field.pen or not is_equal_approx(field.goat.position.y, 0.08) or hub.place_clicks.Goat.hint != "The goat":
		return "Goat missing."
	var paths: Dictionary = await town._walkable(hub, true)
	for at: Vector2 in Footnotes.READ + [Footnotes.LANDING, Footnotes.LAUNCH, Footnotes.BY_POLE]:
		if not paths.has(at):
			return "Lost path to %s." % at
	for key: String in ["Tower", "Tip", "Pole", "Grip", "Goat", "GoatMark6"]:
		if town._go_to(hub, key, paths) > (2.5 if key == "GoatMark6" else hub.NEAR_M):
			return "Blocked " + key
	_go(hub, G.STAND + Vector2.UP)
	field.clicks[6].activate()
	var repair := _page(hub)
	if repair == null or not G.card(GameState.side_state[G.ID], 6).lines.has('FIZZ: She ate "results may vary". So now they don\'t! That\'s marketing!'):
		return "No Fizz."
	for code: float in [43, 141, 52, 63]:
		GameState.side_answer(G.ID, code)
		if code == 43:
			if field.notes[0].rotation.z == 0:
				return "Loose slip missing."
			GameState.side_step(G.ID, "open")
	repair.free()
	var finished: Dictionary = GameState.side_state[G.ID]
	GameState.side_state[G.ID] = SideCase.EMPTY.duplicate()
	field._snap()
	GameState.side_state[G.ID] = finished
	field._snap()
	if not field.clicks[6].enabled or field.goat.transform != field.pen or not field.boards[2].global_position.is_equal_approx(Town.spot(field.PARK)):
		return "Lost the stand, goat or board on revisit."
	for i: int in 3:
		if field.notes[i].text != ["*frame costs extra", "*results may vary", "*may contain moon"][i]:
			return "Lost note %d." % i
	return "" if field.boards.filter(func(b: Node3D) -> bool: return b.visible).size() == 1 else "Wrong parking."

func test_devices_and_earlier_load() -> String:
	return await preload("res://tests/test_text_size.gd").new()._at(1.25, func() -> String:
		for device: int in 3:
			var issue: String = await town._on(_device.bind(device))
			if issue != "":
				return issue
		return "")

func _device(hub: HullabalooHub, _left: Array[String], device: int) -> String:
	var keys := Keys.new()
	keys.root = hub.get_tree().root
	var field := hub.goat_boards
	if not _start(hub):
		return "No start."
	var click := field.clicks[1]
	click.activate()
	if _page(hub) != null:
		return "Remote roll."
	_go(hub, G.PADS[0][1] + Vector2.LEFT * 0.7)
	click.activate()
	var page := _page(hub)
	await town._frames()
	if page == null or keys.root.gui_get_focus_owner() != page._again:
		return "Unsafe focus."
	keys._press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN if device == 1 else -1)
	await town._frames()
	for press: int in 2:
		if device == 2:
			keys._click(page._stops.back())
		else:
			keys._press(KEY_ENTER, JOY_BUTTON_A if device == 1 else -1)
	await town._frames(3)
	if not field.bite.visible or page.is_queued_for_deletion() or keys.root.gui_get_focus_owner() != page._again:
		return "Repeated input %d." % device
	if page._shell.note.text != "" or not _words(page).contains(PlayerText.glue(G.line("miss"))):
		return "The miss is said twice, or not at all."
	page._shell.note.text = "Old reply"
	GameState.side_state[G.ID] = SideCase.EMPTY.merged({"stage": "closer", "value": 11.0}, true)
	GameState.side_changed.emit()
	if page._stops.size() != 2 or page._shell.note.text != "" or click.enabled:
		return "Friend left a remote action."
	GameState.side_state[G.ID] = SideCase.EMPTY.duplicate()
	GameState.side_changed.emit()
	await town._frames()
	return "" if field.goat.transform == field.pen and not field.bite.visible and not field.stand.visible else "Rewind failed."

func test_read_every_repaired_note_with_the_stick() -> String:
	return await town._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		GameState.side_state[G.ID] = SideCase.EMPTY.merged({"stage": "mended", "value": 63.0}, true)
		GameState.side_changed.emit()
		_go(hub, G.STAND + Vector2.UP)
		hub.goat_boards.clicks[6].activate()
		var page := _page(hub)
		if page == null:
			return "Could not revisit the claims."
		page._scroll.custom_minimum_size.y = 130
		await town._frames(4)
		var keys := Keys.new()
		keys.root = hub.get_tree().root
		keys._push(JOY_AXIS_LEFT_Y, [0.8, 1.0, 0.9])
		if page._scroll.scroll_vertical != 80 or keys.root.gui_get_focus_owner() != page._again:
			return "One push must scroll one step on the finished card."
		keys._press(KEY_ENTER)
		if page._scroll.scroll_vertical != 0 or page.is_queued_for_deletion():
			return "Read again should return to the top."
		keys._press(KEY_RIGHT)
		return "" if keys.root.gui_get_focus_owner() == page._close else "Cannot reach Close.")

func test_same_stage_book_clears_a_loose_slip_and_old_reply() -> String:
	return await town._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var field := hub.goat_boards
		var row := SideCase.EMPTY.merged({"stage": "home", "value": 42.0}, true)
		GameState.side_state[G.ID] = row
		GameState.side_changed.emit()
		_go(hub, G.STAND + Vector2.UP)
		field.clicks[6].activate()
		var page := _page(hub)
		if page == null or field.notes[0].text != "*results may …":
			return "The torn words did not reopen."
		for value: float in [43, -43, 31]:
			page._shell.note.text = "A later reply"
			row.value = value
			GameState.farm_loaded.emit()
			GameState.side_changed.emit()
			var words: Array[String] = []
			for label: Label in page._lines.get_children():
				words.append(label.text)
			if page._shell.note.text != "" or page.get_viewport().gui_get_focus_owner() != page._again:
				return "Old footer or focus survived."
			if field.notes[0].text != ("*… contain moon" if value == 43 else "") or (field.notes[0].rotation.z != 0) != (value == 43):
				return "The stand kept a later slip."
			if " ".join(words).contains("That slip doesn't fit") != (value != 31) or page._stops.size() != (3 if value == 43 else 5):
				return "Stale hint or choices on the stand."
		return "")

func test_stop_a_roll_and_load_an_earlier_book() -> String:
	var reduced := GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	var issue: String = await town._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		if not _start(hub):
			return "Could not start the roll."
		var field := hub.goat_boards
		_go(hub, G.PADS[0][0])
		GameState.side_answer(G.ID, 11.0)
		if field.motion == null or not field.motion.is_running():
			return "Missing roll."
		GameSettings.set_reduced_effects(true)
		if field.motion.is_running() or not field.goat.global_position.is_equal_approx(Town.spot(G.START[1])) or field.boards[0].collision_layer != 1:
			return "Stopping the roll stranded the goat or board."
		GameState.side_state[G.ID] = SideCase.EMPTY.duplicate()
		GameState.farm_loaded.emit()
		await town._frames()
		for body: StaticBody3D in field.boards + field.signs + [field.stand]:
			if body.visible or body.collision_layer != 0:
				return "An earlier farm kept a solid."
		for click: Clickable in field.clicks:
			if click.enabled or click.input_ray_pickable:
				return "An earlier farm kept a click."
		return "" if field.goat.transform == field.pen and field.goat == field.town.get_node("GoatPen/Goat") else "Lost the goat.")
	GameSettings.set_reduced_effects(reduced)
	return issue

func test_a_board_landing_on_a_player_lets_them_walk_off() -> String:
	var reduced := GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	var issue: String = await town._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		if not _start(hub):
			return "Could not start."
		var walker := hub.walker
		for q: int in 3:
			for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				GameState.side_state[G.ID] = SideCase.EMPTY.merged({"stage": G.STAGES[q]}, true)
				GameState.farm_loaded.emit()
				await town._frames()
				var code: float = Solo.RIGHT[q]
				_go(hub, G.PADS[q][int(code) % 10 - 1])
				if not GameState.side_answer(G.ID, code).ok:
					return "Missing roll %d." % q
				var motion := hub.goat_boards.motion
				if motion == null or not motion.is_running():
					return "The board did not travel."
				await motion.finished
				if hub.goat_boards.boards[q].collision_layer != 1:
					return "Board %d never landed." % q
				var from := walker.global_position
				walker.set_physics_process(false)
				for i: int in 60:
					await hub.get_tree().physics_frame
					walker.walk(way, 1.0 / 60)
				walker.set_physics_process(true)
				var went := (walker.global_position - from) * Vector3(1, 0, 1)
				if went.length() < 0.6:
					return "Stuck in board %d going %s: %.2f m." % [q, way, went.length()]
				if walker.global_position.y > 0.6:
					return "Board %d threw the player up." % q
		return "")
	GameSettings.set_reduced_effects(reduced)
	return issue

func test_the_last_board_waits_for_the_goat_and_the_pen_waits_for_both() -> String:
	var reduced := GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	var issue: String = await town._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var field := hub.goat_boards
		GameState.side_state[G.ID] = SideCase.EMPTY.merged({"stage": G.STAGES[2], "value": 22.0}, true)
		field._snap()
		GameState.side_state[G.ID] = SideCase.EMPTY.merged({"stage": G.STAGES[3], "value": 31.0}, true)
		GameState.side_changed.emit()
		if field.motion == null:
			return "Missing the last roll."
		field.motion.pause()
		field.motion.custom_step(0.36)
		if not field.boards[2].global_position.is_equal_approx(Town.spot(G.PADS[2][0])):
			return "The last board left before Asterisk caught up."
		field.motion.custom_step(0.25)
		if field.goat.transform == field.pen or hub.place_clicks.Goat.hint != G.line("away"):
			return "The pen announced the goat too early."
		field.motion.custom_step(0.3)
		if field.goat.transform != field.pen or hub.place_clicks.Goat.hint != "The goat":
			return "The goat and her pen prompt did not come home together."
		return "")
	GameSettings.set_reduced_effects(reduced)
	return issue

func test_repeated_presses_through_repairs() -> String:
	for device: int in 3:
		var issue: String = await town._on(_repairs.bind(device))
		if issue != "":
			return issue
	return ""

func _repairs(hub: HullabalooHub, _left: Array[String], device: int) -> String:
	if not _start(hub):
		return "Missing repair start."
	for q: int in 3:
		_go(hub, G.PADS[q][[0, 1, 0][q]])
		if not GameState.side_answer(G.ID, Solo.RIGHT[q]).ok:
			return "Could not bring the goat home."
	_go(hub, G.STAND + Vector2.UP)
	var keys := Keys.new()
	keys.root = hub.get_tree().root
	await town._frames()
	var stand := hub.goat_boards.clicks[6]
	if hub._keyboard_pick() != stand or not _ray(hub, stand, stand.global_position):
		return "The stand can't be picked by key or mouse."
	stand.activate()
	var page := _page(hub)
	if page == null:
		return "Missing stand."
	var start := GameClock.elapsed_days
	# The last reply is on the page itself; a wrong slip has only the page's hint.
	for step: Array in [[1, 43, ""], [1, -43, "retry"], [2, 141, "fixed"], [1, 53, ""], [1, -53, "retry"], [2, 152, "fixed"], [1, 63, ""]]:
		await town._frames(3)
		page._hold_until = 0
		for i: int in step[0]:
			keys._press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN if device == 1 else -1)
		await town._frames(3)
		var target := keys.root.gui_get_focus_owner()
		if target != page._stops[1 + step[0]]:
			return "Could not reach the slip for %s." % step[1]
		if device == 2:
			var point := target.get_global_rect().get_center()
			for press: int in 2:
				for down: bool in [true, false]:
					var event := InputEventMouseButton.new()
					event.button_index = MOUSE_BUTTON_LEFT
					event.position = point
					event.global_position = point
					event.pressed = down
					keys.root.push_input(event, true)
		else:
			for press: int in 2:
				keys._press(KEY_ENTER, JOY_BUTTON_A if device == 1 else -1)
		if GameState.side_state[G.ID].value != step[1] or page.is_queued_for_deletion() or keys.root.gui_get_focus_owner() != page._again:
			return "Double press failed for device %d at %s." % [device, step[1]]
		if page._shell.note.text != ("" if step[2] == "" else PlayerText.glue(G.line(step[2]))):
			return "Reply at %s: '%s'." % [step[1], page._shell.note.text]
		if step[1] == 53 and hub.goat_boards.notes[0].text != "*frame costs extra":
			return "Lost the earlier repair."
	if not _words(page).contains(PlayerText.glue(G.line("done"))):
		return "The last fix says nothing."
	return "" if is_equal_approx((GameClock.elapsed_days - start) * 24, 2) and QuestEngine.is_done(GameState, G.ID) else "Wrong cost for two torn slips."
