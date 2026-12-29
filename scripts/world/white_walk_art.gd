class_name WhiteWalkArt
extends RefCounted
## Cute, closed-manifold art builders for Slice 926 (White Walk).
## Uses vertex colors only (no materials, glow, or transparency) so white_air.gd works seamlessly.

const P := preload("res://scripts/world/airing_cupboard_props.gd")
const Snow := preload("res://scripts/world/snow_fittings.gd")
const ICE := Color("#91b6da")
const SNOW := Color("#fffef5")
const GOLD := Color("#ffbf46")

# Warm Mars & snow companion tones (no hex ending in <digit>d for SP 811).
const ICE_DEEP := Color("#6a90b8")
const ICE_PALE := Color("#c6ddf0")
const SNOW_SHADE := Color("#d8e6f2")
const ROCK_DARK := Color("#4f6475")
const ROCK_LIGHT := Color("#879eb0")
const WOOD_DARK := Color("#733b2e")
const WOOD_LIGHT := Color("#b0624c")
const CARROT := Color("#df8642")
const WAX_DARK := Color("#b43b3c")
const PAPER_SHADE := Color("#d6c298")

# Exact outer AABBs required by test_nought_walk_look.gd (tolerance 0.00002 m).
const BOUNDS := {
	"CardPost": AABB(Vector3(-15.31657, 0.0, -14.11087), Vector3(0.636046, 1.35, 0.29654)),
	"Cairn1": AABB(Vector3(-15.47548, -0.021938, 15.60989), Vector3(0.943826, 1.393875, 0.758424)),
	"Cairn2": AABB(Vector3(16.44993, -0.01755, 15.61476), Vector3(0.897774, 1.3851, 0.795034)),
	"HutDoor": AABB(Vector3(14.33555, -2.4, -16.06738), Vector3(3.300873, 4.805, 1.527451)),
	"BankExit": AABB(Vector3(-15.75085, -2.4, -17.90878), Vector3(3.446813, 4.805, 1.301678)),
	"Snowman": AABB(Vector3(-0.954292, -0.15, -13.79931), Vector3(1.905527, 2.14, 1.140926)),
}


## Builds geometry in a temporary SurfaceTool and affinely fits its AABB to `target`
## while preserving closed-manifold topology and outward winding.
static func fit_box(st: SurfaceTool, target: AABB, draw: Callable) -> void:
	var tmp: SurfaceTool = UmbraCamp._begin()
	draw.call(tmp)
	var mesh: ArrayMesh = tmp.commit()
	var src: AABB = mesh.get_aabb()
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var scale := Vector3(
		target.size.x / maxf(src.size.x, 0.0001),
		target.size.y / maxf(src.size.y, 0.0001),
		target.size.z / maxf(src.size.z, 0.0001),
	)
	for i: int in verts.size():
		var p: Vector3 = target.position + (verts[i] - src.position) * scale
		st.set_color(cols[i])
		st.add_vertex(p)


## Closed outward-wound surface of revolution.
## `profile` must start with r == 0 (south pole), end with r == 0 (north pole),
## and have r > 0 for all interior rings. `tints` has profile.size() - 1 colors.
static func lathe(st: SurfaceTool, profile: Array[Vector2], tints: Array[Color],
		at: Vector3, turn := Basis.IDENTITY, sides: int = 10, wobble: float = 0.0, seed_v: float = 0.0) -> void:
	var rings: Array[PackedVector3Array] = []
	for k: int in profile.size():
		var r: float = profile[k].x
		var y: float = profile[k].y
		var ring := PackedVector3Array()
		if r <= 0.0:
			var pole: Vector3 = at + turn * Vector3(0.0, y, 0.0)
			ring.append(pole)
		else:
			for i: int in sides:
				var a: float = TAU * i / float(sides)
				var bump: float = 1.0 + wobble * (sin(2.0 * a + seed_v) * 0.6 + cos(3.0 * a + k + seed_v) * 0.4)
				ring.append(at + turn * Vector3(cos(a) * r * bump, y, sin(a) * r * bump))
		rings.append(ring)
	for k: int in profile.size() - 1:
		var c: Color = tints[mini(k, tints.size() - 1)]
		var low: PackedVector3Array = rings[k]
		var top: PackedVector3Array = rings[k + 1]
		if low.size() == 1 and top.size() > 1:
			var pole: Vector3 = low[0]
			for i: int in sides:
				var j: int = (i + 1) % sides
				UmbraCamp._tri(st, pole, top[j], top[i], c)
		elif low.size() > 1 and top.size() == 1:
			var pole: Vector3 = top[0]
			for i: int in sides:
				var j: int = (i + 1) % sides
				UmbraCamp._tri(st, low[i], low[j], pole, c)
		elif low.size() > 1 and top.size() > 1:
			for i: int in sides:
				var j: int = (i + 1) % sides
				UmbraCamp._tri(st, low[i], low[j], top[j], c)
				UmbraCamp._tri(st, low[i], top[j], top[i], c)


## Closed tapered rounded rod/capsule from `a` to `b`.
static func pill(st: SurfaceTool, a: Vector3, b: Vector3, r_a: float, r_b: float,
		tint: Color, sides: int = 6) -> void:
	var diff: Vector3 = b - a
	var length: float = diff.length()
	if length < 0.001:
		return
	var up: Vector3 = diff / length
	var ref: Vector3 = Vector3.RIGHT if absf(up.dot(Vector3.UP)) > 0.92 else Vector3.UP
	var x_axis: Vector3 = up.cross(ref).normalized()
	var z_axis: Vector3 = x_axis.cross(up).normalized()
	var basis := Basis(x_axis, up, z_axis)
	var cap_a: float = minf(r_a * 0.55, length * 0.25)
	var cap_b: float = minf(r_b * 0.55, length * 0.25)
	var prof: Array[Vector2] = [
		Vector2(0.0, -cap_a),
		Vector2(r_a, 0.0),
		Vector2(r_b, length),
		Vector2(0.0, length + cap_b),
	]
	var tints: Array[Color] = [tint.darkened(0.14), tint, tint.lightened(0.06)]
	lathe(st, prof, tints, a, basis, sides)


## Closed outward-wound torus ring (for lantern carrying ring, scarf collar, etc.).
static func ring_tube(st: SurfaceTool, major_r: float, minor_r: float, tint: Color,
		at: Vector3, turn := Basis.IDENTITY, major_n: int = 10, minor_n: int = 6) -> void:
	var rings: Array[PackedVector3Array] = []
	for i: int in major_n:
		var u: float = TAU * i / float(major_n)
		var cu: float = cos(u)
		var su: float = sin(u)
		var ring := PackedVector3Array()
		for j: int in minor_n:
			var v: float = TAU * j / float(minor_n)
			var r: float = major_r + minor_r * cos(v)
			var y: float = minor_r * sin(v)
			ring.append(at + turn * Vector3(cu * r, y, su * r))
		rings.append(ring)
	for i: int in major_n:
		var ni: int = (i + 1) % major_n
		for j: int in minor_n:
			var nj: int = (j + 1) % minor_n
			var shade: Color = tint.darkened(0.12) if sin(TAU * j / float(minor_n)) < -0.2 else tint
			UmbraCamp._tri(st, rings[i][j], rings[ni][j], rings[ni][nj], shade)
			UmbraCamp._tri(st, rings[i][j], rings[ni][nj], rings[i][nj], shade)


## Smooth rounded snowball / boulder using lathe (cleaner and less faceted than lump).
static func snowball(st: SurfaceTool, at: Vector3, radius: Vector3, top_tint: Color, bot_tint: Color,
		sides: int = 12, wobble: float = 0.03, seed_v: float = 0.0) -> void:
	var prof: Array[Vector2] = [
		Vector2(0.0, -1.0),
		Vector2(0.55, -0.82),
		Vector2(0.90, -0.44),
		Vector2(1.00, 0.0),
		Vector2(0.90, 0.44),
		Vector2(0.55, 0.82),
		Vector2(0.0, 1.0),
	]
	var tints: Array[Color] = [
		bot_tint,
		bot_tint.lerp(top_tint, 0.28),
		bot_tint.lerp(top_tint, 0.62),
		top_tint,
		top_tint,
		top_tint,
	]
	lathe(st, prof, tints, at, Basis.from_scale(radius), sides, wobble, seed_v)


## 1. LANTERN: Fat warm-glowing glass globe visible from the overhead game camera,
## framed by 4 slender iron ribs, a compact roof with a soft lopsided snow cap, and a carrying ring.
## Fits comfortably inside (-0.314, -0.085, -0.293) size (0.615, 0.855, 0.603).
static func draw_lantern(st: SurfaceTool) -> void:
	# Compact dark iron/rust base foot (narrower than the glowing glass belly).
	var base_p: Array[Vector2] = [
		Vector2(0.0, -0.08),
		Vector2(0.21, -0.075),
		Vector2(0.23, -0.01),
		Vector2(0.18, 0.05),
		Vector2(0.0, 0.06),
	]
	lathe(st, base_p, [WOOD_DARK, P.RUST, P.RUST, WOOD_DARK], Vector3.ZERO, Basis.IDENTITY, 10)
	# Fat rounded glowing glass globe (r = 0.285, wider than the compact roof so warm light shines upward).
	var globe_p: Array[Vector2] = [
		Vector2(0.0, 0.04),
		Vector2(0.20, 0.07),
		Vector2(0.282, 0.20),
		Vector2(0.286, 0.35),
		Vector2(0.248, 0.45),
		Vector2(0.17, 0.50),
		Vector2(0.0, 0.51),
	]
	var warm_bright: Color = GOLD.lerp(SNOW, 0.62)
	var warm_rim: Color = GOLD.lerp(SNOW, 0.36)
	var globe_c: Array[Color] = [
		GOLD.darkened(0.10),
		GOLD,
		warm_rim,
		warm_bright,
		warm_bright,
		SNOW,
	]
	lathe(st, globe_p, globe_c, Vector3.ZERO, Basis.IDENTITY, 12)
	# Warm brass collar trim at bottom and top of glass.
	ring_tube(st, 0.195, 0.018, GOLD, Vector3(0.0, 0.06, 0.0), Basis.IDENTITY, 8, 4)
	ring_tube(st, 0.185, 0.018, GOLD, Vector3(0.0, 0.47, 0.0), Basis.IDENTITY, 8, 4)
	# Four slender dark-iron guard ribs framing the glass.
	for i: int in 4:
		var a: float = i * PI * 0.5 + PI * 0.25
		var dir := Vector3(cos(a), 0.0, sin(a))
		pill(st, dir * 0.205 + Vector3.UP * 0.04, dir * 0.278 + Vector3.UP * 0.27, 0.020, 0.020, P.INK, 4)
		pill(st, dir * 0.278 + Vector3.UP * 0.27, dir * 0.195 + Vector3.UP * 0.48, 0.020, 0.018, P.INK, 4)
	# Compact curved roof cap (r = 0.215 — well inside the 0.286 globe so warm light reads from above).
	var roof_p: Array[Vector2] = [
		Vector2(0.0, 0.47),
		Vector2(0.215, 0.48),
		Vector2(0.185, 0.54),
		Vector2(0.105, 0.595),
		Vector2(0.0, 0.61),
	]
	lathe(st, roof_p, [WOOD_DARK, P.RUST, P.RUST.lightened(0.08), WOOD_DARK], Vector3.ZERO, Basis.IDENTITY, 10)
	# Soft lopsided snow cap perched on the small roof.
	snowball(st, Vector3(-0.02, 0.60, -0.02), Vector3(0.165, 0.072, 0.155), SNOW, SNOW_SHADE, 8, 0.08, 1.3)
	# Brass carrying ring on top.
	ring_tube(st, 0.070, 0.020, GOLD, Vector3(0.0, 0.675, 0.0), Basis(Vector3.RIGHT, PI * 0.5), 10, 5)


## 2. ARCHES (BankExit and HutDoor): rounded packed-snow & ice-block arch, sagging snow brow,
## stubby icicles, and layered dark-to-light recessed doorway depth.
static func draw_arch(st: SurfaceTool, at: Vector3, for_hut: bool) -> void:
	var target: AABB = BOUNDS["HutDoor"] if for_hut else BOUNDS["BankExit"]
	fit_box(st, target, func(t: SurfaceTool) -> void:
		_arch_body(t, at, for_hut)
		if for_hut:
			_hut_door_wood(t, at)
	)


static func _arch_body(st: SurfaceTool, at: Vector3, for_hut: bool) -> void:
	# Sturdy packed-snow & ice backing shell reaching full base depth so no gaps ever show.
	P.lump(st, at + Vector3(0.0, -0.04, -0.04), Vector3(3.18, 4.72, 1.06), ICE_DEEP.lerp(ICE, 0.45), 0.72)
	# Recessed opening with layered depth: mid-dark ice throat + deep dark INK core.
	if for_hut:
		P.lump(st, at + Vector3(0.0, 0.05, 0.30), Vector3(1.62, 3.65, 0.54), P.INK, 0.75)
	else:
		# Way out: clear layered tunnel opening (lighter rim -> dark slate throat -> deep INK center).
		P.lump(st, at + Vector3(0.0, 0.02, 0.34), Vector3(1.88, 3.82, 0.56), ICE_DEEP, 0.78)
		P.lump(st, at + Vector3(0.0, -0.02, 0.44), Vector3(1.56, 3.50, 0.46), ROCK_DARK.darkened(0.32), 0.76)
		P.lump(st, at + Vector3(0.0, -0.06, 0.52), Vector3(1.26, 3.16, 0.34), P.INK, 0.74)
	# Ring of 9 hand-laid rounded ice & packed-snow arch blocks with prominent keystone.
	var block_tints: Array[Color] = [ICE, ICE_PALE, ICE_DEEP.lerp(ICE, 0.6), SNOW_SHADE]
	for i: int in range(-4, 5):
		var a: float = i * 0.36
		var rx: float = 1.16 if not for_hut else 1.10
		var ry: float = 1.44
		var depth_nudge: float = 0.06 if i == 0 else (0.04 if (i & 1) == 0 else -0.02)
		var pos := Vector3(sin(a) * rx, 0.56 + cos(a) * ry, 0.36 + depth_nudge)
		var sz := Vector3(0.76, 0.56, 0.62) if i == 0 else (Vector3(0.70, 0.52, 0.56) if abs(i) <= 2 else Vector3(0.68, 0.58, 0.54))
		var c: Color = SNOW_SHADE if abs(i) <= 1 else block_tints[posmod(i + (2 if for_hut else 0), 4)]
		Snow.puff(st, at + pos, sz, c, Basis(Vector3.BACK, -a * 0.85))
	# Thick soft snow brow sagging unevenly over the arch crown.
	var brow_n: int = 5 if not for_hut else 4
	for i: int in brow_n:
		var u: float = (float(i) / float(brow_n - 1)) * 2.0 - 1.0
		var bx: float = u * (1.22 if not for_hut else 1.14)
		var by: float = 2.06 - u * u * 0.30 + (0.08 * sin(i * 2.1) if not for_hut else 0.0)
		var bz: float = 0.24 + (1.0 - u * u) * 0.22
		var bw: float = 1.05 - absf(u) * 0.22
		var bh: float = 0.62 - absf(u) * 0.14
		Snow.puff(st, at + Vector3(bx, by, bz), Vector3(bw, bh, 0.86), SNOW if absf(u) < 0.7 else SNOW_SHADE,
			Basis(Vector3.BACK, -u * 0.32))
	# Stubby varied icicles hanging under the sagging snow brow.
	var icicle_xs: Array = [-0.92, -0.44, 0.10, 0.58, 0.96] if not for_hut else [-0.78, 0.04, 0.76]
	for k: int in icicle_xs.size():
		var ix: float = icicle_xs[k]
		var top_y: float = 1.88 - ix * ix * 0.22
		var ilen: float = 0.26 + 0.14 * absf(sin(k * 2.3 + (1.0 if for_hut else 0.0)))
		pill(st, at + Vector3(ix, top_y, 0.58), at + Vector3(ix, top_y - ilen, 0.58), 0.058, 0.014, ICE_PALE, 5)
	# Soft banked snow drifts at the foot of both jambs + worn threshold sill on BankExit.
	for side: int in [-1, 1]:
		Snow.puff(st, at + Vector3(side * 1.18, 0.08, 0.44), Vector3(0.76, 0.38, 0.62), SNOW)
	if not for_hut:
		Snow.puff(st, at + Vector3(0.0, 0.03, 0.50), Vector3(1.56, 0.12, 0.42), ICE_PALE)


## Hut wooden plank door (keeps the 5 planks, 2 hinges with gold studs, gold knob + snow at foot).
static func _hut_door_wood(st: SurfaceTool, at: Vector3) -> void:
	for i: int in range(-2, 3):
		P.lump(st, at + Vector3(i * 0.27, 0.86, 0.69),
			Vector3(0.31, 1.85 - 0.1 * abs(i), 0.14),
			P.RUST.lightened(0.06 * (i & 1)), 0.38)
	# Small warm dark-wood cross-brace near top of planks.
	UmbraCamp._panel(st, at + Vector3(0.0, 1.60, 0.75), Vector2(1.18, 0.11), 0.052, WOOD_DARK)
	P.lump(st, at + Vector3(0.42, 0.88, 0.79), Vector3.ONE * 0.15, GOLD)
	for y: float in [0.39, 1.32]:
		UmbraCamp._panel(st, at + Vector3(-0.4, y, 0.768), Vector2(0.48, 0.124), 0.068, P.ROCK)
		Snow.puff(st, at + Vector3(-0.23, y, 0.803), Vector3.ONE * 0.082, GOLD)
	# Cozy snow piled softly at the foot of the wooden door.
	Snow.puff(st, at + Vector3(-0.24, 0.06, 0.76), Vector3(0.78, 0.20, 0.34), SNOW)
	Snow.puff(st, at + Vector3(0.32, 0.04, 0.74), Vector3(0.62, 0.16, 0.28), SNOW_SHADE)


## 3. SNOWMAN: smooth rounder snowballs, soft folded scarf, bent carrot, coal smile,
## twig arms holding up a curled cream certificate with a round red wax seal.
static func draw_snowman(st: SurfaceTool, at: Vector3) -> void:
	fit_box(st, BOUNDS["Snowman"], func(t: SurfaceTool) -> void:
		# Three plump, slightly lopsided snowballs (smooth 12-sided lathe, sunk cleanly into the snow).
		snowball(t, at + Vector3(0.0, 0.35, 0.0), Vector3(0.56, 0.50, 0.54), SNOW, SNOW_SHADE, 12, 0.03, 0.4)
		snowball(t, at + Vector3(0.02, 0.94, 0.01), Vector3(0.45, 0.41, 0.43), SNOW, SNOW_SHADE, 12, 0.03, 1.7)
		snowball(t, at + Vector3(-0.01, 1.48, 0.02), Vector3(0.33, 0.32, 0.32), SNOW, SNOW_SHADE, 12, 0.025, 2.9)
		# Cosy knitted woolly hat with cream ribbed brim and snow-dusted pom-pom (fills 1.99 m height cleanly).
		var hat_turn := Basis(Vector3.BACK, -0.14) * Basis(Vector3.RIGHT, -0.06)
		var hat_at: Vector3 = at + Vector3(-0.02, 1.70, 0.01)
		ring_tube(t, 0.275, 0.062, P.PALE, hat_at, hat_turn, 10, 5)
		var hat_p: Array[Vector2] = [
			Vector2(0.0, 0.0),
			Vector2(0.26, 0.02),
			Vector2(0.23, 0.14),
			Vector2(0.14, 0.23),
			Vector2(0.0, 0.26),
		]
		lathe(t, hat_p, [WAX_DARK, P.SOCK, P.SOCK.lightened(0.05), P.SOCK], hat_at, hat_turn, 10)
		snowball(t, hat_at + hat_turn * Vector3(0.0, 0.28, 0.0), Vector3(0.088, 0.085, 0.088), P.PALE, SNOW, 8, 0.05, 0.7)
		# Soft knitted red scarf collar with a gentle wave + two folded scarf tails with cream stripe & fringe.
		ring_tube(t, 0.31, 0.086, P.SOCK, at + Vector3(0.0, 1.23, 0.02), Basis(Vector3.BACK, 0.06), 12, 6)
		pill(t, at + Vector3(0.20, 1.21, 0.26), at + Vector3(0.28, 0.89, 0.36), 0.075, 0.062, P.SOCK, 6)
		pill(t, at + Vector3(0.14, 1.19, 0.28), at + Vector3(0.16, 0.98, 0.39), 0.060, 0.052, WAX_DARK, 6)
		Snow.puff(t, at + Vector3(0.26, 0.97, 0.34), Vector3(0.13, 0.048, 0.11), P.PALE)
		Snow.puff(t, at + Vector3(0.29, 0.85, 0.37), Vector3(0.13, 0.065, 0.09), P.PALE)
		# Bent carrot nose (two tapered segments with a cheerful slight upturn).
		pill(t, at + Vector3(0.0, 1.49, 0.30), at + Vector3(0.02, 1.48, 0.48), 0.060, 0.035, CARROT, 6)
		pill(t, at + Vector3(0.02, 1.48, 0.48), at + Vector3(0.05, 1.51, 0.61), 0.035, 0.014, CARROT.lightened(0.08), 5)
		# Coal eyes, cheerful 5-pebble smile, and 2 belly buttons.
		for side: int in [-1, 1]:
			Snow.puff(t, at + Vector3(0.115 * side, 1.58, 0.28), Vector3.ONE * 0.088, P.INK)
		for i: int in range(-2, 3):
			Snow.puff(t, at + Vector3(i * 0.054, 1.38 + i * i * 0.014, 0.295 - abs(i) * 0.014),
				Vector3.ONE * 0.052, P.INK)
		for y: float in [0.80, 1.00]:
			Snow.puff(t, at + Vector3(-0.02, y, 0.415), Vector3.ONE * 0.102, P.INK)
		# Left & right forked twig arms reaching out to hold the curled certificate.
		for side: int in [-1, 1]:
			var sh: Vector3 = at + Vector3(side * 0.38, 1.06, 0.06)
			var el: Vector3 = at + Vector3(side * 0.68, 1.09, 0.18)
			var hand: Vector3 = at + Vector3(side * 0.88, 1.18, 0.24)
			pill(t, sh, el, 0.038, 0.030, WOOD_DARK, 5)
			pill(t, el, hand, 0.030, 0.022, WOOD_DARK, 5)
			pill(t, el, el + Vector3(side * 0.14, 0.16, 0.04), 0.020, 0.012, P.RUST, 4)
		# Curled cream certificate held proudly on the right/front side (readable from game camera!).
		# Two rolled parchment scrolls + thick cream panel + prominent round red wax seal with ribbons.
		var cert_c: Vector3 = at + Vector3(0.62, 1.15, 0.28)
		var cert_turn := Basis(Vector3.UP, -0.32) * Basis(Vector3.BACK, -0.08)
		UmbraCamp._panel(t, cert_c, Vector2(0.56, 0.42), 0.048, P.PALE, cert_turn)
		for edge: float in [-0.28, 0.28]:
			var ep: Vector3 = cert_c + cert_turn * Vector3(edge, 0.0, 0.02)
			pill(t, ep + cert_turn * Vector3(0, -0.21, 0), ep + cert_turn * Vector3(0, 0.21, 0), 0.046, 0.046, PAPER_SHADE, 6)
		# Big, unmistakable round red wax seal + two tiny ribbon tails on the certificate face.
		var seal_at: Vector3 = cert_c + cert_turn * Vector3(0.06, -0.04, 0.048)
		Snow.puff(t, seal_at, Vector3(0.19, 0.19, 0.065), P.SOCK, cert_turn)
		Snow.puff(t, seal_at + cert_turn * Vector3(0.0, 0.0, 0.022), Vector3(0.12, 0.12, 0.045), WAX_DARK, cert_turn)
		pill(t, seal_at + cert_turn * Vector3(-0.03, -0.07, -0.01), seal_at + cert_turn * Vector3(-0.07, -0.18, -0.01), 0.022, 0.014, P.SOCK, 4)
		pill(t, seal_at + cert_turn * Vector3(0.03, -0.07, -0.01), seal_at + cert_turn * Vector3(0.07, -0.18, -0.01), 0.022, 0.014, P.SOCK, 4)
		# Small matching wax seal badge tucked in the left twig hand so both sides balance & hit bounds.
		Snow.puff(t, at + Vector3(-0.84, 1.19, 0.24), Vector3(0.14, 0.14, 0.10), SNOW)
	)


## 4. CAIRNS: 4 distinct rounded slate stones (Cairn 1) or 5 (Cairn 2) in 3 slate tones
## with shadow gaps between them, snow ledges, and a clear mitten (hand, thumb, cream cuff)
## placed on the camera-facing shoulder so it is never hidden under the lantern.
static func draw_cairn(st: SurfaceTool, at: Vector3, count: int) -> void:
	var target: AABB = BOUNDS["Cairn1"] if count == 1 else BOUNDS["Cairn2"]
	fit_box(st, target, func(t: SurfaceTool) -> void:
		var stones: int = 3 + count  # 4 for Cairn1, 5 for Cairn2
		var h: float = 1.32 / float(stones)
		var tones: Array[Color] = [ROCK_DARK, P.ROCK, ROCK_LIGHT, P.ROCK.darkened(0.08), ROCK_LIGHT.darkened(0.06)]
		for j: int in stones:
			var w: float = 0.94 - j * (0.125 if count == 1 else 0.105)
			var d: float = w * 0.78
			var y: float = h * (j + 0.48)
			var ox: float = sin(j * 2.4 + count) * 0.055
			var oz: float = cos(j * 1.9 + count) * 0.04
			var yaw := Basis(Vector3.UP, j * 0.9 + count * 0.5) * Basis(Vector3.BACK, sin(j * 3.1) * 0.07)
			# Rounded flat river-stone (separate clear height with dark shadow crease between stones).
			snowball(t, at + Vector3(ox, y, oz), Vector3(w * 0.5, h * 0.44, d * 0.5),
				tones[j % tones.size()], ROCK_DARK.darkened(0.16), 10, 0.06, j * 2.1 + count)
			# Small snow cushion tucked on alternating protruding ledges.
			if j == 0 or j == 2:
				var sx: float = (0.24 if j == 0 else -0.18) * (1 if count == 1 else -1)
				Snow.puff(t, at + Vector3(ox + sx, y + h * 0.34, oz + d * 0.24),
					Vector3(w * 0.46, 0.10, 0.22), SNOW, yaw)
		# Clearly mitten-shaped mitten (rounded hand, thumb, cream cuff) on the camera-facing shoulder!
		var side: int = 1 if count == 1 else -1
		var mit_at: Vector3 = at + Vector3(0.22 * side, 1.06, 0.24)
		_cute_mitten(t, mit_at, side)
	)


## Distinct mitten: fat rounded palm, angled thumb sticking out, ribbed cream cuff, and snow dusting.
static func _cute_mitten(st: SurfaceTool, at: Vector3, side: int) -> void:
	var turn := Basis(Vector3.UP, -0.22 * side) * Basis(Vector3.BACK, 0.48 * side) * Basis(Vector3.RIGHT, 0.28)
	# Rounded red wool hand/palm.
	snowball(st, at, Vector3(0.138, 0.198, 0.098), P.SOCK, WAX_DARK, 10, 0.03, 0.5)
	# Distinct angled thumb sticking clearly off one side of the palm.
	var thumb_base: Vector3 = at + turn * Vector3(0.08 * side, -0.02, 0.02)
	var thumb_tip: Vector3 = at + turn * Vector3(0.20 * side, 0.085, 0.04)
	pill(st, thumb_base, thumb_tip, 0.058, 0.046, P.SOCK.lightened(0.05), 6)
	# Plump cream knitted cuff with ribbed collar ring around the wrist.
	var cuff_at: Vector3 = at + turn * Vector3(0.0, -0.17, 0.0)
	var cuff_p: Array[Vector2] = [
		Vector2(0.0, -0.065),
		Vector2(0.135, -0.055),
		Vector2(0.148, 0.0),
		Vector2(0.132, 0.055),
		Vector2(0.0, 0.065),
	]
	lathe(st, cuff_p, [PAPER_SHADE, P.PALE, P.PALE, PAPER_SHADE], cuff_at, turn, 8)
	ring_tube(st, 0.128, 0.032, P.PALE, cuff_at + turn * Vector3(0.0, 0.035, 0.0), turn, 8, 4)
	# Tiny snow dusting on the upper curve of the mitten.
	Snow.puff(st, at + turn * Vector3(-0.02 * side, 0.155, 0.02), Vector3(0.14, 0.065, 0.10), SNOW, turn)


## 5. CARD POST: warm wood post with wrapped red cloth, thick cream card angled slightly
## toward the game camera with curled edges, brass pins, wax seal, and a soft snow cap.
static func draw_post(st: SurfaceTool, at: Vector3) -> void:
	fit_box(st, BOUNDS["CardPost"], func(t: SurfaceTool) -> void:
		# Sturdy slightly tapered wooden post grounded at y = 0.
		var post_p: Array[Vector2] = [
			Vector2(0.0, 0.0),
			Vector2(0.115, 0.01),
			Vector2(0.105, 0.70),
			Vector2(0.095, 1.33),
			Vector2(0.0, 1.35),
		]
		lathe(t, post_p, [WOOD_DARK, P.RUST, P.RUST.lightened(0.05), WOOD_DARK], at, Basis.IDENTITY, 8)
		# Wrapped red wool cloth tied around the lower post (with a soft tucked fold).
		ring_tube(t, 0.118, 0.052, P.SOCK, at + Vector3(0.0, 0.28, 0.0), Basis(Vector3.BACK, 0.10), 10, 5)
		ring_tube(t, 0.115, 0.048, WAX_DARK, at + Vector3(0.0, 0.21, 0.01), Basis(Vector3.BACK, -0.08), 10, 5)
		pill(t, at + Vector3(0.09, 0.24, 0.08), at + Vector3(0.14, 0.08, 0.12), 0.042, 0.030, P.SOCK, 5)
		# Thick cream card angled gently toward the (+X, +Z) camera so it reads clearly in `game`.
		var card_turn := Basis(Vector3.UP, 0.28)
		var card_at: Vector3 = at + Vector3(0.0, 0.98, 0.10)
		UmbraCamp._panel(t, card_at, Vector2(0.58, 0.45), 0.056, P.PALE, card_turn)
		# Gently curled top & bottom card rims + thin side edges for hand-made paper thickness.
		for ry: float in [-0.215, 0.215]:
			var rp: Vector3 = card_at + card_turn * Vector3(0.0, ry, 0.015)
			pill(t, rp + card_turn * Vector3(-0.28, 0, 0), rp + card_turn * Vector3(0.28, 0, 0),
				0.032, 0.032, PAPER_SHADE, 5)
		for rx: float in [-0.28, 0.28]:
			var sp: Vector3 = card_at + card_turn * Vector3(rx, 0.0, 0.012)
			pill(t, sp + card_turn * Vector3(0, -0.20, 0), sp + card_turn * Vector3(0, 0.20, 0),
				0.024, 0.024, PAPER_SHADE, 4)
		# Two warm brass tack pins + round red wax seal with tiny ribbon tails on the front face.
		for side: int in [-1, 1]:
			Snow.puff(t, card_at + card_turn * Vector3(side * 0.21, 0.14, 0.040),
				Vector3(0.068, 0.068, 0.036), GOLD, card_turn)
		var seal_p: Vector3 = card_at + card_turn * Vector3(0.10, -0.05, 0.042)
		Snow.puff(t, seal_p, Vector3(0.145, 0.145, 0.044), P.SOCK, card_turn)
		pill(t, seal_p + card_turn * Vector3(-0.02, -0.05, -0.01), seal_p + card_turn * Vector3(-0.05, -0.14, -0.01), 0.018, 0.012, WAX_DARK, 4)
		pill(t, seal_p + card_turn * Vector3(0.02, -0.05, -0.01), seal_p + card_turn * Vector3(0.05, -0.14, -0.01), 0.018, 0.012, WAX_DARK, 4)
		# Plump snow cap resting along the top edge of the card.
		Snow.puff(t, card_at + card_turn * Vector3(0.0, 0.255, 0.0), Vector3(0.56, 0.13, 0.17), SNOW, card_turn)
	)


## 6. BESIDE THE ROPE: exact strand & stakes with hugging snowdrifts, plus rounder half-buried
## west boulders, soft tumbled south ice chunks, and smooth wind-sculpted east snowbanks.
static func draw_rope_strand(st: SurfaceTool, a: Vector3, b: Vector3, leg: int) -> void:
	var across: Vector3 = (b - a).cross(Vector3.UP).normalized()
	var rim := PackedVector3Array()
	for k: int in 6:
		var angle: float = TAU * (k + 0.25) / 6.0
		rim.append((across * cos(angle) + Vector3.UP * sin(angle)) * 0.055)
	var last: Vector3 = a
	for j: int in 19:
		var p: Vector3 = a.lerp(b, j / 18.0) - Vector3.UP * 0.16 * sin(PI * (j % 3) / 3.0)
		for k: int in 6:
			var u: Vector3 = rim[k]
			var v: Vector3 = rim[(k + 1) % 6]
			if j:
				UmbraCamp._tri(st, last + u, last + v, p + v, P.SOCK)
				UmbraCamp._tri(st, last + u, p + v, p + u, P.SOCK)
			else:
				UmbraCamp._tri(st, p, p + v, p + u, P.SOCK)
			if j == 18:
				UmbraCamp._tri(st, p, p + u, p + v, P.SOCK)
		if j % 3 == 0 and (j > 0 or leg == 0):
			_rope_stake(st, p, leg, leg == 0 and j == 0, leg == 2 and j == 18)
		last = p


static func _rope_stake(st: SurfaceTool, p: Vector3, leg: int, first: bool, last: bool) -> void:
	# Rounded wooden stake rooted firmly below y = 0.
	UmbraCamp._tube(st, p + Vector3.DOWN, p + Vector3.UP * (0.11 if last else 0.15), Vector2.ONE * 0.088, P.RUST, 7)
	# Plump snow cap (exact SNOW above 1.06 m within 0.1 m of stake, strictly below 1.13 m).
	if last:
		Snow.puff(st, p + Vector3(0.032, 0.145, 0.038), Vector3(0.22, 0.125, 0.22), SNOW)
	else:
		Snow.puff(st, p + Vector3(0.012, 0.172, 0.036 if first else 0.0), Vector3(0.26, 0.148, 0.25), SNOW)
	# Cozy red wool knot (exact SOCK above 0.94 m within 0.15 m of stake) + short tucked tail.
	Snow.puff(st, p, Vector3(0.25, 0.19, 0.18 if first else 0.24), P.SOCK, Basis(Vector3.BACK, 0.20))
	Snow.puff(st, p + Vector3(0.065, -0.055, 0.070), Vector3(0.105, 0.21, 0.105), P.SOCK, Basis(Vector3.BACK, 0.40))
	# Hugging snowdrift right around the base of the stake (strictly within 0.185 m on west leg,
	# or banked into the wall cell on south & east legs so it never looks like a loose chip).
	if leg == 0:
		# Tight collar hugging the stake foot (within 0.18 m of stake and >= start.z + 3.91)
		# + soft low apron flush with the ground strictly outside dist >= 1.0 (x <= -15.05).
		Snow.puff(st, Vector3(p.x, 0.04, p.z + (0.025 if first else 0.0)), Vector3(0.30, 0.14, 0.24 if first else 0.32), SNOW)
		Snow.puff(st, Vector3(-15.45, -0.01, p.z + (0.56 if first else 0.08)), Vector3(0.60, 0.06, 1.00 if first else 1.10), SNOW)
	elif leg == 1:
		Snow.puff(st, Vector3(p.x, 0.05, p.z), Vector3(0.34, 0.15, 0.34), SNOW)
		Snow.puff(st, Vector3(p.x, 0.10, 17.42), Vector3(1.52, 0.62, 0.78), SNOW)
	else:
		Snow.puff(st, Vector3(p.x, 0.05, p.z), Vector3(0.34, 0.15, 0.34), SNOW)
		Snow.puff(st, Vector3(17.50, 0.16, p.z), Vector3(0.96, 0.80, 1.78), SNOW)


## The rope's snowbanks: round west boulders (exact ROCK at x < -17, y > 0.5), tumbled south ice
## (exact ICE at z > 17, y > 0.3) and low east drifts (exact SNOW at x > 17, y > 0.9).
static func draw_rope_banks(st: SurfaceTool) -> void:
	# West leg (x < -17): round boulders sunk in the slope, each with a snow cap, a small neighbor and snow banked at the foot.
	for k: int in 3:
		var z: float = [-7.4, 1.7, 10.0][k]
		var big: float = [0.70, 0.78, 0.66][k]
		var at := Vector3(-18.0, _snow_at(-18.0, z)[0] - 0.20, z)
		_boulder(st, at, Vector3(big * 1.08, big * 0.95, big * 1.24), 14, k * 1.9)
		var near := Vector3(-17.62, 0.0, z + big * 1.12 + 0.24)
		near.y = _snow_at(near.x, near.z)[0] - 0.10
		lathe(st, [Vector2(0, -0.6), Vector2(0.98, -0.1), Vector2(0.88, 0.48), Vector2(0.5, 0.86), Vector2(0, 0.98)] as Array[Vector2],
			[P.ROCK] as Array[Color], near, Basis.from_scale(Vector3(0.38, 0.36, 0.42)), 11, 0.04, k)
		_snow_mound(st, Vector2(-17.50, z + 0.34), Vector2(0.49, 1.30), 0.40, 14, [0.60] as Array[float])
	# South leg (z > 17): soft rounded tumbled ice blocks of varied height with snow nestled in hollows.
	for gx: float in [-9.8, -1.2, 10.3]:
		for i: int in 3:
			var ih: float = [0.48, 0.60, 0.44][i]
			var at := Vector3(gx + 0.94 * i, 0.28 if i == 1 else 0.24, 18.04 + sin(i * 3.8 + gx) * 0.16)
			var turn := Basis(Vector3.UP, 0.24 * i - 0.18) * Basis(Vector3.BACK, 0.26 - 0.24 * i)
			var w: float = 1.36 - 0.14 * i
			P.lump(st, at, Vector3(w, ih, 0.96), ICE, 0.76, turn)
			Snow.puff(st, at + turn.y * (ih * 0.42) + Vector3(0.0, 0.02, -0.04),
				Vector3(w * 0.84, 0.22, 0.82), SNOW if i != 1 else SNOW_SHADE, turn)
	# East leg (x > 17): low, broad drifts that rise out of the ground and take its tints at the edge.
	for k: int in 3:
		_snow_mound(st, Vector2(19.25, [8.7, -0.3, -10.0][k]), Vector2(2.12, [3.5, 3.8, 3.3][k]),
			[0.50, 0.55, 0.48][k], 22, [0.18, 0.38, 0.58, 0.78, 0.92] as Array[float])


## Height and tint of the snow beyond the way, as WhiteWalkRoom._snow() draws it: worked out at the corners
## of its wide triangles and evened out between them, so that a mound's edge meets the drawn ground.
static func _snow_at(x: float, z: float) -> Array:
	var col: int = _snow_line(x, 2)
	var row: int = _snow_line(z, 1)
	var across := Vector2(_snow_axis(col), _snow_axis(col + 2))
	var along := Vector2(_snow_axis(row), _snow_axis(row + 1))
	var u: float = inverse_lerp(across.x, across.y, x)
	var v: float = inverse_lerp(along.x, along.y, z)
	var east: Array = _snow_corner(across.y, along.x)
	var south: Array = _snow_corner(across.x, along.y)
	var last: Array = _snow_corner(across.x, along.x)
	if u + v > 1.0:
		last = _snow_corner(across.y, along.y)
		u = 1.0 - u
		v = 1.0 - v
		var swap: Array = east
		east = south
		south = swap
	return [last[0] + (east[0] - last[0]) * u + (south[0] - last[0]) * v,
		last[1] + (east[1] - last[1]) * u + (south[1] - last[1]) * v]


## The grid of WhiteWalkRoom._snow(): even near the way, wider far out.
static func _snow_axis(i: int) -> float:
	return i * 0.5 + signi(i) * pow(maxi(0, absi(i) - 36), 2) * 0.56


static func _snow_line(at: float, step: int) -> int:
	var i: int = floori(at * 2.0 / step) * step
	while _snow_axis(i) > at:
		i -= step
	while _snow_axis(i + step) <= at:
		i += step
	return i


static func _snow_corner(x: float, z: float) -> Array:
	var wind: float = z + 0.23 * x + sin(x * 0.41 + z * 0.27)
	var y: float = (2.4 + 0.55 * sin(wind) + 0.52 * cos(x * 0.7)) * smoothstep(16.5, 19.6, maxf(-x, -z))
	y += (0.57 + 0.23 * sin(wind)) * smoothstep(16.6, 18.4, maxf(x, z))
	var ripples: float = WhiteWalkRoom._ridge(fposmod(wind + 3, 4.8) - 3) * (0.48 + 0.18 * sin(0.7 * x + z))
	ripples += 0.32 * WhiteWalkRoom._ridge(fposmod(wind - 0.38 * x + 3, 6) - 3) * smoothstep(-1, 1, sin(x * 0.4))
	return [y, ICE.lerp(SNOW, clampf(0.46 + ripples * 0.95 + y * 0.06 + sin(wind * 1.4) * 0.12, 0.0, 1.0))]


## A closed mound on the slope. Its height and tint fade into the ground, and its rim is tucked under.
static func _snow_mound(st: SurfaceTool, at: Vector2, half: Vector2, high: float, sides: int, rings: Array[float]) -> void:
	var tip := Vector3(at.x, _snow_at(at.x, at.y)[0] + high, at.y)
	var points: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	for r: float in rings + ([1.0] as Array[float]):
		var ring := PackedVector3Array()
		var paint := PackedColorArray()
		for i: int in sides:
			var a: float = TAU * i / sides
			var reach: float = r * (0.95 + 0.05 * sin(2.0 * a + at.y))
			var x: float = at.x + cos(a) * half.x * reach
			var z: float = at.y + sin(a) * half.y * reach
			var lift: float = high * pow(1.0 - r * r, 2) if r < 1.0 else -0.07
			var ground: Array = _snow_at(x, z)
			ring.append(Vector3(x, ground[0] + lift, z))
			paint.append(SNOW if r < 0.2 else SNOW.lerp(ground[1], smoothstep(0.2, 0.85, r)))
		points.append(ring)
		tints.append(paint)
	var under := Vector3(at.x, -0.6, at.y)
	var last: int = points.size() - 1
	for i: int in sides:
		var j: int = (i + 1) % sides
		_blend(st, [points[0][i], points[0][j], tip], [tints[0][i], tints[0][j], SNOW])
		for k: int in last:
			_blend(st, [points[k + 1][i], points[k + 1][j], points[k][j]], [tints[k + 1][i], tints[k + 1][j], tints[k][j]])
			_blend(st, [points[k + 1][i], points[k][j], points[k][i]], [tints[k + 1][i], tints[k][j], tints[k][i]])
		_blend(st, [under, points[last][j], points[last][i]], [tints[last][i], tints[last][j], tints[last][i]])


static func _blend(st: SurfaceTool, corners: Array[Vector3], tints: Array[Color]) -> void:
	for i: int in 3:
		st.set_color(tints[i])
		st.add_vertex(corners[i])


## A round stone with snow lying on top.
static func _boulder(st: SurfaceTool, at: Vector3, size: Vector3, sides: int, seed_v: float) -> void:
	lathe(st, [Vector2(0, -0.8), Vector2(1, 0.0), Vector2(0.88, 0.50), Vector2(0.52, 0.84), Vector2(0, 0.96)] as Array[Vector2],
		[P.ROCK] as Array[Color], at, Basis.from_scale(size), sides, 0.05, seed_v)
	lathe(st, [Vector2(0, 0.50), Vector2(0.72, 0.64), Vector2(0.52, 1.0), Vector2(0, 1.12)] as Array[Vector2],
		[SNOW_SHADE, SNOW] as Array[Color], at + Vector3(-0.22, 0, -0.10) * size, Basis.from_scale(size), sides, 0.10, seed_v)
