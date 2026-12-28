class_name ShowpieceArt
extends RefCounted
## Hand-made sculpted models for the three redesign showpieces (fountain, bronze spider, moon clock).
## Every mesh and material is cached once so copies of a piece share every finish.
## Warm Mars palette only: no teal, amber, or red as decoration. Metals stay <= 0.6 metallic.

# --- Shared Palette (richer warm Mars tones so sunlight doesn't bleach them) ---
const STONE_TOP := Color("#cfb99a")
const STONE_MID := Color("#b39b7c")
const STONE_LOW := Color("#8c765c")
const STONE_DEEP := Color("#665440")
const STONE_WET := Color("#594d42")

const CREAM_TOP := Color("#dfd0b4")
const CREAM_MID := Color("#cbb898")
const CREAM_LOW := Color("#a59173")

const MOSS_TOP := Color("#7d9960")
const MOSS_MID := Color("#5c7844")
const MOSS_LOW := Color("#3f562e")

const WATER_RIM := Color("#86d4f6")
const WATER_MID := Color("#52b6f0")
const WATER_DEEP := Color("#3a98e0")
const WATER_FOAM := Color("#e0f6ff")

const BRONZE_HI := Color("#c48f52")
const BRONZE_MID := Color("#916033")
const BRONZE_LOW := Color("#633f21")
const BRONZE_CREV := Color("#422814")
const EYE_DARK := Color("#1c120f")
const EYE_SHINE := Color("#f5ebda")

const BRASS_HI := Color("#dfb65c")
const BRASS_MID := Color("#bd8f3a")
const BRASS_LOW := Color("#856022")

const MARS_HI := Color("#d17949")
const MARS_MID := Color("#b35733")
const MARS_LOW := Color("#853c22")
const MARS_CAP := Color("#e0ceb2")

const PHOBOS_HI := Color("#a89380")
const PHOBOS_LOW := Color("#5c4c3f")

const DEIMOS_HI := Color("#d9cab0")
const DEIMOS_LOW := Color("#8f8069")

const MARK_PLUM := Color("#563945")
const MARK_DARK := Color("#3d2730")
const PEBBLE_A := Color("#9c7c63")
const PEBBLE_B := Color("#7d614c")
const COIN_GOLD := Color("#f4b82a")
const COIN_COPPER := Color("#e07a34")

## How far out the stone foot under each piece reaches (ShowpieceModel._build_footing): nothing sits past it.
const FOUNTAIN_FOOT_M: float = 1.7
const SPIDER_FOOT_M: float = 2.70
const CLOCK_FOOT_M: float = 1.25
## The spider's legs are drawn at this fraction of the sketch's reach, so foot to foot is SPIDER_SPAN_M.
const SPIDER_LEG_FIT: float = 0.82

static var _mats: Dictionary[String, StandardMaterial3D] = {}
static var _meshes: Dictionary[String, ArrayMesh] = {}


# --- Shared Materials & Cached Meshes ------------------------------------------

static func _mat(kind: String) -> StandardMaterial3D:
	if not _mats.has(kind):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		match kind:
			"stone":
				m.roughness = 0.90
				m.metallic = 0.0
				m.rim_enabled = true
				m.rim = 0.14
				m.rim_tint = 0.18
			"bronze":
				m.roughness = 0.34
				m.metallic = 0.48
				m.rim_enabled = true
				m.rim = 0.32
				m.rim_tint = 0.25
			"brass":
				m.roughness = 0.32
				m.metallic = 0.50
				m.rim_enabled = true
				m.rim = 0.30
				m.rim_tint = 0.24
			"water":
				m.roughness = 0.5
				m.metallic = 0.0
				m.metallic_specular = 0.12
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.albedo_color = Color(1.0, 1.0, 1.0, 0.40)
				m.rim_enabled = true
				m.rim = 0.08
				m.rim_tint = 0.5
			"coin":
				m.roughness = 0.40
				m.metallic = 0.50
				m.albedo_color = Color(0.92, 0.56, 0.22)
			"drop":
				m.vertex_color_use_as_albedo = false
				m.albedo_color = Color("#b6d6eb")
				m.roughness = 0.14
				m.metallic = 0.05
				m.rim_enabled = true
				m.rim = 0.32
				m.rim_tint = 0.15
		_mats[kind] = m
	return _mats[kind]


static func _mesh(key: String, mat_kind: String, draw: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var kit := RoundKit.new()
		draw.call(kit)
		var built: ArrayMesh = kit.mesh()
		var shared: StandardMaterial3D = _mat(mat_kind)
		for s: int in built.get_surface_count():
			built.surface_set_material(s, shared)
		_meshes[key] = built
	return _meshes[key]


static func _node(parent: Node3D, node_name: String, key: String, mat_kind: String, draw: Callable, at: Vector3 = Vector3.ZERO, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.name = node_name
	out.mesh = _mesh(key, mat_kind, draw)
	out.position = at
	out.rotation_degrees = turn
	parent.add_child(out)
	return out


static func drop_mesh() -> ArrayMesh:
	return _mesh("fountain_drop", "drop", _draw_drop)


static func drop_material() -> StandardMaterial3D:
	return _mat("drop")


# ==============================================================================
# 1. FOUNTAIN
# ==============================================================================

static func build_fountain(root: Node3D) -> void:
	_node(root, "StoneBody", "fountain_stone", "stone", _draw_fountain_stone)
	_node(root, "BrassBits", "fountain_brass", "brass", _draw_fountain_brass)
	_node(root, "Coins", "fountain_coins", "coin", _draw_fountain_coins)
	_node(root, "WaterSurface", "fountain_water", "water", _draw_fountain_water)


static func _draw_drop(kit: RoundKit) -> void:
	# Plump teardrop standing along +Y, centered near middle.
	var line: Array[Vector2] = [
		Vector2(0.0, -0.050),
		Vector2(0.034, -0.038),
		Vector2(0.045, -0.010),
		Vector2(0.034, 0.022),
		Vector2(0.015, 0.050),
		Vector2(0.0, 0.068),
	]
	kit.lathe(line, [WATER_FOAM], Vector3.ZERO, Vector3.ZERO, 8)


static func _draw_fountain_stone(kit: RoundKit) -> void:
	# Hand-made stone basin with carved outer belly, stone-course groove, and chipped rolled rim.
	const SIDES: int = 28
	var profile: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(1.56, 0.0),
		Vector2(1.64, 0.08),
		Vector2(1.58, 0.18),
		Vector2(1.55, 0.24),
		Vector2(1.59, 0.36),
		Vector2(1.56, 0.45),
		Vector2(1.66, 0.52),
		Vector2(1.64, 0.60),
		Vector2(1.50, 0.64),
		Vector2(1.36, 0.59),
		Vector2(1.31, 0.45),
		Vector2(1.24, 0.24),
		Vector2(0.34, 0.22),
		Vector2(0.0, 0.22),
	]
	var tints: Array[Color] = [
		STONE_DEEP, STONE_DEEP, STONE_LOW, STONE_LOW, STONE_MID,
		STONE_MID, STONE_LOW, STONE_TOP, CREAM_TOP, STONE_TOP,
		STONE_MID, STONE_LOW, STONE_WET, STONE_WET,
	]
	var rows: Array[PackedVector3Array] = []
	for p_idx: int in profile.size():
		var step: Vector2 = profile[p_idx]
		var row := PackedVector3Array()
		var is_rim: bool = p_idx >= 7 and p_idx <= 10
		var is_outer: bool = p_idx >= 1 and p_idx <= 10
		for j: int in SIDES:
			var ang: float = TAU * (j + 0.5) / SIDES
			var r: float = step.x
			var y: float = step.y
			if step.x > 0.01:
				var wave: float = 0.025 * sin(ang * 3.0 + 0.4) + 0.016 * cos(ang * 5.0 - 0.7)
				if is_outer:
					r += wave
				if is_rim:
					y += 0.014 * sin(ang * 2.0 + 1.1) + 0.010 * cos(ang * 5.0)
					# Three distinct hand-chipped notches in the rolled rim
					for chip_ang: float in [0.65, 2.75, 4.85]:
						var d: float = absf(wrapf(ang - chip_ang, -PI, PI))
						if d < 0.24:
							var k: float = cos(d / 0.24 * PI * 0.5)
							y -= 0.064 * k
							r -= 0.058 * k * (1.0 if p_idx <= 9 else -0.35)
			row.append(Vector3(cos(ang) * r, y, sin(ang) * r))
		rows.append(row)
	kit.skin(rows, tints, true)

	# Carved central stone column & second small bowl with rolled lip
	var col_line: Array[Vector2] = [
		Vector2(0.0, 0.20),
		Vector2(0.45, 0.20),
		Vector2(0.48, 0.29),
		Vector2(0.36, 0.37),
		Vector2(0.24, 0.48),
		Vector2(0.20, 0.72),
		Vector2(0.26, 0.86),
		Vector2(0.34, 0.94),
		Vector2(0.58, 1.02),
		Vector2(0.73, 1.13),
		Vector2(0.75, 1.22),
		Vector2(0.66, 1.26),
		Vector2(0.57, 1.21),
		Vector2(0.51, 1.08),
		Vector2(0.18, 1.05),
		Vector2(0.0, 1.05),
	]
	var col_tints: Array[Color] = [
		STONE_WET, STONE_DEEP, STONE_LOW, STONE_MID, CREAM_LOW,
		CREAM_MID, STONE_LOW, CREAM_MID, CREAM_TOP, CREAM_TOP,
		CREAM_TOP, STONE_TOP, STONE_MID, STONE_WET, STONE_WET,
	]
	kit.lathe(col_line, col_tints, Vector3.ZERO, Vector3.ZERO, 20)

	# Fluted stone ribs around the middle column for carved texture
	for i: int in 8:
		var ang: float = TAU * i / 8.0
		var at := Vector3(cos(ang) * 0.22, 0.65, sin(ang) * 0.22)
		kit.ball(Vector3(0.085, 0.36, 0.085), CREAM_TOP, at, Vector3(0.0, -rad_to_deg(ang), 0.0), 8)

	# Upper stone finial base inside the small bowl
	var fin_line: Array[Vector2] = [
		Vector2(0.0, 1.04),
		Vector2(0.20, 1.04),
		Vector2(0.18, 1.18),
		Vector2(0.13, 1.32),
		Vector2(0.17, 1.38),
		Vector2(0.12, 1.44),
		Vector2(0.0, 1.44),
	]
	kit.lathe(fin_line, [STONE_WET, STONE_LOW, CREAM_MID, CREAM_TOP, CREAM_TOP, STONE_MID], Vector3.ZERO, Vector3.ZERO, 12)

	# Grounded border stones & pebbles tucked around the base so it sits firmly in the Mars soil
	var pebbles: Array[Array] = [
		[0.25, 1.64, 0.28, 0.14, 0.22, PEBBLE_A],
		[0.44, 1.68, 0.18, 0.10, 0.15, PEBBLE_B],
		[1.38, 1.63, 0.30, 0.15, 0.24, STONE_LOW],
		[1.62, 1.66, 0.18, 0.11, 0.16, PEBBLE_A],
		[2.55, 1.62, 0.32, 0.16, 0.24, PEBBLE_B],
		[3.65, 1.65, 0.26, 0.13, 0.20, STONE_MID],
		[4.60, 1.63, 0.28, 0.14, 0.22, PEBBLE_A],
		[5.55, 1.65, 0.24, 0.12, 0.19, PEBBLE_B],
	]
	for p: Array in pebbles:
		var ang: float = p[0]
		var dist: float = p[1]
		var sz := Vector3(p[2], p[3], p[4])
		dist = minf(dist, FOUNTAIN_FOOT_M - maxf(sz.x, sz.z) * 0.5)
		kit.ball(sz, p[5], Vector3(cos(ang) * dist, sz.y * 0.32, sin(ang) * dist), Vector3(0.0, rad_to_deg(ang), 6.0), 8)

	# Organic clustered sage moss: soft layered cushions on the basin floor and hugging the chipped notches
	var moss_blobs: Array[Array] = [
		# Inside the basin bottom (clustered patches, visible through the water)
		[Vector3(0.74, 0.24, 0.56), Vector3(0.56, 0.09, 0.44), MOSS_LOW],
		[Vector3(0.86, 0.26, 0.44), Vector3(0.36, 0.10, 0.30), MOSS_MID],
		[Vector3(0.66, 0.26, 0.68), Vector3(0.28, 0.08, 0.24), MOSS_TOP],
		[Vector3(-0.76, 0.24, -0.50), Vector3(0.52, 0.09, 0.44), MOSS_LOW],
		[Vector3(-0.62, 0.26, -0.68), Vector3(0.34, 0.10, 0.28), MOSS_MID],
		[Vector3(-0.26, 0.24, 0.94), Vector3(0.46, 0.08, 0.34), MOSS_MID],
		[Vector3(0.28, 0.24, -0.88), Vector3(0.40, 0.08, 0.30), MOSS_MID],
		# Creeping tightly inside & over the front-right chipped notch (layered low/mid/top)
		[Vector3(cos(0.65) * 1.46, 0.53, sin(0.65) * 1.46), Vector3(0.34, 0.08, 0.28), MOSS_LOW],
		[Vector3(cos(0.70) * 1.54, 0.49, sin(0.70) * 1.54), Vector3(0.24, 0.12, 0.20), MOSS_MID],
		[Vector3(cos(0.62) * 1.44, 0.56, sin(0.62) * 1.44), Vector3(0.20, 0.07, 0.16), MOSS_TOP],
		# Second chipped notch creep
		[Vector3(cos(2.75) * 1.46, 0.53, sin(2.75) * 1.46), Vector3(0.28, 0.08, 0.24), MOSS_LOW],
		[Vector3(cos(2.82) * 1.54, 0.47, sin(2.82) * 1.54), Vector3(0.20, 0.11, 0.18), MOSS_MID],
		# Damp base moss nestled into soil-stone crevice
		[Vector3(cos(4.10) * 1.61, 0.07, sin(4.10) * 1.61), Vector3(0.44, 0.12, 0.30), MOSS_LOW],
		[Vector3(cos(4.24) * 1.59, 0.11, sin(4.24) * 1.59), Vector3(0.28, 0.11, 0.22), MOSS_MID],
		[Vector3(cos(4.18) * 1.57, 0.14, sin(4.18) * 1.57), Vector3(0.18, 0.08, 0.16), MOSS_TOP],
		[Vector3(cos(1.15) * 1.60, 0.07, sin(1.15) * 1.60), Vector3(0.38, 0.11, 0.26), MOSS_LOW],
		[Vector3(cos(1.22) * 1.58, 0.10, sin(1.22) * 1.58), Vector3(0.22, 0.09, 0.18), MOSS_MID],
	]
	for m: Array in moss_blobs:
		var at: Vector3 = m[0]
		var room: float = FOUNTAIN_FOOT_M - maxf(m[1].x, m[1].z) * 0.5
		var reach: float = Vector2(at.x, at.z).length()
		if reach > room:
			at = Vector3(at.x * room / reach, at.y, at.z * room / reach)
		kit.ball(m[1], m[2], at, Vector3(4.0, 22.0, -3.0), 7)


static func _draw_fountain_brass(kit: RoundKit) -> void:
	# Decorative turned brass spout nozzle on top of the upper bowl
	var spout_line: Array[Vector2] = [
		Vector2(0.0, 1.42),
		Vector2(0.14, 1.42),
		Vector2(0.17, 1.49),
		Vector2(0.12, 1.57),
		Vector2(0.075, 1.65),
		Vector2(0.10, 1.70),
		Vector2(0.055, 1.75),
		Vector2(0.0, 1.75),
	]
	kit.lathe(spout_line, [BRASS_LOW, BRASS_MID, BRASS_HI, BRASS_MID, BRASS_HI, BRASS_HI, BRASS_MID], Vector3.ZERO, Vector3.ZERO, 12)
	for i: int in 4:
		var ang: float = TAU * i / 4.0 + PI * 0.25
		kit.ball(Vector3(0.075, 0.12, 0.075), BRASS_HI, Vector3(cos(ang) * 0.13, 1.50, sin(ang) * 0.13), Vector3.ZERO, 6)

	# Delicate brass collar ring around the middle column waist
	kit.ring(0.255, 0.028, BRASS_MID, Vector3(0.0, 0.87, 0.0), Vector3.ZERO, 16)


static func _draw_fountain_coins(kit: RoundKit) -> void:
	# Chunky gleaming gold & copper wishing coins on the basin bottom
	var coins: Array[Array] = [
		[Vector3(0.40, 0.238, 0.68), 0.082, COIN_GOLD, Vector3(4.0, 15.0, 0.0)],
		[Vector3(0.58, 0.238, 0.78), 0.068, COIN_COPPER, Vector3(-3.0, 40.0, 2.0)],
		[Vector3(-0.52, 0.238, 0.62), 0.078, COIN_GOLD, Vector3(2.0, 70.0, -3.0)],
		[Vector3(-0.36, 0.238, 0.84), 0.065, BRASS_HI, Vector3(0.0, 20.0, 4.0)],
		[Vector3(0.84, 0.238, -0.24), 0.076, COIN_GOLD, Vector3(-2.0, 50.0, 0.0)],
		[Vector3(0.70, 0.238, -0.46), 0.068, COIN_COPPER, Vector3(3.0, 10.0, -2.0)],
		[Vector3(-0.78, 0.238, 0.14), 0.072, COIN_GOLD, Vector3(0.0, 80.0, 2.0)],
		[Vector3(-0.18, 0.238, -0.82), 0.075, COIN_GOLD, Vector3(-4.0, 30.0, 0.0)],
		[Vector3(0.14, 0.238, 0.94), 0.066, COIN_COPPER, Vector3(2.0, 60.0, -2.0)],
		[Vector3(0.30, 1.075, 0.24), 0.056, COIN_GOLD, Vector3(0.0, 25.0, 0.0)],
		[Vector3(-0.24, 1.075, 0.20), 0.050, COIN_COPPER, Vector3(3.0, 10.0, 0.0)],
	]
	for c: Array in coins:
		kit.can(c[1] * 1.3, c[1] * 1.3, 0.03, c[2], c[0], c[3], 10, 0.0)


static func _draw_fountain_water(kit: RoundKit) -> void:
	var low_water: Array[Vector2] = [
		Vector2(0.0, 0.46),
		Vector2(0.45, 0.468),
		Vector2(0.88, 0.458),
		Vector2(1.22, 0.463),
		Vector2(1.34, 0.452),
		Vector2(1.34, 0.435),
	]
	kit.lathe(low_water, [WATER_FOAM, WATER_RIM, WATER_MID, WATER_MID, WATER_DEEP], Vector3.ZERO, Vector3.ZERO, 24)

	var top_water: Array[Vector2] = [
		Vector2(0.0, 1.175),
		Vector2(0.28, 1.182),
		Vector2(0.54, 1.172),
		Vector2(0.58, 1.158),
	]
	kit.lathe(top_water, [WATER_FOAM, WATER_RIM, WATER_MID], Vector3.ZERO, Vector3.ZERO, 16)


# ==============================================================================
# 2. BRONZE SPIDER
# ==============================================================================

static func build_spider(root: Node3D) -> Node3D:
	_node(root, "Plinth", "spider_plinth", "stone", _draw_spider_plinth)
	_node(root, "BrassPlate", "spider_plate", "brass", _draw_spider_plate)
	var bronze := Node3D.new()
	bronze.name = "Bronze"
	root.add_child(bronze)
	_node(bronze, "Tarantula", "spider_bronze", "bronze", _draw_spider_bronze)
	# Her feet are sculpted at local y = 0.0 so bronze.position.y = 0.57 puts them at exact 0.57 m.
	bronze.position.y = 0.57
	bronze.rotation.y = PI + 0.35
	return bronze


static func _draw_spider_plinth(kit: RoundKit) -> void:
	# Soft-edged two-tier sandstone & cream memorial plinth with architectural paver ribs.
	var base_line: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(2.58, 0.0),
		Vector2(2.60, 0.07),
		Vector2(2.54, 0.21),
		Vector2(2.44, 0.27),
		Vector2(2.30, 0.285),
		Vector2(2.04, 0.285),
		Vector2(1.98, 0.270),
		Vector2(1.92, 0.285),
		Vector2(1.44, 0.285),
		Vector2(1.37, 0.32),
		Vector2(1.34, 0.37),
		Vector2(1.27, 0.51),
		Vector2(1.21, 0.558),
		Vector2(1.13, 0.57),
		Vector2(0.0, 0.57),
	]
	var base_tints: Array[Color] = [
		STONE_DEEP, STONE_DEEP, STONE_LOW, STONE_MID, STONE_TOP,
		STONE_MID, STONE_LOW, STONE_LOW, STONE_MID, STONE_LOW,
		CREAM_LOW, CREAM_MID, CREAM_TOP, CREAM_TOP, CREAM_TOP,
	]
	kit.lathe(base_line, base_tints, Vector3.ZERO, Vector3.ZERO, 32)

	# 8 subtle carved stone radial border pavers around the wide terrace so it reads as hand-laid masonry
	for i: int in 8:
		var ang: float = TAU * i / 8.0 + PI / 8.0
		kit.frame = RoundKit.pose(Vector3(sin(ang) * 2.24, 0.288, cos(ang) * 2.24), Vector3(0.0, rad_to_deg(ang), 0.0))
		kit.square_box(Vector3(0.045, 0.012, 0.44), STONE_LOW)
	kit.frame = Transform3D.IDENTITY

	# 4 low sculpted stone corner curb blocks around the outer rim for silhouette interest
	for i: int in 4:
		var ang: float = TAU * i / 4.0 + PI * 0.25
		kit.frame = RoundKit.pose(Vector3(sin(ang) * 2.44, 0.24, cos(ang) * 2.44), Vector3(0.0, rad_to_deg(ang), 0.0))
		kit.box(Vector3(0.42, 0.16, 0.22), STONE_MID, Vector3.ZERO, Vector3.ZERO, 0.05, 0.04)
	kit.frame = Transform3D.IDENTITY

	# Sculpted stone mounting sill behind the front brass plate so it sits flush with zero gap
	kit.box(Vector3(0.98, 0.24, 0.18), CREAM_LOW, Vector3(0.0, 0.405, 1.21), Vector3(-20.0, 0.0, 0.0), 0.04, 0.025)

	# Grounded border pebbles + two tiny moss tufts tucked around the terrace edge
	for i: int in 10:
		var ang: float = TAU * i / 10.0 + 0.25
		var sz := Vector3(0.24 + 0.05 * sin(float(i)), 0.12 + 0.03 * cos(float(i)), 0.19)
		var dist: float = minf(2.62 + 0.03 * sin(float(i) * 2.1), SPIDER_FOOT_M * cos(PI / 24.0) - maxf(sz.x, sz.z) * 0.5)
		kit.ball(sz, PEBBLE_A if i % 2 == 0 else PEBBLE_B, Vector3(cos(ang) * dist, sz.y * 0.3, sin(ang) * dist), Vector3(0.0, rad_to_deg(ang), 5.0), 7)
	for m_ang: float in [1.9, 4.7]:
		kit.ball(Vector3(0.24, 0.10, 0.18), MOSS_LOW, Vector3(cos(m_ang) * 2.56, 0.05, sin(m_ang) * 2.56), Vector3.ZERO, 6)
		kit.ball(Vector3(0.16, 0.09, 0.13), MOSS_MID, Vector3(cos(m_ang + 0.05) * 2.58, 0.08, sin(m_ang + 0.05) * 2.58), Vector3.ZERO, 6)


static func _draw_spider_plate(kit: RoundKit) -> void:
	# Blank beveled brass plaque seated proudly on the front of the sculpted stone sill (zero gap!).
	kit.frame = RoundKit.pose(Vector3(0.0, 0.415, 1.315), Vector3(-20.0, 0.0, 0.0))
	kit.box(Vector3(0.90, 0.21, 0.07), BRASS_LOW, Vector3(0.0, 0.0, -0.015), Vector3.ZERO, 0.03, 0.012)
	kit.box(Vector3(0.82, 0.15, 0.03), BRASS_HI, Vector3(0.0, 0.0, 0.022), Vector3.ZERO, 0.018, 0.006)
	for sx: float in [-0.35, 0.35]:
		for sy: float in [-0.048, 0.048]:
			kit.ball(Vector3(0.026, 0.026, 0.022), BRASS_MID, Vector3(sx, sy, 0.038), Vector3.ZERO, 6)
	kit.frame = Transform3D.IDENTITY


static func _draw_spider_bronze(kit: RoundKit) -> void:
	# Friendly, chunky Curlyhair tarantula statue facing -Z (rotated PI + 0.35 by _bronze).
	# Local y = 0.0 is the sole of all 8 feet. Total foot-to-foot span = SPIDER_SPAN_M (1.75 m, checked by test).

	# 1) Plump, rounded fuzzy abdomen (back, +Z) with warm rubbed bronze shine on top
	_draw_tarantula_abdomen(kit)

	# 2) Narrow waist (pedicel) connecting abdomen to carapace
	kit.ball(Vector3(0.18, 0.14, 0.16), BRONZE_CREV, Vector3(0.0, 0.24, 0.04), Vector3.ZERO, 8)

	# 3) Rounded cephalothorax (carapace, -Z) with rubbed dome highlight
	var cara_line: Array[Vector2] = [
		Vector2(0.0, -0.14),
		Vector2(0.19, -0.12),
		Vector2(0.29, -0.04),
		Vector2(0.30, 0.05),
		Vector2(0.24, 0.14),
		Vector2(0.13, 0.18),
		Vector2(0.0, 0.19),
	]
	var cara_tints: Array[Color] = [
		BRONZE_CREV, BRONZE_LOW, BRONZE_MID, BRONZE_HI, BRONZE_HI, BRONZE_HI.lightened(0.10),
	]
	kit.frame = RoundKit.pose(Vector3(0.0, 0.28, -0.22), Vector3(6.0, 0.0, 0.0))
	kit.lathe(cara_line, cara_tints, Vector3.ZERO, Vector3.ZERO, 16)
	kit.ball(Vector3(0.38, 0.15, 0.42), BRONZE_HI, Vector3(0.0, 0.12, -0.02), Vector3.ZERO, 12)
	kit.frame = Transform3D.IDENTITY

	# 4) Friendly eye tubercle + small glossy bead eyes
	kit.ball(Vector3(0.18, 0.085, 0.11), BRONZE_MID, Vector3(0.0, 0.39, -0.45), Vector3(12.0, 0.0, 0.0), 10)
	var eyes: Array[Array] = [
		[Vector3(-0.040, 0.405, -0.502), 0.048],
		[Vector3(0.040, 0.405, -0.502), 0.048],
		[Vector3(-0.084, 0.390, -0.472), 0.032],
		[Vector3(0.084, 0.390, -0.472), 0.032],
		[Vector3(-0.026, 0.435, -0.470), 0.024],
		[Vector3(0.026, 0.435, -0.470), 0.024],
	]
	for e: Array in eyes:
		var pos: Vector3 = e[0]
		var r: float = e[1]
		kit.ball(Vector3.ONE * r, EYE_DARK, pos, Vector3.ZERO, 8)
		if r > 0.04:
			kit.ball(Vector3.ONE * 0.015, EYE_SHINE, pos + Vector3(0.009, 0.012, -0.018), Vector3.ZERO, 5)

	# 5) Cute rounded chelicerae (front jaws) tucked gently under the eyes
	for s: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.10, 0.13, 0.10), BRONZE_LOW, Vector3(s * 0.058, 0.25, -0.49), Vector3(16.0, 0.0, s * -8.0), 8)
		kit.ball(Vector3(0.065, 0.075, 0.065), BRONZE_CREV, Vector3(s * 0.050, 0.18, -0.50), Vector3.ZERO, 6)

	# 6) Two chunky curved pedipalps (feelers) in front
	for s: float in [-1.0, 1.0]:
		var palp_pts: Array[Vector3] = [
			Vector3(s * 0.14, 0.26, -0.44),
			Vector3(s * 0.24, 0.32, -0.58),
			Vector3(s * 0.27, 0.21, -0.71),
			Vector3(s * 0.23, 0.08, -0.77),
		]
		var palp_rad: Array[float] = [0.055, 0.058, 0.052, 0.060]
		var palp_col: Array[Color] = [BRONZE_LOW, BRONZE_HI, BRONZE_MID, BRONZE_HI]
		_draw_spider_limb(kit, palp_pts, palp_rad, palp_col, 8, false)

	# 7) Two cute tiny spinnerets peeking out the back of the abdomen
	for s: float in [-1.0, 1.0]:
		kit.tube([Vector3(s * 0.07, 0.24, 0.70), Vector3(s * 0.10, 0.27, 0.79)], 0.038, BRONZE_LOW, 6, 0.65)

	# 8) Eight jointed tarantula legs with thick rounded paws resting at exact y = 0.0
	var legs: Array[Array] = [
		[Vector3(0.22, 0.26, -0.34), Vector3(0.47, 0.45, -0.54), Vector3(0.64, 0.24, -0.68), Vector3(0.70, 0.055, -0.72)],
		[Vector3(0.25, 0.26, -0.22), Vector3(0.56, 0.48, -0.26), Vector3(0.76, 0.25, -0.28), Vector3(0.82, 0.055, -0.28)],
		[Vector3(0.24, 0.25, -0.10), Vector3(0.55, 0.47, 0.06), Vector3(0.75, 0.25, 0.16), Vector3(0.81, 0.055, 0.20)],
		[Vector3(0.20, 0.24, 0.00), Vector3(0.46, 0.44, 0.36), Vector3(0.62, 0.23, 0.58), Vector3(0.68, 0.055, 0.66)],
	]
	for s: float in [-1.0, 1.0]:
		for l_idx: int in legs.size():
			var pts_r: Array = legs[l_idx]
			var pts: Array[Vector3] = []
			for p: Vector3 in pts_r:
				pts.append(Vector3(p.x * s * SPIDER_LEG_FIT, p.y, p.z * SPIDER_LEG_FIT))
			var rads: Array[float] = [0.066, 0.070, 0.056, 0.060]
			var cols: Array[Color] = [BRONZE_CREV, BRONZE_HI, BRONZE_MID, BRONZE_LOW]
			_draw_spider_limb(kit, pts, rads, cols, 8, true)


static func _draw_tarantula_abdomen(kit: RoundKit) -> void:
	# Plump sculpted egg-shaped abdomen with gentle curly-hair ridges and warm rubbed bronze on top.
	const RINGS: int = 12
	const SIDES: int = 16
	var center := Vector3(0.0, 0.38, 0.39)
	var size := Vector3(0.60, 0.50, 0.72)
	var rows: Array[PackedVector3Array] = []
	var tints: Array[Color] = []
	for i: int in RINGS + 1:
		var t: float = float(i) / RINGS
		var phi: float = PI * t
		var r_ring: float = sin(phi)
		var y_unit: float = -cos(phi)
		var c: Color
		if t < 0.35:
			c = BRONZE_CREV.lerp(BRONZE_LOW, t / 0.35)
		elif t < 0.70:
			c = BRONZE_LOW.lerp(BRONZE_MID, (t - 0.35) / 0.35)
		else:
			c = BRONZE_MID.lerp(BRONZE_HI.lightened(0.14), (t - 0.70) / 0.30)
		tints.append(c)
		var row := PackedVector3Array()
		for j: int in SIDES:
			var ang: float = TAU * (j + 0.5) / SIDES
			var fuzz: float = 1.0 + 0.042 * sin(ang * 6.0 + float(i) * 0.9) * sin(phi)
			var back_swell: float = 1.0 + 0.08 * maxf(0.0, sin(ang)) * sin(phi)
			var px: float = cos(ang) * r_ring * size.x * 0.5 * fuzz
			var py: float = y_unit * size.y * 0.5 * fuzz
			var pz: float = sin(ang) * r_ring * size.z * 0.5 * fuzz * back_swell
			var p := Vector3(px, py, pz)
			p = p.rotated(Vector3.RIGHT, deg_to_rad(-10.0)) + center
			row.append(p)
		rows.append(row)
	kit.skin(rows, tints, true)


static func _draw_spider_limb(kit: RoundKit, knots: Array[Vector3], rads: Array[float], cols: Array[Color], sides: int, has_paw: bool) -> void:
	# Smooth jointed leg with natural cast-bronze patina (subtle crease shading, rubbed top highlights).
	var path: Array[Vector3] = []
	var radii: Array[float] = []
	var tints: Array[Color] = []
	for seg: int in knots.size() - 1:
		var a: Vector3 = knots[seg]
		var b: Vector3 = knots[seg + 1]
		var ra: float = rads[seg]
		var rb: float = rads[seg + 1]
		var ca: Color = cols[seg]
		var cb: Color = cols[seg + 1]
		for sub: int in 3:
			var f: float = float(sub) / 3.0
			path.append(a.lerp(b, f))
			var bulge: float = 1.0 + 0.14 * sin(f * PI) - (0.09 if sub == 0 and seg > 0 else 0.0)
			radii.append(lerpf(ra, rb, f) * bulge)
			var col: Color = ca.lerp(cb, f)
			if sub == 0 and seg > 0:
				col = col.darkened(0.22)
			tints.append(col)
	path.append(knots[-1])
	radii.append(rads[-1])
	tints.append(cols[-1])

	var rows: Array[PackedVector3Array] = []
	var side_v := Vector3.ZERO
	for i: int in path.size():
		var way: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if side_v == Vector3.ZERO:
			side_v = way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT)
		side_v = (side_v - way * side_v.dot(way)).normalized()
		var up_v: Vector3 = side_v.cross(way)
		var here: float = radii[i]
		var row := PackedVector3Array()
		var cap := PackedVector3Array()
		for j: int in sides:
			var bit: float = TAU * (j + 0.5) / sides
			var pt: Vector3 = path[i] + (side_v * cos(bit) + up_v * sin(bit)) * here
			if has_paw:
				pt.y = maxf(pt.y, 0.0)
			row.append(pt)
			cap.append(path[i])
		if i == 0:
			rows.append(cap)
		rows.append(row)
		if i == path.size() - 1:
			rows.append(cap)
	var skin_tints: Array[Color] = [tints[0]]
	skin_tints.append_array(tints)
	skin_tints.append(tints[-1])
	kit.skin(rows, skin_tints, true)

	if has_paw:
		var foot: Vector3 = knots[-1]
		var paw_line: Array[Vector2] = [
			Vector2(0.0, 0.0),
			Vector2(0.075, 0.0),
			Vector2(0.092, 0.028),
			Vector2(0.080, 0.074),
			Vector2(0.050, 0.098),
			Vector2(0.0, 0.105),
		]
		kit.lathe(paw_line, [BRONZE_CREV, BRONZE_LOW, BRONZE_MID, BRONZE_HI, BRONZE_HI], Vector3(foot.x, 0.0, foot.z), Vector3.ZERO, 8)
		kit.ball(Vector3(0.095, 0.085, 0.095), BRONZE_HI.lightened(0.10), knots[1] + Vector3(0.0, 0.015, 0.0), Vector3.ZERO, 7)


# ==============================================================================
# 3. MOON CLOCK
# ==============================================================================

static func build_clock(root: Node3D, arms_m: Dictionary[String, float]) -> Dictionary[String, Node3D]:
	_node(root, "ClockStone", "clock_stone", "stone", _draw_clock_stone)
	_node(root, "ClockBrass", "clock_brass", "brass", _draw_clock_brass)
	_node(root, "MarsGlobe", "clock_mars", "stone", _draw_clock_mars)
	var out: Dictionary[String, Node3D] = {}
	for moon: String in arms_m:
		var arm := Node3D.new()
		arm.name = moon.capitalize()
		arm.position.y = PHOBOS_ARM_Y if moon == Shuttle.PHOBOS else DEIMOS_ARM_Y
		root.add_child(arm)
		var reach: float = arms_m[moon]
		if moon == Shuttle.PHOBOS:
			_node(arm, "Arm", "clock_arm_phobos", "brass", _draw_phobos_arm.bind(reach))
			_node(arm, "Moon", "clock_moon_phobos", "stone", _draw_phobos_moon, Vector3(0.0, 0.25, reach))
		else:
			_node(arm, "Arm", "clock_arm_deimos", "brass", _draw_deimos_arm.bind(reach))
			_node(arm, "Moon", "clock_moon_deimos", "stone", _draw_deimos_moon, Vector3(0.0, 0.35, reach))
		out[moon] = arm
	return out


static func _draw_clock_stone(kit: RoundKit) -> void:
	# Grounded warm sandstone plinth foot with stepped bevel
	var foot_line: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(1.16, 0.0),
		Vector2(1.18, 0.06),
		Vector2(1.12, 0.20),
		Vector2(1.03, 0.28),
		Vector2(0.88, 0.32),
		Vector2(0.68, 0.35),
		Vector2(0.0, 0.35),
	]
	kit.lathe(foot_line, [STONE_DEEP, STONE_DEEP, STONE_LOW, STONE_MID, STONE_TOP, STONE_MID, STONE_LOW], Vector3.ZERO, Vector3.ZERO, 20)

	# 4 sculpted low stone buttress lugs on the base for architectural weight & silhouette
	for i: int in 4:
		var ang: float = TAU * i / 4.0 + PI * 0.25
		kit.frame = RoundKit.pose(Vector3(sin(ang) * 0.88, 0.24, cos(ang) * 0.88), Vector3(0.0, rad_to_deg(ang), 0.0))
		kit.square_box(Vector3(0.24, 0.16, 0.42), STONE_MID)
	kit.frame = Transform3D.IDENTITY

	# Grounded pebbles + a small moss tuft just outside the stone foot (whose flat faces are 1.146 m out),
	# and inside the drum under it: its flats are CLOCK_FOOT_M * cos(PI / 20) out.
	var flat: float = CLOCK_FOOT_M * cos(PI / 20.0)
	for i: int in 6:
		var ang: float = TAU * i / 6.0 + 0.5
		var sz := Vector3(0.16, 0.09, 0.13)
		var dist: float = flat - sz.x * 0.5
		kit.ball(sz, PEBBLE_A if i % 2 == 0 else PEBBLE_B, Vector3(cos(ang) * dist, sz.y * 0.3, sin(ang) * dist), Vector3(0.0, rad_to_deg(ang), 4.0), 6)
	kit.ball(Vector3(0.20, 0.09, 0.16), MOSS_LOW, Vector3(cos(2.3) * (flat - 0.10), 0.05, sin(2.3) * (flat - 0.10)), Vector3.ZERO, 6)
	kit.ball(Vector3(0.14, 0.08, 0.12), MOSS_MID, Vector3(cos(2.4) * (flat - 0.07), 0.08, sin(2.4) * (flat - 0.07)), Vector3.ZERO, 6)

	# Sundial-like carved parchment-stone tabletop (y = 1.32 to 1.50) with orbital track grooves
	var table_line: Array[Vector2] = [
		Vector2(0.0, 1.32),
		Vector2(0.54, 1.32),
		Vector2(0.88, 1.35),
		Vector2(1.12, 1.39),
		Vector2(1.18, 1.44),
		Vector2(1.16, 1.49),
		Vector2(1.06, 1.50),
		# Outer orbital groove (Deimos r = 0.92)
		Vector2(0.95, 1.495),
		Vector2(0.92, 1.476),
		Vector2(0.89, 1.495),
		# Inner orbital groove (Phobos r = 0.58)
		Vector2(0.61, 1.495),
		Vector2(0.58, 1.476),
		Vector2(0.55, 1.495),
		Vector2(0.28, 1.50),
		Vector2(0.0, 1.50),
	]
	var table_tints: Array[Color] = [
		STONE_DEEP, STONE_LOW, STONE_MID, STONE_LOW, STONE_MID,
		CREAM_MID, CREAM_TOP, STONE_LOW, STONE_DEEP, CREAM_TOP,
		STONE_LOW, STONE_DEEP, CREAM_TOP, CREAM_TOP,
	]
	kit.lathe(table_line, table_tints, Vector3.ZERO, Vector3.ZERO, 24)

	# Front (+Z) launch-window alignment pointer: sculpted plum-dark bar & rounded arrowhead
	kit.frame = RoundKit.pose(Vector3(0.0, 1.512, 0.70))
	kit.square_box(Vector3(0.10, 0.042, 0.74), MARK_PLUM)
	kit.frame = Transform3D.IDENTITY
	kit.ball(Vector3(0.18, 0.055, 0.22), MARK_DARK, Vector3(0.0, 1.518, 1.07), Vector3.ZERO, 8)


static func _draw_clock_brass(kit: RoundKit) -> void:
	# Richly turned brass pedestal column
	var col_line: Array[Vector2] = [
		Vector2(0.0, 0.34),
		Vector2(0.58, 0.34),
		Vector2(0.54, 0.42),
		Vector2(0.38, 0.48),
		Vector2(0.28, 0.54),
		Vector2(0.34, 0.62),
		Vector2(0.24, 0.74),
		Vector2(0.32, 0.88),
		Vector2(0.29, 0.98),
		Vector2(0.20, 1.08),
		Vector2(0.26, 1.16),
		Vector2(0.36, 1.24),
		Vector2(0.52, 1.33),
		Vector2(0.0, 1.33),
	]
	var col_tints: Array[Color] = [
		BRASS_LOW, BRASS_MID, BRASS_HI, BRASS_LOW, BRASS_HI,
		BRASS_MID, BRASS_LOW, BRASS_HI, BRASS_MID, BRASS_LOW,
		BRASS_HI, BRASS_MID, BRASS_LOW,
	]
	kit.lathe(col_line, col_tints, Vector3.ZERO, Vector3.ZERO, 16)

	# Beveled brass outer bezel rim around the sundial table
	kit.ring(1.16, 0.056, BRASS_MID, Vector3(0.0, 1.485, 0.0), Vector3.ZERO, 24, RoundKit.MATTE, 0.85)

	# 12 raised sundial rim tick marks (cardinals taller with rounded cap)
	for i: int in 12:
		var ang: float = TAU * i / 12.0
		var major: bool = i % 3 == 0
		var r_mark: float = 1.13
		kit.frame = RoundKit.pose(Vector3(sin(ang) * r_mark, 1.535, cos(ang) * r_mark), Vector3(0.0, rad_to_deg(ang), 0.0))
		if major:
			kit.square_box(Vector3(0.06, 0.055, 0.14), BRASS_HI)
			kit.ball(Vector3(0.075, 0.055, 0.075), BRASS_HI, Vector3(0.0, 0.025, 0.03), Vector3.ZERO, 6)
		else:
			kit.square_box(Vector3(0.036, 0.04, 0.095), BRASS_MID)
	kit.frame = Transform3D.IDENTITY

	# Central turned brass spindle & cradle supporting Mars
	var pin_line: Array[Vector2] = [
		Vector2(0.0, 1.49),
		Vector2(0.24, 1.49),
		Vector2(0.20, 1.54),
		Vector2(0.11, 1.58),
		Vector2(0.14, 1.63),
		Vector2(0.09, 1.68),
		Vector2(0.18, 1.73),
		Vector2(0.22, 1.78),
		Vector2(0.0, 1.78),
	]
	kit.lathe(pin_line, [BRASS_LOW, BRASS_MID, BRASS_HI, BRASS_LOW, BRASS_HI, BRASS_MID, BRASS_HI, BRASS_LOW], Vector3.ZERO, Vector3.ZERO, 14)


static func _draw_clock_mars(kit: RoundKit) -> void:
	# Rounded terracotta Mars globe with smooth painterly latitude gradient and sculpted concave craters!
	const RINGS: int = 14
	const SIDES: int = 18
	const RAD: float = 0.32
	var center := Vector3(0.0, 2.04, 0.0)
	var craters: Array[Array] = [
		[Vector3(0.45, 0.30, 0.84).normalized(), 0.30],
		[Vector3(-0.62, 0.22, 0.75).normalized(), 0.24],
		[Vector3(0.78, -0.15, -0.60).normalized(), 0.27],
		[Vector3(-0.35, 0.48, -0.80).normalized(), 0.22],
		[Vector3(0.12, -0.36, 0.92).normalized(), 0.20],
		[Vector3(-0.85, -0.08, -0.52).normalized(), 0.25],
	]
	var rows: Array[PackedVector3Array] = []
	var tints: Array[Color] = []
	for i: int in RINGS + 1:
		var t: float = float(i) / RINGS
		var phi: float = PI * t
		var r_ring: float = sin(phi)
		var y_u: float = -cos(phi)
		# Smooth warm gradient (no harsh horizontal bands!) with soft polar ice cap at very top
		var col: Color
		if t < 0.45:
			col = MARS_LOW.lerp(MARS_MID, t / 0.45)
		elif t < 0.86:
			col = MARS_MID.lerp(MARS_HI, (t - 0.45) / 0.41)
		else:
			col = MARS_HI.lerp(MARS_CAP, (t - 0.86) / 0.14)
		tints.append(col)
		var row := PackedVector3Array()
		for j: int in SIDES:
			var ang: float = TAU * (j + 0.5) / SIDES
			var dir := Vector3(cos(ang) * r_ring, y_u, sin(ang) * r_ring)
			var disp: float = 0.0
			for cr: Array in craters:
				var c_dir: Vector3 = cr[0]
				var c_ang: float = cr[1]
				var dist: float = acos(clampf(dir.dot(c_dir), -1.0, 1.0))
				if dist < c_ang:
					var u: float = dist / c_ang
					if u < 0.72:
						disp -= 0.025 * cos(u / 0.72 * PI * 0.5)
					else:
						disp += 0.013 * sin((u - 0.72) / 0.28 * PI)
			row.append(center + dir * (RAD + disp))
		rows.append(row)
	kit.skin(rows, tints, true)

	# Subtle darker crater-floor shadows recessed gently into the biggest 4 craters
	for idx: int in 4:
		var dir: Vector3 = craters[idx][0]
		var cr_r: float = float(craters[idx][1]) * RAD * 0.60
		kit.frame = Transform3D(_align_up(dir), center + dir * (RAD - 0.016))
		kit.can(cr_r, cr_r * 0.85, 0.010, MARS_LOW, Vector3.ZERO, Vector3.ZERO, 8, 0.004)
	kit.frame = Transform3D.IDENTITY


## Where each clock arm sits on the spindle. Phobos is the upper one: its tube runs at least 2 cm
## clear of Deimos's (checked by test) at any bearing, as do the two hubs.
const PHOBOS_ARM_Y: float = 1.62
const DEIMOS_ARM_Y: float = 1.50
const PHOBOS_TUBE_M: float = 0.030
const DEIMOS_TUBE_M: float = 0.028
## Each arm's hub on the spindle: a drum of this radius and height, its foot this far above the arm's origin.
const PHOBOS_HUB_R: float = 0.14
const PHOBOS_HUB_H: float = 0.055
const PHOBOS_HUB_FOOT: float = 0.0
const DEIMOS_HUB_R: float = 0.19
const DEIMOS_HUB_H: float = 0.05
const DEIMOS_HUB_FOOT: float = 0.0


## The middle line of each arm's tube, in the arm's own frame (+Z along the arm, y up).
static func phobos_arm_path(reach: float) -> Array[Vector3]:
	var knots: Array[Vector3] = [
		Vector3(0.0, 0.06, 0.12),
		Vector3(0.0, 0.065, reach * 0.42),
		Vector3(0.0, 0.08, reach * 0.80),
		Vector3(0.0, 0.15, reach),
	]
	return RoundKit.curve(knots, 4)


static func deimos_arm_path(reach: float) -> Array[Vector3]:
	var knots: Array[Vector3] = [
		Vector3(0.0, 0.065, 0.15),
		Vector3(0.0, 0.07, reach * 0.38),
		Vector3(0.0, 0.095, reach * 0.76),
		Vector3(0.0, 0.25, reach),
	]
	return RoundKit.curve(knots, 5)


static func _draw_phobos_arm(kit: RoundKit, reach: float) -> void:
	kit.can(PHOBOS_HUB_R, PHOBOS_HUB_R, PHOBOS_HUB_H, BRASS_MID, Vector3(0.0, PHOBOS_HUB_FOOT, 0.0), Vector3.ZERO, 12, 0.01)
	kit.tube(phobos_arm_path(reach), PHOBOS_TUBE_M, BRASS_HI, 8, 0.72)
	kit.can(0.058, 0.080, 0.042, BRASS_MID, Vector3(0.0, 0.135, reach), Vector3.ZERO, 10, 0.008)


static func _draw_deimos_arm(kit: RoundKit, reach: float) -> void:
	kit.can(DEIMOS_HUB_R, DEIMOS_HUB_R, DEIMOS_HUB_H, BRASS_LOW, Vector3(0.0, DEIMOS_HUB_FOOT, 0.0), Vector3.ZERO, 12, 0.01)
	kit.tube(deimos_arm_path(reach), DEIMOS_TUBE_M, BRASS_MID, 8, 0.70)
	kit.can(0.048, 0.068, 0.038, BRASS_HI, Vector3(0.0, 0.235, reach), Vector3.ZERO, 10, 0.008)


static func _draw_phobos_moon(kit: RoundKit) -> void:
	# Phobos: larger, chunky, lopsided potato-shaped warm stony-brown moon with a big Stickney crater.
	const RINGS: int = 8
	const SIDES: int = 12
	var stickney := Vector3(0.55, 0.25, 0.80).normalized()
	var rows: Array[PackedVector3Array] = []
	var tints: Array[Color] = []
	for i: int in RINGS + 1:
		var t: float = float(i) / RINGS
		var phi: float = PI * t
		var r_ring: float = sin(phi)
		var y_u: float = -cos(phi)
		tints.append(PHOBOS_LOW.lerp(PHOBOS_HI, t))
		var row := PackedVector3Array()
		for j: int in SIDES:
			var ang: float = TAU * (j + 0.5) / SIDES
			var dir := Vector3(cos(ang) * r_ring, y_u, sin(ang) * r_ring)
			var lump: float = 1.0 + 0.15 * sin(ang * 2.0 + 0.5) * sin(phi) + 0.08 * cos(ang * 3.0 - phi)
			var d_cr: float = acos(clampf(dir.dot(stickney), -1.0, 1.0))
			if d_cr < 0.52:
				lump -= 0.18 * cos(d_cr / 0.52 * PI * 0.5)
			row.append(Vector3(dir.x * 0.155 * lump, dir.y * 0.120 * lump, dir.z * 0.130 * lump))
		rows.append(row)
	kit.skin(rows, tints, true)


static func _draw_deimos_moon(kit: RoundKit) -> void:
	# Deimos: smaller, smoother, paler dusty-cream pebble moon with a gentle dimple.
	const RINGS: int = 8
	const SIDES: int = 12
	var rows: Array[PackedVector3Array] = []
	var tints: Array[Color] = []
	for i: int in RINGS + 1:
		var t: float = float(i) / RINGS
		var phi: float = PI * t
		var r_ring: float = sin(phi)
		var y_u: float = -cos(phi)
		tints.append(DEIMOS_LOW.lerp(DEIMOS_HI, t))
		var row := PackedVector3Array()
		for j: int in SIDES:
			var ang: float = TAU * (j + 0.5) / SIDES
			var lump: float = 1.0 + 0.07 * sin(ang * 2.0 - 0.3) * sin(phi)
			row.append(Vector3(cos(ang) * r_ring * 0.100 * lump, y_u * 0.092 * lump, sin(ang) * r_ring * 0.108 * lump))
		rows.append(row)
	kit.skin(rows, tints, true)


static func _align_up(dir: Vector3) -> Basis:
	var up: Vector3 = dir.normalized()
	var ref: Vector3 = Vector3.RIGHT if absf(up.y) > 0.9 else Vector3.UP
	var x_axis: Vector3 = ref.cross(up).normalized()
	var z_axis: Vector3 = x_axis.cross(up).normalized()
	return Basis(x_axis, up, z_axis)
