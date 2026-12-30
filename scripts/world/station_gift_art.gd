class_name StationGiftArt
extends RefCounted
## Hand-sculpted RoundKit models for the seven station gift pieces:
## bench, lamp, garden bed, town clock, Bram's bay, tram shelter, and scaffold.
## Warm Mars palette only: sandstone, weathered timber, terracotta, wrought iron, burnished brass,
## and sage foliage. Static non-moving geometry is merged into as few meshes as possible.

# --- Shared Warm Mars Palette ---
const STONE_TOP := Color("#d9c6a8")
const STONE_MID := Color("#bfa889")
const STONE_LOW := Color("#998267")
const STONE_DEEP := Color("#75614b")

const PLASTER_HI := Color("#e8dbc4")
const PLASTER_MID := Color("#d8c6a8")
const PLASTER_LOW := Color("#beaa8a")

const WOOD_WORN := Color("#d48a57")
const WOOD_WARM := Color("#c06e3f")
const WOOD_MID := Color("#9e532e")
const WOOD_DARK := Color("#6e3b22")
const WOOD_PEG := Color("#e0b17e")

const ROOF_HI := Color("#c96b3f")
const ROOF_MID := Color("#ab532e")
const ROOF_LOW := Color("#853c20")

const IRON_HI := Color("#4e535c")
const IRON_MID := Color("#393d45")
const IRON_LOW := Color("#272a30")

const STEEL_HI := Color("#8a9099")
const STEEL_MID := Color("#6a7078")
const STEEL_LOW := Color("#4c5159")

const BRASS_HI := Color("#e3bc64")
const BRASS_MID := Color("#c4963e")
const BRASS_LOW := Color("#8f6824")

const SOIL_TOP := Color("#73452c")
const SOIL_MID := Color("#5c3521")
const SOIL_LOW := Color("#472818")

const BARK_HI := Color("#7a4d32")
const BARK_LOW := Color("#543320")

const LEAF_HI := Color("#6d8f4f")
const LEAF_MID := Color("#4f7339")
const LEAF_LOW := Color("#395729")

const BLOOM_CREAM := Color("#f5e8cd")
const BLOOM_CREAM_MID := Color("#e6d1a8")
const BLOOM_ROSE := Color("#d98cb3")
const BLOOM_ROSE_HI := Color("#ebb0ce")
const BLOOM_LAV := Color("#9884cd")
const BLOOM_LAV_HI := Color("#b6a6e0")
const BLOOM_HEART := Color("#d9a648")

const CUSHION_HI := Color("#9c6352")
const CUSHION_LOW := Color("#78483a")

const ROPE_HI := Color("#d9bf91")
const ROPE_LOW := Color("#ad9265")

const SHEET_HI := Color("#ebe0cd")
const SHEET_MID := Color("#d6c7ad")
const SHEET_LOW := Color("#b5a387")

const INK := Color("#2a2220")


static func _dim_key(prefix: String, size: Vector2, tall: float = 0.0) -> String:
	return "%s_%.9f_%.9f_%.9f" % [prefix, size.x, size.y, tall]


# --- Shared Brass Plate Plaque -------------------------------------------------

static func plate_mesh(wide: float) -> ArrayMesh:
	var key: String = "gift_plate_r2_%d" % roundi(wide * 100.0)
	return RoundKit.made(key, func(k: RoundKit) -> void:
		var tall: float = wide * 0.24
		# Outer beveled bronze-brass bezel
		k.box(Vector3(wide + 0.036, tall + 0.032, 0.026), BRASS_LOW, Vector3(0.0, 0.0, -0.004), Vector3.ZERO, 0.024, 0.009)
		# Inner burnished brass face
		k.box(Vector3(wide - 0.008, tall - 0.012, 0.024), BRASS_HI, Vector3(0.0, 0.0, 0.005), Vector3.ZERO, 0.016, 0.007)
		# Four corner rivets (low-poly studs)
		var rx: float = wide * 0.5 - 0.026
		var ry: float = tall * 0.5 - 0.024
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				k.ball(Vector3(0.024, 0.024, 0.018), BRASS_MID, Vector3(sx * rx, sy * ry, 0.016), Vector3.ZERO, 5))


# --- 1. Bench ------------------------------------------------------------------
# Thick, slightly bowed planks with rounded ends, two carved stone feet, a curved back rail,
# and wooden pegs.

static func bench_mesh(size: Vector2) -> ArrayMesh:
	return RoundKit.made(_dim_key("gift_bench_r2", size), func(k: RoundKit) -> void:
		var wide: float = size.x
		var depth: float = size.y
		var foot_x: float = wide * 0.37

		# Two solid carved sandstone feet (clean waisted silhouette, no slots)
		for sx: float in [-1.0, 1.0]:
			_carved_bench_foot(k, sx * foot_x, depth)

		# Under-seat timber stretcher connecting the two feet
		k.rod(Vector3(-foot_x, 0.35, 0.0), Vector3(foot_x, 0.35, 0.0), 0.036, WOOD_DARK, 6)

		# Three thick, slightly bowed seat planks with softly rounded bullnose ends
		var plank_z: Array[float] = [-depth * 0.22, 0.03, depth * 0.28]
		var plank_w: float = wide - 0.04
		var plank_d: float = minf(depth * 0.23, 0.165)
		for i: int in 3:
			var dip: float = 0.016 if i == 1 else 0.012
			var base_tint: Color = WOOD_WARM if i != 1 else WOOD_WORN
			_bowed_plank(k, plank_w, 0.068, plank_d, Vector3(0.0, 0.46, plank_z[i]), dip, base_tint, WOOD_WORN)
			# Wooden pegs above each stone foot
			for sx: float in [-1.0, 1.0]:
				k.can(0.016, 0.014, 0.018, WOOD_PEG, Vector3(sx * foot_x, 0.49, plank_z[i]), Vector3.ZERO, 5, 0.004)

		# Two gently curved timber back uprights seated squarely into the rear of the stone feet
		for sx: float in [-1.0, 1.0]:
			var ux: float = sx * foot_x
			var seat_z: float = -depth * 0.21
			# Timber mounting collar seated flush on the stone bolster
			k.can(0.056, 0.048, 0.06, WOOD_DARK, Vector3(ux, 0.39, seat_z), Vector3.ZERO, 6, 0.008)
			var upright: Array[Vector3] = RoundKit.curve([
				Vector3(ux, 0.41, seat_z),
				Vector3(ux, 0.60, -depth * 0.30),
				Vector3(ux, 0.79, -depth * 0.35),
				Vector3(ux, 0.94, -depth * 0.37),
			], 2)
			k.tube(upright, 0.040, WOOD_DARK, 6, 0.88)
			# Rounded timber cap finial at top of upright
			k.ball(Vector3(0.082, 0.056, 0.082), WOOD_MID, Vector3(ux, 0.955, -depth * 0.37), Vector3.ZERO, 6)

		# Lower slender lumbar slat
		_curved_back_rail(k, plank_w - 0.06, 0.075, 0.042, Vector3(0.0, 0.64, -depth * 0.30), 0.022, WOOD_MID)

		# Main wide curved back rail (gently arched and bowed to cradle the back)
		_curved_back_rail(k, plank_w, 0.24, 0.065, Vector3(0.0, 0.84, -depth * 0.34), 0.032, WOOD_WARM)

		# Pegs pinning the back rail to the uprights
		for sx: float in [-1.0, 1.0]:
			for py: float in [0.78, 0.90]:
				k.can(0.015, 0.013, 0.022, WOOD_PEG, Vector3(sx * foot_x, py, -depth * 0.30), Vector3(90.0, 0.0, 0.0), 5, 0.003))


static func _rounded_rect_ring(cx: float, y: float, cz: float, hx: float, hz: float, rad: float, per_corner: int = 2) -> PackedVector3Array:
	var r: float = minf(rad, minf(hx, hz) * 0.88)
	var ix: float = maxf(hx - r, 0.001)
	var iz: float = maxf(hz - r, 0.001)
	var out := PackedVector3Array()
	var corners: Array[Array] = [
		[ix, iz, 0.0], [-ix, iz, PI * 0.5], [-ix, -iz, PI], [ix, -iz, PI * 1.5]
	]
	for c: Array in corners:
		var ccx: float = float(c[0])
		var ccz: float = float(c[1])
		var a0: float = float(c[2])
		for s: int in per_corner:
			var ang: float = a0 + (float(s) + 0.5) * (PI * 0.5 / float(per_corner))
			out.append(Vector3(cx + ccx + cos(ang) * r, y, cz + ccz + sin(ang) * r))
	return out


static func _carved_bench_foot(k: RoundKit, x: float, depth: float) -> void:
	var foot_d: float = depth * 0.78
	var cz: float = 0.01
	# Single sculpted waisted sandstone pedestal (open bottom, clean rounded corners, no dark slots)
	var tiers: Array[Array] = [
		[0.00, 0.095, foot_d * 0.50, 0.032, STONE_LOW],
		[0.07, 0.095, foot_d * 0.50, 0.032, STONE_LOW],
		[0.11, 0.080, foot_d * 0.43, 0.028, STONE_MID],
		[0.24, 0.064, foot_d * 0.34, 0.026, STONE_TOP],
		[0.35, 0.074, foot_d * 0.42, 0.028, STONE_MID],
		[0.42, 0.084, foot_d * 0.48, 0.032, STONE_TOP],
		[0.44, 0.070, foot_d * 0.42, 0.025, STONE_TOP],
	]
	var rows: Array[PackedVector3Array] = []
	var tints: Array[Color] = []
	for t: Array in tiers:
		rows.append(_rounded_rect_ring(x, float(t[0]), cz, float(t[1]), float(t[2]), float(t[3]), 2))
		tints.append(t[4])
	var top_cap := PackedVector3Array()
	for _i: int in 8:
		top_cap.append(Vector3(x, 0.44, cz))
	rows.append(top_cap)
	tints.append(STONE_TOP)
	k.skin(rows, tints, true)


static func _bowed_plank(k: RoundKit, wide: float, thick: float, depth: float, at: Vector3, dip: float, edge_tint: Color, worn_tint: Color) -> void:
	# Non-uniform stations: softly rounded bullnose ends without coming to a point
	var u_vals: Array[float] = [0.0, 0.018, 0.045, 0.25, 0.50, 0.75, 0.955, 0.982, 1.0]
	var rows: Array[PackedVector3Array] = []
	var tints: Array[Color] = []
	# 6-point rounded rectangle cross-section
	var prof: Array[Vector2] = [
		Vector2(-depth * 0.50, 0.0),
		Vector2(-depth * 0.38, thick * 0.50),
		Vector2(depth * 0.38, thick * 0.50),
		Vector2(depth * 0.50, 0.0),
		Vector2(depth * 0.38, -thick * 0.50),
		Vector2(-depth * 0.38, -thick * 0.50),
	]
	for i: int in u_vals.size():
		var u: float = u_vals[i]
		var x: float = (u - 0.5) * wide
		var sc_z: float = 1.0
		var sc_y: float = 1.0
		if i == 0 or i == u_vals.size() - 1:
			sc_z = 0.76
			sc_y = 0.68
		elif i == 1 or i == u_vals.size() - 2:
			sc_z = 0.94
			sc_y = 0.92
		var sag: float = -sin(u * PI) * dip
		var row := PackedVector3Array()
		for p: Vector2 in prof:
			row.append(at + Vector3(x, sag + p.y * sc_y, p.x * sc_z))
		rows.append(row)
		var wear: float = sin(u * PI) * 0.65
		tints.append(edge_tint.lerp(worn_tint, wear))
	# Softly convex end caps right at the rounded end face
	var left_cap := PackedVector3Array()
	var right_cap := PackedVector3Array()
	for _j: int in prof.size():
		left_cap.append(at + Vector3(-wide * 0.505, 0.0, 0.0))
		right_cap.append(at + Vector3(wide * 0.505, 0.0, 0.0))
	rows.push_front(left_cap)
	tints.push_front(edge_tint.darkened(0.06))
	rows.append(right_cap)
	tints.append(edge_tint.darkened(0.06))
	k.skin(rows, tints, true)


static func _curved_back_rail(k: RoundKit, wide: float, height: float, thick: float, at: Vector3, curve_z: float, tint: Color) -> void:
	var u_vals: Array[float] = [0.0, 0.018, 0.045, 0.25, 0.50, 0.75, 0.955, 0.982, 1.0]
	var rows: Array[PackedVector3Array] = []
	var tints: Array[Color] = []
	var prof: Array[Vector2] = [
		Vector2(-thick * 0.50, 0.0),
		Vector2(-thick * 0.36, height * 0.48),
		Vector2(thick * 0.36, height * 0.48),
		Vector2(thick * 0.50, 0.0),
		Vector2(thick * 0.36, -height * 0.48),
		Vector2(-thick * 0.36, -height * 0.48),
	]
	for i: int in u_vals.size():
		var u: float = u_vals[i]
		var x: float = (u - 0.5) * wide
		var sc_y: float = 1.0
		var sc_z: float = 1.0
		if i == 0 or i == u_vals.size() - 1:
			sc_y = 0.78
			sc_z = 0.72
		elif i == 1 or i == u_vals.size() - 2:
			sc_y = 0.94
			sc_z = 0.92
		var bow_z: float = (1.0 - sin(u * PI)) * curve_z
		var arch_y: float = sin(u * PI) * height * 0.12
		var row := PackedVector3Array()
		for p: Vector2 in prof:
			row.append(at + Vector3(x, arch_y + p.y * sc_y, bow_z + p.x * sc_z))
		rows.append(row)
		tints.append(tint.lerp(WOOD_WORN, sin(u * PI) * 0.35))
	var left_cap := PackedVector3Array()
	var right_cap := PackedVector3Array()
	for _j: int in prof.size():
		left_cap.append(at + Vector3(-wide * 0.505, 0.0, curve_z))
		right_cap.append(at + Vector3(wide * 0.505, 0.0, curve_z))
	rows.push_front(left_cap)
	tints.push_front(tint.darkened(0.06))
	rows.append(right_cap)
	tints.append(tint.darkened(0.06))
	k.skin(rows, tints, true)


# --- 2. Lamp -------------------------------------------------------------------
# Turned post on a stone foot, round lantern with a frame and small hat.
# Glass is returned as a separate mesh so _light() swaps its material.

static func lamp_body_mesh(tall: float) -> ArrayMesh:
	var key: String = "gift_lamp_body_%.9f" % tall
	return RoundKit.made(key, func(k: RoundKit) -> void:
		var globe_mid: float = tall - 0.25
		var globe_bot: float = globe_mid - 0.12
		var globe_top: float = globe_mid + 0.11

		# Carved stepped stone foot (radius <= 0.155, safely inside 0.18 bound)
		var foot_line: Array[Vector2] = [
			Vector2(0.0, 0.0),
			Vector2(0.15, 0.0),
			Vector2(0.15, 0.06),
			Vector2(0.135, 0.08),
			Vector2(0.125, 0.15),
			Vector2(0.10, 0.18),
			Vector2(0.085, 0.20),
		]
		var foot_tints: Array[Color] = [STONE_LOW, STONE_LOW, STONE_MID, STONE_TOP, STONE_TOP, STONE_MID, STONE_LOW]
		k.lathe(foot_line, foot_tints, Vector3.ZERO, Vector3.ZERO, 12)

		# Turned wrought-iron post with brass collars
		var mid_y: float = lerpf(0.20, globe_bot, 0.52)
		var post_line: Array[Vector2] = [
			Vector2(0.082, 0.19),
			Vector2(0.075, 0.24),
			Vector2(0.056, 0.29),
			Vector2(0.066, 0.32),
			Vector2(0.048, 0.35),
			Vector2(0.044, mid_y - 0.04),
			Vector2(0.058, mid_y),
			Vector2(0.042, mid_y + 0.04),
			Vector2(0.036, globe_bot - 0.10),
			Vector2(0.052, globe_bot - 0.06),
			Vector2(0.088, globe_bot - 0.015),
			Vector2(0.102, globe_bot + 0.005),
			Vector2(0.0, globe_bot + 0.005),
		]
		var post_tints: Array[Color] = [
			IRON_LOW, IRON_MID, IRON_MID, BRASS_MID, IRON_HI,
			IRON_MID, BRASS_HI, IRON_HI, IRON_MID, BRASS_MID,
			IRON_HI, IRON_MID, IRON_LOW
		]
		k.lathe(post_line, post_tints, Vector3.ZERO, Vector3.ZERO, 12)

		# Round lantern frame: bottom & top rings + 4 curved cage ribs outside the glass
		k.ring(0.102, 0.012, IRON_HI, Vector3(0.0, globe_bot + 0.01, 0.0), Vector3.ZERO, 14)
		k.ring(0.098, 0.012, IRON_HI, Vector3(0.0, globe_top - 0.005, 0.0), Vector3.ZERO, 14)
		for i: int in 4:
			var ang: float = i * PI * 0.5 + PI * 0.25
			var ca: float = cos(ang)
			var sa: float = sin(ang)
			var rib: Array[Vector3] = [
				Vector3(ca * 0.098, globe_bot, sa * 0.098),
				Vector3(ca * 0.122, globe_mid, sa * 0.122),
				Vector3(ca * 0.096, globe_top, sa * 0.096),
			]
			k.tube(RoundKit.curve(rib, 2), 0.010, IRON_MID, 6)

		# Small curved bell hat + finial ball right at tall (radius <= 0.165)
		var hat_line: Array[Vector2] = [
			Vector2(0.0, globe_top - 0.005),
			Vector2(0.162, globe_top - 0.005),
			Vector2(0.155, globe_top + 0.022),
			Vector2(0.115, globe_top + 0.055),
			Vector2(0.058, globe_top + 0.092),
			Vector2(0.024, globe_top + 0.115),
			Vector2(0.032, tall - 0.022),
			Vector2(0.022, tall - 0.005),
			Vector2(0.0, tall),
		]
		var hat_tints: Array[Color] = [
			BRASS_LOW, BRASS_MID, BRASS_HI, BRASS_HI, BRASS_MID,
			BRASS_LOW, BRASS_HI, BRASS_HI, BRASS_HI
		]
		k.lathe(hat_line, hat_tints, Vector3.ZERO, Vector3.ZERO, 14))


static func lamp_glass_mesh(radius: float = 0.102, half_h: float = 0.11) -> ArrayMesh:
	var key: String = "gift_lamp_glass_%.9f_%.9f" % [radius, half_h]
	return RoundKit.made(key, func(k: RoundKit) -> void:
		var line: Array[Vector2] = [
			Vector2(0.0, -half_h),
			Vector2(radius * 0.72, -half_h),
			Vector2(radius * 0.96, -half_h * 0.45),
			Vector2(radius, 0.0),
			Vector2(radius * 0.94, half_h * 0.5),
			Vector2(radius * 0.68, half_h),
			Vector2(0.0, half_h),
		]
		k.lathe(line, [PLASTER_HI], Vector3.ZERO, Vector3.ZERO, 14))


# --- 3. Garden Bed -------------------------------------------------------------
# Low wall of separate rounded stones, soil that swells in the middle, a small tree
# with a bent trunk and leafy clumps, and three kinds of flowers with petals and leaves.

static func soil_height_at(x: float, z: float, size: Vector2) -> float:
	# Square-plan pillowed dome: reaches all four corners cleanly and swells in the middle
	var ux: float = clampf(absf(x) / maxf(size.x * 0.46, 0.1), 0.0, 1.0)
	var uz: float = clampf(absf(z) / maxf(size.y * 0.46, 0.1), 0.0, 1.0)
	var dome: float = (1.0 - ux * ux) * (1.0 - uz * uz)
	return 0.24 + 0.20 * pow(maxf(dome, 0.0), 0.72)


static func _wall_stone(k: RoundKit, at: Vector3, dims: Vector3, yaw_deg: float, tint: Color) -> void:
	# Compact rounded fieldstone (open bottom, 8-point rounded-rect loft -> ~48 tris per stone)
	var hx: float = dims.x * 0.5
	var hy: float = dims.y * 0.5
	var hz: float = dims.z * 0.5
	var rad: float = minf(hx, hz) * 0.48
	k.frame = RoundKit.pose(at, Vector3(0.0, yaw_deg, 0.0))
	var rows: Array[PackedVector3Array] = [
		_rounded_rect_ring(0.0, -hy, 0.0, hx * 0.94, hz * 0.94, rad, 2),
		_rounded_rect_ring(0.0, -hy * 0.15, 0.0, hx, hz, rad, 2),
		_rounded_rect_ring(0.0, hy * 0.58, 0.0, hx * 0.94, hz * 0.94, rad, 2),
		_rounded_rect_ring(0.0, hy, 0.0, hx * 0.74, hz * 0.74, rad * 0.85, 2),
	]
	var top_cap := PackedVector3Array()
	for _i: int in 8:
		top_cap.append(Vector3(0.0, hy + 0.008, 0.0))
	rows.append(top_cap)
	var tints: Array[Color] = [tint.darkened(0.08), tint, tint.lightened(0.04), tint.lightened(0.06), tint.lightened(0.06)]
	k.skin(rows, tints, true)
	k.frame = Transform3D.IDENTITY


static func bed_static_mesh(size: Vector2) -> ArrayMesh:
	return RoundKit.made(_dim_key("gift_bed_static_r3", size), func(k: RoundKit) -> void:
		var outer_x: float = size.x * 0.5
		var outer_z: float = size.y * 0.5

		# Low hidden mortar bed strictly below the soil edge so corners never show gaps
		k.box(Vector3(size.x - 0.18, 0.22, size.y - 0.18), STONE_DEEP, Vector3(0.0, 0.11, 0.0), Vector3.ZERO, 0.05, 0.02)

		# Low wall of separate rounded stones: two interlocking courses with closed overlapping corners
		# Course 0 (wider) anchors the outer footprint; Course 1 (slightly narrower) seats squarely on top
		var palette: Array[Color] = [STONE_TOP, STONE_MID, PLASTER_LOW, STONE_LOW]
		var count_x: int = maxi(int(round(size.x / 0.42)), 5)
		var count_z: int = maxi(int(round(size.y / 0.42)), 5)
		var stone_idx: int = 0

		for course: int in 2:
			var thick: float = 0.215 if course == 0 else 0.188
			var inset: float = 0.0 if course == 0 else 0.012
			var ox: float = outer_x - inset
			var oz: float = outer_z - inset
			var cx_ring: float = ox - thick * 0.5
			var cz_ring: float = oz - thick * 0.5
			var y: float = 0.082 if course == 0 else 0.210
			var h_base: float = 0.164 if course == 0 else 0.150

			# Course 0: Front/Back wrap full outer corners; Left/Right tuck 0.03 m into them.
			# Course 1: Left/Right wrap full outer corners; Front/Back tuck 0.03 m into them.
			var fb_half: float = ox if course == 0 else (ox - thick + 0.03)
			var fb_n: int = count_x if course == 0 else maxi(count_x - 1, 4)
			var lr_half: float = (oz - thick + 0.03) if course == 0 else oz
			var lr_n: int = maxi(count_z - 1, 4) if course == 0 else count_z

			for side_z: float in [-1.0, 1.0]:
				var step_w: float = (fb_half * 2.0) / float(fb_n)
				for i: int in fb_n:
					var x: float = -fb_half + (float(i) + 0.5) * step_w
					var is_plate_zone: bool = side_z > 0.0 and absf(x) < 0.52
					var plate_recess: float = (0.018 if course == 0 else 0.008) if is_plate_zone else 0.0
					var z: float = side_z * (cz_ring - plate_recess)
					var w: float = step_w * (1.03 if course == 0 else 1.04)
					var h: float = h_base + (0.008 if (stone_idx % 3 == 0 and not is_plate_zone) else 0.0)
					var d: float = thick + (0.006 if (stone_idx % 2 == 0 and not is_plate_zone) else 0.0)
					var tilt: float = 0.0 if is_plate_zone else (float((stone_idx * 7) % 5 - 2) * 0.4)
					_wall_stone(k, Vector3(x, y, z), Vector3(w, h, d), tilt, palette[(stone_idx + course * 2) % palette.size()])
					stone_idx += 1

			for side_x: float in [-1.0, 1.0]:
				var step_d: float = (lr_half * 2.0) / float(lr_n)
				for i: int in lr_n:
					var z: float = -lr_half + (float(i) + 0.5) * step_d
					var x: float = side_x * cx_ring
					var d: float = step_d * (1.04 if course == 0 else 1.03)
					var h: float = h_base + (0.008 if stone_idx % 3 == 1 else 0.0)
					var w: float = thick + (0.006 if stone_idx % 2 == 1 else 0.0)
					var tilt: float = float((stone_idx * 5) % 5 - 2) * 0.4
					_wall_stone(k, Vector3(x, y, z), Vector3(w, h, d), tilt, palette[(stone_idx + course) % palette.size()])
					stone_idx += 1

		# Swelled square-plan soil mound filling all the way to the stones in all 4 corners
		var grid: int = 6
		var soil_rows: Array[PackedVector3Array] = []
		var soil_tints: Array[Color] = []
		var inner_x: float = size.x * 0.5 - 0.11
		var inner_z: float = size.y * 0.5 - 0.11
		for r: int in grid + 1:
			var vz: float = (float(r) / grid * 2.0 - 1.0) * inner_z
			var row := PackedVector3Array()
			for c: int in grid + 1:
				var vx: float = (float(c) / grid * 2.0 - 1.0) * inner_x
				var vy: float = soil_height_at(vx, vz, size)
				if r > 0 and r < grid and c > 0 and c < grid:
					vy += sin(vx * 3.7 + vz * 2.9) * 0.010
				row.append(Vector3(vx, vy, vz))
			soil_rows.append(row)
			var mid_factor: float = 1.0 - absf(float(r) / grid * 2.0 - 1.0)
			soil_tints.append(SOIL_TOP.lerp(SOIL_LOW, mid_factor * 0.50))
		k.skin_from(soil_rows, soil_tints, Vector3(0.0, -2.0, 0.0))

		# Small tree with a bent trunk, root flares, forks, and leafy clumps (not one ball!)
		var base_y: float = soil_height_at(0.0, 0.0, size) - 0.03
		for r_idx: int in 3:
			var ra: float = r_idx * TAU / 3.0 + 0.4
			var root_path: Array[Vector3] = [
				Vector3(cos(ra) * 0.04, base_y + 0.09, sin(ra) * 0.04),
				Vector3(cos(ra) * 0.14, base_y + 0.02, sin(ra) * 0.14),
				Vector3(cos(ra) * 0.22, base_y - 0.03, sin(ra) * 0.22),
			]
			k.tube(root_path, 0.042, BARK_LOW, 5, 0.45)

		var trunk: Array[Vector3] = RoundKit.curve([
			Vector3(0.0, base_y, 0.0),
			Vector3(0.06, base_y + 0.24, -0.04),
			Vector3(-0.04, base_y + 0.50, 0.03),
			Vector3(0.03, base_y + 0.72, -0.02),
		], 2)
		k.tube(trunk, 0.088, BARK_HI, 6, 0.56)

		k.tube(RoundKit.curve([
			Vector3(-0.02, base_y + 0.48, 0.02),
			Vector3(-0.18, base_y + 0.64, 0.12),
			Vector3(-0.28, base_y + 0.74, 0.16),
		], 2), 0.046, BARK_HI, 5, 0.55)
		k.tube(RoundKit.curve([
			Vector3(0.02, base_y + 0.54, -0.01),
			Vector3(0.20, base_y + 0.68, -0.10),
			Vector3(0.30, base_y + 0.76, -0.14),
		], 2), 0.044, BARK_HI, 5, 0.55)
		k.tube([
			Vector3(0.01, base_y + 0.60, 0.0),
			Vector3(0.10, base_y + 0.74, 0.18),
		], 0.038, BARK_LOW, 5, 0.55)

		# Layered leafy clumps (8 organic puffed clusters in 3 sage/olive tones, top ~1.50 m)
		var clumps: Array[Array] = [
			[Vector3(0.02, base_y + 0.90, -0.02), Vector3(0.46, 0.34, 0.44), LEAF_HI, Vector3(6.0, 15.0, -5.0)],
			[Vector3(-0.28, base_y + 0.77, 0.14), Vector3(0.40, 0.30, 0.38), LEAF_MID, Vector3(-8.0, 25.0, 10.0)],
			[Vector3(0.30, base_y + 0.79, -0.12), Vector3(0.42, 0.31, 0.38), LEAF_MID, Vector3(5.0, -20.0, -8.0)],
			[Vector3(0.12, base_y + 0.76, 0.24), Vector3(0.38, 0.28, 0.36), LEAF_HI, Vector3(10.0, 10.0, 6.0)],
			[Vector3(-0.16, base_y + 0.74, -0.24), Vector3(0.38, 0.29, 0.36), LEAF_LOW, Vector3(-6.0, -15.0, 4.0)],
			[Vector3(0.24, base_y + 0.68, 0.16), Vector3(0.30, 0.24, 0.30), LEAF_LOW, Vector3(0.0, 30.0, 0.0)],
			[Vector3(-0.22, base_y + 0.88, -0.06), Vector3(0.34, 0.26, 0.32), LEAF_HI, Vector3(-5.0, 12.0, 8.0)],
			[Vector3(0.12, base_y + 0.95, 0.06), Vector3(0.30, 0.22, 0.30), LEAF_HI, Vector3(4.0, -10.0, -4.0)],
		]
		for cl: Array in clumps:
			k.ball(cl[1], cl[2], cl[0], cl[3], 8)

		# Low leafy tufts filling bare soil along the front and right sides
		var tufts: Array[Array] = [
			[0.04, 0.31, 15.0],
			[0.33, -0.02, 70.0],
			[0.14, 0.34, -40.0],
			[0.29, -0.26, 120.0],
			[-0.08, 0.32, -85.0],
		]
		for t: Array in tufts:
			var tx: float = float(t[0]) * size.x
			var tz: float = float(t[1]) * size.y
			var ty: float = soil_height_at(tx, tz, size) - 0.012
			var base_yaw: float = float(t[2])
			for b: int in 3:
				var yaw: float = base_yaw + float(b) * 120.0
				var tint: Color = LEAF_HI if b == 0 else (LEAF_MID if b == 1 else LEAF_LOW)
				k.leaf(0.17, 0.072, tint, Vector3(tx, ty + 0.01, tz), Vector3(0.0, yaw, 34.0)))


static func flower_mesh(kind: int) -> ArrayMesh:
	var key: String = "gift_flower_r2_%d" % kind
	return RoundKit.made(key, func(k: RoundKit) -> void:
		var kmod: int = kind % 3
		if kmod == 0:
			# Kind 0: Cream daisy / star-cup with 5 petals and 2 basal leaves
			var stem: Array[Vector3] = [Vector3(0.0, 0.0, 0.0), Vector3(0.015, 0.13, 0.008), Vector3(0.005, 0.26, 0.0)]
			k.tube(stem, 0.015, LEAF_MID, 4, 0.75)
			k.leaf(0.15, 0.065, LEAF_HI, Vector3(0.0, 0.04, 0.0), Vector3(0.0, 25.0, 28.0))
			k.leaf(0.14, 0.06, LEAF_MID, Vector3(0.0, 0.05, 0.0), Vector3(0.0, 200.0, 24.0))
			var head := Vector3(0.005, 0.27, 0.0)
			k.ball(Vector3(0.075, 0.045, 0.075), BLOOM_HEART, head + Vector3(0.0, 0.012, 0.0), Vector3.ZERO, 6)
			for p: int in 5:
				var ang: float = p * TAU / 5.0
				var px: float = cos(ang) * 0.068
				var pz: float = sin(ang) * 0.068
				k.ball(Vector3(0.082, 0.028, 0.055), BLOOM_CREAM if p % 2 == 0 else BLOOM_CREAM_MID, head + Vector3(px, 0.004, pz), Vector3(0.0, -rad_to_deg(ang), 14.0), 5)
		elif kmod == 1:
			# Kind 1: Dusty-rose tulip / bell with cupped petals and upright leaves
			var stem: Array[Vector3] = [Vector3(0.0, 0.0, 0.0), Vector3(-0.014, 0.14, 0.01), Vector3(0.0, 0.28, 0.0)]
			k.tube(stem, 0.016, LEAF_MID, 4, 0.8)
			k.leaf(0.16, 0.06, LEAF_LOW, Vector3(0.0, 0.03, 0.0), Vector3(0.0, 60.0, 52.0))
			k.leaf(0.15, 0.055, LEAF_HI, Vector3(0.0, 0.04, 0.0), Vector3(0.0, -110.0, 48.0))
			var head := Vector3(0.0, 0.275, 0.0)
			k.ball(Vector3(0.09, 0.08, 0.09), BLOOM_ROSE, head + Vector3(0.0, 0.02, 0.0), Vector3.ZERO, 6)
			for p: int in 4:
				var ang: float = p * PI * 0.5 + 0.3
				var px: float = cos(ang) * 0.038
				var pz: float = sin(ang) * 0.038
				k.ball(Vector3(0.065, 0.11, 0.042), BLOOM_ROSE_HI if p % 2 == 0 else BLOOM_ROSE, head + Vector3(px, 0.045, pz), Vector3(0.0, -rad_to_deg(ang), -18.0), 5)
		else:
			# Kind 2: Lavender clustered spire with stacked florets and basal leaves
			var stem: Array[Vector3] = [Vector3(0.0, 0.0, 0.0), Vector3(0.012, 0.15, -0.01), Vector3(-0.004, 0.30, 0.0)]
			k.tube(stem, 0.014, LEAF_LOW, 4, 0.7)
			k.leaf(0.13, 0.055, LEAF_MID, Vector3(0.0, 0.03, 0.0), Vector3(0.0, -35.0, 30.0))
			k.leaf(0.13, 0.05, LEAF_HI, Vector3(0.0, 0.03, 0.0), Vector3(0.0, 145.0, 32.0))
			var tiers: Array[Array] = [
				[Vector3(0.022, 0.22, 0.02), 0.068, BLOOM_LAV],
				[Vector3(-0.024, 0.26, -0.018), 0.064, BLOOM_LAV_HI],
				[Vector3(0.008, 0.305, 0.012), 0.056, BLOOM_LAV_HI],
				[Vector3(-0.004, 0.34, -0.004), 0.042, BLOOM_CREAM],
			]
			for t: Array in tiers:
				var r: float = float(t[1])
				k.ball(Vector3(r, r * 0.85, r), t[2], t[0], Vector3.ZERO, 6)
	)


# --- 4. Town Clock -------------------------------------------------------------
# Stepped carved stone foot, turned post, clearly rounded head (rotated 45 deg),
# rolled brass rims, soft curved roof with ball on top, raised hour marks, shaped hands.

static func _clock_mark_bar(k: RoundKit, wide: float, tall: float, depth: float, at: Vector3, roll_deg: float, tint: Color) -> void:
	# Compact raised beveled hour tick (open back against dial -> 10 tris per mark)
	var hw: float = wide * 0.5
	var hh: float = tall * 0.5
	var tw: float = hw * 0.78
	var th: float = hh * 0.84
	k.frame = k.frame * RoundKit.pose(at, Vector3(0.0, 0.0, roll_deg))
	var rows: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(-hw, -hh, 0.0), Vector3(hw, -hh, 0.0), Vector3(hw, hh, 0.0), Vector3(-hw, hh, 0.0)]),
		PackedVector3Array([Vector3(-tw, -th, depth), Vector3(tw, -th, depth), Vector3(tw, th, depth), Vector3(-tw, th, depth)]),
		PackedVector3Array([Vector3(0.0, 0.0, depth), Vector3(0.0, 0.0, depth), Vector3(0.0, 0.0, depth), Vector3(0.0, 0.0, depth)]),
	]
	k.skin(rows, [tint, tint, tint], true)


static func clock_base_mesh(size: Vector2, tall: float) -> ArrayMesh:
	return RoundKit.made(_dim_key("gift_clock_base_r2", size, tall), func(k: RoundKit) -> void:
		var head_y: float = tall - 1.00
		var head_bot: float = head_y - 0.54
		var hx: float = size.x * 0.48
		var hz: float = size.y * 0.48

		# Sculpted stepped stone foot with clearly rounded corners and rolled moldings
		var foot_tiers: Array[Array] = [
			[0.00, hx * 1.00, hz * 1.00, 0.24, STONE_LOW],
			[0.18, hx * 1.00, hz * 1.00, 0.24, STONE_MID],
			[0.24, hx * 0.92, hz * 0.92, 0.23, STONE_TOP],
			[0.27, hx * 0.80, hz * 0.80, 0.20, STONE_MID],
			[0.41, hx * 0.78, hz * 0.78, 0.20, STONE_TOP],
			[0.46, hx * 0.68, hz * 0.68, 0.18, STONE_MID],
			[0.49, hx * 0.60, hz * 0.60, 0.15, WOOD_MID],
			[0.82, hx * 0.58, hz * 0.58, 0.15, WOOD_WARM],
			[0.85, hx * 0.67, hz * 0.67, 0.18, STONE_MID],
			[0.92, hx * 0.65, hz * 0.65, 0.18, STONE_TOP],
			[0.96, hx * 0.52, hz * 0.52, 0.16, STONE_TOP],
		]
		var f_rows: Array[PackedVector3Array] = []
		var f_tints: Array[Color] = []
		for t: Array in foot_tiers:
			f_rows.append(_rounded_rect_ring(0.0, float(t[0]), 0.0, float(t[1]), float(t[2]), float(t[3]), 3))
			f_tints.append(t[4])
		var f_cap := PackedVector3Array()
		for _i: int in 12:
			f_cap.append(Vector3(0.0, 0.96, 0.0))
		f_rows.append(f_cap)
		f_tints.append(STONE_TOP)
		k.skin(f_rows, f_tints, true)

		# Turned post from y = 0.92 up to head_bot
		var mid_y: float = lerpf(0.92, head_bot, 0.48)
		var post: Array[Vector2] = [
			Vector2(0.32, 0.93),
			Vector2(0.28, 0.99),
			Vector2(0.21, 1.09),
			Vector2(0.24, 1.14),
			Vector2(0.19, 1.19),
			Vector2(0.175, mid_y - 0.08),
			Vector2(0.225, mid_y),
			Vector2(0.17, mid_y + 0.08),
			Vector2(0.16, head_bot - 0.24),
			Vector2(0.22, head_bot - 0.14),
			Vector2(0.32, head_bot - 0.04),
			Vector2(0.38, head_bot + 0.02),
			Vector2(0.0, head_bot + 0.02),
		]
		var post_tints: Array[Color] = [
			STONE_MID, WOOD_DARK, WOOD_MID, BRASS_MID, WOOD_MID,
			WOOD_WARM, BRASS_HI, WOOD_WARM, WOOD_MID, BRASS_MID,
			WOOD_DARK, STONE_TOP, STONE_LOW
		]
		k.lathe(post, post_tints, Vector3.ZERO, Vector3.ZERO, 12))


static func clock_head_mesh() -> ArrayMesh:
	return RoundKit.made("gift_clock_head_r2", func(k: RoundKit) -> void:
		# Clearly rounded-corner clock housing + integrated rolled brass collar & cornice
		var body_tiers: Array[Array] = [
			[-0.54, 0.44, 0.18, BRASS_LOW],
			[-0.51, 0.55, 0.22, BRASS_MID],
			[-0.46, 0.55, 0.22, BRASS_HI],
			[-0.43, 0.51, 0.20, WOOD_MID],
			[-0.36, 0.525, 0.20, WOOD_WARM],
			[0.36, 0.525, 0.20, WOOD_WARM],
			[0.44, 0.50, 0.20, WOOD_MID],
			[0.47, 0.56, 0.22, BRASS_MID],
			[0.52, 0.57, 0.22, BRASS_HI],
			[0.55, 0.54, 0.21, BRASS_LOW],
		]
		var b_rows: Array[PackedVector3Array] = []
		var b_tints: Array[Color] = []
		var bot_cap := PackedVector3Array()
		for _i: int in 12:
			bot_cap.append(Vector3(0.0, -0.54, 0.0))
		b_rows.append(bot_cap)
		b_tints.append(BRASS_LOW)
		for t: Array in body_tiers:
			var hw: float = float(t[1])
			b_rows.append(_rounded_rect_ring(0.0, float(t[0]), 0.0, hw, hw, float(t[2]), 3))
			b_tints.append(t[3])
		k.skin(b_rows, b_tints, true)

		# Soft curved bell-shaped roof following the same rounded-square contour
		var roof_tiers: Array[Array] = [
			[0.54, 0.57, 0.22, BRASS_LOW],
			[0.59, 0.52, 0.21, BRASS_MID],
			[0.66, 0.42, 0.19, BRASS_HI],
			[0.73, 0.29, 0.14, BRASS_HI],
			[0.79, 0.16, 0.08, BRASS_MID],
			[0.84, 0.07, 0.035, BRASS_LOW],
		]
		var r_rows: Array[PackedVector3Array] = []
		var r_tints: Array[Color] = []
		for tier: Array in roof_tiers:
			var hw: float = float(tier[1])
			r_rows.append(_rounded_rect_ring(0.0, float(tier[0]), 0.0, hw, hw, float(tier[2]), 3))
			r_tints.append(tier[3])
		var apex := PackedVector3Array()
		for _i: int in 12:
			apex.append(Vector3(0.0, 0.87, 0.0))
		r_rows.append(apex)
		r_tints.append(BRASS_HI)
		k.skin(r_rows, r_tints, true)
		# Finial ball on top (top at +0.99 -> world tall - 0.01)
		k.ball(Vector3(0.16, 0.16, 0.16), BRASS_HI, Vector3(0.0, 0.92, 0.0), Vector3.ZERO, 8)

		# On each of the 4 faces: rolled brass rim + raised hour marks (larger at 12/3/6/9) + center cap
		for side: int in 4:
			var base_frame: Transform3D = RoundKit.pose(Vector3.ZERO, Vector3(0.0, side * 90.0, 0.0))
			k.frame = base_frame
			# Rolled brass bezel ring round the dial
			k.ring(0.415, 0.042, BRASS_HI, Vector3(0.0, 0.0, 0.525), Vector3(90.0, 0.0, 0.0), 14)
			# Center brass boss cap
			k.ball(Vector3(0.082, 0.082, 0.048), BRASS_HI, Vector3(0.0, 0.0, 0.575), Vector3.ZERO, 6)
			# 12 raised hour marks (standing proud of the dial face at z = 0.536)
			for i: int in 12:
				k.frame = base_frame
				var ang: float = TAU * float(i) / 12.0
				var radial := Vector2(sin(ang), cos(ang))
				var is_cardinal: bool = (i % 3 == 0)
				var dist: float = 0.335 if is_cardinal else 0.35
				var m_w: float = 0.052 if is_cardinal else 0.028
				var m_h: float = 0.102 if is_cardinal else 0.054
				_clock_mark_bar(k, m_w, m_h, 0.024, Vector3(radial.x * dist, radial.y * dist, 0.536), -rad_to_deg(ang), INK)
		k.frame = Transform3D.IDENTITY)


static func clock_dial_mesh() -> ArrayMesh:
	return RoundKit.made("gift_clock_dial_r2", func(k: RoundKit) -> void:
		# Clean flat disc facing +Z (material swapped by _light)
		k.can(0.405, 0.405, 0.030, PLASTER_HI, Vector3(0.0, 0.0, -0.015), Vector3(90.0, 0.0, 0.0), 16, 0.004))


static func clock_hand_mesh(is_hour: bool) -> ArrayMesh:
	var key: String = "gift_clock_hand_hour" if is_hour else "gift_clock_hand_min"
	return RoundKit.made(key, func(k: RoundKit) -> void:
		if is_hour:
			# Broad tapered spade-shaped hour hand with short counterweight tail
			var pts: Array[Array] = [
				[-0.07, 0.022],
				[0.0, 0.042],
				[0.14, 0.048],
				[0.19, 0.062],
				[0.255, 0.006],
			]
			_shaped_hand(k, pts, 0.018, INK)
		else:
			# Longer slender lance-shaped minute hand with counterweight tail
			var pts: Array[Array] = [
				[-0.085, 0.018],
				[0.0, 0.030],
				[0.26, 0.026],
				[0.36, 0.005],
			]
			_shaped_hand(k, pts, 0.016, INK))


static func _shaped_hand(k: RoundKit, profile: Array[Array], thick: float, tint: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Array in profile:
		var y: float = float(step[0])
		var hw: float = float(step[1])
		var hz: float = thick * 0.5
		rows.append(PackedVector3Array([
			Vector3(-hw, y, 0.0),
			Vector3(0.0, y, hz),
			Vector3(hw, y, 0.0),
			Vector3(0.0, y, -hz),
		]))
	var bot_cap := PackedVector3Array()
	var top_cap := PackedVector3Array()
	var y0: float = float(profile[0][0]) - 0.01
	var y1: float = float(profile[-1][0]) + 0.01
	for _i: int in 4:
		bot_cap.append(Vector3(0.0, y0, 0.0))
		top_cap.append(Vector3(0.0, y1, 0.0))
	rows.push_front(bot_cap)
	rows.append(top_cap)
	k.skin(rows, [tint], true)


# --- 5. Bram's Bay -------------------------------------------------------------
# Round timber posts with braces, roof of overlapping curved sheets (over bench only),
# worn workbench with a real vise, hammer and spanner, barrel with hoops, lamp on hook.

static func bay_hook_bend(size: Vector2, tall: float) -> Vector3:
	return Vector3(0.0, tall - 0.39, size.y * 0.04 + 0.04)


static func bay_static_mesh(size: Vector2, tall: float) -> ArrayMesh:
	return RoundKit.made(_dim_key("gift_bay_static", size, tall), func(k: RoundKit) -> void:
		var hx: float = size.x * 0.5 - 0.14
		var hz: float = size.y * 0.5 - 0.14
		var post_h: float = tall - 0.18

		# Rounded stone floor pad
		k.box(Vector3(size.x - 0.02, 0.07, size.y - 0.02), STONE_MID, Vector3(0.0, 0.035, 0.0), Vector3.ZERO, 0.08, 0.025)

		# Four round timber posts on stone boots + diagonal knee braces
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var px: float = sx * hx
				var pz: float = sz * hz
				# Stone post boot
				k.can(0.115, 0.095, 0.14, STONE_TOP, Vector3(px, 0.06, pz), Vector3.ZERO, 10, 0.015)
				# Round timber post
				k.can(0.082, 0.074, post_h - 0.08, WOOD_DARK, Vector3(px, 0.14, pz), Vector3.ZERO, 10, 0.012)
				# Diagonal knee brace along Z
				var bz_dir: float = -sz
				k.rod(Vector3(px, post_h - 0.56, pz), Vector3(px, post_h - 0.08, pz + bz_dir * 0.44), 0.042, WOOD_MID, 6)
				# Diagonal knee brace along X (inward)
				var bx_dir: float = -sx
				k.rod(Vector3(px, post_h - 0.52, pz), Vector3(px + bx_dir * 0.40, post_h - 0.08, pz), 0.040, WOOD_MID, 6)

		# Side eaves beams & back beam
		for sx: float in [-1.0, 1.0]:
			k.rod(Vector3(sx * hx, post_h - 0.04, -hz - 0.06), Vector3(sx * hx, post_h - 0.04, hz + 0.06), 0.062, WOOD_DARK, 8)
		k.rod(Vector3(-hx - 0.05, post_h - 0.04, -hz), Vector3(hx + 0.05, post_h - 0.04, -hz), 0.062, WOOD_DARK, 8)
		# Mid purlin under the front edge of the half-roof
		var roof_front_z: float = size.y * 0.04
		var roof_back_z: float = -size.y * 0.48
		k.rod(Vector3(-hx - 0.04, post_h - 0.04, roof_front_z), Vector3(hx + 0.04, post_h - 0.04, roof_front_z), 0.055, WOOD_DARK, 8)

		# Front timber fascia board for the brass plate (+Z side)
		k.box(Vector3(size.x - 0.04, 0.25, 0.095), WOOD_WARM, Vector3(0.0, tall - 0.22, hz), Vector3.ZERO, 0.03, 0.018)

		# Roof of overlapping curved sheets (covers the bench half only!)
		var sheets: int = 7
		var total_w: float = size.x - 0.06
		var sheet_w: float = total_w / float(sheets) * 1.12
		var sheet_tints: Array[Color] = [ROOF_HI, ROOF_MID, ROOF_LOW, ROOF_MID]
		for s: int in sheets:
			var cx: float = lerpf(-total_w * 0.5 + sheet_w * 0.46, total_w * 0.5 - sheet_w * 0.46, float(s) / float(sheets - 1))
			var lift: float = (0.014 if s % 2 == 1 else 0.0)
			_curved_roof_sheet(k, cx, sheet_w, roof_back_z, roof_front_z, tall - 0.14 + lift, tall - 0.02 + lift, sheet_tints[s % sheet_tints.size()])
		# Rounded ridge cap along the front lip of the half-roof
		k.rod(Vector3(-total_w * 0.5, tall - 0.01, roof_front_z), Vector3(total_w * 0.5, tall - 0.01, roof_front_z), 0.042, ROOF_LOW, 8)

		# Worn workbench at the back (-Z)
		var bench_z: float = -hz + 0.34
		var bench_w: float = size.x * 0.82
		var bench_d: float = 0.68
		var bench_top_y: float = 0.82
		# Thick worn slab top (lighter worn center planks)
		_bowed_plank(k, bench_w, 0.095, bench_d * 0.48, Vector3(0.0, bench_top_y, bench_z - bench_d * 0.24), 0.005, WOOD_WARM, WOOD_WORN)
		_bowed_plank(k, bench_w, 0.095, bench_d * 0.48, Vector3(0.0, bench_top_y, bench_z + bench_d * 0.24), 0.008, WOOD_WORN, PLASTER_MID)
		# Four stout bench legs + lower shelf
		var leg_x: float = bench_w * 0.43
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				k.box(Vector3(0.095, 0.72, 0.095), WOOD_DARK, Vector3(sx * leg_x, 0.42, bench_z + sz * (bench_d * 0.36)), Vector3.ZERO, 0.02, 0.012)
		k.box(Vector3(bench_w * 0.88, 0.055, bench_d * 0.72), WOOD_MID, Vector3(0.0, 0.24, bench_z), Vector3.ZERO, 0.02, 0.012)

		# Real vise on the front-left of the workbench
		var vx: float = -bench_w * 0.31
		var vz: float = bench_z + bench_d * 0.28
		var vy: float = bench_top_y + 0.048
		# Cast-iron base plate & fixed jaw
		k.box(Vector3(0.24, 0.04, 0.26), IRON_MID, Vector3(vx, vy + 0.02, vz - 0.02), Vector3.ZERO, 0.02, 0.01)
		k.box(Vector3(0.20, 0.16, 0.09), IRON_HI, Vector3(vx, vy + 0.10, vz - 0.08), Vector3.ZERO, 0.02, 0.012)
		# Sliding front jaw
		k.box(Vector3(0.20, 0.16, 0.075), IRON_HI, Vector3(vx, vy + 0.10, vz + 0.09), Vector3.ZERO, 0.02, 0.012)
		# Steel jaw grip plates
		k.box(Vector3(0.21, 0.055, 0.025), STEEL_HI, Vector3(vx, vy + 0.155, vz - 0.03), Vector3.ZERO, 0.008, 0.006)
		k.box(Vector3(0.21, 0.055, 0.025), STEEL_HI, Vector3(vx, vy + 0.155, vz + 0.048), Vector3.ZERO, 0.008, 0.006)
		# Twin steel guide rods + threaded screw + T-handle with ball ends
		for gx: float in [-0.055, 0.055]:
			k.rod(Vector3(vx + gx, vy + 0.07, vz - 0.12), Vector3(vx + gx, vy + 0.07, vz + 0.13), 0.014, STEEL_MID, 6)
		k.rod(Vector3(vx, vy + 0.10, vz - 0.10), Vector3(vx, vy + 0.10, vz + 0.21), 0.022, STEEL_HI, 8)
		k.ball(Vector3(0.058, 0.058, 0.058), IRON_LOW, Vector3(vx, vy + 0.10, vz + 0.21), Vector3.ZERO, 8)
		k.rod(Vector3(vx - 0.13, vy + 0.05, vz + 0.21), Vector3(vx + 0.13, vy + 0.15, vz + 0.21), 0.012, STEEL_HI, 6)
		k.ball(Vector3(0.036, 0.036, 0.036), BRASS_HI, Vector3(vx - 0.13, vy + 0.05, vz + 0.21), Vector3.ZERO, 6)
		k.ball(Vector3(0.036, 0.036, 0.036), BRASS_HI, Vector3(vx + 0.13, vy + 0.15, vz + 0.21), Vector3.ZERO, 6)

		# Hammer resting on the workbench
		var hm := Vector3(0.18, vy + 0.026, bench_z + 0.04)
		k.frame = RoundKit.pose(hm, Vector3(0.0, 28.0, 0.0))
		k.tube([Vector3(-0.18, 0.0, 0.0), Vector3(0.0, 0.005, 0.0), Vector3(0.16, 0.0, 0.0)], 0.020, WOOD_MID, 6, 0.82)
		k.box(Vector3(0.075, 0.055, 0.135), STEEL_LOW, Vector3(0.15, 0.01, 0.0), Vector3.ZERO, 0.016, 0.01)
		k.can(0.028, 0.028, 0.04, STEEL_HI, Vector3(0.15, 0.01, 0.055), Vector3(90.0, 0.0, 0.0), 8, 0.005)
		k.box(Vector3(0.05, 0.028, 0.06), STEEL_MID, Vector3(0.15, 0.01, -0.08), Vector3(-16.0, 0.0, 0.0), 0.01, 0.008)
		k.frame = Transform3D.IDENTITY

		# Spanner (wrench) resting beside the hammer
		var sp := Vector3(0.54, vy + 0.016, bench_z - 0.02)
		k.frame = RoundKit.pose(sp, Vector3(0.0, -35.0, 0.0))
		k.box(Vector3(0.32, 0.022, 0.046), STEEL_HI, Vector3.ZERO, Vector3.ZERO, 0.012, 0.006)
		# Open crescent jaws at both ends
		for ex: float in [-0.175, 0.175]:
			k.box(Vector3(0.07, 0.026, 0.032), STEEL_MID, Vector3(ex, 0.0, 0.034), Vector3(0.0, ex * 45.0, 0.0), 0.01, 0.005)
			k.box(Vector3(0.07, 0.026, 0.032), STEEL_MID, Vector3(ex, 0.0, -0.034), Vector3(0.0, -ex * 45.0, 0.0), 0.01, 0.005)
		k.frame = Transform3D.IDENTITY

		# Wooden barrel with raised iron hoops in the front-right corner
		var bx: float = size.x * 0.30
		var bz: float = size.y * 0.21
		var barrel_line: Array[Vector2] = [
			Vector2(0.0, 0.06),
			Vector2(0.24, 0.06),
			Vector2(0.285, 0.22),
			Vector2(0.30, 0.36),
			Vector2(0.285, 0.50),
			Vector2(0.245, 0.64),
			Vector2(0.22, 0.64),
			Vector2(0.215, 0.60),
			Vector2(0.0, 0.60),
		]
		var barrel_tints: Array[Color] = [
			WOOD_DARK, WOOD_DARK, WOOD_MID, WOOD_WARM, WOOD_MID,
			WOOD_DARK, WOOD_DARK, WOOD_MID, WOOD_MID
		]
		k.lathe(barrel_line, barrel_tints, Vector3(bx, 0.0, bz), Vector3.ZERO, 14)
		# Three dark iron hoops around the barrel
		k.ring(0.268, 0.016, IRON_LOW, Vector3(bx, 0.16, bz), Vector3.ZERO, 14)
		k.ring(0.304, 0.016, IRON_LOW, Vector3(bx, 0.36, bz), Vector3.ZERO, 14)
		k.ring(0.268, 0.016, IRON_LOW, Vector3(bx, 0.55, bz), Vector3.ZERO, 14)

		# Iron mounting strap & J-hook attached directly to the front roof purlin beam
		var hook_y: float = post_h - 0.04
		k.ring(0.064, 0.015, IRON_LOW, Vector3(0.0, hook_y, roof_front_z), Vector3(0.0, 0.0, 90.0), 10)
		var hook_curve: Array[Vector3] = [
			Vector3(0.0, hook_y - 0.05, roof_front_z),
			Vector3(0.0, hook_y - 0.13, roof_front_z),
			bay_hook_bend(size, tall),
			Vector3(0.0, hook_y - 0.14, roof_front_z + 0.07),
		]
		k.tube(hook_curve, 0.015, IRON_MID, 6))


static func _curved_roof_sheet(k: RoundKit, cx: float, width: float, z_back: float, z_front: float, y_back: float, y_front: float, tint: Color) -> void:
	var cols: int = 5
	var z_steps: int = 4
	var rows: Array[PackedVector3Array] = []
	var tints: Array[Color] = []
	for iz: int in z_steps + 1:
		var uz: float = float(iz) / z_steps
		var z: float = lerpf(z_back, z_front, uz)
		var base_y: float = lerpf(y_back, y_front, uz) + sin(uz * PI) * 0.055
		var row := PackedVector3Array()
		for ix: int in cols + 1:
			var ux: float = float(ix) / cols
			var x: float = cx + (ux - 0.5) * width
			# Gentle convex arch across the sheet width
			var arch: float = sin(ux * PI) * 0.042
			row.append(Vector3(x, base_y + arch, z))
		rows.append(row)
		tints.append(tint.lerp(ROOF_HI, uz * 0.25))
	k.cloth(rows, func(r: int, _c: int) -> Color: return tints[r % tints.size()])


static func bay_hook_lamp_mesh() -> ArrayMesh:
	return RoundKit.made("gift_bay_hook_lamp_r2", func(k: RoundKit) -> void:
		# Suspension ring & iron stem hanging from the roof-beam hook
		k.ring(0.032, 0.011, IRON_MID, Vector3.ZERO, Vector3(90, 0, 0), 8)
		k.rod(Vector3(0.0, -0.02, 0.0), Vector3(0.0, -0.32, 0.0), 0.014, IRON_MID, 6)
		# Small curved lantern hat + cage frame around glass at y = -0.44
		var hat: Array[Vector2] = [
			Vector2(0.0, -0.34),
			Vector2(0.15, -0.34),
			Vector2(0.10, -0.29),
			Vector2(0.04, -0.26),
			Vector2(0.0, -0.25),
		]
		k.lathe(hat, [BRASS_LOW, BRASS_MID, BRASS_HI, BRASS_HI, BRASS_HI], Vector3.ZERO, Vector3.ZERO, 12)
		k.ring(0.092, 0.011, IRON_HI, Vector3(0.0, -0.53, 0.0), Vector3.ZERO, 10)
		for i: int in 4:
			var ang: float = i * PI * 0.5
			var ca: float = cos(ang)
			var sa: float = sin(ang)
			k.rod(Vector3(ca * 0.095, -0.34, sa * 0.095), Vector3(ca * 0.092, -0.53, sa * 0.092), 0.009, IRON_MID, 5))


# --- 6. Tram Shelter -----------------------------------------------------------
# Soft plastered walls with a timber edge, gently curved roof, padded bench,
# small cast-iron stove for the kettle. East wall (+X) stays low so camera sees in.

static func shelter_static_mesh(size: Vector2, tall: float) -> ArrayMesh:
	return RoundKit.made(_dim_key("gift_shelter_static_r3", size, tall), func(k: RoundKit) -> void:
		var hx: float = size.x * 0.5
		var hz: float = size.y * 0.5
		var roof_eave_y: float = tall - 0.16
		var wall_h: float = roof_eave_y - 0.05
		var wall_z: float = -hz + 0.09
		var side_d: float = size.y * 0.62
		var side_cz: float = -hz + side_d * 0.5 + 0.04
		var post_front_z: float = side_cz + side_d * 0.5 - 0.02

		# Stone platform base
		k.box(Vector3(size.x - 0.02, 0.10, size.y - 0.02), STONE_MID, Vector3(0.0, 0.05, 0.0), Vector3.ZERO, 0.08, 0.03)

		# Soft plastered back wall (-Z) reaching cleanly up into the curved roof with zero gap
		k.box(Vector3(size.x - 0.14, wall_h, 0.13), PLASTER_HI, Vector3(0.0, 0.08 + wall_h * 0.5, wall_z), Vector3.ZERO, 0.04, 0.025)

		# Soft plastered west wall (-X, full height meeting the roof)
		k.box(Vector3(0.13, wall_h, side_d), PLASTER_MID, Vector3(-hx + 0.09, 0.08 + wall_h * 0.5, side_cz), Vector3.ZERO, 0.04, 0.025)
		# Soft plastered east wall (+X, LOW so camera can see in!)
		var low_h: float = 0.66
		k.box(Vector3(0.13, low_h, side_d), PLASTER_MID, Vector3(hx - 0.09, 0.08 + low_h * 0.5, side_cz), Vector3.ZERO, 0.04, 0.025)
		# Timber cap rail along top of the low east wall
		k.box(Vector3(0.17, 0.065, side_d), WOOD_WARM, Vector3(hx - 0.09, 0.08 + low_h + 0.02, side_cz), Vector3.ZERO, 0.03, 0.02)

		# Timber edge framing posts, wainscoting skirt, and back cross-beam
		for sx: float in [-1.0, 1.0]:
			k.can(0.068, 0.064, roof_eave_y - 0.04, WOOD_DARK, Vector3(sx * (hx - 0.08), 0.08, wall_z), Vector3.ZERO, 8, 0.012)
			k.can(0.066, 0.062, roof_eave_y - 0.04, WOOD_DARK, Vector3(sx * (hx - 0.08), 0.08, post_front_z), Vector3.ZERO, 8, 0.012)
		# Base timber skirt along back & west wall
		k.box(Vector3(size.x - 0.10, 0.14, 0.16), WOOD_MID, Vector3(0.0, 0.16, wall_z), Vector3.ZERO, 0.03, 0.015)
		k.box(Vector3(0.16, 0.14, side_d + 0.02), WOOD_MID, Vector3(-hx + 0.09, 0.16, side_cz), Vector3.ZERO, 0.03, 0.015)
		# Timber cross-beam across the middle of the back wall + top wall-plate sealing the roof seam
		k.box(Vector3(size.x - 0.10, 0.11, 0.17), WOOD_DARK, Vector3(0.0, 1.16, wall_z), Vector3.ZERO, 0.025, 0.014)
		k.box(Vector3(size.x - 0.08, 0.11, 0.17), WOOD_DARK, Vector3(0.0, roof_eave_y - 0.01, wall_z), Vector3.ZERO, 0.025, 0.014)
		# Center vertical timber stud on the back exterior for warmth and structure
		k.box(Vector3(0.10, wall_h - 0.14, 0.055), WOOD_MID, Vector3(0.0, 0.14 + (wall_h - 0.14) * 0.5, wall_z - 0.06), Vector3.ZERO, 0.02, 0.012)

		# Front timber fascia lintel lowered cleanly below the roof eave so the plate is 100% visible
		k.box(Vector3(size.x - 0.06, 0.22, 0.095), WOOD_WARM, Vector3(0.0, tall - 0.36, post_front_z), Vector3.ZERO, 0.028, 0.016)
		# Upper tie beam between the front posts right under the roof eave
		k.rod(Vector3(-hx + 0.08, roof_eave_y - 0.02, post_front_z), Vector3(hx - 0.08, roof_eave_y - 0.02, post_front_z), 0.042, WOOD_DARK, 6)

		# Gently curved barrel-vaulted terracotta roof (front eave stays well clear of the lowered plate)
		var rz_back: float = -hz + 0.01
		var rz_front: float = post_front_z + 0.10
		var roof_w: float = size.x + 0.02
		var r_rows: Array[PackedVector3Array] = []
		var r_tints: Array[Color] = []
		var arc_steps: int = 8
		var x_steps: int = 6
		for iz: int in arc_steps + 1:
			var uz: float = float(iz) / arc_steps
			var z: float = lerpf(rz_back, rz_front, uz)
			var y: float = roof_eave_y + sin(uz * PI) * 0.16
			var row := PackedVector3Array()
			for ix: int in x_steps + 1:
				var ux: float = float(ix) / x_steps
				var x: float = (ux - 0.5) * roof_w
				row.append(Vector3(x, y, z))
			r_rows.append(row)
			r_tints.append(ROOF_LOW.lerp(ROOF_HI, sin(uz * PI)))
		k.cloth(r_rows, func(r: int, _c: int) -> Color: return r_tints[r % r_tints.size()])
		# Curved roof eaves trim rods (front and back)
		k.rod(Vector3(-roof_w * 0.5, roof_eave_y, rz_front), Vector3(roof_w * 0.5, roof_eave_y, rz_front), 0.032, WOOD_DARK, 8)
		k.rod(Vector3(-roof_w * 0.5, roof_eave_y, rz_back), Vector3(roof_w * 0.5, roof_eave_y, rz_back), 0.032, WOOD_DARK, 8)
		# Subtle curved gable end-caps on left & right of roof arch
		for sx: float in [-1.0, 1.0]:
			var arch_pts: Array[Vector3] = []
			for iz: int in 5:
				var uz: float = float(iz) / 4.0
				arch_pts.append(Vector3(sx * (hx - 0.05), (roof_eave_y - 0.01) + sin(uz * PI) * 0.155, lerpf(rz_back, rz_front, uz)))
			k.tube(arch_pts, 0.032, WOOD_DARK, 6)

		# Padded bench on the right (+X) side
		var bx: float = 0.36
		var bz: float = -hz + 0.42
		for lx: float in [-0.46, 0.46]:
			k.box(Vector3(0.08, 0.34, 0.42), WOOD_DARK, Vector3(bx + lx, 0.25, bz), Vector3.ZERO, 0.025, 0.012)
		k.box(Vector3(1.16, 0.07, 0.48), WOOD_MID, Vector3(bx, 0.41, bz), Vector3.ZERO, 0.03, 0.015)
		k.box(Vector3(1.12, 0.11, 0.46), CUSHION_HI, Vector3(bx, 0.49, bz + 0.01), Vector3.ZERO, 0.07, 0.045)
		for tx: float in [-0.32, 0.0, 0.32]:
			k.ball(Vector3(0.036, 0.018, 0.036), CUSHION_LOW, Vector3(bx + tx, 0.545, bz + 0.01), Vector3.ZERO, 6)
		k.box(Vector3(1.08, 0.22, 0.10), CUSHION_HI, Vector3(bx, 0.72, wall_z + 0.12), Vector3.ZERO, 0.06, 0.04)

		# Small cast-iron stove for the kettle (kettle sits at shelf + (0, 0.88, 0))
		var shelf := Vector3(-0.62, 0.0, 0.05)
		for fx: float in [-0.21, 0.21]:
			for fz: float in [-0.21, 0.21]:
				k.can(0.05, 0.04, 0.14, IRON_LOW, shelf + Vector3(fx, 0.09, fz), Vector3.ZERO, 6, 0.01)
		k.box(Vector3(0.56, 0.60, 0.54), IRON_MID, shelf + Vector3(0.0, 0.51, 0.0), Vector3.ZERO, 0.09, 0.04)
		k.box(Vector3(0.32, 0.28, 0.045), IRON_HI, shelf + Vector3(0.0, 0.48, 0.27), Vector3.ZERO, 0.035, 0.015)
		k.ball(Vector3(0.045, 0.045, 0.045), BRASS_HI, shelf + Vector3(0.11, 0.48, 0.305), Vector3.ZERO, 6)
		k.box(Vector3(0.64, 0.075, 0.62), IRON_HI, shelf + Vector3(0.0, 0.84, 0.0), Vector3.ZERO, 0.07, 0.025)
		k.ring(0.17, 0.018, IRON_LOW, shelf + Vector3(0.0, 0.88, 0.0), Vector3.ZERO, 12)
		var strap := shelf + Vector3(-0.16, 1.45, -0.26)
		# The roof's own curve at the pipe's depth, so the pipe reaches it.
		var flue_top := Vector3(strap.x, roof_eave_y + sin(inverse_lerp(-hz + 0.01, post_front_z + 0.10, strap.z) * PI) * 0.16, strap.z)
		var flue: Array[Vector3] = RoundKit.curve([
			shelf + Vector3(-0.14, 0.86, -0.18),
			strap,
			flue_top,
		], 3)
		k.tube(flue, 0.052, IRON_LOW, 8)
		k.ring(0.058, 0.015, IRON_HI, strap, Vector3.ZERO, 10)
		k.rod(Vector3(-hx + 0.09, strap.y, strap.z), strap + Vector3.LEFT * 0.055, 0.023, IRON_MID)
		k.ring(0.068, 0.016, IRON_HI, shelf + Vector3(-0.16, 0.90, -0.19), Vector3.ZERO, 8)

		# Small brass ceiling lantern canopy & frame over the bench (glass is separate in _heads)
		var lamp_pos := Vector3(0.38, tall - 0.34, -hz + 0.36)
		k.rod(Vector3(lamp_pos.x, roof_eave_y - 0.03, wall_z), lamp_pos + Vector3.UP * 0.15, 0.026, IRON_MID)
		k.can(0.09, 0.05, 0.10, BRASS_MID, lamp_pos + Vector3.UP * 0.065, Vector3.ZERO, 8, 0.012)
		for side: float in [-1.0, 1.0]:
			var rib := lamp_pos + Vector3(side * 0.08, 0.0, 0.0)
			k.rod(rib + Vector3.UP * 0.075, rib + Vector3.DOWN * 0.07, 0.01, IRON_HI, 6)
		k.ring(0.085, 0.010, IRON_HI, lamp_pos + Vector3(0.0, -0.07, 0.0), Vector3.ZERO, 10))


# --- 7. Scaffold ---------------------------------------------------------------
# Round poles tied with rope, plank floor, and the gift under one continuous sheet
# with deep folds and an uneven hem. Scales cleanly to every gift size.

static func scaffold_mesh(size: Vector2, tall: float) -> ArrayMesh:
	return RoundKit.made(_dim_key("gift_scaffold_r3", size, tall), func(k: RoundKit) -> void:
		var min_w: float = minf(size.x, size.y)
		var pole_r: float = clampf(min_w * 0.055, 0.020, 0.044)
		var rail_r: float = pole_r * 0.78
		var inset: float = maxf(pole_r + 0.02, 0.055)
		var hx: float = maxf(size.x * 0.5 - inset, 0.04)
		var hz: float = maxf(size.y * 0.5 - inset, 0.04)

		# Four round wooden poles (6 sides saves tris on thin poles)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				k.can(pole_r, pole_r * 0.92, tall, WOOD_MID, Vector3(sx * hx, 0.0, sz * hz), Vector3.ZERO, 6, pole_r * 0.25)

		# Horizontal ledger poles at mid and upper levels + rope lashings at every corner
		var levels: Array[float] = [tall * 0.50, tall * 0.90]
		if tall > 3.2:
			levels = [tall * 0.36, tall * 0.66, tall * 0.92]
		var floor_y: float = levels[0]

		for y: float in levels:
			for sz: float in [-1.0, 1.0]:
				k.rod(Vector3(-hx - pole_r * 0.9, y, sz * hz), Vector3(hx + pole_r * 0.9, y, sz * hz), rail_r, WOOD_WARM, 5)
			for sx: float in [-1.0, 1.0]:
				k.rod(Vector3(sx * hx, y + rail_r * 0.6, -hz - pole_r * 0.9), Vector3(sx * hx, y + rail_r * 0.6, hz + pole_r * 0.9), rail_r, WOOD_WARM, 5)
			# Compact criss-cross rope lashings at all 4 corner joints
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var joint := Vector3(sx * hx, y + rail_r * 0.25, sz * hz)
					k.ring(pole_r * 1.18, rail_r * 0.45, ROPE_HI, joint, Vector3(36.0, 45.0, 0.0), 6)
					k.ring(pole_r * 1.18, rail_r * 0.45, ROPE_LOW, joint, Vector3(-36.0, 45.0, 0.0), 6)

		# Diagonal cross-brace on back face (-Z) when tall enough
		if tall > 1.3 and size.x > 0.5:
			k.rod(Vector3(-hx, 0.08, -hz), Vector3(hx, floor_y, -hz), rail_r * 0.82, WOOD_DARK, 5)

		# Plank floor resting on the first ledger level (3–4 separate slightly staggered wooden planks)
		var plank_count: int = 3 if size.y < 1.2 else 4
		var floor_span_z: float = maxf(hz * 1.82, 0.10)
		var plank_d: float = floor_span_z / float(plank_count) * 0.84
		var plank_w: float = maxf(size.x - 0.08, 0.12)
		var plank_t: float = clampf(min_w * 0.04, 0.024, 0.046)
		for p: int in plank_count:
			var uz: float = (float(p) + 0.5) / float(plank_count) - 0.5
			var pz: float = uz * floor_span_z
			var stagger_x: float = (0.025 if p % 2 == 0 else -0.025) * minf(size.x, 1.0)
			var tint: Color = WOOD_WORN if p % 2 == 0 else WOOD_WARM
			k.box(Vector3(plank_w, plank_t, plank_d), tint, Vector3(stagger_x, floor_y + rail_r + plank_t * 0.65, pz), Vector3.ZERO, minf(plank_d * 0.35, 0.025), plank_t * 0.35)

		# The gift waiting under one continuous draped sheet strictly below the plank floor
		var sheet_h: float = minf(floor_y - 0.08, maxf(tall * 0.36, 0.32))
		var sheet_rx: float = maxf(hx * 0.78, 0.04)
		var sheet_rz: float = maxf(hz * 0.78, 0.04)
		_draped_sheet(k, sheet_rx, sheet_rz, sheet_h))


static func _draped_sheet(k: RoundKit, rx: float, rz: float, height: float) -> void:
	# Cloth draped over a statue: narrow shoulders widening to a wavy hem with 7-8 deep, uneven vertical folds
	# Uses per-column fold shading via k.cloth (no horizontal bands!)
	var v_steps: Array[float] = [0.0, 0.16, 0.34, 0.54, 0.72, 0.86, 0.95, 1.0]
	var sides: int = 32
	var rows: Array[PackedVector3Array] = []
	var col_tints: Array[Color] = []
	var fold_shadow: Color = SHEET_LOW.darkened(0.08)

	for j: int in sides:
		var mid_ang: float = TAU * (float(j) + 0.5) / float(sides)
		var fw_mid: float = sin(mid_ang * 7.0 + 0.4) * 0.50 + sin(mid_ang * 9.0 - 1.15) * 0.28 + cos(mid_ang * 4.0 + 0.85) * 0.22
		col_tints.append(fold_shadow.lerp(SHEET_HI, clampf(0.52 + fw_mid * 0.52, 0.0, 1.0)))

	for r: int in v_steps.size():
		var v: float = v_steps[r]
		var profile_r: float
		if v <= 0.86:
			profile_r = lerpf(1.12, 0.62, pow(v / 0.86, 0.95))
		else:
			profile_r = lerpf(0.62, 0.0, pow((v - 0.86) / 0.14, 1.35))
		var fold_amp: float = 0.07 + 0.24 * pow(1.0 - v, 0.85)
		var row := PackedVector3Array()
		for j: int in sides + 1:
			var ang: float = TAU * float(j % sides) / float(sides)
			var ca: float = cos(ang)
			var sa: float = sin(ang)
			# Soft organic oval-shoulder bulk underneath the cloth
			var fw: float = sin(ang * 7.0 + 0.4) * 0.50 + sin(ang * 9.0 - 1.15) * 0.28 + cos(ang * 4.0 + 0.85) * 0.22
			var folds: float = 1.0 + fold_amp * fw
			var px: float = ca * rx * profile_r * folds
			var pz: float = sa * rz * profile_r * folds
			# Wavy hem dipping at outward folds and lifting at inward creases (strictly >= 0.0)
			var hem_lift: float = pow(1.0 - v, 1.3) * clampf(0.032 - fw * 0.028, 0.0, 0.065) * minf(height, 1.1)
			var crown_lift: float = 0.035 * (1.0 - profile_r / 0.62) if v > 0.86 else 0.0
			var py: float = maxf(lerpf(0.0, height, v) + hem_lift + crown_lift, 0.0)
			row.append(Vector3(px, py, pz))
		rows.append(row)

	k.cloth(rows, func(_r: int, c: int) -> Color: return col_tints[c % sides])
