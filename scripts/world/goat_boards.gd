class_name GoatBoards
extends Node3D

const G := preload("res://scripts/quest/goat_print.gd")
const Town := preload("res://scripts/world/hullabaloo_town.gd")
const RACK: Array[Vector2] = [Vector2(5, -39.6), Vector2(7, -39.6), Vector2(9, -39.6)]
const PARK := Vector2(12.6, -10.7)
var hub: HullabalooHub
var town: HullabalooTown
var goat: Node3D
var pen: Transform3D
var boards: Array[StaticBody3D] = []
var signs: Array[StaticBody3D] = []
var pads: Array[Node3D] = []
var clicks: Array[Clickable] = []
var notes: Array[Label3D] = []
var stand: StaticBody3D
var bite: Label3D
var last: Dictionary = {}
var motion: Tween

static func build(scene: HullabalooHub, place: HullabalooTown) -> GoatBoards:
	var field := GoatBoards.new()
	field.name = "GoatBoards"
	field.hub = scene
	field.town = place
	place.add_child(field)
	field.goat = place.get_node("GoatPen/Goat")
	field.pen = field.goat.transform
	field._make()
	GameState.side_changed.connect(field.refresh.bind(GameState))
	GameState.farm_loaded.connect(field._snap)
	GameSettings.bus().connect(&"reduced_effects_changed", field._reduced)
	field.refresh(GameState)
	return field

func _make() -> void:
	for q: int in 3:
		boards.append(_board(G.HEIGHT[q], true))
		signs.append(_board(G.SIGN[q], false))
		signs[q].position = Town.spot_in(G.TEMPT[q], 0)
		signs[q].rotation.y = -PI / 4  # Visible to both Asterisk and the walking camera.
		for i: int in 2:
			var pad := MoonKit.new(Town.GROUND)
			if i == 0:
				pad.can(Vector3.ZERO, 0.77, 0.055, Town.MUSTARD)
			else:
				pad.box(Vector3.UP * 0.03, Vector3(1.42, 0.06, 1.42), Town.TEAL)
			var paint := MeshInstance3D.new()
			paint.mesh = pad.finish()
			paint.position = Town.spot_in(G.PADS[q][i], 0.02)
			add_child(paint)
			pads.append(paint)
			town._words("AB"[i], Vector3(0, 0.08, 0), 68, Town.INK, paint).rotation.x = -PI / 2
			_click(G.PADS[q][i], G.line("pad") % "AB"[i])
	bite = town._words("*…", Vector3.ZERO, 40, Town.MAGENTA, self)
	var kit := MoonKit.new(Town.GROUND)
	kit.box(Vector3.UP * 1.12, Vector3(2.68, 2.2, 0.22), Town.PLUM)
	stand = _solid(kit, Vector3(2.68, 2.2, 0.22), 1.12)
	stand.position = Town.spot_in(G.STAND, 0)
	for i: int in 3:
		var at := Vector3(0, 2 - 0.69 * i, 0.13)
		town._words(G.line("claim%d" % i), at, 17, Town.CREAM, stand)
		notes.append(town._words("", at - Vector3.UP * 0.28, 17, Town.MUSTARD, stand))
	_click(G.STAND, G.line("stand"))

func _solid(kit: MoonKit, size: Vector3, up: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.input_ray_pickable = false
	add_child(body)
	var paint := MeshInstance3D.new()
	paint.mesh = kit.finish()
	body.add_child(paint)
	var shape := BoxShape3D.new()
	shape.size = size
	var hull := CollisionShape3D.new()
	hull.shape = shape
	hull.position.y = up
	body.add_child(hull)
	return body

func _board(height: float, wheels: bool) -> StaticBody3D:
	var kit := MoonKit.new(Town.GROUND)
	var width := 1.14 if wheels else 0.98
	if wheels:
		kit.box(Vector3.UP * 0.34, Vector3(width, 0.46, 0.14), Town.TEAL)
		for x: float in [-0.4, 0.4]:
			kit.can(Vector3(x, 0.16, -0.11), 0.16, 0.22, Town.INK, 0.03, 12, 0, Town.MUSTARD, 1, Vector3(90, 0, 0))
	else:
		kit.box(Vector3.UP * 0.29, Vector3(0.16, 0.58, 0.14), Town.TEAL)
	var body := _solid(kit, Vector3(width, height + 0.49, 0.2), 0.3 + height / 2)
	var face := MoonKit.new(Town.GROUND)
	face.box(Vector3.ZERO, Vector3(width, height, 0.17), Town.CREAM if wheels else Town.MAGENTA)
	var panel := MeshInstance3D.new()
	panel.name = "Face"
	panel.mesh = face.finish()
	panel.position.y = 0.54 + height / 2
	body.add_child(panel)
	var label := town._words("%.1f meters" % height, Vector3.UP * (height + 0.94), 32, Town.CREAM, body)
	label.name = "Height"
	label.outline_size = 7
	label.outline_modulate = Town.INK
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return body

func _click(at: Vector2, words: String) -> void:
	var station := clicks.size()
	var key := "GoatMark%d" % station
	var size := Vector3(2.8, 2.3, 0.45) if station == 6 else Vector3(1.5, 1.85, 1.5)
	hub._spots()[key] = Town.spot(at)
	var click := hub._clickable(Clickable.new(), Town.spot(at, size.y / 2), size, words, words, _near.bind(key, station))
	click.rotation_degrees.y = Town.TURN_DEG
	click.name = key + "Click"
	click.clicked.connect(func() -> void:
		if _near(key, station):
			SideCardUI.open_for(hub, G.ID, G.card.bind(station))
		elif not hub._busy and not hub._leaving and not hub.zip_line.riding:
			hub._toast(Shuttle.text("hub_too_far")))
	clicks.append(click)

func _near(key: String, station: int) -> bool:
	return clicks[station].enabled and not hub._busy and not hub._leaving and not hub.zip_line.riding \
		and hub.distance_to(key) <= (2.5 if station == 6 else G.REACH)

func _show(body: StaticBody3D, active: bool) -> void:
	body.visible = active
	body.collision_layer = 1 if active else 0

func _reduced(enabled: bool) -> void:
	if enabled:
		_snap()

func _snap() -> void:
	last = {}
	refresh(GameState)

func refresh(farm: Node) -> void:
	var row: Dictionary = farm.side_state[G.ID]
	if last == row:
		return
	if motion:
		motion.kill()
	var q := G.STAGES.find(row.stage)
	var old := G.STAGES.find(last.get("stage", ""))
	var lost := G.pending(row)
	var away := q in [0, 1, 2]
	var pen_click: Clickable = hub.place_clicks.Goat
	pen_click.hint = G.line("away") if away else PlayerText.clean(Hullabaloo.place("Goat").hint)
	goat.transform = pen
	if away:
		goat.rotation = Vector3.ZERO
		goat.position = goat.get_parent_node_3d().to_local(Town.spot(G.START[q]))
	for i: int in 6:
		pads[i].visible = away and i in [q * 2, q * 2 + 1]
		clicks[i].enabled = pads[i].visible
		var words := G.line("back") if lost >= 0 and i == q * 2 + lost else G.line("pad") % "AB"[i % 2]
		clicks[i].hint = words
		clicks[i].verb = words
	_show(stand, q >= 0)
	clicks[6].enabled = q >= 3
	bite.visible = away and lost >= 0
	if bite.visible:
		bite.position = Town.spot_in(G.START[q] + Vector2(0.85, 0), 1.42)
	for i: int in 3:
		var board := boards[i]
		_show(signs[i], q == i)
		_show(board, away or (q >= 3 and i == 2))
		var at: Vector2 = G.PADS[q][lost] if i == q and lost >= 0 else RACK[i] if away else PARK
		board.position = Town.spot_in(at, 0)
		board.rotation.y = 0
		if away:
			var delta: Vector2 = G.START[q] - at
			board.rotation.y = atan2(delta.x, -delta.y) + (0 if i == q else PI / 2)
		var loose := q == i + 3 and lost >= 0
		notes[i].text = G.line("scrap%d" % lost) if loose else G.line("note%d" % i) if q > i + 3 else ""
		notes[i].rotation.z = -0.14 if loose else 0.0
	if not GameSettings.reduced_effects() and old in [0, 1, 2] and q in [old, old + 1]:
		for i: int in 2:
			if row.value == G.answer(last, i) and (lost == i or q == old + 1):
				_roll(old, G.PADS[old][i], lost < 0)
	last = row.duplicate()

func _roll(q: int, at: Vector2, follows: bool) -> void:
	var board := boards[q]
	var end := board.transform
	# Only the picture travels. The destination is usable throughout the roll.
	board.collision_layer = 0
	board.position = Town.spot_in(RACK[q], 0)
	var delta := G.START[q] - at
	board.rotation.y = atan2(delta.x, -delta.y)
	var parent := goat.get_parent_node_3d()
	motion = create_tween()
	motion.tween_property(board, "position", Town.spot_in(at, 0), 0.24)
	if follows:
		goat.rotation = Vector3.ZERO
		goat.position = parent.to_local(Town.spot(G.START[q]))
		# Keep the board at the mark until Asterisk is close enough to touch it.
		var near := at.move_toward(G.START[q], 1.0)
		motion.tween_property(goat, "position", parent.to_local(Town.spot(near)), 0.24)
	motion.tween_callback(func() -> void:
		board.transform = end
		board.collision_layer = 1)
	if follows:
		motion.tween_property(goat, "position", parent.to_local(Town.spot(at)), 0.08)
		if q == 2:
			var pen_click: Clickable = hub.place_clicks.Goat
			pen_click.hint = G.line("away")
			var home: Vector2 = hub.PLACES.Goat
			motion.tween_property(goat, "rotation:y", (home - at).angle(), 0.14)
			motion.tween_property(goat, "position", parent.to_local(Town.spot(at.move_toward(home, 0.75))), 0.12)
			motion.tween_callback(func() -> void:
				goat.transform = pen
				pen_click.hint = PlayerText.clean(Hullabaloo.place("Goat").hint))
