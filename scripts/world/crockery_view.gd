class_name CrockeryView
extends StaticBody3D

const CREAM := Color("#ffe6b2")
const WOOD := Color("#ae6148")
const INK := Color("#482e43")
const PAINT: Array[Color] = [Color("#1b9398"), Color("#dc5260"), Color("#5370ae"), Color("#ee9639")]
var display := MeshInstance3D.new()
var sign := Label3D.new()
var shown: Array = []

func _ready() -> void:
	name = "CrockeryTray"
	collision_mask = 0
	for size: Vector3 in [Vector3(0.91, 0.84, 0.76), Vector3(1, 1.36, 0.4)]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		shape.position = Vector3(-0.51 if size.x < 1 else 0.47, size.y / 2, 0)
		add_child(shape)
	add_child(display)
	sign.position = Vector3(0.47, 1.54, 0.04)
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
	visible = at.is_finite()
	collision_layer = int(visible)
	if visible:
		position = Vector3(at.x, Terrain.height(at, GameState.dug), at.y)

func _stock() -> void:
	var book: Dictionary = GameState.crockery
	var shelf: Array = book.get("shelf", [])
	sign.visible = shelf.size() == Crockery.WARE.size()
	if sign.visible:
		var people: Array = book.counts.keys()
		people.sort_custom(func(a: String, b: String) -> bool:
			return book.counts[a] > book.counts[b] if book.counts[a] != book.counts[b] else a < b)
		var names := PackedStringArray()
		for who: String in people.slice(0, 3):
			names.append(CoopUI.player_name(who))
		sign.text = "\n".join(names)
		sign.pixel_size = minf(0.002, 0.91 / maxf(1, sign.font.get_multiline_string_size(sign.text, HORIZONTAL_ALIGNMENT_CENTER, -1, 40).x))
	if shown != shelf or display.mesh == null:
		shown = shelf.duplicate()
		display.mesh = build(shown)

static func build(shelf: Array) -> ArrayMesh:
	var kit := RoundKit.new()
	# A level plinth beds into the slight fall at the edge of the outcrop.
	kit.box(Vector3(1.98, 0.13, 0.88), WOOD.darkened(0.35), Vector3.ZERO, Vector3.ZERO, 0.13)
	for side: int in [-1, 1]:
		for lean: int in [-1, 1]:
			kit.rod(Vector3(-0.51 + side * 0.31, 0.06, lean * 0.29), Vector3(-0.51 + side * 0.31, 0.74, -lean * 0.2), 0.053, WOOD, 6)
		kit.square_box(Vector3(0.06, 1.34, 0.32), WOOD, Vector3(0.47 + 0.47 * side, 0.73, 0))
	kit.box(Vector3(0.91, 0.11, 0.76), WOOD.lightened(0.3), Vector3(-0.51, 0.76, 0))
	kit.can(0.32, 0.35, 0.08, PAINT[0], Vector3(-0.51, 0.81, 0), Vector3.ZERO, 12, 0)
	kit.can(0.31, 0.31, 0.012, INK, Vector3(-0.51, 0.89, 0), Vector3.ZERO, 12, 0)
	for i: int in 6:
		kit.can(0.08, 0.075, 0.03, CREAM if i % 2 else PAINT[3], Vector3(-0.51 + cos(i) * 0.19, 0.9, sin(i) * 0.19), Vector3(0, i * 40, 0), 3, 0)
	for i: int in 12:
		var at := Vector3(0.14 + 0.22 * (i % 4), 0.37 + 0.38 * (i / 4), 0)
		if i % 4 == 0:
			kit.square_box(Vector3(0.94, 0.05, 0.4), WOOD.lightened(0.24), at + Vector3(0.33, -0.025, 0))
		kit.can(0.091, 0.088, 0.008, INK, at, Vector3.ZERO, 8, 0)
		var item: String = Crockery.WARE.keys()[i]
		if item in shelf:
			_pot(kit, item, at + Vector3.UP * 0.008, PAINT[i % 4])
	if shelf.size() == 12:
		kit.box(Vector3(1, 0.39, 0.07), PAINT[0], Vector3(0.47, 1.54, 0))
	return kit.mesh()

static func _pot(kit: RoundKit, item: String, at: Vector3, paint: Color) -> void:
	var r: Vector4 = Crockery.WARE[item][0] * 0.00082
	var h: float = 0.04 if item in ["Plate", "Saucer"] else (0.096 if item in ["Bowl", "Cup", "Teapot"] else 0.16)
	kit.frame = RoundKit.pose(at)
	kit.lathe([Vector2.ZERO, Vector2(r.w, 0), Vector2(r.z, h * 0.36), Vector2(r.y, h * 0.72),
		Vector2(r.x, h), Vector2(r.x * 0.85, h), Vector2(r.w * 0.7, h * 0.2), Vector2(0, h * 0.2)],
		[paint, CREAM, paint, CREAM, paint, CREAM, CREAM], Vector3.ZERO, Vector3.ZERO, 10)
	kit.tube([Vector3(0, 0, r.w), Vector3(0.014, h * 0.36, r.z), Vector3(0, h * 0.72, r.y),
		Vector3(0.012, h, r.x), Vector3(0, h * 0.2, 0)], 0.0035, INK, 4)
	if item in ["Cup", "Mug", "Jug", "Teapot", "Creamer"]:
		kit.ring(0.025, 0.007, paint, Vector3(r.z, h * 0.56, 0), Vector3(90, 0, 0), 8)
	if item == "Teapot":
		kit.tube([Vector3(-0.05, 0.05, 0), Vector3(-0.084, 0.07, 0), Vector3(-0.1, 0.12, 0)], 0.019, paint, 6, 0.48)
		kit.ball(Vector3(0.09, 0.04, 0.09), paint, Vector3.UP * h, Vector3.ZERO, 8)
	kit.frame = Transform3D.IDENTITY
