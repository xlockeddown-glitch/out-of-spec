extends RefCounted
## What floats around the outposts (DriftField): the dusty lumps, what is under the dust, and the rack for it. Each
## find is about one metre across here, around its own middle, with its front along +Z. Cute and rounded.

const Models: GDScript = preload("res://scripts/world/meeting_models.gd")
const Animals: GDScript = preload("res://scripts/world/moon_animal_models.gd")
const INK := Models.INK
const DUST := Color("#d9c8b2")
const DUST_LIGHT := Color("#eddfca")
const DUST_DARK := Color("#b7a28c")
## Turned this far, a front along +Z looks at the camera.
const FRONT_TURN: float = PI / 4.0
const SHOW_SIZE: float = 1.15
const KEPT_SIZE: float = 0.42
const KEPT_TURN: float = PI / 7.0
const BOX_WIDE: float = 0.58
const ROWS_AT: Array[float] = [1.5, 0.84]


static func piece(parent: Node3D, node_name: String, draw: Callable, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.name = node_name
	out.mesh = Models.model(draw, "drift_%s" % draw.get_method())
	out.position = at
	parent.add_child(out)
	return out


## What is under the dust of a lump of `kind`.
static func find(parent: Node3D, kind: String) -> Node3D:
	var draws: Dictionary[String, Callable] = {"gray_stone": gray_stone, "iron_lump": iron_lump, "sooty_stone": sooty_stone,
		"dirty_snowball": dirty_snowball, "green_crystal": green_crystal, "glass_drop": glass_drop, "seed_packet": seed_packet,
		"lost_glove": lost_glove, "frozen_tomato": frozen_tomato, "rubber_duck": rubber_duck,
		"whisker_rock": whisker_rock, "radish_boot": radish_boot, "eclipse_cookie": eclipse_cookie, "royal_pea": royal_pea}
	var out := piece(parent, "Find", draws[kind])
	if kind == "rubber_duck":
		Animals.bubble(out, "Helmet", 0.62, Vector3(0, 0.3, 0.1))
	return out


## The middle of box `index` of the rack: the top row from left to right, then the one below.
static func box_at(index: int, columns: int = 5) -> Vector3:
	@warning_ignore("integer_division")
	return Vector3((index % columns - (columns - 1) * 0.5) * BOX_WIDE, ROWS_AT[index / columns] - 0.02, 0.08)


## A burst of dust.
static func puff(parent: Node3D, at: Vector3) -> void:
	var calm := GameSettings.reduced_effects()
	for i: int in 7:
		var way := Vector3(cos(i * TAU / 7.0), 0.5 * sin(i * 2.4), sin(i * TAU / 7.0))
		var cloud := piece(parent, "DustPuff", dust_cloud)
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cloud.global_position = at + way * 0.3
		var tween := cloud.create_tween()
		if calm:
			tween.tween_interval(0.3)
		else:
			tween.tween_property(cloud, "global_position", at + way * (0.8 + 0.1 * (i % 3)), 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			tween.parallel().tween_property(cloud, "scale", Vector3.ONE * 0.02, 0.55)
		tween.tween_callback(cloud.queue_free)


static func dust_cloud(kit: RoundKit) -> void:
	kit.ball(Vector3(0.3, 0.27, 0.3), DUST_LIGHT, Vector3.ZERO, Vector3.ZERO, 9)


# --- The lumps -------------------------------------------------------------------

static func dust_round(kit: RoundKit) -> void:
	_lump(kit, [Vector4(0, 0, 0, 0.66), Vector4(0.2, 0.14, 0.1, 0.42), Vector4(-0.2, -0.1, 0.12, 0.4), Vector4(0.02, -0.16, -0.18, 0.42)])


static func dust_long(kit: RoundKit) -> void:
	_lump(kit, [Vector4(-0.17, 0, 0, 0.56), Vector4(0.2, 0.05, 0.02, 0.48), Vector4(0.04, 0.19, 0.06, 0.34), Vector4(0.0, -0.14, 0.14, 0.36)])


static func dust_lobes(kit: RoundKit) -> void:
	_lump(kit, [Vector4(0, 0.1, 0, 0.54), Vector4(-0.2, -0.13, 0.02, 0.44), Vector4(0.2, -0.11, 0.06, 0.46), Vector4(0, -0.06, -0.2, 0.4)])


## Soft balls run together (x, y, z, across), with a few dimples and crumbs.
static func _lump(kit: RoundKit, balls: Array[Vector4]) -> void:
	for i: int in balls.size():
		var b := balls[i]
		kit.ball(Vector3.ONE * b.w, [DUST, DUST_LIGHT, DUST, DUST_DARK][i], Vector3(b.x, b.y, b.z), Vector3(i * 20, i * 50, 0), 14)
	var most := balls[0]
	for way: Vector3 in [Vector3(-0.5, 0.6, 0.6), Vector3(0.3, -0.6, 0.75), Vector3(-0.3, 0.5, -0.8)]:
		kit.ball(Vector3(0.14, 0.14, 0.05), DUST_DARK, Vector3(most.x, most.y, most.z) + way.normalized() * most.w * 0.48,
				Vector3(-rad_to_deg(asin(way.normalized().y)), rad_to_deg(atan2(way.x, way.z)), 0), 9)
	for crumb: Vector3 in [Vector3(0.36, 0.36, -0.1), Vector3(-0.4, 0.22, 0.2), Vector3(0.1, -0.42, 0.2)]:
		kit.ball(Vector3.ONE * 0.09, DUST_LIGHT, crumb, Vector3.ZERO, 7)


# --- What is under the dust -------------------------------------------------------

static func gray_stone(kit: RoundKit) -> void:
	var gray := Color("#a9adb8")
	kit.ball(Vector3(0.86, 0.66, 0.72), gray, Vector3(0, -0.02, 0), Vector3(0, 0, 8), 16)
	kit.ball(Vector3(0.5, 0.44, 0.5), gray.lightened(0.12), Vector3(-0.2, 0.15, 0.02), Vector3.ZERO, 14)
	kit.ball(Vector3(0.44, 0.4, 0.46), gray.darkened(0.08), Vector3(0.24, -0.12, 0.08), Vector3.ZERO, 14)
	for pit: Vector3 in [Vector3(0.08, 0.06, 0.345), Vector3(-0.2, 0.17, 0.262), Vector3(0.3, -0.1, 0.3)]:
		kit.ball(Vector3(0.15, 0.13, 0.05), gray.darkened(0.3), pit, Vector3(0, pit.x * 70, 0), 10)


static func iron_lump(kit: RoundKit) -> void:
	var iron := Color("#7d8496")
	kit.ball(Vector3(0.84, 0.72, 0.7), iron, Vector3.ZERO, Vector3(0, 0, -12), 16)
	kit.ball(Vector3(0.46, 0.42, 0.5), iron.lightened(0.1), Vector3(0.22, 0.14, 0.06), Vector3.ZERO, 14)
	# The dent, with its lip.
	kit.ring(0.15, 0.03, iron.lightened(0.24), Vector3(-0.1, 0.02, 0.33), Vector3(84, -14, 0), 18)
	kit.ball(Vector3(0.28, 0.28, 0.06), iron.darkened(0.3), Vector3(-0.1, 0.02, 0.325), Vector3(-5, -14, 0), 14)
	for rust: Vector3 in [Vector3(0.26, -0.16, 0.25), Vector3(0.15, -0.24, 0.24), Vector3(-0.3, 0.22, 0.14)]:
		kit.ball(Vector3(0.17, 0.12, 0.06), Color("#c26a3e"), rust, Vector3(20, rust.x * 110, 0), 9)
	kit.ball(Vector3(0.16, 0.07, 0.05), Color("#eef3ff"), Vector3(0.24, 0.27, 0.25), Vector3(-35, 20, -20), 9)


static func sooty_stone(kit: RoundKit) -> void:
	var soot := Color("#4b4654")
	kit.ball(Vector3(0.74, 0.62, 0.64), soot, Vector3(0, 0.04, 0), Vector3.ZERO, 15)
	kit.ball(Vector3(0.46, 0.42, 0.44), soot.lightened(0.09), Vector3(-0.22, -0.06, 0.06), Vector3.ZERO, 13)
	kit.ball(Vector3(0.4, 0.36, 0.42), soot.darkened(0.15), Vector3(0.24, -0.08, 0.04), Vector3.ZERO, 13)
	for dot: Vector3 in [Vector3(-0.02, 0.1, 0.325), Vector3(0.14, 0.22, 0.24), Vector3(-0.28, 0.0, 0.262), Vector3(-0.14, 0.25, 0.2), Vector3(0.26, -0.03, 0.245)]:
		kit.ball(Vector3.ONE * 0.065, Color("#8b8496"), dot, Vector3.ZERO, 8)
	# Crumbs that came off.
	for crumb: Vector3 in [Vector3(0.44, -0.3, 0.12), Vector3(-0.38, -0.36, 0.16), Vector3(0.1, -0.38, 0.24)]:
		kit.ball(Vector3.ONE * 0.11, soot, crumb, Vector3.ZERO, 8)


static func dirty_snowball(kit: RoundKit) -> void:
	kit.ball(Vector3.ONE * 0.8, Color("#eaf6ff"), Vector3.ZERO, Vector3.ZERO, 18)
	kit.ball(Vector3(0.44, 0.4, 0.44), Color("#cfe6fa"), Vector3(0.18, -0.16, 0.12), Vector3.ZERO, 14)
	kit.ball(Vector3(0.4, 0.34, 0.4), Color.WHITE, Vector3(-0.16, 0.22, 0.1), Vector3.ZERO, 14)
	var i: int = 0
	for way: Vector3 in [Vector3(-0.1, -0.1, 1), Vector3(0.5, 0.35, 0.8), Vector3(-0.75, 0, 0.6), Vector3(0.1, 0.55, 0.85), Vector3(-0.35, -0.65, 0.7), Vector3(0.85, 0.1, 0.4)]:
		kit.ball(Vector3.ONE * (0.1 + 0.02 * (i % 3)), [Color("#8a6f5c"), Color("#a78f7b")][i % 2], way.normalized() * 0.4, Vector3.ZERO, 8)
		i += 1


static func green_crystal(kit: RoundKit) -> void:
	# Half a brown shell, full of green.
	var shell := Color("#8d6b57")
	kit.ball(Vector3(0.9, 0.56, 0.74), shell, Vector3(0, -0.2, 0), Vector3.ZERO, 16)
	kit.ball(Vector3(0.76, 0.3, 0.6), Color("#c79f7f"), Vector3(0, -0.02, 0), Vector3.ZERO, 16)
	var green := Color("#8fd24c")
	_gem(kit, Vector3(0, -0.02, 0), 0.17, 0.52, Vector3.ZERO, green)
	_gem(kit, Vector3(-0.2, -0.02, 0.06), 0.13, 0.36, Vector3(8, 0, 26), green.darkened(0.14))
	_gem(kit, Vector3(0.2, -0.02, 0.05), 0.13, 0.4, Vector3(6, 0, -24), green.lightened(0.18))
	_gem(kit, Vector3(0.04, -0.02, 0.2), 0.1, 0.26, Vector3(28, 0, -4), green.lightened(0.3))


static func _gem(kit: RoundKit, at: Vector3, wide: float, tall: float, turn: Vector3, tint: Color) -> void:
	kit.lathe([Vector2(wide * 0.8, 0), Vector2(wide, tall * 0.55), Vector2(wide * 0.16, tall), Vector2(0, tall)] as Array[Vector2],
			[tint.darkened(0.12), tint, tint.lightened(0.35)] as Array[Color], at, turn, 6)


static func glass_drop(kit: RoundKit) -> void:
	# A drop with a tail, as it flew.
	var glass := Color("#3fc0b0")
	kit.lathe([Vector2(0, -0.4), Vector2(0.17, -0.37), Vector2(0.3, -0.24), Vector2(0.33, -0.08), Vector2(0.27, 0.1), Vector2(0.15, 0.27),
			Vector2(0.07, 0.4), Vector2(0.03, 0.5), Vector2(0, 0.52)] as Array[Vector2],
			[glass.darkened(0.16), glass.darkened(0.1), glass, glass, glass.lightened(0.14), glass.lightened(0.3), glass.lightened(0.45), glass.lightened(0.5)] as Array[Color],
			Vector3.ZERO, Vector3(0, 0, -24), 20)
	kit.ball(Vector3(0.1, 0.2, 0.05), Color.WHITE, Vector3(-0.13, 0.0, 0.285), Vector3(0, -20, -24), 10)
	kit.ball(Vector3(0.06, 0.07, 0.04), Color.WHITE, Vector3(-0.12, -0.17, 0.275), Vector3.ZERO, 8)
	for bubble: Vector3 in [Vector3(0.08, -0.14, 0.3), Vector3(0.16, -0.02, 0.262), Vector3(0.02, -0.24, 0.26)]:
		kit.ball(Vector3.ONE * 0.05, glass.lightened(0.6), bubble, Vector3.ZERO, 7)


static func seed_packet(kit: RoundKit) -> void:
	var paper := Color("#fff3dc")
	kit.box(Vector3(0.62, 0.84, 0.14), paper, Vector3.ZERO, Vector3.ZERO, 0.05, 0.05)
	kit.box(Vector3(0.64, 0.17, 0.155), Color("#e8604c"), Vector3(0, 0.345, 0), Vector3.ZERO, 0.05, 0.05)
	kit.box(Vector3(0.64, 0.09, 0.15), Color("#e8604c"), Vector3(0, -0.39, 0), Vector3.ZERO, 0.04, 0.04)
	# The picture: a carrot with its leaves.
	kit.ball(Vector3(0.44, 0.48, 0.03), Color("#bfe3c8"), Vector3(0, -0.04, 0.072), Vector3.ZERO, 16)
	kit.tube([Vector3(0, 0.06, 0.1), Vector3(0, -0.06, 0.1), Vector3(0, -0.22, 0.1)] as Array[Vector3], 0.075, Color("#f58a34"), 10, 0.2)
	for s: int in [-1, 0, 1]:
		kit.tube([Vector3(0, 0.06, 0.1), Vector3(s * 0.09, 0.17 - absi(s) * 0.03, 0.1)] as Array[Vector3], 0.03, Color("#3f9f54"), 7, 0.5)


static func lost_glove(kit: RoundKit) -> void:
	var orange := Color("#f59a3a")
	var dark := Color("#d9762a")
	# The snack in it, then the cuff round it.
	kit.box(Vector3(0.2, 0.3, 0.1), Color("#57b7e8"), Vector3(0.05, -0.47, 0), Vector3(0, 0, 10), 0.03, 0.03)
	kit.box(Vector3(0.21, 0.06, 0.11), Color("#fff3dc"), Vector3(0.07, -0.56, 0), Vector3(0, 0, 10), 0.03, 0.02)
	kit.can(0.23, 0.21, 0.17, Color("#f3f6fb"), Vector3(0, -0.42, 0), Vector3.ZERO, 16, 0.05)
	kit.ring(0.215, 0.03, Color("#e8604c"), Vector3(0, -0.3, 0), Vector3.ZERO, 18)
	kit.ball(Vector3(0.52, 0.5, 0.36), orange, Vector3(0, -0.08, 0), Vector3.ZERO, 16)
	for i: int in 4:
		var x := (i - 1.5) * 0.135
		var tall: float = [0.27, 0.36, 0.34, 0.24][i]
		kit.tube([Vector3(x * 0.9, 0.02, 0), Vector3(x * 1.1, 0.1 + tall * 0.5, 0.01), Vector3(x * 1.25, 0.08 + tall, 0.05)] as Array[Vector3], 0.082, orange, 12)
		kit.ball(Vector3.ONE * 0.164, orange.lightened(0.1), Vector3(x * 1.25, 0.08 + tall, 0.05), Vector3.ZERO, 11)
	kit.tube([Vector3(0.16, -0.14, 0.04), Vector3(0.32, -0.08, 0.07), Vector3(0.4, 0.05, 0.09)] as Array[Vector3], 0.09, orange, 12)
	kit.ball(Vector3.ONE * 0.18, orange.lightened(0.1), Vector3(0.4, 0.05, 0.09), Vector3.ZERO, 11)
	kit.ball(Vector3(0.3, 0.26, 0.06), dark, Vector3(-0.01, -0.09, 0.165), Vector3.ZERO, 14)


static func frozen_tomato(kit: RoundKit) -> void:
	var red := Color("#ee4f3f")
	kit.ball(Vector3(0.82, 0.7, 0.8), red, Vector3(0, -0.04, 0), Vector3.ZERO, 20)
	for i: int in 5:
		var turn := i * TAU / 5.0 + 0.3
		var way := Vector3(sin(turn), 0, cos(turn))
		kit.tube([Vector3(0, 0.3, 0), way * 0.16 + Vector3.UP * 0.315, way * 0.29 + Vector3.UP * 0.25] as Array[Vector3], 0.05, Color("#4fae57"), 7, 0.25)
	kit.tube([Vector3(0, 0.3, 0), Vector3(0.02, 0.4, 0), Vector3(0.07, 0.46, 0)] as Array[Vector3], 0.035, Color("#3b8f47"), 7)
	# Frost on its cheeks and two icicles.
	for frost: Vector3 in [Vector3(-0.3, 0.16, 0.3), Vector3(-0.19, 0.24, 0.27), Vector3(0.28, 0.2, 0.24), Vector3(0.34, -0.1, 0.2), Vector3(0.05, 0.1, 0.39)]:
		kit.ball(Vector3(0.14, 0.1, 0.07), Color("#e9f8ff"), frost, Vector3(-25, frost.x * 120, 0), 9)
	for ice: Vector3 in [Vector3(-0.12, -0.34, 0.14), Vector3(0.14, -0.33, 0.16), Vector3(0.01, -0.35, 0.2)]:
		kit.tube([ice, ice + Vector3.DOWN * (0.17 + absf(ice.x) * 0.3)] as Array[Vector3], 0.05, Color("#bfe9ff"), 7, 0.15)


static func rubber_duck(kit: RoundKit) -> void:
	var yellow := Color("#ffd436")
	# The crystal it sits on.
	_gem(kit, Vector3(-0.1, -0.5, 0.02), 0.2, 0.24, Vector3(0, 0, 14), Color("#7fdcec"))
	_gem(kit, Vector3(0.12, -0.5, 0.06), 0.19, 0.22, Vector3(0, 0, -16), Color("#5cc3de"))
	kit.ball(Vector3(0.56, 0.4, 0.68), yellow, Vector3(0, -0.14, -0.04), Vector3.ZERO, 18)
	kit.ball(Vector3(0.24, 0.24, 0.28), yellow, Vector3(0, 0.0, -0.34), Vector3(40, 0, 0), 11)
	for s: int in [-1, 1]:
		kit.ball(Vector3(0.12, 0.24, 0.36), Color("#ffe98a"), Vector3(s * 0.26, -0.1, -0.06), Vector3(-14, 0, s * 12), 12)
	kit.ring(0.19, 0.045, Color("#f3f6fb"), Vector3(0, 0.055, 0.1), Vector3.ZERO, 18)
	kit.ball(Vector3.ONE * 0.44, yellow, Vector3(0, 0.27, 0.1), Vector3.ZERO, 18)
	for s: int in [-1, 1]:
		kit.ball(Vector3(0.075, 0.095, 0.05), INK, Vector3(s * 0.105, 0.31, 0.29), Vector3(0, s * 26, 0), 10)
		kit.ball(Vector3.ONE * 0.027, Color.WHITE, Vector3(s * 0.105 - 0.012, 0.335, 0.316), Vector3.ZERO, 6)
	kit.ball(Vector3(0.2, 0.06, 0.16), Color("#ff8a2b"), Vector3(0, 0.225, 0.33), Vector3(-8, 0, 0), 12)
	kit.ball(Vector3(0.15, 0.045, 0.12), Color("#e06d1c"), Vector3(0, 0.195, 0.315), Vector3(8, 0, 0), 11)


# --- The farm's own moon ----------------------------------------------------------

## A dent in the ground of `rock`, one of the farm's own three.
static func dent(parent: Node3D, rock: String) -> MeshInstance3D:
	var look: Dictionary = OwnMoonModel.LOOKS.get(rock, OwnMoonModel.LOOKS["snowball"])
	var out := MeshInstance3D.new()
	out.name = "Dent"
	out.mesh = RoundKit.made("drift_dent_%s" % rock, dust_dent.bind(look["ground"], look["hollow"]))
	parent.add_child(out)
	return out


static func dust_dent(kit: RoundKit, ground: Color, hollow: Color) -> void:
	# Loose dust piled around a shadowed bowl. The wide skirt has the ground's color and sinks into the slope.
	var loose := ground.lightened(0.3)
	kit.lathe([Vector2(0.92, -0.16), Vector2(0.78, 0.0), Vector2(0.64, 0.1), Vector2(0.54, 0.17), Vector2(0.45, 0.17),
			Vector2(0.37, 0.1), Vector2(0.28, 0.05), Vector2(0, 0.04)] as Array[Vector2],
			[ground.darkened(0.08), ground, ground.lightened(0.12), loose, loose, hollow, hollow.darkened(0.35), hollow.darkened(0.5)] as Array[Color],
			Vector3.ZERO, Vector3.ZERO, 26)
	for i: int in 11:
		var a := i * 2.4
		var out := 0.52 + 0.13 * (i % 3)
		kit.ball(Vector3(0.24, 0.17, 0.2) * (0.95 - 0.22 * (i % 3)), loose.lightened(0.12 * (i % 2)),
				Vector3(cos(a) * out, 0.17 - 0.055 * (i % 3), sin(a) * out), Vector3(0, i * 50, 0), 9)


static func dust_shelf(kit: RoundKit) -> void:
	stand(kit, DUST_LIGHT, Color("#7967a5"))


static func whisker_rock(kit: RoundKit) -> void:
	gray_stone(kit)
	for s: int in [-1, 1]:
		kit.ball(Vector3(0.48, 0.19, 0.2), INK, Vector3(s * 0.18, -0.01, 0.35), Vector3(0, 0, -s * 18))
		kit.tube([Vector3(s * 0.28, -0.05, 0.35), Vector3(s * 0.4, -0.08, 0.35),
				Vector3(s * 0.49, -0.01, 0.35), Vector3(s * 0.48, 0.09, 0.35)] as Array[Vector3], 0.084, INK, 9, 0.15)


static func radish_boot(kit: RoundKit) -> void:
	var plum := Color("#875795")
	kit.ball(Vector3(0.87, 0.2, 0.58), INK, Vector3(0, -0.37, 0))
	kit.ball(Vector3(0.87, 0.4, 0.57), plum, Vector3(0, -0.24, 0))
	kit.can(0.26, 0.28, 0.43, plum, Vector3(-0.15, -0.3, 0))
	kit.ring(0.26, 0.06, DUST_LIGHT, Vector3(-0.15, 0.12, 0))
	for s: int in [-1, 1]:
		var at := Vector3(-0.15 + s * 0.13, 0.23, s * 0.06)
		kit.ball(Vector3(0.32, 0.34, 0.32), Color("#ef557a"), at)
		for side: int in [-1, 1]:
			kit.leaf(0.36, 0.17, Color("#85bf56"), at + Vector3.UP * 0.12, Vector3(15, 0, side * 28))


static func eclipse_cookie(kit: RoundKit) -> void:
	var toast := Color("#d08b48")
	kit.ball(Vector3(0.93, 0.93, 0.27), toast, Vector3.ZERO, Vector3(-22, 0, 0), 22)
	kit.frame = RoundKit.pose(Vector3.ZERO, Vector3(-22, 0, 0))
	kit.ball(Vector3(0.84, 0.84, 0.18), DUST_LIGHT, Vector3(0, 0, 0.052), Vector3.ZERO, 22)
	kit.ball(Vector3(0.71, 0.71, 0.18), toast, Vector3(0.08, 0.08, 0.082), Vector3.ZERO, 22)
	for i: int in 6:
		kit.ball(Vector3.ONE * 0.09, Color("#674237"), Vector3(0.08 + cos(i * 2.4) * 0.22, 0.08 + sin(i * 2.4) * 0.22, 0.14))


static func royal_pea(kit: RoundKit) -> void:
	var gold := Color("#f8c452")
	kit.ball(Vector3.ONE * 0.44, Color("#8fc84e"), Vector3(0, -0.27, 0), Vector3.ZERO, 18)
	kit.ball(Vector3(0.1, 0.07, 0.05), Color("#d6f0a0"), Vector3(-0.09, -0.2, 0.19), Vector3(0, 0, 30))
	_gem(kit, Vector3(0, -0.06, 0), 0.25, 0.66, Vector3(0, 15, 0), Color("#67ccec"))
	kit.can(0.25, 0.3, 0.16, gold, Vector3(0, -0.13, 0), Vector3.ZERO, 18)
	kit.ring(0.255, 0.05, gold.lightened(0.25), Vector3(0, -0.11, 0))
	for i: int in 6:
		var a := i * TAU / 6.0
		var at := Vector3(sin(a) * 0.29, 0.0, cos(a) * 0.29)
		kit.can(0.1, 0.02, 0.17, gold, at)
		kit.ball(Vector3.ONE * 0.085, gold.lightened(0.25), at + Vector3.UP * 0.18)
		kit.ball(Vector3.ONE * 0.065, Color("#ef557a"), Vector3(sin(a + 0.52) * 0.29, -0.04, cos(a + 0.52) * 0.29))


# --- The rack ---------------------------------------------------------------------

static func rack(kit: RoundKit) -> void:
	stand(kit, Color("#f0b24a"), Color("#e8604c"))


## Two rows of `columns` boxes on legs under a little roof.
static func stand(kit: RoundKit, frame: Color, roof: Color, columns: int = 5) -> void:
	var inside := Color("#4d5f86")
	var board := Color("#f7e7c8")
	var half := rack_wide(columns) * 0.5
	for s: int in [-1, 1]:
		var leg := s * (half - 0.2)
		kit.rod(Vector3(leg, 0.05, 0.16), Vector3(leg, 0.55, 0.1), 0.07, frame.darkened(0.2))
		kit.rod(Vector3(leg, 0.05, -0.2), Vector3(leg, 0.55, -0.1), 0.07, frame.darkened(0.2))
		kit.ball(Vector3(0.2, 0.1, 0.56), frame.darkened(0.3), Vector3(leg, 0.06, -0.02), Vector3.ZERO, 10)
	kit.box(Vector3(half * 2.0 - 0.04, 1.44, 0.12), inside, Vector3(0, 1.17, -0.17), Vector3.ZERO, 0.04, 0.04)
	for row: float in [0.5, 1.17, 1.84]:
		kit.box(Vector3(half * 2.0, 0.085, 0.52), board if row == 1.17 else frame, Vector3(0, row, 0.03), Vector3.ZERO, 0.04, 0.035)
	for i: int in columns + 1:
		var x := (i - columns * 0.5) * BOX_WIDE
		var side := i == 0 or i == columns
		kit.box(Vector3(0.11 if side else 0.055, 1.38, 0.52 if side else 0.44), frame if side else board, Vector3(x, 1.17, 0.03 if side else 0.0), Vector3.ZERO, 0.03, 0.03)
	# A little roof with a rounded edge, and a lamp at each end.
	kit.box(Vector3(half * 2.0 + 0.24, 0.12, 0.74), roof, Vector3(0, 1.97, 0.04), Vector3.ZERO, 0.06, 0.05)
	for s: int in [-1, 1]:
		kit.ball(Vector3.ONE * 0.16, Color("#fff0a8"), Vector3(s * (half - 0.05), 2.08, 0.2), Vector3.ZERO, 12)


static func rack_wide(columns: int) -> float:
	return columns * BOX_WIDE + 0.2
