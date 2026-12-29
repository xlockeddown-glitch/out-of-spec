class_name SingingCaveArt
extends RefCounted
## Sculpted RoundKit meshes for the Singing Cave (slice 843): faceted crystal clusters,
## listening stones in ribbed knitted cozies, draped patterned curtains, cosy finds,
## Nana Bea's tea table, warm stone steps, timber gallery door, and vintage radio.

# Warm Mars & cozy den palette (no hex ending in 'cc' for SP 811)
const ROCK_HI := Color("#ad7d74")
const ROCK_MID := Color("#9a6a62")
const ROCK_LOW := Color("#734c50")
const ROCK_DEEP := Color("#4d333e")

const WOOD_HI := Color("#b36e48")
const WOOD_MID := Color("#935435")
const WOOD_DARK := Color("#663822")

const STONE_HI := Color("#b3c0c4")
const STONE_MID := Color("#96a6aa")
const STONE_LOW := Color("#6d7d82")

const BRASS_HI := Color("#e8bc5c")
const BRASS_MID := Color("#d8a540")
const BRASS_LOW := Color("#9c7228")

const CREAM_HI := Color("#fff5dc")
const CREAM_MID := Color("#f0dfbd")
const CREAM_LOW := Color("#d4be96")

const INK_HI := Color("#5c485a")
const INK_MID := Color("#453443")
const INK_LOW := Color("#2e222e")

const LACE_HI := Color("#73b07e")
const LACE_MID := Color("#5f9a6a")
const LACE_LOW := Color("#43734c")

const WOOL_HI := Color("#d66e90")
const WOOL_MID := Color("#c2577a")
const WOOL_LOW := Color("#8f3b58")

const STRIPE_SAGE := Color("#5a7f74")
const BERRY_HI := Color("#c95a6a")
const BERRY_LOW := Color("#963b48")
const BEAK_ORANGE := Color("#d97c42")
const SLATE_HI := Color("#6b97ba")
const SLATE_MID := Color("#557e9e")
const SLATE_LOW := Color("#3d5c75")
const GLASS_PALE := Color("#7d98a6")
const GLASS_SHINE := Color("#bfd6e0")
const STEP_WORN := Color("#b88c7e")
const CUFF_OAT := Color("#cbb492")
## The widest part of a listening stone, before it is drawn to size.
const PEBBLE_WAIST: float = 0.42
const TEA_HI := Color("#9e6a38")
const TEA_LOW := Color("#6e4520")
const DIAL_WARM := Color("#f5d998")


static func _tone(c: Color, delta: float) -> Color:
	return c.lightened(delta) if delta >= 0.0 else c.darkened(-delta)


# --- 1. Faceted Crystal Clusters & Rocky Feet ---------------------------------

## Faceted crystal cluster (bright upper/front faces, darker sides/base).
## Mesh uses vertex colors with white-based glow material_override so each cell rings independently.
static func crystal_cluster_mesh(tier: int, variant: int) -> ArrayMesh:
	var key: String = "cave_cryst_t%d_v%d_r4" % [tier, variant]
	return RoundKit.made(key, func(k: RoundKit) -> void:
		# tier: 0 = rim (<= 0.52 m), 1 = pillar mid (~1.18 m), 2 = back wall (~1.72 m)
		var max_h: float = 0.48 if tier == 0 else (1.18 if tier == 1 else 1.72)
		var spread_x: float = 0.58 if tier == 0 else 0.70
		var base_r: float = 0.115 if tier == 0 else (0.145 if tier == 1 else 0.175)
		var seed_i: int = variant * 17 + tier * 7

		# 5 distinct cluster archetypes: lone tall spire, low stubby bunch, twin leaning spires, wide asymmetric, tight trio
		var specs: Array[Array] = []
		match variant % 5:
			0:  # Tall lone spire + 2 tiny foot buds
				specs = [
					[-0.08, 0.08, 1.08, 1.08, 5.0, -7.0, 6],
					[0.42, 0.22, 0.42, 0.80, 18.0, -22.0, 5],
					[-0.44, 0.24, 0.34, 0.74, 22.0, 20.0, 5],
				]
			1:  # Low stubby chunky cluster (5 short thick crystals)
				specs = [
					[0.04, 0.14, 0.62, 1.24, 8.0, -6.0, 6],
					[-0.44, 0.18, 0.52, 1.12, 14.0, 18.0, 5],
					[0.48, 0.16, 0.48, 1.08, 16.0, -24.0, 6],
					[-0.18, 0.30, 0.36, 0.96, 24.0, 10.0, 5],
					[0.24, 0.28, 0.32, 0.88, 26.0, -14.0, 5],
				]
			2:  # Twin leaning spires + 2 low pups
				specs = [
					[-0.26, 0.12, 0.96, 0.95, 8.0, 15.0, 6],
					[0.30, 0.14, 0.84, 0.90, 10.0, -19.0, 6],
					[0.02, 0.26, 0.44, 0.78, 20.0, -4.0, 5],
					[-0.64, 0.22, 0.38, 0.72, 22.0, 28.0, 5],
				]
			3:  # Wide asymmetric sweep (off-center main + cascading side buds)
				specs = [
					[0.22, 0.10, 1.02, 1.02, 7.0, -10.0, 6],
					[-0.24, 0.16, 0.74, 0.88, 12.0, 12.0, 5],
					[-0.66, 0.22, 0.54, 0.82, 18.0, 26.0, 6],
					[0.64, 0.20, 0.46, 0.76, 20.0, -28.0, 5],
					[0.02, 0.30, 0.38, 0.74, 26.0, 4.0, 5],
				]
			_:  # Tight clustered trio + 1 side bud
				specs = [
					[-0.14, 0.10, 0.92, 1.06, 6.0, 8.0, 6],
					[0.26, 0.16, 0.68, 0.98, 14.0, -14.0, 5],
					[-0.46, 0.22, 0.48, 0.84, 18.0, 22.0, 5],
					[0.08, 0.28, 0.36, 0.78, 25.0, -8.0, 5],
				]

		for idx: int in specs.size():
			var sp: Array = specs[idx]
			var jx: float = (float((seed_i + idx * 11) % 7) - 3.0) * 0.028
			var h_jit: float = 0.88 + float((seed_i + idx * 5) % 5) * 0.055
			var px: float = float(sp[0]) * spread_x + jx
			var pz: float = float(sp[1]) + (0.03 if idx % 2 == 1 else 0.0)
			var h: float = minf(max_h * float(sp[2]) * h_jit, 0.50 if tier == 0 else 2.02)
			var rad: float = base_r * float(sp[3])
			var lean_x: float = float(sp[4]) + float((seed_i + idx * 3) % 5 - 2) * 2.5
			var lean_z: float = float(sp[5]) + float((seed_i + idx * 7) % 5 - 2) * 3.0
			var sides: int = int(sp[6])
			# Sink base deep below rock floor (-0.18) so there are zero gaps or dark slits
			_crystal_prism(k, Vector3(px, -0.18, pz), rad, h + 0.18, sides, Vector3(lean_x, float((seed_i + idx * 29) % 60), lean_z))
	)


static func _crystal_prism(k: RoundKit, at: Vector3, rad: float, height: float, sides: int, turn_deg: Vector3) -> void:
	var old_frame: Transform3D = k.frame
	k.frame = old_frame * RoundKit.pose(at, turn_deg)
	var tip_y: float = height
	var shoulder_y: float = height * 0.78
	var r_base: float = rad * 1.12
	var r_sh: float = rad * 0.84

	var rows: Array[PackedVector3Array] = []
	var r0 := PackedVector3Array()
	var r1 := PackedVector3Array()
	var r2 := PackedVector3Array()
	var col_tints: Array[Color] = []

	# Bright front/top facets vs darker back/side facets (grayscale multiplier over glow albedo/emission)
	for j: int in sides:
		var ang: float = TAU * float(j) / float(sides)
		var ca: float = cos(ang)
		var sa: float = sin(ang)
		r0.append(Vector3(ca * r_base, 0.0, sa * r_base))
		r1.append(Vector3(ca * r_sh, shoulder_y, sa * r_sh))
		r2.append(Vector3(0.0, tip_y, 0.0))
		var lit: float = clampf(0.68 + sa * 0.24 + ca * 0.14, 0.42, 1.0)
		col_tints.append(Color(lit, lit, lit))

	rows.append(r0)
	rows.append(r1)
	rows.append(r2)
	k.skin(rows, col_tints, true, RoundKit.MATTE, false, false, true, true)
	k.frame = old_frame


static func crystal_foot_mesh(tier: int, variant: int) -> ArrayMesh:
	var key: String = "cave_cryst_foot_t%d_v%d_r4" % [tier, variant]
	return RoundKit.made(key, func(k: RoundKit) -> void:
		# Organic rocky collar hugging the sunken crystal bases (seated down below y = 0)
		var sx: float = 1.44 if tier == 0 else 1.64
		var hy: float = 0.20 if tier == 0 else 0.30
		var flip: float = 1.0 if variant % 2 == 0 else -1.0
		k.ball(Vector3(sx * 0.62, hy * 1.25, 0.62), ROCK_MID, Vector3(0.0, hy * 0.20, 0.16), Vector3(0.0, flip * 12.0, 0.0), 6)
		k.ball(Vector3(sx * 0.44, hy * 1.05, 0.50), ROCK_LOW, Vector3(-sx * 0.30 * flip, hy * 0.16, 0.20), Vector3(4.0, -14.0, 6.0), 5)
		k.ball(Vector3(sx * 0.40, hy * 0.95, 0.46), ROCK_HI, Vector3(sx * 0.28 * flip, hy * 0.15, 0.22), Vector3(-3.0, 18.0, -5.0), 5)
	)


# --- 2. Listening Stones in Knitted Cozies & Braided Mats ---------------------

## How far out the pebble under the wool reaches at a height; its foot is sunk in the floor.
static func _pebble_r(y: float) -> float:
	var far: float = (y - PEBBLE_WAIST) / ((1.12 if y > PEBBLE_WAIST else -0.14) - PEBBLE_WAIST)
	var full: float = 2.4 if y > PEBBLE_WAIST else 2.0
	return 0.53 * pow(maxf(1.0 - pow(far, full), 0.0), 1.0 / full)


## Ribbed wool round +Y. `line` is (radius, height) from the bottom up: broad soft ribs with narrow creases.
static func _knit(k: RoundKit, line: Array[Vector2], cozy: Color, deep: float = 0.014) -> void:
	const RIBS: int = 14
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in line:
		var row := PackedVector3Array()
		for j: int in RIBS * 3:
			var way: float = TAU * float(j) / float(RIBS * 3)
			var out: float = step.x - (deep if j % 3 == 0 else -deep * 0.4)
			row.append(Vector3(cos(way) * maxf(out, 0.0), step.y, sin(way) * maxf(out, 0.0)))
		rows.append(row)
	k.skin(rows, [_tone(cozy, -0.07), _tone(cozy, 0.07), _tone(cozy, -0.07)], true, RoundKit.MATTE, false, false, true)


## A plump roll of the same wool, its inner side buried in the stone.
static func _knit_roll(k: RoundKit, wide: float, y: float, thick: float, cozy: Color, steps: int = 4) -> void:
	var line: Array[Vector2] = []
	for i: int in steps + 1:
		var way: float = lerpf(-0.62, 0.62, float(i) / steps) * PI
		line.append(Vector2(wide + cos(way) * thick, y + sin(way) * thick))
	_knit(k, line, cozy, 0.011)


static func listening_stone_mesh(stone: int, cozy: Color) -> ArrayMesh:
	var key: String = "cave_listen_stone_%d_%s_r7" % [stone, cozy.to_html(false)]
	return RoundKit.made(key, func(k: RoundKit) -> void:
		var cozy_hi: Color = _tone(cozy, 0.10)
		var cozy_low: Color = _tone(cozy, -0.14)
		var placed: Transform3D = k.frame
		k.frame = placed * Transform3D(Basis.from_scale(Vector3.ONE * 0.93), Vector3.ZERO)

		# A smooth river pebble, set down in the floor with a few crumbs round its foot.
		var pebble: Array[Vector2] = []
		for y: float in [-0.10, 0.02, 0.14, 0.60, 0.72, 0.84, 0.94, 1.03, 1.09, 1.12]:
			pebble.append(Vector2(_pebble_r(y), y))
		k.lathe(pebble, [STONE_LOW, STONE_LOW, STONE_LOW, STONE_HI], Vector3.ZERO, Vector3.ZERO, 20)
		for i: int in 4:
			var way: float = TAU * (float(i) * 0.21 + 0.36 + float(stone) * 0.05)
			k.ball(Vector3(0.13, 0.09, 0.11) * (1.0 - float(i % 2) * 0.3), ROCK_MID, Vector3(cos(way) * 0.49, 0.02, sin(way) * 0.49), Vector3(0.0, float(i) * 50.0, 0.0), 7)

		# Her sweater follows the pebble all the way up and ends in a fat rolled collar.
		var body: Array[Vector2] = []
		for y: float in [0.10, 0.20, 0.32, 0.46, 0.57, 0.66]:
			body.append(Vector2(_pebble_r(y) + 0.032, y))
		_knit(k, body, cozy)
		_knit_roll(k, _pebble_r(0.11) + 0.012, 0.11, 0.046, cozy_low)
		_knit_roll(k, _pebble_r(0.66), 0.66, 0.056, cozy_hi, 5)

		# One, two or three round buttons in a row, facing the rug.
		for dot: int in stone + 1:
			var way: float = PI * 0.25 + (float(dot) - float(stone) * 0.5) * 0.37
			k.frame = placed * Transform3D(Basis.from_scale(Vector3.ONE * 0.93), Vector3.ZERO) * RoundKit.pose(Vector3(cos(way), 0.0, sin(way)) * (_pebble_r(0.40) + 0.022) + Vector3.UP * 0.40, Vector3(90.0, 90.0 - rad_to_deg(way), 0.0))
			k.can(0.084, 0.078, 0.044, CREAM_MID, Vector3.ZERO, Vector3.ZERO, 14, 0.014)
			k.can(0.050, 0.050, 0.010, CREAM_LOW, Vector3(0.0, 0.040, 0.0), Vector3.ZERO, 12, 0.003)
			for hole: float in [-0.019, 0.019]:
				k.ball(Vector3(0.022, 0.012, 0.022), WOOD_DARK, Vector3(hole, 0.050, 0.0), Vector3.ZERO, 6)

		# A bobble hat pulled down over the top, turned about the pebble's heart so it tips without lifting off.
		var heart := Vector3(0.0, PEBBLE_WAIST, 0.0)
		k.frame = placed * Transform3D(Basis.from_scale(Vector3.ONE * 0.93), Vector3.ZERO) * RoundKit.pose(heart, [Vector3(2.0, 0.0, -8.0), Vector3(-5.0, 0.0, 6.0), Vector3(7.0, 0.0, 4.0)][stone]) * RoundKit.pose(-heart)
		_knit(k, [Vector2(0.44, 0.90), Vector2(0.445, 0.98), Vector2(0.405, 1.09), Vector2(0.30, 1.175), Vector2(0.16, 1.22), Vector2(0.0, 1.23)], cozy)
		_knit_roll(k, 0.44, 0.895, 0.062, cozy_hi)
		# The bobble: one soft ball, lumpy all over like cut wool.
		var fluff: Array[PackedVector3Array] = []
		for i: int in 8:
			var up: float = PI * float(i) / 7.0
			var row := PackedVector3Array()
			for j: int in 14:
				var way: float = TAU * float(j) / 14.0
				var out: float = 0.128 if (i + j) % 2 == 0 or i == 0 or i == 7 else 0.114
				row.append(Vector3(cos(way) * sin(up) * out, 1.315 - cos(up) * out, sin(way) * sin(up) * out))
			fluff.append(row)
		k.skin(fluff, [CREAM_MID])
		k.frame = placed

		# Soft woven rectangular rug with fringe & warm color stripes (no big white dinner-plate middle)
		var mat_at := Vector3(0.76, 0.0, 0.76)
		var mat_rot := Vector3(0.0, 45.0, 0.0)
		# Soft rounded woven rug base in cozy color
		k.box(Vector3(1.26, 0.026, 0.94), cozy_low, mat_at + Vector3(0.0, 0.013, 0.0), mat_rot, 0.14, 0.012)
		k.box(Vector3(1.16, 0.022, 0.84), cozy, mat_at + Vector3(0.0, 0.018, 0.0), mat_rot, 0.11, 0.010)
		# Woven decorative stripes across the rug (warm cozy tones + thin oat threads)
		var old_f: Transform3D = k.frame
		k.frame = old_f * RoundKit.pose(mat_at + Vector3(0.0, 0.026, 0.0), mat_rot)
		for sx: float in [-0.42, -0.24, 0.0, 0.24, 0.42]:
			var st_col: Color = CUFF_OAT if absf(sx) > 0.30 else (cozy_hi if absf(sx) < 0.1 else cozy_low)
			var st_w: float = 0.055 if absf(sx) > 0.30 else 0.11
			k.square_box(Vector3(st_w, 0.010, 0.82), st_col, Vector3(sx, 0.0, 0.0))
		# Small soft yarn fringe tassels along both short ends of the rug
		for side_x: float in [-1.0, 1.0]:
			for fi: int in 7:
				var fz: float = lerpf(-0.34, 0.34, float(fi) / 6.0)
				k.rod(Vector3(side_x * 0.61, -0.004, fz), Vector3(side_x * 0.72, -0.010, fz + (0.015 if fi % 2 == 0 else -0.015)), 0.014, CUFF_OAT, 5)
		k.frame = old_f
	)


# --- 3. Curtains (Turned Rail, Draped Folds, Laces, Bow, 6 Patterns) ----------

static func curtain_mesh(nook: int, opened: bool, cloth: Color) -> ArrayMesh:
	var key: String = "cave_curtain_%d_%s_%s" % [nook, "open" if opened else "shut", cloth.to_html(false)]
	return RoundKit.made(key, func(k: RoundKit) -> void:
		var cloth_hi: Color = _tone(cloth, 0.11)
		var cloth_low: Color = _tone(cloth, -0.15)

		# Turned wooden rail with wall brackets, finials, and curtain rings
		k.rod(Vector3(-1.02, 2.42, 0.07), Vector3(1.02, 2.42, 0.07), 0.044, WOOD_MID, 8)
		for sx: float in [-1.0, 1.0]:
			# Wall bracket seating back into nook rock
			k.rod(Vector3(sx * 0.94, 2.42, -0.06), Vector3(sx * 0.94, 2.42, 0.07), 0.030, WOOD_DARK, 6)
			# Turned decorative finial knob + collar
			k.ball(Vector3(0.11, 0.12, 0.11), WOOD_HI, Vector3(sx * 1.08, 2.42, 0.07), Vector3.ZERO, 6)
			k.ring(0.056, 0.016, BRASS_MID, Vector3(sx * 1.01, 2.42, 0.07), Vector3(0.0, 0.0, 90.0), 8)

		if opened:
			# Curtain rings gathered near the sides
			for sx: float in [-1.0, 1.0]:
				for r_i: int in 3:
					var rx: float = sx * (0.68 + float(r_i) * 0.11)
					k.ring(0.058, 0.012, BRASS_HI, Vector3(rx, 2.40, 0.07), Vector3(0.0, 90.0, 0.0), 8)
				_open_curtain_bundle(k, sx * 0.80, sx, cloth_hi, cloth_low)
				# Tied-back green wool cord with soft knot and tassels
				k.ring(0.155, 0.028, LACE_HI, Vector3(sx * 0.82, 1.12, 0.06), Vector3(6.0, 0.0, sx * 8.0), 10)
				k.ball(Vector3(0.075, 0.065, 0.065), LACE_MID, Vector3(sx * 0.67, 1.12, 0.13), Vector3.ZERO, 5)
				k.rod(Vector3(sx * 0.67, 1.10, 0.13), Vector3(sx * 0.63, 0.88, 0.15), 0.016, LACE_LOW, 5)
				k.rod(Vector3(sx * 0.67, 1.10, 0.13), Vector3(sx * 0.71, 0.90, 0.16), 0.016, LACE_HI, 5)
			return

		# Closed curtain rings spread across the rail
		for sx: float in [-1.0, 1.0]:
			for r_i: int in 4:
				var rx: float = sx * (0.14 + float(r_i) * 0.25)
				k.ring(0.058, 0.012, BRASS_HI, Vector3(rx, 2.40, 0.07), Vector3(0.0, 90.0, 0.0), 8)

		# Two hanging draped panels with vertical folds and scalloped hem
		_closed_curtain_panel(k, -0.96, -0.04, cloth_hi, cloth_low)
		_closed_curtain_panel(k, 0.04, 0.96, cloth_hi, cloth_low)

		# Crossed green wool laces down the center seam + soft sculpted bow
		for row: int in 4:
			var ly: float = 0.56 + float(row) * 0.42
			k.rod(Vector3(-0.14, ly - 0.08, 0.145), Vector3(0.14, ly + 0.08, 0.145), 0.020, LACE_HI, 5)
			k.rod(Vector3(-0.14, ly + 0.08, 0.105), Vector3(0.14, ly - 0.08, 0.105), 0.020, LACE_MID, 5)
		# Soft bow at the bottom of the laces
		k.ball(Vector3(0.095, 0.085, 0.075), LACE_MID, Vector3(0.0, 0.36, 0.125), Vector3.ZERO, 6)
		for sx: float in [-1.0, 1.0]:
			k.ball(Vector3(0.20, 0.115, 0.065), LACE_HI, Vector3(sx * 0.13, 0.38, 0.12), Vector3(0.0, 0.0, sx * 22.0), 6)
			k.rod(Vector3(sx * 0.03, 0.34, 0.12), Vector3(sx * 0.11, 0.16, 0.135), 0.018, LACE_LOW, 5)

		# Knitted patterns on both halves (conforming to curtain panel pleats)
		_curtain_pattern(k, nook, -0.96, -0.04)
		_curtain_pattern(k, nook, 0.04, 0.96)
	)


static func _panel_z(u: float, y: float) -> float:
	var v: float = clampf((y - 0.08) / (2.36 - 0.08), 0.0, 1.0)
	var amp: float = lerpf(0.062, 0.022, v)
	return 0.04 + amp * sin(u * TAU * 2.5 + 0.4)


static func _closed_curtain_panel(k: RoundKit, x0: float, x1: float, hi: Color, low: Color) -> void:
	var cols: int = 12
	var v_steps: Array[float] = [0.0, 0.25, 0.55, 0.82, 1.0]
	var rows: Array[PackedVector3Array] = []
	var col_tints: Array[Color] = []
	for c: int in cols:
		var u: float = (float(c) + 0.5) / float(cols)
		var wave: float = sin(u * TAU * 2.5 + 0.4)
		col_tints.append(low.lerp(hi, clampf(0.5 + wave * 0.45, 0.0, 1.0)))
	for v: float in v_steps:
		var row := PackedVector3Array()
		for c: int in cols + 1:
			var u: float = float(c) / float(cols)
			var x: float = lerpf(x0, x1, u)
			var scallop: float = (1.0 - v) * (0.045 * absf(sin(u * PI * 5.0)))
			var y: float = lerpf(0.08, 2.36, v) + scallop
			row.append(Vector3(x, y, _panel_z(u, y)))
		rows.append(row)
	k.cloth(rows, func(_r: int, c: int) -> Color: return col_tints[c % cols])


static func _open_curtain_bundle(k: RoundKit, cx: float, sx: float, hi: Color, low: Color) -> void:
	# Cinched hourglass drapery bundle pulled to the side
	var sides: int = 12
	var v_steps: Array[float] = [0.0, 0.22, 0.44, 0.56, 0.78, 1.0]
	var r_x: Array[float] = [0.24, 0.19, 0.13, 0.15, 0.21, 0.20]
	var r_z: Array[float] = [0.16, 0.14, 0.11, 0.12, 0.14, 0.12]
	var rows: Array[PackedVector3Array] = []
	var col_tints: Array[Color] = []
	for j: int in sides:
		var ang: float = TAU * float(j) / float(sides)
		var f: float = sin(ang * 4.0)
		col_tints.append(low.lerp(hi, clampf(0.5 + f * 0.45, 0.0, 1.0)))
	for r_i: int in v_steps.size():
		var v: float = v_steps[r_i]
		var y: float = lerpf(0.14, 2.36, v)
		var shift_x: float = sx * lerpf(-0.04, 0.02, v)
		var row := PackedVector3Array()
		for j: int in sides:
			var ang: float = TAU * float(j) / float(sides)
			var pleat: float = 1.0 + 0.16 * sin(ang * 4.0)
			var px: float = cx + shift_x + cos(ang) * r_x[r_i] * pleat
			var pz: float = 0.06 + sin(ang) * r_z[r_i] * pleat
			var hem: float = (1.0 - v) * 0.03 * absf(sin(ang * 3.0))
			row.append(Vector3(px, y + hem, pz))
		rows.append(row)
	k.skin(rows, col_tints, true, RoundKit.MATTE, false, false, true, false)


static func _curtain_ribbon(k: RoundKit, x0: float, x1: float, y_center: float, half_h: float, hi: Color, low: Color, chevron_dip: float = 0.0) -> void:
	var segs: int = 10
	var r_bot := PackedVector3Array()
	var r_top := PackedVector3Array()
	var col_tints: Array[Color] = []
	for c: int in segs + 1:
		var t: float = float(c) / float(segs)
		var u: float = lerpf(0.05, 0.95, t)
		var x: float = lerpf(x0, x1, u)
		var dip: float = chevron_dip * (1.0 - absf(t * 2.0 - 1.0))
		var yc: float = y_center - dip
		var z: float = _panel_z(u, yc) + 0.014
		r_bot.append(Vector3(x, yc - half_h, z))
		r_top.append(Vector3(x, yc + half_h, z))
	for c: int in segs:
		var u: float = lerpf(0.05, 0.95, (float(c) + 0.5) / float(segs))
		var wave: float = sin(u * TAU * 2.5 + 0.4)
		col_tints.append(low.lerp(hi, clampf(0.5 + wave * 0.42, 0.0, 1.0)))
	k.cloth([r_bot, r_top], func(_r: int, c: int) -> Color: return col_tints[c % segs])


static func _curtain_pattern(k: RoundKit, nook: int, x0: float, x1: float) -> void:
	var mid: float = (x0 + x1) * 0.5
	match nook:
		0:  # Knitted ducks
			for row_y: float in [0.62, 1.26, 1.90]:
				var z_m: float = _panel_z(0.5, row_y) + 0.032
				k.ball(Vector3(0.32, 0.19, 0.075), BRASS_HI, Vector3(mid, row_y, z_m), Vector3.ZERO, 6)
				k.ball(Vector3(0.16, 0.16, 0.075), BRASS_HI, Vector3(mid + 0.13, row_y + 0.15, z_m + 0.005), Vector3.ZERO, 6)
				k.ball(Vector3(0.11, 0.09, 0.055), BRASS_MID, Vector3(mid - 0.14, row_y + 0.06, z_m - 0.005), Vector3(0.0, 0.0, 22.0), 5)
				k.box(Vector3(0.09, 0.045, 0.045), BEAK_ORANGE, Vector3(mid + 0.23, row_y + 0.14, z_m + 0.01), Vector3.ZERO, 0.012, 0.01)
				k.ball(Vector3(0.032, 0.032, 0.03), INK_LOW, Vector3(mid + 0.15, row_y + 0.18, z_m + 0.038), Vector3.ZERO, 4)
		1:  # Knitted horizontal sage stripes conforming to folds
			for row: int in 5:
				var sy: float = 0.36 + float(row) * 0.44
				_curtain_ribbon(k, x0, x1, sy, 0.072, _tone(STRIPE_SAGE, 0.10), _tone(STRIPE_SAGE, -0.14))
		2:  # Knitted bobbles
			for row: int in 4:
				for side: float in [-0.17, 0.17]:
					var by: float = 0.46 + float(row) * 0.48 + (0.11 if side > 0.0 else 0.0)
					var u_b: float = clampf((mid + side - x0) / (x1 - x0), 0.1, 0.9)
					k.ball(Vector3(0.18, 0.18, 0.12), CREAM_HI, Vector3(mid + side, by, _panel_z(u_b, by) + 0.035), Vector3.ZERO, 5)
		3:  # Knitted brass chevrons conforming to folds
			for row: int in 4:
				var zy: float = 0.56 + float(row) * 0.48
				_curtain_ribbon(k, x0, x1, zy, 0.044, BRASS_HI, BRASS_MID, 0.18)
		4:  # Plain knitted wool: subtle woven border near hem conforming to folds
			_curtain_ribbon(k, x0, x1, 0.26, 0.034, CREAM_HI, CREAM_LOW)
		5:  # Knitted hearts
			for row_y: float in [0.62, 1.26, 1.90]:
				var z_h: float = _panel_z(0.5, row_y) + 0.032
				for side: float in [-0.075, 0.075]:
					k.ball(Vector3(0.17, 0.17, 0.075), BERRY_HI, Vector3(mid + side, row_y + 0.06, z_h), Vector3.ZERO, 5)
				k.box(Vector3(0.17, 0.17, 0.06), BERRY_HI, Vector3(mid, row_y - 0.015, z_h - 0.005), Vector3(0.0, 0.0, 45.0), 0.02, 0.012)


static func note_mesh() -> ArrayMesh:
	return RoundKit.made("cave_note_r1", func(k: RoundKit) -> void:
		k.box(Vector3(0.34, 0.24, 0.018), CREAM_HI, Vector3.ZERO, Vector3(-14.0, 0.0, 5.0), 0.015, 0.005)
		k.box(Vector3(0.07, 0.07, 0.020), CREAM_LOW, Vector3(0.13, -0.08, 0.004), Vector3(-14.0, 0.0, 22.0), 0.01, 0.004)
		for row: int in 3:
			var w: float = 0.22 if row < 2 else 0.14
			k.box(Vector3(w, 0.020, 0.012), INK_MID, Vector3(-0.02 if row == 2 else 0.0, 0.055 - float(row) * 0.055, 0.012), Vector3(-14.0, 0.0, 5.0), 0.005, 0.003)
	)


# --- 4. The Six Finds ---------------------------------------------------------

static func find_mesh(nook: int) -> ArrayMesh:
	var key: String = "cave_find_%d" % nook
	return RoundKit.made(key, func(k: RoundKit) -> void:
		match nook:
			0:  # Empty biscuit tin on a small wooden stool, lid leaning beside it
				# Small wooden stool/crate
				k.box(Vector3(0.96, 0.07, 0.58), WOOD_HI, Vector3(0.0, 0.58, -0.52), Vector3.ZERO, 0.04, 0.018)
				for lx: float in [-0.38, 0.38]:
					for lz: float in [-0.72, -0.32]:
						k.can(0.042, 0.036, 0.56, WOOD_DARK, Vector3(lx, 0.0, lz), Vector3.ZERO, 6, 0.008)
				k.box(Vector3(0.76, 0.04, 0.42), WOOD_MID, Vector3(0.0, 0.20, -0.52), Vector3.ZERO, 0.02, 0.01)
				# Round tin body with rolled brass rims & dark hollow top
				k.can(0.26, 0.25, 0.34, BERRY_HI, Vector3(-0.12, 0.61, -0.50), Vector3.ZERO, 12, 0.02)
				k.ring(0.26, 0.018, BRASS_HI, Vector3(-0.12, 0.63, -0.50), Vector3.ZERO, 12)
				k.ring(0.255, 0.018, BRASS_HI, Vector3(-0.12, 0.94, -0.50), Vector3.ZERO, 12)
				k.can(0.21, 0.21, 0.02, INK_LOW, Vector3(-0.12, 0.935, -0.50), Vector3.ZERO, 10, 0.005)
				# Round brass lid leaning against the tin
				k.can(0.27, 0.27, 0.045, BRASS_MID, Vector3(0.28, 0.77, -0.38), Vector3(68.0, 0.0, -24.0), 12, 0.01)
				k.ball(Vector3(0.07, 0.06, 0.07), BRASS_HI, Vector3(0.30, 0.80, -0.32), Vector3.ZERO, 6)

			1:  # One long cozy knitted mitten hanging from a sturdy wooden wall peg
				# A turned peg in the back wall (its face is at z = -0.90), tipped up so nothing slides off
				k.can(0.15, 0.13, 0.05, WOOD_MID, Vector3(0.0, 1.93, -0.905), Vector3(90.0, 0.0, 0.0), 16, 0.016)
				k.rod(Vector3(0.0, 1.93, -0.88), Vector3(0.0, 1.985, -0.50), 0.045, WOOD_HI, 10)
				k.ball(Vector3(0.15, 0.15, 0.12), WOOD_HI, Vector3(0.0, 1.99, -0.48), Vector3.ZERO, 12)
				# The mitten hangs just off the wall
				var room_f: Transform3D = k.frame
				k.frame = room_f * RoundKit.pose(Vector3(0.0, 0.0, -0.16))
				# Its loop goes over the peg and down into the gathered top of the cuff
				k.tube(RoundKit.curve([Vector3(-0.085, 1.74, -0.47), Vector3(-0.088, 1.87, -0.47), Vector3(-0.055, 1.985, -0.47), Vector3(0.0, 2.025, -0.47), Vector3(0.055, 1.985, -0.47), Vector3(0.088, 1.87, -0.47), Vector3(0.085, 1.74, -0.47)], 3), 0.023, WOOL_HI, 8)
				# Soft oval knitted sleeve under a fat ribbed cuff, closed at the top
				var m_sides: int = 27
				var m_y: Array[float] = [1.80, 1.80, 1.775, 1.72, 1.66, 1.63, 1.60, 1.46, 1.26, 1.06, 0.92]
				var m_rx: Array[float] = [0.0, 0.13, 0.205, 0.235, 0.225, 0.19, 0.185, 0.18, 0.19, 0.22, 0.24]
				var m_rz: Array[float] = [0.0, 0.055, 0.105, 0.125, 0.12, 0.095, 0.093, 0.095, 0.10, 0.115, 0.12]
				var m_rows: Array[PackedVector3Array] = []
				var m_tints: Array[Color] = [CUFF_OAT, CUFF_OAT, CUFF_OAT, CUFF_OAT, _tone(CUFF_OAT, -0.12), WOOL_LOW, WOOL_MID, WOOL_HI, WOOL_HI, WOOL_HI]
				for ri: int in m_y.size():
					var row := PackedVector3Array()
					for j: int in m_sides:
						var ang: float = TAU * float(j) / float(m_sides)
						var rib: float = 1.0 - (0.075 if ri < 5 else 0.02) * (1.0 if j % 3 == 0 else 0.0)
						row.append(Vector3(cos(ang) * m_rx[ri] * rib, m_y[ri], -0.47 + sin(ang) * m_rz[ri] * rib))
					m_rows.append(row)
				k.skin(m_rows, m_tints)
				# Soft oat knit wrist stripe
				k.ball(Vector3(0.41, 0.075, 0.21), CUFF_OAT, Vector3(0.0, 1.54, -0.47), Vector3.ZERO, 12)
				# Smoothly rounded plump mitten hand (14 sides, zero hexagonal tip) & soft curved thumb
				k.ball(Vector3(0.50, 0.56, 0.26), WOOL_HI, Vector3(0.0, 0.84, -0.47), Vector3.ZERO, 14)
				var thumb_pts: Array[Vector3] = RoundKit.curve([
					Vector3(0.14, 1.04, -0.46),
					Vector3(0.28, 0.96, -0.45),
					Vector3(0.32, 0.84, -0.44),
				], 3)
				k.tube(thumb_pts, 0.085, WOOL_HI, 10, 0.88)
				k.ball(Vector3(0.165, 0.165, 0.155), WOOL_HI, Vector3(0.32, 0.82, -0.44), Vector3.ZERO, 10)
				# Cute oat knit heart stitched on the front of the hand
				for sx: float in [-0.045, 0.045]:
					k.ball(Vector3(0.10, 0.10, 0.04), CUFF_OAT, Vector3(sx, 0.88, -0.345), Vector3.ZERO, 8)
				k.box(Vector3(0.10, 0.10, 0.035), CUFF_OAT, Vector3(0.0, 0.835, -0.348), Vector3(0.0, 0.0, 45.0), 0.015, 0.008)
				k.frame = room_f

			2:  # Brass-framed wall mirror (soft blue-grey glass + diagonal shine, no glow), vanity, comb
				# Round brass mirror hanging on back wall
				k.rod(Vector3(0.0, 1.88, -0.90), Vector3(0.0, 1.88, -0.74), 0.025, BRASS_LOW, 6)
				k.ring(0.42, 0.055, BRASS_HI, Vector3(0.0, 1.48, -0.72), Vector3(90.0, 0.0, 0.0), 18)
				# Matte soft blue-grey glass disc (no specular blowout / no white glow)
				k.can(0.38, 0.38, 0.035, GLASS_PALE, Vector3(0.0, 1.48, -0.74), Vector3(90.0, 0.0, 0.0), 18, 0.006)
				# Two soft round-ended streaks of shine, lying on the glass (its face is at z = -0.705)
				var glass_f: Transform3D = k.frame
				k.frame = glass_f * RoundKit.pose(Vector3(0.0, 1.48, -0.704), Vector3(0.0, 0.0, -36.0))
				k.box(Vector3(0.085, 0.014, 0.46), GLASS_SHINE, Vector3(-0.09, 0.03, 0.0), Vector3(90.0, 0.0, 0.0), 0.042, 0.004)
				k.box(Vector3(0.042, 0.014, 0.32), GLASS_SHINE, Vector3(0.03, 0.05, 0.0), Vector3(90.0, 0.0, 0.0), 0.021, 0.004)
				k.frame = glass_f
				# Small wooden vanity table
				k.box(Vector3(0.98, 0.07, 0.50), WOOD_HI, Vector3(0.0, 0.68, -0.52), Vector3.ZERO, 0.04, 0.018)
				for lx: float in [-0.40, 0.40]:
					for lz: float in [-0.68, -0.34]:
						k.can(0.038, 0.032, 0.66, WOOD_DARK, Vector3(lx, 0.0, lz), Vector3.ZERO, 6, 0.008)
				# Sculpted comb with curved spine and 7 distinct teeth
				k.box(Vector3(0.38, 0.042, 0.055), WOOL_HI, Vector3(-0.20, 0.735, -0.42), Vector3(0.0, 14.0, 0.0), 0.018, 0.01)
				for t: int in 7:
					var tx: float = -0.34 + float(t) * 0.046
					k.box(Vector3(0.018, 0.028, 0.095), WOOL_LOW, Vector3(tx, 0.730, -0.365 - (tx + 0.20) * 0.24), Vector3(0.0, 14.0, 0.0), 0.005, 0.005)

			3:  # Chunky cave boulder seated solidly on floor, wrapped snugly in a knotted green wool scarf
				# Grounded asymmetric boulder with wide heavy base (zero gap underneath)
				k.ball(Vector3(1.16, 0.72, 1.02), ROCK_LOW, Vector3(0.0, 0.22, -0.46), Vector3(0.0, 8.0, 0.0), 8)
				k.ball(Vector3(1.04, 0.88, 0.90), ROCK_MID, Vector3(0.0, 0.40, -0.48), Vector3(3.0, 10.0, -4.0), 8)
				k.ball(Vector3(0.74, 0.64, 0.66), ROCK_HI, Vector3(-0.12, 0.68, -0.48), Vector3(0.0, 0.0, 8.0), 7)
				# Snug knitted green wool scarf hugging the boulder waist
				var scarf_pts: Array[Vector3] = []
				for si: int in 17:
					var ang: float = TAU * float(si) / 16.0
					var sx: float = cos(ang) * 0.48
					var sz: float = -0.48 + sin(ang) * 0.42
					var sy: float = 0.52 + 0.035 * sin(ang * 2.0) - 0.04 * sin(ang)
					scarf_pts.append(Vector3(sx, sy, sz))
				k.tube(scarf_pts, 0.072, LACE_HI, 7)
				# Plump wool knot tucked snugly against the front-right of the boulder
				k.ball(Vector3(0.22, 0.16, 0.16), LACE_MID, Vector3(0.18, 0.48, -0.06), Vector3(0.0, 12.0, 0.0), 6)
				# Wide flat knitted scarf ribbon draping snugly over the front rock slope & sweeping onto the floor
				var s_rows: Array[PackedVector3Array] = [
					PackedVector3Array([Vector3(0.11, 0.47, -0.05), Vector3(0.25, 0.46, -0.06)]),
					PackedVector3Array([Vector3(0.15, 0.34, 0.00), Vector3(0.30, 0.32, -0.02)]),
					PackedVector3Array([Vector3(0.22, 0.18, 0.05), Vector3(0.38, 0.16, 0.02)]),
					PackedVector3Array([Vector3(0.30, 0.06, 0.11), Vector3(0.47, 0.06, 0.06)]),
					PackedVector3Array([Vector3(0.38, 0.03, 0.22), Vector3(0.55, 0.03, 0.16)]),
				]
				k.cloth(s_rows, func(r: int, _c: int) -> Color: return CREAM_HI if r == 3 else (LACE_HI if r % 2 == 0 else LACE_MID))
				# Second shorter flat scarf end draped softly across the rock belly to the left
				var s2_rows: Array[PackedVector3Array] = [
					PackedVector3Array([Vector3(0.10, 0.47, -0.05), Vector3(0.22, 0.46, -0.05)]),
					PackedVector3Array([Vector3(0.02, 0.36, 0.02), Vector3(0.14, 0.34, 0.02)]),
					PackedVector3Array([Vector3(-0.06, 0.22, 0.05), Vector3(0.06, 0.20, 0.06)]),
					PackedVector3Array([Vector3(-0.10, 0.10, 0.07), Vector3(0.02, 0.09, 0.08)]),
				]
				k.cloth(s2_rows, func(r: int, _c: int) -> Color: return CREAM_HI if r == 2 else LACE_LOW)

			4:  # "WET PAINT" sign on a sturdy timber post + chunky paint pot & brush
				# Crossed wooden base foot & chamfered upright post
				k.box(Vector3(0.54, 0.065, 0.14), WOOD_DARK, Vector3(0.0, 0.032, -0.50), Vector3.ZERO, 0.02, 0.012)
				k.box(Vector3(0.14, 0.065, 0.54), WOOD_DARK, Vector3(0.0, 0.037, -0.50), Vector3.ZERO, 0.02, 0.012)
				k.can(0.058, 0.052, 1.24, WOOD_MID, Vector3(0.0, 0.04, -0.50), Vector3.ZERO, 8, 0.01)
				# Framed warm parchment signboard (Label3D sits cleanly at z = -0.36)
				k.box(Vector3(1.08, 0.68, 0.075), WOOD_DARK, Vector3(0.0, 1.30, -0.44), Vector3.ZERO, 0.04, 0.018)
				k.box(Vector3(0.96, 0.56, 0.06), CREAM_MID, Vector3(0.0, 1.30, -0.41), Vector3.ZERO, 0.025, 0.012)
				# Paint pot with green paint drip & chunky brush
				k.can(0.14, 0.13, 0.22, STONE_MID, Vector3(0.34, 0.0, -0.32), Vector3.ZERO, 10, 0.012)
				k.can(0.12, 0.12, 0.025, LACE_HI, Vector3(0.34, 0.21, -0.32), Vector3.ZERO, 8, 0.005)
				k.ball(Vector3(0.05, 0.11, 0.04), LACE_HI, Vector3(0.34, 0.16, -0.19), Vector3.ZERO, 5)
				k.rod(Vector3(0.30, 0.18, -0.32), Vector3(0.46, 0.40, -0.24), 0.020, WOOD_HI, 6)
				k.ball(Vector3(0.065, 0.08, 0.055), LACE_LOW, Vector3(0.29, 0.17, -0.32), Vector3.ZERO, 5)

			5:  # Ballast's folded wooden deck chair leaning back
				var tilt := Vector3(-14.0, 0.0, 0.0)
				for sx: float in [-0.27, 0.27]:
					# Front & back folded frame rails
					k.box(Vector3(0.055, 1.34, 0.055), WOOD_MID, Vector3(sx, 0.68, -0.50), tilt, 0.016, 0.012)
					k.box(Vector3(0.048, 1.02, 0.048), WOOD_DARK, Vector3(sx * 0.88, 0.52, -0.56), tilt, 0.014, 0.01)
					k.ball(Vector3(0.055, 0.055, 0.055), BRASS_HI, Vector3(sx, 0.66, -0.51), Vector3.ZERO, 5)
				# Top & bottom cross dowels
				k.rod(Vector3(-0.28, 1.28, -0.65), Vector3(0.28, 1.28, -0.65), 0.024, WOOD_HI, 6)
				k.rod(Vector3(-0.28, 0.24, -0.39), Vector3(0.28, 0.24, -0.39), 0.022, WOOD_DARK, 6)
				# Folded slate-blue canvas backrest & seat panels
				k.box(Vector3(0.50, 0.34, 0.045), SLATE_HI, Vector3(0.0, 1.08, -0.59), tilt, 0.025, 0.014)
				k.box(Vector3(0.50, 0.40, 0.045), SLATE_MID, Vector3(0.0, 0.54, -0.45), tilt, 0.025, 0.014)
	)


# --- 5. Nana Bea's Tea Table --------------------------------------------------

static func tea_table_mesh(with_tea: bool) -> ArrayMesh:
	var key: String = "cave_tea_table_%s" % ("full" if with_tea else "empty")
	return RoundKit.made(key, func(k: RoundKit) -> void:
		# Crossed wooden folding legs + center rung
		for sx: float in [-1.0, 1.0]:
			k.rod(Vector3(-sx * 0.26, 0.0, -0.18), Vector3(sx * 0.24, 0.60, 0.18), 0.028, WOOD_DARK, 6)
			k.rod(Vector3(-sx * 0.26, 0.0, 0.18), Vector3(sx * 0.24, 0.60, -0.18), 0.028, WOOD_MID, 6)
		k.rod(Vector3(-0.22, 0.22, 0.0), Vector3(0.22, 0.22, 0.0), 0.022, WOOD_DARK, 6)

		# Round tabletop underneath
		k.can(0.46, 0.46, 0.045, WOOD_HI, Vector3(0.0, 0.59, 0.0), Vector3.ZERO, 16, 0.012)

		# Draped round tablecloth with soft folds & cream scalloped lace trim
		var sides: int = 20
		var v_steps: Array[float] = [0.0, 0.35, 0.72, 0.92, 1.0]
		var cloth_rows: Array[PackedVector3Array] = []
		var col_tints: Array[Color] = []
		for j: int in sides:
			var ang: float = TAU * float(j) / float(sides)
			var f: float = sin(ang * 7.0)
			col_tints.append(CREAM_LOW.lerp(CREAM_HI, clampf(0.55 + f * 0.38, 0.0, 1.0)))
		for v: float in v_steps:
			var row := PackedVector3Array()
			for j: int in sides + 1:
				var ang: float = TAU * float(j % sides) / float(sides)
				var r: float
				var y: float
				if v < 0.72:
					var u: float = v / 0.72
					var wave: float = (1.0 - u) * 0.028 * sin(ang * 7.0)
					r = lerpf(0.52, 0.475, u) + wave
					y = lerpf(0.44, 0.635, u) + (1.0 - u) * 0.018 * absf(sin(ang * 7.0))
				else:
					var u2: float = (v - 0.72) / 0.28
					r = lerpf(0.475, 0.0, u2)
					y = 0.642
				row.append(Vector3(cos(ang) * r, y, sin(ang) * r))
			cloth_rows.append(row)
		k.cloth(cloth_rows, func(_r: int, c: int) -> Color: return col_tints[c % sides])
		# Warm lace hem trim ring
		k.ring(0.51, 0.014, WOOL_HI, Vector3(0.0, 0.47, 0.0), Vector3.ZERO, 18)

		# Fat kettle with curved S-spout, arched handle, and brass finial lid
		var kat := Vector3(0.0, 0.645, -0.07)
		var kettle_prof: Array[Vector2] = [
			Vector2(0.0, 0.0),
			Vector2(0.13, 0.01),
			Vector2(0.185, 0.08),
			Vector2(0.19, 0.16),
			Vector2(0.14, 0.24),
			Vector2(0.10, 0.28),
			Vector2(0.11, 0.30),
			Vector2(0.0, 0.32),
		]
		var k_tints: Array[Color] = [SLATE_LOW, SLATE_LOW, SLATE_MID, SLATE_HI, SLATE_HI, SLATE_MID, BRASS_MID, BRASS_HI]
		k.lathe(kettle_prof, k_tints, kat, Vector3.ZERO, 12)
		# Brass lid knob
		k.ball(Vector3(0.06, 0.055, 0.06), BRASS_HI, kat + Vector3(0.0, 0.34, 0.0), Vector3.ZERO, 6)
		# Curved spout angled forward-left (-X, +Z) so it stays completely clear of the right curtain
		var spout_pts: Array[Vector3] = RoundKit.curve([
			kat + Vector3(-0.11, 0.10, 0.10),
			kat + Vector3(-0.18, 0.19, 0.16),
			kat + Vector3(-0.21, 0.28, 0.18),
		], 3)
		k.tube(spout_pts, 0.026, SLATE_HI, 6, 0.65)
		# Arched overhead handle with wooden grip oriented cleanly with the turned kettle
		var handle_pts: Array[Vector3] = RoundKit.curve([
			kat + Vector3(-0.10, 0.22, -0.10),
			kat + Vector3(-0.06, 0.40, -0.06),
			kat + Vector3(0.06, 0.40, 0.06),
			kat + Vector3(0.10, 0.22, 0.10),
		], 3)
		k.tube(handle_pts, 0.016, BRASS_LOW, 5)
		k.rod(kat + Vector3(-0.045, 0.385, -0.045), kat + Vector3(0.045, 0.385, 0.045), 0.024, WOOD_HI, 6)

		# Turn the cup over the rim and down the inside to the tea or the bottom.
		var level: float = 0.092 if with_tea else 0.030
		var bowl: Array[Vector2] = [
			Vector2(0, 0.016), Vector2(0.044, 0.016), Vector2(0.056, 0.028), Vector2(0.068, 0.104),
			Vector2(0.056, 0.104), Vector2(0.054 if with_tea else 0.040, level), Vector2(0, level),
		]
		var tints: Array[Color] = [CREAM_MID, CREAM_HI, CREAM_HI, CREAM_HI, CREAM_MID, TEA_HI if with_tea else CREAM_LOW]
		var saucer: Array[Vector2] = [Vector2.ZERO, Vector2(0.075, 0), Vector2(0.095, 0.012), Vector2(0.090, 0.018), Vector2(0, 0.018)]
		for cup: int in 4:
			var ang: float = -0.35 + float(cup) * 1.27 + PI
			var cpos := Vector3(0.32, 0.645, 0.0).rotated(Vector3.UP, ang)
			k.lathe(saucer, [CREAM_MID], cpos, Vector3.ZERO, 10)
			k.lathe(bowl, tints, cpos, Vector3.ZERO, 10)
			# Tiny curved ear handle pointing outward
			var hdir := Vector3(cos(ang), 0.0, -sin(ang))
			k.ring(0.028, 0.009, CREAM_MID, cpos + Vector3(0.0, 0.06, 0.0) + hdir * 0.065, Vector3(90.0, rad_to_deg(ang), 0.0), 6)
	)


# --- 6. Way Out Step & Small Cave Stones --------------------------------------

static func way_out_mesh() -> ArrayMesh:
	return RoundKit.made("cave_way_out_r4", func(k: RoundKit) -> void:
		# Worn cave-stone stepping threshold in warm cave colors with softly rounded edges
		k.box(Vector3(2.04, 0.10, 2.00), ROCK_LOW, Vector3(0.0, 0.04, 0.0), Vector3(0.0, 1.5, 0.0), 0.24, 0.045)
		k.box(Vector3(1.86, 0.09, 1.82), ROCK_HI, Vector3(-0.02, 0.10, -0.02), Vector3(0.0, -1.0, 0.0), 0.22, 0.04)
		# Gently worn lighter sandstone tread slabs on top
		k.box(Vector3(1.02, 0.045, 1.48), STEP_WORN, Vector3(-0.34, 0.14, 0.02), Vector3(0.0, 2.0, 0.0), 0.18, 0.02)
		k.box(Vector3(0.76, 0.042, 1.38), ROCK_HI, Vector3(0.46, 0.135, -0.04), Vector3(0.0, -2.5, 0.0), 0.16, 0.02)
		# Small worn stone chips & pebbles tucked around the step edges
		k.ball(Vector3(0.24, 0.12, 0.20), ROCK_MID, Vector3(-0.88, 0.06, 0.88), Vector3(0.0, 18.0, 0.0), 6)
		k.ball(Vector3(0.18, 0.10, 0.16), STEP_WORN, Vector3(-0.68, 0.05, 0.98), Vector3.ZERO, 5)
		k.ball(Vector3(0.22, 0.11, 0.18), ROCK_HI, Vector3(0.84, 0.06, -0.86), Vector3(0.0, -24.0, 0.0), 6)
		k.ball(Vector3(0.16, 0.09, 0.15), ROCK_LOW, Vector3(0.94, 0.05, 0.72), Vector3.ZERO, 5)
		k.ball(Vector3(0.14, 0.08, 0.13), STEP_WORN, Vector3(0.18, 0.05, 0.96), Vector3.ZERO, 5)
		# Flanking rounded boulder clusters seated cleanly in the ground
		for sx: float in [-1.0, 1.0]:
			k.ball(Vector3(0.92, 0.78, 1.18), ROCK_MID, Vector3(sx * 1.32, 0.28, 0.0), Vector3(4.0, sx * 16.0, -sx * 8.0), 7)
			k.ball(Vector3(0.56, 0.48, 0.64), ROCK_HI, Vector3(sx * 1.14, 0.44, -0.34), Vector3(-6.0, sx * 22.0, 0.0), 6)
			k.ball(Vector3(0.50, 0.36, 0.56), ROCK_LOW, Vector3(sx * 1.52, 0.16, 0.44), Vector3.ZERO, 6)
	)


static func small_stone_cluster_mesh(variant: int) -> ArrayMesh:
	var key: String = "cave_small_stone_%d" % variant
	return RoundKit.made(key, func(k: RoundKit) -> void:
		var flip: float = 1.0 if variant % 2 == 0 else -1.0
		k.ball(Vector3(0.56, 0.34, 0.46), ROCK_LOW, Vector3(0.0, 0.12, 0.0), Vector3(4.0, float(variant) * 35.0, -5.0), 6)
		k.ball(Vector3(0.34, 0.24, 0.30), ROCK_MID, Vector3(0.24 * flip, 0.08, 0.14), Vector3(0.0, 20.0, 8.0), 5)
		k.ball(Vector3(0.24, 0.18, 0.22), ROCK_HI, Vector3(-0.20 * flip, 0.06, -0.10), Vector3.ZERO, 5)
	)


# --- 7. Gallery Door & Vintage Radio ------------------------------------------

static func gallery_door_frame_mesh() -> ArrayMesh:
	return RoundKit.made("cave_gallery_frame_r2", func(k: RoundKit) -> void:
		# Local origin is at `door = cell_to_world(LowerGallery.PILLAR)`
		var fx: float = -1.06
		# Dark recessed doorway backing
		k.box(Vector3(0.14, 1.72, 1.46), ROCK_DEEP, Vector3(fx - 0.06, 0.86, 0.0), Vector3.ZERO, 0.04, 0.02)
		# Chunky timber side posts + heavy top lintel beam
		for sz: float in [-0.82, 0.82]:
			k.box(Vector3(0.20, 1.88, 0.20), WOOD_MID, Vector3(fx + 0.04, 0.94, sz), Vector3.ZERO, 0.035, 0.02)
			# Brass corner strap fitting + wooden peg
			k.box(Vector3(0.23, 0.14, 0.23), BRASS_MID, Vector3(fx + 0.04, 1.74, sz), Vector3.ZERO, 0.02, 0.01)
			k.can(0.034, 0.034, 0.26, WOOD_HI, Vector3(fx + 0.08, 1.74, sz), Vector3(0.0, 0.0, 90.0), 6, 0.008)
			# Base stone plinth under each post
			k.box(Vector3(0.26, 0.16, 0.26), ROCK_LOW, Vector3(fx + 0.04, 0.08, sz), Vector3.ZERO, 0.04, 0.02)
		# Heavy top timber lintel beam with peg ends
		k.box(Vector3(0.24, 0.22, 2.02), WOOD_HI, Vector3(fx + 0.04, 1.86, 0.0), Vector3.ZERO, 0.04, 0.022)
		# Brass curtain rod & end finials
		k.rod(Vector3(fx + 0.18, 1.72, -0.84), Vector3(fx + 0.18, 1.72, 0.84), 0.028, BRASS_HI, 7)
		for sz: float in [-0.86, 0.86]:
			k.ball(Vector3(0.08, 0.08, 0.08), BRASS_HI, Vector3(fx + 0.18, 1.72, sz), Vector3.ZERO, 5)
		# Grounded wooden plank ramp sloping flush DOWN from doorway (-X) into cave floor (+X)
		for p: int in 4:
			var pz: float = -0.42 + float(p) * 0.28
			var pt: Color = WOOD_MID if p % 2 == 0 else WOOD_HI
			k.box(Vector3(1.26, 0.09, 0.24), pt, Vector3(-0.45, 0.08, pz), Vector3(0.0, 0.0, -10.5), 0.022, 0.012)
		# Solid dark timber base wedges extending all the way to the front edge & embedded below y = 0
		k.box(Vector3(0.52, 0.22, 1.12), WOOD_DARK, Vector3(-0.82, 0.05, 0.0), Vector3.ZERO, 0.025, 0.012)
		k.box(Vector3(0.74, 0.12, 1.10), WOOD_DARK, Vector3(-0.24, 0.00, 0.0), Vector3(0.0, 0.0, -6.0), 0.025, 0.012)
	)


static func gallery_cloth_mesh() -> ArrayMesh:
	return RoundKit.made("cave_gallery_cloth_r2", func(k: RoundKit) -> void:
		# Heavy draped wool curtain hanging across the gallery doorway (local origin at `at + RIGHT * 0.14`)
		for r_i: int in 6:
			var rz: float = -0.68 + float(r_i) * 0.272
			k.ring(0.044, 0.012, BRASS_HI, Vector3(0.04, 0.90, rz), Vector3.ZERO, 6)
		var cols: int = 18
		var v_steps: Array[float] = [0.0, 0.14, 0.36, 0.62, 0.84, 1.0]
		var rows: Array[PackedVector3Array] = []
		var col_tints: Array[Color] = []
		for c: int in cols:
			var u: float = (float(c) + 0.5) / float(cols)
			var w: float = 0.65 * sin(u * TAU * 3.0 + 0.4) + 0.35 * sin(u * TAU * 5.0 - 0.7)
			col_tints.append(WOOL_LOW.lerp(WOOL_HI, clampf(0.5 + w * 0.45, 0.0, 1.0)))
		for v: float in v_steps:
			var row := PackedVector3Array()
			var amp: float = lerpf(0.095, 0.025, v)
			var flare: float = lerpf(0.04, 0.0, v)
			for c: int in cols + 1:
				var u: float = float(c) / float(cols)
				var z: float = lerpf(-0.78 - flare, 0.78 + flare, u)
				var w: float = 0.65 * sin(u * TAU * 3.0 + 0.4) + 0.35 * sin(u * TAU * 5.0 - 0.7)
				var x: float = 0.05 + amp * w + (1.0 - v) * 0.03
				var y: float = lerpf(-0.75, 0.88, v) + (1.0 - v) * (0.035 * absf(sin(u * PI * 6.0)))
				row.append(Vector3(x, y, z))
			rows.append(row)
		k.cloth(rows, func(r: int, c: int) -> Color:
			if r == 0:
				return BRASS_MID.lerp(WOOL_LOW, 0.35)
			return col_tints[c % cols]
		)
	)


static func radio_mesh() -> ArrayMesh:
	return RoundKit.made("cave_radio_r1", func(k: RoundKit) -> void:
		# Fits comfortably inside click box (1.15 x 1.35 x 0.95)
		# Low wooden table stand (y = 0.0 to 0.62)
		k.box(Vector3(1.04, 0.07, 0.82), WOOD_HI, Vector3(0.0, 0.60, 0.0), Vector3.ZERO, 0.05, 0.02)
		k.box(Vector3(0.92, 0.05, 0.70), WOOD_MID, Vector3(0.0, 0.22, 0.0), Vector3.ZERO, 0.04, 0.015)
		for lx: float in [-0.42, 0.42]:
			for lz: float in [-0.30, 0.30]:
				k.can(0.044, 0.036, 0.58, WOOD_DARK, Vector3(lx, 0.0, lz), Vector3.ZERO, 6, 0.01)

		# Rounded vintage radio case (y = 0.63 to 1.20)
		k.box(Vector3(0.88, 0.56, 0.52), INK_MID, Vector3(0.0, 0.91, 0.0), Vector3.ZERO, 0.11, 0.07)
		# Warm wood trim arch framing the front
		k.box(Vector3(0.76, 0.44, 0.06), WOOD_MID, Vector3(0.0, 0.91, 0.24), Vector3.ZERO, 0.07, 0.02)
		# Woven speaker cloth panel on the left/upper front
		k.box(Vector3(0.42, 0.32, 0.04), CREAM_MID, Vector3(-0.14, 0.93, 0.265), Vector3.ZERO, 0.04, 0.01)
		for s: int in 4:
			var sy: float = 0.82 + float(s) * 0.072
			k.square_box(Vector3(0.38, 0.018, 0.025), WOOD_DARK, Vector3(-0.14, sy, 0.285))
		# Warm lit tuning dial window on the right
		k.box(Vector3(0.22, 0.14, 0.035), DIAL_WARM, Vector3(0.20, 1.00, 0.268), Vector3.ZERO, 0.025, 0.008, RoundKit.GLOW)
		k.square_box(Vector3(0.018, 0.10, 0.02), BERRY_HI, Vector3(0.22, 1.00, 0.285))
		# Two chunky brass knobs protruding from the front
		for kx: float in [0.13, 0.28]:
			k.can(0.058, 0.052, 0.055, BRASS_HI, Vector3(kx, 0.81, 0.275), Vector3(90.0, 0.0, 0.0), 10, 0.012)
			k.can(0.028, 0.028, 0.025, BRASS_LOW, Vector3(kx, 0.81, 0.315), Vector3(90.0, 0.0, 0.0), 8, 0.005)
		# Brass aerial mount + gently bent aerial wire with tip ball
		k.can(0.042, 0.032, 0.05, BRASS_LOW, Vector3(0.32, 1.18, -0.06), Vector3.ZERO, 7, 0.008)
		var aerial_pts: Array[Vector3] = RoundKit.curve([
			Vector3(0.32, 1.21, -0.06),
			Vector3(0.33, 1.38, -0.04),
			Vector3(0.38, 1.54, 0.02),
			Vector3(0.45, 1.66, 0.06),
		], 3)
		k.tube(aerial_pts, 0.014, BRASS_HI, 5, 0.7)
		k.ball(Vector3(0.048, 0.048, 0.048), BRASS_HI, Vector3(0.45, 1.67, 0.06), Vector3.ZERO, 5)
	)
