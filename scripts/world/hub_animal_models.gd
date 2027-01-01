extends RefCounted
## The hamster in its glass ball and the cargo raccoon with its lamps, in the pieces that move (MoonAnimal). Faces point
## along -Z, one unit is about 5 cm. The hamster's ball holds its air, and the raccoon has a helmet.

const Models: GDScript = preload("res://scripts/world/meeting_models.gd")
const INK := Models.INK
const CREAM := Models.CREAM
const PINK := Models.PINK
const GOLD := Models.GOLD
const WHITE := Color("#fffaf2")
const HONEY := Color("#f0ab5b")
const HONEY_DARK := Color("#cf7f3c")
const SHAVINGS := Color("#f3d9a4")
const SHAVINGS_DARK := Color("#dcb673")
const WOOD := Color("#c98a52")
const WOOD_DARK := Color("#9c6238")
const BERRY := Color("#d9567c")
const TEAL := Color("#2fb9ae")
const SEED_DARK := Color("#4a4350")
const GRAY := Color("#a3a5b5")
const GRAY_DARK := Color("#74778c")
const MASK := Color("#434359")
const NAVY := Color("#3f5c9a")
const METAL := Color("#dfe6ef")
## Of the ball, in units, and how high its floor is.
const BALL_U: float = 37.0
const FLOOR_U: float = 7.4
const LAMPS: Array[Color] = [Color("#ff6b5e"), Color("#ffc93e"), Color("#4fb4ff")]


static func _shut(kit: RoundKit, at: Vector3, wide: float, side: int) -> void:
	kit.tube([at + Vector3(-0.5 * side, 0.16, 0.05) * wide, at + Vector3(0, -0.12, -0.12) * wide,
			at + Vector3(0.5 * side, 0.14, 0.3) * wide] as Array[Vector3], wide * 0.11, INK, 6)


# --- The hamster ----------------------------------------------------------------

## What the glass ball rests in: a soft ring on three feet, with the air tank behind it.
static func stand(kit: RoundKit) -> void:
	kit.ring(9.4, 2.6, BERRY, Vector3(0, 2.6, 0), Vector3.ZERO, 32)
	kit.ring(11.2, 0.7, CREAM, Vector3(0, 3.5, 0), Vector3.ZERO, 32)
	for i: int in 3:
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * i / 3.0 + 0.5)
		kit.ball(Vector3(5.4, 3.4, 5.4), BERRY.darkened(0.16), way * 11.4 + Vector3.UP * 1.2, Vector3.ZERO, 12)
	kit.ball(Vector3(7.4, 12.0, 7.4), TEAL, Vector3(0, 6.4, 19.4), Vector3.ZERO, 14)
	kit.ring(3.5, 0.6, CREAM, Vector3(0, 6.4, 19.4), Vector3.ZERO, 18)
	kit.ball(Vector3(2.6, 2.4, 2.6), GOLD, Vector3(0, 13.0, 19.4), Vector3.ZERO, 9)
	kit.tube(RoundKit.curve([Vector3(0, 13.0, 19.4), Vector3(0, 17.0, 20.4), Vector3(0, 19.6, 18.4)] as Array[Vector3], 4), 0.75, CREAM, 8)


## The bedding it sits on, heaped up at the back, and its bowl.
static func bedding(kit: RoundKit) -> void:
	kit.lathe([Vector2(0, 2.4), Vector2(6.5, 3.5), Vector2(10.4, 5.5), Vector2(12.6, FLOOR_U - 0.3), Vector2(11.6, FLOOR_U + 0.3), Vector2(6.0, FLOOR_U + 0.2), Vector2(0, FLOOR_U)] as Array[Vector2],
			[SHAVINGS] as Array[Color], Vector3.ZERO, Vector3.ZERO, 26)
	for i: int in 13:
		var way := Vector3.BACK.rotated(Vector3.UP, i * 0.33 - 2.0)
		kit.ball(Vector3(6.2, 4.4, 5.4) * (0.75 + 0.12 * (i % 4)), SHAVINGS if i % 3 != 1 else SHAVINGS_DARK,
				way * (9.4 + 0.5 * (i % 2)) + Vector3.UP * (FLOOR_U + 0.3), Vector3(0, i * 47, 12), 10)
	for i: int in 16:
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * 2.4)
		var at := way * (3.0 + 0.5 * i) + Vector3.UP * (FLOOR_U + 0.5)
		kit.tube([at + Vector3(-1.2, 0, 0).rotated(Vector3.UP, i), at + Vector3(0, 0.55, 0.3).rotated(Vector3.UP, i),
				at + Vector3(1.2, 0.05, 0).rotated(Vector3.UP, i)] as Array[Vector3], 0.3, SHAVINGS_DARK if i % 2 == 0 else WHITE, 5)
	# Its bowl, with a heap of seeds.
	kit.lathe([Vector2(0, 0), Vector2(2.7, 0.0), Vector2(3.4, 0.5), Vector2(3.1, 2.9), Vector2(2.5, 2.9), Vector2(2.3, 1.6), Vector2(0, 1.5)] as Array[Vector2],
			[NAVY, NAVY, NAVY, WHITE, NAVY, NAVY] as Array[Color], Vector3(0, FLOOR_U, -9.6), Vector3.ZERO, 20)
	for i: int in 9:
		kit.frame = RoundKit.pose(Vector3(sin(i * 2.4) * (0.5 + 0.18 * i), FLOOR_U + 2.2 + 0.1 * (i % 3), -9.6 + cos(i * 2.4) * (0.5 + 0.18 * i)), Vector3(70, i * 63, 0))
		one_seed(kit)
	kit.frame = Transform3D.IDENTITY


## A sunflower seed, standing on its point.
static func one_seed(kit: RoundKit) -> void:
	kit.ball(Vector3(1.3, 2.3, 0.8), SEED_DARK, Vector3.ZERO, Vector3.ZERO, 9)
	for s: int in [-1, 0, 1]:
		kit.ball(Vector3(0.18, 1.7, 0.2), CREAM, Vector3(s * 0.32, 0, -0.36 + 0.06 * absi(s)), Vector3(0, 0, s * -8), 5)


static func hamster_body(kit: RoundKit) -> void:
	kit.ball(Vector3(12.6, 11.6, 11.8), HONEY, Vector3(0, 5.6, 0.4), Vector3.ZERO, 20)
	kit.ball(Vector3(9.2, 9.6, 5.4), WHITE, Vector3(0, 5.2, -3.4), Vector3.ZERO, 16)
	kit.ball(Vector3(2.4, 2.2, 2.4), PINK, Vector3(0, 3.0, 6.4), Vector3.ZERO, 8)
	# The stripe down its back.
	kit.tube(RoundKit.curve([Vector3(0, 10.9, 1.2), Vector3(0, 9.2, 4.6), Vector3(0, 5.6, 6.2)] as Array[Vector3], 4), 0.95, HONEY_DARK, 8, 0.5)
	for s: int in [-1, 1]:
		kit.ball(Vector3(2.9, 1.7, 4.6), PINK, Vector3(s * 3.1, 0.8, -3.6), Vector3(0, s * -12, 0), 10)


static func hamster_paw(kit: RoundKit) -> void:
	kit.ball(Vector3(2.3, 3.9, 2.3), HONEY, Vector3(0, -1.3, 0), Vector3.ZERO, 9)
	kit.ball(Vector3(1.9, 1.9, 2.0), PINK, Vector3(0, -3.2, -0.2), Vector3.ZERO, 8)


static func hamster_head(kit: RoundKit) -> void:
	kit.ball(Vector3(11.4, 9.2, 9.8), HONEY, Vector3(0, 3.4, 0), Vector3.ZERO, 20)
	# The white stripe lies along its forehead, up from the nose.
	kit.tube(RoundKit.curve([Vector3(0, 3.4, -4.6), Vector3(0, 5.2, -4.2), Vector3(0, 6.9, -2.9), Vector3(0, 7.8, -1.2)] as Array[Vector3], 4), 0.95, WHITE, 9, 0.35)
	kit.ball(Vector3(6.0, 3.9, 4.0), WHITE, Vector3(0, 1.9, -3.7), Vector3.ZERO, 14)
	kit.ball(Vector3(1.5, 1.1, 1.0), Color("#e2566a"), Vector3(0, 3.0, -5.6), Vector3.ZERO, 8)
	kit.tube(RoundKit.curve([Vector3(-1.2, 1.7, -5.45), Vector3(0, 1.0, -5.75), Vector3(1.2, 1.7, -5.45)] as Array[Vector3], 4), 0.2, INK, 6)
	for s: int in [-1, 1]:
		kit.ball(Vector3(3.9, 4.1, 1.7), HONEY, Vector3(s * 4.1, 7.4, 0.2), Vector3(0, s * -14, s * -24), 12)
		kit.ball(Vector3(2.5, 2.7, 1.2), PINK, Vector3(s * 4.05, 7.3, -0.5), Vector3(0, s * -14, s * -24), 10)


static func hamster_eyes(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		Models._eye(kit, Vector3(s * 2.75, 4.2, -4.05), 1.95, true)


static func hamster_eyes_shut(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		_shut(kit, Vector3(s * 2.75, 4.0, -4.45), 2.0, s)


## One cheek. It is drawn bigger with every seed in it.
static func cheek_right(kit: RoundKit) -> void:
	_cheek(kit, 1)


static func cheek_left(kit: RoundKit) -> void:
	_cheek(kit, -1)


static func _cheek(kit: RoundKit, side: int) -> void:
	kit.ball(Vector3(4.4, 3.9, 4.6), WHITE, Vector3(side * 0.9, -0.2, 0), Vector3.ZERO, 14)
	kit.ball(Vector3(1.9, 1.2, 0.8), PINK, Vector3(side * 1.6, 0.3, -1.85), Vector3(0, side * -32, 0), 8)


## A card to pick, with room for a number.
static func card(kit: RoundKit) -> void:
	kit.rod(Vector3(0, 0, 0), Vector3(0, 7.0, 0), 0.8, WOOD_DARK, 9)
	kit.ball(Vector3(5.4, 1.8, 5.4), WOOD_DARK, Vector3(0, 0.5, 0), Vector3.ZERO, 12)
	kit.box(Vector3(11.6, 9.6, 1.5), WOOD, Vector3(0, 11.2, 0), Vector3.ZERO, 1.6)
	kit.box(Vector3(9.8, 7.8, 0.7), CREAM, Vector3(0, 11.2, -0.75), Vector3.ZERO, 1.2)


# --- The raccoon ----------------------------------------------------------------

static func raccoon_body(kit: RoundKit) -> void:
	kit.lathe([Vector2(0, 0.3), Vector2(3.6, 0.5), Vector2(5.4, 2.4), Vector2(5.7, 5.2), Vector2(4.9, 8.4), Vector2(3.7, 11.0), Vector2(2.0, 12.4), Vector2(0, 12.8)] as Array[Vector2],
			[GRAY] as Array[Color], Vector3.ZERO, Vector3.ZERO, 20)
	kit.ball(Vector3(8.4, 10.0, 6.4), CREAM, Vector3(0, 5.7, -3.4), Vector3.ZERO, 18)
	# The vest of the cargo crew, with a shiny band on each side.
	for s: int in [-1, 1]:
		kit.tube(RoundKit.curve([Vector3(s * 2.0, 11.6, -2.9), Vector3(s * 4.4, 8.4, -3.7), Vector3(s * 4.8, 4.4, -3.6)] as Array[Vector3], 4), 1.25, GOLD, 9)
		kit.tube(RoundKit.curve([Vector3(s * 2.0, 11.6, 2.4), Vector3(s * 4.3, 8.4, 3.5), Vector3(s * 4.6, 4.4, 3.9)] as Array[Vector3], 4), 1.25, GOLD, 9)
		kit.ring(1.25, 0.5, METAL, Vector3(s * 4.7, 6.3, -3.75), Vector3.ZERO, 12)
		kit.ball(Vector3(3.2, 1.9, 5.4), MASK, Vector3(s * 3.0, 0.9, -3.6), Vector3(0, s * -10, 0), 10)
	kit.ring(3.5, 1.1, GOLD, Vector3(0, 11.4, -0.2), Vector3.ZERO, 20)
	kit.box(Vector3(5.0, 5.4, 2.6), METAL, Vector3(0, 8.0, 5.4), Vector3(-6, 0, 0), 1.0)


static func raccoon_paw(kit: RoundKit) -> void:
	kit.ball(Vector3(2.4, 5.4, 2.4), GRAY, Vector3(0, -2.0, 0), Vector3.ZERO, 10)
	kit.ball(Vector3(2.5, 2.5, 2.6), MASK, Vector3(0, -4.6, -0.1), Vector3.ZERO, 9)


static func raccoon_tail(kit: RoundKit) -> void:
	var way := RoundKit.curve([Vector3.ZERO, Vector3(0.6, 0.2, 3.6), Vector3(1.8, 2.4, 7.0), Vector3(2.4, 6.2, 8.8), Vector3(2.0, 10.0, 8.4)] as Array[Vector3], 4)
	for i: int in way.size():
		var share := float(i) / (way.size() - 1)
		var wide := 3.0 + 2.6 * sin(clampf(share * 1.15 + 0.12, 0.0, 1.0) * PI * 0.72)
		kit.ball(Vector3(wide, wide, wide), MASK if (i / 2) % 2 == 1 or i >= way.size() - 2 else GRAY, way[i], Vector3.ZERO, 11)


static func raccoon_head(kit: RoundKit) -> void:
	kit.ball(Vector3(11.4, 9.0, 9.4), GRAY, Vector3(0, 3.8, 0), Vector3.ZERO, 20)
	for s: int in [-1, 1]:
		kit.ball(Vector3(3.9, 1.9, 2.4), CREAM, Vector3(s * 3.0, 6.3, -2.75), Vector3(24, s * -24, s * -14), 12)
		kit.ball(Vector3(5.4, 4.0, 3.0), MASK, Vector3(s * 3.1, 4.2, -3.15), Vector3(0, s * -30, s * -20), 12)
		kit.ball(Vector3(4.2, 3.0, 3.2), CREAM, Vector3(s * 3.3, 1.9, -2.9), Vector3(0, s * -30, 0), 12)
		kit.ball(Vector3(3.9, 4.2, 1.9), GRAY_DARK, Vector3(s * 4.1, 8.0, 0.4), Vector3(0, 0, s * -22), 12)
		kit.ball(Vector3(2.5, 2.8, 1.4), CREAM, Vector3(s * 4.05, 7.9, -0.35), Vector3(0, 0, s * -22), 10)
	kit.ball(Vector3(4.2, 3.2, 4.4), CREAM, Vector3(0, 2.3, -4.0), Vector3.ZERO, 13)
	kit.tube(RoundKit.curve([Vector3(0, 4.0, -4.5), Vector3(0, 5.8, -4.0), Vector3(0, 7.4, -2.5), Vector3(0, 8.1, -1.0)] as Array[Vector3], 4), 0.75, GRAY_DARK, 8, 0.35)
	kit.ball(Vector3(1.9, 1.4, 1.2), INK, Vector3(0, 3.1, -6.1), Vector3.ZERO, 9)
	kit.tube([Vector3(-1.0, 1.7, -5.8), Vector3(0, 1.3, -6.15), Vector3(1.0, 1.7, -5.8)] as Array[Vector3], 0.2, INK, 6)


static func raccoon_eyes(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		kit.ball(Vector3(2.9, 2.9, 1.0), WHITE, Vector3(s * 2.35, 4.25, -4.35), Vector3(0, s * -24, 0), 12)
		Models._eye(kit, Vector3(s * 2.3, 4.25, -4.5), 2.25, true)


static func raccoon_eyes_shut(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		kit.tube([Vector3(s * 1.3, 4.3, -5.0), Vector3(s * 2.3, 3.8, -4.9), Vector3(s * 3.3, 4.3, -4.5)] as Array[Vector3], 0.24, CREAM, 6)


## The little case a lamp stands on.
static func lamp_case(kit: RoundKit) -> void:
	kit.box(Vector3(11.0, 7.0, 8.6), NAVY, Vector3(0, 3.9, 0), Vector3.ZERO, 1.5)
	kit.box(Vector3(11.4, 1.1, 9.0), METAL, Vector3(0, 4.6, 0), Vector3.ZERO, 0.45)
	for s: int in [-1, 1]:
		kit.box(Vector3(1.7, 2.2, 0.8), GOLD, Vector3(s * 3.1, 4.5, -4.5), Vector3.ZERO, 0.4)
		for t: int in [-1, 1]:
			kit.ball(Vector3(2.3, 2.3, 2.3), METAL, Vector3(s * 4.7, 1.1, t * 3.5), Vector3.ZERO, 9)
	kit.lathe([Vector2(3.9, 7.2), Vector2(4.1, 7.8), Vector2(3.4, 8.7), Vector2(0, 8.9)] as Array[Vector2], [METAL] as Array[Color], Vector3.ZERO, Vector3.ZERO, 18)


## The cage and the handle of a lamp. Its light is one of the three below.
static func lamp_frame(kit: RoundKit) -> void:
	kit.ring(3.0, 0.6, METAL, Vector3(0, 9.2, 0), Vector3.ZERO, 20)
	kit.ring(2.5, 0.65, METAL, Vector3(0, 16.4, 0), Vector3.ZERO, 20)
	kit.ball(Vector3(4.6, 2.4, 4.6), METAL, Vector3(0, 17.0, 0), Vector3.ZERO, 14)
	for i: int in 4:
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * i / 4.0 + PI / 4.0)
		kit.tube(RoundKit.curve([way * 3.0 + Vector3.UP * 9.2, way * 4.2 + Vector3.UP * 12.8, way * 2.5 + Vector3.UP * 16.4] as Array[Vector3], 4), 0.34, METAL, 6)
	kit.tube(RoundKit.curve([Vector3(-2.0, 17.6, 0), Vector3(0, 20.6, 0), Vector3(2.0, 17.6, 0)] as Array[Vector3], 5), 0.45, GOLD, 7)
