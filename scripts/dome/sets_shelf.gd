class_name SetsShelf
extends Node3D
## Slice 1182: a small cabinet on the dome wall with a place for each of the farm's five sets
## (FinishedSets). A finished set has its piece there. One press reads how far the farm is with all five.

signal inspected(text: String)

const SIZE := Vector2(1.0, 0.8)
const ROW_Y: Array[float] = [-0.32, 0.06]
const VERB: String = "Look"
const GOLD := Color("#f2b84b")
const GOLD_DARK := Color("#c9852f")
const CREAM := Color("#fff2d9")
const PLUM := Color("#804962")
const WOOD := Color("#ad6043")
const WOOD_DARK := Color("#643946")
const SAGE := Color("#6f9079")
const NIGHT := Color("#39427c")
const FACE := Vector3(90, 0, 0)

var click: Clickable
var _pieces: Dictionary[String, MeshInstance3D] = {}


func _ready() -> void:
	RoundKit.node(self, "Cabinet", "sets_cabinet", _cabinet)
	var draws: Dictionary[String, Callable] = {"drift": _jar, "mugs": _mug, "stars": _stars, "fish": _fish, "gems": _gems}
	for i: int in FinishedSets.IDS.size():
		var id: String = FinishedSets.IDS[i]
		var at := Vector3((i - 1) * 0.3, ROW_Y[0], 0.02) if i < 3 else Vector3((i - 3.5) * 0.36, ROW_Y[1], 0.02)
		RoundKit.node(self, "Foot_" + id, "sets_foot", _foot, at)
		_pieces[id] = RoundKit.node(self, "Piece_" + id, "sets_" + id, draws[id], at + Vector3.UP * 0.03)
	click = Clickable.new()
	click.name = "Sets"
	click.collision_layer = 8
	click.collision_mask = 0
	click.hint = "Sets shelf"
	click.verb = VERB
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = Vector3(SIZE.x, SIZE.y, 0.3)
	shape.shape = hit
	click.add_child(shape)
	click.clicked.connect(func() -> void: inspected.emit(FinishedSets.shelf_text(GameState)))
	add_child(click)
	GameState.gem_pouch_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	refresh()


func refresh() -> void:
	for id: String in _pieces:
		_pieces[id].visible = FinishedSets.is_done(GameState, id)


func shown() -> Array[String]:
	return _pieces.keys().filter(func(id: String) -> bool: return _pieces[id].visible)


static func _cabinet(kit: RoundKit) -> void:
	kit.box(Vector3(SIZE.x * 1.06, SIZE.y * 1.13, 0.05), SAGE, Vector3(0, 0, -0.12), Vector3.ZERO, 0.08, 0.02)
	for y: float in ROW_Y:
		kit.box(Vector3(SIZE.x, 0.045, 0.27), WOOD, Vector3(0, y - 0.024, 0.0), Vector3.ZERO, 0.05, 0.014)
	for side: float in [-0.5, 0.5]:
		kit.tube([Vector3(side * SIZE.x, -0.42, 0), Vector3(side * SIZE.x, 0.3, 0), Vector3(side * SIZE.x * 0.88, 0.42, 0)] as Array[Vector3], 0.034, WOOD, 10)
		kit.ball(Vector3.ONE * 0.085, WOOD_DARK, Vector3(side * SIZE.x, -0.43, 0), Vector3.ZERO, 10)
	kit.tube([Vector3(-0.44, 0.42, 0), Vector3(-0.2, 0.47, 0), Vector3(0.2, 0.47, 0), Vector3(0.44, 0.42, 0)] as Array[Vector3], 0.036, WOOD, 10)
	_star(kit, Vector3(0, 0.475, 0.04), 0.05, GOLD)


## The little round stand every place has, also an empty one.
static func _foot(kit: RoundKit) -> void:
	kit.can(0.085, 0.078, 0.026, WOOD_DARK, Vector3.ZERO, Vector3.ZERO, 18)
	kit.ring(0.072, 0.012, GOLD_DARK, Vector3.UP * 0.027)


## A glass jar with four of the lumps in it.
static func _jar(kit: RoundKit) -> void:
	kit.ball(Vector3(0.062, 0.05, 0.06), Color("#8f9bb0"), Vector3(-0.026, 0.03, 0.012), Vector3(10, 20, 0), 9)
	kit.ball(Vector3(0.058, 0.052, 0.05), Color("#d9794f"), Vector3(0.028, 0.03, 0.01), Vector3(0, 40, 14), 9)
	kit.ball(Vector3(0.056, 0.05, 0.056), Color("#8fd0e6"), Vector3(-0.012, 0.072, 0.0), Vector3(20, 0, 30), 9)
	kit.ball(Vector3(0.044, 0.042, 0.044), GOLD, Vector3(0.026, 0.078, 0.008), Vector3.ZERO, 9)
	for i: int in 2:
		kit.ring(0.064, 0.007, Color("#d8f0f2"), Vector3.UP * (0.006 + i * 0.112), Vector3.ZERO, 18, RoundKit.GLASS)
	for i: int in 4:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 4.0 + 0.6)
		kit.tube([way * 0.064 + Vector3.UP * 0.006, way * 0.068 + Vector3.UP * 0.06, way * 0.062 + Vector3.UP * 0.118] as Array[Vector3], 0.004, Color("#d8f0f2"), 6, 1.0, RoundKit.GLASS)
	kit.can(0.062, 0.058, 0.022, PLUM, Vector3.UP * 0.122, Vector3.ZERO, 16)
	kit.ball(Vector3.ONE * 0.02, GOLD, Vector3.UP * 0.15, Vector3.ZERO, 8)


static func _mug(kit: RoundKit) -> void:
	kit.lathe([Vector2(0, 0), Vector2(0.044, 0), Vector2(0.056, 0.014), Vector2(0.06, 0.09), Vector2(0.064, 0.112), Vector2(0.056, 0.114), Vector2(0.05, 0.09), Vector2(0, 0.086)] as Array[Vector2],
		[GOLD_DARK, GOLD, GOLD, GOLD.lightened(0.3), GOLD, GOLD_DARK, Color("#6b3b2a")] as Array[Color], Vector3.ZERO, Vector3.ZERO, 18, RoundKit.GLASS)
	kit.tube([Vector3(0.055, 0.092, 0), Vector3(0.096, 0.086, 0), Vector3(0.1, 0.05, 0), Vector3(0.058, 0.028, 0)] as Array[Vector3], 0.011, GOLD, 8, 1.0, RoundKit.GLASS)
	_star(kit, Vector3(0, 0.058, 0.058), 0.026, CREAM)


static func _star(kit: RoundKit, at: Vector3, size: float, tint: Color) -> void:
	for i: int in 5:
		var way := Vector3.UP.rotated(Vector3.BACK, TAU * i / 5.0)
		kit.tube([at, at + way * size] as Array[Vector3], size * 0.36, tint, 6, 0.3)


## A round piece of night sky with a few stars joined up.
static func _stars(kit: RoundKit) -> void:
	kit.frame = RoundKit.pose(Vector3(0, 0.086, 0), Vector3(-6, 0, 0))
	kit.can(0.082, 0.082, 0.02, NIGHT, Vector3(0, 0, -0.01), FACE, 22)
	kit.ring(0.082, 0.014, GOLD, Vector3.ZERO, FACE, 24)
	var line: Array[Vector3] = [Vector3(-0.048, 0.006, 0.014), Vector3(-0.022, 0.04, 0.014), Vector3(0.014, 0.018, 0.014), Vector3(0.046, 0.036, 0.014), Vector3(0.034, -0.03, 0.014), Vector3(-0.016, -0.036, 0.014)]
	for i: int in line.size() - 1:
		kit.rod(line[i], line[i + 1], 0.0028, CREAM, 5)
	for i: int in line.size():
		kit.ball(Vector3.ONE * (0.024 if i % 2 == 0 else 0.018), GOLD.lightened(0.35), line[i], Vector3.ZERO, 7)


static func _fish(kit: RoundKit) -> void:
	kit.rod(Vector3.ZERO, Vector3(0, 0.05, 0), 0.008, GOLD_DARK)
	kit.ball(Vector3(0.14, 0.084, 0.056), Color("#f08a5b"), Vector3(-0.01, 0.084, 0), Vector3(0, 0, 8), 14)
	kit.ball(Vector3(0.084, 0.046, 0.05), CREAM, Vector3(-0.014, 0.066, 0.006), Vector3(0, 0, 8), 12)
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.056, 0.03, 0.016), GOLD, Vector3(0.075, 0.094 + side * 0.02, 0), Vector3(0, 0, side * 42), 9)
		kit.ball(Vector3.ONE * 0.019, Color.WHITE, Vector3(-0.05, 0.096, side * 0.02), Vector3.ZERO, 8)
		kit.ball(Vector3.ONE * 0.011, Color("#2b2733"), Vector3(-0.055, 0.097, side * 0.0265), Vector3.ZERO, 7)
	kit.ball(Vector3(0.05, 0.03, 0.014), GOLD, Vector3(0, 0.126, 0), Vector3(0, 0, -14), 9)
	kit.ball(Vector3(0.036, 0.022, 0.012), GOLD, Vector3(0.004, 0.074, 0.029), Vector3(0, 0, 24), 8)


## Three cut stones on a soft cushion.
static func _gems(kit: RoundKit) -> void:
	kit.ball(Vector3(0.16, 0.05, 0.13), PLUM, Vector3(0, 0.018, 0), Vector3.ZERO, 14)
	var tints: Array[Color] = [Color("#e2506a"), Color("#4fb7a5"), Color("#5f86e0")]
	for i: int in 3:
		var at: Vector3 = [Vector3(-0.045, 0.045, 0.014), Vector3(0.0, 0.06, -0.012), Vector3(0.047, 0.045, 0.016)][i]
		var size: float = [0.9, 1.35, 0.95][i]
		var line: Array[Vector2] = [Vector2(0, 0), Vector2(0.026, 0.03) * size, Vector2(0.018, 0.045) * size, Vector2(0, 0.045 * size)]
		kit.lathe(line,
			[tints[i].darkened(0.15), tints[i].lightened(0.15), tints[i].lightened(0.45)] as Array[Color], at, Vector3(0, i * 20, [14, 0, -12][i]), 7, RoundKit.GLASS)
