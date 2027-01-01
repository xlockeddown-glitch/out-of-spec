class_name FizzStand
extends Node3D

const S := preload("res://scripts/quest/fizz_survey.gd")
const T := preload("res://scripts/world/hullabaloo_town.gd")
const Green := preload("res://scripts/quest/green_hats_quest.gd")
const HATS := ["Bowler", "TopHat", "Party", "Bobble", "Crown", "Chef", "Straw", "HardHat", "Visor", "Asterisk"]
const SIZE := Vector3(5.9, 4.85, 0.48)
const RADIUS := 1.32
## The wall stands between the camera and the Gantry's pick box, so only its lower part takes the mouse
## (anything higher would sit in front of the lowest rays to the Gantry), and the walker is kept out of the
## first stretch behind it, where the paint is too near to cut away.
const CLICK_UP := 2.3
const SHADE_M := 1.3
## Noor's hats on top of the wall: how big, how far apart, and the gap between two sets.
const GREEN_SIZE := 2.5
const GREEN_APART := 0.56
const GREEN_GAP := 0.3
var hub: HullabalooHub
var wall := StaticBody3D.new()
var table := StaticBody3D.new()
var photos := Node3D.new()
var counters := Node3D.new()
var poster: Label3D
var banner: MeshInstance3D
var green_hats := MeshInstance3D.new()
var green_sign: Label3D
var clicks: Array[Clickable] = []
var tops: Dictionary[Clickable, Vector3] = {}

func build(scene: HullabalooHub, town: HullabalooTown) -> void:
	hub = scene
	town.add_child(self)
	var board := BoxShape3D.new()
	board.size = SIZE
	_station(wall, S.WALL, "wall", board, SIZE)
	var drum := CylinderShape3D.new()
	drum.radius = RADIUS
	drum.height = 1.05
	_station(table, S.TABLE, "table", drum, Vector3(2 * RADIUS, 1.52, 2 * RADIUS))
	var kit := MoonKit.new(T.GROUND)
	kit.box(Vector3.UP * SIZE.y / 2, SIZE, T.PLUM, 0.21)
	kit.box(Vector3(0, 2.7, 0.22), Vector3(5.68, 4.05, 0.16), T.MUSTARD)
	for x: int in range(-5, 6):
		kit.ball(Vector3(x * 0.48, 0.4, 0.24), 0.105, T.CREAM if x % 2 else T.MUSTARD)
	_mesh(wall, kit)
	var paper := MoonKit.new(T.MAGENTA)
	paper.box(Vector3.ZERO, Vector3(5.48, 1.16, 0.13), T.MAGENTA)
	banner = _mesh(wall, paper)
	poster = town._words("", Vector3(0, 4.04, 0.4), 39, T.CREAM, wall, 5.24)
	wall.add_child(photos)
	green_sign = town._words("", Vector3(0, 6.0, 0.14), 39, T.CREAM, wall)
	# Its own board on two posts above the row of hats, in the poster's colors. It hides with the words.
	var sign := MoonKit.new(T.GROUND)
	sign.box(Vector3(0, 0, -0.16), Vector3(5.96, 0.78, 0.12), T.MUSTARD)
	sign.box(Vector3(0, 0, -0.09), Vector3(5.8, 0.62, 0.1), T.MAGENTA)
	for side: float in [-2.84, 2.84]:
		sign.box(Vector3(side, -0.75, -0.16), Vector3(0.14, 0.8, 0.14), T.PLUM)
	OccluderFade.convert_mesh(_mesh(green_sign, sign).mesh)
	for i: int in HATS.size():
		var frame := _photo(i)
		frame.name = HATS[i]
		frame.position = Vector3((i % 5 - 2) * 1.09, 2.56 if i < 5 else 1.26, 0.36)
		frame.scale.z = 0.35
	_table(town)
	GameState.side_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	refresh()

func _station(body: StaticBody3D, at: Vector2, key: String, shape: Shape3D, size: Vector3) -> void:
	add_child(body)
	body.position = T.spot_in(at, 0)
	body.input_ray_pickable = false
	var hull := CollisionShape3D.new()
	hull.shape = shape
	hull.position.y = (SIZE.y if body == wall else 1.05) / 2
	body.add_child(hull)
	if body == wall:
		var shade := CollisionShape3D.new()
		shade.shape = BoxShape3D.new()
		shade.shape.size = Vector3(SIZE.x, 2.0, SHADE_M)
		shade.position = Vector3(0, 1.0, -(SIZE.z + SHADE_M) / 2)
		body.add_child(shade)
	hub._spots()[key] = T.spot(at)
	var near := func() -> bool:
		return visible and not hub._busy and not hub._leaving and not hub.zip_line.riding and hub.distance_to(key) <= S.REACH
	var reach := Vector3(size.x, minf(size.y, CLICK_UP), size.z)
	var click := hub._clickable(Clickable.new(), T.spot(at, reach.y / 2), reach, S.line(key), S.line(key), near)
	click.rotation_degrees.y = T.TURN_DEG
	click.clicked.connect(func() -> void:
		if near.call():
			SideCardUI.open_for(hub, S.ID, S.card.bind(key == "wall"))
		elif not hub._busy and not hub._leaving:
			hub._toast(Shuttle.text("hub_too_far")))
	clicks.append(click)
	tops[click] = T.spot(at, size.y)

func refresh() -> void:
	var row: Dictionary = GameState.side_state[S.ID]
	visible = GameState.quest_state.has(S.ID)
	for click: Clickable in clicks:
		click.enabled = visible
		click.visible = visible
	for body: StaticBody3D in [wall, table]:
		body.collision_layer = 1 if visible else 0
	photos.visible = row.stage != "chosen"
	counters.visible = row.stage in ["tasted", "judged", "chosen"]
	banner.position = Vector3(0, 4.04 if photos.visible else 2.7, 0.31)
	banner.scale.y = 1.0 if photos.visible else 3.16
	poster.position.y = banner.position.y
	poster.font_size = 39 if photos.visible else 62
	show_green_hats()
	poster.text = S.line(row.pick if not photos.visible and row.pick in S.POSTERS else "old")

## Noor's nine hats (slice 1211) stand on the wall in the sets the players picked.
func show_green_hats() -> void:
	if green_hats.get_parent() == null:
		green_hats.name = "GreenHats"
		green_hats.mesh = ArrayMesh.new()
		green_hats.position.y = SIZE.y - 0.02
		wall.add_child(green_hats)
	var row: Dictionary = GameState.side_state[Green.ID]
	green_hats.visible = row.stage == "given" and row.pick in Green.PICKS
	green_sign.visible = green_hats.visible
	if green_hats.visible:
		green_sign.text = Green.line("hats_" + row.pick)
		green_hats.mesh = RoundKit.made("fizz_green_" + row.pick, _green_row.bind(row.pick))
		OccluderFade.convert_mesh(green_hats.mesh)

static func _green_row(k: RoundKit, pick: String) -> void:
	var sets := Green.sets(pick)
	var x := -0.5 * (GREEN_APART * (Green.count() - 1) + GREEN_GAP * (sets.size() - 1))
	for one: Array in sets:
		for hat: int in one:
			var look := Green.look(hat, "day")
			GreenHats.hat(k, HatView.GREENS.day[look], HatView.SPECKS.day[look], Vector3(x, 0, 0), GREEN_SIZE)
			x += GREEN_APART
		x += GREEN_GAP

## The lettering is solid (text cannot take the paint's cut-out), so it fades as a whole: as much as the
## paint is cut away anywhere over its box.
func _process(_delta: float) -> void:
	if visible:
		fade_lettering()

func fade_lettering() -> void:
	for label: Label3D in [poster, green_sign]:
		_fade(label)

func _fade(label: Label3D) -> void:
	var box := label.get_aabb()
	var cut := 0.0
	for x: float in [box.position.x, box.get_center().x, box.end.x]:
		for y: float in [box.position.y, box.get_center().y, box.end.y]:
			var point: Vector3 = label.global_transform * Vector3(x, y, 0.0)
			cut = maxf(cut, OccluderFade.amount(point, OccluderFade.last_target, OccluderFade.last_axis, OccluderFade.last_strength))
	label.modulate.a = 1.0 - cut

## The wall and its photographs stand between the camera and the walkers behind them, so their paint is
## the shared see-through kind (the cut-out of OccluderFade), the way tall rocks are.
func _mesh(parent: Node3D, kit: MoonKit) -> MeshInstance3D:
	var paint := MeshInstance3D.new()
	paint.mesh = kit.finish()
	if parent == wall or parent == photos:
		OccluderFade.convert_mesh(paint.mesh)
	parent.add_child(paint)
	return paint

func _photo(i: int) -> MeshInstance3D:
	var kit := MoonKit.new(T.CREAM)
	kit.box(Vector3.UP * 0.17, Vector3(1.02, 1.23, 0.26), T.CREAM, 0.11)
	kit.box(Vector3(0, 0.17, 0.12), Vector3(0.92, 1.12, 0.13), T.TEAL if i % 2 else T.PLUM)
	var goat := i == 9
	kit.ball(Vector3(0, 0, 0.29), 0.31, T.CREAM if goat else HullabalooPeople.FIZZ_SKIN)
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3(side * 0.13, 0.04, 0.57), 0.045, T.INK, 7)
		if goat:
			kit.rod(Vector3(side * 0.23, 0.12, 0.3), Vector3(side * 0.4, 0.05, 0.3), 0.08, T.CREAM)
			kit.frustum(Vector3(side * 0.16, 0.21, 0.31), 0.09, 0.01, 0.36, T.INK)
		else:
			kit.ball(Vector3(side * 0.24, 0.12, 0.32), 0.11, HullabalooPeople.FIZZ_QUIFF)
			kit.rod(Vector3(0, -0.08, 0.6), Vector3(side * 0.18, -0.14, 0.56), 0.055, T.INK)
	var at := Vector3(0, 0.23, 0.36)
	match i:
		0:
			kit.can(at, 0.38, 0.07, T.INK)
			kit.dome(at, 0.29, 0.34, T.INK)
			kit.can(at + Vector3.UP * 0.07, 0.3, 0.06, T.MAGENTA)
		1:
			kit.can(at, 0.38, 0.07, T.INK)
			kit.can(at, 0.23, 0.46, T.INK)
			kit.can(at + Vector3.UP * 0.08, 0.24, 0.09, T.MUSTARD)
		2:
			kit.frustum(at, 0.27, 0.01, 0.44, T.MAGENTA)
			kit.ball(at + Vector3.UP * 0.44, 0.07, T.MUSTARD)
		3:
			kit.dome(at, 0.32, 0.33, T.MAGENTA)
			kit.can(at, 0.34, 0.11, T.CREAM)
			kit.ball(at + Vector3.UP * 0.38, 0.1, T.CREAM)
		4:
			kit.can(at, 0.32, 0.16, T.MUSTARD)
			for x: int in [-1, 0, 1]:
				kit.frustum(at + Vector3(x * 0.21, 0.13, 0), 0.12, 0.02, 0.29, T.MUSTARD, 6)
		5:
			kit.can(at, 0.26, 0.32, T.CREAM)
			for x: int in [-1, 0, 1]:
				kit.ball(at + Vector3(x * 0.19, 0.34 - abs(x) * 0.06, 0), 0.17, T.CREAM)
		6:
			kit.can(at, 0.45, 0.08, T.MUSTARD)
			kit.can(at, 0.24, 0.27, T.MUSTARD)
			kit.can(at + Vector3.UP * 0.08, 0.25, 0.08, T.MAGENTA)
		7:
			kit.dome(at, 0.33, 0.32, T.MUSTARD)
			kit.can(at, 0.38, 0.07, T.ORANGE)
			kit.box(at + Vector3.UP * 0.21, Vector3(0.1, 0.3, 0.41), T.ORANGE)
		8:
			kit.can(at, 0.31, 0.11, T.GLOW)
			kit.can(at + Vector3.BACK * 0.24, 0.39, 0.055, T.MAGENTA)
		9:
			kit.ball(Vector3(0, -0.13, 0.56), 0.13, T.RUST)
			kit.box(Vector3(0.19, -0.22, 0.67), Vector3(0.34, 0.24, 0.04), Color.WHITE, 0.01, 0, 0, Vector3(0, 0, -21))
	return _mesh(photos, kit)

func _table(town: HullabalooTown) -> void:
	var kit := MoonKit.new(T.GROUND)
	kit.can(Vector3.ZERO, 0.84, 0.16, T.PLUM)
	kit.can(Vector3.UP * 0.12, 0.38, 0.85, T.MUSTARD)
	kit.can(Vector3.UP * 0.87, RADIUS, 0.2, T.MAGENTA, 0.07, 28, 0, T.CREAM)
	for i: int in S.CUPS:
		var at := Vector3((i - 1) * 0.58, 1.07, -0.61)
		kit.frustum(at, 0.14, 0.21, 0.41, T.TEAL)
		kit.can(at + Vector3.UP * 0.39, 0.22, 0.05, T.CREAM)
		kit.can(at + Vector3.UP * 0.438, 0.17, 0.01, T.ORANGE)
	_mesh(table, kit)
	table.add_child(counters)
	for found: bool in [true, false]:
		var x := -0.56 if found else 0.56
		var paint := MoonKit.new(T.CREAM)
		paint.box(Vector3(x, 1.08, 0.31), Vector3(1.04, 0.05, 0.87), T.TEAL if found else T.PLUM)
		_mesh(counters, paint)
		var ink := T.INK if found else T.CREAM
		town._words(S.line("found" if found else "missed"), Vector3(x, 1.12, 0.57), 23, ink, counters).rotation.x = -PI / 2
		var chip := MoonKit.new(T.CREAM)
		chip.can(Vector3.ZERO, 0.1, 0.06, T.MUSTARD)
		var pile := MultiMeshInstance3D.new()
		pile.name = "Found" if found else "Missed"
		pile.multimesh = MultiMesh.new()
		pile.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		pile.multimesh.mesh = chip.finish()
		pile.multimesh.instance_count = S.RIGHT if found else S.PEOPLE - S.RIGHT
		for i: int in pile.multimesh.instance_count:
			var pos := Vector3(x + (i % 4 - 1.5) * 0.23, 1.11, 0.02 if i < 4 else 0.26)
			pile.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))
		counters.add_child(pile)
