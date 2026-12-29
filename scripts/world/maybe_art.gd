class_name MaybeArt
extends RefCounted
## Cute RoundKit art builders for Tibby's workshop (The Maybe, slice 842).

const LYING_X := Vector3(90.0, 0.0, 0.0)
const LYING_Z := Vector3(0.0, 0.0, 90.0)

const CREAM := Color("#fff0ce")
const CREAM_SHADE := Color("#e8d4ad")
const WOOD := Color("#935435")
const WOOD_DARK := Color("#6b3a22")
const WOOD_LIGHT := Color("#b06d49")
const HONEY := Color("#e4a761")
const HONEY_DARK := Color("#c68642")
const BRASS := Color("#e7aa47")
const BRASS_DARK := Color("#b67d26")
const COPPER := Color("#d47e4a")
const TEAL := Color("#369c98")
const TEAL_DARK := Color("#267572")
const TEAL_LIGHT := Color("#55b7b2")
const LEAF := Color("#508456")
const LEAF_LIGHT := Color("#74a668")
const LEAF_DARK := Color("#396440")
const RED := Color("#c34843")
const TERRA := Color("#c96747")
const TERRA_DARK := Color("#9d4a31")
const INK := Color("#453443")
const SOIL := Color("#523a2c")
const BLUSH := Color("#e68e7e")
const SKY_DEEP := Color("#355c6e")
const SKY_DUSK := Color("#5b8a99")
const MOON := Color("#fff4c7")
const PLUM := Color("#7c4d6b")
const GLASS_TINT := Color("#d8ece8")
## How high the word SORRY sits, from the middle of its wall.
const SORRY_WORD_Y := 1.16


# ==============================================================================
# 1. PLANTS (<= 1,500 tris each; two distinct species & pots)
# ==============================================================================

static func build_plant_floor(parent: Node3D, at: Vector3) -> void:
	# Floor is at y = 0, `at.y = 0.24`, so pot sits at y_local = -0.24.
	# Footprint stays well inside x 5.55..6.55, z 0.95..2.35 (radius <= 0.46).
	RoundKit.node(parent, "PlantFloor", "mb_plant_floor", func(kit: RoundKit) -> void:
		var y0: float = -0.24
		# Terracotta saucer + tapered lathe pot with rolled lip.
		kit.can(0.32, 0.36, 0.055, TERRA_DARK, Vector3(0.0, y0, 0.0), Vector3.ZERO, 14, 0.012)
		var pot_line: Array[Vector2] = [
			Vector2(0.0, y0 + 0.03),
			Vector2(0.23, y0 + 0.03),
			Vector2(0.30, y0 + 0.36),
			Vector2(0.35, y0 + 0.38),
			Vector2(0.36, y0 + 0.45),
			Vector2(0.32, y0 + 0.47),
			Vector2(0.27, y0 + 0.44),
			Vector2(0.26, y0 + 0.39),
			Vector2(0.0, y0 + 0.39),
		]
		kit.lathe(pot_line, [TERRA_DARK, TERRA_DARK, TERRA, TERRA, TERRA.lightened(0.08), TERRA, TERRA_DARK, SOIL, SOIL], Vector3.ZERO, Vector3.ZERO, 14)
		# Mounded rich soil + 3 little pebbles.
		kit.ball(Vector3(0.52, 0.11, 0.52), SOIL, Vector3(0.0, y0 + 0.41, 0.0), Vector3.ZERO, 7)
		for peb: Array in [
			[Vector3(0.14, y0 + 0.44, 0.08), 0.055, CREAM_SHADE],
			[Vector3(-0.12, y0 + 0.44, 0.13), 0.048, HONEY_DARK],
			[Vector3(0.05, y0 + 0.44, -0.14), 0.050, CREAM_SHADE],
		]:
			kit.ball(Vector3(1.1, 0.65, 0.9) * float(peb[1]), peb[2], peb[0], Vector3.ZERO, 5)
		# Lush broadleaf workshop plant: 7 curved stems at varied heights + 5 lower rosette leaves.
		var base_y: float = y0 + 0.43
		var tall_specs: Array = [
			[12.0, 0.48, 0.32, 0.18, 22.0, LEAF_LIGHT],
			[65.0, 0.34, 0.27, 0.16, 30.0, LEAF_DARK],
			[110.0, 0.58, 0.36, 0.20, 15.0, LEAF],
			[165.0, 0.44, 0.30, 0.17, 25.0, LEAF_LIGHT],
			[218.0, 0.32, 0.26, 0.15, 32.0, LEAF_DARK],
			[265.0, 0.54, 0.34, 0.19, 18.0, LEAF_LIGHT],
			[322.0, 0.40, 0.29, 0.17, 27.0, LEAF],
		]
		for spec: Array in tall_specs:
			var yaw: float = float(spec[0])
			var rad: float = deg_to_rad(yaw)
			var h: float = float(spec[1])
			var dir := Vector3(cos(rad), 0.0, -sin(rad))
			var p0 := Vector3(dir.x * 0.04, base_y, dir.z * 0.04)
			var p1 := Vector3(dir.x * 0.11, base_y + h * 0.58, dir.z * 0.11)
			var p2 := Vector3(dir.x * 0.18, base_y + h, dir.z * 0.18)
			kit.tube([p0, p1, p2], 0.017, LEAF_DARK, 4, 0.65)
			kit.leaf(float(spec[2]), float(spec[3]), spec[5], p2, Vector3(0.0, yaw, -float(spec[4])))
		# 5 lower bushy rosette leaves arching outward over the rim.
		for k: int in 5:
			var yaw: float = 32.0 + float(k) * 72.0
			var rad: float = deg_to_rad(yaw)
			var p_leaf := Vector3(cos(rad) * 0.14, base_y + 0.11 + 0.04 * float(k % 2), -sin(rad) * 0.14)
			kit.leaf(0.30, 0.17, LEAF if k % 2 == 0 else LEAF_DARK, p_leaf, Vector3(0.0, yaw, -36.0)), at)


static func build_plant_hanging(parent: Node3D, at: Vector3) -> void:
	# Left wall is at x = -7.0, `at.x = -6.45` -> wall face is at x_local = -0.55.
	RoundKit.node(parent, "PlantHanging", "mb_plant_hanging", func(kit: RoundKit) -> void:
		# Wall bracket plate + horizontal timber arm + curved diagonal brace + brass hook.
		kit.box(Vector3(0.06, 0.34, 0.12), WOOD_DARK, Vector3(-0.54, 0.79, 0.0), Vector3.ZERO, 0.02, 0.01)
		kit.box(Vector3(0.64, 0.065, 0.075), WOOD, Vector3(-0.24, 0.90, 0.0), Vector3.ZERO, 0.02, 0.012)
		kit.rod(Vector3(-0.52, 0.66, 0.0), Vector3(-0.18, 0.89, 0.0), 0.022, WOOD_DARK, 5)
		kit.ring(0.045, 0.012, BRASS, Vector3(0.0, 0.84, 0.0), LYING_X, 6, RoundKit.GLASS)
		# Brass hanging cord + 3 thin hanger cords down to pot rim.
		kit.rod(Vector3(0.0, 0.50, 0.0), Vector3(0.0, 0.82, 0.0), 0.014, BRASS_DARK, 5)
		kit.ball(Vector3.ONE * 0.055, BRASS, Vector3(0.0, 0.50, 0.0), Vector3.ZERO, 5, RoundKit.GLASS)
		for k: int in 3:
			var a: float = TAU * float(k) / 3.0 + 0.3
			kit.rod(Vector3(0.0, 0.50, 0.0), Vector3(cos(a) * 0.27, 0.17, sin(a) * 0.27), 0.010, CREAM_SHADE, 4)
		# Rounded glazed hanging bowl pot (cream + honey band) with rolled rim & soil.
		var bowl_line: Array[Vector2] = [
			Vector2(0.0, -0.18),
			Vector2(0.14, -0.17),
			Vector2(0.25, -0.07),
			Vector2(0.29, 0.07),
			Vector2(0.32, 0.13),
			Vector2(0.31, 0.18),
			Vector2(0.27, 0.19),
			Vector2(0.24, 0.14),
			Vector2(0.0, 0.14),
		]
		kit.lathe(bowl_line, [CREAM_SHADE, CREAM_SHADE, HONEY, CREAM, CREAM, CREAM.lightened(0.05), CREAM_SHADE, SOIL, SOIL], Vector3.ZERO, Vector3.ZERO, 12)
		kit.ball(Vector3(0.46, 0.09, 0.46), SOIL, Vector3(0.0, 0.15, 0.0), Vector3.ZERO, 5)
		# Trailing ivy-like vines cascading over the rim + tidy crown leaves.
		for k: int in 5:
			var yaw: float = -70.0 + float(k) * 58.0
			var rad: float = deg_to_rad(yaw)
			var dir := Vector3(cos(rad), 0.0, -sin(rad))
			var drop: float = 0.24 + 0.09 * float(k % 3)
			var p0 := Vector3(dir.x * 0.10, 0.18, dir.z * 0.10)
			var p1 := Vector3(dir.x * 0.29, 0.22, dir.z * 0.29)
			var p2 := Vector3(dir.x * 0.36, 0.06, dir.z * 0.36)
			var p3 := Vector3(dir.x * 0.33, 0.06 - drop, dir.z * 0.33)
			kit.tube([p0, p1, p2, p3], 0.013, LEAF_DARK, 4, 0.65)
			var col1: Color = LEAF_LIGHT if k % 2 == 0 else LEAF
			var col2: Color = LEAF if k % 2 == 0 else LEAF_DARK
			kit.leaf(0.19, 0.11, col1, p1, Vector3(0.0, yaw, -32.0))
			kit.leaf(0.17, 0.10, col2, p2, Vector3(0.0, yaw + 18.0, -68.0))
			kit.leaf(0.15, 0.09, col1, p3, Vector3(0.0, yaw - 14.0, -82.0))
		# 4 perky upright crown leaves in the center.
		for k: int in 4:
			var yaw: float = 20.0 + float(k) * 90.0
			kit.leaf(0.22, 0.12, LEAF_LIGHT if k % 2 == 0 else LEAF, Vector3(0.0, 0.19, 0.0), Vector3(0.0, yaw, 28.0)), at)


# ==============================================================================
# 2. FRONT DOOR WITH SIGN BOARD (<= 3,000 tris)
# ==============================================================================

static func build_front_door(parent: Node3D, back: Vector3) -> void:
	# Door faces +X into the room; DoorSign sits at back + (0.16, 2.6, 0).
	RoundKit.node(parent, "FrontDoorArt", "mb_front_door", func(kit: RoundKit) -> void:
		# Rounded timber jambs, threshold, and overhanging lintel.
		for side: float in [-1.05, 1.05]:
			kit.box(Vector3(0.20, 2.32, 0.24), WOOD, Vector3(0.01, 1.16, side), Vector3.ZERO, 0.04, 0.02)
		kit.box(Vector3(0.24, 0.20, 2.46), WOOD_DARK, Vector3(0.02, 2.26, 0.0), Vector3.ZERO, 0.05, 0.025)
		kit.box(Vector3(0.24, 0.06, 2.16), WOOD_DARK, Vector3(0.03, 0.03, 0.0), Vector3.ZERO, 0.02, 0.01)
		# Five vertical teal planks with subtle color steps + two cross battens.
		for p: int in 5:
			var pz: float = -0.74 + float(p) * 0.37
			var col: Color = TEAL if p % 2 == 0 else TEAL_LIGHT.lerp(TEAL, 0.55)
			kit.box(Vector3(0.14, 2.12, 0.355), col, Vector3(0.05, 1.10, pz), Vector3.ZERO, 0.022, 0.012)
		for by: float in [0.46, 1.78]:
			kit.box(Vector3(0.045, 0.12, 1.76), TEAL_DARK, Vector3(0.125, by, 0.0), Vector3.ZERO, 0.0, 0.0)
		# Two wrought-iron strap hinges on the +Z side with rivet studs.
		for hy: float in [0.46, 1.78]:
			kit.box(Vector3(0.032, 0.085, 0.64), INK, Vector3(0.15, hy, 0.62), Vector3.ZERO, 0.0, 0.0)
			for rz: float in [0.40, 0.62, 0.84]:
				kit.ball(Vector3.ONE * 0.034, INK.lightened(0.15), Vector3(0.168, hy, rz), Vector3.ZERO, 4)
		# Cute little brass-rimmed porthole window in the upper door center.
		kit.can(0.24, 0.24, 0.04, MOON, Vector3(0.148, 1.32, 0.0), LYING_Z, 14, 0.008, RoundKit.GLOW)
		kit.ring(0.26, 0.034, BRASS, Vector3(0.148, 1.32, 0.0), LYING_Z, 14, RoundKit.GLASS)
		kit.box(Vector3(0.022, 0.46, 0.024), BRASS_DARK, Vector3(0.158, 1.32, 0.0), Vector3.ZERO, 0.0, 0.0)
		kit.box(Vector3(0.022, 0.024, 0.46), BRASS_DARK, Vector3(0.158, 1.32, 0.0), Vector3.ZERO, 0.0, 0.0)
		# Turned brass doorknob on a rounded backplate (at y = 0.95, z = -0.65).
		kit.box(Vector3(0.03, 0.24, 0.11), BRASS_DARK, Vector3(0.13, 0.95, -0.65), Vector3.ZERO, 0.03, 0.008)
		kit.can(0.032, 0.026, 0.06, BRASS_DARK, Vector3(0.19, 0.95, -0.65), LYING_Z, 8, 0.005)
		kit.ball(Vector3(0.11, 0.125, 0.125), BRASS, Vector3(0.215, 0.95, -0.65), Vector3.ZERO, 8, RoundKit.GLASS)
		# Rimmed wooden-framed signboard behind DoorSign (front face at x = 0.145, DoorSign at 0.16).
		kit.box(Vector3(0.12, 0.72, 2.08), WOOD_DARK, Vector3(0.06, 2.62, 0.0), Vector3.ZERO, 0.04, 0.02)
		kit.box(Vector3(0.09, 0.60, 1.94), CREAM, Vector3(0.10, 2.62, 0.0), Vector3.ZERO, 0.03, 0.015), back)


# ==============================================================================
# 3. ROUND WINDOW (with Mars dusk sky, moon, soft red hills & curved sill)
# ==============================================================================

static func build_round_window(parent: Node3D, at: Vector3) -> void:
	# North wall at z = -6.0, `at = (-1.05, 1.83, -5.93)`, facing +Z.
	RoundKit.node(parent, "RoundWindow", "mb_round_window", func(kit: RoundKit) -> void:
		# Recessed twilight sky disc + lighter horizon tint.
		kit.can(1.00, 1.00, 0.04, SKY_DEEP, Vector3(0.0, 0.0, 0.01), LYING_X, 22, 0.0)
		kit.box(Vector3(1.74, 0.62, 0.02), SKY_DUSK, Vector3(0.0, -0.22, 0.05), Vector3.ZERO, 0.12, 0.0)
		# Warm small glowing moon with soft golden halo in upper-right sky.
		kit.ball(Vector3(0.35, 0.35, 0.04), HONEY.lightened(0.28), Vector3(0.38, 0.40, 0.052), Vector3.ZERO, 8)
		kit.ball(Vector3(0.25, 0.25, 0.06), MOON, Vector3(0.38, 0.40, 0.065), Vector3.ZERO, 9, RoundKit.GLOW)
		# Soft layered terracotta Mars hills tucked inside the lower circle.
		kit.ball(Vector3(1.18, 0.56, 0.08), TERRA, Vector3(-0.22, -0.48, 0.065), Vector3(0.0, 0.0, -8.0), 10)
		kit.ball(Vector3(1.12, 0.50, 0.08), TERRA_DARK, Vector3(0.26, -0.56, 0.075), Vector3(0.0, 0.0, 10.0), 10)
		# Fat turned wooden outer frame + inner brass bezel ring.
		kit.ring(1.07, 0.12, WOOD, Vector3(0.0, 0.0, 0.09), LYING_X, 22)
		kit.ring(0.97, 0.032, BRASS_DARK, Vector3(0.0, 0.0, 0.115), LYING_X, 20)
		# Slim turned brass cross-mullions + central boss + brass window latch.
		kit.rod(Vector3(0.0, -0.96, 0.125), Vector3(0.0, 0.96, 0.125), 0.032, BRASS, 6, RoundKit.GLASS)
		kit.rod(Vector3(-0.96, 0.0, 0.125), Vector3(0.96, 0.0, 0.125), 0.032, BRASS, 6, RoundKit.GLASS)
		kit.ring(0.10, 0.022, BRASS_DARK, Vector3(0.0, 0.0, 0.132), LYING_X, 10, RoundKit.GLASS)
		kit.ball(Vector3(0.11, 0.11, 0.08), BRASS, Vector3(0.0, 0.0, 0.14), Vector3.ZERO, 7, RoundKit.GLASS)
		kit.ball(Vector3(0.08, 0.14, 0.07), BRASS, Vector3(0.95, 0.0, 0.15), Vector3.ZERO, 6, RoundKit.GLASS)
		# Curved wooden sill under the window + soft warm glow strip along its top.
		kit.box(Vector3(1.52, 0.11, 0.24), WOOD_DARK, Vector3(0.0, -1.07, 0.16), Vector3.ZERO, 0.08, 0.025)
		kit.box(Vector3(1.26, 0.022, 0.10), MOON, Vector3(0.0, -1.01, 0.18), Vector3.ZERO, 0.03, 0.006, RoundKit.GLOW), at)


# ==============================================================================
# 4. SHELVES, VARIED WORKSHOP OBJECTS & TEAPOT (<= 8,000 tris total)
# ==============================================================================

static func build_shelves(parent: Node3D, at: Vector3) -> void:
	# Three shelves at y = 0.80, 1.67, 2.54; width 2.50, depth 0.70.
	# Keep level 0 left side (x_local = -1.20..-0.45) clear for OldThermometer & LessonCard.
	RoundKit.node(parent, "ShelvesArt", "mb_shelves_art", func(kit: RoundKit) -> void:
		for level: int in 3:
			var sy: float = 0.80 + 0.87 * float(level)
			# Rounded timber shelf plank + front lip + two carved brackets.
			kit.box(Vector3(2.54, 0.11, 0.70), WOOD, Vector3(0.0, sy, 0.0), Vector3.ZERO, 0.04, 0.02)
			kit.box(Vector3(2.56, 0.05, 0.05), WOOD_DARK, Vector3(0.0, sy + 0.025, 0.34), Vector3.ZERO, 0.02, 0.01)
			for bx: float in [-0.90, 0.90]:
				kit.box(Vector3(0.09, 0.22, 0.44), WOOD_DARK, Vector3(bx, sy - 0.15, -0.06), Vector3(14.0, 0.0, 0.0), 0.025, 0.012)

		# --- LEVEL 0 (y = 0.80): Left clear for OldThermometer; teapot in center; teacup stack on right. ---
		var y0: float = 0.855
		# Stacked cream & honey teacups on saucer at far right (x = +0.92).
		kit.can(0.18, 0.22, 0.03, CREAM_SHADE, Vector3(0.92, y0, 0.04), Vector3.ZERO, 10, 0.008)
		kit.can(0.11, 0.14, 0.15, CREAM, Vector3(0.92, y0 + 0.03, 0.04), Vector3.ZERO, 10, 0.012)
		kit.ring(0.06, 0.016, CREAM_SHADE, Vector3(1.06, y0 + 0.11, 0.04), LYING_X, 6)
		kit.can(0.10, 0.13, 0.13, HONEY, Vector3(0.92, y0 + 0.18, 0.04), Vector3(0.0, 0.0, -7.0), 10, 0.012)

		# --- LEVEL 1 (y = 1.67): Glass jar, wire coil on wooden spool, stacked books, potted plant cutting. ---
		var y1: float = 1.725
		# 1a. Glass apothecary jar with brass lid & colorful layered contents (x = -0.88).
		# The kit's glass is solid, so what is inside is drawn as bands of the jar itself.
		var jar_line: Array[Vector2] = [
			Vector2(0.0, 0.0), Vector2(0.145, 0.0), Vector2(0.16, 0.022), Vector2(0.16, 0.115),
			Vector2(0.158, 0.135), Vector2(0.156, 0.215), Vector2(0.154, 0.265), Vector2(0.15, 0.315),
			Vector2(0.125, 0.34), Vector2(0.0, 0.34),
		]
		kit.lathe(jar_line, [GLASS_TINT, GLASS_TINT, HONEY, CREAM, TERRA, LEAF_LIGHT, GLASS_TINT, GLASS_TINT, GLASS_TINT], Vector3(-0.88, y1, 0.02), Vector3.ZERO, 14, RoundKit.GLASS)
		kit.can(0.13, 0.14, 0.06, BRASS, Vector3(-0.88, y1 + 0.33, 0.02), Vector3.ZERO, 10, 0.012, RoundKit.GLASS)
		kit.ball(Vector3.ONE * 0.07, WOOD_DARK, Vector3(-0.88, y1 + 0.41, 0.02), Vector3.ZERO, 6)
		# 1b. Copper wire coil wound on a turned wooden spool (x = -0.30).
		kit.can(0.19, 0.19, 0.045, WOOD_DARK, Vector3(-0.30, y1, 0.02), Vector3.ZERO, 12, 0.01)
		kit.can(0.19, 0.19, 0.045, WOOD_DARK, Vector3(-0.30, y1 + 0.33, 0.02), Vector3.ZERO, 12, 0.01)
		kit.can(0.08, 0.08, 0.32, WOOD_LIGHT, Vector3(-0.30, y1 + 0.04, 0.02), Vector3.ZERO, 8, 0.0)
		for w: int in 5:
			kit.ring(0.135, 0.028, COPPER if w % 2 == 0 else BRASS, Vector3(-0.30, y1 + 0.075 + float(w) * 0.056, 0.02), Vector3.ZERO, 10, RoundKit.GLASS)
		# 1c. Four tilted storybook books with warm spines (x = +0.32).
		var book_cols: Array[Color] = [PLUM, LEAF, TERRA, HONEY_DARK]
		for b: int in 4:
			var bx: float = 0.15 + float(b) * 0.115
			var bh: float = 0.34 + 0.05 * float(b % 2)
			var tilt: float = -10.0 if b == 3 else 0.0
			kit.box(Vector3(0.085, bh, 0.34), book_cols[b], Vector3(bx + (0.04 if b == 3 else 0.0), y1 + bh * 0.5, 0.02), Vector3(0.0, 0.0, tilt), 0.016, 0.008)
			kit.box(Vector3(0.065, bh - 0.04, 0.32), CREAM, Vector3(bx + (0.04 if b == 3 else 0.0), y1 + bh * 0.5, 0.04), Vector3(0.0, 0.0, tilt), 0.01, 0.005)  # Pages a little proud of the cover.
		# 1d. Small plant cutting in a glass jar (x = +0.92).
		var water: Color = SKY_DUSK.lightened(0.2)
		var glass_line: Array[Vector2] = [
			Vector2(0.0, 0.0), Vector2(0.115, 0.0), Vector2(0.13, 0.02), Vector2(0.121, 0.125),
			Vector2(0.12, 0.137), Vector2(0.113, 0.205), Vector2(0.104, 0.22), Vector2(0.092, 0.212), Vector2(0.0, 0.19),
		]
		kit.lathe(glass_line, [GLASS_TINT, GLASS_TINT, water, water.lightened(0.45), GLASS_TINT, GLASS_TINT, GLASS_TINT, water.darkened(0.25)], Vector3(0.92, y1, 0.04), Vector3.ZERO, 14, RoundKit.GLASS)
		# Two stems showing through the front of the glass.
		for lean: float in [-0.035, 0.03]:
			kit.rod(Vector3(0.92 + lean, y1 + 0.035, 0.162), Vector3(0.92 + lean * 0.3, y1 + 0.2, 0.152), 0.009, LEAF_DARK, 4)
		for k: int in 3:
			var yaw: float = -40.0 + float(k) * 115.0
			var rad: float = deg_to_rad(yaw)
			var tip := Vector3(0.92 + cos(rad) * 0.07, y1 + 0.30 + 0.05 * float(k % 2), 0.04 - sin(rad) * 0.07)
			kit.rod(Vector3(0.92, y1 + 0.14, 0.04), tip, 0.012, LEAF_DARK, 4)
			kit.leaf(0.20, 0.11, LEAF_LIGHT if k == 1 else LEAF, tip, Vector3(0.0, yaw, -18.0))

		# --- LEVEL 2 (y = 2.54): Terracotta canister, coiled spring, honey jar, wooden trinket box. ---
		var y2: float = 2.595
		# 2a. Tall terracotta canister with wood lid (x = -0.88).
		kit.can(0.17, 0.16, 0.36, TERRA, Vector3(-0.88, y2, 0.0), Vector3.ZERO, 12, 0.025)
		kit.can(0.175, 0.165, 0.055, WOOD_DARK, Vector3(-0.88, y2 + 0.35, 0.0), Vector3.ZERO, 12, 0.012)
		kit.ball(Vector3.ONE * 0.08, HONEY, Vector3(-0.88, y2 + 0.43, 0.0), Vector3.ZERO, 6)
		# 2b. Coiled spring on a small wooden base (x = -0.28).
		kit.can(0.18, 0.17, 0.04, WOOD, Vector3(-0.28, y2, 0.02), Vector3.ZERO, 10, 0.01)
		var coil: Array[Vector3] = []
		for t: int in 49:  # Four even turns of one wire, each 0.075 above the last: twice the wire's width.
			var way: float = TAU * t / 12.0
			coil.append(Vector3(-0.28 + cos(way) * 0.135, y2 + 0.056 + 0.075 * t / 12.0, 0.02 + sin(way) * 0.135))
		kit.tube(coil, 0.018, INK, 6)
		# 2c. Squat honey jar with cream cloth-tied lid (x = +0.32).
		kit.ball(Vector3(0.34, 0.28, 0.34), HONEY, Vector3(0.32, y2 + 0.13, 0.02), Vector3.ZERO, 10, RoundKit.GLASS)
		kit.can(0.14, 0.15, 0.07, CREAM, Vector3(0.32, y2 + 0.25, 0.02), Vector3.ZERO, 10, 0.015)
		kit.ring(0.145, 0.016, RED, Vector3(0.32, y2 + 0.26, 0.02), Vector3.ZERO, 10)
		# 2d. Stacked wooden workshop box + brass weight on top (x = +0.90).
		kit.box(Vector3(0.42, 0.22, 0.34), WOOD_LIGHT, Vector3(0.90, y2 + 0.11, 0.02), Vector3(0.0, -10.0, 0.0), 0.03, 0.015)
		kit.box(Vector3(0.44, 0.055, 0.36), WOOD_DARK, Vector3(0.90, y2 + 0.23, 0.02), Vector3(0.0, -10.0, 0.0), 0.025, 0.012)
		kit.can(0.09, 0.075, 0.12, BRASS, Vector3(0.88, y2 + 0.255, 0.02), Vector3.ZERO, 8, 0.01, RoundKit.GLASS), at)


static func build_teapot(parent: Node3D, at: Vector3) -> void:
	# Centered at `at` (shelf + UP * 0.34 -> shelf surface is at y_local = -0.285).
	# Steam puff sits at `at + Vector3(0.56, 0.30, 0)`.
	RoundKit.node(parent, "TeapotArt", "mb_teapot", func(kit: RoundKit) -> void:
		# Lathe-turned plump round-bellied teal teapot with foot ring + brass collar.
		var body_line: Array[Vector2] = [
			Vector2(0.0, -0.285),
			Vector2(0.20, -0.285),
			Vector2(0.22, -0.24),
			Vector2(0.33, -0.10),
			Vector2(0.34, 0.04),
			Vector2(0.28, 0.18),
			Vector2(0.21, 0.24),
			Vector2(0.23, 0.27),
			Vector2(0.18, 0.27),
		]
		kit.lathe(body_line, [TEAL_DARK, TEAL_DARK, TEAL_DARK, TEAL, TEAL.lightened(0.06), TEAL, BRASS, BRASS, BRASS_DARK], Vector3.ZERO, Vector3.ZERO, 16)
		# Domed brass lid + little ball knob finial.
		var lid_line: Array[Vector2] = [
			Vector2(0.20, 0.26), Vector2(0.18, 0.32), Vector2(0.08, 0.36), Vector2(0.0, 0.37),
		]
		kit.lathe(lid_line, [BRASS_DARK, BRASS, BRASS.lightened(0.1), BRASS], Vector3.ZERO, Vector3.ZERO, 14, RoundKit.GLASS)
		kit.ball(Vector3.ONE * 0.085, BRASS, Vector3(0.0, 0.40, 0.0), Vector3.ZERO, 8, RoundKit.GLASS)
		# Graceful curved S-spout leading right to the steam puff at (+0.54, +0.26, 0).
		kit.tube([
			Vector3(0.26, -0.06, 0.0),
			Vector3(0.40, 0.02, 0.0),
			Vector3(0.47, 0.15, 0.0),
			Vector3(0.54, 0.25, 0.0),
		], 0.068, TEAL, 8, 0.45)
		kit.ring(0.036, 0.012, BRASS, Vector3(0.54, 0.25, 0.0), Vector3(0.0, 0.0, -52.0), 8, RoundKit.GLASS)
		# Scrolled D-handle on the left (-X).
		kit.tube([
			Vector3(-0.24, 0.18, 0.0),
			Vector3(-0.42, 0.18, 0.0),
			Vector3(-0.48, 0.04, 0.0),
			Vector3(-0.44, -0.11, 0.0),
			Vector3(-0.28, -0.14, 0.0),
		], 0.034, TEAL_DARK, 7, 1.0), at)


# ==============================================================================
# 5. CEILING PARCELS (<= 800 tris each; 4 distinct variants)
# ==============================================================================

static func build_parcel(parent: Node3D, at: Vector3, variant: int, yaw_rad: float) -> Node3D:
	var parcel := Node3D.new()
	parcel.name = "Parcel%d" % variant
	parcel.position = at
	parcel.rotation = Vector3(deg_to_rad([-4.0, 5.0, -3.0, 4.0][variant % 4]), yaw_rad, deg_to_rad([3.0, -5.0, 4.0, -3.0][variant % 4]))
	parent.add_child(parcel)
	var key: String = "mb_parcel_v%d" % (variant % 4)
	RoundKit.node(parcel, "Wrap", key, func(kit: RoundKit) -> void:
		var sizes: Array[Vector3] = [
			Vector3(0.66, 0.44, 0.54),
			Vector3(0.62, 0.48, 0.52),
			Vector3(0.68, 0.40, 0.56),
			Vector3(0.60, 0.46, 0.56),
		]
		var tones: Array[Color] = [HONEY, HONEY.darkened(0.08), HONEY.lightened(0.07), HONEY_DARK.lerp(HONEY, 0.6)]
		var ribbons: Array[Color] = [RED, LEAF, RED.darkened(0.1), PLUM]
		var sz: Vector3 = sizes[variant % 4]
		var paper: Color = tones[variant % 4]
		var rib: Color = ribbons[variant % 4]
		# Soft-edged kraft paper parcel + folded paper flap seam on front/top.
		kit.box(sz, paper, Vector3.ZERO, Vector3.ZERO, 0.065, 0.032)
		kit.box(Vector3(sz.x - 0.08, 0.02, sz.z * 0.46), paper.darkened(0.08), Vector3(0.0, sz.y * 0.5 + 0.004, 0.02), Vector3(0.0, 0.0, 1.5), 0.0, 0.0)
		# Short twine hanger + tiny brass peg stopping cleanly under the wall cap.
		kit.rod(Vector3(0.0, sz.y * 0.5, 0.0), Vector3(0.0, sz.y * 0.5 + 0.19, 0.0), 0.011, CREAM_SHADE, 4)
		kit.ball(Vector3.ONE * 0.04, BRASS, Vector3(0.0, sz.y * 0.5 + 0.19, 0.0), Vector3.ZERO, 5, RoundKit.GLASS)
		# Crossed twine & colored ribbon bands.
		# The ribbon lies over the twine, and both over the flap: no two faces share a height.
		kit.box(Vector3(0.055, sz.y + 0.036, sz.z + 0.024), CREAM, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0)
		kit.box(Vector3(sz.x + 0.024, sz.y + 0.052, 0.055), rib, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0)
		# Cute looped bow peeking over the front-top edge + front ribbon knot.
		var ty: float = sz.y * 0.5 + 0.035
		var fz: float = sz.z * 0.5 + 0.018
		kit.ball(Vector3.ONE * 0.085, rib, Vector3(0.0, ty, sz.z * 0.14), Vector3.ZERO, 5)
		for side: float in [-1.0, 1.0]:
			kit.ring(0.082, 0.022, rib, Vector3(side * 0.084, ty + 0.025, sz.z * 0.16), Vector3(42.0, side * 16.0, side * -24.0), 6)
		# Visible front shipping tag & red seal tucked under the crossed ribbon.
		kit.box(Vector3(0.18, 0.11, 0.016), CREAM, Vector3(0.11, -0.02, fz), Vector3(0.0, 0.0, -14.0), 0.0, 0.0)
		kit.ball(Vector3(0.048, 0.048, 0.025), RED, Vector3(0.02, 0.03, fz + 0.008), Vector3.ZERO, 5))
	return parcel


# ==============================================================================
# 6. FACE ON THE WALL WITH BOTH NOSES (<= 2,000 tris total)
# ==============================================================================

static func build_wall_face(parent: Node3D) -> void:
	RoundKit.node(parent, "PaintedFace", "mb_wall_face", func(kit: RoundKit) -> void:
		# Hand-painted slightly uneven teal outer ring (soft organic brush swells) + warm honey canvas disc.
		kit.can(1.16, 1.15, 0.055, TEAL, Vector3(0.0, 0.0, 0.0), LYING_X, 24, 0.015)
		var dab_angles: Array[float] = [0.15, 1.05, 1.92, 2.95, 3.85, 4.78, 5.55]
		for k: int in dab_angles.size():
			var a: float = dab_angles[k]
			var r: float = 1.04 + 0.035 * float(k % 2)
			kit.ball(Vector3(0.18, 0.42, 0.045), TEAL_DARK if k % 2 == 0 else TEAL_LIGHT, Vector3(cos(a) * r, sin(a) * r, 0.028), Vector3(0.0, 0.0, rad_to_deg(a)), 6)
		kit.can(1.01, 1.00, 0.07, HONEY, Vector3(0.0, 0.0, 0.025), LYING_X, 24, 0.018)
		# Soft painted rosy cheek dabs.
		for side: float in [-1.0, 1.0]:
			kit.ball(Vector3(0.28, 0.19, 0.04), BLUSH, Vector3(side * 0.58, -0.10, 0.092), Vector3(0.0, 0.0, side * -8.0), 7)
		# Expressive earnest eyes with catchlights + slightly uneven painted eyebrows.
		for side: float in [-1.0, 1.0]:
			var ex: float = side * 0.44
			var ey: float = 0.26 + (0.02 if side > 0.0 else 0.0)
			kit.ball(Vector3(0.20, 0.22, 0.055), INK, Vector3(ex, ey, 0.098), Vector3.ZERO, 8)
			kit.ball(Vector3(0.06, 0.065, 0.03), CREAM, Vector3(ex + 0.045, ey + 0.05, 0.122), Vector3.ZERO, 5)
			var brow_pts: Array[Vector3] = [
				Vector3(ex - 0.16, ey + 0.20, 0.10),
				Vector3(ex, ey + 0.26 + (0.03 if side > 0.0 else 0.0), 0.105),
				Vector3(ex + 0.16, ey + 0.21, 0.10),
			]
			kit.tube(brow_pts, 0.034, WOOD_DARK, 5, 0.9)
		# Charming lopsided robot-painted smile.
		kit.tube([
			Vector3(-0.34, -0.44, 0.105),
			Vector3(-0.14, -0.51, 0.108),
			Vector3(0.10, -0.50, 0.108),
			Vector3(0.32, -0.37, 0.105),
		], 0.038, INK, 6, 0.9)
		# Chunky painted central red nose with paint highlight.
		kit.ball(Vector3(0.34, 0.34, 0.11), RED, Vector3(0.0, -0.06, 0.115), Vector3.ZERO, 9)
		kit.ball(Vector3(0.09, 0.07, 0.04), BLUSH.lightened(0.15), Vector3(-0.06, 0.02, 0.162), Vector3.ZERO, 5))


static func build_extra_nose(parent: Node3D) -> MeshInstance3D:
	# Returned directly as MeshInstance3D so `_extra_nose` preserves its exact type and visibility toggle.
	return RoundKit.node(parent, "ExtraNose", "mb_extra_nose", func(kit: RoundKit) -> void:
		kit.ball(Vector3(0.34, 0.34, 0.11), RED, Vector3.ZERO, Vector3.ZERO, 9)
		kit.ball(Vector3(0.09, 0.07, 0.04), BLUSH.lightened(0.15), Vector3(-0.06, 0.02, 0.047), Vector3.ZERO, 5), Vector3(0.53, -0.12, 0.115))


# ==============================================================================
# 7. SPEAKING TUBE, GAUGES, TEA TOWEL & BACK DOOR
# ==============================================================================

static func build_speaking_tube(parent: Node3D, at: Vector3) -> void:
	# <= 2,500 tris. Turned wooden pedestal, flanged brass pipe, curved elbow & flared horn.
	RoundKit.node(parent, "SpeakingTubeArt", "mb_speaking_tube", func(kit: RoundKit) -> void:
		var foot_line: Array[Vector2] = [
			Vector2(0.0, 0.0), Vector2(0.44, 0.0), Vector2(0.43, 0.06),
			Vector2(0.35, 0.11), Vector2(0.31, 0.18), Vector2(0.22, 0.23),
			Vector2(0.19, 0.28), Vector2(0.0, 0.28),
		]
		kit.lathe(foot_line, [WOOD_DARK, WOOD_DARK, WOOD, WOOD, WOOD_LIGHT, WOOD, BRASS_DARK, BRASS_DARK], Vector3.ZERO, Vector3.ZERO, 16)
		# Brass upright pipe with rolled collar rings.
		kit.can(0.12, 0.11, 1.04, BRASS, Vector3(0.0, 0.26, 0.0), Vector3.ZERO, 14, 0.01, RoundKit.GLASS)
		for cy: float in [0.30, 0.72, 1.18]:
			kit.ring(0.135, 0.024, BRASS_DARK, Vector3(0.0, cy, 0.0), Vector3.ZERO, 14)
		# Smooth curved brass elbow turning from +Y to +Z.
		kit.tube([
			Vector3(0.0, 1.24, 0.0),
			Vector3(0.0, 1.38, 0.03),
			Vector3(0.0, 1.43, 0.14),
			Vector3(0.0, 1.42, 0.26),
		], 0.115, BRASS, 10, 1.05, RoundKit.GLASS)
		# Flared brass horn + rolled outer lip + recessed dark acoustic interior.
		var horn_line: Array[Vector2] = [
			Vector2(0.12, 0.0), Vector2(0.17, 0.14), Vector2(0.29, 0.30),
			Vector2(0.45, 0.42), Vector2(0.47, 0.45), Vector2(0.41, 0.46),
			Vector2(0.36, 0.40), Vector2(0.14, 0.20), Vector2(0.0, 0.18),
		]
		kit.lathe(horn_line, [BRASS_DARK, BRASS, BRASS, BRASS.lightened(0.08), BRASS, BRASS_DARK, INK, INK, INK], Vector3(0.0, 1.42, 0.20), LYING_X, 18, RoundKit.GLASS)
		kit.ring(0.44, 0.032, BRASS, Vector3(0.0, 1.42, 0.65), LYING_X, 18, RoundKit.GLASS)
		# Inner brass acoustic grille bars + central dome boss inside the speaking horn.
		kit.ring(0.24, 0.018, BRASS_DARK, Vector3(0.0, 1.42, 0.56), LYING_X, 14, RoundKit.GLASS)
		kit.box(Vector3(0.68, 0.026, 0.022), BRASS_DARK, Vector3(0.0, 1.42, 0.56), Vector3.ZERO, 0.0, 0.0)
		kit.box(Vector3(0.026, 0.68, 0.022), BRASS_DARK, Vector3(0.0, 1.42, 0.56), Vector3.ZERO, 0.0, 0.0)
		kit.ball(Vector3(0.11, 0.11, 0.07), BRASS, Vector3(0.0, 1.42, 0.57), Vector3.ZERO, 7, RoundKit.GLASS), at)


static func build_gauge_head(parent: Node3D, dial_at: Vector3, side: int) -> void:
	# Note: the 0.1 x 0.3 x 0.1 post stays a direct child of MaybeRoom (test invariant).
	# Both gauge heads together <= 2,000 tris (~750 each).
	var key: String = "mb_gauge_%s" % ("l" if side < 0 else "r")
	RoundKit.node(parent, "GaugeHead%s" % ("L" if side < 0 else "R"), key, func(kit: RoundKit) -> void:
		# Brass casing + rolled bezel rim + recessed cream dial.
		kit.can(0.34, 0.32, 0.09, BRASS_DARK, Vector3(0.0, 0.0, -0.04), LYING_X, 18, 0.018, RoundKit.GLASS)
		kit.ring(0.32, 0.036, BRASS, Vector3(0.0, 0.0, 0.055), LYING_X, 18, RoundKit.GLASS)
		kit.can(0.285, 0.285, 0.025, CREAM, Vector3(0.0, 0.0, 0.038), LYING_X, 18, 0.0)
		# 8 dark tick marks around the upper arc.
		for t: int in 9:
			var a: float = deg_to_rad(-130.0 + float(t) * 32.5)
			var tx: float = sin(a) * 0.23
			var ty: float = cos(a) * 0.23
			kit.box(Vector3(0.022, 0.055, 0.012), INK, Vector3(tx, ty, 0.068), Vector3(0.0, 0.0, -rad_to_deg(a)), 0.0, 0.0)
		# Tapered red needle + shiny brass center cap.
		var deg: float = rad_to_deg(float(side) * 0.6)
		var rad: float = deg_to_rad(deg)
		var nx: float = -sin(rad) * 0.095
		var ny: float = cos(rad) * 0.095
		kit.box(Vector3(0.032, 0.23, 0.018), RED, Vector3(nx, ny, 0.082), Vector3(0.0, 0.0, deg), 0.008, 0.004)
		kit.ball(Vector3(0.08, 0.08, 0.05), BRASS, Vector3(0.0, 0.0, 0.09), Vector3.ZERO, 8, RoundKit.GLASS), dial_at)


static func build_tea_towel(parent: Node3D) -> void:
	# <= 800 tris. Softly draped cloth over a hidden kettle resting on bench top (y = 0.0 local),
	# staying strictly clear of the bench rail.
	RoundKit.node(parent, "TeaTowelArt", "mb_tea_towel", func(kit: RoundKit) -> void:
		const SIDES: int = 18
		var profile: Array[Vector4] = [
			# (rx, rz, y, fold_amp) — flared wavy cloth hem resting on the bench, clear of rails.
			Vector4(0.25, 0.23, 0.0, 0.13),
			Vector4(0.23, 0.21, 0.045, 0.12),
			Vector4(0.20, 0.185, 0.11, 0.09),
			Vector4(0.17, 0.16, 0.18, 0.06),
			Vector4(0.125, 0.12, 0.23, 0.03),
			Vector4(0.065, 0.065, 0.26, 0.01),
			Vector4(0.0, 0.0, 0.272, 0.0),
		]
		var tints: Array[Color] = [TEAL, CREAM, CREAM_SHADE, RED, CREAM, CREAM_SHADE, CREAM]
		var rows: Array[PackedVector3Array] = []
		for r_i: int in profile.size():
			var st: Vector4 = profile[r_i]
			var row := PackedVector3Array()
			for j: int in SIDES:
				var a: float = TAU * float(j) / float(SIDES)
				var fold: float = 1.0 + st.w * (0.65 * sin(5.0 * a + 0.4) + 0.35 * cos(3.0 * a - 0.6))
				# Softly draped spout tent toward -X.
				var spout_bump: float = 0.055 * maxf(0.0, -cos(a)) if (r_i == 1 or r_i == 2 or r_i == 3) else 0.0
				row.append(Vector3(cos(a) * st.x * fold - spout_bump, st.z, sin(a) * st.y * fold))
			rows.append(row)
		kit.skin(rows, tints, true, RoundKit.MATTE))


static func build_back_door_posts(parent: Node3D) -> void:
	RoundKit.node(parent, "BackDoorPosts", "mb_back_door_posts", func(kit: RoundKit) -> void:
		for side: float in [-1.0, 1.0]:
			var px: float = side * 0.88
			kit.box(Vector3(0.24, 0.10, 0.26), WOOD_DARK, Vector3(px, 0.05, 0.0), Vector3.ZERO, 0.03, 0.015)
			kit.box(Vector3(0.18, 1.18, 0.20), WOOD, Vector3(px, 0.64, 0.0), Vector3.ZERO, 0.035, 0.018)
			kit.box(Vector3(0.23, 0.06, 0.25), WOOD_DARK, Vector3(px, 1.24, 0.0), Vector3.ZERO, 0.03, 0.012)
			# Lathe-turned brass finial cap.
			var cap_line: Array[Vector2] = [
				Vector2(0.0, 1.27), Vector2(0.11, 1.27), Vector2(0.10, 1.32),
				Vector2(0.125, 1.38), Vector2(0.09, 1.44), Vector2(0.0, 1.47),
			]
			kit.lathe(cap_line, [BRASS_DARK, BRASS_DARK, BRASS, BRASS.lightened(0.08), BRASS, BRASS_DARK], Vector3(px, 0.0, 0.0), Vector3.ZERO, 12, RoundKit.GLASS))


static func build_back_door_leaf(parent: Node3D) -> void:
	# Pivots on `_back_leaf` at x = -0.78; leaf spans x = 0.03..1.53, y = 0.05..1.05.
	RoundKit.node(parent, "BackDoorLeafArt", "mb_back_door_leaf", func(kit: RoundKit) -> void:
		for p: int in 4:
			var px: float = 0.22 + float(p) * 0.37
			var col: Color = TEAL if p % 2 == 0 else TEAL_LIGHT.lerp(TEAL, 0.55)
			kit.box(Vector3(0.355, 0.98, 0.09), col, Vector3(px, 0.56, 0.0), Vector3.ZERO, 0.022, 0.012)
		# Top cap rail & lower brace rail.
		kit.box(Vector3(1.52, 0.09, 0.12), TEAL_DARK, Vector3(0.78, 1.03, 0.0), Vector3.ZERO, 0.025, 0.012)
		kit.box(Vector3(1.48, 0.09, 0.115), TEAL_DARK, Vector3(0.78, 0.20, 0.0), Vector3.ZERO, 0.022, 0.01)
		# Two iron strap hinges near x = 0 (hinge side).
		for hy: float in [0.28, 0.84]:
			kit.box(Vector3(0.42, 0.065, 0.125), INK, Vector3(0.24, hy, 0.0), Vector3.ZERO, 0.018, 0.008)
		# Brass knob & backplate at x = 1.44, y = 0.76 (both sides visible), clear of the shut note's right edge.
		kit.can(0.05, 0.05, 0.115, BRASS_DARK, Vector3(1.44, 0.76, -0.057), LYING_X, 8, 0.006)
		kit.ball(Vector3.ONE * 0.10, BRASS, Vector3(1.44, 0.76, 0.09), Vector3.ZERO, 8, RoundKit.GLASS)
		kit.ball(Vector3.ONE * 0.10, BRASS, Vector3(1.44, 0.76, -0.09), Vector3.ZERO, 8, RoundKit.GLASS))


static func build_back_door_note(parent: Node3D) -> void:
	# Words sit at (0, 0.62, 0.13) rotated (0, 0, 4 deg), so note front face sits at z = 0.115.
	RoundKit.node(parent, "BackDoorNoteArt", "mb_back_door_note", func(kit: RoundKit) -> void:
		# Turned about the door's own depth, like the words, so the paper stays flat behind them.
		kit.frame = Transform3D(Basis(Vector3.BACK, deg_to_rad(4.0)), Vector3(0.0, 0.62, 0.09))
		kit.box(Vector3(1.18, 0.045, 0.74), CREAM, Vector3.ZERO, LYING_X, 0.05, 0.012)
		# In the corner, clear of the writing.
		kit.ball(Vector3(0.07, 0.07, 0.05), RED, Vector3(-0.50, 0.29, 0.03), Vector3.ZERO, 6))


# ==============================================================================
# 8. CASE BOARD, WALL OF SORRY, LESSON CARD, LAMPS, BEANS, RUG & ROOM SHELL
# ==============================================================================

static func build_case_board(parent: Node3D, at: Vector3) -> void:
	# <= 4,000 tris. Board faces +X; frame uses LYING_Z so front-facing corners are rounded!
	RoundKit.node(parent, "CaseBoardArt", "mb_case_board", func(kit: RoundKit) -> void:
		kit.box(Vector3(2.22, 0.20, 2.62), WOOD, Vector3(-0.55, 1.50, 0.0), LYING_Z, 0.12, 0.03)
		kit.box(Vector3(1.96, 0.10, 2.36), HONEY, Vector3(-0.42, 1.50, 0.0), LYING_Z, 0.07, 0.015)
		var pin_cols: Array[Color] = [LEAF, RED, TEAL]
		var pin_pts: Array[Vector3] = []
		for i: int in 3:
			var cz: float = float(i - 1) * 0.72
			var tilt_deg: float = float(i - 1) * 5.7
			var c_at := Vector3(-0.34, 1.54, cz)
			kit.box(Vector3(0.04, 1.00, 0.60), CREAM, c_at, Vector3(tilt_deg, 0.0, 0.0), 0.02, 0.008)
			# Subtle curled bottom corner tab.
			kit.box(Vector3(0.03, 0.12, 0.14), CREAM_SHADE, c_at + Vector3(0.015, -0.43, 0.22), Vector3(tilt_deg, 12.0, -14.0), 0.01, 0.004)
			var pin_at := c_at + Vector3(0.035, 0.40, 0.0)
			pin_pts.append(pin_at)
			kit.ball(Vector3(0.075, 0.095, 0.095), pin_cols[i], pin_at, Vector3.ZERO, 6)
			for line: int in 3:
				kit.box(Vector3(0.018, 0.045, 0.36 - float(line) * 0.04), WOOD_DARK, c_at + Vector3(0.025, 0.14 - float(line) * 0.17, 0.0), Vector3(tilt_deg, 0.0, 0.0), 0.0, 0.0)
		# Red case string looping between the three pins.
		kit.tube([pin_pts[0], (pin_pts[0] + pin_pts[1]) * 0.5 + Vector3(0.01, -0.10, 0.0), pin_pts[1], (pin_pts[1] + pin_pts[2]) * 0.5 + Vector3(0.01, -0.08, 0.0), pin_pts[2]], 0.012, RED, 4, 1.0), at)


static func build_sorry_board(parent: Node3D, middle: Vector3, panel_at: Vector3, panel_size: Vector3, far_z: float) -> void:
	# The cork covers WALL_PANEL and runs on to `far_z`, under the three cards pinned past it.
	# Timber frame behind it: its face stops short of the cork's, or the two flicker.
	RoundKit.node(parent, "SorryBoardArt", "mb_sorry_board", func(kit: RoundKit) -> void:
		var near_z: float = panel_at.z - panel_size.z * 0.5
		var wide: float = far_z - near_z
		var mid_z: float = (far_z + near_z) * 0.5
		# The rail is thin on the far side, which reaches past the end of the wall.
		kit.box(Vector3(panel_size.y + 0.18, 0.18, wide + 0.12), WOOD, Vector3(panel_at.x - 0.12, panel_at.y, mid_z - 0.03), LYING_Z, 0.09, 0.026)
		kit.box(Vector3(panel_size.y, panel_size.x, wide), HONEY, Vector3(panel_at.x, panel_at.y, mid_z), LYING_Z, 0.05, 0.012)
		# A rimmed name board on the top rail; its face is at x = 0.115, just behind the word.
		kit.box(Vector3(0.40, 0.14, 1.22), WOOD_DARK, Vector3(0.03, SORRY_WORD_Y, mid_z), LYING_Z, 0.07, 0.02)
		kit.box(Vector3(0.29, 0.09, 1.10), CREAM, Vector3(0.07, SORRY_WORD_Y, mid_z), LYING_Z, 0.05, 0.012), middle)


static func build_sorry_card(parent: Node3D, card_size: Vector3, pin_z: float) -> void:
	# Strictly within SORRY_CARD (0.03, 0.52, 0.44), <= 400 tris each.
	var key: String = "mb_sorry_card_%d" % roundi(pin_z * 100.0)
	RoundKit.node(parent, "SorryPaper", key, func(kit: RoundKit) -> void:
		kit.box(Vector3(card_size.x, card_size.y, card_size.z), CREAM, Vector3.ZERO, Vector3.ZERO, 0.012, 0.005)
		kit.ball(Vector3(0.042, 0.058, 0.058), RED, Vector3(0.025, 0.19, pin_z), Vector3.ZERO, 5)
		for line: int in 3:
			kit.box(Vector3(0.014, 0.034, 0.28 - float(line) * 0.055), INK, Vector3(0.018, 0.05 - float(line) * 0.105, 0.0), Vector3.ZERO, 0.0, 0.0))


static func build_sorry_frame(parent: Node3D, frame_size: Vector3) -> void:
	# Strictly within FRAME (0.1, 0.38, 0.74), facing +X, thermometer sits inside.
	RoundKit.node(parent, "FramedMoulding", "mb_sorry_frame", func(kit: RoundKit) -> void:
		var inner_y: float = frame_size.y - 0.08
		var inner_z: float = frame_size.z - 0.08
		kit.box(Vector3(0.028, inner_y, inner_z), CREAM, Vector3(-0.006, 0.0, 0.0), Vector3.ZERO, 0.01, 0.004)
		var proud: float = frame_size.x * 0.5 - 0.025
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(frame_size.x, 0.042, frame_size.z), WOOD, Vector3(proud, side * (frame_size.y - 0.042) * 0.5, 0.0), Vector3.ZERO, 0.014, 0.008)
			kit.box(Vector3(frame_size.x, inner_y, 0.042), WOOD, Vector3(proud, 0.0, side * (frame_size.z - 0.042) * 0.5), Vector3.ZERO, 0.014, 0.008)
		# Brass corner accents on the moulding.
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				kit.ball(Vector3.ONE * 0.03, BRASS, Vector3(proud + 0.045, sy * (frame_size.y * 0.5 - 0.022), sz * (frame_size.z * 0.5 - 0.022)), Vector3.ZERO, 4, RoundKit.GLASS))


static func build_lesson_card(parent: Node3D) -> void:
	# <= 200 tris. Small folded tent card; Plaque sits at (0, 0.08, 0.012).
	RoundKit.node(parent, "LessonCardArt", "mb_lesson_card", func(kit: RoundKit) -> void:
		kit.box(Vector3(0.36, 0.16, 0.014), CREAM, Vector3(0.0, 0.08, 0.0), Vector3.ZERO, 0.006, 0.004)
		kit.box(Vector3(0.36, 0.15, 0.012), CREAM_SHADE, Vector3(0.0, 0.076, -0.045), Vector3(32.0, 0.0, 0.0), 0.0, 0.0))


static func build_wall_lamp(parent: Node3D, at: Vector3) -> void:
	# Bracket + rimmed brass shade above the separate glowing bulb at `at`.
	RoundKit.node(parent, "WallLampShade", "mb_wall_lamp", func(kit: RoundKit) -> void:
		kit.box(Vector3(0.14, 0.18, 0.05), WOOD_DARK, Vector3(0.0, 0.21, -0.32), Vector3.ZERO, 0.03, 0.012)
		kit.tube([
			Vector3(0.0, 0.21, -0.31),
			Vector3(0.0, 0.26, -0.14),
			Vector3(0.0, 0.24, 0.0),
			Vector3(0.0, 0.18, 0.0),
		], 0.024, BRASS_DARK, 6, 0.9)
		var shade_line: Array[Vector2] = [
			Vector2(0.06, 0.24), Vector2(0.18, 0.21), Vector2(0.27, 0.13),
			Vector2(0.24, 0.12), Vector2(0.14, 0.19), Vector2(0.05, 0.21),
		]
		kit.lathe(shade_line, [BRASS_DARK, BRASS, BRASS, CREAM_SHADE, CREAM, CREAM], Vector3.ZERO, Vector3.ZERO, 14, RoundKit.GLASS)
		kit.ring(0.26, 0.018, BRASS_DARK, Vector3(0.0, 0.13, 0.0), Vector3.ZERO, 14), at)


static func build_beans(parent: Node3D, at: Vector3) -> void:
	# <= 1,500 tris for all nine, in one mesh: they only show and hide together.
	RoundKit.node(parent, "Beans", "mb_beans", func(kit: RoundKit) -> void:
		for i: int in 9:
			var color: Color = [LEAF, HONEY, RED][i % 3]
			kit.frame = Transform3D(Basis(Vector3.UP, i * 0.7), Vector3((i % 3 - 1) * 0.7 + 0.1 * (i % 2), 3.0, floori(i / 3.0) * 0.6 - 0.6))
			# Plump curved bean with a seam.
			kit.ball(Vector3(0.11, 0.085, 0.13), color, Vector3(0.012, 0.0, -0.04), Vector3(0.0, 12.0, 0.0), 6)
			kit.ball(Vector3(0.11, 0.085, 0.13), color.lightened(0.05), Vector3(0.012, 0.0, 0.04), Vector3(0.0, -12.0, 0.0), 6)
			kit.box(Vector3(0.022, 0.045, 0.075), color.darkened(0.32), Vector3(-0.038, 0.0, 0.0), Vector3.ZERO, 0.0, 0.0), at)


static func build_rug(parent: Node3D, rug_at: Vector3) -> void:
	# The rug's ten rings, green outside, its colors and its 36 stitches, drawn in to r <= 1.95.
	RoundKit.node(parent, "BraidedRug", "mb_braided_rug", func(kit: RoundKit) -> void:
		# A base under the rings, resting on the floor. The outer ring is the rug's soft edge.
		kit.can(1.88, 1.86, 0.062, RED.darkened(0.12), Vector3(0.0, -0.038, 0.0), Vector3.ZERO, 32, 0.02)
		var ring_cols: Array[Color] = [LEAF, CREAM, RED]
		for i: int in 10:
			kit.ring(0.28 + float(i) * 0.174, 0.093, ring_cols[i % 3], Vector3(0.0, 0.008, 0.0), Vector3.ZERO, 32, RoundKit.MATTE, 0.42)
		kit.ball(Vector3(0.40, 0.06, 0.40), RED, Vector3(0.0, 0.018, 0.0), Vector3.ZERO, 10)
		# Cream whip-stitches over the outer red ring, sunk a little into its crown.
		for i: int in 36:
			var a: float = TAU * i / 36.0
			kit.frame = Transform3D(Basis(Vector3.UP, a + 0.6), Vector3(sin(a) * 1.672, 0.038, cos(a) * 1.672))
			kit.square_box(Vector3(0.07, 0.04, 0.235), CREAM), rug_at)


static func build_room_shell(parent: Node3D) -> void:
	# Preserves the exact two floor slabs, floorboard seams, wall positions, and low camera-side rims,
	# adding rounded wooden wall caps and cozy skirting boards along the tall walls.
	RoundKit.node(parent, "RoomShellArt", "mb_room_shell", func(kit: RoundKit) -> void:
		# Two main floor slabs (exact same size & position).
		kit.square_box(Vector3(14.4, 0.32, 8.4), WOOD, Vector3(0.0, -0.21, 0.0))
		kit.square_box(Vector3(10.4, 0.32, 12.4), WOOD, Vector3(0.0, -0.21, 0.0))
		# Walls: tall cream back/left walls, low honey camera-side rims, rounded wooden caps & skirting.
		for side: int in [-1, 1]:
			_add_wall(kit, Vector3(0.0, 0.0, float(side) * 6.1), 10.4, true, side < 0)
			_add_wall(kit, Vector3(float(side) * 7.1, 0.0, 0.0), 8.4, false, side < 0)
			for corner: int in [-1, 1]:
				_add_wall(kit, Vector3(float(corner) * 6.0, 0.0, float(side) * 4.1), 2.2, true, side < 0 and corner < 0)
				_add_wall(kit, Vector3(float(side) * 5.1, 0.0, float(corner) * 5.0), 2.2, false, side < 0 and corner < 0)
		# Floorboard seams preserved identically (16 tris each with square_box).
		for i: int in range(-11, 12):
			var width: float = 14.0 if absi(i) < 8 else 10.0
			kit.square_box(Vector3(width, 0.004, 0.018), WOOD_DARK, Vector3(0.0, 0.002, float(i) * 0.5))
			kit.square_box(Vector3(0.018, 0.004, 0.5), WOOD_DARK, Vector3(float(i % 3) * 2.0, 0.002, float(i) * 0.5 + 0.25)))


static func _add_wall(kit: RoundKit, at: Vector3, length: float, along_x: bool, tall: bool) -> void:
	var height: float = 3.2 if tall else 0.2
	var size: Vector3 = Vector3(length, height, 0.2) if along_x else Vector3(0.2, height, length)
	kit.square_box(size, CREAM if tall else HONEY, at + Vector3.UP * height * 0.5)
	kit.box(Vector3(size.x + 0.12, 0.15, size.z + 0.12), WOOD, at + Vector3.UP * height, Vector3.ZERO, 0.04, 0.03)
	if tall:
		# Soft skirting board along the interior floor line of tall walls.
		var sk_off: Vector3 = Vector3(0.0, 0.075, 0.11) if along_x else Vector3(0.11, 0.075, 0.0)
		var sk_sz: Vector3 = Vector3(length, 0.15, 0.05) if along_x else Vector3(0.05, 0.15, length)
		kit.box(sk_sz, WOOD, at + sk_off, Vector3.ZERO, 0.015, 0.015)
