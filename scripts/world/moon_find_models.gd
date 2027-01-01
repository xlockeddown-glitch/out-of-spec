extends RefCounted
## The day's finds on Phobos and Deimos (MoonFindField): the foil parcel on its ribbon, the dust bunny, the four kinds of
## things that only turn up there, and the two racks. Each find is about one metre across here, like those of
## DriftFindModels, with its front along +Z.

const Art: GDScript = preload("res://scripts/world/drift_find_models.gd")
const INK := Color("#2b2440")
const GOLD := Color("#f2b632")
const ORANGE := Color("#ee7a45")
const TEAL := Color("#3bb3a6")
const CREAM := Color("#fbeed3")
const ROSE := Color("#ee7f9b")
const FUR: Array[Color] = [Color("#f6e6d2"), Color("#e9d8ee"), Color("#f4d9c6"), Color("#dfe4f4")]
const FOIL: Array[Color] = [Color("#f4b62c"), Color("#f08aa6"), Color("#58c4d6"), Color("#f09042")]
const BOWS: Array[Color] = [Color("#e5533c"), Color("#fff1cf"), Color("#f7c23c"), Color("#3a7fc2")]
## From the ground to the middle of a parcel: as long as its ribbon.
const RIBBON_M: float = 1.15


static func find(parent: Node3D, kind: String) -> Node3D:
	var draws: Dictionary[String, Callable] = {"phobos_potato": phobos_potato, "wind_up_shuttle": wind_up_shuttle,
		"chocolate_coin": chocolate_coin, "mars_marble": mars_marble}
	return Art.piece(parent, "Find", draws[kind]) if kind in draws else Art.find(parent, kind)


# --- Phobos: parcels in foil ------------------------------------------------------

static func parcel(parent: Node3D, index: int) -> Node3D:
	return Art.piece(parent, "Parcel", [parcel_gold, parcel_rose, parcel_blue, parcel_orange][index % 4])


static func parcel_gold(kit: RoundKit) -> void:
	_parcel(kit, 0)


static func parcel_rose(kit: RoundKit) -> void:
	_parcel(kit, 1)


static func parcel_blue(kit: RoundKit) -> void:
	_parcel(kit, 2)


static func parcel_orange(kit: RoundKit) -> void:
	_parcel(kit, 3)


## Like a wrapped candy: a fat crinkled middle, and the foil twisted shut at both ends.
static func _parcel(kit: RoundKit, which: int) -> void:
	var tint := FOIL[which]
	var line: Array[Vector2] = [Vector2(-0.8, 0.25), Vector2(-0.67, 0.19), Vector2(-0.5, 0.075), Vector2(-0.42, 0.24), Vector2(-0.3, 0.37), Vector2(-0.14, 0.43),
		Vector2(0.02, 0.44), Vector2(0.17, 0.42), Vector2(0.31, 0.36), Vector2(0.42, 0.23), Vector2(0.5, 0.075), Vector2(0.67, 0.19), Vector2(0.8, 0.25)]
	var sides := 15
	var rows: Array[PackedVector3Array] = []
	for i: int in line.size():
		var row := PackedVector3Array()
		var wing := i < 2 or i > line.size() - 3
		for j: int in sides:
			# Folds run along the ends. The middle is dented every which way.
			var fold := (0.82 if j % 2 else 1.14) if wing else 1.0 + 0.055 * sin(i * 12.9 + j * 78.2 + which)
			var turn := (j + 0.5 * (i % 2)) * TAU / sides
			row.append(Vector3(line[i].x + (0.03 * sin(j * 5.1 + i) if wing else 0.0), cos(turn) * line[i].y * fold, sin(turn) * line[i].y * fold))
		rows.append(row)
	var shades: Array[Color] = [tint, tint.lightened(0.22), tint.darkened(0.1), tint.lightened(0.5), tint, tint.darkened(0.18), tint.lightened(0.12)]
	for i: int in rows.size() - 1:
		var tints: Array[Color] = []
		for j: int in sides:
			tints.append(shades[(i * 3 + j * 5 + (i * j) % 3) % shades.size()])
		kit.skin([rows[i], rows[i + 1]] as Array[PackedVector3Array], tints, true, RoundKit.MATTE, false, i < 2 or i > rows.size() - 4, true, true)
	var bow := BOWS[which]
	for s: int in [-1, 1]:
		kit.ring(0.11, 0.045, bow, Vector3(s * 0.5, 0, 0), Vector3(0, 0, 90), 12)
	# A ribbon round the middle, with a bow on top.
	kit.ring(0.445, 0.05, bow, Vector3(0.02, 0, 0), Vector3(0, 0, 90), 26)
	for s: int in [-1, 1]:
		kit.ring(0.13, 0.05, bow.lightened(0.1), Vector3(0.02 + s * 0.15, 0.55, 0.06), Vector3(68, 0, s * 26), 14, RoundKit.MATTE, 1.0)
		kit.tube([Vector3(0.02, 0.47, 0.08), Vector3(0.02 + s * 0.11, 0.42, 0.24), Vector3(0.02 + s * 0.17, 0.27, 0.4)] as Array[Vector3], 0.035, bow, 6)
	kit.ball(Vector3(0.14, 0.13, 0.13), bow.darkened(0.12), Vector3(0.02, 0.5, 0.06), Vector3.ZERO, 10)


## The ribbon that keeps it from floating away, and the peg in the ground.
static func tether(kit: RoundKit) -> void:
	kit.tube(RoundKit.curve([Vector3(0, 0.16, 0), Vector3(0.05, 0.36, 0.03), Vector3(-0.04, 0.58, -0.02), Vector3(0.02, RIBBON_M - 0.4, 0)] as Array[Vector3], 4), 0.022, CREAM, 6)


static func peg(kit: RoundKit) -> void:
	kit.ball(Vector3(0.36, 0.12, 0.36), Color("#6d6478"), Vector3(0, 0.03, 0), Vector3.ZERO, 12)
	kit.can(0.07, 0.09, 0.2, ORANGE, Vector3(0, 0.05, 0), Vector3.ZERO, 12)
	kit.ball(Vector3(0.24, 0.12, 0.24), ORANGE.lightened(0.15), Vector3(0, 0.24, 0), Vector3.ZERO, 12)


## Bits of foil fly off in all directions, turning over as they go.
static func scraps(parent: Node3D, at: Vector3, which: int) -> void:
	var calm := GameSettings.reduced_effects()
	for i: int in 16:
		var turn := i * TAU / 8.0 + (0.4 if i > 7 else 0.0)
		var way := Vector3(cos(turn), 0, sin(turn)) * (0.8 + 0.3 * (i % 3))
		var bit: MeshInstance3D = Art.piece(parent, "FoilScrap", [scrap_gold, scrap_rose, scrap_blue, scrap_orange][which % 4] if i % 3 else scrap_cream)
		# Painted after the ink, which would leave only a black line of a scrap this small.
		bit.material_override = HullabalooTown.lamp_paint()
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bit.global_position = at + way * 0.3
		bit.rotation = Vector3(i * 0.9, i * 1.7, i * 0.6)
		var tween := bit.create_tween()
		if calm:
			tween.tween_interval(0.3)
		else:
			# They sail on for a long time, as things do on a moon this small.
			tween.tween_property(bit, "global_position", at + way * 1.7 + Vector3.UP * (0.5 + 0.25 * (i % 4)), 1.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			tween.parallel().tween_property(bit, "rotation", bit.rotation + Vector3(6, 4, 5), 1.3)
			tween.parallel().tween_property(bit, "scale", Vector3.ONE * 0.03, 0.45).set_delay(0.85)
		tween.tween_callback(bit.queue_free)


static func scrap_gold(kit: RoundKit) -> void:
	_scrap(kit, FOIL[0])


static func scrap_rose(kit: RoundKit) -> void:
	_scrap(kit, FOIL[1])


static func scrap_blue(kit: RoundKit) -> void:
	_scrap(kit, FOIL[2])


static func scrap_orange(kit: RoundKit) -> void:
	_scrap(kit, FOIL[3])


static func scrap_cream(kit: RoundKit) -> void:
	_scrap(kit, CREAM)


static func _scrap(kit: RoundKit, tint: Color) -> void:
	kit.box(Vector3(0.17, 0.03, 0.13), tint, Vector3(-0.05, 0, 0), Vector3(0, 0, 24), 0.03, 0.012)
	kit.box(Vector3(0.13, 0.03, 0.13), tint.lightened(0.4), Vector3(0.07, 0, 0), Vector3(0, 0, -24), 0.03, 0.012)


# --- Deimos: dust bunnies ---------------------------------------------------------

static func bunny(parent: Node3D, index: int) -> Node3D:
	return Art.piece(parent, "DustBunny", [bunny_cream, bunny_lilac, bunny_peach, bunny_blue][index % 4])


static func bunny_cream(kit: RoundKit) -> void:
	_bunny(kit, FUR[0], 1)


static func bunny_lilac(kit: RoundKit) -> void:
	_bunny(kit, FUR[1], -1)


static func bunny_peach(kit: RoundKit) -> void:
	_bunny(kit, FUR[2], 0)


static func bunny_blue(kit: RoundKit) -> void:
	_bunny(kit, FUR[3], 1)


## A ball of fluff with two ears, standing on the ground. `flop` is the side of the ear that hangs down.
static func _bunny(kit: RoundKit, fur: Color, flop: int) -> void:
	var heart := Vector3(0, 0.42, 0)
	kit.ball(Vector3(0.86, 0.78, 0.82), fur, heart, Vector3.ZERO, 18)
	# Tufts all over, smaller toward the face so that it stays clear.
	for i: int in 46:
		var high := 1.0 - 2.0 * (i + 0.5) / 46.0
		var turn := i * 2.39996
		var way := Vector3(cos(turn) * sqrt(1.0 - high * high), high, sin(turn) * sqrt(1.0 - high * high))
		if way.dot(Vector3(0, 0.12, 1).normalized()) > 0.72 or way.y < -0.75:
			continue
		var tint: Color = [fur, fur.lightened(0.3), fur.darkened(0.07)][i % 3]
		kit.ball(Vector3(0.27, 0.27, 0.27) * (1.0 - 0.12 * (i % 3)), tint.darkened(0.1 * maxf(-way.y, 0.0)), heart + way * Vector3(0.37, 0.33, 0.35), Vector3.ZERO, 9)
	kit.ball(Vector3.ONE * 0.3, fur.lightened(0.45), heart + Vector3(0, -0.12, -0.44), Vector3.ZERO, 12)
	for s: int in [-1, 1]:
		var path: Array[Vector3] = [Vector3(s * 0.15, 0.72, 0), Vector3(s * 0.2, 0.98, -0.01), Vector3(s * 0.25, 1.2, -0.03)]
		if s == flop:
			path = [Vector3(s * 0.15, 0.72, 0), Vector3(s * 0.24, 0.98, 0), Vector3(s * 0.42, 1.03, 0.04), Vector3(s * 0.56, 0.86, 0.08)]
		var along := RoundKit.curve(path, 4)
		for i: int in along.size():
			var t := float(i) / (along.size() - 1)
			var fat := 0.1 + 0.085 * sin(PI * (0.25 + 0.6 * t))
			kit.ball(Vector3(fat * 1.5, fat * 1.5, fat), fur.lightened(0.12), along[i], Vector3.ZERO, 10)
			if i > 1 and i < along.size() - 1:
				kit.ball(Vector3(fat * 0.8, fat * 0.95, 0.05), ROSE.lightened(0.35), along[i] + Vector3(0, 0, fat * 0.48), Vector3.ZERO, 8)
		# Two dark pebbles that stuck to the fluff, and two paws.
		kit.ball(Vector3(0.105, 0.135, 0.06), INK, heart + Vector3(s * 0.155, 0.07, 0.4), Vector3(0, s * 18, 0), 12)
		kit.ball(Vector3(0.04, 0.045, 0.03), Color.WHITE, heart + Vector3(s * 0.155 - 0.02, 0.105, 0.432), Vector3.ZERO, 7)
		kit.ball(Vector3(0.11, 0.06, 0.04), ROSE.lightened(0.25), heart + Vector3(s * 0.26, -0.04, 0.35), Vector3(0, s * 36, 0), 9)
		kit.ball(Vector3(0.2, 0.13, 0.26), fur.lightened(0.3), Vector3(s * 0.19, 0.07, 0.34), Vector3.ZERO, 10)
	kit.ball(Vector3(0.08, 0.055, 0.05), ROSE, heart + Vector3(0, 0.0, 0.425), Vector3.ZERO, 9)


# --- What only turns up here ------------------------------------------------------

static func phobos_potato(kit: RoundKit) -> void:
	var skin := Color("#c98f58")
	kit.ball(Vector3(0.98, 0.72, 0.7), skin, Vector3(0.02, 0, 0), Vector3(0, 0, 10), 20)
	kit.ball(Vector3(0.56, 0.6, 0.58), skin.lightened(0.05), Vector3(-0.24, -0.07, 0.02), Vector3.ZERO, 16)
	# The big crater, and the long scratches that run away from it.
	kit.ring(0.155, 0.06, skin.lightened(0.16), Vector3(-0.27, 0.02, 0.3), Vector3(78, -26, 0), 18)
	kit.ball(Vector3(0.3, 0.3, 0.07), skin.darkened(0.34), Vector3(-0.27, 0.02, 0.292), Vector3(0, -26, 0), 14)
	for i: int in 4:
		var y := 0.17 - i * 0.1
		kit.tube(RoundKit.curve([Vector3(-0.07, y * 0.7, 0.338), Vector3(0.14, y, 0.345 - 0.18 * y * y), Vector3(0.33, y * 0.9 + 0.03, 0.262 - 0.3 * y * y)] as Array[Vector3], 4), 0.016, skin.darkened(0.25), 5)
	for dent: Vector4 in [Vector4(0.05, 0.29, 0.19, 0.11), Vector4(0.3, 0.19, 0.22, 0.085), Vector4(-0.1, -0.27, 0.22, 0.1), Vector4(0.25, -0.2, 0.235, 0.09)]:
		kit.ball(Vector3(dent.w, dent.w * 0.8, 0.05), skin.darkened(0.3), Vector3(dent.x, dent.y, dent.z), Vector3(-70 * dent.y, 50 * dent.x, 0), 10)
	# It's a potato: it has started to sprout.
	kit.tube([Vector3(0.2, 0.33, 0), Vector3(0.23, 0.43, 0.01), Vector3(0.21, 0.5, 0.02)] as Array[Vector3], 0.03, Color("#a9cf6a"), 7)
	kit.leaf(0.2, 0.12, Color("#6fb84f"), Vector3(0.21, 0.49, 0.02), Vector3(30, 20, -50))
	kit.leaf(0.17, 0.1, Color("#8fce62"), Vector3(0.21, 0.49, 0.02), Vector3(30, -10, 48))


static func wind_up_shuttle(kit: RoundKit) -> void:
	# It flies to the right, nose up a little.
	kit.frame = RoundKit.pose(Vector3(0, -0.04, 0), Vector3(0, 0, 10))
	kit.lathe([Vector2(0, -0.43), Vector2(0.15, -0.42), Vector2(0.2, -0.3), Vector2(0.235, -0.08), Vector2(0.23, 0.12), Vector2(0.185, 0.29), Vector2(0.1, 0.41), Vector2(0, 0.45)] as Array[Vector2],
			[ORANGE.darkened(0.15), ORANGE, CREAM, CREAM, CREAM, TEAL, TEAL.lightened(0.1)] as Array[Color], Vector3.ZERO, Vector3(0, 0, -90), 20)
	for s: int in [-1, 1]:
		kit.box(Vector3(0.34, 0.06, 0.34), ORANGE, Vector3(-0.1, -0.1, s * 0.3), Vector3(s * 10, s * 24, 0), 0.1, 0.03)
	kit.box(Vector3(0.24, 0.3, 0.06), ORANGE, Vector3(-0.34, 0.26, 0), Vector3(0, 0, 24), 0.08, 0.03)
	for x: float in [-0.12, 0.06]:
		kit.ball(Vector3(0.13, 0.13, 0.06), INK.lightened(0.15), Vector3(x, 0.05, 0.215), Vector3.ZERO, 12)
		kit.ball(Vector3(0.04, 0.04, 0.03), Color.WHITE, Vector3(x - 0.02, 0.075, 0.245), Vector3.ZERO, 7)
	kit.ball(Vector3(0.17, 0.13, 0.28), Color("#a9e4ee"), Vector3(0.24, 0.13, 0), Vector3(0, 0, -28), 12)
	# The key.
	kit.rod(Vector3(-0.02, 0.2, 0), Vector3(-0.02, 0.36, 0), 0.03, GOLD.darkened(0.15))
	for s: int in [-1, 1]:
		kit.ring(0.085, 0.045, GOLD, Vector3(-0.02 + s * 0.1, 0.44, 0), Vector3(90, 0, 0), 16)
	kit.ball(Vector3.ONE * 0.08, GOLD, Vector3(-0.02, 0.42, 0), Vector3.ZERO, 9)
	kit.frame = Transform3D.IDENTITY


static func chocolate_coin(kit: RoundKit) -> void:
	var brown := Color("#7a4526")
	kit.frame = RoundKit.pose(Vector3.ZERO, Vector3(0, 0, -14))
	kit.can(0.39, 0.39, 0.13, brown, Vector3(0, 0, -0.065), Vector3(90, 0, 0), 30, 0.03)
	# The gold paper goes most of the way round. It's peeled off at the upper right.
	var line: Array[Vector2] = [Vector2(0.0, 0.082), Vector2(0.33, 0.082), Vector2(0.345, 0.11), Vector2(0.4, 0.11), Vector2(0.43, 0.06), Vector2(0.43, -0.06), Vector2(0.39, -0.1), Vector2(0.0, -0.1)]
	var rows: Array[PackedVector3Array] = []
	for p: Vector2 in line:
		var row := PackedVector3Array()
		for j: int in 27:
			var turn := deg_to_rad(88.0 + 282.0 * j / 26.0)
			row.append(Vector3(cos(turn) * p.x, sin(turn) * p.x, p.y))
		rows.append(row)
	kit.skin(rows, [GOLD, GOLD.darkened(0.14), GOLD.lightened(0.25), GOLD.lightened(0.12), GOLD.darkened(0.1), GOLD.darkened(0.2), GOLD.darkened(0.25)] as Array[Color], false, RoundKit.MATTE, false, true)
	for turn: float in [88.0, 10.0]:
		var way := Vector3(cos(deg_to_rad(turn)), sin(deg_to_rad(turn)), 0)
		kit.tube([way * 0.04 + Vector3(0, 0, 0.1), way * 0.24 + Vector3(0.01, 0.01, 0.125), way * 0.45 + Vector3(0, 0, 0.1)] as Array[Vector3], 0.035, GOLD.lightened(0.35), 8)
	# A planet with a ring is stamped on it.
	kit.ball(Vector3(0.25, 0.25, 0.07), GOLD.lightened(0.3), Vector3(-0.09, -0.08, 0.085), Vector3.ZERO, 16)
	kit.ring(0.185, 0.035, GOLD.darkened(0.24), Vector3(-0.09, -0.08, 0.115), Vector3(66, 0, 18), 22)
	for dot: Vector3 in [Vector3(-0.24, 0.13, 0.09), Vector3(0.14, -0.24, 0.09), Vector3(-0.27, -0.24, 0.09)]:
		kit.ball(Vector3(0.05, 0.05, 0.03), GOLD.lightened(0.45), dot, Vector3.ZERO, 7)
	kit.ball(Vector3(0.05, 0.15, 0.03), brown.lightened(0.3), Vector3(0.2, 0.22, 0.066), Vector3(0, 0, 44), 8)
	kit.frame = Transform3D.IDENTITY


static func mars_marble(kit: RoundKit) -> void:
	var red := Color("#d9532f")
	kit.ball(Vector3.ONE * 0.84, red, Vector3.ZERO, Vector3.ZERO, 26)
	var bands: Array[Color] = [Color("#f59a4c"), Color("#9f3322"), Color("#ffc983"), Color("#f07a3a"), Color("#b8402a")]
	for i: int in bands.size():
		var low := -0.62 + i * 0.27
		var path: Array[Vector3] = []
		for j: int in 25:
			var turn := j * TAU / 24.0
			var high := clampf(low + 0.17 * sin(turn * 2.0 + i * 1.3) + 0.06 * sin(turn * 3.0 + i), -0.95, 0.95)
			var wide := sqrt(1.0 - high * high)
			path.append(Vector3(cos(turn) * wide, high, sin(turn) * wide) * (0.395 - 0.004 * (i % 2)))
		kit.tube(path, [0.05, 0.04, 0.036, 0.055, 0.04][i], bands[i], 8)
	kit.ball(Vector3(0.34, 0.12, 0.34), Color("#fff6ea"), Vector3(0, 0.385, 0), Vector3.ZERO, 14)
	kit.ball(Vector3(0.15, 0.2, 0.05), Color.WHITE, Vector3(-0.19, 0.17, 0.338), Vector3(-24, -29, 28), 10)
	kit.ball(Vector3(0.06, 0.06, 0.04), Color.WHITE, Vector3(-0.27, 0.0, 0.322), Vector3(0, -40, 0), 8)


# --- The racks --------------------------------------------------------------------

static func parcel_rack(kit: RoundKit) -> void:
	Art.stand(kit, TEAL.darkened(0.08), ORANGE, 3)
	kit.frame = RoundKit.pose(Vector3(0, 2.33, 0.06), Vector3(0, 12, 0)) * Transform3D(Basis.from_scale(Vector3.ONE * 0.66))
	_parcel(kit, 0)
	kit.frame = Transform3D.IDENTITY


static func bunny_rack(kit: RoundKit) -> void:
	Art.stand(kit, Color("#8a77c4"), Color("#f2c14e"), 3)
	kit.frame = RoundKit.pose(Vector3(0, 2.0, 0.04)) * Transform3D(Basis.from_scale(Vector3.ONE * 0.62))
	_bunny(kit, FUR[0], 1)
	kit.frame = Transform3D.IDENTITY
