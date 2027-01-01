extends RefCounted
## The water bear on Phobos and the crate crab on Deimos, and what belongs to them. Drawn like the other moon animals:
## -Z is where they look, and one unit is about five hundredths of a meter.

const Moon: GDScript = preload("res://scripts/world/moon_animal_models.gd")
const Models: GDScript = preload("res://scripts/world/meeting_models.gd")
const INK := Models.INK
const PINK := Models.PINK
const GOLD := Models.GOLD
const RED := Models.RED
const WHITE := Color("#fffaf2")
const CREAM := Color("#fff0d2")
const LILAC := Color("#c3a5ea")
const LILAC_LIGHT := Color("#dcc8f7")
const LILAC_DARK := Color("#9a7bcb")
const WOOL := Color("#f6b73c")
const WOOL_DARK := Color("#dd9226")
const ICE := Color("#d9f3ff")
const ICE_DARK := Color("#a5d8f2")
const TEAL := Color("#2fb9ae")
const TEAL_DARK := Color("#1f8f8b")
const STEEL := Color("#75809c")
const STEEL_DARK := Color("#525b78")
const CORAL := Color("#f2705f")
const CORAL_LIGHT := Color("#ff9d83")
const CORAL_DARK := Color("#c94a4a")
const INSIDE := Color("#3b3350")

## The green part of the thermometer stands on its tube, which begins here and is this long (m).
const TUBE_LOW_M: float = 0.32
const TUBE_M: float = 0.98


# --- The water bear ---------------------------------------------------------------

## Four soft rolls, one behind the other.
static func bear_body(kit: RoundKit) -> void:
	var rolls: Array[Vector3] = [Vector3(10.2, 9.4, 6.6), Vector3(11.8, 10.8, 7.0), Vector3(11.6, 10.6, 7.0), Vector3(9.4, 8.6, 6.4)]
	for i: int in 4:
		var z := -5.2 + i * 3.5
		kit.ball(rolls[i], LILAC, Vector3(0, 5.6, z), Vector3.ZERO, 20)
		kit.ball(Vector3(rolls[i].x * 0.72, 4.0, rolls[i].z * 0.92), CREAM, Vector3(0, 2.6, z), Vector3.ZERO, 14)
		# Two paler spots on each roll.
		for s: int in [-1, 1]:
			kit.on_ball(rolls[i].x * 0.5, Vector3(s * 0.62, 0.78, 0.0), Vector2(1.5, 1.1), LILAC_LIGHT, Vector3(0, 5.6 - (rolls[i].x - rolls[i].y) * 0.4, z), 0.0, true, 0.02)
	for i: int in 3:
		kit.ring(4.35 + (0.35 if i == 1 else 0.0), 0.42, LILAC_DARK, Vector3(0, 5.5, -3.5 + i * 3.5), Vector3(90, 0, 0), 24)


static func bear_head(kit: RoundKit) -> void:
	kit.ball(Vector3(10.4, 9.2, 8.6), LILAC, Vector3(0, 0.6, -1.0), Vector3.ZERO, 22)
	kit.ball(Vector3(6.8, 5.0, 3.4), LILAC_LIGHT, Vector3(0, -0.9, -4.0), Vector3.ZERO, 16)
	# The round mouth in front, like the end of a trumpet.
	kit.can(1.75, 1.45, 1.9, LILAC_LIGHT, Vector3(0, -0.8, -5.0), Vector3(-90, 0, 0), 18, 0.5)
	kit.ring(1.25, 0.5, PINK, Vector3(0, -0.8, -6.8), Vector3(90, 0, 0), 18)
	kit.ball(Vector3(1.7, 1.7, 0.7), Color("#7d3f63"), Vector3(0, -0.8, -6.7), Vector3.ZERO, 12)
	for s: int in [-1, 1]:
		kit.ball(Vector3(2.3, 1.4, 1.0), PINK, Vector3(s * 3.95, -0.6, -3.6), Vector3(0, s * -38, 0), 10)


static func bear_eyes(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		Models._eye(kit, Vector3(s * 2.75, 1.5, -4.35), 2.1, true)


static func bear_eyes_shut(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		Moon._shut(kit, Vector3(s * 2.75, 1.3, -4.85), 2.3, s)


## A knitted hat with a bobble, from the top of its head.
static func bear_hat(kit: RoundKit) -> void:
	kit.lathe([Vector2(4.5, -0.6), Vector2(4.3, 0.8), Vector2(3.5, 2.5), Vector2(2.1, 3.7), Vector2(0, 4.2)] as Array[Vector2],
			[WOOL] as Array[Color], Vector3.ZERO, Vector3.ZERO, 22)
	for i: int in 10:
		var way := i * TAU / 10.0
		kit.tube(RoundKit.curve([Vector3(sin(way) * 4.35, 0.6, cos(way) * 4.35), Vector3(sin(way) * 3.55, 2.5, cos(way) * 3.55), Vector3(sin(way) * 1.5, 4.0, cos(way) * 1.5)] as Array[Vector3], 3),
				0.22, WOOL_DARK, 5)
	kit.ring(4.35, 0.95, WHITE, Vector3(0, -0.3, 0), Vector3.ZERO, 24)
	kit.ball(Vector3(3.3, 3.1, 3.3), WHITE, Vector3(0, 4.9, 0), Vector3.ZERO, 12)


## A short leg, from the hip down, with three little claws.
static func bear_leg(kit: RoundKit) -> void:
	kit.ball(Vector3(4.0, 4.4, 4.0), LILAC, Vector3(0, -0.6, 0), Vector3.ZERO, 14)
	kit.ball(Vector3(3.3, 3.2, 3.5), LILAC_LIGHT, Vector3(0, -2.4, -0.2), Vector3.ZERO, 13)
	for toe: int in [-1, 0, 1]:
		kit.ball(Vector3(0.95, 1.0, 1.7), GOLD, Vector3(toe * 1.0, -3.4, -1.7 + absf(toe) * 0.25), Vector3(20, toe * -16, 0), 8)


## Ice on one roll of its back.
static func bear_ice(kit: RoundKit) -> void:
	kit.ball(Vector3(8.6, 2.6, 4.4), ICE, Vector3(0, 0, 0), Vector3.ZERO, 14)
	for i: int in 5:
		var x := (i - 2) * 1.8
		kit.can(0.95, 0.12, 2.6 - absf(i - 2.0) * 0.55, ICE if i % 2 else ICE_DARK, Vector3(x, 0.7 - absf(x) * 0.22, sin(i * 2.1) * 0.9), Vector3(sin(i * 1.7) * 14.0, 0, x * -9.0), 7, 0.1)
	for s: int in [-1, 1]:
		kit.can(0.6, 0.06, 1.8, ICE, Vector3(s * 4.1, -0.5, 0.3), Vector3(0, 0, 180 + s * 8), 7, 0.06)


## The warming lamp, in meters. Its hood is a piece of its own.
static func lamp_stand(kit: RoundKit) -> void:
	kit.can(0.3, 0.26, 0.09, STEEL_DARK, Vector3.ZERO, Vector3.ZERO, 22, 0.035)
	kit.ring(0.27, 0.03, GOLD, Vector3(0, 0.07, 0), Vector3.ZERO, 22)
	kit.tube(RoundKit.curve([Vector3(0, 0.05, 0), Vector3(0, 0.7, 0), Vector3(0, 1.12, 0.02), Vector3(0, 1.32, -0.12), Vector3(0, 1.3, -0.3)] as Array[Vector3], 5), 0.045, STEEL, 10)
	kit.ball(Vector3(0.15, 0.15, 0.15), GOLD, Vector3(0, 0.72, 0), Vector3.ZERO, 12)
	kit.box(Vector3(0.16, 0.2, 0.11), CREAM, Vector3(0, 0.52, 0.03), Vector3.ZERO, 0.04)


## It hangs from its top and shines down.
static func lamp_hood(kit: RoundKit) -> void:
	kit.lathe([Vector2(0, 0.08), Vector2(0.08, 0.07), Vector2(0.12, 0.0), Vector2(0.25, -0.12), Vector2(0.33, -0.3)] as Array[Vector2], [RED] as Array[Color], Vector3.ZERO, Vector3.ZERO, 24)
	kit.lathe([Vector2(0.32, -0.3), Vector2(0.24, -0.13), Vector2(0.11, -0.02), Vector2(0, 0.0)] as Array[Vector2], [CREAM] as Array[Color], Vector3.ZERO, Vector3.ZERO, 24, RoundKit.MATTE, true)
	kit.ring(0.325, 0.03, WHITE, Vector3(0, -0.3, 0), Vector3.ZERO, 24)


static func lamp_bulb(kit: RoundKit) -> void:
	kit.ball(Vector3(0.26, 0.26, 0.26), STEEL, Vector3(0, -0.18, 0), Vector3.ZERO, 14)


## A tall thermometer that faces -Z, in meters. The green and the red are pieces of their own.
static func gauge(kit: RoundKit) -> void:
	kit.can(0.24, 0.21, 0.08, STEEL_DARK, Vector3.ZERO, Vector3.ZERO, 20, 0.03)
	kit.box(Vector3(0.4, 1.36, 0.1), CREAM, Vector3(0, 0.76, 0), Vector3.ZERO, 0.17, 0.04)
	kit.box(Vector3(0.24, TUBE_M + 0.06, 0.03), INSIDE, Vector3(0, TUBE_LOW_M + TUBE_M * 0.5, -0.05), Vector3.ZERO, 0.1, 0.012)
	kit.ball(Vector3(0.28, 0.28, 0.16), RED, Vector3(0, 0.24, -0.05), Vector3.ZERO, 18)
	kit.ball(Vector3(0.07, 0.07, 0.04), WHITE, Vector3(0.05, 0.29, -0.13), Vector3.ZERO, 8)


## One meter of the green and of the red, from the bottom up.
static func gauge_green(kit: RoundKit) -> void:
	kit.square_box(Vector3(0.24, 1.0, 0.03), Color("#5fd16b"), Vector3(0, 0.5, 0))


static func gauge_red(kit: RoundKit) -> void:
	kit.square_box(Vector3(0.09, 1.0, 0.03), RED, Vector3(0, 0.5, 0))


# --- The crab ---------------------------------------------------------------------

## The crate without its lid, 24 units wide and 13 high, standing on the ground.
static func crate(kit: RoundKit) -> void:
	const WIDE: float = 24.0
	const DEEP: float = 17.0
	const HIGH: float = 12.0
	for side: Array in [[Vector3(WIDE, HIGH, 1.6), Vector3(0, HIGH * 0.5, -DEEP * 0.5 + 0.8)], [Vector3(WIDE, HIGH, 1.6), Vector3(0, HIGH * 0.5, DEEP * 0.5 - 0.8)],
			[Vector3(1.6, HIGH, DEEP), Vector3(WIDE * 0.5 - 0.8, HIGH * 0.5, 0)], [Vector3(1.6, HIGH, DEEP), Vector3(-WIDE * 0.5 + 0.8, HIGH * 0.5, 0)]]:
		kit.box(side[0], TEAL, side[1], Vector3.ZERO, 0.7, 0.3)
	kit.box(Vector3(WIDE - 1.0, 1.2, DEEP - 1.0), INSIDE, Vector3(0, 1.4, 0), Vector3.ZERO, 0.4)
	# Ribs in front and at the sides, and a cream band around the bottom.
	for x: float in [-7.4, 7.4]:
		kit.box(Vector3(2.4, HIGH - 0.8, 0.9), TEAL_DARK, Vector3(x, HIGH * 0.5, -DEEP * 0.5 - 0.1), Vector3.ZERO, 0.4)
	for s: int in [-1, 1]:
		kit.box(Vector3(0.9, 2.2, 7.0), TEAL_DARK, Vector3(s * (WIDE * 0.5 + 0.1), 7.6, 0), Vector3.ZERO, 0.4)
		kit.tube([Vector3(s * (WIDE * 0.5 + 0.4), 7.8, -2.4), Vector3(s * (WIDE * 0.5 + 1.6), 6.8, -1.6), Vector3(s * (WIDE * 0.5 + 1.6), 6.8, 1.6), Vector3(s * (WIDE * 0.5 + 0.4), 7.8, 2.4)] as Array[Vector3], 0.5, GOLD, 8)
		for z: int in [-1, 1]:
			for y: float in [1.3, HIGH - 1.1]:
				kit.box(Vector3(3.4, 2.8, 3.4), CREAM, Vector3(s * (WIDE * 0.5 - 1.2), y, z * (DEEP * 0.5 - 1.2)), Vector3.ZERO, 0.9, 0.5)
	# A round sticker with a heart on it.
	kit.can(3.1, 3.1, 0.5, WHITE, Vector3(0, 6.2, -DEEP * 0.5 + 0.1), Vector3(-90, 0, 0), 24, 0.15)
	for s: int in [-1, 1]:
		kit.ball(Vector3(2.2, 3.5, 0.9), RED, Vector3(s * 0.72, 6.35, -DEEP * 0.5 - 0.35), Vector3(0, 0, s * 38), 12)


## It turns at its back edge.
static func crate_lid(kit: RoundKit) -> void:
	kit.box(Vector3(25.2, 2.6, 18.2), TEAL, Vector3(0, 1.0, -8.6), Vector3.ZERO, 0.9, 0.6)
	for x: float in [-7.4, 7.4]:
		kit.box(Vector3(2.5, 0.8, 18.4), TEAL_DARK, Vector3(x, 2.2, -8.6), Vector3.ZERO, 0.3)
	for s: int in [-1, 1]:
		for z: float in [-16.6, -0.8]:
			kit.box(Vector3(3.5, 3.1, 3.3), CREAM, Vector3(s * 11.5, 1.0, z), Vector3.ZERO, 0.9, 0.5)
	kit.box(Vector3(4.2, 2.6, 1.5), GOLD, Vector3(0, 0.1, -17.9), Vector3.ZERO, 0.6)
	kit.ball(Vector3(1.2, 1.2, 0.8), STEEL_DARK, Vector3(0, -0.1, -18.6), Vector3.ZERO, 8)


static func crab_body(kit: RoundKit) -> void:
	kit.ball(Vector3(15.5, 10.6, 11.0), CORAL, Vector3(0, 0, 0), Vector3.ZERO, 22)
	kit.ball(Vector3(11.0, 6.0, 4.4), CREAM, Vector3(0, -2.0, -3.9), Vector3.ZERO, 16)
	for s: int in [-1, 1]:
		kit.ball(Vector3(2.5, 1.5, 1.0), PINK, Vector3(s * 5.0, 0.4, -3.9), Vector3(0, s * -36, 0), 10)
		kit.ball(Vector3(2.2, 1.3, 1.2), CORAL_LIGHT, Vector3(s * 3.6, 4.3, -1.6), Vector3(0, 0, s * -24), 9)
	kit.ball(Vector3(2.2, 1.3, 1.2), CORAL_LIGHT, Vector3(0, 5.0, 0), Vector3.ZERO, 9)
	kit.tube([Vector3(-1.5, 0.3, -5.45), Vector3(0, -0.5, -5.75), Vector3(1.5, 0.3, -5.45)] as Array[Vector3], 0.24, INK, 6)


## Its two eyes on their stalks. They go up and down together.
static func crab_stalks(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		kit.tube(RoundKit.curve([Vector3(s * 2.0, -3.0, -1.6), Vector3(s * 2.3, 0.6, -2.0), Vector3(s * 2.7, 3.2, -2.2)] as Array[Vector3], 4), 0.75, CORAL, 10)
		kit.ball(Vector3(3.9, 3.9, 3.7), WHITE, Vector3(s * 2.7, 4.6, -2.3), Vector3.ZERO, 16)


static func crab_eyes(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		Models._eye(kit, Vector3(s * 2.6, 4.7, -3.55), 2.1, true)


static func crab_eyes_shut(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		kit.ball(Vector3(4.1, 4.1, 3.9), CORAL, Vector3(s * 2.7, 4.65, -2.25), Vector3.ZERO, 16)
		Moon._shut(kit, Vector3(s * 2.7, 4.5, -4.2), 2.3, s)


## An arm with its claw, from the shoulder up. `big` is the one it knocks with.
static func _claw(kit: RoundKit, big: float, s: int) -> void:
	kit.tube(RoundKit.curve([Vector3.ZERO, Vector3(s * 1.8, 0.6, -0.6), Vector3(s * 2.4, 3.0, -1.0)] as Array[Vector3], 4), 1.1, CORAL, 10)
	var hand := Vector3(s * 2.5, 3.6 + big * 1.6, -1.2)
	kit.ball(Vector3(4.6, 5.0, 3.6) * big, CORAL, hand, Vector3(0, 0, s * -10), 16)
	for tip: int in [-1, 1]:
		kit.tube(RoundKit.curve([hand + Vector3(tip * 1.1, 1.2, 0) * big, hand + Vector3(tip * 2.1, 3.0, -0.1) * big, hand + Vector3(tip * 0.7, 5.0, -0.2) * big] as Array[Vector3], 4),
				1.15 * big, CORAL_LIGHT if tip == s else CORAL, 11, 0.45)


static func crab_claw_big(kit: RoundKit) -> void:
	_claw(kit, 1.3, 1)


static func crab_claw_small(kit: RoundKit) -> void:
	_claw(kit, 0.85, -1)


## A walking leg from under the edge of the crate to the ground, toward +X.
static func crab_leg(kit: RoundKit) -> void:
	kit.tube(RoundKit.curve([Vector3(-2.4, 1.2, 0), Vector3(1.4, 2.0, 0), Vector3(3.8, -0.6, 0), Vector3(4.4, -5.4, 0)] as Array[Vector3], 5), 1.25, CORAL, 10, 0.5)
	kit.ball(Vector3(3.0, 2.8, 2.8), CORAL_LIGHT, Vector3(2.5, 1.1, 0), Vector3.ZERO, 11)
	kit.ball(Vector3(1.6, 1.8, 1.6), CORAL_DARK, Vector3(4.4, -5.2, 0), Vector3.ZERO, 9)


## One knock: the crab's are golden and the player's are teal. In meters.
static func knock_gold(kit: RoundKit) -> void:
	kit.ball(Vector3(0.17, 0.17, 0.17), GOLD, Vector3.ZERO, Vector3.ZERO, 14)


static func knock_teal(kit: RoundKit) -> void:
	kit.ball(Vector3(0.17, 0.17, 0.17), Color("#3fdccb"), Vector3.ZERO, Vector3.ZERO, 14)


## What it keeps in there.
static func spoon(kit: RoundKit) -> void:
	kit.rod(Vector3(0, 0, 0), Vector3(0, 5.0, 0), 0.35, Color("#dfe6f2"), 8)
	kit.ball(Vector3(2.4, 3.2, 1.0), Color("#dfe6f2"), Vector3(0, 6.2, 0), Vector3.ZERO, 12)
