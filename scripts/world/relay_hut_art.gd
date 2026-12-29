class_name RelayHutArt
extends RefCounted
## Hand-made mesh builders for the Relay Hut (slice 847).
## Every shape is a closed, outward-wound shell written into a single SurfaceTool.

const WALL := Color("#7d8f96")
const WALL_WARM := Color("#889496")
const WALL_PATCH := Color("#9c8370")
const DARK := Color("#2c333a")
const IRON := Color("#3a4048")
const STEEL := Color("#aab6bd")
const BRASS := Color("#d4a45a")
const WOOD := Color("#9b7350")
const WOOD_DARK := Color("#6f4e35")
const WOOD_LIGHT := Color("#b68b62")
const RUST := Color("#994f3e")
const SOCK := Color("#d45150")
const SAGE := Color("#7d9870")
const PLUM := Color("#7a556b")
const OCHRE := Color("#c8984c")
const CREAM := Color("#e9d7ad")
const OAT := Color("#d8c298")
const SNOW := Color("#eef5fa")
const SNOW_SHADE := Color("#cfe0ec")
const WARM := Color("#ffcf87")
const GLOW := Color("#ff8a3a")
const GLOW_HI := Color("#ffbe5c")
const RED := Color("#c8372a")
const INK := Color("#182236")
const CORD := Color("#dbae71")
const LAMP_GREEN := Color("#6fdc74")


# --- Closed manifold primitives ------------------------------------------------------

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	st.set_color(tint)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_tri(st, a, b, c, tint)
	_tri(st, a, c, d, tint)


## Exact-bound closed box with subtle vertical shading. 12 triangles.
static func box(st: SurfaceTool, at: Vector3, size: Vector3, tint: Color, turn := Basis.IDENTITY) -> void:
	var h: Vector3 = size * 0.5
	var p: Array[Vector3] = []
	for sy: float in [-1.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				p.append(at + turn * Vector3(sx * h.x, sy * h.y, sz * h.z))
	# Indices: 0(-,-,-) 1(-,-,+) 2(+,-,-) 3(+,-,+) 4(-,+,-) 5(-,+,+) 6(+,+,-) 7(+,+,+)
	var low := tint.darkened(0.18)
	var mid := tint.darkened(0.06)
	var hi := tint.lightened(0.05)
	_quad(st, p[0], p[1], p[3], p[2], low)  # -Y
	_quad(st, p[4], p[6], p[7], p[5], hi)   # +Y
	_quad(st, p[0], p[2], p[6], p[4], mid)  # -Z
	_quad(st, p[1], p[5], p[7], p[3], mid)  # +Z
	_quad(st, p[0], p[4], p[5], p[1], tint) # -X
	_quad(st, p[2], p[3], p[7], p[6], tint) # +X


## Closed chamfered box whose outer faces lie exactly at `at +- size * 0.5`.
## 44 triangles, chunky rounded silhouette, guaranteed closed & outward-wound.
static func bevel_box(st: SurfaceTool, at: Vector3, size: Vector3, tint: Color, bevel: float = 0.03, turn := Basis.IDENTITY) -> void:
	var h: Vector3 = size * 0.5
	var bx: float = minf(bevel, h.x * 0.42)
	var by: float = minf(bevel, h.y * 0.42)
	var bz: float = minf(bevel, h.z * 0.42)
	var ys: Array[float] = [-h.y, -h.y + by, h.y - by, h.y]
	var rings: Array[PackedVector3Array] = []
	for r: int in 4:
		var cap: bool = (r == 0 or r == 3)
		var ox: float = h.x - bx * (0.72 if cap else 0.0)
		var oz: float = h.z - bz * (0.72 if cap else 0.0)
		var ix: float = h.x - bx * (1.15 if cap else 1.0)
		var iz: float = h.z - bz * (1.15 if cap else 1.0)
		var y: float = ys[r]
		var pts: Array[Vector2] = [
			Vector2(ox, -iz), Vector2(ox, iz),
			Vector2(ix, oz), Vector2(-ix, oz),
			Vector2(-ox, iz), Vector2(-ox, -iz),
			Vector2(-ix, -oz), Vector2(ix, -oz),
		]
		var ring := PackedVector3Array()
		for pt: Vector2 in pts:
			ring.append(at + turn * Vector3(pt.x, y, pt.y))
		rings.append(ring)
	var bot_c: Vector3 = at + turn * Vector3(0.0, -h.y, 0.0)
	var top_c: Vector3 = at + turn * Vector3(0.0, h.y, 0.0)
	var shades: Array[Color] = [tint.darkened(0.16), tint.darkened(0.04), tint.lightened(0.04)]
	for i: int in 8:
		var j: int = (i + 1) % 8
		_tri(st, bot_c, rings[0][j], rings[0][i], tint.darkened(0.2))
		for r: int in 3:
			_quad(st, rings[r][i], rings[r][j], rings[r + 1][j], rings[r + 1][i], shades[r])
		_tri(st, rings[3][i], rings[3][j], top_c, tint.lightened(0.08))


## Closed lathe solid around local +Y. Profile points are (radius, y); first and last must have r > 0.
static func lathe(st: SurfaceTool, at: Vector3, profile: Array[Vector2], colors: Array[Color], segs: int = 10, turn := Basis.IDENTITY) -> void:
	var n: int = profile.size()
	var rings: Array[PackedVector3Array] = []
	for p: Vector2 in profile:
		var ring := PackedVector3Array()
		for i: int in segs:
			var a: float = TAU * i / segs
			ring.append(at + turn * Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
		rings.append(ring)
	var bot_c: Vector3 = at + turn * Vector3(0.0, profile[0].y, 0.0)
	var top_c: Vector3 = at + turn * Vector3(0.0, profile[n - 1].y, 0.0)
	var c_bot: Color = colors[0].darkened(0.18)
	var c_top: Color = colors[colors.size() - 1].lightened(0.06)
	for i: int in segs:
		var j: int = (i + 1) % segs
		_tri(st, bot_c, rings[0][j], rings[0][i], c_bot)
		for r: int in n - 1:
			var c: Color = colors[mini(r, colors.size() - 1)]
			_quad(st, rings[r][i], rings[r][j], rings[r + 1][j], rings[r + 1][i], c)
		_tri(st, rings[n - 1][i], rings[n - 1][j], top_c, c_top)


## Closed tapered cylinder between two world points `a` and `b`.
static func cyl(st: SurfaceTool, a: Vector3, b: Vector3, r_a: float, r_b: float, tint: Color, segs: int = 8) -> void:
	var axis: Vector3 = b - a
	var length: float = axis.length()
	if length < 0.0001:
		return
	var up: Vector3 = axis / length
	var ref: Vector3 = Vector3.RIGHT if absf(up.y) > 0.9 else Vector3.UP
	var x_dir: Vector3 = up.cross(ref).normalized()
	var z_dir: Vector3 = x_dir.cross(up).normalized()
	var basis := Basis(x_dir, up, z_dir)
	lathe(st, a, [Vector2(r_a, 0.0), Vector2(r_b, length)], [tint], segs, basis)


## Closed torus ring lying in local XZ plane around `at`.
static func torus(st: SurfaceTool, at: Vector3, major_r: float, minor_r: float, tint: Color, segs: int = 12, tube_segs: int = 6, turn := Basis.IDENTITY) -> void:
	var rings: Array[PackedVector3Array] = []
	for i: int in segs:
		var a: float = TAU * i / segs
		var radial := Vector3(cos(a), 0.0, sin(a))
		var center := radial * major_r
		var ring := PackedVector3Array()
		for k: int in tube_segs:
			var b: float = TAU * k / tube_segs
			var pt := center + radial * (cos(b) * minor_r) + Vector3.UP * (sin(b) * minor_r)
			ring.append(at + turn * pt)
		rings.append(ring)
	for i: int in segs:
		var i2: int = (i + 1) % segs
		for k: int in tube_segs:
			var k2: int = (k + 1) % tube_segs
			var shade: float = sin(TAU * (k + 0.5) / tube_segs)
			var c: Color = tint.lightened(0.06 * shade) if shade > 0.0 else tint.darkened(-0.14 * shade)
			_quad(st, rings[i][k], rings[i2][k], rings[i2][k2], rings[i][k2], c)


## Closed soft puff/pillow/snowball with optional top dent.
static func cushion(st: SurfaceTool, at: Vector3, size: Vector3, tint: Color, segs: int = 10, dent: float = 0.0, turn := Basis.IDENTITY, roundness: float = 0.72) -> void:
	var h: Vector3 = size * 0.5
	var rows: Array[Vector2] = [
		Vector2(0.55, -0.92), Vector2(0.94, -0.45), Vector2(1.0, 0.05),
		Vector2(0.92, 0.55), Vector2(0.58, 0.92),
	]
	var rings: Array[PackedVector3Array] = []
	for r: int in rows.size():
		var ring := PackedVector3Array()
		var rad: float = rows[r].x
		var ry: float = rows[r].y
		for i: int in segs:
			var a: float = TAU * i / segs
			var ca: float = cos(a)
			var sa: float = sin(a)
			var sq_x: float = signf(ca) * pow(absf(ca), roundness)
			var sq_z: float = signf(sa) * pow(absf(sa), roundness)
			ring.append(at + turn * Vector3(sq_x * h.x * rad, ry * h.y, sq_z * h.z * rad))
		rings.append(ring)
	var bot_c: Vector3 = at + turn * Vector3(0.0, -h.y, 0.0)
	var top_c: Vector3 = at + turn * Vector3(0.0, h.y * (1.0 - dent), 0.0)
	for i: int in segs:
		var j: int = (i + 1) % segs
		_tri(st, bot_c, rings[0][j], rings[0][i], tint.darkened(0.18))
		for r: int in rows.size() - 1:
			var t: float = float(r) / float(rows.size() - 1)
			var c: Color = tint.darkened(0.12 * (1.0 - t))
			_quad(st, rings[r][i], rings[r][j], rings[r + 1][j], rings[r + 1][i], c)
		_tri(st, rings[rows.size() - 1][i], rings[rows.size() - 1][j], top_c, tint.lightened(0.06))


## Closed multi-segment curved pipe/cord along a polyline with parallel-transported frame.
static func pipe(st: SurfaceTool, pts: Array[Vector3], r: float, tint: Color, segs: int = 6) -> void:
	if pts.size() < 2:
		return
	var rings: Array[PackedVector3Array] = []
	var x_d := Vector3.ZERO
	for idx: int in pts.size():
		var dir: Vector3 = (pts[mini(idx + 1, pts.size() - 1)] - pts[maxi(idx - 1, 0)]).normalized()
		if dir.length_squared() < 0.0001:
			dir = Vector3.UP
		if x_d == Vector3.ZERO:
			var ref: Vector3 = Vector3.RIGHT if absf(dir.y) > 0.9 else Vector3.UP
			x_d = dir.cross(ref).normalized()
		else:
			x_d = x_d - dir * x_d.dot(dir)
			if x_d.length_squared() < 0.0001:
				var ref: Vector3 = Vector3.RIGHT if absf(dir.y) > 0.9 else Vector3.UP
				x_d = dir.cross(ref).normalized()
			else:
				x_d = x_d.normalized()
		var z_d: Vector3 = x_d.cross(dir).normalized()
		var ring := PackedVector3Array()
		for i: int in segs:
			var a: float = TAU * i / segs
			ring.append(pts[idx] + (x_d * cos(a) + z_d * sin(a)) * r)
		rings.append(ring)
	for i: int in segs:
		var j: int = (i + 1) % segs
		_tri(st, pts[0], rings[0][j], rings[0][i], tint.darkened(0.15))
		for idx: int in pts.size() - 1:
			_quad(st, rings[idx][i], rings[idx][j], rings[idx + 1][j], rings[idx + 1][i], tint)
		_tri(st, rings[pts.size() - 1][i], rings[pts.size() - 1][j], pts[pts.size() - 1], tint.lightened(0.05))


## Closed extruded square-to-circle wall frame around a circular porthole opening on the left wall.
static func porthole_surround(st: SurfaceTool, x_back: float, x_front: float, cy: float, cz: float, r_in: float, half_sq: float, tint: Color, segs: int = 16) -> void:
	var fi := PackedVector3Array()
	var fo := PackedVector3Array()
	var bi := PackedVector3Array()
	var bo := PackedVector3Array()
	for i: int in segs:
		var a: float = TAU * i / segs
		var ca: float = cos(a)
		var sa: float = sin(a)
		var sq_s: float = half_sq / maxf(absf(ca), absf(sa))
		fi.append(Vector3(x_front, cy + sa * r_in, cz + ca * r_in))
		fo.append(Vector3(x_front, cy + sa * sq_s, cz + ca * sq_s))
		bi.append(Vector3(x_back, cy + sa * r_in, cz + ca * r_in))
		bo.append(Vector3(x_back, cy + sa * sq_s, cz + ca * sq_s))
	var shade_in: Color = tint.darkened(0.16)
	var shade_out: Color = tint.darkened(0.08)
	for i: int in segs:
		var j: int = (i + 1) % segs
		_quad(st, fi[i], fo[i], fo[j], fi[j], tint)
		_quad(st, bi[i], bi[j], bo[j], bo[i], shade_out)
		_quad(st, bi[i], fi[i], fi[j], bi[j], shade_in)
		_quad(st, bo[i], bo[j], fo[j], fo[i], shade_out)


## Closed oval-clipped plank slice for the round tabletop.
## Spans z in [z_lo, z_hi], clipped cleanly to the ellipse (cx, cz, rx, rz).
static func round_plank(st: SurfaceTool, cx: float, cz: float, rx: float, rz: float, z_lo: float, z_hi: float, y_bot: float, y_top: float, tint: Color) -> void:
	var steps: int = 5
	var bot_loop := PackedVector3Array()
	var top_loop := PackedVector3Array()
	var mid_z: float = (z_lo + z_hi) * 0.5
	# Right arc (+X) from z_lo -> z_hi, then left arc (-X) from z_hi -> z_lo (clockwise from +Y).
	var rim_2d: Array[Vector2] = []
	for s: int in steps:
		var z: float = lerpf(z_lo, z_hi, float(s) / float(steps - 1))
		var nz: float = clampf((z - cz) / rz, -0.995, 0.995)
		var hx: float = rx * sqrt(maxf(0.004, 1.0 - nz * nz))
		rim_2d.append(Vector2(cx + hx, z))
	for s: int in steps:
		var z: float = lerpf(z_hi, z_lo, float(s) / float(steps - 1))
		var nz: float = clampf((z - cz) / rz, -0.995, 0.995)
		var hx: float = rx * sqrt(maxf(0.004, 1.0 - nz * nz))
		rim_2d.append(Vector2(cx - hx, z))
	var n: int = rim_2d.size()
	for pt: Vector2 in rim_2d:
		bot_loop.append(Vector3(pt.x, y_bot, pt.y))
		var to_c := Vector2(cx - pt.x, mid_z - pt.y)
		var inset_pt := pt + to_c.normalized() * minf(0.006, to_c.length() * 0.2)
		top_loop.append(Vector3(inset_pt.x, y_top, inset_pt.y))
	var bot_c := Vector3(cx, y_bot, mid_z)
	var top_c := Vector3(cx, y_top, mid_z)
	for i: int in n:
		var j: int = (i + 1) % n
		_tri(st, bot_c, bot_loop[j], bot_loop[i], tint.darkened(0.2))
		_quad(st, bot_loop[i], bot_loop[j], top_loop[j], top_loop[i], tint.darkened(0.08))
		_tri(st, top_loop[i], top_loop[j], top_c, tint.lightened(0.04))


# --- 1. Walls and floor (`CrawlGroundBoards`) ----------------------------------------

static func draw_shell(st: SurfaceTool) -> void:
	# 14 warm worn floorboards (top at y = 0.0) with subtle tone variation & butt seams.
	for i: int in 14:
		var x: float = (i - 6.5) * 0.72
		var tone: Color = [WOOD, WOOD.darkened(0.11), WOOD_LIGHT.darkened(0.08), WOOD.darkened(0.16)][i % 4]
		var split: float = -0.8 + 1.6 * fmod(absf(sin(i * 2.7)), 1.0)
		var len_a: float = (split - (-3.1)) - 0.008
		var len_b: float = (3.1 - split) - 0.008
		box(st, Vector3(x, -0.11, -3.1 + len_a * 0.5), Vector3(0.708, 0.22, len_a), tone)
		box(st, Vector3(x, -0.11, split + 0.008 + len_b * 0.5), Vector3(0.708, 0.22, len_b), tone.darkened(0.06))
	# Dark subfloor directly beneath the plank grooves (top at y = -0.008) so no floor cell has a gap.
	box(st, Vector3(0.0, -0.058, 0.0), Vector3(10.1, 0.1, 6.22), WOOD_DARK.darkened(0.35))

	# Rag rug laid flat into the floor boards under the middle / round table (y = 0.004..0.016).
	var rug_c := Vector3(-0.02, 0.006, 0.52)
	var rug_layers: Array = [
		[Vector2(2.45, 2.02), RUST.darkened(0.1), 0.004],
		[Vector2(2.14, 1.72), OAT, 0.007],
		[Vector2(1.80, 1.40), SAGE.darkened(0.08), 0.010],
		[Vector2(1.42, 1.06), PLUM.lightened(0.06), 0.013],
		[Vector2(1.02, 0.72), OCHRE.darkened(0.06), 0.016],
	]
	for layer: Array in rug_layers:
		var sz: Vector2 = layer[0]
		var col: Color = layer[1]
		var top_y: float = layer[2]
		box(st, Vector3(rug_c.x, top_y * 0.5, rug_c.z), Vector3(sz.x, top_y, sz.y), col)
	# Woven fringe tassels joined directly into the rug's left and right edges (overlap 0.06 m inside x +- 1.225).
	for side: int in [-1, 1]:
		for k: int in 7:
			var fz: float = rug_c.z + (k - 3.0) * 0.28
			box(st, Vector3(rug_c.x + side * 1.245, 0.004, fz), Vector3(0.16, 0.007, 0.075), CREAM.darkened(0.08 * (k % 2)))

	# Back wall (i = -5..5) with patched panels, ribs, stitched metal patches, and smoother lumpy snow + drips.
	for i: int in range(-5, 6):
		var recess: float = 0.53 if i < -1 else 0.0
		var wz: float = -3.27 - recess
		var panel_tint: Color = WALL if i % 2 == 0 else WALL_WARM.darkened(0.04)
		bevel_box(st, Vector3(i, 1.36, wz), Vector3(1.04, 2.96, 0.54), panel_tint, 0.06)
		# Lower timber skirting board along the bottom of the back wall.
		box(st, Vector3(i, 0.24, wz + 0.275), Vector3(1.01, 0.48, 0.05), WOOD_DARK.lightened(0.05 * (i % 2)))
		# Vertical steel rib posts with bottom flange plates.
		var px: float = i - 0.5
		bevel_box(st, Vector3(px, 1.4, -3.02 - recess), Vector3(0.15, 2.96, 0.30 + recess), STEEL.darkened(0.06), 0.025)
		box(st, Vector3(px, 0.09, -2.86 - recess * 0.5), Vector3(0.22, 0.16, 0.12), IRON)
		# Patched repair plates on selected panels (lifted off the wall face by > 0.006 m).
		if i in [-4, -2, 1, 4]:
			var py: float = 1.15 + 0.32 * sin(i * 2.1)
			var pcol: Color = WALL_PATCH if i % 2 == 0 else STEEL.darkened(0.14)
			var pface: float = wz + 0.285
			box(st, Vector3(i + 0.08 * sin(i), py, pface), Vector3(0.52, 0.38, 0.028), pcol, Basis(Vector3.BACK, 0.07 * sin(i * 1.9)))
			for rx: float in [-0.20, 0.20]:
				for ry: float in [-0.13, 0.13]:
					box(st, Vector3(i + 0.08 * sin(i) + rx, py + ry, pface + 0.018), Vector3(0.036, 0.036, 0.018), IRON)
		# Smoother, more uneven layered snow puffs along the back wall tops (roundness 0.94, segs 12).
		var sy: float = 2.94 + sin(i * 3.9) * 0.11
		var sx_off: float = 0.12 * cos(i * 2.3)
		var tilt_a := Basis(Vector3.BACK, 0.09 * sin(i * 1.7)) * Basis(Vector3.RIGHT, 0.06 * cos(i * 2.1))
		cushion(st, Vector3(i + sx_off, sy, -3.22 - recess), Vector3(1.52 + 0.18 * sin(i * 1.4), 0.54 + 0.10 * cos(i * 2.6), 1.38), SNOW, 12, 0.0, tilt_a, 0.94)
		cushion(st, Vector3(i + 0.42 - sx_off, sy + 0.07 * sin(i * 3.1), -3.08 - recess), Vector3(0.96 + 0.14 * cos(i * 1.9), 0.40 + 0.08 * sin(i * 2.2), 0.96), SNOW_SHADE.lightened(0.5), 10, 0.0, Basis.IDENTITY, 0.95)
		# Varied snow drips of different lengths hanging from the eaves.
		if i in [-5, -4, -2, -1, 0, 2, 3, 4]:
			var dx: float = i + 0.22 * cos(i * 2.1)
			var drip_h: float = [0.34, 0.18, 0.29, 0.40, 0.16, 0.36, 0.22, 0.30][posmod(i + 5, 8)]
			var drip_r: float = 0.055 + 0.025 * absf(sin(i * 1.7))
			cyl(st, Vector3(dx, sy - 0.10, -2.71 - recess), Vector3(dx, sy - 0.10 - drip_h, -2.69 - recess), drip_r, 0.015, SNOW, 7)

	# Seamless continuation of the stove flue pipe into the recessed back wall + round wall collar.
	var flue_at := Vector3(-2.96, 1.47, -3.445)
	cyl(st, flue_at, Vector3(-2.96, 1.47, -3.58), 0.095, 0.095, DARK, 8)
	torus(st, Vector3(-2.96, 1.47, -3.53), 0.125, 0.032, STEEL.darkened(0.14), 10, 5, Basis(Vector3.RIGHT, PI * 0.5))

	# Side walls: left wall matches back wall (tinted panels, vertical posts, skirting board, patches, smooth snow + drips).
	# Around the frosted porthole at (y = 1.97, z = -1.37), recess wall to x = -5.20 with a neat rounded opening and drop the z = -1.5 post.
	for side: int in [-1, 1]:
		for i: int in range(-3, 4):
			var h: float = 0.45 if side == 1 or i >= 2 else 2.65
			if side == -1 and h > 1.0:
				var ltint: Color = WALL if i % 2 == 0 else WALL_WARM.darkened(0.05)
				if i in [-2, -1]:
					# Recessed backing panel behind porthole bay (front face at x = -5.20, behind steel rim x = -5.19..-5.00).
					box(st, Vector3(-5.35, 1.25, i), Vector3(0.30, 2.78, 1.0), ltint.darkened(0.06))
				else:
					bevel_box(st, Vector3(-5.24, h * 0.45, i), Vector3(0.52, h, 1.04), ltint, 0.05)
				# Timber skirting board at floor level (matching the back wall; no mid-height rail!).
				box(st, Vector3(-4.97, 0.24, i), Vector3(0.05, 0.48, 1.01), WOOD_DARK.lightened(0.05 * (i % 2)))
				# Vertical steel rib post between left wall panels (omit z = -1.5 so it never cuts the porthole).
				if i != -1:
					bevel_box(st, Vector3(-4.99, h * 0.46, i - 0.5), Vector3(0.24, h * 0.96, 0.14), STEEL.darkened(0.06), 0.022)
				# Smoother uneven snow puffs on tall left wall + drips (kept high and back over porthole bay).
				var lsy: float = 2.80 + 0.02 * sin(i * 2.4) if i in [-2, -1] else 2.58 + 0.09 * sin(i * 2.4)
				if i in [-2, -1]:
					cushion(st, Vector3(-5.36, lsy, i + 0.06 * cos(i * 1.9)), Vector3(0.84, 0.36, 1.24), SNOW, 10, 0.0, Basis(Vector3.RIGHT, 0.05 * sin(i * 2.0)), 0.94)
				else:
					cushion(st, Vector3(-5.22, lsy, i + 0.08 * cos(i * 1.9)), Vector3(1.16, 0.46 + 0.08 * cos(i * 2.1), 1.32), SNOW, 11, 0.0, Basis(Vector3.RIGHT, 0.07 * sin(i * 2.0)), 0.94)
					cushion(st, Vector3(-5.10, lsy + 0.04, i + 0.38), Vector3(0.82, 0.34, 0.88), SNOW_SHADE.lightened(0.5), 9, 0.0, Basis.IDENTITY, 0.95)
				if i in [-3, 0, 1]:
					var ldrip_h: float = 0.20 + 0.14 * absf(sin(i * 2.7 + 0.6))
					cyl(st, Vector3(-4.78, lsy - 0.08, i + 0.16), Vector3(-4.76, lsy - 0.08 - ldrip_h, i + 0.16), 0.062, 0.015, SNOW, 7)
			else:
				var tint: Color = WALL.darkened(0.18 + 0.05 * (i & 1))
				bevel_box(st, Vector3(5.24 * side, h * 0.45, i), Vector3(0.52, h, 1.06), tint, 0.05)

	# Full-thickness wall surround (x = -5.20..-4.98) framing a neat circular opening around DailyDial's frosted porthole.
	var ph_y: float = 1.97
	var ph_z: float = -1.37
	# The rim is 0.62 m in radius (`RoundKit.can` takes radii), so it reaches y = 2.59, above the other panels.
	var ph_sq: float = 0.67
	var bay_y0: float = -0.1325
	var bay_z0: float = -2.52
	var bay_z1: float = -0.48
	var ph_y0: float = ph_y - ph_sq
	var ph_z0: float = ph_z - ph_sq
	var ph_z1: float = ph_z + ph_sq
	# Below the opening, plus left and right jamb sections (all closed boxes flush with x = -5.20..-4.98).
	box(st, Vector3(-5.09, (bay_y0 + ph_y0) * 0.5, -2.00), Vector3(0.22, ph_y0 - bay_y0, 1.04), WALL)
	box(st, Vector3(-5.09, (bay_y0 + ph_y0) * 0.5, -0.98), Vector3(0.22, ph_y0 - bay_y0, 1.00), WALL_WARM.darkened(0.05))
	box(st, Vector3(-5.09, ph_y, (bay_z0 + ph_z0) * 0.5), Vector3(0.22, ph_sq * 2.0, ph_z0 - bay_z0), WALL)
	box(st, Vector3(-5.09, ph_y, (ph_z1 + bay_z1) * 0.5), Vector3(0.22, ph_sq * 2.0, bay_z1 - ph_z1), WALL_WARM.darkened(0.05))
	porthole_surround(st, -5.20, -4.98, ph_y, ph_z, 0.64, ph_sq, WALL, 16)

	# Two riveted metal repair patches on the tall left wall (clear of bunk, shelf, porthole, dial, and scarf).
	for lpatch: Array in [[Vector3(-4.965, 1.55, -2.95), WALL_PATCH, 0.06], [Vector3(-4.965, 2.08, 0.18), STEEL.darkened(0.14), -0.05]]:
		var lp: Vector3 = lpatch[0]
		var lcol: Color = lpatch[1]
		var lrot := Basis(Vector3.RIGHT, lpatch[2])
		box(st, lp, Vector3(0.028, 0.36, 0.48), lcol, lrot)
		for rz: float in [-0.18, 0.18]:
			for ry: float in [-0.12, 0.12]:
				box(st, lp + Vector3(0.018, ry, rz), Vector3(0.018, 0.034, 0.034), IRON)

	# Wall props inside _shell (all centered in clear bays, zero overlap with Dial, Fan, Posts, or Presents):
	# 1. Coil of cable on a wooden peg in the free bay above the stove tins (between posts -2.5 and -1.5).
	var peg_at := Vector3(-2.00, 2.22, -3.52)
	cyl(st, peg_at + Vector3(0, 0, -0.06), peg_at + Vector3(0, 0, 0.13), 0.030, 0.026, WOOD_DARK, 6)
	for c: int in 3:
		torus(st, peg_at + Vector3(0.0, -0.18, 0.055 + c * 0.020), 0.165 - c * 0.015, 0.020, DARK.lightened(0.06 * c), 10, 5, Basis(Vector3.RIGHT, PI * 0.5))

	# 2. Wordless Mars-contour map / calendar centered cleanly between posts -4.5 and -3.5 (x = -4.00).
	var map_at := Vector3(-4.00, 2.04, -3.52)
	box(st, map_at, Vector3(0.72, 0.56, 0.03), WOOD_DARK)
	box(st, map_at + Vector3(0, 0, 0.018), Vector3(0.62, 0.46, 0.014), CREAM)
	box(st, map_at + Vector3(-0.10, 0.06, 0.028), Vector3(0.26, 0.15, 0.01), OCHRE.darkened(0.05), Basis(Vector3.BACK, 0.18))
	box(st, map_at + Vector3(0.13, -0.08, 0.028), Vector3(0.24, 0.14, 0.01), SAGE.darkened(0.1), Basis(Vector3.BACK, -0.22))
	box(st, map_at + Vector3(0.01, 0.01, 0.031), Vector3(0.42, 0.020, 0.008), WOOD_DARK)
	for sx: float in [-0.26, 0.26]:
		box(st, map_at + Vector3(sx, 0.19, 0.032), Vector3(0.038, 0.038, 0.02), BRASS)

	# 3. Cozy green scarf on its own peg on the free left wall between shelf and snow, clear of books/presents/dial.
	var scarf_at := Vector3(-4.95, 2.18, 1.15)
	cyl(st, scarf_at + Vector3(-0.06, 0, 0), scarf_at + Vector3(0.13, 0, 0), 0.034, 0.026, WOOD_DARK, 6)
	cushion(st, scarf_at + Vector3(0.08, -0.05, 0.0), Vector3(0.11, 0.16, 0.20), SAGE, 8)
	box(st, scarf_at + Vector3(0.075, -0.28, -0.052), Vector3(0.052, 0.40, 0.10), SAGE.darkened(0.05), Basis(Vector3.RIGHT, 0.08))
	box(st, scarf_at + Vector3(0.085, -0.34, 0.052), Vector3(0.052, 0.50, 0.10), SAGE.lightened(0.04), Basis(Vector3.RIGHT, -0.07))
	box(st, scarf_at + Vector3(0.08, -0.44, -0.065), Vector3(0.060, 0.046, 0.106), OAT)
	box(st, scarf_at + Vector3(0.09, -0.53, 0.065), Vector3(0.060, 0.046, 0.106), OAT)


# --- 2. Bunk (`Bunk`) — EXACT AABB & CLOSED ------------------------------------------
# Required AABB: min = (-5.01335, -0.01, -3.372113), max = (-3.494014, 0.90, -0.714928)

static func draw_bunk(st: SurfaceTool) -> void:
	var x0: float = -5.01335
	var x1: float = -3.494014
	var y0: float = -0.01
	var y1: float = 0.90
	var z0: float = -3.372113
	var z1: float = -0.714928
	var cx: float = (x0 + x1) * 0.5
	var cz: float = (z0 + z1) * 0.5
	var w: float = x1 - x0
	var d: float = z1 - z0

	# Four corner timber posts touching exact outer X, Z, bottom Y0, and headboard posts touching Y1.
	var pw: float = 0.13
	for sx: int in [0, 1]:
		var px: float = x0 + pw * 0.5 if sx == 0 else x1 - pw * 0.5
		for sz: int in [0, 1]:
			var pz: float = z0 + pw * 0.5 if sz == 0 else z1 - pw * 0.5
			var top_y: float = y1 if sz == 0 else 0.72
			bevel_box(st, Vector3(px, (y0 + top_y) * 0.5, pz), Vector3(pw, top_y - y0, pw), WOOD_DARK, 0.018)
			if sz == 1:
				box(st, Vector3(px, top_y + 0.018, pz), Vector3(pw * 0.96, 0.036, pw * 0.96), WOOD_LIGHT)

	# Side frame rails, headboard slats, and footboard rail.
	var rail_y: float = 0.28
	box(st, Vector3(x0 + 0.065, rail_y, cz), Vector3(0.08, 0.16, d - pw), WOOD)
	box(st, Vector3(x1 - 0.065, rail_y, cz), Vector3(0.08, 0.16, d - pw), WOOD)
	box(st, Vector3(cx, rail_y, z0 + 0.065), Vector3(w - pw, 0.16, 0.08), WOOD)
	box(st, Vector3(cx, rail_y, z1 - 0.065), Vector3(w - pw, 0.16, 0.08), WOOD)
	box(st, Vector3(cx, 0.78, z0 + 0.065), Vector3(w - pw, 0.12, 0.07), WOOD_LIGHT)
	box(st, Vector3(cx, 0.60, z0 + 0.065), Vector3(w - pw, 0.10, 0.07), WOOD)
	box(st, Vector3(cx, 0.58, z1 - 0.065), Vector3(w - pw, 0.11, 0.07), WOOD_LIGHT)
	box(st, Vector3(cx, 0.34, cz), Vector3(w - 0.18, 0.06, d - 0.18), WOOD_DARK)

	# Soft mattress sitting inside the frame.
	bevel_box(st, Vector3(cx, 0.47, cz), Vector3(w - 0.16, 0.22, d - 0.18), OAT, 0.045)

	# Turned-down blanket with 3 broad, soft raised folds and a draped overhang on the long (+X) side.
	bevel_box(st, Vector3(cx + 0.02, 0.61, -1.62), Vector3(w - 0.10, 0.18, 1.56), SOCK.darkened(0.08), 0.055)
	# Broad, soft raised quilt folds (3 wide gentle bolsters instead of narrow squiggles).
	cushion(st, Vector3(cx + 0.01, 0.695, -1.98), Vector3(w - 0.14, 0.105, 0.58), SOCK, 10, 0.0, Basis.IDENTITY, 0.62)
	cushion(st, Vector3(cx + 0.02, 0.690, -1.48), Vector3(w - 0.13, 0.100, 0.62), SOCK.darkened(0.05), 10, 0.0, Basis.IDENTITY, 0.62)
	cushion(st, Vector3(cx + 0.01, 0.682, -1.04), Vector3(w - 0.15, 0.092, 0.46), SOCK.darkened(0.02), 10, 0.0, Basis.IDENTITY, 0.62)
	# Soft blanket overhang draping down the long (+X) side over the mattress & rail (stays inside x1).
	bevel_box(st, Vector3(x1 - 0.042, 0.49, -1.62), Vector3(0.082, 0.30, 1.48), SOCK.darkened(0.11), 0.032)
	cushion(st, Vector3(x1 - 0.044, 0.36, -1.62), Vector3(0.078, 0.11, 1.44), SOCK.darkened(0.14), 8)
	# Turned-down cream/oat cuff at the head of the blanket (also wraps softly over the +X edge).
	cushion(st, Vector3(cx + 0.01, 0.72, -2.38), Vector3(w - 0.12, 0.13, 0.32), CREAM, 10)
	box(st, Vector3(cx + 0.01, 0.786, -2.35), Vector3(w - 0.22, 0.018, 0.055), RUST)
	# Contrasting stitched sage patch on the blanket.
	var patch_at := Vector3(cx + 0.18, 0.745, -1.46)
	box(st, patch_at, Vector3(0.34, 0.022, 0.32), SAGE, Basis(Vector3.UP, 0.12))
	for sx: float in [-0.12, 0.12]:
		for sz: float in [-0.11, 0.11]:
			box(st, patch_at + Vector3(sx, 0.013, sz), Vector3(0.03, 0.01, 0.015), CREAM)

	# Plump dented pillow at the headboard end.
	cushion(st, Vector3(cx, 0.71, -2.93), Vector3(1.12, 0.34, 0.62), SNOW, 10, 0.28, Basis(Vector3.RIGHT, 0.12))


# --- 3. Notebook on plank crate (`Notebook`) -----------------------------------------
# Target solid bounds: center (-4.441, 0.435, 1.813), size (0.913, 0.91, 0.941)
# -> x in [-4.8975, -3.9845], y in [-0.02, 0.89], z in [1.3425, 2.2835]

static func draw_book(st: SurfaceTool) -> void:
	var x0: float = -4.8975
	var x1: float = -3.9845
	var y0: float = -0.02
	var y_top: float = 0.74
	var z0: float = 1.3425
	var z1: float = 2.2835
	var cx: float = (x0 + x1) * 0.5
	var cz: float = (z0 + z1) * 0.5
	var w: float = x1 - x0
	var d: float = z1 - z0

	box(st, Vector3(cx, (y0 + y_top) * 0.5, cz), Vector3(w - 0.10, y_top - y0 - 0.06, d - 0.10), WOOD_DARK.darkened(0.28))

	var cw: float = 0.11
	for sx: int in [0, 1]:
		var px: float = x0 + cw * 0.5 if sx == 0 else x1 - cw * 0.5
		for sz: int in [0, 1]:
			var pz: float = z0 + cw * 0.5 if sz == 0 else z1 - cw * 0.5
			box(st, Vector3(px, (y0 + y_top) * 0.5, pz), Vector3(cw, y_top - y0, cw), WOOD_DARK)

	for row: int in 3:
		var sy: float = 0.12 + row * 0.24
		var tone: Color = WOOD if row % 2 == 0 else WOOD_LIGHT.darkened(0.06)
		box(st, Vector3(cx, sy, z1 - 0.028), Vector3(w - 0.04, 0.17, 0.045), tone)
		box(st, Vector3(cx, sy, z0 + 0.028), Vector3(w - 0.04, 0.17, 0.045), tone.darkened(0.08))
		box(st, Vector3(x0 + 0.028, sy, cz), Vector3(0.045, 0.17, d - 0.04), tone.darkened(0.05))
		box(st, Vector3(x1 - 0.028, sy, cz), Vector3(0.045, 0.17, d - 0.04), tone)

	for k: int in 3:
		var tz: float = cz + (k - 1) * (d * 0.31)
		box(st, Vector3(cx, y_top - 0.025, tz), Vector3(w - 0.02, 0.05, d * 0.29), WOOD_LIGHT.darkened(0.06 * k))

	var turn := Basis(Vector3.UP, 0.14)
	var b_at := Vector3(cx + 0.02, y_top + 0.015, cz - 0.01)
	box(st, b_at + turn * Vector3(-0.18, 0.012, 0.0), Vector3(0.34, 0.024, 0.56), RUST, turn * Basis(Vector3.BACK, -0.05))
	box(st, b_at + turn * Vector3(0.18, 0.012, 0.0), Vector3(0.34, 0.024, 0.56), RUST, turn * Basis(Vector3.BACK, 0.05))
	box(st, b_at + turn * Vector3(0.0, 0.008, 0.0), Vector3(0.08, 0.028, 0.57), RUST.darkened(0.18), turn)
	bevel_box(st, b_at + turn * Vector3(-0.17, 0.052, 0.0), Vector3(0.31, 0.062, 0.51), CREAM, 0.014, turn * Basis(Vector3.BACK, -0.06))
	bevel_box(st, b_at + turn * Vector3(0.17, 0.052, 0.0), Vector3(0.31, 0.062, 0.51), CREAM.lightened(0.04), 0.014, turn * Basis(Vector3.BACK, 0.06))
	box(st, b_at + turn * Vector3(0.0, 0.058, 0.0), Vector3(0.022, 0.016, 0.50), OAT.darkened(0.24), turn)
	for ln: int in 4:
		var lz: float = -0.15 + ln * 0.095
		box(st, b_at + turn * Vector3(-0.17, 0.086, lz), Vector3(0.21, 0.008, 0.016), WOOD_DARK.lightened(0.1), turn * Basis(Vector3.BACK, -0.06))
		box(st, b_at + turn * Vector3(0.17, 0.086, lz), Vector3(0.21, 0.008, 0.016), WOOD_DARK.lightened(0.1), turn * Basis(Vector3.BACK, 0.06))
	box(st, b_at + turn * Vector3(0.02, 0.084, 0.24), Vector3(0.036, 0.012, 0.18), PLUM, turn * Basis(Vector3.UP, -0.18))
	box(st, b_at + turn * Vector3(0.04, 0.02, 0.34), Vector3(0.036, 0.13, 0.016), PLUM, turn * Basis(Vector3.RIGHT, 0.15))

	var p_a: Vector3 = b_at + turn * Vector3(0.06, 0.114, 0.16)
	var p_b: Vector3 = b_at + turn * Vector3(0.29, 0.116, -0.18)
	var p_tip: Vector3 = p_b + (p_b - p_a).normalized() * 0.055
	var p_end: Vector3 = p_a - (p_b - p_a).normalized() * 0.035
	cyl(st, p_a, p_b, 0.020, 0.020, OCHRE, 6)
	# The tip and rubber sit a hair inside the pencil, so no two caps share an edge.
	var tuck: Vector3 = (p_b - p_a).normalized() * 0.002
	cyl(st, p_b - tuck, p_tip, 0.0195, 0.004, CREAM, 6)
	cyl(st, p_end, p_a + tuck, 0.0195, 0.0195, SOCK.lightened(0.1), 6)


# --- 4. Stove and 8 varied tins (`Stove`) --------------------------------------------
# Target solid bounds: center (-1.96, 0.78, -2.997), size (2.43, 1.6, 0.904)
# -> x in [-3.175, -0.745], y in [-0.02, 1.58], z in [-3.449, -2.545], at = (-2, 0, -3)

static func draw_stove(st: SurfaceTool, at: Vector3) -> void:
	for sx: float in [-1.06, 1.08]:
		for sz: float in [-0.34, 0.34]:
			var pad := at + Vector3(sx * 1.02, -0.02, sz * 1.04)
			cyl(st, pad, pad + Vector3(0, 0.05, 0), 0.072, 0.065, DARK, 6)
			var hip := at + Vector3(sx, 0.22, sz)
			cyl(st, pad + Vector3(0, 0.035, 0), hip, 0.062, 0.082, DARK, 6)

	bevel_box(st, at + Vector3(0.04, 0.22, 0.0), Vector3(2.34, 0.12, 0.86), DARK, 0.025)
	bevel_box(st, at + Vector3(0.04, 0.58, 0.0), Vector3(2.26, 0.64, 0.80), IRON, 0.035)
	bevel_box(st, at + Vector3(0.04, 0.95, 0.003), Vector3(2.43, 0.11, 0.904), DARK, 0.03)

	var door_at := at + Vector3(-0.66, 0.56, 0.392)
	bevel_box(st, door_at, Vector3(0.64, 0.44, 0.052), DARK, 0.016)
	box(st, door_at + Vector3(0.0, 0.04, 0.022), Vector3(0.42, 0.14, 0.024), GLOW)
	box(st, door_at + Vector3(0.0, 0.04, 0.030), Vector3(0.32, 0.07, 0.016), GLOW_HI)
	for g: int in 4:
		box(st, door_at + Vector3(-0.15 + g * 0.10, 0.04, 0.038), Vector3(0.024, 0.16, 0.022), DARK)
	box(st, door_at + Vector3(0.26, -0.02, 0.042), Vector3(0.045, 0.14, 0.030), BRASS)
	box(st, at + Vector3(-0.66, 0.26, 0.420), Vector3(0.32, 0.04, 0.03), STEEL)
	bevel_box(st, at + Vector3(0.44, 0.56, 0.395), Vector3(0.92, 0.40, 0.04), DARK.lightened(0.06), 0.015)
	box(st, at + Vector3(0.44, 0.68, 0.425), Vector3(0.44, 0.038, 0.030), STEEL)

	# Flue pipe rises to y = 1.58 and elbows back to z = -3.449 (where draw_shell continues it into the wall + collar).
	var f0 := at + Vector3(-0.96, 0.99, -0.22)
	var f1 := at + Vector3(-0.96, 1.44, -0.22)
	var f2 := at + Vector3(-0.96, 1.47, -0.449)
	cyl(st, f0, f1, 0.105, 0.10, DARK, 8)
	torus(st, f0 + Vector3(0, 0.03, 0), 0.115, 0.024, STEEL.darkened(0.15), 8, 5)
	cushion(st, at + Vector3(-0.96, 1.47, -0.22), Vector3(0.22, 0.22, 0.22), DARK, 8)
	cyl(st, f1 + Vector3(0, 0.03, 0), f2, 0.095, 0.095, DARK, 8)

	# Kettle/pot on left hotplate.
	var pot_at := at + Vector3(-0.56, 1.005, 0.04)
	lathe(st, pot_at, [
		Vector2(0.22, 0.0), Vector2(0.26, 0.05), Vector2(0.25, 0.22),
		Vector2(0.21, 0.28), Vector2(0.23, 0.30), Vector2(0.17, 0.34), Vector2(0.05, 0.36),
	], [RUST.darkened(0.18), RUST, RUST, RUST.lightened(0.06), STEEL, STEEL], 10)
	cushion(st, pot_at + Vector3(0, 0.38, 0), Vector3(0.08, 0.06, 0.08), WOOD_LIGHT, 6)
	cyl(st, pot_at + Vector3(0.18, 0.14, 0.08), pot_at + Vector3(0.34, 0.26, 0.14), 0.045, 0.028, RUST.lightened(0.06), 6)
	pipe(st, [
		pot_at + Vector3(-0.22, 0.24, 0.0),
		pot_at + Vector3(-0.16, 0.44, 0.0),
		pot_at + Vector3(0.0, 0.48, 0.0),
		pot_at + Vector3(0.16, 0.44, 0.0),
		pot_at + Vector3(0.22, 0.24, 0.0),
	], 0.022, DARK, 5)

	# 8 varied tins on the right warming deck.
	var band_cols: Array[Color] = [SAGE, OCHRE, CREAM, RUST, PLUM, OAT, SAGE.darkened(0.12), WOOD_LIGHT]
	var tin_specs: Array = [
		[0.02, 0.0, 0.04, 0.135, 0.27, 0.0, 0.0],
		[0.32, 0.0, -0.03, 0.125, 0.31, 0.0, 0.0],
		[0.62, 0.0, 0.05, 0.140, 0.26, 0.0, 0.0],
		[0.92, 0.0, -0.02, 0.120, 0.30, 0.0, 0.0],
		[0.04, 0.27, 0.02, 0.120, 0.26, 0.05, -0.04],
		[0.33, 0.31, -0.02, 0.118, 0.24, -0.04, 0.03],
		[0.64, 0.26, 0.04, 0.128, 0.28, 0.16, 0.06],
		[0.93, 0.30, -0.01, 0.115, 0.24, -0.05, -0.04],
	]
	for i: int in 8:
		var sp: Array = tin_specs[i]
		var base := at + Vector3(sp[0], 1.005 + sp[1], sp[2])
		var r: float = sp[3]
		var h: float = sp[4]
		var tilt := Basis(Vector3.BACK, sp[5]) * Basis(Vector3.RIGHT, sp[6])
		var dent_r: float = r * (0.91 if i in [1, 6] else 1.0)
		var bcol: Color = band_cols[i]
		lathe(st, base, [
			Vector2(r * 1.03, 0.0), Vector2(r * 1.03, 0.025),
			Vector2(r, 0.03), Vector2(dent_r, h * 0.5), Vector2(r, h - 0.035),
			Vector2(r * 1.05, h - 0.025), Vector2(r * 1.05, h),
			Vector2(r * 0.88, h - 0.012),
		], [STEEL.darkened(0.1), STEEL, bcol, bcol.darkened(0.06), STEEL, STEEL.lightened(0.08), STEEL.darkened(0.12)], 8, tilt)


# --- 5. Fan (`Fan`) ------------------------------------------------------------------

static func draw_fan(st: SurfaceTool) -> void:
	var hub := Vector3(0.0, 1.67, -2.80)
	var face := Basis(Vector3.RIGHT, PI * 0.5)
	lathe(st, hub + Vector3(0, 0, -0.18), [
		Vector2(0.82, 0.0), Vector2(0.84, 0.08), Vector2(0.76, 0.24),
		Vector2(0.72, 0.34), Vector2(0.65, 0.34), Vector2(0.62, 0.12),
	], [DARK, IRON, IRON, DARK.lightened(0.08), DARK], 14, face)
	for i: int in 4:
		var a: float = PI * 0.25 + i * PI * 0.5
		box(st, hub + Vector3(cos(a) * 0.79, sin(a) * 0.79, -0.08), Vector3(0.10, 0.10, 0.10), STEEL.darkened(0.12))

	for i: int in 4:
		var a: float = i * PI * 0.5 + 0.28
		var rot := Basis(Vector3.BACK, a)
		var pitch := Basis(Vector3.RIGHT, 0.32)
		bevel_box(st, hub + rot * Vector3(0.34, 0.0, 0.16), Vector3(0.56, 0.22, 0.045), STEEL.lightened(0.04 * (i % 2)), 0.018, rot * pitch)
	lathe(st, hub + Vector3(0, 0, 0.10), [
		Vector2(0.15, 0.0), Vector2(0.16, 0.10), Vector2(0.12, 0.18), Vector2(0.05, 0.21),
	], [DARK, BRASS, CORD], 10, face)

	torus(st, hub + Vector3(0, 0, 0.28), 0.70, 0.024, STEEL.darkened(0.12), 14, 5, face)
	torus(st, hub + Vector3(0, 0, 0.34), 0.34, 0.018, STEEL.darkened(0.12), 10, 5, face)
	for i: int in 4:
		var a: float = i * PI * 0.5
		var d := Vector3(cos(a), sin(a), 0.0)
		pipe(st, [
			hub + d * 0.72 + Vector3(0, 0, 0.14),
			hub + d * 0.70 + Vector3(0, 0, 0.28),
			hub + d * 0.34 + Vector3(0, 0, 0.34),
			hub + d * 0.08 + Vector3(0, 0, 0.34),
		], 0.015, STEEL.darkened(0.15), 5)


# --- 6. Dish receiver (`Dish`) — EXACT AABB & CLOSED ---------------------------------
# Required AABB: min = (1.211709, 0.65, -3.136486), max = (3.479665, 2.44, -2.287914), at = (2, 0, -3)

static func draw_dish(st: SurfaceTool, at: Vector3) -> void:
	var x0: float = 1.211709
	var x1: float = 3.479665
	var y_bot_case: float = 0.84
	var y1: float = 2.44
	var z0: float = -3.136486
	var z_case_front: float = -2.74
	var cx: float = (x0 + x1) * 0.5
	var cy: float = (y_bot_case + y1) * 0.5

	# Heavy chamfered dark-iron instrument casing touching exact x0, x1, y1, z0.
	bevel_box(st, Vector3(cx, cy, (z0 + z_case_front) * 0.5), Vector3(x1 - x0, y1 - y_bot_case, z_case_front - z0), DARK, 0.05)
	bevel_box(st, Vector3(cx, cy, z_case_front + 0.018), Vector3(x1 - x0 - 0.14, y1 - y_bot_case - 0.14, 0.04), IRON, 0.02)

	for rx: float in [x0 + 0.11, x1 - 0.11]:
		for ry: float in [y_bot_case + 0.11, y1 - 0.11]:
			box(st, Vector3(rx, ry, z_case_front + 0.044), Vector3(0.055, 0.055, 0.025), STEEL)

	var dial_c := at + Vector3(0.0, 1.65, 0.28)
	var face := Basis(Vector3.RIGHT, PI * 0.5)
	torus(st, dial_c + Vector3(0, 0, 0.04), 0.64, 0.068, STEEL.darkened(0.08), 16, 6, face)
	lathe(st, dial_c + Vector3(0, 0, -0.02), [
		Vector2(0.60, 0.0), Vector2(0.60, 0.075), Vector2(0.56, 0.085),
	], [OAT, CREAM], 16, face)
	for t: int in 9:
		var a: float = PI * 0.15 + t * (PI * 0.70 / 8.0)
		var is_major: bool = (t % 2 == 0)
		var tick_len: float = 0.10 if is_major else 0.065
		var tick_w: float = 0.028 if is_major else 0.018
		var r_mid: float = 0.50 - tick_len * 0.5
		box(st, dial_c + Vector3(cos(a) * r_mid, sin(a) * r_mid, 0.072), Vector3(tick_len, tick_w, 0.016), DARK, Basis(Vector3.BACK, a))
	var needle_rot := Basis(Vector3.BACK, 0.78)
	bevel_box(st, at + Vector3(0.17, 1.81, 0.37), Vector3(0.62, 0.065, 0.045), RED, 0.012, needle_rot)
	lathe(st, dial_c + Vector3(0, 0, 0.07), [Vector2(0.085, 0.0), Vector2(0.075, 0.055), Vector2(0.04, 0.07)], [DARK, BRASS], 8, face)

	for i: int in 5:
		var lc := at + Vector3(1.10, 1.10 + 0.25 * i, 0.28)
		lathe(st, lc + Vector3(0, 0, -0.02), [Vector2(0.11, 0.0), Vector2(0.105, 0.055), Vector2(0.085, 0.065)], [DARK, STEEL.darkened(0.2)], 8, face)
		cushion(st, lc + Vector3(0, 0, 0.055), Vector3(0.135, 0.135, 0.08), LAMP_GREEN, 8)

	# Thin dark hanging cord from bottom of dial bezel to the mitten's cream knitted cuff.
	pipe(st, [
		at + Vector3(0.0, 1.10, 0.34),
		at + Vector3(0.16, 0.94, 0.38),
		at + Vector3(0.38, 0.80, 0.43),
	], 0.016, DARK, 5)

	# Soft knitted red mitten hanging forward-down so fingertip touches exact y_min = 0.65 and z_max = -2.287914.
	var mit_z_max: float = -2.287914  # at.z + 0.712086
	var cuff_z: float = at.z + 0.43
	# Ribbed cream knitted cuff around the wrist.
	lathe(st, Vector3(at.x + 0.41, 0.75, cuff_z - 0.04), [
		Vector2(0.082, 0.0), Vector2(0.095, 0.022), Vector2(0.086, 0.045),
		Vector2(0.095, 0.068), Vector2(0.084, 0.090),
	], [OAT, CREAM, OAT, CREAM], 10, face)
	# Soft rounded red mitten hand extending from cuff to exact z_max and down to exact y_min = 0.65.
	var hand_z_mid: float = (cuff_z + 0.03 + mit_z_max) * 0.5
	var hand_len: float = mit_z_max - (cuff_z + 0.03)  # ~0.252 m
	cushion(st, Vector3(at.x + 0.42, 0.74, hand_z_mid), Vector3(0.19, 0.18, hand_len), RED, 12, 0.0, Basis.IDENTITY, 0.92)
	# Rounded knitted thumb sticking out to the upper-right of the mitten.
	cushion(st, Vector3(at.x + 0.52, 0.80, hand_z_mid - 0.01), Vector3(0.10, 0.14, 0.12), RED.lightened(0.04), 8, 0.0, Basis(Vector3.BACK, -0.45), 0.92)


# --- 7. Lever (`Lever`) --------------------------------------------------------------

static func draw_lever(st: SurfaceTool) -> void:
	var base := Vector3(4.2, 1.2, -2.98)
	var tip := Vector3(4.2, 1.93, -2.46)
	bevel_box(st, Vector3(4.2, 1.26, -2.99), Vector3(0.36, 0.54, 0.12), IRON, 0.025)
	box(st, Vector3(4.2, 1.26, -2.922), Vector3(0.09, 0.38, 0.025), INK)
	for sx: float in [-0.12, 0.12]:
		for sy: float in [-0.20, 0.20]:
			box(st, Vector3(4.2 + sx, 1.26 + sy, -2.922), Vector3(0.036, 0.036, 0.02), STEEL)
	cushion(st, base + Vector3(0, 0.02, 0.06), Vector3(0.13, 0.14, 0.12), DARK, 6)
	cyl(st, base, tip, 0.042, 0.036, STEEL.darkened(0.08), 8)
	var neck: Vector3 = base.lerp(tip, 0.84)
	cyl(st, neck, tip, 0.056, 0.058, BRASS, 8)
	cushion(st, tip, Vector3(0.26, 0.26, 0.26), RED, 10)


# --- 8. Heater (`Heater`) — <= 1,100 triangles ---------------------------------------
# Target solid bounds: center (4.22, 0.398, -2.458), size (1.157, 0.855, 0.988)
# -> x in [3.6415, 4.7985], y in [-0.0295, 0.8255], z in [-2.952, -1.964]

static func draw_heater(st: SurfaceTool) -> void:
	var x0: float = 3.6415
	var x1: float = 4.7985
	var y0: float = -0.0295
	var cx: float = (x0 + x1) * 0.5

	# 4 sturdy rubber-tipped iron feet touching y = -0.0295.
	for sx: float in [x0 + 0.14, x1 - 0.14]:
		for sz: float in [-2.82, -2.28]:
			cyl(st, Vector3(sx, y0, sz), Vector3(sx, 0.12, sz), 0.055, 0.072, DARK, 6)

	# Ribbed cast-iron heater body (5 rounded cooling fins spanning exact x0..x1 and z0).
	bevel_box(st, Vector3(cx, 0.40, -2.59), Vector3(1.06, 0.62, 0.68), IRON, 0.045)
	for i: int in 5:
		var rx: float = lerpf(x0 + 0.045, x1 - 0.045, float(i) / 4.0)
		box(st, Vector3(rx, 0.41, -2.595), Vector3(0.09, 0.66, 0.713), DARK.lightened(0.06 if i % 2 == 0 else 0.0))

	# Glowing orange heating elements behind a rounded front wire grille.
	box(st, Vector3(cx, 0.40, -2.23), Vector3(0.84, 0.34, 0.04), GLOW)
	box(st, Vector3(cx, 0.40, -2.205), Vector3(0.74, 0.22, 0.025), GLOW_HI)
	box(st, Vector3(cx, 0.58, -2.20), Vector3(0.92, 0.05, 0.09), STEEL.darkened(0.12))
	box(st, Vector3(cx, 0.22, -2.20), Vector3(0.92, 0.05, 0.09), STEEL.darkened(0.12))
	for b: int in 4:
		var by: float = 0.275 + b * 0.082
		pipe(st, [
			Vector3(cx - 0.44, by, -2.23),
			Vector3(cx - 0.24, by, -2.145),
			Vector3(cx + 0.24, by, -2.145),
			Vector3(cx + 0.44, by, -2.23),
		], 0.014, DARK, 4)
	for v: int in 3:
		var vx: float = cx + (v - 1) * 0.24
		cyl(st, Vector3(vx, 0.23, -2.145), Vector3(vx, 0.57, -2.145), 0.013, 0.013, DARK, 4)

	# Top control dial knob on the right.
	cyl(st, Vector3(cx + 0.36, 0.72, -2.44), Vector3(cx + 0.36, 0.79, -2.44), 0.055, 0.048, BRASS, 8)

	# Drying wool sock over the left shoulder of the heater: cream cuff, leg, rounded heel, hanging foot, rounded toe.
	# Top touches exact y1 = 0.8255; front rounded toe touches exact z1 = -1.964.
	var sx_s: float = 4.00
	# Cream ribbed cuff at the back of the heater top.
	cushion(st, Vector3(sx_s, 0.755, -2.72), Vector3(0.24, 0.13, 0.18), CREAM, 8, 0.0, Basis.IDENTITY, 0.88)
	# Sock leg lying along the heater top (top touches exact y1 = 0.8255).
	cushion(st, Vector3(sx_s, 0.7605, -2.42), Vector3(0.23, 0.13, 0.52), SOCK, 8, 0.0, Basis.IDENTITY, 0.82)
	# Distinct rounded heel turning the front corner.
	cushion(st, Vector3(sx_s, 0.745, -2.11), Vector3(0.235, 0.155, 0.19), OAT, 8, 0.0, Basis.IDENTITY, 0.94)
	# Foot hanging down the front face.
	cushion(st, Vector3(sx_s, 0.62, -2.06), Vector3(0.22, 0.24, 0.15), SOCK.darkened(0.04), 8, 0.0, Basis(Vector3.RIGHT, 0.18), 0.86)
	# Plump rounded toe at the bottom, front face touching exact z1 = -1.964.
	cushion(st, Vector3(sx_s, 0.495, -2.044), Vector3(0.21, 0.14, 0.16), CREAM, 8, 0.0, Basis.IDENTITY, 0.96)

	# Power cord running from back-right of heater down to floor (stays within z >= -2.952).
	pipe(st, [
		Vector3(x1 - 0.14, 0.24, -2.84),
		Vector3(x1 - 0.09, 0.14, -2.91),
		Vector3(x1 - 0.28, 0.04, -2.91),
		Vector3(x1 - 0.58, 0.03, -2.89),
		Vector3(x1 - 0.82, 0.05, -2.92),
	], 0.024, DARK, 4)


# --- 9. Door (`RelayDoor`) — EXACT AABB & CLOSED -------------------------------------
# Required AABB: min = (4.6861, -0.085, -0.919421), max = (5.151613, 2.245, 0.912802), at = (5, 0, 0)

static func draw_door(st: SurfaceTool, at: Vector3) -> void:
	var x0: float = 4.6861
	var x1: float = 5.151613
	var y0: float = -0.085
	var y1: float = 2.245
	var z0: float = -0.919421
	var z1: float = 0.912802
	var cz: float = (z0 + z1) * 0.5
	var w: float = z1 - z0
	var cap_bot: float = y1 - 0.22  # 2.025

	# Grey header cap on top (touches exact y1, z0, z1; positioned at x = 4.97 so camera at EXIT is never blocked).
	bevel_box(st, Vector3(4.97, (cap_bot + y1) * 0.5, cz), Vector3(0.24, 0.22, w), STEEL.darkened(0.1), 0.04)
	# Left & right timber jambs stop 0.005 m below cap_bot and inset 0.008 m from z0/z1.
	var jamb_h: float = (cap_bot - 0.005) - y0
	bevel_box(st, Vector3(4.97, y0 + jamb_h * 0.5, z0 + 0.098), Vector3(0.22, jamb_h, 0.178), WOOD_DARK, 0.022)
	bevel_box(st, Vector3(4.97, y0 + jamb_h * 0.5, z1 - 0.098), Vector3(0.22, jamb_h, 0.178), WOOD_DARK, 0.022)
	# Bottom sill touching exact y0.
	box(st, Vector3(4.97, y0 + 0.055, cz), Vector3(0.22, 0.11, w - 0.20), WOOD_DARK.darkened(0.15))

	# 5 vertical tongue-and-groove door planks (y = 0.02..2.01, well below cap_bot = 2.025).
	for i: int in range(-2, 3):
		var pz: float = cz + i * 0.286
		var tone: Color = WOOD if i % 2 == 0 else RUST.lerp(WOOD, 0.45)
		bevel_box(st, Vector3(4.97, 1.015, pz), Vector3(0.18, 1.99, 0.278), tone, 0.014)

	# Inner face (-X side, facing room): battens, iron strap hinges, lock plate, chunky brass handle touching x0.
	for by: float in [0.46, 1.66]:
		bevel_box(st, Vector3(4.855, by, cz), Vector3(0.052, 0.14, 1.40), WOOD_DARK, 0.014)
		box(st, Vector3(4.818, by, 0.48), Vector3(0.026, 0.10, 0.46), STEEL.darkened(0.12))
	box(st, Vector3(4.862, 1.14, -0.51), Vector3(0.038, 0.44, 0.20), INK)
	bevel_box(st, Vector3((x0 + 4.845) * 0.5, 1.14, -0.51), Vector3(4.845 - x0, 0.14, 0.20), WARM, 0.025)

	# Back face (+X side, seen by the game camera!): 3 horizontal battens + diagonal Z-brace + proud iron bolts/latch touching exact x1.
	# Battens end at x1 - 0.014 so bolt heads & latch sit cleanly proud by 0.014 m with zero coplanar overlap!
	var back_x: float = 5.060
	var bat_x_max: float = x1 - 0.014
	var bat_thick: float = bat_x_max - back_x
	var bat_cx: float = (back_x + bat_x_max) * 0.5
	# Bottom batten sits at y = 0.56 (cleanly above the low right wall at y <= 0.4275) so all 3 battens and bolts show.
	for by: float in [0.56, 1.18, 1.80]:
		bevel_box(st, Vector3(bat_cx, by, cz), Vector3(bat_thick, 0.15, 1.42), WOOD_DARK.lightened(0.06), 0.016)
		for bz: float in [-0.56, 0.0, 0.56]:
			box(st, Vector3((bat_x_max + x1) * 0.5, by, cz + bz), Vector3(0.014, 0.046, 0.046), IRON)
	# Diagonal Z-brace planks recessed cleanly inside the battens.
	var brace_x: float = back_x + bat_thick * 0.42
	box(st, Vector3(brace_x, 0.87, cz), Vector3(bat_thick * 0.68, 0.125, 1.14), WOOD_LIGHT.darkened(0.08), Basis(Vector3.RIGHT, 0.42))
	box(st, Vector3(brace_x, 1.49, cz), Vector3(bat_thick * 0.68, 0.125, 1.14), WOOD_LIGHT.darkened(0.08), Basis(Vector3.RIGHT, -0.42))
	# Outer iron latch ring sitting proud to exact x1.
	box(st, Vector3(x1 - 0.024, 1.14, -0.51), Vector3(0.048, 0.22, 0.11), STEEL.darkened(0.15))


# --- 10. Gift shelf (`GiftShelf`) — CLOSED & STRICT REGION ---------------------------
# All vertices MUST have x <= -4.56 and -0.60 <= z <= 1.23.

static func draw_shelf(st: SurfaceTool) -> void:
	bevel_box(st, Vector3(-4.89, 1.3425, 0.33), Vector3(0.58, 0.125, 1.70), CORD.darkened(0.06), 0.025)

	for bz: float in [-0.34, 0.98]:
		box(st, Vector3(-4.96, 1.07, bz), Vector3(0.08, 0.42, 0.11), WOOD_DARK)
		box(st, Vector3(-4.88, 1.24, bz), Vector3(0.46, 0.08, 0.10), WOOD)
		cyl(st, Vector3(-5.08, 0.94, bz), Vector3(-4.72, 1.24, bz), 0.042, 0.042, WOOD_DARK, 6)

	var books: Array = [
		[-0.38, 0.115, 0.38, 0.34, SOCK.darkened(0.06), 0.0],
		[-0.255, 0.105, 0.45, 0.36, SAGE.darkened(0.08), 0.0],
		[-0.135, 0.110, 0.41, 0.33, PLUM, 0.0],
		[0.015, 0.095, 0.36, 0.32, OCHRE.darkened(0.08), -0.18],
	]
	for b: Array in books:
		var bz: float = b[0]
		var thick: float = b[1]
		var bh: float = b[2]
		var bd: float = b[3]
		var col: Color = b[4]
		var lean: float = b[5]
		var rot := Basis(Vector3.RIGHT, lean)
		var bc := Vector3(-4.82, 1.405 + bh * 0.5, bz)
		bevel_box(st, bc, Vector3(bd, bh, thick), col, 0.014, rot)
		box(st, bc + rot * Vector3(-0.01, bh * 0.46, 0.0), Vector3(bd - 0.045, 0.04, thick - 0.032), CREAM, rot)
		for band_y: float in [-bh * 0.24, bh * 0.24]:
			box(st, bc + rot * Vector3(bd * 0.5 + 0.008, band_y, 0.0), Vector3(0.022, 0.032, thick * 0.94), WARM, rot)


# --- 11. Round table (`RoundTable`) — EXACT AABB & CLOSED ----------------------------
# Required AABB: min = (-0.859087, -0.035, -0.222119), max = (0.826632, 0.975, 1.180585), at = (0, 0, 0.5)

static func draw_table(st: SurfaceTool, at: Vector3) -> void:
	var x0: float = -0.859087
	var x1: float = 0.826632
	var y0: float = -0.035
	var y1: float = 0.975
	var z0: float = -0.222119
	var z1: float = 1.180585
	var cx: float = (x0 + x1) * 0.5
	var cz: float = (z0 + z1) * 0.5
	var rx: float = (x1 - x0) * 0.5
	var rz: float = (z1 - z0) * 0.5

	var feet: Array[Vector3] = []
	for sx: int in [-1, 1]:
		for sz: int in [-1, 1]:
			var foot := Vector3(cx + sx * 0.44, y0, cz + sz * 0.36)
			var ankle := Vector3(cx + sx * 0.43, y0 + 0.04, cz + sz * 0.35)
			var knee := Vector3(cx + sx * 0.39, 0.24, cz + sz * 0.32)
			var hip := Vector3(cx + sx * 0.33, 0.82, cz + sz * 0.27)
			feet.append(knee)
			cyl(st, ankle, knee, 0.064, 0.056, WOOD_DARK, 8)
			cyl(st, knee, hip, 0.056, 0.066, WOOD, 8)
			lathe(st, foot, [Vector2(0.088, 0.0), Vector2(0.095, 0.045), Vector2(0.068, 0.09)], [WOOD_DARK, WOOD], 8)

	cyl(st, feet[0], feet[3], 0.038, 0.038, WOOD_DARK, 6)
	cyl(st, feet[1], feet[2], 0.038, 0.038, WOOD_DARK, 6)
	cushion(st, Vector3(cx, 0.24, cz), Vector3(0.16, 0.09, 0.16), WOOD_LIGHT, 8)

	var apron_basis := Basis(Vector3(rx, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, rz))
	lathe(st, Vector3(cx, 0.72, cz), [Vector2(0.84, 0.0), Vector2(0.88, 0.05), Vector2(0.88, 0.13)], [WOOD_DARK, WOOD], 16, apron_basis)

	# Clean oval tabletop base touching EXACT x0, x1, z0, z1 (16 segs -> exact cardinal points).
	# Base top sits at y = 0.958; planks sit at y = 0.967 (clear of cup ring at y = 0.960..0.974); raised outer rim touches exact y1 = 0.975.
	var rim_basis := Basis(Vector3(rx, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, rz))
	lathe(st, Vector3(cx, 0.835, cz), [
		Vector2(0.95, 0.0), Vector2(1.0, 0.035), Vector2(1.0, 0.105), Vector2(0.975, 0.123),
	], [WOOD_DARK, CORD.darkened(0.08), CORD], 16, rim_basis)
	# Raised oval rim lip touching exact y1 = 0.975 and outer x0/x1/z0/z1 (tube_segs = 4 hits sin(PI/2) = 1.0 exactly).
	var lip_minor: float = 0.035
	var lip_h: float = 0.016
	var lip_basis := Basis(Vector3(rx, 0, 0), Vector3(0, lip_h / lip_minor, 0), Vector3(0, 0, rz))
	torus(st, Vector3(cx, y1 - lip_h, cz), 1.0 - lip_minor, lip_minor, CORD.darkened(0.06), 16, 4, lip_basis)

	# 5 oval-clipped wooden planks cut cleanly inside the rim (top at y = 0.967 so cup ring sits cleanly on top).
	var span_z: float = rz * 0.93
	var gap: float = 0.014
	var plank_w: float = (span_z * 2.0 - gap * 4.0) / 5.0
	var tones: Array[Color] = [CORD, WOOD_LIGHT, CORD.darkened(0.05), WOOD_LIGHT.darkened(0.04), CORD]
	for p: int in 5:
		var pz_lo: float = cz - span_z + p * (plank_w + gap)
		var pz_hi: float = pz_lo + plank_w
		round_plank(st, cx, cz, rx * 0.94, rz * 0.94, pz_lo, pz_hi, 0.952, 0.967, tones[p])
