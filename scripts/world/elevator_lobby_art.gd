class_name ElevatorLobbyArt
extends RefCounted
## Hand-made hotel lobby art for the Slowest Elevator on Mars (slice 846).
## Built with RoundKit in warm Mars hotel tones (walnut, brass, wine, cream, sage, terracotta).
## Still lobby architecture and right-wall props share ONE LobbyArt mesh to stay well under
## the whole-scene surface budget (<= 161 surfaces, <= 92,100 triangles).

const WALNUT := Color("#6d432f")
const WALNUT_DARK := Color("#4f2f22")
const WOOD := Color("#a9693f")
const WOOD_LIGHT := Color("#c48454")
const BRASS := Color("#dba74e")
const BRASS_DARK := Color("#a87b32")
const BRASS_LIGHT := Color("#f0c874")
const WINE := Color("#8a2f40")
const WINE_DARK := Color("#5e2032")
const CREAM := Color("#f4e4c1")
const CREAM_SHADE := Color("#dfd0aa")
const STRIPE := Color("#e7d6ad")
const INK := Color("#3a2a33")
const STEEL := Color("#8d9da2")
const STEEL_DARK := Color("#5c686e")
const CABLE := Color("#4d555c")
const SAGE := Color("#587e55")
const SAGE_LIGHT := Color("#749c69")
const SAGE_DARK := Color("#3f5e3e")
const TERRA := Color("#b86144")
const TERRA_DARK := Color("#8a442f")
const SOIL := Color("#563b2a")
const LAMP_GLOW := Color("#ffe9a8")
const SKY_DUSK := Color("#5c5a74")

const LYING_X := Vector3(90.0, 0.0, 0.0)
const LYING_Z := Vector3(0.0, 0.0, -90.0)
const TURN_Y := Vector3(0.0, 90.0, 0.0)


# ==============================================================================
# 1. COMBINED STILL LOBBY ART (Gate surround + dial, walls/lamps/pictures,
#    and right-wall hotel props — 1 MeshInstance3D, <= 3 surfaces total)
# ==============================================================================

static func build_lobby_art(parent: Node3D) -> void:
	RoundKit.node(parent, "LobbyArt", "el_lobby_art", func(kit: RoundKit) -> void:
		_add_gate_surround(kit)
		_add_wall_dressing(kit)
		_add_potted_fern(kit, Vector3(8.68, 0.0, -1.65))
		_add_umbrella_stand(kit, Vector3(8.68, 0.0, 1.35))
		_add_boot_scraper(kit, Vector3(8.68, 0.0, 2.75)))


static func _add_gate_surround(kit: RoundKit) -> void:
	# Far wall face is z = -4.0; car shell sits at z ~ -3.82 (x: -3.24..+3.24).
	# Lattice gate occupies x: -1.60..+1.60, y: 0..2.36. Bell sits at x = +2.25, y = 2.08.
	# Surround stands proud to z = -3.68 (within 0.32m of far wall) and reaches back to -4.0
	# so it looks finished both with the plum car shell and when the car is away.
	var z_mid: float = -3.84
	# Inner panelled timber uprights flanking the lattice gate (x = +/-1.78, clear of bell at +2.25).
	for side: float in [-1.0, 1.0]:
		var px: float = side * 1.78
		# Plinth foot + main upright post + recessed inner panel + capital block.
		kit.box(Vector3(0.32, 0.26, 0.34), WALNUT_DARK, Vector3(px, 0.13, z_mid), Vector3.ZERO, 0.0, 0.0)
		kit.box(Vector3(0.26, 2.38, 0.32), WALNUT, Vector3(px, 1.28, z_mid), Vector3.ZERO, 0.03, 0.016)
		kit.box(Vector3(0.14, 1.88, 0.04), WOOD, Vector3(px, 1.28, -3.665), Vector3.ZERO, 0.0, 0.0)
		kit.box(Vector3(0.32, 0.14, 0.35), WALNUT_DARK, Vector3(px, 2.42, z_mid + 0.01), Vector3.ZERO, 0.0, 0.0)
		# Slim brass flute strip down the front of each inner pilaster.
		kit.box(Vector3(0.036, 1.78, 0.02), BRASS, Vector3(px, 1.28, -3.64), Vector3.ZERO, 0.0, 0.0, RoundKit.GLASS)
		# Outer corner pilasters framing the car bay at x = +/-3.18.
		var ox: float = side * 3.18
		kit.box(Vector3(0.24, 0.24, 0.30), WALNUT_DARK, Vector3(ox, 0.12, -3.85), Vector3.ZERO, 0.0, 0.0)
		kit.box(Vector3(0.18, 2.48, 0.26), WALNUT, Vector3(ox, 1.32, -3.86), Vector3.ZERO, 0.0, 0.0)
		kit.ball(Vector3(0.16, 0.16, 0.16), BRASS, Vector3(ox, 2.60, -3.82), Vector3.ZERO, 5, RoundKit.GLASS)
		# Lower dado rail bridging inner and outer pilasters at y = 0.90 (well below the bell).
		var bx: float = side * 2.48
		kit.box(Vector3(1.16, 0.09, 0.12), WOOD, Vector3(bx, 0.88, -3.76), Vector3.ZERO, 0.0, 0.0)
		kit.box(Vector3(1.14, 0.028, 0.14), BRASS, Vector3(bx, 0.94, -3.75), Vector3.ZERO, 0.0, 0.0, RoundKit.GLASS)

	# Chunky rounded hotel lintel & stepped cornice above the gate.
	kit.box(Vector3(3.96, 0.24, 0.36), WALNUT, Vector3(0.0, 2.58, z_mid + 0.01), Vector3.ZERO, 0.04, 0.018)
	kit.box(Vector3(4.12, 0.09, 0.40), WALNUT_DARK, Vector3(0.0, 2.72, z_mid + 0.02), Vector3.ZERO, 0.0, 0.0)
	kit.box(Vector3(3.90, 0.035, 0.04), BRASS, Vector3(0.0, 2.50, -3.65), Vector3.ZERO, 0.0, 0.0, RoundKit.GLASS)
	kit.box(Vector3(4.06, 0.032, 0.04), BRASS, Vector3(0.0, 2.68, -3.63), Vector3.ZERO, 0.0, 0.0, RoundKit.GLASS)

	# Half-round brass-and-cream floor dial centered over the lintel (no numbers — brass dots only).
	var dial_c := Vector3(0.0, 2.74, -3.74)
	var dial_r: float = 0.54
	var arc_pts: Array[Vector3] = []
	for i: int in 13:
		var a: float = PI * float(i) / 12.0
		arc_pts.append(dial_c + Vector3(-cos(a) * dial_r, sin(a) * dial_r, 0.02))
	kit.tube(arc_pts, 0.055, BRASS, 5, 1.0, RoundKit.GLASS)
	# True half-round cream dial face (6 chord slices tucked inside the brass arch — nothing below lintel).
	var face_r: float = dial_r - 0.015
	const SLICES: int = 6
	var sh: float = (face_r - 0.01) / float(SLICES)
	for s: int in SLICES:
		var ym: float = (float(s) + 0.5) * sh
		var half_w: float = sqrt(maxf(0.008, face_r * face_r - ym * ym))
		kit.box(Vector3(half_w * 2.0, sh + 0.006, 0.042), CREAM, dial_c + Vector3(0.0, ym + 0.015, -0.006), Vector3.ZERO, 0.0, 0.0)
	# Base brass sill bar + apex finial button of the half-round dial.
	kit.box(Vector3(1.20, 0.075, 0.115), BRASS_DARK, dial_c + Vector3(0.0, 0.015, 0.02), Vector3.ZERO, 0.0, 0.0, RoundKit.GLASS)
	kit.ball(Vector3(0.09, 0.09, 0.07), BRASS_LIGHT, dial_c + Vector3(0.0, dial_r + 0.05, 0.02), Vector3.ZERO, 4, RoundKit.GLASS)
	# 7 small brass floor dots along the arc (no numbers).
	for i: int in 7:
		var a: float = deg_to_rad(18.0 + float(i) * 24.0)
		var dot_at := dial_c + Vector3(-cos(a) * 0.39, sin(a) * 0.39 + 0.03, 0.032)
		kit.ball(Vector3(0.044, 0.044, 0.026), BRASS_DARK, dot_at, Vector3.ZERO, 4, RoundKit.GLASS)
	# Wine-red pointer needle pivoting cleanly from the central turned brass boss toward dot 1.
	var needle_a: float = deg_to_rad(42.0)
	var needle_len: float = 0.34
	var boss_c := dial_c + Vector3(0.0, 0.045, 0.044)
	var needle_mid := boss_c + Vector3(-cos(needle_a) * needle_len * 0.5, sin(needle_a) * needle_len * 0.5, 0.0)
	kit.box(Vector3(0.032, needle_len, 0.016), WINE_DARK, needle_mid, Vector3(0.0, 0.0, 48.0), 0.0, 0.0)
	kit.ball(Vector3(0.11, 0.11, 0.065), BRASS, boss_c + Vector3(0.0, 0.0, 0.006), Vector3.ZERO, 5, RoundKit.GLASS)


static func _add_wall_dressing(kit: RoundKit) -> void:
	# 1. Warm walnut picture rail along upper cream walls (y = 2.42, clear of wainscoting at 0.90).
	# Far wall left half (-8.98..-3.30) and right half (+3.30..+8.98), z = -3.97.
	kit.box(Vector3(5.66, 0.065, 0.055), WALNUT, Vector3(-6.14, 2.42, -3.97), Vector3.ZERO, 0.0, 0.0)
	kit.box(Vector3(5.66, 0.065, 0.055), WALNUT, Vector3(6.14, 2.42, -3.97), Vector3.ZERO, 0.0, 0.0)
	# Left side wall (-3.98..+3.98), x = -8.97.
	kit.box(Vector3(0.055, 0.065, 7.94), WALNUT, Vector3(-8.97, 2.42, 0.0), Vector3.ZERO, 0.0, 0.0)

	# 2. Subtle soft vertical wallpaper stripes (0.006m proud of wall, y = 0.96..2.38, zero coplanar overlap).
	for sx: float in [-8.4, -7.2, -6.0, -4.8, -3.6, 3.6, 4.8, 6.0, 7.2, 8.4]:
		kit.box(Vector3(0.32, 1.40, 0.012), STRIPE, Vector3(sx, 1.67, -3.994), Vector3.ZERO, 0.0, 0.0)
	for sz: float in [-3.2, -1.8, -0.4, 1.0, 2.4]:
		kit.box(Vector3(0.012, 1.40, 0.32), STRIPE, Vector3(-8.994, 1.67, sz), Vector3.ZERO, 0.0, 0.0)

	# 3. Two shaded brass hotel wall lamps (glowing colour only — no Light3D!).
	for lx: float in [-5.85, 6.0]:
		var lat := Vector3(lx, 1.96, -3.96)
		kit.can(0.085, 0.085, 0.04, BRASS_DARK, lat, LYING_X, 10, 0.008, RoundKit.GLASS)
		kit.tube([
			lat + Vector3(0.0, 0.0, 0.02),
			lat + Vector3(0.0, -0.06, 0.14),
			lat + Vector3(0.0, 0.02, 0.21),
		], 0.018, BRASS, 5, 1.0, RoundKit.GLASS)
		# Flared warm-glowing fabric/glass shade + brass finial rim.
		kit.can(0.135, 0.075, 0.18, LAMP_GLOW, lat + Vector3(0.0, 0.04, 0.21), Vector3.ZERO, 12, 0.01, RoundKit.GLOW)
		kit.ring(0.135, 0.014, BRASS, lat + Vector3(0.0, 0.04, 0.21), Vector3.ZERO, 12, RoundKit.GLASS)

	# 4. Three small framed pictures without words (2 on bare right wall, 1 on left side wall).
	# Picture A: Mars mesa & sunset on right wall between Port and Buckets (x = 4.95, y = 1.84).
	_add_framed_picture(kit, Vector3(4.95, 1.84, -3.96), false, 0)
	# Picture B: Warm diamond tapestry motif between Buckets and Tubes (x = 6.95, y = 1.84).
	_add_framed_picture(kit, Vector3(6.95, 1.84, -3.96), false, 1)
	# Picture C: Mars ridge motif on left side wall above weight rack (x = -8.96, z = -2.65, y = 1.86).
	_add_framed_picture(kit, Vector3(-8.96, 1.86, -2.65), true, 2)


static func _add_framed_picture(kit: RoundKit, at: Vector3, on_left_wall: bool, motif: int) -> void:
	# Compact hotel picture frame (0.56 x 0.44m), zero words, lifted cleanly off wall.
	var rot: Vector3 = TURN_Y if on_left_wall else Vector3.ZERO
	var n: Vector3 = Vector3(1.0, 0.0, 0.0) if on_left_wall else Vector3(0.0, 0.0, 1.0)
	var r: Vector3 = Vector3(0.0, 0.0, -1.0) if on_left_wall else Vector3(1.0, 0.0, 0.0)
	# Walnut outer frame + slim brass inner fillet + cream canvas backing.
	kit.box(Vector3(0.58, 0.46, 0.036), WALNUT_DARK, at + n * 0.018, rot, 0.012, 0.008)
	kit.box(Vector3(0.50, 0.38, 0.016), BRASS, at + n * 0.032, rot, 0.0, 0.0, RoundKit.GLASS)
	var bg: Color = CREAM if motif != 2 else TERRA.lightened(0.28)
	kit.box(Vector3(0.44, 0.32, 0.012), bg, at + n * 0.042, rot, 0.0, 0.0)
	# Simple wordless graphic motif inside the canvas (lifted +0.008m off canvas).
	if motif == 0:
		# Warm Mars canyon mesa silhouette with rising sun & sage ridge (no flag look).
		kit.box(Vector3(0.42, 0.08, 0.01), TERRA, at + n * 0.050 + Vector3(0.0, -0.10, 0.0), rot, 0.0, 0.0)
		kit.box(Vector3(0.20, 0.12, 0.01), TERRA_DARK, at + n * 0.053 - r * 0.09 + Vector3(0.0, -0.04, 0.0), rot, 0.0, 0.0)
		kit.box(Vector3(0.14, 0.07, 0.01), SAGE, at + n * 0.055 + r * 0.11 + Vector3(0.0, -0.06, 0.0), rot, 0.0, 0.0)
		kit.ball(Vector3(0.085, 0.085, 0.016), BRASS_LIGHT, at + n * 0.054 + r * 0.09 + Vector3(0.0, 0.065, 0.0), Vector3.ZERO, 6)
	elif motif == 1:
		kit.box(Vector3(0.18, 0.18, 0.01), WINE, at + n * 0.050, rot + Vector3(0.0, 0.0, 45.0), 0.0, 0.0)
		kit.box(Vector3(0.09, 0.09, 0.01), BRASS, at + n * 0.056, rot + Vector3(0.0, 0.0, 45.0), 0.0, 0.0)
	else:
		kit.box(Vector3(0.42, 0.12, 0.01), TERRA_DARK, at + n * 0.050 + Vector3(0.0, -0.08, 0.0), rot, 0.0, 0.0)
		kit.box(Vector3(0.22, 0.10, 0.01), SAGE, at + n * 0.054 - r * 0.08 + Vector3(0.0, -0.04, 0.0), rot, 0.0, 0.0)


static func _add_potted_fern(kit: RoundKit, at: Vector3) -> void:
	# <= 900 tris. Lush hotel fern in a terracotta urn against the right rim (x = 8.68, <= 0.32m from wall).
	kit.can(0.25, 0.27, 0.045, TERRA_DARK, at, Vector3.ZERO, 10, 0.008)
	var pot_line: Array[Vector2] = [
		Vector2(0.0, 0.03), Vector2(0.19, 0.03), Vector2(0.26, 0.34),
		Vector2(0.30, 0.38), Vector2(0.30, 0.44), Vector2(0.26, 0.45),
		Vector2(0.22, 0.40), Vector2(0.0, 0.40),
	]
	kit.lathe(pot_line, [TERRA_DARK, TERRA_DARK, TERRA, BRASS, TERRA.lightened(0.08), TERRA, TERRA_DARK, SOIL], at, Vector3.ZERO, 10)
	kit.ball(Vector3(0.42, 0.09, 0.42), SOIL, at + Vector3(0.0, 0.41, 0.0), Vector3.ZERO, 5)
	# 12 lush arching fern fronds at two heights fanning softly outward.
	for k: int in 12:
		var yaw: float = 12.0 + float(k) * 30.0
		var rad: float = deg_to_rad(yaw)
		var hi: bool = k % 2 == 0
		var h: float = 0.42 if hi else 0.22
		var reach: float = 0.16 if hi else 0.20
		var p_base := at + Vector3(cos(rad) * 0.06, 0.43, -sin(rad) * 0.06)
		var p_tip := at + Vector3(cos(rad) * reach, 0.43 + h, -sin(rad) * reach)
		kit.rod(p_base, p_tip, 0.012, SAGE_DARK, 4)
		var col: Color = SAGE_LIGHT if k % 3 == 0 else (SAGE if k % 3 == 1 else SAGE_DARK)
		kit.leaf(0.38 if hi else 0.32, 0.14, col, p_tip, Vector3(0.0, yaw, -22.0 if hi else -42.0))


static func _add_umbrella_stand(kit: RoundKit, at: Vector3) -> void:
	# <= 900 tris. Turned brass-and-walnut hotel umbrella stand with 3 rolled umbrellas & J-handles.
	var stand_line: Array[Vector2] = [
		Vector2(0.0, 0.0), Vector2(0.25, 0.0), Vector2(0.24, 0.07),
		Vector2(0.20, 0.14), Vector2(0.21, 0.54), Vector2(0.25, 0.60),
		Vector2(0.24, 0.65), Vector2(0.20, 0.65), Vector2(0.18, 0.54), Vector2(0.0, 0.14),
	]
	kit.lathe(stand_line, [WALNUT_DARK, WALNUT_DARK, BRASS_DARK, WALNUT, WINE_DARK, BRASS, BRASS_LIGHT, BRASS_DARK, WALNUT_DARK, INK], at, Vector3.ZERO, 12)
	kit.ring(0.23, 0.020, BRASS, at + Vector3(0.0, 0.63, 0.0), Vector3.ZERO, 10, RoundKit.GLASS)
	# Three tucked rolled umbrellas leaning gently outward with curved wooden/brass handles.
	var specs: Array = [
		[Vector3(-0.07, 0.0, 0.05), Vector3(-0.14, 0.88, 0.11), WINE, WALNUT],
		[Vector3(0.06, 0.0, -0.06), Vector3(0.10, 0.80, -0.13), SAGE, WOOD],
		[Vector3(0.05, 0.0, 0.07), Vector3(0.09, 0.94, 0.13), CREAM_SHADE, BRASS],
	]
	for sp: Array in specs:
		var b: Vector3 = at + (sp[0] as Vector3) + Vector3(0.0, 0.16, 0.0)
		var t: Vector3 = at + (sp[1] as Vector3)
		kit.rod(b, t, 0.038, sp[2], 6)
		kit.rod(t, t + Vector3(0.0, 0.13, 0.0), 0.015, sp[3], 5)
		kit.ring(0.048, 0.015, sp[3], t + Vector3(0.036, 0.13, 0.0), Vector3.ZERO, 6)


static func _add_boot_scraper(kit: RoundKit, at: Vector3) -> void:
	# <= 900 tris. Classic cast-iron & brass hotel boot scraper on a bordered coir mat pad with side brushes.
	# Bordered coir scraper mat pad (0.42 x 0.64m, strictly within 0.4m of the right rim).
	kit.box(Vector3(0.44, 0.022, 0.66), WALNUT_DARK, at + Vector3(0.0, 0.011, 0.0), Vector3.ZERO, 0.0, 0.0)
	kit.box(Vector3(0.38, 0.028, 0.58), WOOD_LIGHT, at + Vector3(0.0, 0.016, 0.0), Vector3.ZERO, 0.012, 0.006)
	kit.box(Vector3(0.34, 0.052, 0.48), STEEL_DARK, at + Vector3(0.0, 0.044, 0.0), Vector3.ZERO, 0.016, 0.01)
	for sz: float in [-0.19, 0.19]:
		kit.rod(at + Vector3(0.0, 0.06, sz), at + Vector3(0.0, 0.34, sz), 0.026, INK, 6)
		kit.ball(Vector3.ONE * 0.072, BRASS, at + Vector3(0.0, 0.36, sz), Vector3.ZERO, 6, RoundKit.GLASS)
	# Horizontal iron scraper blade + twin side bristle brush blocks.
	kit.box(Vector3(0.028, 0.085, 0.38), STEEL, at + Vector3(0.0, 0.16, 0.0), Vector3.ZERO, 0.0, 0.0)
	for sx: float in [-0.12, 0.12]:
		kit.box(Vector3(0.065, 0.070, 0.36), WOOD, at + Vector3(sx, 0.095, 0.0), Vector3.ZERO, 0.01, 0.005)


# ==============================================================================
# 2. CABLE DRUM HOUSE (<= 2,500 tris; keeps 1.8 x 0.8m footprint, 1.5m height)
# ==============================================================================

static func build_drum_house(parent: Node3D) -> void:
	RoundKit.node(parent, "DrumArt", "el_drum_house", func(kit: RoundKit) -> void:
		# Low chamfered timber base with 4 chunky feet, brass corner caps & dark trim plate (1.8 x 0.8m).
		for fx: float in [-0.76, 0.76]:
			for fz: float in [0.12, 0.68]:
				kit.can(0.085, 0.095, 0.10, WALNUT_DARK, Vector3(fx, 0.0, fz), Vector3.ZERO, 6, 0.0)
				kit.box(Vector3(0.08, 0.16, 0.08), BRASS_DARK, Vector3(fx * 1.12, 0.20, fz + (0.07 if fz > 0.4 else -0.07)), Vector3.ZERO, 0.0, 0.0, RoundKit.GLASS)
		kit.box(Vector3(1.78, 0.22, 0.78), WOOD, Vector3(0.0, 0.20, 0.40), Vector3.ZERO, 0.035, 0.018)
		kit.box(Vector3(1.66, 0.04, 0.68), WALNUT_DARK, Vector3(0.0, 0.32, 0.40), Vector3.ZERO, 0.0, 0.0)
		# Heavy cast-iron A-frame axle pedestals at x = +/-0.74 with brass bearing caps.
		for side: float in [-1.0, 1.0]:
			var sx: float = side * 0.74
			kit.box(Vector3(0.11, 0.60, 0.38), STEEL_DARK, Vector3(sx, 0.59, 0.44), Vector3.ZERO, 0.0, 0.0)
			kit.can(0.14, 0.14, 0.16, BRASS_DARK, Vector3(sx, 0.88, 0.44), LYING_Z, 8, 0.0, RoundKit.GLASS)
			kit.ball(Vector3(0.08, 0.08, 0.08), BRASS_LIGHT, Vector3(sx + side * 0.07, 0.88, 0.44), Vector3.ZERO, 4, RoundKit.GLASS)
		# Ribbed cable drum wound with real steel cable grooves (lathe along Y, laid on Z).
		var drum_line: Array[Vector2] = [Vector2(0.0, -0.62)]
		const GROOVES: int = 8
		for g: int in GROOVES:
			var y0: float = -0.60 + 1.20 * float(g) / float(GROOVES)
			var ym: float = y0 + 0.60 / float(GROOVES)
			drum_line.append(Vector2(0.49, y0))
			drum_line.append(Vector2(0.545, ym))
		drum_line.append(Vector2(0.49, 0.60))
		drum_line.append(Vector2(0.0, 0.62))
		var drum_cols: Array[Color] = [STEEL_DARK]
		for g: int in GROOVES:
			drum_cols.append(CABLE)
			drum_cols.append(STEEL)
		drum_cols.append(CABLE)
		drum_cols.append(STEEL_DARK)
		kit.lathe(drum_line, drum_cols, Vector3(0.0, 0.88, 0.44), LYING_Z, 12)
		# Spoked brass end wheels (x = +/-0.64) with outer rims, hubs, and 6 spokes each.
		for side: float in [-1.0, 1.0]:
			var wx: float = side * 0.64
			kit.ring(0.60, 0.048, BRASS, Vector3(wx, 0.88, 0.44), LYING_Z, 12, RoundKit.GLASS)
			kit.can(0.14, 0.14, 0.09, BRASS_DARK, Vector3(wx, 0.88, 0.44), LYING_Z, 8, 0.0, RoundKit.GLASS)
			for sp: int in 6:
				var a: float = TAU * float(sp) / 6.0
				var p1 := Vector3(wx, 0.88 + cos(a) * 0.12, 0.44 + sin(a) * 0.12)
				var p2 := Vector3(wx, 0.88 + cos(a) * 0.58, 0.44 + sin(a) * 0.58)
				kit.rod(p1, p2, 0.026, BRASS, 4, RoundKit.GLASS)
		# Steel hoist cable running cleanly up through a wall-mounted brass fairlead & pulley sheave.
		kit.rod(Vector3(0.0, 0.92, 0.08), Vector3(0.0, 2.72, 0.08), 0.032, CABLE, 6)
		kit.box(Vector3(0.24, 0.12, 0.14), WALNUT_DARK, Vector3(0.0, 2.42, 0.07), Vector3.ZERO, 0.0, 0.0)
		kit.ring(0.082, 0.024, BRASS, Vector3(0.0, 2.42, 0.08), Vector3.ZERO, 8, RoundKit.GLASS)
		kit.can(0.065, 0.065, 0.035, BRASS_DARK, Vector3(0.0, 2.34, 0.10), LYING_Z, 8, 0.0, RoundKit.GLASS)
		# Angled brass brake lever with ratchet quadrant + clear front-right tension gauge (zero clipping).
		kit.box(Vector3(0.04, 0.18, 0.24), BRASS_DARK, Vector3(0.86, 0.40, 0.58), Vector3.ZERO, 0.0, 0.0, RoundKit.GLASS)
		kit.rod(Vector3(0.86, 0.40, 0.56), Vector3(0.92, 1.06, 0.72), 0.024, STEEL_DARK, 4)
		kit.ball(Vector3.ONE * 0.095, WINE, Vector3(0.92, 1.08, 0.73), Vector3.ZERO, 5)
		kit.rod(Vector3(0.74, 0.54, 0.62), Vector3(0.74, 0.54, 0.70), 0.028, BRASS_DARK, 5, RoundKit.GLASS)
		kit.can(0.125, 0.125, 0.048, BRASS, Vector3(0.74, 0.54, 0.71), LYING_X, 8, 0.0, RoundKit.GLASS)
		kit.can(0.096, 0.096, 0.020, CREAM, Vector3(0.74, 0.54, 0.742), LYING_X, 8, 0.0)
		kit.box(Vector3(0.016, 0.072, 0.012), WINE_DARK, Vector3(0.74, 0.56, 0.758), Vector3(0.0, 0.0, -32.0), 0.0, 0.0))


# ==============================================================================
# 3. NOTICE CARD & GATE CARD (<= 500 tris each; no new readable words)
# ==============================================================================

static func build_notice_card(parent: Node3D) -> void:
	# Framed walnut & brass notice board at y = 1.45 with curling cream paper, pin & ink lines.
	RoundKit.node(parent, "NoticeCardArt", "el_notice_card", func(kit: RoundKit) -> void:
		kit.box(Vector3(0.92, 0.72, 0.045), WALNUT_DARK, Vector3(0.0, 1.45, 0.022), Vector3.ZERO, 0.02, 0.01)
		kit.box(Vector3(0.82, 0.62, 0.02), BRASS, Vector3(0.0, 1.45, 0.046), Vector3.ZERO, 0.0, 0.0, RoundKit.GLASS)
		# Slightly curling cream notice sheet (slight top/bottom tilt for handmade charm).
		kit.box(Vector3(0.72, 0.52, 0.014), CREAM, Vector3(0.0, 1.45, 0.062), Vector3(-2.5, 0.0, 1.2), 0.008, 0.004)
		kit.box(Vector3(0.14, 0.10, 0.012), CREAM_SHADE, Vector3(0.28, 1.24, 0.072), Vector3(-12.0, -10.0, 2.0), 0.0, 0.0)
		# Brass & wine pushpin at top center.
		kit.ball(Vector3(0.055, 0.055, 0.042), WINE, Vector3(0.0, 1.66, 0.084), Vector3.ZERO, 6)
		# Raised dark-ink writing lines (lifted >= 0.006m off paper, no words).
		var widths: Array[float] = [0.44, 0.54, 0.48, 0.52, 0.36]
		for i: int in widths.size():
			kit.box(Vector3(widths[i], 0.022, 0.008), INK, Vector3(-0.26 + widths[i] * 0.5, 1.58 - float(i) * 0.068, 0.078), Vector3(0.0, 0.0, 1.2), 0.0, 0.0))


static func build_gate_card(parent: Node3D, at: Vector3) -> MeshInstance3D:
	# Returned directly as MeshInstance3D for `_card_on_gate` so update_car toggles visibility identically.
	return RoundKit.node(parent, "GateCard", "el_gate_card", func(kit: RoundKit) -> void:
		# Slightly crooked cream card with warm trim, brass binder clip, twine strings & ink lines.
		var tilt := Vector3(0.0, 0.0, -4.5)
		kit.box(Vector3(0.62, 0.37, 0.024), CREAM, Vector3.ZERO, tilt, 0.012, 0.006)
		kit.box(Vector3(0.56, 0.018, 0.008), WINE, Vector3(0.0, 0.135, 0.017), tilt, 0.0, 0.0)
		kit.box(Vector3(0.56, 0.018, 0.008), WINE, Vector3(0.0, -0.135, 0.017), tilt, 0.0, 0.0)
		for i: int in 3:
			var w: float = [0.42, 0.48, 0.34][i]
			kit.box(Vector3(w, 0.024, 0.008), INK, Vector3(0.0, 0.06 - float(i) * 0.065, 0.018), tilt, 0.0, 0.0)
		# Brass clip at top center + twin strings tying it to the lattice bars.
		kit.box(Vector3(0.11, 0.065, 0.042), BRASS, Vector3(0.01, 0.19, 0.004), tilt, 0.0, 0.0, RoundKit.GLASS)
		kit.rod(Vector3(-0.02, 0.21, 0.0), Vector3(-0.18, 0.42, -0.02), 0.008, CREAM_SHADE, 4)
		kit.rod(Vector3(0.04, 0.21, 0.0), Vector3(0.20, 0.40, -0.02), 0.008, CREAM_SHADE, 4), at)


# ==============================================================================
# 4. FIVE SPEAKING TUBES (<= 1,800 tris total)
# ==============================================================================

static func build_speaking_tubes(parent: Node3D) -> void:
	RoundKit.node(parent, "SpeakingTubesArt", "el_speaking_tubes", func(kit: RoundKit) -> void:
		# Two walnut wall mounting rails holding all five brass tubes neatly.
		for ry: float in [1.32, 2.18]:
			kit.box(Vector3(1.52, 0.09, 0.07), WALNUT_DARK, Vector3(0.0, ry, 0.035), Vector3.ZERO, 0.0, 0.0)
		var heights: Array[float] = [1.02, 1.18, 1.06, 1.20, 1.10]
		var stoppers: Array[Color] = [WINE, SAGE_LIGHT, TERRA, STEEL_DARK, WINE_DARK]
		for i: int in 5:
			var x: float = -0.60 + 0.30 * float(i)
			var mouth_y: float = heights[i]
			# Brass pipe running up to the ceiling + two brass wall clamp rings.
			kit.rod(Vector3(x, mouth_y + 0.08, 0.10), Vector3(x, 2.58, 0.10), 0.048, BRASS, 6, RoundKit.GLASS)
			for ry: float in [1.32, 2.18]:
				kit.ring(0.060, 0.014, BRASS_DARK, Vector3(x, ry, 0.10), Vector3.ZERO, 6, RoundKit.GLASS)
			# Curved brass bend + smooth flared trumpet bell mouth facing into the lobby.
			kit.tube([
				Vector3(x, mouth_y + 0.10, 0.10),
				Vector3(x, mouth_y + 0.02, 0.13),
				Vector3(x, mouth_y - 0.01, 0.21),
			], 0.046, BRASS, 5, 1.0, RoundKit.GLASS)
			var bell_line: Array[Vector2] = [
				Vector2(0.045, 0.0), Vector2(0.082, 0.06), Vector2(0.132, 0.135),
				Vector2(0.102, 0.135), Vector2(0.036, 0.04), Vector2(0.0, 0.03),
			]
			kit.lathe(bell_line, [BRASS_DARK, BRASS, BRASS_LIGHT, BRASS_DARK, INK, INK], Vector3(x, mouth_y - 0.02, 0.18), LYING_X, 9, RoundKit.GLASS)
			# Little hanging brass chain & colored cork/wooden stopper dangling visibly below/beside each bell.
			var sx: float = x + (0.09 if i % 2 == 0 else -0.09)
			var sy: float = mouth_y - 0.19
			kit.rod(Vector3(x, mouth_y - 0.04, 0.28), Vector3(sx, sy + 0.05, 0.27), 0.008, BRASS_DARK, 4)
			kit.can(0.034, 0.050, 0.082, stoppers[i], Vector3(sx, sy - 0.02, 0.27), Vector3.ZERO, 6, 0.0))
