class_name LinBasketProp
extends StaticBody3D
## Dr. Lin's big wicker basket beside Bram's stall, which fills up as people put things in (see LinBasket).

const RADIUS_M := 0.56
const HEIGHT_M := 0.66
const STRAW := Color("#dba95f")
const STRAW_DARK := Color("#b57f3e")
const PAPER := Color("#fbf0d6")
const LEAF := Color("#5fae5b")
## What lies in it, from the first to the last: what it is, where, and how it is turned.
const PILE: Array = [
	["turnip", Vector3(-0.2, 0.5, 0.12), Vector3(20, 10, 25)],
	["squash", Vector3(0.18, 0.5, 0.16), Vector3(0, 30, -12)],
	["pods", Vector3(0.02, 0.52, -0.22), Vector3(0, 60, 0)],
	["reed", Vector3(-0.3, 0.55, -0.12), Vector3(14, 0, 16)],
	["berry", Vector3(0.3, 0.55, -0.12), Vector3.ZERO],
	["squash", Vector3(-0.1, 0.66, -0.04), Vector3(8, 140, 10)],
	["turnip", Vector3(0.14, 0.68, 0.02), Vector3(-25, 80, -20)],
	["berry", Vector3(-0.06, 0.7, 0.2), Vector3(0, 40, 0)],
	["reed", Vector3(0.24, 0.66, -0.2), Vector3(-6, 50, -18)],
	["pods", Vector3(0.0, 0.8, 0.06), Vector3(0, 20, 8)],
]

var pile: Array[MeshInstance3D] = []
var tag: MeshInstance3D


## Where it stands on the farm, for what must keep clear of it.
static func footprint() -> Rect2:
	var at: Vector3 = RoverAutopilot.stop_position("bram_bay") + BramBay.BASKET
	return Rect2(at.x - RADIUS_M, at.z - RADIUS_M, RADIUS_M * 2.0, RADIUS_M * 2.0)


func _ready() -> void:
	collision_layer = 5
	collision_mask = 0
	var solid := CollisionShape3D.new()
	solid.name = "Shape"
	var drum := CylinderShape3D.new()
	drum.radius = RADIUS_M
	drum.height = HEIGHT_M
	solid.shape = drum
	solid.position.y = HEIGHT_M * 0.5
	add_child(solid)
	add_child(TunnelLook.label("LIN'S BASKET", Vector3.UP * PlaceLabels.HEIGHT_M, LavaHubProps.CYAN))
	RoundKit.node(self, "Basket", "lin_basket", _draw_basket)
	tag = RoundKit.node(self, "List", "lin_basket_list", _draw_list, Vector3(0, 0.36, RADIUS_M + 0.01), Vector3(-10, 0, 3))
	for i: int in PILE.size():
		pile.append(RoundKit.node(self, "Food%d" % i, "lin_basket_" + PILE[i][0], _draw_food.bind(PILE[i][0]), PILE[i][1], PILE[i][2]))
	GameState.gem_pouch_changed.connect(_fill)
	GameState.farm_loaded.connect(_fill)
	_fill()


func _fill() -> void:
	var state: Dictionary = GameState.basket_state
	tag.visible = LinBasket.is_open(GameState)
	var shown: int = ceili(LinBasket.fullness(state) * PILE.size() - 0.001)
	for i: int in pile.size():
		pile[i].visible = i < shown


static func _draw_basket(kit: RoundKit) -> void:
	var wide: float = RADIUS_M - 0.05
	var side: Array[Vector2] = [Vector2(0, 0.02), Vector2(wide * 0.74, 0.02), Vector2(wide * 0.84, 0.1), Vector2(wide * 0.95, 0.34), Vector2(wide, HEIGHT_M - 0.06)]
	kit.lathe(side, [STRAW_DARK])
	var inner: Array[Vector2] = [Vector2(0, 0.42), Vector2(wide * 0.9, 0.42), Vector2(wide * 0.96, HEIGHT_M - 0.06)]
	kit.lathe(inner, [STRAW_DARK.darkened(0.25)], Vector3.ZERO, Vector3.ZERO, 16, RoundKit.MATTE, true)
	# The weave: fat straw bands, every other one a little darker.
	for i: int in 6:
		var up: float = 0.09 + i * 0.087
		kit.ring(wide * lerpf(0.83, 0.995, sqrt(i / 5.0)), 0.048, STRAW if i % 2 == 0 else STRAW.darkened(0.1), Vector3.UP * up)
	# The ribs that hold the bands together.
	for i: int in 12:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.0)
		kit.tube([way * (wide * 0.86 + 0.02) + Vector3.UP * 0.06, way * (wide * 0.97 + 0.035) + Vector3.UP * 0.32, way * (wide + 0.04) + Vector3.UP * (HEIGHT_M - 0.08)] as Array[Vector3], 0.022, STRAW_DARK)
	kit.ring(wide + 0.01, 0.062, STRAW.lightened(0.12), Vector3.UP * (HEIGHT_M - 0.05), Vector3.ZERO, 24)
	# Two round handles.
	for way: float in [-1.0, 1.0]:
		kit.tube(RoundKit.curve([Vector3(way * wide, HEIGHT_M - 0.06, -0.17), Vector3(way * (wide + 0.05), HEIGHT_M + 0.13, -0.11), Vector3(way * (wide + 0.06), HEIGHT_M + 0.18, 0.0), Vector3(way * (wide + 0.05), HEIGHT_M + 0.13, 0.11), Vector3(way * wide, HEIGHT_M - 0.06, 0.17)] as Array[Vector3]), 0.036, STRAW_DARK, 8)


## The paper with what is wanted on it, tied to the rim.
static func _draw_list(kit: RoundKit) -> void:
	kit.box(Vector3(0.34, 0.42, 0.03), PAPER, Vector3.ZERO, Vector3.ZERO, 0.03)
	for i: int in 4:
		kit.box(Vector3(0.05, 0.045, 0.02), [Color("#e8804f"), LEAF, Color("#8d6fc4"), Color("#e6b93c")][i], Vector3(-0.11, 0.12 - i * 0.085, 0.018))
		kit.box(Vector3(0.16 - (i % 2) * 0.04, 0.026, 0.02), Color("#6b5a4a"), Vector3(0.03 - (i % 2) * 0.02, 0.12 - i * 0.085, 0.018))
	kit.tube([Vector3(0, 0.19, 0.0), Vector3(0, 0.26, -0.01)] as Array[Vector3], 0.016, Color("#d2563f"))


static func _draw_food(kit: RoundKit, what: String) -> void:
	match what:
		"turnip":
			kit.ball(Vector3(0.27, 0.25, 0.27), Color("#f3e6dc"))
			kit.ball(Vector3(0.235, 0.14, 0.235), Color("#b56a9e"), Vector3.UP * 0.066)
			for i: int in 3:
				kit.leaf(0.22, 0.1, LEAF, Vector3.UP * 0.11, Vector3(0, i * 120, 48))
		"squash":
			for i: int in 6:
				var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0)
				kit.ball(Vector3(0.19, 0.23, 0.19), Color("#f0963c") if i % 2 else Color("#f5a74e"), way * 0.075, Vector3.ZERO, 10)
			kit.rod(Vector3.UP * 0.09, Vector3(0.02, 0.17, 0), 0.026, Color("#6f8f46"))
		"pods":
			for i: int in 3:
				kit.ball(Vector3(0.34, 0.1, 0.11), Color("#79c267") if i != 1 else Color("#93d37c"), Vector3(0, 0.03 * (i % 2), (i - 1) * 0.1), Vector3(0, (i - 1) * 9, 0), 10)
		"reed":
			for i: int in 5:
				var lean := Vector3((i - 2) * 0.045, 0.0, 0.03 * (i % 2))
				kit.rod(lean * 0.5 + Vector3.DOWN * 0.12, lean * 1.6 + Vector3.UP * 0.2, 0.017, Color("#c9b558"))
				kit.ball(Vector3(0.065, 0.16, 0.065), Color("#e9cf74"), lean * 1.8 + Vector3.UP * 0.25, Vector3.ZERO, 8)
			kit.ring(0.075, 0.018, Color("#d2563f"), Vector3.UP * 0.03, Vector3.ZERO, 12)
		"berry":
			for i: int in 5:
				var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 4.0) * (0.085 if i < 4 else 0.0)
				kit.ball(Vector3.ONE * 0.15, Color("#6f63c9") if i % 2 else Color("#8477dd"), way + Vector3.UP * (0.0 if i < 4 else 0.09), Vector3.ZERO, 10)
			kit.leaf(0.13, 0.08, LEAF, Vector3.UP * 0.15, Vector3(0, 30, 20))
