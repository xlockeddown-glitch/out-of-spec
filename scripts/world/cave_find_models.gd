extends RefCounted
## What lies about in the far caves (CaveFindsView): the rock bubble, the loose slab, the ash pile and the snow mound,
## and what is in them. A cover stands on the floor. A find is about one metre across here, around its own middle, with
## its front along +Z, like those of DriftFindModels, which lends a few. Cute and rounded.

const Drift: GDScript = preload("res://scripts/world/drift_find_models.gd")
const Ice: GDScript = preload("res://scripts/world/ice_bubble_models.gd")
const INK := Drift.INK
const CRUST := Color("#b87a86")
const GLOW := Color("#ff9a3e")
const SLAB := Color("#e08a55")
const ASH := Color("#cfc9dd")
const SNOW := Color("#f4fbff")
const ICE := Color("#8ccff2")

const LENT: Dictionary[String, GDScript] = {"sooty_stone": Drift, "glass_drop": Drift, "gray_stone": Drift, "iron_lump": Drift,
	"striped_stone": Ice, "purple_quartz": Ice, "blue_ice_ball": Ice, "ice_star": Ice,
	"sea_pebble": Ice, "green_crystal": Drift, "salt_cubes": Ice, "dirty_snowball": Drift, "strawberry": Ice, "pea_pod": Ice}


static func piece(parent: Node3D, node_name: String, draw: Callable, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return RoundKit.node(parent, node_name, "cave_find_%s" % draw.get_method(), draw, at)


static func find(parent: Node3D, kind: String) -> Node3D:
	if LENT.has(kind):
		return LENT[kind].find(parent, kind)
	var draws: Dictionary[String, Callable] = {"bun_stone": bun_stone, "stone_egg": stone_egg, "glass_cat": glass_cat,
		"swirl_stone": swirl_stone, "fish_stone": fish_stone, "toy_rover": toy_rover, "cloud_stone": cloud_stone, "teacup": teacup,
		"brass_whistle": brass_whistle, "ice_heart": ice_heart, "cocoa_mug": cocoa_mug, "ice_mouse": ice_mouse,
		"tub_stopper": tub_stopper, "pump_frog": pump_frog, "egg_beanie": egg_beanie, "sleet_snail": sleet_snail}
	return piece(parent, "Find", draws[kind])


# --- What they are hidden in --------------------------------------------------------

## An upside-down bucket. Its bottom is on top, closed, and the handle has dropped to the floor around the rim.
static func bucket(kit: RoundKit) -> void:
	var enamel := Color("#f8bd60")
	var rim := Color("#317c91")
	kit.lathe([Vector2(0.53, 0), Vector2(0.53, 0.05), Vector2(0.39, 0.7), Vector2(0.37, 0.75), Vector2(0.33, 0.76),
			Vector2(0.31, 0.74), Vector2(0, 0.75)] as Array[Vector2],
			[enamel.darkened(0.12), enamel, enamel, enamel.lightened(0.3), enamel.lightened(0.3), enamel.darkened(0.08), enamel.lightened(0.08)] as Array[Color],
			Vector3.ZERO, Vector3.ZERO, 24)
	kit.ring(0.52, 0.065, rim, Vector3.UP * 0.05)
	kit.ring(0.47, 0.03, enamel.darkened(0.16), Vector3.UP * 0.32)
	# Three water drops are painted on the side, so one shows from every side.
	for i: int in 3:
		kit.frame = RoundKit.pose(Vector3.ZERO, Vector3(0, i * 120.0, 0))
		kit.ball(Vector3(0.2, 0.2, 0.06), rim, Vector3(0, 0.46, 0.43), Vector3(-12, 0, 0))
		kit.can(0.085, 0.012, 0.15, rim, Vector3(0, 0.5, 0.415), Vector3(-12, 0, 0))
	kit.frame = Transform3D.IDENTITY
	var wire: Array[Vector3] = []
	for i: int in 17:
		var a := PI * i / 16.0
		wire.append(Vector3(cos(a) * 0.57, 0.12 - 0.07 * sin(a), sin(a) * 0.72))
	kit.tube(wire, 0.034, INK)
	kit.rod(Vector3(-0.17, 0.06, 0.72), Vector3(0.17, 0.06, 0.72), 0.06, CRUST)
	for s: int in [-1, 1]:
		kit.ball(Vector3(0.12, 0.17, 0.17), rim.darkened(0.2), Vector3(s * 0.53, 0.13, 0))


## A round copper window tilted toward the camera in a heap of snow. The prize sits between the blue back and the frost.
static func ice_rim(kit: RoundKit) -> void:
	kit.ball(Vector3(1.3, 0.4, 0.94), SNOW, Vector3(0, 0.07, 0), Vector3.ZERO, 16)
	kit.ball(Vector3(0.5, 0.34, 0.5), SNOW, Vector3(-0.48, 0.1, 0.16))
	kit.ball(Vector3(0.4, 0.26, 0.42), SNOW, Vector3(0.52, 0.08, 0.2))
	kit.frame = RoundKit.pose(Vector3.UP * 0.53, Vector3(-32, 0, 0))
	kit.ball(Vector3(1.12, 1.12, 0.42), Color("#34679e"), Vector3(0, 0, -0.37), Vector3.ZERO, 22)
	kit.ring(0.5, 0.15, SLAB, Vector3.ZERO, Vector3(90, 0, 0), 26)
	kit.ring(0.45, 0.04, SLAB.darkened(0.35), Vector3(0, 0, 0.07), Vector3(90, 0, 0), 26)
	# The hinge on one side and the latch on the other.
	kit.rod(Vector3(-0.6, -0.13, 0.03), Vector3(-0.6, 0.13, 0.03), 0.06, SLAB.darkened(0.3))
	kit.ball(Vector3(0.17, 0.12, 0.14), SLAB.darkened(0.3), Vector3(0.58, 0, 0.06))
	# A drift of snow lies along the top, thickest in the middle.
	for i: int in 7:
		var a := PI * (0.5 + 0.1 * (i - 3))
		var thick := 1.0 - 0.13 * absi(i - 3)
		kit.ball(Vector3(0.28, 0.19, 0.27) * thick, SNOW, Vector3(cos(a) * 0.55, sin(a) * 0.55, 0.02), Vector3(0, 0, rad_to_deg(a) - 90.0))


## The frosted glass, rubbed clear in the middle. Ferns of ice grow in from the edge.
static func pane_frost(kit: RoundKit, cleared: float) -> void:
	var hole := cleared * 0.46
	var glass := ICE.lightened(0.22)
	kit.lathe([Vector2(0.46, 0), Vector2(0.43, 0.025), Vector2(maxf(hole, 0.22), 0.032), Vector2(hole, 0.04)] as Array[Vector2],
			[SNOW, glass.lightened(0.3), glass, glass.darkened(0.06)] as Array[Color], Vector3.ZERO, Vector3(90, 0, 0), 28)
	for i: int in 7:
		var a := i * TAU / 7.0 + 0.3
		var inward := -Vector3(cos(a), sin(a), 0)
		var side := Vector3(-inward.y, inward.x, 0)
		var root := -inward * 0.43 + Vector3.BACK * 0.035
		var far := minf(0.34 if i % 2 == 0 else 0.24, 0.41 - hole)
		if far < 0.06:
			continue
		# A stem that bends, with shorter twigs toward its tip.
		kit.tube([root, root + inward * far * 0.5 + side * 0.03, root + inward * far + side * 0.085] as Array[Vector3], 0.034, SNOW, 6, 0.3)
		for twig: int in 3:
			var at := root + inward * far * (0.2 + 0.25 * twig) + side * 0.02 * (twig + 1)
			for s: int in [-1, 1]:
				kit.tube([at, at + (inward * 0.6 + side * s).normalized() * far * (0.36 - 0.08 * twig)] as Array[Vector3], 0.025, SNOW, 5, 0.3)


static func wiping_mitt(kit: RoundKit) -> void:
	var wool := Color("#3f9c88")
	kit.ball(Vector3(0.2, 0.26, 0.12), wool, Vector3.ZERO)
	kit.ball(Vector3(0.1, 0.14, 0.1), wool, Vector3(-0.095, 0, 0), Vector3(0, 0, 30))
	kit.ball(Vector3(0.21, 0.085, 0.14), SNOW, Vector3(0, -0.1, 0))


## The ring of cooled lava around a bubble.
static func bubble_rim(kit: RoundKit) -> void:
	kit.ring(0.5, 0.1, CRUST.darkened(0.22), Vector3(0, 0.05, 0), Vector3.ZERO, 22, RoundKit.MATTE, 0.8)
	for i: int in 7:
		var turn := i * TAU / 7.0 + 0.3
		kit.ball(Vector3(0.24, 0.16, 0.2) * (0.8 + 0.12 * (i % 3)), CRUST.darkened(0.1 + 0.05 * (i % 2)), Vector3(sin(turn) * 0.58, 0.06, cos(turn) * 0.58), Vector3(0, i * 50, 0), 10)


static func bubble(kit: RoundKit) -> void:
	kit.ball(Vector3(1.0, 1.02, 1.0), CRUST, Vector3(0, 0.06, 0), Vector3.ZERO, 22)
	# Lighter plates with warm cracks between them.
	for spot: Array in [[Vector3(0.2, 0.9, 0.3), Vector2(0.5, 0.42), 10], [Vector3(-0.7, 0.6, 0.5), Vector2(0.4, 0.36), 50], [Vector3(0.9, 0.45, 0.1), Vector2(0.36, 0.34), -20],
			[Vector3(0.3, 0.35, 1.0), Vector2(0.4, 0.3), 20], [Vector3(-0.5, 0.75, -0.6), Vector2(0.4, 0.34), 0], [Vector3(0.6, 0.5, -0.8), Vector2(0.38, 0.32), 0]]:
		kit.on_ball(0.505, spot[0].normalized(), spot[1], CRUST.lightened(0.16), Vector3(0, 0.06, 0), spot[2], true, 0.014)


static func bubble_cracks(kit: RoundKit) -> void:
	for crack: Array in [[Vector3(-0.15, 0.8, 0.62), 0.34, 30.0], [Vector3(0.62, 0.66, 0.42), 0.3, -40.0], [Vector3(-0.2, 0.3, 0.93), 0.24, 80.0], [Vector3(0.93, 0.18, 0.5), 0.22, 10.0]]:
		for s: int in 3:
			kit.on_ball(0.512, crack[0].normalized(), Vector2(crack[1], 0.055), GLOW, Vector3(0, 0.06, 0), deg_to_rad(crack[2] + s * 62.0), true, 0.02, RoundKit.GLOW)


static func slab_bed(kit: RoundKit) -> void:
	for stone: Array in [[Vector3(-0.42, 0.08, 0.2), 0.3], [Vector3(0.44, 0.07, 0.16), 0.26], [Vector3(0.1, 0.05, 0.36), 0.2], [Vector3(-0.2, 0.06, -0.3), 0.26], [Vector3(0.3, 0.06, -0.28), 0.24]]:
		kit.ball(Vector3(1.0, 0.66, 0.85) * stone[1], SLAB.darkened(0.22 + stone[0].x * 0.1), stone[0], Vector3(0, stone[0].x * 200, 0), 11)


## The slab stands on its lower edge, which is where it turns.
static func slab(kit: RoundKit) -> void:
	kit.box(Vector3(0.96, 0.86, 0.24), SLAB, Vector3(0, 0.42, 0), Vector3.ZERO, 0.11, 0.1)
	kit.ball(Vector3(0.8, 0.34, 0.235), SLAB.lightened(0.08), Vector3(-0.04, 0.82, 0), Vector3(0, 0, 4), 14)
	for band: Array in [[0.24, 0.9, 0.16], [0.47, 0.92, 0.3], [0.68, 0.86, 0.16]]:
		kit.box(Vector3(band[1], 0.085, 0.262), SLAB.lightened(band[2]), Vector3(0, band[0], 0), Vector3(0, 0, 2.0), 0.1, 0.03)


static func ash_pile(kit: RoundKit) -> void:
	_pile(kit, ASH, 0.5)
	for i: int in 9:
		var turn := i * 2.4
		kit.ball(Vector3(0.1, 0.07, 0.1), ASH.darkened(0.24 if i % 2 else 0.1), Vector3(sin(turn) * (0.2 + i * 0.045), 0.44 - i * 0.045, cos(turn) * (0.2 + i * 0.045)), Vector3.ZERO, 8)


static func snow_mound(kit: RoundKit) -> void:
	_pile(kit, SNOW, 0.46)
	for i: int in 4:
		var turn := i * 1.7 + 0.5
		kit.ball(Vector3(0.2, 0.15, 0.2), Color("#d9eefb"), Vector3(sin(turn) * 0.56, 0.06, cos(turn) * 0.56), Vector3.ZERO, 10)


static func _pile(kit: RoundKit, tint: Color, high: float) -> void:
	kit.ball(Vector3(1.24, high * 0.86, 1.14), tint.darkened(0.07), Vector3(0, 0.03, 0), Vector3.ZERO, 20)
	kit.ball(Vector3(0.9, high * 1.3, 0.84), tint, Vector3(-0.07, 0.09, 0.02), Vector3(0, 30, 0), 18)
	kit.ball(Vector3(0.56, high * 0.9, 0.52), tint.lightened(0.1), Vector3(0.24, 0.1, 0.2), Vector3(0, 60, 0), 14)


## One puff of a cover that gives way, in the colour of what it is made of.
static func bit(kit: RoundKit, tint: Color) -> void:
	kit.ball(Vector3(0.3, 0.26, 0.28), tint, Vector3.ZERO, Vector3.ZERO, 11)
	kit.ball(Vector3(0.2, 0.18, 0.2), tint.lightened(0.14), Vector3(0.1, 0.08, 0.04), Vector3.ZERO, 9)


static func puff(parent: Node3D, at: Vector3, tint: Color, many: int = 7) -> void:
	var calm := GameSettings.reduced_effects()
	for i: int in many:
		var way := Vector3(cos(i * TAU / many), 0.4 + 0.3 * (i % 2), sin(i * TAU / many))
		var cloud := RoundKit.node(parent, "Puff", "cave_find_bit_" + tint.to_html(false), bit.bind(tint), at + way * 0.25)
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tween := cloud.create_tween()
		if calm:
			tween.tween_interval(0.3)
		else:
			tween.tween_property(cloud, "position", at + way * (0.66 + 0.1 * (i % 3)), 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			tween.parallel().tween_property(cloud, "scale", Vector3.ONE * 0.02, 0.5)
		tween.tween_callback(cloud.queue_free)


# --- What is in them ------------------------------------------------------------------

static func tub_stopper(kit: RoundKit) -> void:
	kit.can(0.22, 0.3, 0.3, INK, Vector3(-0.17, -0.32, 0))
	kit.ring(0.27, 0.06, Color("#db6582"), Vector3(-0.17, -0.04, 0))
	kit.ring(0.1, 0.038, GLOW, Vector3(-0.17, 0.04, 0), Vector3(90, 0, 0))
	for i: int in 6:
		kit.ring(0.057, 0.022, GLOW, Vector3(-0.17 + 0.095 * i, 0.18 + 0.15 * sin(i * PI / 5.0), 0), Vector3(90 - 60 * (i % 2), 0, 0), 10)
	kit.ball(Vector3(0.4, 0.44, 0.42), Color("#82869e"), Vector3(0.29, -0.07, 0))


static func pump_frog(kit: RoundKit) -> void:
	var green := Color("#83bc57")
	kit.ball(Vector3(0.75, 0.63, 0.67), green, Vector3(0, -0.06, 0))
	kit.ball(Vector3(0.58, 0.4, 0.31), Color("#fff0bb"), Vector3(0, -0.13, 0.2))
	kit.rod(Vector3(0, 0.06, -0.2), Vector3(0, 0.32, -0.31), 0.038, GLOW)
	for s: int in [-1, 1]:
		kit.ring(0.09, 0.033, GLOW, Vector3(s * 0.09, 0.34, -0.31), Vector3(90, 0, 0))
		kit.ball(Vector3(0.33, 0.27, 0.58), green, Vector3(s * 0.32, -0.27, 0.02), Vector3(0, s * 24, 0))
		var eye := Vector3(s * 0.2, 0.19, 0.17)
		kit.ball(Vector3.ONE * 0.34, green, eye)
		kit.ball(Vector3.ONE * 0.24, SNOW, eye + Vector3.BACK * 0.085)
		kit.ball(Vector3.ONE * 0.14, INK, eye + Vector3.BACK * 0.15)
		kit.ball(Vector3.ONE * 0.048, SNOW, eye + Vector3(-0.025, 0.032, 0.21))


static func egg_beanie(kit: RoundKit) -> void:
	var wool := Color("#d7547e")
	kit.ball(Vector3(0.65, 0.84, 0.65), Color("#fff3d4"), Vector3(0, -0.1, 0), Vector3.ZERO, 20)
	kit.ball(Vector3(0.69, 0.57, 0.69), wool, Vector3(0, 0.15, 0), Vector3.ZERO, 18)
	kit.ring(0.29, 0.044, SNOW, Vector3(0, 0.28, 0))
	for i: int in 18:
		var a := i * TAU / 18.0
		kit.ball(Vector3(0.155, 0.19, 0.155), wool.lightened(0.23), Vector3(cos(a) * 0.32, 0.12, sin(a) * 0.32))
	kit.ball(Vector3.ONE * 0.22, SNOW, Vector3(0, 0.47, 0))


static func sleet_snail(kit: RoundKit) -> void:
	kit.ball(Vector3(1.0, 0.25, 0.48), SNOW, Vector3(0, -0.29, 0))
	kit.ball(Vector3(0.65, 0.65, 0.56), ICE, Vector3(-0.13, 0.02, 0))
	var curl: Array[Vector3] = []
	for i: int in 27:
		var r := 0.035 + i * 0.009
		curl.append(Vector3(-0.13 + r * cos(i * 0.4), 0.02 + r * sin(i * 0.4), 0.3 - r * 0.37))
	kit.tube(curl, 0.038, SNOW)
	kit.ball(Vector3(0.32, 0.5, 0.34), SNOW, Vector3(0.31, -0.08, 0), Vector3(0, 0, -15))
	for s: int in [-1, 1]:
		var tip := Vector3(0.38 + s * 0.1, 0.31, s * 0.1)
		kit.rod(Vector3(0.36, 0.08, 0), tip, 0.03, ICE)
		kit.ball(Vector3.ONE * 0.12, INK, tip)


static func bun_stone(kit: RoundKit) -> void:
	var crust := Color("#d79a5b")
	kit.ball(Vector3(0.92, 0.3, 0.9), crust.lightened(0.28), Vector3(0, -0.2, 0), Vector3.ZERO, 20)
	kit.ball(Vector3(0.94, 0.66, 0.92), crust, Vector3(0, -0.06, 0), Vector3.ZERO, 22)
	for s: int in [-1, 0, 1]:
		kit.tube([Vector3(-0.2, 0.2, s * 0.2 + 0.1), Vector3(0, 0.275, s * 0.2), Vector3(0.2, 0.2, s * 0.2 - 0.1)] as Array[Vector3], 0.04, crust.lightened(0.45), 8, 0.5)
	for i: int in 9:
		var way := Vector3(sin(i * 2.4) * (0.35 + 0.05 * (i % 3)), 0.75, cos(i * 2.4) * (0.4 + 0.1 * (i % 2)))
		kit.ball(Vector3(0.05, 0.03, 0.07), Color("#8f8795"), Vector3(way.x, -0.06 + 0.33 * sqrt(maxf(0.0, 1.0 - (way.x * way.x + way.z * way.z) / 0.215)), way.z), Vector3(0, i * 70, 0), 7)


static func stone_egg(kit: RoundKit) -> void:
	var shell := Color("#8a7f93")
	kit.ball(Vector3(0.72, 0.94, 0.7), shell, Vector3(0, 0, -0.02), Vector3(0, 0, 9), 22)
	# A window in the front with crystals in it.
	kit.ball(Vector3(0.5, 0.58, 0.2), Color("#f6f0ff"), Vector3(0, -0.02, 0.26), Vector3(0, 0, 9), 18)
	kit.ball(Vector3(0.42, 0.5, 0.2), Color("#6b46c9"), Vector3(0, -0.02, 0.285), Vector3(0, 0, 9), 18)
	for gem: Array in [[Vector3(-0.1, 0.09, 0.36), 0.16, 20], [Vector3(0.08, 0.06, 0.37), 0.19, -14], [Vector3(-0.03, -0.12, 0.38), 0.18, 5], [Vector3(0.1, -0.14, 0.35), 0.13, -30], [Vector3(-0.13, -0.05, 0.35), 0.12, 40]]:
		kit.lathe([Vector2(0, -0.5) * gem[1], Vector2(0.42, -0.3) * gem[1], Vector2(0.42, 0.3) * gem[1], Vector2(0, 0.75) * gem[1]] as Array[Vector2],
				[Color("#8f6bea"), Color("#b79bff"), Color("#e2d6ff")] as Array[Color], gem[0], Vector3(24, 0, gem[2]), 6, RoundKit.GLASS)


static func glass_cat(kit: RoundKit) -> void:
	var glass := Color("#46406b")
	var light := Color("#6d66a3")
	kit.ball(Vector3(0.6, 0.64, 0.54), glass, Vector3(0, -0.2, -0.04), Vector3.ZERO, 20, RoundKit.GLASS)
	kit.ball(Vector3(0.58, 0.5, 0.5), glass, Vector3(0, 0.2, 0.05), Vector3.ZERO, 20, RoundKit.GLASS)
	for s: int in [-1, 1]:
		kit.lathe([Vector2(0.13, 0), Vector2(0.1, 0.1), Vector2(0.04, 0.2), Vector2(0, 0.22)] as Array[Vector2], [glass, glass, light] as Array[Color], Vector3(s * 0.18, 0.35, 0.03), Vector3(0, 0, -s * 16), 12, RoundKit.GLASS)
		kit.ball(Vector3(0.1, 0.12, 0.05), Color("#ffe27a"), Vector3(s * 0.12, 0.23, 0.285), Vector3(0, s * 20, 0), 12)
		kit.ball(Vector3(0.04, 0.09, 0.04), INK, Vector3(s * 0.12, 0.23, 0.3), Vector3(0, s * 20, 0), 8)
		kit.ball(Vector3(0.17, 0.13, 0.22), light, Vector3(s * 0.13, -0.44, 0.2), Vector3.ZERO, 11, RoundKit.GLASS)
	kit.ball(Vector3(0.06, 0.045, 0.04), Color("#ff9fb0"), Vector3(0, 0.145, 0.305), Vector3.ZERO, 8)
	kit.tube(RoundKit.curve([Vector3(0.22, -0.42, -0.1), Vector3(0.42, -0.42, 0.06), Vector3(0.42, -0.26, 0.16), Vector3(0.36, -0.14, 0.14)] as Array[Vector3]), 0.06, light, 9, 0.7, RoundKit.GLASS)


static func swirl_stone(kit: RoundKit) -> void:
	kit.ball(Vector3(0.96, 0.9, 0.44), Color("#c9683f"), Vector3.ZERO, Vector3.ZERO, 22)
	var path: Array[Vector3] = []
	for i: int in 34:
		var turn := i * 0.42
		var wide := 0.035 + i * 0.0102
		var x := sin(turn) * wide
		var y := cos(turn) * wide
		path.append(Vector3(x, y, 0.22 * sqrt(maxf(0.05, 1.0 - x * x / 0.23 - y * y / 0.2)) + 0.004))
	kit.tube(path, 0.036, Color("#ffdcae"), 7, 0.5)


static func fish_stone(kit: RoundKit) -> void:
	var stone := Color("#efb076")
	kit.ball(Vector3(0.78, 0.54, 0.3), stone, Vector3(-0.08, 0, 0), Vector3.ZERO, 20)
	for s: int in [-1, 1]:
		kit.ball(Vector3(0.34, 0.18, 0.16), stone.darkened(0.12), Vector3(0.36, s * 0.1, 0), Vector3(0, 0, s * 40), 12)
	kit.ball(Vector3(0.26, 0.16, 0.14), stone.darkened(0.12), Vector3(-0.04, 0.27, 0), Vector3(0, 0, -12), 12)
	kit.ball(Vector3(0.18, 0.11, 0.1), stone.darkened(0.12), Vector3(-0.02, -0.04, 0.15), Vector3(0, 0, 24), 10)
	for band: float in [0.08, 0.2]:
		kit.ball(Vector3(0.05, 0.4 - band * 0.7, 0.31 - band * 0.35), stone.lightened(0.35), Vector3(band, 0, 0), Vector3.ZERO, 12)
	kit.ball(Vector3(0.12, 0.13, 0.05), Color.WHITE, Vector3(-0.28, 0.06, 0.115), Vector3(0, -20, 0), 12)
	kit.ball(Vector3(0.07, 0.08, 0.05), INK, Vector3(-0.285, 0.06, 0.13), Vector3(0, -20, 0), 10)


static func toy_rover(kit: RoundKit) -> void:
	var body := Color("#ef5b4c")
	kit.box(Vector3(0.86, 0.26, 0.5), body, Vector3(0, -0.12, 0), Vector3.ZERO, 0.12, 0.1)
	kit.box(Vector3(0.46, 0.3, 0.44), body.lightened(0.18), Vector3(-0.08, 0.1, 0), Vector3.ZERO, 0.12, 0.1)
	kit.ball(Vector3(0.36, 0.2, 0.06), Color("#a8ecff"), Vector3(-0.08, 0.12, 0.215), Vector3.ZERO, 14, RoundKit.GLASS)
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			kit.can(0.16, 0.16, 0.13, Color("#3c3f57"), Vector3(x * 0.28, -0.27, z * 0.27 - 0.065), Vector3(90, 0, 0), 16, 0.05)
			kit.ball(Vector3(0.15, 0.15, 0.06), Color("#ffe08a"), Vector3(x * 0.28, -0.27, z * 0.34), Vector3.ZERO, 12)
	kit.ball(Vector3(0.07, 0.1, 0.1), Color("#fff3b0"), Vector3(0.43, -0.1, 0.12), Vector3.ZERO, 9)
	kit.rod(Vector3(-0.22, 0.24, 0), Vector3(-0.26, 0.46, 0), 0.018, Color("#3c3f57"))
	kit.ball(Vector3.ONE * 0.09, Color("#4ecf9b"), Vector3(-0.26, 0.47, 0), Vector3.ZERO, 10)


static func cloud_stone(kit: RoundKit) -> void:
	var stone := Color("#e6ddea")
	var lumps: Array[Vector4] = [Vector4(0, 0.06, 0, 0.56), Vector4(-0.27, -0.06, 0.02, 0.42), Vector4(0.28, -0.05, 0.02, 0.44), Vector4(0.12, -0.14, 0.08, 0.38), Vector4(-0.1, -0.15, 0.08, 0.36)]
	for lump: Vector4 in lumps:
		kit.ball(Vector3(lump.w, lump.w * 0.94, lump.w * 0.84), stone, Vector3(lump.x, lump.y, lump.z), Vector3.ZERO, 18)
	for hole: Vector3 in [Vector3(-0.1, 0.17, 0.93), Vector3(0.28, 0.5, 0.8), Vector3(-0.4, 0.55, 0.7), Vector3(0.05, 0.75, 0.62)]:
		kit.on_ball(0.25, hole.normalized(), Vector2(0.075, 0.065), Color("#a99cb8"), Vector3(0, 0.06, 0), 0.0, true, 0.012)
	for hole: Array in [[Vector3(-0.3, 0.2, 0.9), 1], [Vector3(-0.7, 0.4, 0.5), 1], [Vector3(0.35, 0.2, 0.9), 2], [Vector3(0.7, 0.5, 0.5), 2]]:
		var on: Vector4 = lumps[hole[1]]
		kit.on_ball(on.w * 0.45, hole[0].normalized(), Vector2(0.07, 0.06), Color("#a99cb8"), Vector3(on.x, on.y, on.z), 0.0, true, 0.012)


static func teacup(kit: RoundKit) -> void:
	var china := Color("#fff6ea")
	kit.lathe([Vector2(0, -0.4), Vector2(0.3, -0.4), Vector2(0.48, -0.33), Vector2(0.5, -0.29), Vector2(0.3, -0.34), Vector2(0, -0.34)] as Array[Vector2],
			[Color("#5bb9d6"), china, china, china, china] as Array[Color], Vector3.ZERO, Vector3.ZERO, 24)
	kit.lathe([Vector2(0.15, -0.34), Vector2(0.18, -0.3), Vector2(0.31, -0.14), Vector2(0.36, 0.1), Vector2(0.37, 0.2), Vector2(0.33, 0.2), Vector2(0.3, 0.05), Vector2(0, 0.04)] as Array[Vector2],
			[china, china, china, Color("#5bb9d6"), china, china, Color("#e9dcc8")] as Array[Color], Vector3.ZERO, Vector3.ZERO, 24)
	kit.ring(0.13, 0.035, china, Vector3(0.41, -0.03, 0), Vector3(90, 0, 0), 16)
	# The snack sticks out at the top.
	kit.box(Vector3(0.34, 0.2, 0.14), Color("#ffb03b"), Vector3(-0.02, 0.22, 0), Vector3(0, 12, 14), 0.06, 0.05)
	for s: int in [-1, 1]:
		kit.ball(Vector3(0.12, 0.2, 0.1), Color("#ff8a3e"), Vector3(-0.02 + s * 0.2, 0.22 + s * 0.05, -s * 0.04), Vector3(0, 12, 14), 9)
	for i: int in 3:
		var turn := (i - 1) * 0.75
		kit.ball(Vector3(0.1, 0.1, 0.03), Color("#ff7f93"), Vector3(sin(turn) * 0.335, -0.08, cos(turn) * 0.335), Vector3(-12, rad_to_deg(turn), 0), 10)


static func brass_whistle(kit: RoundKit) -> void:
	var brass := Color("#f2bd45")
	kit.can(0.27, 0.27, 0.34, brass, Vector3(-0.14, -0.08, -0.17), Vector3(90, 0, 0), 24, 0.06)
	kit.ball(Vector3(0.34, 0.34, 0.06), brass.lightened(0.3), Vector3(-0.14, -0.08, 0.17), Vector3.ZERO, 18)
	kit.box(Vector3(0.56, 0.2, 0.3), brass, Vector3(0.2, 0.09, 0), Vector3.ZERO, 0.07, 0.06)
	kit.box(Vector3(0.12, 0.09, 0.24), Color("#7a4d1e"), Vector3(0.06, 0.17, 0), Vector3.ZERO, 0.03, 0.03)
	kit.ring(0.1, 0.03, Color("#d5dae8"), Vector3(-0.42, 0.06, 0), Vector3(90, 0, 0), 16)
	kit.tube(RoundKit.curve([Vector3(-0.5, 0.06, 0), Vector3(-0.56, 0.3, 0.02), Vector3(-0.34, 0.44, 0.03), Vector3(-0.16, 0.34, 0.03)] as Array[Vector3]), 0.032, Color("#e8475c"), 8)


static func ice_heart(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		kit.ball(Vector3(0.52, 0.84, 0.36), ICE, Vector3(s * 0.155, 0.02, 0), Vector3(0, 0, s * -40), 20, RoundKit.GLASS)
		kit.ball(Vector3(0.2, 0.34, 0.1), ICE.lightened(0.45), Vector3(s * 0.22, 0.14, 0.145), Vector3(0, s * 12, s * -40), 12, RoundKit.GLASS)
	kit.ball(Vector3(0.1, 0.07, 0.05), Color.WHITE, Vector3(-0.27, 0.27, 0.15), Vector3(0, 0, 40), 9)


static func cocoa_mug(kit: RoundKit) -> void:
	var mug := Color("#e8544f")
	kit.can(0.31, 0.34, 0.66, mug, Vector3(-0.06, -0.42, 0), Vector3.ZERO, 24, 0.07)
	kit.ring(0.33, 0.035, mug.lightened(0.25), Vector3(-0.06, 0.23, 0), Vector3.ZERO, 24)
	kit.ball(Vector3(0.6, 0.1, 0.6), Color("#7b4a2f"), Vector3(-0.06, 0.22, 0), Vector3.ZERO, 20)
	kit.ring(0.17, 0.05, mug, Vector3(0.33, -0.1, 0), Vector3(90, 0, 0), 18)
	for bean: Vector3 in [Vector3(-0.17, 0.29, 0.1), Vector3(0.05, 0.29, 0.06), Vector3(-0.08, 0.29, -0.12)]:
		kit.box(Vector3(0.17, 0.13, 0.17), SNOW, bean, Vector3(8, bean.x * 200, 6), 0.05, 0.05)
	# A snowflake on the front, and frost around the foot.
	for i: int in 3:
		kit.box(Vector3(0.26, 0.04, 0.03), SNOW, Vector3(-0.06, -0.1, 0.325), Vector3(0, 0, i * 60), 0.015, 0.012)
	for i: int in 8:
		var turn := i * TAU / 8.0
		kit.ball(Vector3(0.18, 0.12 + 0.05 * (i % 2), 0.16), SNOW, Vector3(-0.06 + sin(turn) * 0.28, -0.4, cos(turn) * 0.28), Vector3.ZERO, 9)


static func ice_mouse(kit: RoundKit) -> void:
	kit.ball(Vector3(0.6, 0.52, 0.68), ICE, Vector3(0, -0.18, -0.06), Vector3.ZERO, 20, RoundKit.GLASS)
	kit.ball(Vector3(0.46, 0.42, 0.44), ICE.lightened(0.12), Vector3(0, 0.1, 0.16), Vector3.ZERO, 20, RoundKit.GLASS)
	for s: int in [-1, 1]:
		kit.ball(Vector3(0.34, 0.34, 0.1), ICE, Vector3(s * 0.23, 0.31, 0.08), Vector3(0, s * 14, -s * 10), 16, RoundKit.GLASS)
		kit.ball(Vector3(0.21, 0.21, 0.08), Color("#e3f6ff"), Vector3(s * 0.235, 0.31, 0.11), Vector3(0, s * 14, -s * 10), 14)
		kit.ball(Vector3(0.07, 0.09, 0.05), INK, Vector3(s * 0.1, 0.13, 0.36), Vector3(0, s * 24, 0), 10)
		kit.ball(Vector3(0.14, 0.1, 0.18), ICE.lightened(0.3), Vector3(s * 0.13, -0.4, 0.2), Vector3.ZERO, 10, RoundKit.GLASS)
	kit.ball(Vector3(0.08, 0.065, 0.06), Color("#ff9fb0"), Vector3(0, 0.055, 0.39), Vector3.ZERO, 9)
	kit.tube(RoundKit.curve([Vector3(0, -0.34, -0.34), Vector3(0.24, -0.38, -0.44), Vector3(0.42, -0.34, -0.26), Vector3(0.48, -0.2, -0.16)] as Array[Vector3]), 0.045, ICE.lightened(0.3), 8, 0.5, RoundKit.GLASS)
