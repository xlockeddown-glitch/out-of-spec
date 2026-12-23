class_name FrostlineProps
extends RefCounted
## Frostline Base's own props in the cute look (slice 500): the shop counter with its three goods, the ice hatch, the shelter, the
## notice board's posts and the loose rocks. By the hand that built Phobos (slate and amber), dressed for the ice: quilted like a
## winter coat, rimed on the side away from the sun, snow drifted at the foot. Each is one shared mesh built in code (FrostKit),
## with no collision; the old boxes stay where they were, unseen. MoonProps.PIECES says that only Frostline gets them.

const SLATE := Color(0.33, 0.44, 0.56)
const SLATE_DEEP := Color(0.23, 0.31, 0.42)
const COAT := Color(0.40, 0.53, 0.66)
const DARK := Color(0.15, 0.18, 0.23)
const CREAM := Color(0.90, 0.83, 0.69)
const AMBER := Color8(227, 154, 46)
const WOOD := Color8(168, 116, 72)
const STEEL := Color(0.62, 0.68, 0.74)
const RED := Color8(205, 74, 48)
const TEAL := Color8(44, 150, 140)
const NAVY := Color8(40, 58, 104)
const WARM := Color(1.0, 0.62, 0.24)
const LAMP := Color(1.0, 0.80, 0.48)

const TOP_Y: float = 1.06
const ROCK_KINDS: int = 3


# --- The shop -------------------------------------------------------------------

## The counter (5.4 x 1 x 1.2): three quilted cabinets on a dark plinth under one wooden top, a hooded lamp at the west end, and
## the goods where the click areas are: the shielded bag, a pair of ice cleats and a heater cartridge. At the east end a small
## snowman warms its hands at the heater, and is paying for it.
static func shop() -> ArrayMesh:
	if MoonProps._built.has("ice_shop"):
		return MoonProps._cached("ice_shop")
	var k := FrostKit.new(FrostKit.SNOW)
	k.floor_y = -0.02
	k.round_box(Vector3(0.0, 0.08, 0.0), Vector3(5.24, 0.16, 1.02), 0.04, DARK)
	for i: int in range(3):
		var x: float = -1.78 + 1.78 * float(i)
		k.round_box(Vector3(x, 0.53, 0.0), Vector3(1.74, 0.82, 1.14), 0.13, SLATE, Vector3.ZERO, 0.0, 1, 2)
		for side: float in [-1.0, 1.0]:
			k.round_box(Vector3(x + side * 0.36, 0.5, 0.56), Vector3(0.66, 0.52, 0.12), 0.055, CREAM, Vector3.ZERO, 0.045, 3, 1)
			k.lump(Vector3(x + side * 0.36, 0.5, 0.66), Vector3(0.04, 0.04, 0.025), AMBER, Vector3.ZERO, 8)
			for up: float in [0.2, 0.84]:
				k.lump(Vector3(x + side * 0.775, up, 0.565), Vector3(0.032, 0.032, 0.02), STEEL, Vector3.ZERO, 8)
	for x: float in [-0.89, 0.89]:
		k.round_box(Vector3(x, 0.53, 0.02), Vector3(0.09, 0.84, 1.18), 0.035, AMBER)
	# The end that faces away from the sun: one more pad, and a pull handle.
	k.round_box(Vector3(2.65, 0.5, 0.0), Vector3(0.1, 0.52, 0.78), 0.045, CREAM, Vector3.ZERO, 0.035, 3)
	k.tube([Vector3(2.7, 0.62, 0.17), Vector3(2.77, 0.62, 0.14), Vector3(2.77, 0.62, -0.14), Vector3(2.7, 0.62, -0.17)], 0.025, DARK, 7)
	# The top: thick, round-edged wood in three planks with a steel lip.
	k.round_box(Vector3(0.0, 0.955, 0.0), Vector3(5.5, 0.07, 1.3), 0.03, STEEL)
	for i: int in range(3):
		k.round_box(Vector3(0.0, 1.0, -0.43 + 0.43 * float(i)), Vector3(5.56, 0.12, 0.425), 0.045, WOOD.lightened(0.05 * float(i % 2)), Vector3.ZERO, 0.0, 1, 1, 0.0, 0.0)
	# Icicles and rime on the far end, thinning out along the front.
	for i: int in range(6):
		k.icicle(Vector3(2.76, 0.93, 0.56 - 0.21 * float(i)), 0.13 + 0.17 * FrostKit._noise(i, 3), 0.032)
	for i: int in range(5):
		k.icicle(Vector3(2.66 - 0.17 * float(i), 0.93, 0.63), 0.2 - 0.03 * float(i) + 0.07 * FrostKit._noise(i, 8), 0.028)
	k.bank(Vector3(2.62, 0.0, 0.7), Vector3(2.62, 0.0, -0.75), Vector3.RIGHT, 0.42, 0.62, 4)
	k.bank(Vector3(-2.6, 0.0, -0.58), Vector3(2.75, 0.0, -0.58), Vector3.FORWARD, 0.4, 0.55, 2)
	k.bank(Vector3(1.3, 0.0, 0.56), Vector3(2.8, 0.0, 0.56), Vector3.BACK, 0.2, 0.42, 6)
	k.snow_cap(Vector3(2.55, TOP_Y, -0.38), Vector2(0.5, 0.5), 0.1, 5, 8, 6)
	# A felt mat under each good, so each reads as one thing for sale.
	for i: int in range(3):
		k.round_box(Vector3(-1.8 + 1.8 * float(i), TOP_Y + 0.012, 0.13), Vector3(0.92, 0.03, 0.94), 0.012, [NAVY, SLATE_DEEP, NAVY][i], Vector3.ZERO, 0.0, 1, 1, 0.0, 0.0)
	_lamp(k, Vector3(-2.52, TOP_Y - 0.02, -0.36))
	_bag(k, Vector3(-1.86, TOP_Y + 0.025, 0.27))
	_cleats(k, Vector3(0.0, TOP_Y + 0.025, 0.12))
	_heater(k, Vector3(1.8, TOP_Y + 0.025, 0.0))
	_snowman(k, Vector3(2.4, TOP_Y, 0.2))
	return MoonProps._keep("ice_shop", k)


static func _lamp(k: FrostKit, at: Vector3) -> void:
	k.turned(at, [Vector2(0.13, 0.0), Vector2(0.13, 0.03), Vector2(0.05, 0.08), Vector2(0.0, 0.09)], DARK, Vector3.ZERO, [], 14, 0.0, 0.0)
	k.tube([at + Vector3(0.0, 0.05, 0.0), at + Vector3(0.0, 0.62, 0.0), at + Vector3(0.03, 0.75, 0.03), at + Vector3(0.12, 0.83, 0.12), at + Vector3(0.22, 0.82, 0.22), at + Vector3(0.26, 0.75, 0.26)], 0.03, DARK)
	k.turned(at + Vector3(0.26, 0.55, 0.26), [Vector2(0.17, 0.0), Vector2(0.15, 0.06), Vector2(0.08, 0.14), Vector2(0.045, 0.19), Vector2(0.0, 0.2)], AMBER, Vector3.ZERO, [], 16, 0.0, 0.0)
	k.lump(at + Vector3(0.26, 0.5, 0.26), Vector3(0.13, 0.15, 0.13), LAMP, Vector3.ZERO, 12, 0.0, 0, 0.0, 0, 1.6)


## The shielded bag: a fat roll-top sack, two straps with buckles, and a shield on its chest.
static func _bag(k: FrostKit, at: Vector3) -> void:
	k.rimed = false
	k.round_box(at + Vector3(0.0, 0.25, 0.0), Vector3(0.62, 0.5, 0.42), 0.17, TEAL, Vector3.ZERO, 0.045, 2, 2, 0.0, 0.0)
	k.round_box(at + Vector3(0.0, 0.53, 0.0), Vector3(0.5, 0.14, 0.24), 0.065, TEAL.darkened(0.12), Vector3.ZERO, 0.0, 1, 2, 0.0, 0.0)
	k.tube([at + Vector3(-0.27, 0.61, 0.0), at + Vector3(0.0, 0.625, 0.0), at + Vector3(0.27, 0.61, 0.0)], 0.072, CREAM, 10)
	for side: float in [-1.0, 1.0]:
		var x: float = side * 0.21
		k.tube([at + Vector3(x, 0.05, 0.215), at + Vector3(x, 0.25, 0.262), at + Vector3(x, 0.46, 0.21), at + Vector3(x, 0.62, 0.09), at + Vector3(x, 0.7, 0.0), at + Vector3(x, 0.6, -0.1), at + Vector3(x, 0.4, -0.23)], 0.026, WOOD.darkened(0.25), 6)
		k.round_box(at + Vector3(x, 0.45, 0.225), Vector3(0.1, 0.08, 0.04), 0.015, AMBER, Vector3(-18.0, 0.0, 0.0), 0.0, 1, 1, 0.0, 0.0)
		k.round_box(at + Vector3(side * 0.32, 0.17, 0.02), Vector3(0.12, 0.24, 0.26), 0.055, TEAL.darkened(0.15), Vector3.ZERO, 0.0, 1, 2, 0.0, 0.0)
	var shield: Array[Vector2] = [Vector2(0.0, 0.13), Vector2(0.055, 0.105), Vector2(0.12, 0.1), Vector2(0.115, 0.0), Vector2(0.075, -0.09), Vector2(0.0, -0.15), Vector2(-0.075, -0.09), Vector2(-0.115, 0.0), Vector2(-0.12, 0.1), Vector2(-0.055, 0.105)]
	k.plate(at + Vector3(0.0, 0.26, 0.225), shield, 0.05, CREAM)
	var inner: Array[Vector2] = []
	for point: Vector2 in shield:
		inner.append(point * 0.7)
	k.plate(at + Vector3(0.0, 0.262, 0.262), inner, 0.03, AMBER)
	k.rimed = true


## The ice cleats: a red pair, one standing on its spikes, the other leaning back to show them.
static func _cleats(k: FrostKit, at: Vector3) -> void:
	k.rimed = false
	k.frame = Transform3D(Basis.from_euler(Vector3(0.0, 0.5, 0.0)), at + Vector3(-0.2, 0.075, -0.04))
	_cleat(k)
	k.frame = Transform3D(Basis.from_euler(Vector3(0.0, 0.62, 0.0)) * Basis.from_euler(Vector3(deg_to_rad(-72.0), 0.0, 0.0)), at + Vector3(0.2, 0.17, 0.06))
	_cleat(k)
	k.frame = Transform3D.IDENTITY
	k.rimed = true


## One boot, its sole on the ground, its toe to +z, its spikes below.
static func _cleat(k: FrostKit) -> void:
	k.round_box(Vector3(0.0, 0.035, 0.03), Vector3(0.24, 0.07, 0.5), 0.034, DARK, Vector3.ZERO, 0.0, 1, 2, 0.0, 0.0)
	k.lump(Vector3(0.0, 0.12, 0.13), Vector3(0.115, 0.11, 0.155), RED, Vector3.ZERO, 14)
	k.turned(Vector3(0.0, 0.05, -0.09), [Vector2(0.118, 0.0), Vector2(0.122, 0.08), Vector2(0.108, 0.2), Vector2(0.112, 0.34), Vector2(0.0, 0.34)], RED, Vector3.ZERO, [], 14, 0.0, 0.0)
	k.ring(Vector3(0.0, 0.4, -0.09), 0.1, 0.05, CREAM, Vector3.ZERO, 14, 7)
	k.ring(Vector3(0.0, 0.21, -0.09), 0.112, 0.022, AMBER, Vector3(12.0, 0.0, 0.0), 14, 6)
	k.tube([Vector3(-0.125, 0.05, 0.13), Vector3(-0.1, 0.17, 0.13), Vector3(0.0, 0.235, 0.13), Vector3(0.1, 0.17, 0.13), Vector3(0.125, 0.05, 0.13)], 0.022, AMBER, 6)
	for z: float in [-0.15, 0.02, 0.19]:
		for x: float in [-0.07, 0.07]:
			k.stick(Vector3(x, 0.01, z), Vector3(x, -0.085, z), 0.034, STEEL, 8, 0.004)


## The heater cartridge: a caged element, lit through, with a carrying ring.
static func _heater(k: FrostKit, at: Vector3) -> void:
	k.rimed = false
	k.turned(at, [Vector2(0.2, 0.0), Vector2(0.235, 0.03), Vector2(0.235, 0.09), Vector2(0.2, 0.13), Vector2(0.0, 0.13)], NAVY, Vector3.ZERO, [], 18, 0.0, 0.0)
	k.turned(at + Vector3(0.0, 0.12, 0.0), [Vector2(0.15, 0.0), Vector2(0.165, 0.05), Vector2(0.165, 0.29), Vector2(0.15, 0.34)], WARM, Vector3.ZERO, [], 16, 1.5, 0.0)
	for y: float in [0.2, 0.29, 0.38]:
		k.ring(at + Vector3(0.0, y, 0.0), 0.178, 0.014, RED, Vector3.ZERO, 16, 5)
	for i: int in range(6):
		var way: Vector3 = MoonProps._ring_at(0.2, TAU * (float(i) + 0.25) / 6.0, 0.0)
		k.stick(at + way + Vector3.UP * 0.1, at + way + Vector3.UP * 0.48, 0.017, STEEL, 6)
	k.turned(at + Vector3(0.0, 0.45, 0.0), [Vector2(0.2, 0.0), Vector2(0.235, 0.03), Vector2(0.225, 0.08), Vector2(0.13, 0.13), Vector2(0.0, 0.14)], CREAM, Vector3.ZERO, [], 18, 0.0, 0.0)
	k.ring(at + Vector3(0.0, 0.63, 0.0), 0.075, 0.02, DARK, Vector3(90.0, 40.0, 0.0), 14, 6)
	k.rimed = true


## The joke: a snowman in a bobble hat that has come to warm its hands at the heater. Its near side runs down into a puddle, and
## the puddle drips off the counter and freezes again.
static func _snowman(k: FrostKit, at: Vector3) -> void:
	var water := Color(0.55, 0.78, 0.88)
	k.lump(at + Vector3(-0.03, 0.008, 0.02), Vector3(0.27, 0.014, 0.25), water, Vector3.ZERO, 14, 0.16, 3)
	k.lump(at + Vector3(-0.1, 0.012, 0.22), Vector3(0.13, 0.014, 0.24), water, Vector3(0.0, 14.0, 0.0), 12, 0.12, 5)
	k.icicle(at + Vector3(-0.13, 0.0, 0.455), 0.3, 0.036)
	k.icicle(at + Vector3(-0.05, 0.0, 0.452), 0.17, 0.028)
	k.lump(at + Vector3(0.0, 0.05, 0.0), Vector3(0.2, 0.08, 0.19), FrostKit.SNOW, Vector3.ZERO, 14, 0.12, 2)
	k.lump(at + Vector3(0.01, 0.17, 0.0), Vector3(0.17, 0.165, 0.165), FrostKit.SNOW, Vector3(0.0, 0.0, 10.0), 14, 0.05, 1)
	var head: Vector3 = at + Vector3(-0.045, 0.4, 0.02)
	k.lump(head, Vector3(0.125, 0.118, 0.12), FrostKit.SNOW, Vector3(0.0, 0.0, 14.0), 14, 0.03, 4)
	k.ring(at + Vector3(-0.015, 0.31, 0.01), 0.095, 0.036, RED, Vector3(0.0, 0.0, 10.0), 14, 7)
	k.tube([at + Vector3(0.06, 0.31, 0.1), at + Vector3(0.09, 0.23, 0.155), at + Vector3(0.1, 0.13, 0.185)], 0.032, RED, 7)
	# The face looks round at whoever is buying.
	k.stick(head + Vector3(-0.02, -0.01, 0.1), head + Vector3(-0.07, -0.03, 0.235), 0.026, AMBER, 8, 0.005)
	k.lump(head + Vector3(-0.055, 0.035, 0.103), Vector3.ONE * 0.017, DARK, Vector3.ZERO, 8)
	k.lump(head + Vector3(0.04, 0.035, 0.11), Vector3.ONE * 0.017, DARK, Vector3.ZERO, 8)
	k.turned(head + Vector3(-0.02, 0.055, 0.0), [Vector2(0.12, 0.0), Vector2(0.115, 0.045), Vector2(0.075, 0.1), Vector2(0.0, 0.12)], NAVY, Vector3(0.0, 0.0, 14.0), [], 14, 0.0, 0.0)
	k.ring(head + Vector3(-0.02, 0.062, 0.0), 0.113, 0.026, CREAM, Vector3(0.0, 0.0, 14.0), 14, 6)
	k.lump(head + Vector3(-0.05, 0.19, 0.0), Vector3.ONE * 0.042, CREAM, Vector3.ZERO, 8, 0.12, 3)
	# Both arms held out to the warmth, each with its fingers spread.
	for z: float in [-0.13, 0.14]:
		var hand: Vector3 = at + Vector3(-0.31, 0.31, z * 0.8)
		k.stick(at + Vector3(-0.1, 0.22, z), hand, 0.016, WOOD.darkened(0.45), 6)
		for spread: float in [-0.05, 0.0, 0.05]:
			k.stick(hand + Vector3(0.012, 0.0, 0.0), hand + Vector3(-0.045, 0.045 - absf(spread) * 0.4, spread), 0.01, WOOD.darkened(0.45), 5)


# --- The ice hatch --------------------------------------------------------------

## The way down (2.6 x 2 x 1.4): a fat pressure drum lying in its cradle, its round door to the front with a big wheel, two gas
## bottles strapped to one side and a valve on the other, a hooded lamp over the door, and snow lying along its back.
static func hatch() -> ArrayMesh:
	if MoonProps._built.has("ice_hatch"):
		return MoonProps._cached("ice_hatch")
	var k := FrostKit.new(FrostKit.SNOW)
	k.floor_y = -0.02
	var out := Vector3(90.0, 0.0, 0.0)
	k.round_box(Vector3(-0.04, 0.07, 0.06), Vector3(2.62, 0.14, 1.56), 0.05, DARK)
	for side: float in [-1.0, 1.0]:
		k.round_box(Vector3(side * 0.86, 0.3, 0.0), Vector3(0.52, 0.5, 1.2), 0.16, SLATE_DEEP, Vector3.ZERO, 0.0, 2, 3)
	var drum := Vector3(0.0, 1.04, 0.0)
	k.turned(drum + Vector3(0.0, 0.0, -0.68), [Vector2(0.0, 0.0), Vector2(0.72, 0.0), Vector2(0.88, 0.07), Vector2(0.96, 0.22), Vector2(0.96, 0.7), Vector2(0.96, 1.12), Vector2(0.9, 1.25), Vector2(0.78, 1.31), Vector2(0.0, 1.31)], SLATE, out, [], 28)
	for z: float in [-0.4, 0.34]:
		k.ring(drum + Vector3(0.0, 0.0, z), 0.965, 0.045, AMBER, out, 28, 7)
	# The door: a thick collar with its bolts, a domed door in cream, the wheel on its shaft.
	k.ring(drum + Vector3(0.0, 0.0, 0.64), 0.74, 0.1, STEEL, out, 28, 9, 0.4)
	for i: int in range(12):
		k.lump(drum + Vector3(cos(TAU * float(i) / 12.0) * 0.74, sin(TAU * float(i) / 12.0) * 0.74, 0.74), Vector3(0.036, 0.036, 0.024), DARK, Vector3.ZERO, 8)
	k.turned(drum + Vector3(0.0, 0.0, 0.6), [Vector2(0.67, 0.0), Vector2(0.65, 0.07), Vector2(0.5, 0.13), Vector2(0.26, 0.165), Vector2(0.0, 0.17)], CREAM, out, [], 26, 0.0, 0.5)
	k.ring(drum + Vector3(0.0, 0.0, 0.725), 0.53, 0.02, CREAM.darkened(0.25), out, 26, 6)
	k.stick(drum + Vector3(0.0, 0.0, 0.7), drum + Vector3(0.0, 0.0, 0.95), 0.07, STEEL, 12)
	k.ring(drum + Vector3(0.0, 0.0, 0.9), 0.4, 0.055, RED, out, 26, 9)
	for i: int in range(5):
		var angle: float = TAU * (float(i) + 0.25) / 5.0
		k.stick(drum + Vector3(0.0, 0.0, 0.9), drum + Vector3(cos(angle) * 0.4, sin(angle) * 0.4, 0.9), 0.036, RED, 8)
		k.lump(drum + Vector3(cos(angle) * 0.4, sin(angle) * 0.4, 0.9), Vector3.ONE * 0.07, RED, Vector3.ZERO, 10)
	k.lump(drum + Vector3(0.0, 0.0, 0.93), Vector3(0.11, 0.11, 0.065), AMBER, Vector3.ZERO, 12)
	# Hinges on the west side of the door.
	for y: float in [-0.24, 0.24]:
		k.round_box(drum + Vector3(-0.72, y, 0.72), Vector3(0.3, 0.13, 0.14), 0.05, SLATE_DEEP)
	# Two bottles to the west, a pipe with its own little valve to the east.
	for z: float in [-0.32, 0.12]:
		k.turned(Vector3(-1.22, 0.12, z), [Vector2(0.13, 0.0), Vector2(0.17, 0.05), Vector2(0.17, 0.82), Vector2(0.12, 0.95), Vector2(0.05, 1.0), Vector2(0.05, 1.08), Vector2(0.0, 1.08)], AMBER, Vector3.ZERO, [], 14)
		k.ring(Vector3(-1.22, 0.72, z), 0.17, 0.02, DARK, Vector3.ZERO, 14, 5)
	k.round_box(Vector3(-1.1, 0.72, -0.1), Vector3(0.12, 0.09, 0.8), 0.03, DARK)
	k.tube([Vector3(0.95, 1.5, -0.12), Vector3(1.12, 1.48, -0.12), Vector3(1.24, 1.36, -0.12), Vector3(1.26, 1.2, -0.12), Vector3(1.26, 0.1, -0.12)], 0.075, STEEL, 10, 1.0)
	k.ring(Vector3(1.26, 0.55, -0.12), 0.075, 0.035, DARK, Vector3.ZERO, 12, 6)
	k.stick(Vector3(1.26, 0.88, -0.12), Vector3(1.43, 0.88, -0.12), 0.03, DARK, 7)
	k.ring(Vector3(1.43, 0.88, -0.12), 0.11, 0.026, AMBER, Vector3(0.0, 0.0, 90.0), 14, 6)
	# The lamp over the door.
	k.round_box(Vector3(0.0, 2.0, 0.44), Vector3(0.4, 0.14, 0.3), 0.06, DARK)
	k.lump(Vector3(0.0, 1.95, 0.6), Vector3(0.14, 0.075, 0.09), LAMP, Vector3.ZERO, 12, 0.0, 0, 0.0, 0, 1.6)
	k.round_box(Vector3(0.0, 2.05, 0.53), Vector3(0.44, 0.06, 0.34), 0.028, AMBER, Vector3(12.0, 0.0, 0.0))
	# Snow along the drum's back, following its curve, and drifted round the cradle.
	k.sheet(func(u: float, v: float) -> Vector3:
		var a: float = u * 2.0 - 1.0
		var b: float = v * 2.0 - 1.0
		var angle: float = a * (0.86 + 0.1 * sin(b * 5.0 + 1.0))
		var thick: float = 0.15 * pow(maxf((1.0 - pow(absf(a), 3.0)) * (1.0 - pow(absf(b), 4.0)), 0.0), 0.55) * (0.85 + 0.15 * sin(a * 6.0)) - 0.012
		return drum + Vector3(sin(angle) * (0.96 + thick), cos(angle) * (0.96 + thick), -0.13 + b * (0.42 + 0.03 * sin(a * 7.0)))
	, FrostKit.SNOW, 16, 8)
	for i: int in range(3):
		k.icicle(Vector3(1.04 + 0.075 * float(i), 1.44 - 0.03 * float(i), -0.12), 0.2 - 0.05 * float(i), 0.03)
	k.bank(Vector3(1.16, 0.1, 0.52), Vector3(1.16, 0.1, -0.95), Vector3.RIGHT, 0.4, 0.75, 1)
	k.lump(Vector3(1.28, 0.04, -0.72), Vector3(0.5, 0.3, 0.42), FrostKit.SNOW, Vector3.ZERO, 14, 0.1, 6)
	k.lump(Vector3(1.42, 0.02, 0.1), Vector3(0.42, 0.2, 0.55), FrostKit.SNOW, Vector3.ZERO, 14, 0.1, 9)
	k.bank(Vector3(-1.35, 0.0, -0.66), Vector3(1.35, 0.0, -0.66), Vector3.FORWARD, 0.46, 0.65, 3)
	k.bank(Vector3(-1.32, 0.0, -0.8), Vector3(-1.32, 0.0, 0.5), Vector3.LEFT, 0.28, 0.5, 7)
	# A step up to the door, worn clear of snow.
	k.round_box(Vector3(0.0, 0.1, 0.94), Vector3(1.3, 0.18, 0.5), 0.05, SLATE_DEEP)
	for i: int in range(4):
		k.round_box(Vector3(-0.42 + 0.28 * float(i), 0.195, 0.94), Vector3(0.09, 0.025, 0.36), 0.01, AMBER, Vector3.ZERO, 0.0, 1, 1, 0.0, 0.0)
	return MoonProps._keep("ice_hatch", k)


# --- The shelter ----------------------------------------------------------------

## The shelter (5.8 x 3 x 4.8, open to the front and the sky): walls quilted like a winter coat, stepping down to the front, a
## hoop over the way in with its padded door rolled up, a sill to step over. Inside, everything hugs the walls or lies under
## MoonProps.STEP_M: a rug, a sleeping bag, a radiator under a shelf, a parka on its hook and the dose dial.
static func shelter() -> ArrayMesh:
	if MoonProps._built.has("shelter"):
		return MoonProps._cached("shelter")
	var k := FrostKit.new(FrostKit.SNOW)
	k.floor_y = -0.02
	# The deck: a dark skid with boards on it.
	k.round_box(Vector3(0.0, 0.025, 0.0), Vector3(5.7, 0.05, 4.6), 0.02, DARK, Vector3.ZERO, 0.0, 1, 1)
	k.rimed = false
	for i: int in range(8):
		k.round_box(Vector3(-2.19 + 0.625 * float(i), 0.055, 0.02), Vector3(0.605, 0.05, 4.16), 0.018, WOOD.lightened(0.07 * FrostKit._noise(i, 2)).darkened(0.08 * FrostKit._noise(i, 9)), Vector3.ZERO, 0.0, 1, 1, 0.0, 0.0)
	k.rimed = true
	_coat_walls(k)
	_way_in(k)
	k.rimed = false
	_home(k)
	k.rimed = true
	# Snow against the outer walls, deepest on the shaded side.
	k.bank(Vector3(2.88, 0.0, 2.35), Vector3(2.88, 0.0, -2.5), Vector3.RIGHT, 0.95, 1.05, 2)
	k.bank(Vector3(-3.0, 0.0, -2.38), Vector3(3.0, 0.0, -2.38), Vector3.FORWARD, 0.8, 0.95, 5)
	k.bank(Vector3(-2.88, 0.0, -2.5), Vector3(-2.88, 0.0, 2.2), Vector3.LEFT, 0.6, 0.85, 8)
	k.lump(Vector3(2.95, 0.02, -2.4), Vector3(0.6, 0.45, 0.6), FrostKit.SNOW, Vector3.ZERO, 14, 0.1, 3)
	k.lump(Vector3(2.95, 0.0, -1.0), Vector3(0.62, 0.62, 1.5), FrostKit.SNOW, Vector3.ZERO, 14, 0.08, 5)
	return MoonProps._keep("shelter", k)


## Quilted rows, each a line of cushions; the side walls' rows get shorter towards the top.
static func _coat_walls(k: FrostKit) -> void:
	var rise: float = 0.57
	k.lining = CREAM
	for row: int in range(5):
		var y: float = 0.33 + rise * float(row)
		var tone: Color = COAT if row != 3 else AMBER
		k.lining_way = Vector3.BACK
		k.unseen = [Vector3.FORWARD, Vector3.LEFT, Vector3.DOWN]
		for i: int in range(5):
			k.round_box(Vector3(-2.24 + 1.12 * float(i), y, -2.2), Vector3(1.14, 0.6, 0.36), 0.17, tone, Vector3.ZERO, 0.05, 2, 1)
		var cushions: int = [4, 4, 3, 2, 1][row]
		for side: float in [-1.0, 1.0]:
			k.lining_way = Vector3(-side, 0.0, 0.0)
			k.unseen = [Vector3.FORWARD, Vector3.DOWN]
			if side < 0.0:
				k.unseen.append(Vector3.LEFT)
			for i: int in range(cushions):
				k.round_box(Vector3(side * 2.7, y, -1.68 + 1.07 * float(i)), Vector3(0.36, 0.6, 1.09), 0.17, tone, Vector3.ZERO, 0.05, 2, 1)
	k.lining_way = Vector3.ZERO
	k.unseen = []
	# Buttons where the seams cross, on the outside the camera sees.
	for row: int in range(3):
		for i: int in range(1, [4, 3, 2][row]):
			k.lump(Vector3(2.86, 0.615 + rise * float(row), -2.215 + 1.07 * float(i)), Vector3(0.03, 0.055, 0.055), CREAM, Vector3.ZERO, 8)
	# Snow lying along the tops.
	k.snow_cap(Vector3(0.0, 2.88, -2.2), Vector2(5.4, 0.36), 0.17, 2, 16, 5)
	for side: float in [-1.0, 1.0]:
		k.snow_cap(Vector3(side * 2.7, 2.88, -1.66), Vector2(0.34, 0.9), 0.13, 4, 6, 8)
		k.snow_cap(Vector3(side * 2.7, 2.31, -0.62), Vector2(0.34, 0.95), 0.13, 6, 6, 8)
		k.snow_cap(Vector3(side * 2.7, 1.74, 0.46), Vector2(0.34, 0.95), 0.13, 8, 6, 8)
		k.snow_cap(Vector3(side * 2.7, 1.17, 1.53), Vector2(0.34, 0.95), 0.13, 1, 6, 8)


## The hoop, the rolled-up padded door, a lamp, and the sill.
static func _way_in(k: FrostKit) -> void:
	var hoop: Array[Vector3] = [Vector3(-2.7, 0.0, 2.2), Vector3(-2.7, 1.3, 2.2), Vector3(-2.68, 2.1, 2.2)]
	for i: int in range(1, 12):
		var a: float = PI * (1.0 - float(i) / 12.0)
		hoop.append(Vector3(cos(a) * 2.68, 2.1 + sin(a) * 0.95, 2.2))
	hoop.append_array([Vector3(2.68, 2.1, 2.2), Vector3(2.7, 1.3, 2.2), Vector3(2.7, 0.0, 2.2)])
	k.tube(hoop, 0.1, CREAM, 8, 1.0)
	for side: float in [-1.0, 1.0]:
		k.turned(Vector3(side * 2.7, 0.0, 2.2), [Vector2(0.24, 0.0), Vector2(0.24, 0.12), Vector2(0.16, 0.26), Vector2(0.12, 0.3)], SLATE_DEEP)
		k.ring(Vector3(side * 2.7, 1.1, 2.2), 0.1, 0.035, AMBER, Vector3.ZERO, 12, 6)
	# The door, rolled and strapped up under the hoop.
	k.tube([Vector3(-1.5, 2.72, 2.2), Vector3(-0.75, 2.86, 2.2), Vector3(0.0, 2.9, 2.2), Vector3(0.75, 2.86, 2.2), Vector3(1.5, 2.72, 2.2)], 0.15, COAT, 12)
	for x: float in [-1.1, 0.0, 1.1]:
		k.ring(Vector3(x, 2.9 - 0.09 * absf(x), 2.2), 0.15, 0.028, AMBER, Vector3(0.0, 0.0, 90.0), 14, 6)
	# The lamp on the west post.
	k.stick(Vector3(-2.66, 1.9, 2.2), Vector3(-2.42, 1.98, 2.24), 0.03, DARK, 7)
	k.turned(Vector3(-2.38, 1.8, 2.25), [Vector2(0.14, 0.0), Vector2(0.12, 0.08), Vector2(0.05, 0.17), Vector2(0.0, 0.18)], AMBER, Vector3.ZERO, [], 14, 0.0, 0.0)
	k.lump(Vector3(-2.38, 1.79, 2.25), Vector3(0.09, 0.09, 0.09), LAMP, Vector3.ZERO, 10, 0.0, 0, 0.0, 0, 1.6)
	# The sill: a rubber ramp with an amber edge, and a coir mat before it.
	k.round_box(Vector3(0.0, 0.065, 2.22), Vector3(5.0, 0.13, 0.34), 0.055, DARK, Vector3.ZERO, 0.0, 1, 1, 0.0, 0.3)
	k.round_box(Vector3(0.0, 0.135, 2.22), Vector3(4.8, 0.03, 0.12), 0.012, AMBER, Vector3.ZERO, 0.0, 1, 1, 0.0, 0.0)
	k.round_box(Vector3(0.0, 0.025, 2.82), Vector3(1.7, 0.05, 0.72), 0.022, WOOD.darkened(0.2), Vector3.ZERO, 0.0, 1, 1, 0.0, 0.5)
	for i: int in range(5):
		k.round_box(Vector3(0.0, 0.053, 2.58 + 0.12 * float(i)), Vector3(1.5, 0.02, 0.05), 0.008, WOOD.lightened(0.1), Vector3.ZERO, 0.0, 1, 1, 0.0, 0.3)


static func _home(k: FrostKit) -> void:
	# A braided rug: rings from the middle out.
	var rug: Array[Color] = [CREAM, RED, CREAM, NAVY, CREAM, RED]
	for i: int in range(6):
		k.ring(Vector3(0.45, 0.085, 0.25), 0.1 + 0.19 * float(i), 0.1, rug[i], Vector3.ZERO, 14 + 2 * i, 5)
	# The sleeping bag along the west wall, low enough to step over.
	k.round_box(Vector3(-1.98, 0.125, 0.0), Vector3(0.86, 0.13, 2.3), 0.06, RED, Vector3.ZERO, 0.0, 1, 1, 0.0, 0.0)
	for i: int in range(5):
		k.round_box(Vector3(-1.98, 0.135, -0.62 + 0.4 * float(i)), Vector3(0.88, 0.13, 0.39), 0.06, RED if i % 2 == 0 else RED.lightened(0.12), Vector3.ZERO, 0.018, 1, 1, 0.0, 0.0)
	k.round_box(Vector3(-1.98, 0.14, -0.98), Vector3(0.66, 0.12, 0.42), 0.055, CREAM, Vector3(0.0, 6.0, 0.0), 0.03, 2, 1, 0.0, 0.0)
	# The radiator: fat ribs with the warmth showing between them, and a pipe into the wall.
	k.round_box(Vector3(0.9, 0.52, -1.92), Vector3(1.5, 0.5, 0.06), 0.02, WARM, Vector3.ZERO, 0.0, 1, 1, 1.5)
	for i: int in range(9):
		k.round_box(Vector3(0.2 + 0.175 * float(i), 0.5, -1.87), Vector3(0.115, 0.74, 0.2), 0.05, CREAM, Vector3.ZERO, 0.0, 1, 1, 0.0, 0.0)
	for y: float in [0.28, 0.74]:
		k.tube([Vector3(0.1, y, -1.87), Vector3(1.7, y, -1.87)], 0.045, STEEL, 8)
	# The shelf over it: a kettle, two mugs, a jar and a row of books.
	k.round_box(Vector3(0.9, 1.22, -1.87), Vector3(1.9, 0.07, 0.3), 0.03, WOOD, Vector3.ZERO, 0.0, 1, 1, 0.0, 0.0)
	for x: float in [0.15, 1.65]:
		k.stick(Vector3(x, 0.98, -2.0), Vector3(x, 1.2, -1.78), 0.03, DARK, 6)
	k.turned(Vector3(0.28, 1.25, -1.87), [Vector2(0.13, 0.0), Vector2(0.15, 0.05), Vector2(0.13, 0.17), Vector2(0.06, 0.24), Vector2(0.03, 0.29), Vector2(0.0, 0.29)], TEAL, Vector3.ZERO, [], 14, 0.0, 0.0)
	k.stick(Vector3(0.38, 1.33, -1.85), Vector3(0.52, 1.46, -1.83), 0.03, TEAL, 7, 0.02)
	for i: int in range(2):
		k.turned(Vector3(0.72 + 0.2 * float(i), 1.25, -1.84), [Vector2(0.07, 0.0), Vector2(0.075, 0.03), Vector2(0.075, 0.15), Vector2(0.055, 0.15), Vector2(0.0, 0.12)], [RED, AMBER][i], Vector3.ZERO, [], 12, 0.0, 0.0)
		k.ring(Vector3(0.8 + 0.2 * float(i), 1.33, -1.8), 0.035, 0.012, [RED, AMBER][i], Vector3(90.0, -40.0, 0.0), 10, 5)
	for i: int in range(5):
		k.round_box(Vector3(1.22 + 0.095 * float(i), 1.4 + 0.02 * float(i % 3), -1.88), Vector3(0.08, 0.3 + 0.04 * float(i % 3), 0.2), 0.016, [NAVY, RED, CREAM, TEAL, AMBER][i], Vector3(0.0, 0.0, -9.0 if i == 4 else 0.0), 0.0, 1, 1, 0.0, 0.0)
	# The dose dial: cream face, amber band, needle resting low.
	var dial := Vector3(-1.15, 1.62, -2.0)
	k.turned(dial, [Vector2(0.4, 0.0), Vector2(0.42, 0.06), Vector2(0.38, 0.13), Vector2(0.33, 0.13), Vector2(0.32, 0.1), Vector2(0.0, 0.1)], DARK, Vector3(90.0, 0.0, 0.0), [DARK, DARK, DARK, DARK, FrostKit.SNOW], 24, 0.0, 0.0)
	for i: int in range(7):
		var a: float = PI * (1.15 - 1.3 * float(i) / 6.0)
		k.lump(dial + Vector3(cos(a) * 0.25, sin(a) * 0.25, 0.105), Vector3(0.028, 0.028, 0.012), [TEAL, TEAL, TEAL, AMBER, AMBER, RED, RED][i], Vector3.ZERO, 8)
	k.stick(dial + Vector3(0.0, 0.0, 0.12), dial + Vector3(-0.19, 0.04, 0.12), 0.02, RED, 6, 0.006)
	k.lump(dial + Vector3(0.0, 0.0, 0.12), Vector3(0.04, 0.04, 0.025), DARK, Vector3.ZERO, 8)
	_parka(k, Vector3(-2.36, 1.62, -0.95))


## A parka on its hook on the west wall, a scarf over it, boots below.
static func _parka(k: FrostKit, at: Vector3) -> void:
	k.stick(at + Vector3(-0.18, 0.42, 0.0), at + Vector3(0.08, 0.47, 0.0), 0.026, DARK, 7)
	k.round_box(at + Vector3(0.0, -0.05, 0.0), Vector3(0.26, 0.72, 0.56), 0.12, NAVY, Vector3.ZERO, 0.03, 2, 2, 0.0, 0.0)
	for y: float in [-0.22, 0.04]:
		k.round_box(at + Vector3(0.012, y, 0.0), Vector3(0.27, 0.04, 0.57), 0.018, NAVY.darkened(0.3), Vector3.ZERO, 0.0, 1, 1, 0.0, 0.0)
	for side: float in [-1.0, 1.0]:
		k.tube([at + Vector3(0.0, 0.18, side * 0.25), at + Vector3(0.03, -0.05, side * 0.35), at + Vector3(0.05, -0.32, side * 0.36)], 0.09, NAVY, 9)
		k.lump(at + Vector3(0.055, -0.43, side * 0.36), Vector3(0.075, 0.095, 0.075), AMBER, Vector3.ZERO, 9)
	k.lump(at + Vector3(0.0, 0.33, 0.0), Vector3(0.13, 0.16, 0.17), NAVY, Vector3.ZERO, 12)
	k.ring(at + Vector3(0.1, 0.32, 0.0), 0.115, 0.05, CREAM, Vector3(0.0, 0.0, 80.0), 14, 7)
	k.tube([at + Vector3(0.12, 0.18, -0.16), at + Vector3(0.17, 0.12, 0.0), at + Vector3(0.12, 0.18, 0.16)], 0.05, RED, 8)
	k.tube([at + Vector3(0.16, 0.12, 0.07), at + Vector3(0.17, -0.1, 0.09), at + Vector3(0.16, -0.3, 0.08)], 0.045, RED, 8)


# --- The notice board and the rocks ----------------------------------------------

## The board's frame about the panel's foot (the panel is 3 x 1.8, its middle 1.6 up): round posts in little drifts, a snowy cap
## set back so it no longer cuts the first painted line, and the same note card on its brass pin.
static func board() -> ArrayMesh:
	if MoonProps._built.has("ice_board"):
		return MoonProps._cached("ice_board")
	var k := FrostKit.new(FrostKit.SNOW)
	k.floor_y = -0.02
	for side: float in [-1.0, 1.0]:
		var x: float = side * 1.5
		k.stick(Vector3(x, 0.0, -0.02), Vector3(x, 2.66, -0.02), 0.1, SLATE, 12)
		k.lump(Vector3(x, 2.7, -0.02), Vector3(0.14, 0.12, 0.14), AMBER, Vector3.ZERO, 12)
		for y: float in [0.82, 2.34]:
			k.ring(Vector3(x, y, -0.02), 0.1, 0.032, AMBER, Vector3.ZERO, 12, 6)
		k.lump(Vector3(x, 0.0, -0.02), Vector3(0.36, 0.2, 0.3), FrostKit.SNOW, Vector3.ZERO, 14, 0.12, 3 if side > 0.0 else 6)
	k.round_box(Vector3(0.0, 2.6, -0.1), Vector3(2.96, 0.17, 0.2), 0.07, WOOD, Vector3.ZERO, 0.0, 1, 2, 0.0, 0.0)
	k.round_box(Vector3(0.0, 0.67, 0.0), Vector3(2.96, 0.13, 0.18), 0.055, WOOD, Vector3.ZERO, 0.0, 1, 2, 0.0, 0.0)
	k.snow_cap(Vector3(-0.1, 2.68, -0.1), Vector2(2.7, 0.24), 0.13, 3, 16, 5)
	k.snow_cap(Vector3(0.7, 0.735, 0.05), Vector2(1.1, 0.1), 0.04, 5, 10, 4)
	k.round_box(Vector3(-1.12, 1.05, 0.075), Vector3(0.42, 0.28, 0.02), 0.008, CREAM, Vector3(0.0, 0.0, 4.0), 0.0, 1, 1, 0.0, 0.0)
	k.lump(Vector3(-1.12, 1.16, 0.09), Vector3(0.03, 0.03, 0.018), RED, Vector3.ZERO, 8)
	return MoonProps._keep("ice_board", k)


## A loose rock, one metre each way about its own middle: blue-grey, chipped, with snow lying on it. Three kinds.
static func rock(kind: int) -> ArrayMesh:
	var key: String = "ice_rock_%d" % kind
	if MoonProps._built.has(key):
		return MoonProps._cached(key)
	var k := FrostKit.new(FrostKit.SNOW)
	k.snow_above = 0.62
	k.lump(Vector3(0.02, -0.06, 0.0), Vector3(0.46, 0.5, 0.45), Color(0.42, 0.52, 0.61), Vector3.ZERO, 16, 0.06, 11 + kind * 7, 0.0, 8)
	k.lump(Vector3(0.3, -0.3, 0.27), Vector3(0.2, 0.24, 0.21), Color(0.47, 0.58, 0.67), Vector3(0.0, 40.0 * float(kind), 0.0), 14, 0.05, 5 + kind * 3, 0.0, 6)
	k.snow_above = 0.0
	k.lump(Vector3(-0.04, -0.5, 0.03), Vector3(0.47, 0.17, 0.46), Color(0.70, 0.74, 0.77), Vector3.ZERO, 14, 0.2, 2 + kind)
	return MoonProps._keep(key, k)


# --- Placing --------------------------------------------------------------------

## Stands Frostline's own props over the old boxes, which stay, unseen, with their solids and names.
static func dress(hub: Node3D, shop_at: Vector3, hatch_at: Vector3, shelter_at: Vector3, board_at: Vector3) -> void:
	var id: StringName = MoonProps._hub_id(hub)
	if MoonProps.gets(id, &"ice_shop") and hub.has_node("ShopCounter"):
		var old: Array[String] = ["ShopCounter"]
		for child: Node in hub.get_children():
			if String(child.name).begins_with("Shop_"):
				old.append(String(child.name))
		MoonProps.hide_old(hub, old)
		var stall: MeshInstance3D = MoonProps.place(hub, "IceShopLook", shop(), shop_at)
		CuteLook.add_blob_shadow(stall, Vector2(3.2, 1.2), 0.35)
		_warm_light(stall, Vector3(-2.15, 1.7, 0.15), 2.6, 0.8)
	if MoonProps.gets(id, &"ice_hatch") and hub.has_node("DepthHatch"):
		MoonProps.hide_old(hub, ["DepthHatch"])
		CuteLook.add_blob_shadow(MoonProps.place(hub, "IceHatchLook", hatch(), hatch_at), Vector2(1.9, 1.3), 0.4)
	if MoonProps.gets(id, &"shelter") and hub.has_node("ShelterBack"):
		MoonProps.hide_old(hub, ["ShelterFloor", "ShelterBack", "ShelterWest", "ShelterEast", "ShelterLintel"])
		var home: MeshInstance3D = MoonProps.place(hub, "ShelterLook", shelter(), shelter_at)
		CuteLook.add_blob_shadow(home, Vector2(4.0, 3.4), 0.35)
		_warm_light(home, Vector3(0.9, 1.0, -0.9), 4.0, 1.0)
	if MoonProps.gets(id, &"board") and hub.has_node("BoardTrim"):
		MoonProps.hide_old(hub, ["BoardTrim"])
		CuteLook.add_blob_shadow(MoonProps.place(hub, "BoardLook", board(), board_at), Vector2(1.9, 0.5), 0.3)
	if MoonProps.gets(id, &"ice_rocks"):
		_dress_rocks(hub.get_node_or_null("DeckDressing"))


## A small warm light, no shadows.
static func _warm_light(parent: Node3D, at: Vector3, reach: float, strength: float) -> void:
	var light := OmniLight3D.new()
	light.name = "WarmLight"
	light.light_color = WARM
	light.light_energy = strength
	light.omni_range = reach
	light.shadow_enabled = false
	light.position = at
	parent.add_child(light)


## Each voxel rock takes one of the three ice rocks, stretched to the same box in the same place.
static func _dress_rocks(group: Node) -> void:
	if group == null:
		return
	var count: int = 0
	for child: Node in group.get_children():
		if not String(child.name).begins_with("DeckRock"):
			continue
		for node: Node in [child] + child.find_children("*", "MeshInstance3D", true, false):
			var piece := node as MeshInstance3D
			if piece == null or piece.mesh == null:
				continue
			var box: AABB = piece.mesh.get_aabb()
			piece.mesh = rock(count % ROCK_KINDS)
			piece.material_override = null
			piece.transform = piece.transform * Transform3D(Basis.from_scale(box.size), box.get_center())
			count += 1
