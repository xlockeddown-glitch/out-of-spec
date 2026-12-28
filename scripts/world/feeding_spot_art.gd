class_name FeedingSpotArt
extends RefCounted
## Draws lived-in feeding spots, feed heaps, animal gift bundles, and crystal find markers.
## All parts use RoundKit cached meshes and shared materials so repeated spots allocate nothing new.

const VARIANT_COUNT: int = 3

# Outer soil rims are tinted to fade into the Mars ground of the farm scenes (rock/sand tones, see the real-scene check).
const MARS_GROUND := Color(0.62, 0.36, 0.25)
const SOIL_TRAMPLED := Color("#7a442c")
const SOIL_WARM := Color("#8b5036")
const PAW_DARK := Color("#582e1c")
const PAW_RIM := Color("#93563b")

const STONE_ROOT := Color("#6a4a39")
const STONE_SIDE := Color("#8e705a")
const STONE_TOP := Color("#b89a80")
const STONE_RIM_LIGHT := Color("#c6aa90")
const STONE_BOWL := Color("#765b48")

const PEBBLE_A := Color("#9e7c62")
const PEBBLE_B := Color("#7d604e")
const PEBBLE_C := Color("#b58d6c")

const TUFT_BASE := Color("#6c5b3b")
const TUFT_MID := Color("#968851")
const TUFT_TIP := Color("#b7a163")

const GRAIN_DARK := Color("#98682a")
const GRAIN_MID := Color("#c48e3b")
const GRAIN_TOP := Color("#e0b156")
const ROOT_PLUM := Color("#8f4352")
const ROOT_CARROT := Color("#c96b38")
const ROOT_CREAM := Color("#e0c99a")
const ROOT_LEAF := Color("#60874b")
const ROOT_LEAF_TIP := Color("#7ca561")

const TWIG_DARK := Color("#4f3221")
const TWIG_MID := Color("#734c33")
const GIFT_LEAF := Color("#5d8549")
const GIFT_LEAF_LIGHT := Color("#79a45f")
const GIFT_TIE := Color("#c7aa6f")
const GIFT_PEBBLE_GLOW := Color("#efdcb8")
const GIFT_PEBBLE_WARM := Color("#e2cfa9")
const GIFT_PEBBLE_MID := Color("#c4a073")
const GIFT_PEBBLE_DEEP := Color("#8a6444")
const GIFT_PEBBLE_SPARK := Color("#f6ead0")

# Signal teal for the find crystals: shaded glassy body, darker at the root, paler towards the tips.
const FIND_TEAL_ROOT := Color("#0f8c8a")
const FIND_TEAL_LOW := Color("#17a6a2")
const FIND_TEAL_MID := Color("#33c8bd")
const FIND_TEAL_TIP := Color("#66e0d2")
const FIND_TEAL_CROWN := Color("#8ae8da")
const FIND_TEAL_SPARK := Color("#c4f7ee")


static func variant_for(group_id: String) -> int:
	match group_id:
		"scrub", "dome_hen":
			return 0
		"gulch", "dome_rabbit":
			return 1
		"plateau_rim", "dome_goat":
			return 2
	var acc: int = 0
	for i: int in group_id.length():
		acc = (acc * 31 + group_id.unicode_at(i)) & 0x7fffffff
	return acc % VARIANT_COUNT


static func build_feeding_spot(group_id: String, at: Vector3) -> Dictionary:
	var variant: int = variant_for(group_id)
	var root := Node3D.new()
	root.name = "FeedSpot_" + group_id
	root.position = at

	var dish_yaw: float = [12.0, 134.0, 256.0][variant]
	var stone := RoundKit.node(root, "Stone", "feedspot_stone_dish", _draw_stone_dish, Vector3.ZERO, Vector3(0.0, dish_yaw, 0.0))

	# Ragged trampled soil lobes radiating out from under the dish (never a circular disc).
	var soil_specs: Array = _soil_specs(variant)
	for i: int in soil_specs.size():
		var s: Dictionary = soil_specs[i]
		var lobe := RoundKit.node(stone, "Soil_%d" % i, "feedspot_soil_lobe", _draw_soil_lobe, s["at"], Vector3(0.0, s["yaw"], 0.0))
		lobe.scale = s["scale"]
		lobe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Half-sunk rim stones and loose outer pebbles within 1.12 m.
	var pebble_specs: Array = _pebble_specs(variant)
	for i: int in pebble_specs.size():
		var p: Dictionary = pebble_specs[i]
		var key: String = "feedspot_pebble_a" if (i % 2 == 0) else "feedspot_pebble_b"
		var draw_fn: Callable = _draw_pebble_a if (i % 2 == 0) else _draw_pebble_b
		var peb := RoundKit.node(stone, "Pebble_%d" % i, key, draw_fn, p["at"], p["turn"])
		peb.scale = p["scale"]

	# Dry scrub tufts tucked around the stone edge.
	var tuft_specs: Array = _tuft_specs(variant)
	for i: int in tuft_specs.size():
		var t: Dictionary = tuft_specs[i]
		var tuft := RoundKit.node(stone, "Tuft_%d" % i, "feedspot_tuft", _draw_tuft, t["at"], Vector3(0.0, t["yaw"], 0.0))
		tuft.scale = Vector3.ONE * float(t["scale"])

	# Pressed paw/claw prints leading up to the dish.
	var paw_specs: Array = _paw_specs(variant)
	for i: int in paw_specs.size():
		var pw: Dictionary = paw_specs[i]
		var paw := RoundKit.node(stone, "Paw_%d" % i, "feedspot_paw", _draw_paw, pw["at"], Vector3(0.0, pw["yaw"], 0.0))
		paw.scale = Vector3.ONE * float(pw["scale"])
		paw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Feed pile (starts hidden): generous grain & roots heap filling the bowl + spills over rim notches.
	var feed_yaw: float = dish_yaw
	var feed := RoundKit.node(root, "FeedPile", "feedspot_feed_heap", _draw_feed_heap, Vector3.ZERO, Vector3(0.0, feed_yaw, 0.0))
	feed.visible = false
	var spill_specs: Array = _spill_specs(variant)
	for i: int in spill_specs.size():
		var sp: Dictionary = spill_specs[i]
		var spill := RoundKit.node(feed, "Spill_%d" % i, "feedspot_feed_spill", _draw_feed_spill, sp["at"], Vector3(0.0, sp["yaw"], 0.0))
		spill.scale = sp["scale"]

	# Gift bundle (starts hidden): twigs, leaves, and a softly glowing shiny pebble perched on the rim.
	var gift_cfg: Dictionary = _gift_spec(variant)
	var gift := RoundKit.node(root, "GiftBundle", "feedspot_gift_bundle", _draw_gift_bundle, gift_cfg["at"], Vector3(0.0, gift_cfg["yaw"], 0.0))
	gift.visible = false

	return { "root": root, "feed": feed, "gift": gift }


static func build_find_marker(group_id: String, at: Vector3) -> Node3D:
	var variant: int = variant_for(group_id)
	var root := Node3D.new()
	root.name = "FindMarker_" + group_id
	root.position = at
	root.visible = false

	var base_yaw: float = [20.0, 145.0, 265.0][variant]
	var crystal := RoundKit.node(root, "Crystal", "feedspot_find_main", _draw_find_main, Vector3.ZERO, Vector3(0.0, base_yaw, 0.0))

	var side_specs: Array = _find_side_specs(variant)
	for i: int in side_specs.size():
		var s: Dictionary = side_specs[i]
		var shard := RoundKit.node(crystal, "Shard_%d" % i, "feedspot_find_shard", _draw_find_shard, s["at"], s["turn"])
		shard.scale = s["scale"]

	return root


static func _soil_specs(variant: int) -> Array:
	var twist: float = [0.0, 22.0, -24.0][variant]
	return [
		{ "at": Vector3(0.36, 0.0, 0.12), "yaw": 16.0 + twist, "scale": Vector3(0.98, 1.0, 0.86) },
		{ "at": Vector3(-0.34, 0.0, 0.24), "yaw": 128.0 + twist, "scale": Vector3(0.94, 0.95, 0.84) },
		{ "at": Vector3(-0.20, 0.0, -0.36), "yaw": 235.0 + twist, "scale": Vector3(0.96, 1.0, 0.82) },
		{ "at": Vector3(0.24, 0.0, -0.30), "yaw": 318.0 + twist, "scale": Vector3(0.88, 0.92, 0.86) },
	]


static func _pebble_specs(variant: int) -> Array:
	match variant:
		1:
			return [
				{ "at": Vector3(0.55, 0.008, -0.18), "turn": Vector3(6, 40, -5), "scale": Vector3(1.15, 0.95, 1.05) },
				{ "at": Vector3(-0.52, 0.008, 0.26), "turn": Vector3(-4, 155, 8), "scale": Vector3(1.05, 0.9, 0.95) },
				{ "at": Vector3(-0.18, 0.008, -0.56), "turn": Vector3(5, 220, 4), "scale": Vector3(0.95, 0.85, 1.1) },
				{ "at": Vector3(0.80, 0.0, 0.38), "turn": Vector3(0, 75, 6), "scale": Vector3(0.75, 0.72, 0.82) },
				{ "at": Vector3(-0.82, 0.0, -0.30), "turn": Vector3(4, 195, -4), "scale": Vector3(0.68, 0.65, 0.76) },
				{ "at": Vector3(0.22, 0.0, 0.88), "turn": Vector3(-5, 310, 3), "scale": Vector3(0.62, 0.6, 0.7) },
			]
		2:
			return [
				{ "at": Vector3(-0.54, 0.008, -0.22), "turn": Vector3(4, 110, -6), "scale": Vector3(1.12, 0.92, 1.08) },
				{ "at": Vector3(0.48, 0.008, 0.34), "turn": Vector3(-6, 25, 5), "scale": Vector3(1.02, 0.88, 0.98) },
				{ "at": Vector3(0.14, 0.008, -0.55), "turn": Vector3(7, 290, -3), "scale": Vector3(0.92, 0.82, 1.05) },
				{ "at": Vector3(-0.78, 0.0, 0.46), "turn": Vector3(3, 145, 5), "scale": Vector3(0.72, 0.7, 0.78) },
				{ "at": Vector3(0.84, 0.0, -0.24), "turn": Vector3(-4, 340, -5), "scale": Vector3(0.66, 0.64, 0.74) },
				{ "at": Vector3(-0.28, 0.0, -0.88), "turn": Vector3(5, 230, 4), "scale": Vector3(0.6, 0.58, 0.68) },
			]
		_:
			return [
				{ "at": Vector3(0.54, 0.008, 0.20), "turn": Vector3(5, 20, -4), "scale": Vector3(1.1, 0.95, 1.0) },
				{ "at": Vector3(-0.55, 0.008, -0.14), "turn": Vector3(-5, 130, 7), "scale": Vector3(1.08, 0.9, 1.04) },
				{ "at": Vector3(0.16, 0.008, -0.56), "turn": Vector3(6, 260, -5), "scale": Vector3(0.94, 0.84, 1.02) },
				{ "at": Vector3(0.82, 0.0, -0.32), "turn": Vector3(-3, 55, 6), "scale": Vector3(0.74, 0.7, 0.8) },
				{ "at": Vector3(-0.74, 0.0, 0.50), "turn": Vector3(4, 175, -5), "scale": Vector3(0.68, 0.65, 0.72) },
				{ "at": Vector3(-0.20, 0.0, 0.88), "turn": Vector3(-4, 295, 4), "scale": Vector3(0.6, 0.58, 0.66) },
			]


static func _tuft_specs(variant: int) -> Array:
	match variant:
		1:
			return [
				{ "at": Vector3(-0.56, 0.0, -0.36), "yaw": 35.0, "scale": 1.04 },
				{ "at": Vector3(0.60, 0.0, 0.24), "yaw": 165.0, "scale": 0.94 },
				{ "at": Vector3(-0.16, 0.0, 0.64), "yaw": 275.0, "scale": 0.86 },
			]
		2:
			return [
				{ "at": Vector3(0.54, 0.0, -0.40), "yaw": 85.0, "scale": 1.02 },
				{ "at": Vector3(-0.60, 0.0, 0.18), "yaw": 210.0, "scale": 0.95 },
				{ "at": Vector3(0.26, 0.0, 0.62), "yaw": 325.0, "scale": 0.88 },
			]
		_:
			return [
				{ "at": Vector3(-0.52, 0.0, 0.38), "yaw": 15.0, "scale": 1.04 },
				{ "at": Vector3(0.56, 0.0, -0.26), "yaw": 140.0, "scale": 0.94 },
				{ "at": Vector3(-0.22, 0.0, -0.62), "yaw": 255.0, "scale": 0.86 },
			]


static func _paw_specs(variant: int) -> Array:
	match variant:
		1:
			return [
				{ "at": Vector3(0.80, 0.005, 0.14), "yaw": 195.0, "scale": 1.02 },
				{ "at": Vector3(0.62, 0.005, 0.56), "yaw": 208.0, "scale": 0.94 },
				{ "at": Vector3(-0.46, 0.005, 0.63), "yaw": 325.0, "scale": 0.98 },
			]
		2:
			return [
				{ "at": Vector3(-0.80, 0.005, -0.23), "yaw": 15.0, "scale": 1.02 },
				{ "at": Vector3(-0.69, 0.005, -0.44), "yaw": 26.0, "scale": 0.94 },
				{ "at": Vector3(0.49, 0.005, -0.65), "yaw": 145.0, "scale": 0.98 },
			]
		_:
			return [
				{ "at": Vector3(0.48, 0.005, 0.61), "yaw": 230.0, "scale": 1.02 },
				{ "at": Vector3(0.70, 0.005, 0.47), "yaw": 244.0, "scale": 0.94 },
				{ "at": Vector3(-0.78, 0.005, -0.29), "yaw": 22.0, "scale": 0.98 },
			]


static func _spill_specs(variant: int) -> Array:
	# Hugs the two chipped rim notches at angle 0.52 rad (~30 deg) and 3.68 rad (~211 deg).
	var bump: float = [1.0, 0.95, 1.04][variant]
	return [
		{ "at": Vector3(0.39, 0.0, 0.225), "yaw": -30.0, "scale": Vector3(1.12 * bump, 1.0, 1.05) },
		{ "at": Vector3(-0.39, 0.0, -0.225), "yaw": 150.0, "scale": Vector3(0.98 * bump, 0.94, 0.94) },
	]


static func _gift_spec(variant: int) -> Dictionary:
	# Perched on the dish rim, on a different rim side for each home, so it pops whether fed or empty.
	# Chipped notches sit at (30 deg - dish yaw) and (211 deg - dish yaw) seen from above; keep clear of both.
	match variant:
		1:
			return { "at": Vector3(-0.36, 0.132, 0.30), "yaw": 140.0 }
		2:
			return { "at": Vector3(0.36, 0.132, 0.30), "yaw": 265.0 }
		_:
			return { "at": Vector3(0.38, 0.132, 0.28), "yaw": 32.0 }


static func _find_side_specs(variant: int) -> Array:
	# Foot position (crystal frame), spin about its own axis, lean in degrees, and size.
	# The lean is worked out from the position, so a shard always tips away from the main gem.
	var rows: Array
	match variant:
		1:
			rows = [
				[Vector3(0.14, -0.03, 0.07), 40.0, 20.0, Vector3(0.76, 0.74, 0.76)],
				[Vector3(-0.13, -0.03, 0.09), 165.0, 22.0, Vector3(0.64, 0.58, 0.64)],
				[Vector3(-0.04, -0.03, -0.14), 285.0, 22.0, Vector3(0.54, 0.46, 0.54)],
				[Vector3(0.08, -0.03, -0.12), 340.0, 24.0, Vector3(0.44, 0.36, 0.44)],
			]
		2:
			rows = [
				[Vector3(-0.14, -0.03, -0.07), 120.0, 20.0, Vector3(0.78, 0.72, 0.78)],
				[Vector3(0.12, -0.03, -0.10), 245.0, 20.0, Vector3(0.62, 0.56, 0.62)],
				[Vector3(0.05, -0.03, 0.14), 15.0, 22.0, Vector3(0.52, 0.44, 0.52)],
				[Vector3(-0.10, -0.03, 0.12), 200.0, 24.0, Vector3(0.44, 0.36, 0.44)],
			]
		_:
			rows = [
				[Vector3(0.13, -0.03, -0.08), 25.0, 20.0, Vector3(0.76, 0.72, 0.76)],
				[Vector3(-0.14, -0.03, 0.06), 150.0, 22.0, Vector3(0.64, 0.58, 0.64)],
				[Vector3(0.02, -0.03, 0.14), 270.0, 22.0, Vector3(0.52, 0.44, 0.52)],
				[Vector3(-0.08, -0.03, -0.12), 95.0, 24.0, Vector3(0.42, 0.34, 0.42)],
			]
	var out: Array = []
	for r: Array in rows:
		out.append({ "at": r[0], "turn": _outward_turn(r[0], float(r[1]), float(r[2])), "scale": r[3] })
	return out


## Euler degrees that stand a shard up, spin it, then tip it `lean` degrees away from the middle.
static func _outward_turn(at: Vector3, spin: float, lean: float) -> Vector3:
	var out := Vector3(at.x, 0.0, at.z).normalized()
	var tipped := Basis(Vector3.UP.cross(out), deg_to_rad(lean)) * Basis(Vector3.UP, deg_to_rad(spin))
	var e: Vector3 = tipped.get_euler()
	return Vector3(rad_to_deg(e.x), rad_to_deg(e.y), rad_to_deg(e.z))


## Doubles the rows of a profile with a smooth curve between them, so steps become gentle slopes.
static func _soften(profile: Array[Vector2], tints: Array[Color]) -> Array:
	var line: Array[Vector2] = []
	var cols: Array[Color] = []
	var last: int = profile.size() - 1
	for i: int in profile.size():
		line.append(profile[i])
		cols.append(tints[i])
		if i == last:
			break
		var p0: Vector2 = profile[maxi(i - 1, 0)]
		var p1: Vector2 = profile[i]
		var p2: Vector2 = profile[i + 1]
		var p3: Vector2 = profile[mini(i + 2, last)]
		# Catmull-Rom at the middle of the span.
		var mid: Vector2 = (p0 * -1.0 + p1 * 9.0 + p2 * 9.0 - p3) / 16.0
		mid.x = maxf(mid.x, 0.0)
		line.append(mid)
		cols.append(tints[i].lerp(tints[i + 1], 0.5))
	return [line, cols]


static func _draw_stone_dish(kit: RoundKit) -> void:
	# Uneven hand-carved sandstone basin sunk into the soil, with two worn rim chips.
	const SIDES: int = 16
	var profile: Array[Vector2] = [
		Vector2(0.0, -0.06),
		Vector2(0.52, -0.06),
		Vector2(0.54, 0.03),
		Vector2(0.49, 0.138),
		Vector2(0.43, 0.162),
		Vector2(0.36, 0.136),
		Vector2(0.28, 0.052),
		Vector2(0.0, 0.045),
	]
	var tints: Array[Color] = [
		STONE_ROOT,
		STONE_ROOT,
		STONE_SIDE,
		STONE_TOP,
		STONE_RIM_LIGHT,
		STONE_BOWL,
		STONE_BOWL.darkened(0.10),
		STONE_BOWL.darkened(0.14),
	]
	var soft: Array = _soften(profile, tints)
	profile = soft[0]
	tints = soft[1]
	var rows: Array[PackedVector3Array] = []
	for r_idx: int in profile.size():
		var step: Vector2 = profile[r_idx]
		var row := PackedVector3Array()
		for j: int in SIDES:
			var a: float = TAU * float(j) / float(SIDES)
			var wobble: float = 1.0 + 0.075 * sin(2.0 * a + 0.45) + 0.045 * cos(3.0 * a - 0.8) + 0.025 * sin(5.0 * a + 1.1)
			# Two chipped notches where animals reach in and grain spills out.
			var chip1: float = exp(-pow(wrapf(a - 0.52, -PI, PI) / 0.34, 2.0))
			var chip2: float = exp(-pow(wrapf(a - 3.68, -PI, PI) / 0.30, 2.0))
			var chip: float = maxf(chip1, chip2 * 0.85)
			var rad: float = step.x * wobble
			var y: float = step.y
			if r_idx >= 5 and r_idx <= 11:
				y += 0.012 * sin(3.0 * a + 0.6) - 0.040 * chip
				rad -= 0.024 * chip if r_idx == 8 else 0.014 * chip
			row.append(Vector3(cos(a) * rad, y, sin(a) * rad))
		rows.append(row)
	kit.skin(rows, tints, true, RoundKit.MATTE)


static func _draw_soil_lobe(kit: RoundKit) -> void:
	# Soft, ragged trampled earth patch that color-blends into Mars ground and slopes gently below y = 0.
	const SIDES: int = 12
	var profile: Array[Vector2] = [
		Vector2(0.0, -0.055),
		Vector2(0.44, -0.045),
		Vector2(0.37, -0.008),
		Vector2(0.24, 0.016),
		Vector2(0.0, 0.024),
	]
	var tints: Array[Color] = [
		MARS_GROUND,
		MARS_GROUND,
		MARS_GROUND.lerp(SOIL_WARM, 0.35),
		SOIL_WARM,
		SOIL_TRAMPLED,
	]
	var rows: Array[PackedVector3Array] = []
	for r_idx: int in profile.size():
		var step: Vector2 = profile[r_idx]
		var row := PackedVector3Array()
		for j: int in SIDES:
			var a: float = TAU * float(j) / float(SIDES)
			var ragged: float = 1.0 + 0.24 * cos(a) + 0.16 * sin(2.0 * a + 0.6) + 0.10 * cos(3.0 * a - 0.4)
			var rx: float = step.x * ragged * 1.02
			var rz: float = step.x * ragged * 0.76
			row.append(Vector3(cos(a) * rx, step.y, sin(a) * rz))
		rows.append(row)
	kit.skin(rows, tints, true, RoundKit.MATTE)


static func _draw_pebble_a(kit: RoundKit) -> void:
	# Chunky rounded Mars rock, wider at the base so it sits firmly in the soil.
	const SIDES: int = 8
	var profile: Array[Vector2] = [
		Vector2(0.0, -0.045),
		Vector2(0.095, -0.03),
		Vector2(0.115, 0.015),
		Vector2(0.088, 0.062),
		Vector2(0.042, 0.082),
		Vector2(0.0, 0.086),
	]
	var tints: Array[Color] = [
		STONE_ROOT,
		PEBBLE_B,
		PEBBLE_A,
		PEBBLE_C,
		PEBBLE_C.lightened(0.08),
		PEBBLE_C.lightened(0.1),
	]
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in profile:
		var row := PackedVector3Array()
		for j: int in SIDES:
			var a: float = TAU * float(j) / float(SIDES)
			var w: float = 1.0 + 0.14 * sin(2.0 * a + 0.3) + 0.08 * cos(3.0 * a)
			row.append(Vector3(cos(a) * step.x * w * 1.12, step.y, sin(a) * step.x * w * 0.88))
		rows.append(row)
	kit.skin(rows, tints, true, RoundKit.MATTE)


static func _draw_pebble_b(kit: RoundKit) -> void:
	# Flatter smooth river-worn pebble half-sunk in dirt.
	const SIDES: int = 6
	var profile: Array[Vector2] = [
		Vector2(0.0, -0.035),
		Vector2(0.09, -0.02),
		Vector2(0.102, 0.012),
		Vector2(0.072, 0.044),
		Vector2(0.0, 0.052),
	]
	var tints: Array[Color] = [
		STONE_ROOT,
		PEBBLE_B.darkened(0.06),
		PEBBLE_B,
		PEBBLE_A,
		PEBBLE_A.lightened(0.08),
	]
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in profile:
		var row := PackedVector3Array()
		for j: int in SIDES:
			var a: float = TAU * float(j) / float(SIDES)
			var w: float = 1.0 + 0.12 * cos(2.0 * a - 0.5)
			row.append(Vector3(cos(a) * step.x * w * 1.18, step.y, sin(a) * step.x * w * 0.82))
		rows.append(row)
	kit.skin(rows, tints, true, RoundKit.MATTE)


static func _draw_tuft(kit: RoundKit) -> void:
	# Soft outward-splaying dry Mars scrub rosette with a rooted soil pinch.
	kit.ball(Vector3(0.11, 0.048, 0.11), TUFT_BASE, Vector3(0.0, -0.008, 0.0), Vector3.ZERO, 5)
	var blades: Array = [
		{ "len": 0.19, "w": 0.058, "tint": TUFT_TIP, "turn": Vector3(54.0, 12.0, 0.0) },
		{ "len": 0.17, "w": 0.054, "tint": TUFT_MID, "turn": Vector3(62.0, 96.0, 0.0) },
		{ "len": 0.20, "w": 0.058, "tint": TUFT_TIP.darkened(0.05), "turn": Vector3(52.0, 182.0, 0.0) },
	]
	for b: Dictionary in blades:
		kit.leaf(b["len"], b["w"], b["tint"], Vector3(0.0, 0.005, 0.0), b["turn"])


static func _draw_paw(kit: RoundKit) -> void:
	# Soft pressed animal track in Mars earth: subtle soil rim + dark umber heel and three toe pads.
	_dome(kit, Vector3(0.145, 0.020, 0.165), PAW_RIM, Vector3(0.0, -0.001, 0.010), Vector3.ZERO, 8, true)
	_dome(kit, Vector3(0.072, 0.020, 0.060), PAW_DARK, Vector3(0.0, 0.004, -0.022), Vector3.ZERO, 8, true)
	_dome(kit, Vector3(0.032, 0.018, 0.038), PAW_DARK, Vector3(-0.036, 0.004, 0.030), Vector3(0, 18, 0), 6, true)
	_dome(kit, Vector3(0.032, 0.018, 0.042), PAW_DARK, Vector3(0.0, 0.004, 0.042), Vector3.ZERO, 6, true)
	_dome(kit, Vector3(0.032, 0.018, 0.038), PAW_DARK, Vector3(0.036, 0.004, 0.030), Vector3(0, -18, 0), 6, true)


static func _draw_feed_heap(kit: RoundKit) -> void:
	# Generous organic heap of toasted golden grain filling the dish, crowned with plump roots and leaves.
	const SIDES: int = 14
	var profile: Array[Vector2] = [
		Vector2(0.0, 0.045),
		Vector2(0.39, 0.072),
		Vector2(0.36, 0.132),
		Vector2(0.26, 0.192),
		Vector2(0.13, 0.228),
		Vector2(0.0, 0.238),
	]
	var tints: Array[Color] = [
		GRAIN_DARK,
		GRAIN_DARK,
		GRAIN_MID,
		GRAIN_TOP,
		GRAIN_TOP.lightened(0.05),
		GRAIN_TOP.lightened(0.08),
	]
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in profile:
		var row := PackedVector3Array()
		for j: int in SIDES:
			var a: float = TAU * float(j) / float(SIDES)
			var lump: float = 1.0 + 0.10 * sin(3.0 * a + 0.5) + 0.07 * cos(2.0 * a - 0.7)
			var dy: float = 0.012 * sin(4.0 * a + 0.3) if step.x > 0.05 else 0.0
			row.append(Vector3(cos(a) * step.x * lump, step.y + dy, sin(a) * step.x * lump))
		rows.append(row)
	kit.skin(rows, tints, true, RoundKit.MATTE)

	# Grain clumps so the pile looks textured and abundant rather than smooth.
	kit.ball(Vector3(0.12, 0.07, 0.10), GRAIN_TOP, Vector3(0.14, 0.185, 0.12), Vector3(0, 20, 0), 6)
	kit.ball(Vector3(0.10, 0.06, 0.09), GRAIN_TOP.lightened(0.05), Vector3(-0.08, 0.215, 0.13), Vector3(0, 50, 0), 6)

	# Plump Mars roots / tubers clearly nestled ON TOP of the grain heap.
	kit.tube([Vector3(-0.22, 0.185, 0.08), Vector3(-0.08, 0.248, 0.03), Vector3(0.08, 0.232, -0.03)], 0.055, ROOT_PLUM, 6, 0.28)
	kit.tube([Vector3(0.20, 0.175, -0.10), Vector3(0.08, 0.235, -0.02), Vector3(-0.05, 0.212, 0.07)], 0.050, ROOT_CARROT, 6, 0.26)
	kit.tube([Vector3(-0.06, 0.170, -0.22), Vector3(0.05, 0.222, -0.11), Vector3(0.17, 0.182, -0.02)], 0.044, ROOT_CREAM, 6, 0.30)

	# Lush root-top leaves fanning up cleanly from the root crowns.
	kit.leaf(0.15, 0.064, ROOT_LEAF, Vector3(-0.21, 0.195, 0.08), Vector3(12.0, 155.0, 38.0))
	kit.leaf(0.13, 0.056, ROOT_LEAF_TIP, Vector3(-0.20, 0.200, 0.07), Vector3(18.0, 195.0, 48.0))
	kit.leaf(0.14, 0.058, ROOT_LEAF_TIP, Vector3(0.19, 0.185, -0.10), Vector3(10.0, -35.0, 42.0))
	kit.leaf(0.12, 0.052, ROOT_LEAF, Vector3(0.18, 0.190, -0.09), Vector3(-8.0, 15.0, 50.0))


static func _draw_feed_spill(kit: RoundKit) -> void:
	# Loose heap of grain tipped over the chipped rim: ragged low edge, a domed middle and stray lumps.
	# Local +x points away from the dish.
	const SIDES: int = 10
	var profile: Array[Vector2] = [
		Vector2(0.0, -0.03),
		Vector2(0.20, -0.03),
		Vector2(0.185, 0.004),
		Vector2(0.135, 0.040),
		Vector2(0.07, 0.068),
		Vector2(0.0, 0.078),
	]
	var tints: Array[Color] = [GRAIN_DARK, GRAIN_DARK, GRAIN_MID.darkened(0.06), GRAIN_MID, GRAIN_TOP, GRAIN_TOP.lightened(0.06)]
	var rows: Array[PackedVector3Array] = []
	for r_idx: int in profile.size():
		var step: Vector2 = profile[r_idx]
		var row := PackedVector3Array()
		var edge: float = 1.0 if r_idx <= 2 else 0.0
		for j: int in SIDES:
			var a: float = TAU * float(j) / float(SIDES)
			var w: float = 1.0 + 0.20 * cos(a) + 0.12 * sin(2.0 * a + 0.4) + edge * (0.16 * sin(5.0 * a + 1.3) + 0.08 * cos(3.0 * a))
			var dy: float = edge * 0.012 * sin(3.0 * a + 0.8) if step.x > 0.05 else 0.0
			row.append(Vector3(cos(a) * step.x * w * 1.2, step.y + dy, sin(a) * step.x * w * 0.88))
		rows.append(row)
	kit.skin(rows, tints, true, RoundKit.MATTE)
	# Thick draped grain tongue bridging the rim notch down to the outer apron.
	kit.ball(Vector3(0.20, 0.09, 0.17), GRAIN_TOP, Vector3(-0.05, 0.09, 0.0), Vector3(0, 0, -28), 7)
	# A few loose grain lumps rolled out onto the soil.
	_dome(kit, Vector3(0.09, 0.07, 0.078), GRAIN_MID, Vector3(0.20, 0.004, 0.12), Vector3(0, 30, 0), 6)
	_dome(kit, Vector3(0.075, 0.06, 0.068), GRAIN_TOP, Vector3(0.27, 0.0, -0.06), Vector3(0, 80, 0), 6)


static func _draw_gift_bundle(kit: RoundKit) -> void:
	# Animal-left gift parcel: crossed twigs and wide sage leaves cradling a warmly glowing shiny pebble.
	kit.tube([Vector3(-0.20, 0.008, -0.08), Vector3(0.0, 0.030, 0.01), Vector3(0.20, 0.014, 0.09)], 0.021, TWIG_MID, 5, 0.72)
	kit.tube([Vector3(-0.18, 0.014, 0.10), Vector3(0.01, 0.034, 0.0), Vector3(0.19, 0.012, -0.09)], 0.020, TWIG_DARK, 5, 0.68)
	kit.tube([Vector3(-0.14, 0.006, -0.13), Vector3(0.02, 0.024, 0.02), Vector3(0.15, 0.032, 0.14)], 0.018, TWIG_MID.darkened(0.08), 5, 0.75)
	kit.tube([Vector3(-0.03, 0.012, -0.17), Vector3(0.0, 0.028, 0.0), Vector3(0.04, 0.012, 0.17)], 0.018, TWIG_DARK, 5, 0.75)

	# Wide outward-splaying sage leaves forming a flat cushion underneath the twigs and shiny pebble.
	kit.leaf(0.22, 0.112, GIFT_LEAF, Vector3(0.0, 0.022, 0.0), Vector3(78.0, 24.0, 0.0))
	kit.leaf(0.21, 0.108, GIFT_LEAF_LIGHT, Vector3(0.0, 0.024, 0.0), Vector3(76.0, 114.0, 0.0))
	kit.leaf(0.20, 0.106, GIFT_LEAF.darkened(0.05), Vector3(0.0, 0.022, 0.0), Vector3(79.0, 206.0, 0.0))
	kit.leaf(0.19, 0.100, GIFT_LEAF_LIGHT, Vector3(0.0, 0.024, 0.0), Vector3(75.0, 298.0, 0.0))

	# Grass tie loop binding the twigs.
	kit.ring(0.092, 0.014, GIFT_TIE, Vector3(0.0, 0.036, 0.0), Vector3(12.0, 30.0, 0.0), 8)

	# Plump shiny smooth pebble nestled proudly on top, softly glowing so it pops from game distance.
	var big: Array[Color] = [GIFT_PEBBLE_DEEP, GIFT_PEBBLE_DEEP.lerp(GIFT_PEBBLE_MID, 0.5), GIFT_PEBBLE_MID, GIFT_PEBBLE_WARM, GIFT_PEBBLE_GLOW, GIFT_PEBBLE_GLOW]
	_tinted_ball(kit, Vector3(0.185, 0.130, 0.155), big, Vector3(0.0, 0.094, 0.0), Vector3(8.0, 25.0, -10.0), 10, RoundKit.GLASS)
	var small: Array[Color] = [GIFT_PEBBLE_DEEP, GIFT_PEBBLE_MID, GIFT_PEBBLE_WARM, GIFT_PEBBLE_GLOW, GIFT_PEBBLE_GLOW]
	_tinted_ball(kit, Vector3(0.085, 0.062, 0.075), small, Vector3(0.075, 0.064, -0.055), Vector3(-6.0, 120.0, 12.0), 8, RoundKit.GLASS)
	# One tiny soft highlight spot, the only glowing part.
	kit.ball(Vector3(0.036, 0.022, 0.03), GIFT_PEBBLE_SPARK, Vector3(-0.04, 0.152, 0.03), Vector3(0.0, 0.0, 0.0), 5, RoundKit.GLOW)


static func _draw_find_main(kit: RoundKit) -> void:
	# Ground-blended ragged Mars earth & rock collar + central faceted-yet-rounded glowing teal crystal.
	const SOIL_SIDES: int = 10
	var soil_prof: Array[Vector2] = [
		Vector2(0.0, -0.06),
		Vector2(0.32, -0.045),
		Vector2(0.25, -0.006),
		Vector2(0.14, 0.042),
		Vector2(0.0, 0.058),
	]
	var soil_tints: Array[Color] = [
		MARS_GROUND,
		MARS_GROUND,
		MARS_GROUND.lerp(SOIL_WARM, 0.4),
		SOIL_WARM,
		SOIL_TRAMPLED,
	]
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in soil_prof:
		var row := PackedVector3Array()
		for j: int in SOIL_SIDES:
			var a: float = TAU * float(j) / float(SOIL_SIDES)
			var w: float = 1.0 + 0.22 * sin(2.0 * a + 0.5) + 0.14 * cos(3.0 * a - 0.3)
			row.append(Vector3(cos(a) * step.x * w, step.y, sin(a) * step.x * w))
		rows.append(row)
	kit.skin(rows, soil_tints, true, RoundKit.MATTE)

	# Four chunky Mars pebbles wedged around the crystal roots so it bursts from rocky soil.
	_dome(kit, Vector3(0.12, 0.10, 0.098), PEBBLE_A, Vector3(0.17, 0.0, 0.08), Vector3(6, 30, -10), 6, true)
	_dome(kit, Vector3(0.105, 0.085, 0.09), PEBBLE_B, Vector3(-0.16, -0.004, -0.09), Vector3(-6, 140, 8), 6, true)
	_dome(kit, Vector3(0.095, 0.078, 0.082), PEBBLE_C, Vector3(-0.08, -0.006, 0.18), Vector3(8, 250, -6), 6, true)
	_dome(kit, Vector3(0.088, 0.07, 0.076), PEBBLE_A, Vector3(0.09, -0.008, -0.17), Vector3(-5, 310, 7), 6, true)

	# Central cut gem: upright flat facets and an angled cap, leaning a little, sunk 3 cm into the soil.
	var lean := Vector3(6.0, 12.0, -5.0)
	_gem(kit, Vector3(0.108, 0.130, 0.32), 0.21, 7, Vector3(0.0, -0.03, 0.0), lean, 0.0)


## A cut gem: flat upright facets a little wider at the shoulder than the foot, then an angled
## cap whose tip sits off-centre. Each facet takes its own tone, so the facets show side by side.
## `dims` is (foot radius, shoulder radius, body height); `phase` turns the tone order and tip.
static func _gem(kit: RoundKit, dims: Vector3, cap_h: float, sides: int, at: Vector3, turn: Vector3, phase: float) -> void:
	var foot := PackedVector3Array()
	var shoulder := PackedVector3Array()
	var tip := PackedVector3Array()
	var tip_at := Vector3(cos(phase * 2.3 + 0.9), cap_h / (dims.y * 0.34), sin(phase * 2.3 + 0.9))
	tip_at = Vector3(tip_at.x * dims.y * 0.34, dims.z + cap_h, tip_at.z * dims.y * 0.34)
	for j: int in sides:
		var a: float = TAU * (float(j) + 0.5) / float(sides) + phase
		var wob: float = 1.0 + 0.06 * sin(3.0 * a + phase)
		foot.append(Vector3(cos(a) * dims.x * wob, 0.0, sin(a) * dims.x * wob))
		shoulder.append(Vector3(cos(a) * dims.y * wob, dims.z, sin(a) * dims.y * wob))
		tip.append(tip_at)
	var xf: Transform3D = RoundKit.pose(at, turn)
	var body_rows: Array[PackedVector3Array] = [xf * foot, xf * shoulder]
	var cap_rows: Array[PackedVector3Array] = [xf * shoulder, xf * tip]
	var body_tints: Array[Color] = []
	var cap_tints: Array[Color] = []
	var tones: Array[Color] = [FIND_TEAL_MID, FIND_TEAL_TIP, FIND_TEAL_MID, FIND_TEAL_LOW, FIND_TEAL_ROOT, FIND_TEAL_LOW, FIND_TEAL_TIP, FIND_TEAL_MID]
	var cap_tones: Array[Color] = [FIND_TEAL_CROWN, FIND_TEAL_SPARK, FIND_TEAL_TIP, FIND_TEAL_CROWN, FIND_TEAL_MID, FIND_TEAL_TIP, FIND_TEAL_SPARK, FIND_TEAL_CROWN]
	var shift: int = int(floorf(phase * 3.0)) % 4
	for j: int in sides:
		body_tints.append(tones[(j + shift) % tones.size()])
		cap_tints.append(cap_tones[(j + shift + 1) % cap_tones.size()])
	kit.skin(body_rows, body_tints, true, RoundKit.GEM, false, false, true, true)
	kit.skin(cap_rows, cap_tints, true, RoundKit.GEM, false, false, true, true)


## A low domed lump with a flat-ish underside: few triangles, used for tiny pads, grains and stones.
static func _dome(kit: RoundKit, size: Vector3, tint: Color, at: Vector3, turn: Vector3, sides: int, plain: bool = false) -> void:
	var rim: Array[Vector2] = [Vector2(0.0, 0.5), Vector2(0.62, 0.40), Vector2(1.0, 0.0), Vector2(0.80, -0.30)]
	if plain:
		rim = [Vector2(0.0, 0.5), Vector2(1.0, 0.0), Vector2(0.84, -0.30)]
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in rim:
		var row := PackedVector3Array()
		for j: int in sides:
			var a: float = TAU * (float(j) + 0.5) / float(sides)
			row.append(Vector3(cos(a) * step.x * size.x * 0.5, step.y * size.y, sin(a) * step.x * size.z * 0.5))
		rows.append(row)
	var xf: Transform3D = RoundKit.pose(at, turn)
	for i: int in rows.size():
		rows[i] = xf * rows[i]
	kit.skin(rows, [tint] as Array[Color], true, RoundKit.MATTE)


## A ball whose rows take their own tints (one per row, bottom to top).
static func _tinted_ball(kit: RoundKit, size: Vector3, tints: Array[Color], at: Vector3, turn: Vector3, sides: int, kind: int) -> void:
	var tall: int = maxi(sides / 2, 4)
	var rows: Array[PackedVector3Array] = []
	for i: int in tall + 1:
		var way: float = PI * float(i) / float(tall)
		var rad: float = sin(way)
		var y: float = -cos(way)
		var row := PackedVector3Array()
		for j: int in sides:
			var a: float = TAU * (float(j) + 0.5) / float(sides)
			row.append(Vector3(cos(a) * rad, y, sin(a) * rad) * size * 0.5)
		rows.append(row)
	var xf: Transform3D = RoundKit.pose(at, turn)
	for i: int in rows.size():
		rows[i] = xf * rows[i]
	kit.skin(rows, tints, true, kind)


static func _draw_find_shard(kit: RoundKit) -> void:
	# Smaller cut gem shared across all find markers; the node places it 3 cm into the soil.
	_gem(kit, Vector3(0.078, 0.094, 0.21), 0.15, 6, Vector3.ZERO, Vector3.ZERO, 1.1)
