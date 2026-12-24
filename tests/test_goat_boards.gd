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
		var d := from.distance_to(sign.global_position)
		if not sign.visible or not is_equal_approx(h, [0.5, 0.8, 1.2][q]) or not is_equal_approx(s, [1.2, 1.2, 0.8][q]) or not is_equal_approx(d, [12, 9, 5][q]):
			return "Wrong faces at %d." % q
		for i: int in 2:
			var station := q * 2 + i
			var click := field.clicks[station]
			var dist := from.distance_to(Town.spot(G.PADS[q][i]))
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
				ask.transform = Transform3D(Basis.IDENTITY, Town.spot(approach, 0.81))
				if not hub.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty() or not _ray(hub, click, field.boards[q].get_node("Face").global_position):
					return "Blocked rollback at %s." % code
				click.activate()
				card = _page(hub)
				if card == null or (card._stops.back() as Button).text != "Roll it back":
					return "Lost undo."
				if not " ".join(G.card(GameState.side_state[G.ID], 2 * q + i).lines).contains(Solo.SUMS[q][0]):
					return "Lost the paid sum."
				(card._stops.back() as Button).pressed.emit()
				card.free()
				if field.bite.visible or field.boards[q].global_position.is_equal_approx(Town.spot(at)):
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
	page._shell.note.text = "Old reply"
	GameState.side_state[G.ID] = SideCase.EMPTY.merged({"stage": "closer", "value": 11.0}, true)
	GameState.side_changed.emit()
	if page._stops.size() != 2 or page._shell.note.text != "" or click.enabled:
		return "Friend left a remote action."
	GameState.side_state[G.ID] = SideCase.EMPTY.duplicate()
	GameState.side_changed.emit()
	await town._frames()
	return "" if field.goat.transform == field.pen and not field.bite.visible and not field.stand.visible else "Rewind failed."
