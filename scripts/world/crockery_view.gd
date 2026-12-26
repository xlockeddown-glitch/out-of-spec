class_name CrockeryView
extends StaticBody3D

const CREAM := Color("#ffe6b2")
const WOOD := Color("#ae6148")
const INK := Color("#482e43")
const BACK := Color("#5b3a52")
# One main colour for each pot, in the order of Crockery.WARE.
const PAINT: Array[Color] = [Color("#1b9398"), Color("#dc5260"), Color("#4d74c9"), Color("#ee8a2e"),
	Color("#e8677a"), Color("#9a78cf"), Color("#4fb38a"), Color("#3aa0c8"),
	Color("#e58fb0"), Color("#d9a02c"), Color("#7ba63f"), Color("#b5479a")]
# The middle and size of the shelf and of the table in front of it. Turned, both stay in the site's own cell.
const SHELF := AABB(Vector3(-0.88, 0, -0.53), Vector3(1.76, 2.4, 0.36))
const TABLE := AABB(Vector3(-0.6, 0, 0.06), Vector3(1.2, 0.5, 0.68))
const CELL := Vector2(0.56, 0.54)
const POT_SIZE: float = 1.35
# How far a walker's or a rover's middle has to be from the edges before they turn solid.
const CLEAR_WALKER: float = 0.5
const CLEAR_ROVER: float = 2.4
var display := MeshInstance3D.new()
var sign := Label3D.new()
var shown: Array = []
var named: bool

func _ready() -> void:
	name = "CrockeryTray"
	collision_mask = 0
	# The front of the shelf looks at the camera.
	rotation.y = PI / 4
	collision_layer = 0
	for part: AABB in [SHELF, TABLE]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = part.size
		shape.shape = box
		shape.position = part.get_center()
		add_child(shape)
	add_child(display)
	sign.position = Vector3(0, 2.72, -0.44)
	sign.font_size = 40
	sign.font = ThemeDB.fallback_font
	sign.modulate = CREAM
	sign.outline_size = 0
	add_child(sign)
	for changed: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed,
			GameState.crops_changed, GameState.farm_loaded, GameState.world_seed_changed]:
		changed.connect(_place)
	_place()
	GameState.crockery_changed.connect(_stock)
	GameState.loadouts_changed.connect(_stock)
	_stock()

func _place() -> void:
	var at := Crockery.site(GameState)
	var was: Vector3 = position
	visible = at.is_finite()
	if visible:
		position = Vector3(at.x, Terrain.height(at, GameState.dug), at.y)
	if not visible or position != was:
		collision_layer = 0
	set_physics_process(visible and collision_layer == 0)

## Turns solid once nobody stands or is parked where it is.
func _physics_process(_delta: float) -> void:
	for at: Array in CoopWalkers.out.values():
		if _covers(CoopWalkers.spot(at), CLEAR_WALKER):
			return
	for rover: Node3D in get_tree().get_nodes_in_group(GameState.LIVE_ROVER_GROUP):
		if rover.is_visible_in_tree() and _covers(rover.global_position, CLEAR_ROVER):
			return
	collision_layer = 1
	set_physics_process(false)

func _covers(at: Vector3, room: float) -> bool:
	var spot: Vector3 = to_local(at)
	for part: AABB in [SHELF, TABLE]:
		if Rect2(part.position.x, part.position.z, part.size.x, part.size.z).grow(room).has_point(Vector2(spot.x, spot.z)):
			return true
	return false

func _stock() -> void:
	var book: Dictionary = GameState.crockery
	var shelf: Array = book.get("shelf", [])
	# A full shelf has nobody to name once the guests who mended it are forgotten.
	sign.visible = shelf.size() == Crockery.WARE.size() and not book.counts.is_empty()
	if sign.visible:
		var people: Array = book.counts.keys()
		people.sort_custom(func(a: String, b: String) -> bool:
			return book.counts[a] > book.counts[b] if book.counts[a] != book.counts[b] else a < b)
		var names := PackedStringArray()
		for who: String in people.slice(0, 3):
			names.append(CoopUI.player_name(who))
		sign.text = "\n".join(names)
		var size: Vector2 = sign.font.get_multiline_string_size(sign.text, HORIZONTAL_ALIGNMENT_CENTER, -1, 40)
		sign.pixel_size = minf(0.008, minf(1.6 / size.x, 0.56 / size.y))
	if shown != shelf or named != sign.visible or display.mesh == null:
		shown = shelf.duplicate()
		named = sign.visible
		display.mesh = build(shown, named)

static func build(shelf: Array, plaque: bool = false) -> ArrayMesh:
	var kit := RoundKit.new()
	_table(kit)
	var back: float = SHELF.position.z
	var middle: float = SHELF.get_center().z
	# The foot goes into the ground, which may fall a little here.
	kit.box(Vector3(1.76, 0.4, 0.36), WOOD.darkened(0.2), Vector3(0, 0.1, middle), Vector3.ZERO, 0.06)
	kit.square_box(Vector3(1.7, 2.04, 0.04), BACK, Vector3(0, 1.32, back + 0.02))
	for side: int in [-1, 1]:
		kit.rod(Vector3(side * 0.86, 0, middle), Vector3(side * 0.86, 2.4, middle), 0.05, WOOD, 8)
	for row: int in 4:
		kit.box(Vector3(1.76, 0.05, 0.36), WOOD.lightened(0.3), Vector3(0, 0.31 + CELL.y * row, middle), Vector3.ZERO, 0.02)
	for i: int in Crockery.WARE.size():
		var item: String = Crockery.WARE.keys()[i]
		if item in shelf:
			_pot(kit, item, Vector3((i % 3 - 1) * CELL.x, 0.335 + CELL.y * (3 - i / 3), middle + 0.07), PAINT[i])
	if plaque:
		kit.box(Vector3(1.76, 0.64, 0.07), PAINT[0], Vector3(0, 2.72, back + 0.04), Vector3.ZERO, 0.06)
	return kit.mesh()

# The work table with its tray of broken pieces.
static func _table(kit: RoundKit) -> void:
	var at: Vector3 = TABLE.get_center() * Vector3(1, 0, 1)
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			kit.rod(at + Vector3(x * 0.48, -0.15, z * 0.24), at + Vector3(x * 0.48, 0.44, z * 0.24), 0.05, WOOD, 6)
	kit.box(Vector3(1.2, 0.08, 0.68), WOOD.lightened(0.3), at + Vector3.UP * 0.46, Vector3.ZERO, 0.1)
	kit.can(0.27, 0.31, 0.06, PAINT[0], at + Vector3.UP * 0.5, Vector3.ZERO, 14, 0)
	kit.can(0.27, 0.27, 0.01, BACK, at + Vector3.UP * 0.556, Vector3.ZERO, 14, 0)
	for i: int in 6:
		kit.can(0.095, 0.085, 0.035, CREAM if i % 2 else PAINT[3], at + Vector3(cos(i * PI / 3) * 0.16, 0.565, sin(i * PI / 3) * 0.16), Vector3(0, i * 40, 0), 3, 0)

static func _pot(kit: RoundKit, item: String, at: Vector3, paint: Color) -> void:
	kit.frame = RoundKit.pose(at).scaled_local(Vector3.ONE * POT_SIZE)
	match item:
		"Plate", "Saucer":
			# Upright on its rim, face to the camera.
			var wide: float = 0.2 if item == "Plate" else 0.14
			kit.lathe([Vector2.ZERO, Vector2(wide * 0.6, 0), Vector2(wide, 0.035), Vector2(wide * 0.95, 0.05),
				Vector2(wide * 0.62, 0.025), Vector2(0, 0.025)], [paint, paint, paint, paint, CREAM, CREAM],
				Vector3(0, wide * 0.98, -0.07), Vector3(74, 0, 0), 18)
			kit.can(wide * 0.3, wide * 0.3, 0.01, paint, Vector3(0, wide * 0.98 + 0.007, -0.045), Vector3(74, 0, 0), 12, 0)
		"Mug":
			_body(kit, [0.125, 0.135, 0.135, 0.13], 0.27, paint)
			_handle(kit, 0.12, 0.14, 0.075, paint)
		"Cup":
			_body(kit, [0.05, 0.1, 0.135, 0.15], 0.17, paint)
			_handle(kit, 0.12, 0.1, 0.05, paint)
		"Bowl":
			_body(kit, [0.08, 0.15, 0.185, 0.195], 0.17, paint)
		"Beaker":
			_body(kit, [0.085, 0.095, 0.105, 0.135], 0.29, paint)
		"Jug":
			_body(kit, [0.1, 0.15, 0.085, 0.1], 0.38, paint)
			_handle(kit, 0.11, 0.22, 0.09, paint)
			kit.tube([Vector3(-0.07, 0.33, 0), Vector3(-0.15, 0.39, 0)], 0.045, paint, 6, 0.6)
		"Creamer":
			_body(kit, [0.08, 0.135, 0.12, 0.095], 0.2, paint)
			_handle(kit, 0.12, 0.11, 0.055, paint)
			kit.tube([Vector3(-0.07, 0.14, 0), Vector3(-0.17, 0.2, 0)], 0.045, paint, 6, 0.6)
		"Vase":
			_body(kit, [0.07, 0.14, 0.05, 0.1], 0.29, paint)
			for lean: int in [-1, 0, 1]:
				kit.leaf(0.16, 0.07, PAINT[10], Vector3(lean * 0.02, 0.26, 0.02), Vector3(-75, 0, lean * -35))
		"Flask":
			kit.ball(Vector3(0.26, 0.2, 0.26), paint, Vector3(0, 0.1, 0), Vector3.ZERO, 12)
			kit.can(0.045, 0.045, 0.1, paint, Vector3(0, 0.18, 0), Vector3.ZERO, 10, 0)
			kit.can(0.038, 0.05, 0.05, CREAM, Vector3(0, 0.27, 0), Vector3.ZERO, 8, 0)
		"Crock":
			_body(kit, [0.13, 0.17, 0.165, 0.14], 0.22, paint)
			kit.can(0.14, 0.1, 0.05, CREAM, Vector3(0, 0.215, 0), Vector3.ZERO, 12, 0)
			kit.ball(Vector3(0.07, 0.06, 0.07), paint, Vector3(0, 0.28, 0), Vector3.ZERO, 8)
			for side: int in [-1, 1]:
				kit.ring(0.045, 0.018, paint, Vector3(side * 0.165, 0.15, 0), Vector3(90, 0, 0), 8)
		"Teapot":
			_body(kit, [0.09, 0.15, 0.14, 0.085], 0.23, paint)
			kit.can(0.082, 0.04, 0.04, CREAM, Vector3(0, 0.225, 0), Vector3.ZERO, 12, 0)
			kit.ball(Vector3(0.055, 0.055, 0.055), paint, Vector3(0, 0.285, 0), Vector3.ZERO, 8)
			_handle(kit, 0.125, 0.13, 0.065, paint)
			kit.tube([Vector3(-0.12, 0.08, 0), Vector3(-0.17, 0.12, 0), Vector3(-0.2, 0.22, 0)], 0.04, paint, 6, 0.55)
	kit.frame = Transform3D.IDENTITY

# An open pot of four radii from foot to rim, with one cream band.
static func _body(kit: RoundKit, wide: Array, tall: float, paint: Color) -> void:
	kit.lathe([Vector2.ZERO, Vector2(wide[0], 0), Vector2(wide[1], tall * 0.38), Vector2(lerpf(wide[1], wide[2], 0.5), tall * 0.55),
		Vector2(wide[2], tall * 0.74), Vector2(wide[3], tall), Vector2(wide[3] - 0.025, tall), Vector2(wide[0] * 0.6, tall * 0.4), Vector2(0, tall * 0.4)],
		[paint, paint, CREAM, paint, paint, paint, CREAM, CREAM], Vector3.ZERO, Vector3.ZERO, 12)

static func _handle(kit: RoundKit, out: float, up: float, wide: float, paint: Color) -> void:
	kit.ring(wide, 0.02, paint, Vector3(out + 0.02, up, 0), Vector3(90, 0, 0), 10)
