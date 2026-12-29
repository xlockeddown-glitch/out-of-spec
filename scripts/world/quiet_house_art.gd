class_name QuietHouseArt
extends RefCounted
## Procedural cute models for the Quiet House lounge and shelter (Slice 841).
## Every still piece is built once via RoundKit and cached by key so repeated instances share meshes.

const PLASTER := Color("#f3dccb")
const PANEL := Color("#e3b9a6")
const PANEL_SHADE := Color("#c99c88")
const ROSE := Color("#d98f86")
const ROSE_DARK := Color("#b36d65")
const SAGE := Color("#8fae93")
const SAGE_DARK := Color("#6b8a70")
const SAGE_LIGHT := Color("#a8c4ab")
const RUG := Color("#e9c8a8")
const RUG_DARK := Color("#cfa987")
const CREAM := Color("#fff0ce")
const CREAM_SHADE := Color("#e3cfa8")
const WOOD := Color("#935435")
const WOOD_DARK := Color("#6b3a22")
const WOOD_LIGHT := Color("#b4724a")
const HONEY := Color("#e4a761")
const HONEY_DARK := Color("#bf8543")
const STEEL := Color("#9fb0b4")
const STEEL_DARK := Color("#6d7c82")
const BRASS := Color("#d8a540")
const BRASS_DARK := Color("#a87b28")
const DARK := Color("#3a2a33")
const INK := Color("#453443")
const YELLOW := Color("#e6b34a")
const LAMP := Color("#ffca81")
const GREEN := Color("#86e0a0")
const CONCRETE := Color("#7f8790")
const CONCRETE_DARK := Color("#626972")
const BLUSH := Color("#e69586")
const EYE_SHINE := Color("#fff8eb")
const SECOND_RED := Color("#ce473b")

const HAIRS: Array[Color] = [
	Color("#3b2824"),
	Color("#7c4d32"),
	Color("#b8864b"),
	Color("#d6cdc3"),
]
const SLIPPERS: Array[Color] = [
	Color("#8a4f46"),
	Color("#5e7862"),
	Color("#70584c"),
	Color("#687b91"),
]

const LYING_X := Vector3(90.0, 0.0, 0.0)
const LYING_Z := Vector3(0.0, 0.0, 90.0)


# ==============================================================================
# 1. SHELTER SITTERS (<= 1,500 tris each; cached by deterministic variant key)
# ==============================================================================

static func build_sitter(parent: Node3D, i: int, at: Vector3, face_yaw_deg: float, blankets: Array[Color], faces: Array[Color]) -> Node3D:
	var who := Node3D.new()
	who.name = "Sitter%d" % i
	who.position = at
	who.rotation_degrees = Vector3(0.0, face_yaw_deg, 0.0)
	var sc: float = 0.90 + 0.07 * float((i * 5) % 4)
	who.scale = Vector3.ONE * sc

	# Break 4-seat and 12-seat (bunk row) lockstep with mixed strides.
	var row_i: int = i / 12
	var pose: int = (i + row_i) % 4
	var hair_style: int = ((i / 4) + i * 3 + row_i * 2) % 4
	var b_idx: int = (i + (i / 3) * 2 + row_i) % blankets.size()
	var f_idx: int = (i * 3 + (i / 4) + row_i) % faces.size()
	var h_idx: int = (i * 5 + (i / 5) + row_i * 2) % HAIRS.size()
	var sl_idx: int = (i * 2 + (i / 4) + pose) % SLIPPERS.size()
	var back_detail: int = (i + (i / 3) + row_i * 2) % 5

	var key: String = "qh_sitter_p%d_h%d_b%d_f%d_hc%d_sl%d_bk%d" % [pose, hair_style, b_idx, f_idx, h_idx, sl_idx, back_detail]
	var blanket: Color = blankets[b_idx]
	var skin_col: Color = faces[f_idx]
	var hair_col: Color = HAIRS[h_idx]
	var slip_col: Color = SLIPPERS[sl_idx]

	RoundKit.node(who, "Body", key, func(kit: RoundKit) -> void:
		_draw_sitter(kit, pose, hair_style, back_detail, blanket, skin_col, hair_col, slip_col))

	parent.add_child(who)
	return who


static func _draw_sitter(kit: RoundKit, pose: int, hair_style: int, back_detail: int, blanket: Color, skin_col: Color, hair_col: Color, slip_col: Color) -> void:
	var b_dark: Color = blanket.darkened(0.24)
	var b_mid: Color = blanket
	var b_light: Color = blanket.lightened(0.14)
	var b_trim: Color = CREAM.lerp(blanket, 0.22)

	# Pose parameters: torso lean, head tilt, shoulder width, blanket height.
	var lean_z: float = [0.04, -0.02, 0.07, 0.01][pose]
	var head_tilt_z: float = [-8.0, 10.0, 5.0, -5.0][pose]
	var head_pitch_x: float = [7.0, -5.0, 11.0, 2.0][pose]
	var body_w: float = [0.28, 0.30, 0.26, 0.31][pose]
	var body_h: float = [0.54, 0.56, 0.52, 0.57][pose]

	# Draped seated blanket with vertical folds and distinct tucked-up knees in front (+Z).
	const SIDES: int = 12
	var profile: Array[Vector4] = [
		# (rx, rz, y, z_offset)
		Vector4(0.0, 0.0, 0.01, 0.06),
		Vector4(body_w * 1.18, body_w * 1.24, 0.04, 0.12),
		Vector4(body_w * 1.12, body_w * 1.28, 0.17, 0.16),
		Vector4(body_w * 0.98, body_w * 1.00, 0.32, 0.06 + lean_z * 0.5),
		Vector4(body_w * 0.90, body_w * 0.82, body_h * 0.84, lean_z),
		Vector4(body_w * 0.68, body_w * 0.64, body_h, lean_z),
		Vector4(0.0, 0.0, body_h + 0.02, lean_z),
	]
	var tints: Array[Color] = [b_dark, b_dark, b_mid, b_mid, b_light, b_trim, b_trim]
	var rows: Array[PackedVector3Array] = []
	for r_i: int in profile.size():
		var st: Vector4 = profile[r_i]
		var row := PackedVector3Array()
		for j: int in SIDES:
			var a: float = TAU * float(j) / float(SIDES)
			var fold: float = 1.0 + 0.07 * sin(5.0 * a + float(pose) * 1.1) + 0.035 * cos(3.0 * a)
			var knee_push: float = 0.0
			if (r_i == 2 or r_i == 1) and sin(a) > 0.15:
				# Twin knee bulge to left and right of center in +Z.
				var twin: float = 0.75 + 0.35 * absf(sin(2.0 * a))
				knee_push = 0.065 * sin(a) * twin * (1.2 if pose == 2 else 0.95)
			row.append(Vector3(cos(a) * st.x * fold, st.z, sin(a) * (st.y * fold + knee_push) + st.w))
		rows.append(row)
	kit.skin(rows, tints, true, RoundKit.MATTE)

	# Cozy rolled shawl collar around shoulders + snug tucked upper-arm folds under blanket.
	kit.ring(body_w * 0.75, 0.068, b_light, Vector3(0.0, body_h - 0.02, lean_z + 0.015), Vector3(14.0, 0.0, 0.0), 7)
	kit.ring(body_w * 1.12, 0.024, b_trim, Vector3(0.0, 0.09, 0.12), Vector3(4.0, 0.0, 0.0), 6)
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.14, 0.26, 0.18), b_mid, Vector3(side * (body_w * 0.86), body_h * 0.62, lean_z + 0.04), Vector3(10.0, 0.0, side * 14.0), 5)

	# Cozy slippers with fuzzy cream cuffs peeking out in front of the knees.
	var foot_spread: float = 0.13 if pose != 2 else 0.095
	for side: float in [-1.0, 1.0]:
		var f_at := Vector3(side * foot_spread, 0.052, 0.34)
		var f_yaw: float = side * (16.0 if pose != 1 else 24.0)
		kit.ball(Vector3(0.105, 0.082, 0.17), slip_col, f_at, Vector3(0.0, f_yaw, 0.0), 5)
		kit.ring(0.052, 0.020, CREAM, f_at + Vector3(0.0, 0.030, -0.045), Vector3(15.0, f_yaw, 0.0), 4)

	# Clearly visible warm hands gripping the front blanket edge.
	var hand_y: float = [0.44, 0.40, 0.48, 0.38][pose]
	var hand_z: float = [0.225, 0.245, 0.235, 0.265][pose]
	var hand_x: float = [0.12, 0.14, 0.10, 0.15][pose]
	for side: float in [-1.0, 1.0]:
		var dy: float = 0.035 if (pose == 1 and side > 0.0) else 0.0
		kit.ball(Vector3(0.092, 0.078, 0.082), skin_col, Vector3(side * hand_x, hand_y + dy, hand_z), Vector3(0.0, side * -18.0, 0.0), 5)
		kit.ball(Vector3(0.038, 0.036, 0.040), skin_col.lightened(0.06), Vector3(side * (hand_x - 0.038), hand_y + dy + 0.020, hand_z + 0.018), Vector3.ZERO, 4)

	# Chunky storybook head matching main character proportions: big eyes, catchlights, brows, blush, nose, smile.
	var head_at := Vector3(0.0, body_h + 0.19, lean_z + 0.01)
	var head_rot := Vector3(head_pitch_x, 0.0, head_tilt_z)
	var hb := Basis.from_euler(Vector3(deg_to_rad(head_rot.x), deg_to_rad(head_rot.y), deg_to_rad(head_rot.z)))

	kit.ball(Vector3(0.41, 0.39, 0.38), skin_col, head_at, head_rot, 7)
	# Ears
	for side: float in [-1.0, 1.0]:
		var ear_p: Vector3 = head_at + hb * Vector3(side * 0.20, -0.01, -0.01)
		kit.ball(Vector3(0.065, 0.082, 0.054), skin_col.darkened(0.06), ear_p, head_rot, 4)
	# Expressive eyes, crisp catchlights, eyebrows, and rosy cheeks
	for side: float in [-1.0, 1.0]:
		var eye_p: Vector3 = head_at + hb * Vector3(side * 0.078, 0.012, 0.172)
		kit.ball(Vector3(0.056, 0.068, 0.032), DARK, eye_p, head_rot, 4)
		var glint_p: Vector3 = head_at + hb * Vector3(side * 0.078 + 0.013, 0.028, 0.188)
		kit.ball(Vector3(0.019, 0.021, 0.012), EYE_SHINE, glint_p, head_rot, 4)
		var brow_p: Vector3 = head_at + hb * Vector3(side * 0.078, 0.068, 0.168)
		kit.box(Vector3(0.054, 0.016, 0.016), hair_col.darkened(0.18), brow_p, head_rot + Vector3(0.0, 0.0, side * -10.0), 0.006, 0.003)
		var cheek_p: Vector3 = head_at + hb * Vector3(side * 0.120, -0.044, 0.148)
		kit.ball(Vector3(0.068, 0.040, 0.026), BLUSH, cheek_p, head_rot, 4)
	# Cute button nose
	var nose_p: Vector3 = head_at + hb * Vector3(0.0, -0.026, 0.190)
	kit.ball(Vector3(0.044, 0.034, 0.038), skin_col.darkened(0.10), nose_p, head_rot, 4)
	# Warm gentle smile
	var smile_pts: Array[Vector3] = []
	for k: int in 5:
		var t: float = -1.0 + 0.5 * float(k)
		smile_pts.append(head_at + hb * Vector3(t * 0.046, -0.084 + 0.016 * t * t, 0.175 - 0.010 * t * t))
	kit.tube(smile_pts, 0.011, DARK.lightened(0.08), 4, 1.0)

	# Sculpted hair (4 distinct shapes) + back-facing details for sitters seen from behind.
	_draw_sitter_hair(kit, hair_style, hair_col, head_at, head_rot, hb)
	match back_detail:
		0:
			# Draped blanket hood resting behind the shoulders.
			kit.ball(Vector3(0.30, 0.16, 0.18), b_light, Vector3(0.0, body_h - 0.05, lean_z - 0.14), Vector3(-22.0, 0.0, 0.0), 5)
		1:
			# Woven cream stripe band around the middle of the blanket.
			kit.ring(body_w * 0.96, 0.024, b_trim, Vector3(0.0, body_h * 0.56, lean_z + 0.01), Vector3(6.0, 0.0, 0.0), 6)
		2:
			# Stitched quilt patch on the back of the blanket.
			kit.box(Vector3(0.18, 0.16, 0.036), b_trim, Vector3(0.05, body_h * 0.50, lean_z - body_w * 0.85), Vector3(-8.0, 0.0, 10.0), 0.02, 0.008)
		3:
			# Low nape bun with warm ribbon at the back of the head.
			kit.ball(Vector3(0.16, 0.15, 0.14), hair_col.lightened(0.08), head_at + hb * Vector3(0.0, -0.05, -0.21), head_rot, 5)
			kit.ring(0.068, 0.016, ROSE, head_at + hb * Vector3(0.0, -0.05, -0.17), head_rot + LYING_X, 5)
		_:
			# Cozy knit cap with small cream pom-pom (low enough to clear upper bunk).
			kit.ball(Vector3(0.42, 0.22, 0.40), b_light, head_at + hb * Vector3(0.0, 0.105, -0.045), head_rot, 5)
			kit.ball(Vector3.ONE * 0.095, CREAM, head_at + hb * Vector3(0.0, 0.195, -0.105), head_rot, 4)


static func _draw_sitter_hair(kit: RoundKit, style: int, col: Color, head_at: Vector3, head_rot: Vector3, hb: Basis) -> void:
	var col_dark: Color = col.darkened(0.14)
	var col_light: Color = col.lightened(0.10)
	# Main hair cap sitting behind and over the crown (never covering the face).
	kit.ball(Vector3(0.45, 0.40, 0.41), col, head_at + hb * Vector3(0.0, 0.052, -0.052), head_rot, 6)
	match style:
		0:
			# Chunky cozy bob with side locks and swoopy bangs.
			for side: float in [-1.0, 1.0]:
				kit.ball(Vector3(0.14, 0.28, 0.18), col_dark, head_at + hb * Vector3(side * 0.185, -0.055, -0.02), head_rot, 5)
			kit.ball(Vector3(0.28, 0.11, 0.14), col_light, head_at + hb * Vector3(-0.045, 0.155, 0.108), head_rot + Vector3(0, 0, -14), 5)
			kit.ball(Vector3(0.18, 0.095, 0.13), col, head_at + hb * Vector3(0.115, 0.145, 0.102), head_rot + Vector3(0, 0, 18), 4)
		1:
			# Lowered top-bun with warm ribbon band and tidy front fringe (clears upper bunk at max scale).
			kit.ball(Vector3(0.18, 0.15, 0.18), col_light, head_at + hb * Vector3(0.0, 0.195, -0.085), head_rot, 5)
			kit.ring(0.078, 0.020, ROSE, head_at + hb * Vector3(0.0, 0.155, -0.085), head_rot, 5)
			kit.ball(Vector3(0.32, 0.098, 0.13), col, head_at + hb * Vector3(0.0, 0.155, 0.102), head_rot, 5)
		2:
			# Soft curly cloud puffs framing the forehead and ears (trimmed crown height for bunk clearance).
			for puff: Array in [
				[Vector3(-0.14, 0.155, 0.055), 0.16, col_light],
				[Vector3(0.0, 0.185, 0.035), 0.17, col],
				[Vector3(0.14, 0.155, 0.055), 0.16, col_light],
				[Vector3(-0.195, 0.045, -0.02), 0.145, col_dark],
				[Vector3(0.195, 0.045, -0.02), 0.145, col_dark],
			]:
				kit.ball(Vector3.ONE * float(puff[1]), puff[2], head_at + hb * (puff[0] as Vector3), head_rot, 4)
		_:
			# Tidy parted crop with side tufts and cute forehead cowlick.
			kit.ball(Vector3(0.30, 0.105, 0.14), col_light, head_at + hb * Vector3(0.02, 0.16, 0.088), head_rot + Vector3(0, 0, 10), 5)
			for side: float in [-1.0, 1.0]:
				kit.ball(Vector3(0.10, 0.14, 0.12), col_dark, head_at + hb * Vector3(side * 0.19, 0.04, -0.01), head_rot, 4)
			kit.leaf(0.12, 0.056, col_light, head_at + hb * Vector3(0.055, 0.195, 0.072), head_rot + Vector3(38.0, 20.0, 0.0))


# ==============================================================================
# 2. ARMCHAIR & SIDE TABLE ITEMS (<= 6,000 + <= 1,500 tris)
# ==============================================================================

static func build_armchair(parent: Node3D, at: Vector3) -> void:
	RoundKit.node(parent, "Armchair", "qh_armchair", func(kit: RoundKit) -> void:
		# Four stubby turned wooden feet.
		for sx: float in [-0.42, 0.42]:
			for sz: float in [-0.36, 0.36]:
				kit.can(0.045, 0.070, 0.12, WOOD_DARK, Vector3(sx, 0.0, sz), Vector3.ZERO, 8)
		# Plump upholstered lower base.
		kit.box(Vector3(1.06, 0.34, 0.94), SAGE_DARK, Vector3(0.0, 0.27, 0.0), Vector3.ZERO, 0.16, 0.07)
		# Sagging seat cushion with a soft sitting dent in the center.
		const CS: int = 16
		var c_prof: Array[Vector2] = [
			Vector2(0.0, 0.42),
			Vector2(0.44, 0.43),
			Vector2(0.46, 0.50),
			Vector2(0.42, 0.57),
			Vector2(0.26, 0.56),
			Vector2(0.0, 0.515),  # cozy sitting dent
		]
		var c_tints: Array[Color] = [CREAM_SHADE, CREAM_SHADE, CREAM, CREAM, CREAM.darkened(0.04), CREAM_SHADE]
		var rows: Array[PackedVector3Array] = []
		for step: Vector2 in c_prof:
			var row := PackedVector3Array()
			for j: int in CS:
				var a: float = TAU * float(j) / float(CS)
				var sq: float = 1.0 + 0.08 * cos(4.0 * a)
				row.append(Vector3(cos(a) * step.x * sq * 1.04, step.y, sin(a) * step.x * sq * 0.90 + 0.06))
			rows.append(row)
		kit.skin(rows, c_tints, true, RoundKit.MATTE)
		# Tall plush winged backrest.
		kit.box(Vector3(1.04, 0.96, 0.28), SAGE, Vector3(0.0, 0.86, -0.36), Vector3(-6.0, 0.0, 0.0), 0.16, 0.08)
		# Soft tufted back pillow pad + cozy honey throw pillow + two side wings.
		kit.ball(Vector3(0.76, 0.56, 0.22), SAGE_LIGHT, Vector3(0.0, 0.86, -0.22), Vector3(-8.0, 0.0, 0.0), 10)
		for bx: float in [-0.18, 0.18]:
			kit.ball(Vector3(0.052, 0.052, 0.032), SAGE_DARK, Vector3(bx, 0.88, -0.11), Vector3.ZERO, 6)
		kit.ball(Vector3(0.32, 0.28, 0.16), HONEY, Vector3(-0.24, 0.67, -0.11), Vector3(-16.0, 22.0, 12.0), 8)
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.18, 0.58, 0.34), SAGE, Vector3(side * 0.52, 0.96, -0.24), Vector3(-6.0, side * -12.0, 0.0), 0.08, 0.05)
			# Chunky rolled armrests.
			kit.box(Vector3(0.20, 0.36, 0.88), SAGE_DARK, Vector3(side * 0.54, 0.44, 0.02), Vector3.ZERO, 0.08, 0.04)
			kit.can(0.125, 0.125, 0.92, SAGE_LIGHT, Vector3(side * 0.57, 0.64, -0.44), LYING_X, 12, 0.04)
		# Folded rose throw blanket draped casually over the right armrest.
		kit.box(Vector3(0.32, 0.06, 0.46), ROSE, Vector3(0.57, 0.76, 0.06), Vector3(0.0, 6.0, -14.0), 0.04, 0.02)
		kit.box(Vector3(0.08, 0.36, 0.44), ROSE_DARK, Vector3(0.71, 0.58, 0.06), Vector3(0.0, 6.0, 4.0), 0.03, 0.015)
		kit.box(Vector3(0.07, 0.24, 0.42), ROSE, Vector3(0.43, 0.64, 0.06), Vector3(0.0, 6.0, -6.0), 0.03, 0.015), at)


static func build_side_table_items(parent: Node3D, table_at: Vector3) -> void:
	RoundKit.node(parent, "SideTableItems", "qh_side_table_items", func(kit: RoundKit) -> void:
		var top_y: float = 0.56
		# Ceramic saucer + teacup with brass rim, curved handle, and warm tea inside.
		var cup_at := Vector3(-0.16, top_y, 0.11)
		var saucer_line: Array[Vector2] = [
			Vector2(0.0, 0.0), Vector2(0.075, 0.0), Vector2(0.115, 0.018),
			Vector2(0.110, 0.024), Vector2(0.065, 0.012), Vector2(0.0, 0.010),
		]
		kit.lathe(saucer_line, [CREAM_SHADE, CREAM, CREAM, CREAM, CREAM_SHADE, CREAM_SHADE], cup_at, Vector3.ZERO, 12)
		var cup_line: Array[Vector2] = [
			Vector2(0.0, 0.012), Vector2(0.052, 0.014), Vector2(0.074, 0.055),
			Vector2(0.080, 0.118), Vector2(0.070, 0.122), Vector2(0.062, 0.095), Vector2(0.0, 0.092),
		]
		kit.lathe(cup_line, [ROSE_DARK, ROSE_DARK, ROSE, ROSE.lightened(0.08), BRASS, WOOD, WOOD], cup_at, Vector3.ZERO, 12)
		kit.tube([
			cup_at + Vector3(0.068, 0.098, 0.0),
			cup_at + Vector3(0.118, 0.090, 0.0),
			cup_at + Vector3(0.114, 0.048, 0.0),
			cup_at + Vector3(0.062, 0.042, 0.0),
		], 0.011, ROSE_DARK, 5, 1.0)
		# Plump book with rounded spine, layered cream pages, and dangling bookmark ribbon.
		var bk := Vector3(0.15, top_y + 0.032, -0.10)
		var bk_turn := Vector3(0.0, -18.0, 0.0)
		kit.box(Vector3(0.28, 0.056, 0.22), CREAM, bk, bk_turn, 0.015, 0.008)
		kit.box(Vector3(0.30, 0.014, 0.24), ROSE_DARK, bk + Vector3(0.0, 0.028, 0.0), bk_turn, 0.015, 0.005)
		kit.box(Vector3(0.30, 0.014, 0.24), ROSE_DARK, bk + Vector3(0.0, -0.028, 0.0), bk_turn, 0.015, 0.005)
		kit.can(0.034, 0.034, 0.24, ROSE, bk + Vector3(-0.135, 0.0, 0.04) - Vector3(0.0, 0.0, 0.12), Vector3(90.0, -18.0, 0.0), 8, 0.01)
		kit.tube([
			bk + Vector3(0.04, 0.002, 0.08),
			bk + Vector3(0.07, -0.006, 0.14),
			bk + Vector3(0.09, -0.018, 0.19),
		], 0.010, YELLOW, 4, 0.8), table_at)


# ==============================================================================
# 3. BERTRAM'S COUNTER, STEAMER, TRAY & 8 DUMPLINGS (<= 8,000 tris)
# ==============================================================================

static func build_counter(parent: Node3D, at: Vector3) -> void:
	RoundKit.node(parent, "Counter", "qh_counter", func(kit: RoundKit) -> void:
		# Base plinth + rounded counter body + decorative front panels.
		kit.box(Vector3(2.06, 0.08, 0.74), WOOD_DARK, Vector3(0.0, 0.04, 0.0), Vector3.ZERO, 0.06, 0.02)
		kit.box(Vector3(1.98, 0.74, 0.68), PANEL, Vector3(0.0, 0.44, 0.0), Vector3.ZERO, 0.08, 0.03)
		for px: float in [-0.62, 0.0, 0.62]:
			kit.box(Vector3(0.48, 0.48, 0.04), PANEL_SHADE, Vector3(px, 0.44, 0.34), Vector3.ZERO, 0.04, 0.015)
			kit.box(Vector3(0.38, 0.38, 0.03), CREAM_SHADE, Vector3(px, 0.44, 0.355), Vector3.ZERO, 0.03, 0.01)
		# Overhanging lipped wooden countertop.
		kit.box(Vector3(2.18, 0.09, 0.86), WOOD, Vector3(0.0, 0.845, 0.0), Vector3.ZERO, 0.08, 0.035)
		kit.box(Vector3(2.10, 0.03, 0.78), WOOD_LIGHT, Vector3(0.0, 0.885, 0.0), Vector3.ZERO, 0.06, 0.015)

		# Three-tier bamboo steamer baskets with woven hoops and domed knobbed lid.
		var st_x: float = 0.66
		for tier: int in 3:
			var y0: float = 0.89 + float(tier) * 0.145
			var col: Color = HONEY if tier % 2 == 0 else HONEY.lightened(0.14)
			kit.can(0.27, 0.27, 0.14, col, Vector3(st_x, y0, 0.0), Vector3.ZERO, 16, 0.015)
			kit.ring(0.275, 0.016, HONEY_DARK, Vector3(st_x, y0 + 0.025, 0.0), Vector3.ZERO, 16)
			kit.ring(0.275, 0.016, HONEY_DARK, Vector3(st_x, y0 + 0.115, 0.0), Vector3.ZERO, 16)
		# Domed bamboo lid + arch handle knob.
		var lid_y: float = 0.89 + 3.0 * 0.145
		var lid_line: Array[Vector2] = [
			Vector2(0.285, 0.0), Vector2(0.275, 0.035), Vector2(0.19, 0.08), Vector2(0.0, 0.10),
		]
		kit.lathe(lid_line, [HONEY_DARK, HONEY, HONEY.lightened(0.12), CREAM], Vector3(st_x, lid_y, 0.0), Vector3.ZERO, 16)
		kit.tube([
			Vector3(st_x - 0.075, lid_y + 0.08, 0.0),
			Vector3(st_x - 0.04, lid_y + 0.14, 0.0),
			Vector3(st_x + 0.04, lid_y + 0.14, 0.0),
			Vector3(st_x + 0.075, lid_y + 0.08, 0.0),
		], 0.016, WOOD_DARK, 6, 1.0)

		# Dented steel tray with rolled rim.
		var tr_at := Vector3(-0.32, 0.905, 0.02)
		kit.box(Vector3(1.02, 0.028, 0.52), STEEL_DARK, tr_at, Vector3.ZERO, 0.06, 0.012)
		kit.box(Vector3(0.94, 0.022, 0.44), STEEL, tr_at + Vector3(0.0, 0.012, 0.0), Vector3.ZERO, 0.05, 0.008)

		# Exactly EIGHT dumplings with plump bellies and pleated pinched tops!
		for i: int in 8:
			var dx: float = -0.68 + float(i % 4) * 0.24
			var dz: float = -0.10 + floorf(float(i) / 4.0) * 0.24
			_draw_dumpling(kit, Vector3(dx, 0.922, dz), float(i) * 0.7), at)


static func _draw_dumpling(kit: RoundKit, at: Vector3, phase: float) -> void:
	const SIDES: int = 12
	var prof: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(0.078, 0.006),
		Vector2(0.095, 0.044),
		Vector2(0.076, 0.086),
		Vector2(0.034, 0.118),
		Vector2(0.024, 0.138),
		Vector2(0.0, 0.130),
	]
	var tints: Array[Color] = [HONEY_DARK, HONEY, CREAM, CREAM, CREAM.lightened(0.06), CREAM_SHADE, HONEY]
	var rows: Array[PackedVector3Array] = []
	for r_i: int in prof.size():
		var st: Vector2 = prof[r_i]
		var row := PackedVector3Array()
		for j: int in SIDES:
			var a: float = TAU * float(j) / float(SIDES)
			var pleat: float = 1.0 + (0.20 * sin(6.0 * a + phase) if (r_i == 3 or r_i == 4 or r_i == 5) else 0.0)
			row.append(at + Vector3(cos(a) * st.x * pleat, st.y, sin(a) * st.x * pleat))
		rows.append(row)
	kit.skin(rows, tints, true, RoundKit.MATTE)


# ==============================================================================
# 4. NOTICE BOARD (frame + soft + plain, <= 4,000 tris each)
# ==============================================================================

static func build_board_frame(parent: Node3D, x: float, back_z: float) -> void:
	RoundKit.node(parent, "BoardFrame", "qh_board_frame", func(kit: RoundKit) -> void:
		# Drawn flat and stood upright via LYING_X so the front-facing corners are genuinely rounded.
		kit.box(Vector3(2.96, 0.10, 1.86), WOOD, Vector3(0.0, 0.0, 0.05), LYING_X, 0.12, 0.03)
		kit.box(Vector3(2.74, 0.08, 1.64), DARK, Vector3(0.0, 0.0, 0.075), LYING_X, 0.08, 0.015)
		# Brass corner studs inset cleanly on the rounded timber molding.
		for sx: float in [-1.35, 1.35]:
			for sy: float in [-0.80, 0.80]:
				kit.ball(Vector3.ONE * 0.055, BRASS, Vector3(sx, sy, 0.105), Vector3.ZERO, 6, RoundKit.GLASS), Vector3(x, 1.85, back_z))


static func build_board_soft(parent: Node3D, x: float, back_z: float) -> void:
	RoundKit.node(parent, "BoardSoft", "qh_board_soft", func(kit: RoundKit) -> void:
		for row: int in 4:
			var y: float = 2.16 - float(row) * 0.30
			# Flared brass lamp cup + glowing green bulb + framed glowing slip.
			kit.can(0.095, 0.070, 0.060, BRASS, Vector3(-1.15, y, 0.108), LYING_X, 10, 0.012, RoundKit.GLASS)
			kit.ball(Vector3(0.118, 0.118, 0.118), GREEN, Vector3(-1.15, y, 0.155), Vector3.ZERO, 8, RoundKit.GLOW)
			var w: float = 1.88 - 0.25 * float(row % 2)
			var ox: float = 0.10 - 0.125 * float(row % 2)
			kit.box(Vector3(w + 0.07, 0.135, 0.025), BRASS_DARK, Vector3(ox, y, 0.12), Vector3.ZERO, 0.03, 0.008)
			kit.box(Vector3(w, 0.085, 0.025), GREEN, Vector3(ox, y, 0.132), Vector3.ZERO, 0.025, 0.006, RoundKit.GLOW), Vector3(x, 0.0, back_z))


static func build_board_plain(parent: Node3D, x: float, back_z: float) -> void:
	RoundKit.node(parent, "BoardPlain", "qh_board_plain", func(kit: RoundKit) -> void:
		for row: int in 4:
			var y: float = 2.16 - float(row) * 0.30
			var tilt: float = 1.8 if row % 2 == 0 else -1.5
			var turn := Vector3(0.0, 0.0, tilt)
			var rad: float = deg_to_rad(tilt)
			# Card with gently curled bottom corners + two brass pushpins + ink line.
			kit.box(Vector3(2.26, 0.22, 0.024), CREAM, Vector3(0.0, y, 0.125), turn, 0.02, 0.006)
			for side: float in [-1.0, 1.0]:
				var pin_p := Vector3(side * 0.98 * cos(rad), y + 0.065 + side * 0.98 * sin(rad), 0.145)
				kit.ball(Vector3.ONE * 0.042, BRASS, pin_p, Vector3.ZERO, 6)
				# Curled lower corner flap lifting slightly forward.
				var curl_p := Vector3(side * 1.06 * cos(rad), y - 0.08 + side * 1.06 * sin(rad), 0.142)
				kit.box(Vector3(0.14, 0.06, 0.012), CREAM_SHADE, curl_p, Vector3(-16.0, side * -12.0, tilt), 0.01, 0.003)
			var lw: float = 1.68 - 0.28 * float(row % 2)
			kit.box(Vector3(lw, 0.044, 0.014), INK, Vector3(-0.08, y, 0.142), turn, 0.01, 0.004), Vector3(x, 0.0, back_z))


# ==============================================================================
# 5. HUSH'S CORNER: CARD SLOT, HANGING CARD & TRUE BELL (<= 1,500 tris)
# ==============================================================================

static func build_hush_card_slot(parent: Node3D, x: float, back_z: float) -> void:
	RoundKit.node(parent, "CardSlot", "qh_hush_card_slot", func(kit: RoundKit) -> void:
		kit.box(Vector3(0.94, 0.15, 0.10), BRASS, Vector3(0.0, 1.20, 0.075), Vector3.ZERO, 0.04, 0.02)
		kit.box(Vector3(0.76, 0.055, 0.07), DARK, Vector3(0.0, 1.20, 0.105), Vector3.ZERO, 0.015, 0.005)
		for side: float in [-0.41, 0.41]:
			kit.ball(Vector3.ONE * 0.036, BRASS_DARK, Vector3(side, 1.20, 0.125), Vector3.ZERO, 6)
		# Gently hanging cream card emerging from the slot.
		kit.box(Vector3(0.66, 0.42, 0.022), CREAM, Vector3(0.02, 0.98, 0.145), Vector3(-4.0, 0.0, -3.0), 0.025, 0.006), Vector3(x, 0.0, back_z))


static func build_true_bell(parent: Node3D, at: Vector3) -> void:
	RoundKit.node(parent, "TrueBellArt", "qh_true_bell", func(kit: RoundKit) -> void:
		# Carved wooden wall bracket with arched arm.
		kit.box(Vector3(0.11, 0.34, 0.06), WOOD_DARK, Vector3(0.0, 0.18, -0.06), Vector3.ZERO, 0.03, 0.015)
		kit.tube([
			Vector3(0.0, 0.28, -0.04),
			Vector3(0.0, 0.27, 0.05),
			Vector3(0.0, 0.22, 0.07),
			Vector3(0.0, 0.15, 0.02),
		], 0.024, WOOD, 6, 0.8)
		kit.ring(0.042, 0.014, BRASS_DARK, Vector3(0.0, 0.13, 0.02), LYING_Z, 8)
		# Flared brass bell + clapper ball.
		var bell_line: Array[Vector2] = [
			Vector2(0.0, -0.09), Vector2(0.18, -0.09), Vector2(0.165, -0.04),
			Vector2(0.125, 0.04), Vector2(0.085, 0.11), Vector2(0.0, 0.13),
		]
		kit.lathe(bell_line, [BRASS_DARK, BRASS, BRASS, BRASS.lightened(0.1), BRASS, BRASS_DARK], Vector3(0.0, 0.0, 0.02), Vector3.ZERO, 16, RoundKit.GLASS)
		kit.ball(Vector3.ONE * 0.078, DARK, Vector3(0.0, -0.115, 0.02), Vector3.ZERO, 8), at)


# ==============================================================================
# 6. POST ROOM (frame, shelves, plank door, sign, <= 5,000 tris)
# ==============================================================================

static func build_post_room_frame(parent: Node3D, x: float, back_z: float) -> void:
	RoundKit.node(parent, "PostFrame", "qh_post_frame", func(kit: RoundKit) -> void:
		# Rounded timber jambs, header, and recessed dark alcove strictly behind the closed door.
		for side: float in [-0.74, 0.74]:
			kit.box(Vector3(0.14, 2.12, 0.16), WOOD, Vector3(side, 1.06, 0.08), Vector3.ZERO, 0.04, 0.02)
		kit.box(Vector3(1.66, 0.16, 0.18), WOOD_DARK, Vector3(0.0, 2.08, 0.09), Vector3.ZERO, 0.05, 0.025)
		kit.box(Vector3(1.36, 1.98, 0.04), DARK, Vector3(0.0, 1.01, 0.025), Vector3.ZERO, 0.015, 0.008)
		# Four honey-wood shelves ending at z = 0.085 (behind closed door back at z = 0.0925).
		for shelf: int in 4:
			var sy: float = 0.30 + float(shelf) * 0.46
			kit.box(Vector3(1.32, 0.06, 0.05), HONEY, Vector3(0.0, sy, 0.06), Vector3.ZERO, 0.016, 0.008)
			for bx: float in [-0.46, 0.46]:
				kit.box(Vector3(0.06, 0.08, 0.04), WOOD_DARK, Vector3(bx, sy - 0.065, 0.052), Vector3(12.0, 0.0, 0.0), 0.012, 0.006)
		# Rounded cream signboard above the post room.
		kit.box(Vector3(2.32, 0.64, 0.08), WOOD_DARK, Vector3(0.0, 2.50, 0.055), Vector3.ZERO, 0.08, 0.02)
		kit.box(Vector3(2.22, 0.56, 0.07), CREAM, Vector3(0.0, 2.50, 0.072), Vector3.ZERO, 0.06, 0.018), Vector3(x, 0.0, back_z))


static func build_post_door(parent: Node3D, x: float, back_z: float) -> void:
	RoundKit.node(parent, "PostDoorPlanks", "qh_post_door", func(kit: RoundKit) -> void:
		# Four vertical sage planks with subtle grooves + two cross battens (back at z = 0.0925).
		for p: int in 4:
			var px: float = -0.502 + float(p) * 0.335
			var col: Color = SAGE if p % 2 == 0 else SAGE_LIGHT.lerp(SAGE, 0.4)
			kit.box(Vector3(0.32, 1.94, 0.065), col, Vector3(px, 1.01, 0.125), Vector3.ZERO, 0.022, 0.012)
		for by: float in [0.42, 1.62]:
			kit.box(Vector3(1.26, 0.11, 0.035), SAGE_DARK, Vector3(0.0, by, 0.16), Vector3.ZERO, 0.025, 0.01)
		# Brass letter slot with dark opening + turned brass doorknob on backplate.
		kit.box(Vector3(0.62, 0.16, 0.042), BRASS, Vector3(0.0, 1.12, 0.17), Vector3.ZERO, 0.03, 0.012)
		kit.box(Vector3(0.48, 0.052, 0.032), DARK, Vector3(0.0, 1.12, 0.186), Vector3.ZERO, 0.012, 0.005)
		kit.can(0.062, 0.062, 0.02, BRASS_DARK, Vector3(0.52, 0.95, 0.16), LYING_X, 10, 0.005)
		kit.ball(Vector3(0.11, 0.11, 0.095), BRASS, Vector3(0.52, 0.95, 0.205), Vector3.ZERO, 10, RoundKit.GLASS), Vector3(x, 0.0, back_z))


# ==============================================================================
# 7. HALL CLOCK, WATCH RACK & GARDEN DOOR (<= 6,000 + <= 4,000 + <= 3,000 tris)
# ==============================================================================

static func build_hall_clock_case(parent: Node3D, face: Vector3) -> void:
	RoundKit.node(parent, "HallClockCase", "qh_hall_clock_case", func(kit: RoundKit) -> void:
		# Molded wooden case backing + fat rolled brass rim + softly dished cream dial.
		kit.can(0.84, 0.80, 0.10, WOOD_DARK, Vector3(0.0, 0.0, -0.05), LYING_X, 24, 0.03)
		kit.ring(0.76, 0.072, BRASS, Vector3(0.0, 0.0, 0.06), LYING_X, 24, RoundKit.GLASS)
		kit.can(0.71, 0.71, 0.04, CREAM, Vector3(0.0, 0.0, 0.045), LYING_X, 24, 0.01)
		kit.ring(0.69, 0.018, CREAM_SHADE, Vector3(0.0, 0.0, 0.082), LYING_X, 24)
		# Twelve raised hour marks (bars at quarters, warm brass-edged studs at others).
		for i: int in 12:
			var a: float = float(i) * TAU / 12.0
			var p := Vector3(sin(a) * 0.59, cos(a) * 0.59, 0.092)
			if i % 3 == 0:
				kit.box(Vector3(0.048, 0.12, 0.026), DARK, p, Vector3(0.0, 0.0, -rad_to_deg(a)), 0.012, 0.006)
			else:
				kit.ball(Vector3(0.062, 0.062, 0.032), WOOD_DARK, p, Vector3.ZERO, 6)
		# Brass center boss cap (sits behind/around hand pivots).
		kit.ball(Vector3(0.095, 0.095, 0.06), BRASS, Vector3(0.0, 0.0, 0.145), Vector3.ZERO, 10, RoundKit.GLASS), face)


static func build_clock_hand(parent: Node3D, idx: int) -> void:
	# Drawn pointing UP (+Y) from pivot origin so _tick() rotates cleanly about Z.
	var key: String = "qh_clock_hand_%d" % idx
	RoundKit.node(parent, "HandMesh_%d" % idx, key, func(kit: RoundKit) -> void:
		if idx == 0:
			# Hour hand: chunky tapered spade pointer.
			kit.box(Vector3(0.070, 0.34, 0.022), DARK, Vector3(0.0, 0.16, 0.0), Vector3.ZERO, 0.015, 0.006)
			kit.ball(Vector3(0.11, 0.11, 0.024), DARK, Vector3(0.0, 0.31, 0.0), Vector3(0.0, 0.0, 45.0), 6)
			kit.ball(Vector3(0.075, 0.075, 0.024), BRASS, Vector3(0.0, 0.0, 0.0), Vector3.ZERO, 8)
		elif idx == 1:
			# Minute hand: graceful tapered lance pointer.
			kit.box(Vector3(0.050, 0.50, 0.020), DARK, Vector3(0.0, 0.24, 0.0), Vector3.ZERO, 0.012, 0.005)
			kit.can(0.030, 0.004, 0.09, DARK, Vector3(0.0, 0.47, 0.0), Vector3.ZERO, 6, 0.005)
			kit.ball(Vector3(0.060, 0.060, 0.022), BRASS, Vector3(0.0, 0.0, 0.0), Vector3.ZERO, 8)
		else:
			# Second hand: slender red pointer with rounded counterweight tail.
			kit.box(Vector3(0.024, 0.62, 0.016), SECOND_RED, Vector3(0.0, 0.30, 0.0), Vector3.ZERO, 0.006, 0.003)
			kit.box(Vector3(0.026, 0.14, 0.016), SECOND_RED, Vector3(0.0, -0.06, 0.0), Vector3.ZERO, 0.006, 0.003)
			kit.ball(Vector3(0.055, 0.055, 0.024), BRASS, Vector3(0.0, 0.0, 0.006), Vector3.ZERO, 8, RoundKit.GLASS))


static func build_watch_rack(parent: Node3D, blankets: Array[Color]) -> void:
	RoundKit.node(parent, "WatchRack", "qh_watch_rack", func(kit: RoundKit) -> void:
		# Rounded timber hook board (<= 1.90 wide) centered on x = 4.10.
		kit.box(Vector3(1.84, 0.82, 0.12), WOOD, Vector3(4.10, 0.74, -3.88), Vector3.ZERO, 0.06, 0.025)
		kit.box(Vector3(1.88, 0.07, 0.16), WOOD_DARK, Vector3(4.10, 1.14, -3.86), Vector3.ZERO, 0.03, 0.015)
		for i: int in 7:
			var hx: float = 3.365 + 0.245 * float(i)
			var strap: Color = blankets[i % blankets.size()]
			# Brass hook peg + draped watch strap + round brass watch case + cream face.
			kit.ball(Vector3.ONE * 0.052, BRASS, Vector3(hx, 1.05, -3.78), Vector3.ZERO, 4)
			kit.box(Vector3(0.095, 0.50, 0.036), strap, Vector3(hx, 0.79, -3.79), Vector3.ZERO, 0.025, 0.010)
			kit.ring(0.105, 0.022, BRASS, Vector3(hx, 0.78, -3.745), LYING_X, 7, RoundKit.GLASS)
			kit.can(0.092, 0.092, 0.028, CREAM, Vector3(hx, 0.78, -3.765), LYING_X, 7, 0.0)
			kit.ball(Vector3(0.032, 0.032, 0.028), BRASS_DARK, Vector3(hx + 0.115, 0.78, -3.75), Vector3.ZERO, 3)
			kit.box(Vector3(0.014, 0.062, 0.010), DARK, Vector3(hx, 0.80, -3.732), Vector3(0.0, 0.0, -25.0 + float(i) * 28.0), 0.0, 0.0))


static func build_kind_card(parent: Node3D) -> void:
	RoundKit.node(parent, "KindCard", "qh_kind_card", func(kit: RoundKit) -> void:
		kit.box(Vector3(1.84, 0.26, 0.04), CREAM, Vector3(4.10, 1.28, -3.82), Vector3.ZERO, 0.03, 0.01)
		for side: float in [-0.84, 0.84]:
			kit.ball(Vector3.ONE * 0.034, BRASS, Vector3(4.10 + side, 1.28, -3.795), Vector3.ZERO, 4))


static func build_garden_door(parent: Node3D) -> void:
	RoundKit.node(parent, "GardenDoor", "qh_garden_door", func(kit: RoundKit) -> void:
		# Drawn flat and stood upright via LYING_X so front-facing door shoulders are genuinely rounded.
		kit.box(Vector3(1.90, 0.14, 2.68), WOOD, Vector3(8.0, 1.34, -3.92), LYING_X, 0.24, 0.035)
		kit.box(Vector3(1.62, 0.10, 2.44), SAGE, Vector3(8.0, 1.33, -3.82), LYING_X, 0.18, 0.025)
		# The fittings reach back into the green panel: the frost in front of it comes off.
		for h: float in [0.95, 1.76]:
			kit.box(Vector3(1.68, 0.085, 0.155), CREAM, Vector3(8.0, h, -3.6975), Vector3.ZERO, 0.025, 0.012)
		kit.box(Vector3(0.075, 0.82, 0.15), CREAM, Vector3(8.0, 1.355, -3.70), Vector3.ZERO, 0.02, 0.01)
		kit.can(0.085, 0.085, 0.095, BRASS_DARK, Vector3(7.30, 1.16, -3.775), LYING_X, 10, 0.008)
		kit.ball(Vector3(0.16, 0.16, 0.14), BRASS, Vector3(7.30, 1.16, -3.60), Vector3.ZERO, 10, RoundKit.GLASS))


static func build_garden_frost(parent: Node3D, ice_col: Color) -> void:
	RoundKit.node(parent, "GardenFrost", "qh_garden_frost", func(kit: RoundKit) -> void:
		kit.box(Vector3(1.58, 0.08, 2.40), ice_col, Vector3(8.0, 1.33, -3.74), LYING_X, 0.16, 0.02, RoundKit.GLASS)
		# Soft crystalline frost corners on the pane.
		for sx: float in [-0.55, 0.55]:
			for sy: float in [0.45, 2.15]:
				kit.ball(Vector3(0.30, 0.26, 0.04), ice_col.lightened(0.18), Vector3(8.0 + sx, sy, -3.69), Vector3.ZERO, 6, RoundKit.GLASS))


# ==============================================================================
# 8. LOGBOOK STAND (<= 2,500 tris)
# ==============================================================================

static func build_logbook(parent: Node3D, at: Vector3) -> void:
	RoundKit.node(parent, "LogbookStand", "qh_logbook", func(kit: RoundKit) -> void:
		# Turned wooden pedestal foot + baluster column.
		var post_line: Array[Vector2] = [
			Vector2(0.0, 0.0), Vector2(0.32, 0.0), Vector2(0.30, 0.06),
			Vector2(0.18, 0.12), Vector2(0.14, 0.24), Vector2(0.17, 0.44),
			Vector2(0.12, 0.68), Vector2(0.18, 0.84), Vector2(0.14, 0.90), Vector2(0.0, 0.90),
		]
		kit.lathe(post_line, [WOOD_DARK, WOOD_DARK, WOOD, WOOD, WOOD_LIGHT, WOOD, WOOD_DARK, WOOD, WOOD_DARK, WOOD_DARK], Vector3.ZERO, Vector3.ZERO, 14)
		# Slanted lectern desk with bottom book-stop lip.
		kit.box(Vector3(0.94, 0.07, 0.64), WOOD, Vector3(0.0, 0.95, 0.0), Vector3(14.0, 0.0, 0.0), 0.06, 0.02)
		kit.box(Vector3(0.90, 0.045, 0.04), WOOD_DARK, Vector3(0.0, 0.90, 0.30), Vector3(14.0, 0.0, 0.0), 0.015, 0.008)
		# Open leather-bound book with gently swelling cream pages.
		kit.box(Vector3(0.80, 0.03, 0.50), WOOD_DARK, Vector3(0.0, 0.995, -0.01), Vector3(14.0, 0.0, 0.0), 0.025, 0.008)
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.35, 0.045, 0.45), CREAM, Vector3(side * 0.185, 1.022, -0.01), Vector3(14.0, 0.0, side * -5.0), 0.025, 0.012)
			kit.ball(Vector3(0.30, 0.035, 0.40), CREAM.lightened(0.05), Vector3(side * 0.18, 1.040, -0.01), Vector3(14.0, 0.0, side * -5.0), 8)
			for ln: int in 3:
				var lz: float = -0.12 + float(ln) * 0.10
				var ly: float = 1.055 - lz * 0.24
				kit.box(Vector3(0.22 - 0.04 * float(ln % 2), 0.006, 0.014), INK.lightened(0.25), Vector3(side * 0.18, ly, lz), Vector3(14.0, 0.0, side * -5.0), 0.003, 0.002)
		# Penciled spine crease + chunky yellow wooden pencil with brass ferrule, pink eraser, and wood tip.
		kit.rod(Vector3(0.0, 1.08, -0.22), Vector3(0.0, 0.97, 0.21), 0.012, WOOD_DARK, 5)
		var p_a := Vector3(0.12, 1.08, -0.12)
		var p_b := Vector3(0.31, 1.02, 0.14)
		kit.rod(p_a, p_b, 0.020, YELLOW, 6)
		kit.ball(Vector3.ONE * 0.044, ROSE, p_a, Vector3.ZERO, 6)
		kit.can(0.020, 0.004, 0.058, CREAM_SHADE, p_b, Vector3(105.0, -35.0, 0.0), 6, 0.002), at)


# ==============================================================================
# 9. FRONT DOOR & WOVEN MAT (<= 3,000 tris)
# ==============================================================================

static func build_door(parent: Node3D, left_x: float, z: float) -> void:
	RoundKit.node(parent, "FrontDoor", "qh_front_door", func(kit: RoundKit) -> void:
		# Fat rounded wooden outer rim ring + rose door disc protruding clear of wall trim (front at x = 0.095).
		kit.ring(0.96, 0.11, WOOD, Vector3(0.08, 1.0, 0.0), LYING_Z, 20)
		kit.can(0.90, 0.90, 0.08, ROSE, Vector3(0.095, 1.0, 0.0), LYING_Z, 20, 0.02)
		# Plank seam strips strictly in front of rose disc; middle two stop under and over the porthole.
		for pz: float in [-0.48, 0.48]:
			kit.box(Vector3(0.024, 1.24, 0.025), ROSE_DARK, Vector3(0.105, 1.0, pz), Vector3.ZERO, 0.0, 0.0)
		for pz: float in [-0.16, 0.16]:
			kit.box(Vector3(0.024, 0.74, 0.025), ROSE_DARK, Vector3(0.105, 0.60, pz), Vector3.ZERO, 0.0, 0.0)
			kit.box(Vector3(0.024, 0.20, 0.025), ROSE_DARK, Vector3(0.105, 1.72, pz), Vector3.ZERO, 0.0, 0.0)
		# Two wrought-iron strap hinges with rivet studs layered in front of strips.
		for hy: float in [0.68, 1.32]:
			kit.box(Vector3(0.032, 0.10, 0.56), DARK, Vector3(0.122, hy, -0.52), Vector3.ZERO, 0.03, 0.01)
			for rz: float in [-0.70, -0.50, -0.32]:
				kit.ball(Vector3.ONE * 0.036, STEEL_DARK, Vector3(0.142, hy, rz), Vector3.ZERO, 5)
		# Glowing porthole glass + brass rim layered strictly in front of rose disc.
		kit.can(0.30, 0.30, 0.04, LAMP, Vector3(0.13, 1.30, 0.0), LYING_Z, 16, 0.01, RoundKit.GLOW)
		kit.ring(0.32, 0.042, BRASS, Vector3(0.13, 1.30, 0.0), LYING_Z, 16, RoundKit.GLASS)
		# Brass pull ring handle hanging flat against the door with mounting stud.
		kit.ball(Vector3.ONE * 0.042, BRASS_DARK, Vector3(0.115, 1.045, 0.56), Vector3.ZERO, 6)
		kit.ring(0.085, 0.018, BRASS, Vector3(0.135, 0.96, 0.56), LYING_Z, 10, RoundKit.GLASS)
		# Cozy oval braided woven welcome mat on the floor.
		kit.box(Vector3(1.06, 0.038, 1.46), SAGE_DARK, Vector3(0.72, 0.019, 0.0), Vector3.ZERO, 0.36, 0.016)
		kit.box(Vector3(0.88, 0.042, 1.26), SAGE, Vector3(0.72, 0.022, 0.0), Vector3.ZERO, 0.30, 0.016)
		kit.box(Vector3(0.64, 0.044, 0.98), CREAM_SHADE, Vector3(0.72, 0.024, 0.0), Vector3.ZERO, 0.22, 0.012), Vector3(left_x, 0.0, z))


# ==============================================================================
# 10. CEILING LAMPS (<= 800 tris each; glowing bulb separate from shade)
# ==============================================================================

const LAMP_REACH_M: float = 0.6  # From the back wall to the middle of the shade.


static func build_wall_lamp(parent: Node3D, at: Vector3) -> void:
	RoundKit.node(parent, "WallLamp", "qh_wall_lamp", func(kit: RoundKit) -> void:
		# A short curved brass arm from a plate on the back wall. The shade hangs from its end.
		kit.can(0.085, 0.070, 0.04, BRASS_DARK, Vector3(0.0, 0.10, 0.02 - LAMP_REACH_M), LYING_X, 8, 0.01)
		kit.tube([
			Vector3(0.0, 0.10, 0.02 - LAMP_REACH_M),
			Vector3(0.0, 0.24, 0.14 - LAMP_REACH_M),
			Vector3(0.0, 0.41, 0.32 - LAMP_REACH_M),
			Vector3(0.0, 0.46, -0.10),
			Vector3(0.0, 0.42, 0.0),
			Vector3(0.0, 0.35, 0.0),
		], 0.022, BRASS_DARK, 6, 0.9)
		kit.can(0.075, 0.055, 0.045, BRASS, Vector3(0.0, 0.34, 0.0), Vector3.ZERO, 8, 0.01, RoundKit.GLASS)
		# Soft flared bell-dome shade with rolled brass rim.
		var shade_line: Array[Vector2] = [
			Vector2(0.055, 0.37), Vector2(0.18, 0.34), Vector2(0.34, 0.24),
			Vector2(0.36, 0.21), Vector2(0.32, 0.21), Vector2(0.16, 0.31), Vector2(0.045, 0.34),
		]
		kit.lathe(shade_line, [ROSE_DARK, ROSE, ROSE, ROSE_DARK, CREAM_SHADE, CREAM, CREAM], Vector3.ZERO, Vector3.ZERO, 14)
		kit.ring(0.35, 0.020, BRASS, Vector3(0.0, 0.22, 0.0), Vector3.ZERO, 14, RoundKit.GLASS)
		# Glowing frosted bulb (separate GLOW surface).
		kit.ball(Vector3(0.25, 0.23, 0.25), LAMP, Vector3(0.0, 0.16, 0.0), Vector3.ZERO, 10, RoundKit.GLOW), at)


# ==============================================================================
# 11. LOUNGE SHELL, ROUNDED TRIM, RUG & SHELTER SIGN PLAQUE (<= 6,000 tris)
# ==============================================================================

static func build_lounge_shell(parent: Node3D, room: Vector2, wall_m: float, rim_m: float, back_z: float, left_x: float) -> void:
	RoundKit.node(parent, "LoungeShell", "qh_lounge_shell", func(kit: RoundKit) -> void:
		# Sub-floor + dark seam backing + wide soft floorboards with subtle color steps and rounded edges.
		kit.box(Vector3(room.x + 0.4, 0.32, room.y + 0.4), DARK, Vector3(0.0, -0.21, 0.0), Vector3.ZERO, 0.0, 0.0)
		kit.box(Vector3(room.x, 0.004, room.y), WOOD_DARK.darkened(0.22), Vector3(0.0, 0.002, 0.0), Vector3.ZERO, 0.0, 0.0)
		var board_tones: Array[Color] = [
			WOOD.lerp(PANEL, 0.26),
			WOOD.lerp(PANEL, 0.18),
			WOOD.lerp(HONEY, 0.16),
			WOOD.lerp(PANEL, 0.22),
		]
		var rows: int = 8
		var row_d: float = room.y / float(rows)
		for r: int in rows:
			var bz: float = -room.y * 0.5 + (float(r) + 0.5) * row_d
			var split_x: float = [-2.4, 2.2, -0.6, 3.1][r % 4]
			var w_left: float = (split_x - (-room.x * 0.5)) - 0.02
			var w_right: float = (room.x * 0.5 - split_x) - 0.02
			var c_left: Color = board_tones[(r * 3) % board_tones.size()]
			var c_right: Color = board_tones[(r * 3 + 2) % board_tones.size()]
			kit.box(Vector3(w_left, 0.008, row_d - 0.024), c_left, Vector3(-room.x * 0.5 + w_left * 0.5 + 0.01, 0.005, bz), Vector3.ZERO, 0.03, 0.003)
			kit.box(Vector3(w_right, 0.008, row_d - 0.024), c_right, Vector3(split_x + w_right * 0.5 + 0.01, 0.005, bz), Vector3.ZERO, 0.03, 0.003)
		kit.box(Vector3(room.x + 0.4, wall_m, 0.2), PLASTER, Vector3(0.0, wall_m * 0.5, back_z - 0.1), Vector3.ZERO, 0.0, 0.0)
		kit.box(Vector3(0.2, wall_m, room.y), PLASTER, Vector3(left_x - 0.1, wall_m * 0.5, 0.0), Vector3.ZERO, 0.0, 0.0)
		kit.box(Vector3(room.x, 0.90, 0.04), PANEL, Vector3(0.0, 0.45, back_z + 0.02), Vector3.ZERO, 0.0, 0.0)
		kit.box(Vector3(0.04, 0.90, room.y), PANEL, Vector3(left_x + 0.02, 0.45, 0.0), Vector3.ZERO, 0.0, 0.0)
		# Rounded skirting boards at floor line.
		kit.box(Vector3(room.x, 0.12, 0.07), WOOD, Vector3(0.0, 0.06, back_z + 0.03), Vector3.ZERO, 0.02, 0.02)
		kit.box(Vector3(0.07, 0.12, room.y), WOOD, Vector3(left_x + 0.03, 0.06, 0.0), Vector3.ZERO, 0.02, 0.02)
		# Rounded cream chair rail.
		kit.box(Vector3(room.x, 0.09, 0.075), CREAM, Vector3(0.0, 0.94, back_z + 0.032), Vector3.ZERO, 0.02, 0.025)
		kit.box(Vector3(0.075, 0.09, room.y), CREAM, Vector3(left_x + 0.032, 0.94, 0.0), Vector3.ZERO, 0.02, 0.025)
		# Rounded rose wall caps & camera-side low rims.
		kit.box(Vector3(room.x + 0.5, 0.16, 0.32), ROSE, Vector3(0.0, wall_m, back_z - 0.1), Vector3.ZERO, 0.06, 0.05)
		kit.box(Vector3(0.32, 0.16, room.y + 0.1), ROSE, Vector3(left_x - 0.1, wall_m, 0.0), Vector3.ZERO, 0.06, 0.05)
		kit.box(Vector3(room.x + 0.44, rim_m, 0.22), ROSE, Vector3(0.0, rim_m * 0.5, -back_z + 0.1), Vector3.ZERO, 0.06, 0.04)
		kit.box(Vector3(0.22, rim_m, room.y + 0.04), ROSE, Vector3(-left_x + 0.1, rim_m * 0.5, 0.0), Vector3.ZERO, 0.06, 0.04)
		# Braided cozy lounge rug with rounded oval-rectangle edges.
		kit.box(Vector3(7.05, 0.024, 4.05), ROSE_DARK, Vector3(-2.2, 0.012, 1.1), Vector3.ZERO, 0.75, 0.012)
		kit.box(Vector3(6.80, 0.028, 3.80), ROSE, Vector3(-2.2, 0.015, 1.1), Vector3.ZERO, 0.68, 0.012)
		kit.box(Vector3(6.25, 0.032, 3.25), RUG, Vector3(-2.2, 0.018, 1.1), Vector3.ZERO, 0.56, 0.012)
		kit.box(Vector3(5.65, 0.034, 2.70), RUG_DARK.lerp(RUG, 0.5), Vector3(-2.2, 0.020, 1.1), Vector3.ZERO, 0.45, 0.010))


static func build_shelter_sign_plaque(parent: Node3D, left_x: float, z: float, key: String) -> void:
	RoundKit.node(parent, "ShelterSignPlaque", key, func(kit: RoundKit) -> void:
		kit.box(Vector3(0.07, 1.06, 2.06), WOOD_DARK, Vector3(0.05, 1.95, 0.0), Vector3.ZERO, 0.08, 0.02)
		kit.box(Vector3(0.06, 0.96, 1.96), YELLOW, Vector3(0.07, 1.95, 0.0), Vector3.ZERO, 0.06, 0.015), Vector3(left_x, 0.0, z))


# ==============================================================================
# 12. SHELTER SHELL, BUNKS, MATTRESSES, PILLOWS, LANTERN & RUG (<= 12,000 tris)
# ==============================================================================

static func build_shelter_shell(parent: Node3D, room: Vector2, wall_m: float, rim_m: float, back_z: float, left_x: float, lantern: Vector3) -> void:
	RoundKit.node(parent, "ShelterShell", "qh_shelter_shell", func(kit: RoundKit) -> void:
		# Concrete shell with rounded steel camera-side curb.
		kit.box(Vector3(room.x, 0.10, room.y), CONCRETE_DARK, Vector3(0.0, -0.04, 0.0), Vector3.ZERO, 0.0, 0.0)
		kit.box(Vector3(room.x + 0.4, wall_m, 0.2), CONCRETE, Vector3(0.0, wall_m * 0.5, back_z - 0.1), Vector3.ZERO, 0.0, 0.0)
		kit.box(Vector3(0.2, wall_m, room.y), CONCRETE, Vector3(left_x - 0.1, wall_m * 0.5, 0.0), Vector3.ZERO, 0.0, 0.0)
		kit.box(Vector3(room.x + 0.44, rim_m, 0.22), STEEL, Vector3(0.0, rim_m * 0.5, -back_z + 0.1), Vector3.ZERO, 0.05, 0.03)
		kit.box(Vector3(0.22, rim_m, room.y + 0.04), STEEL, Vector3(-left_x + 0.1, rim_m * 0.5, 0.0), Vector3.ZERO, 0.05, 0.03)

		# Two rows of wooden bunks with rounded rails, 7 rounded posts + finials, and 24 sagging mattresses + pillows.
		for row: int in 2:
			var y: float = 0.40 + float(row) * 1.35
			kit.box(Vector3(17.24, 0.13, 0.98), WOOD, Vector3(0.2, y, back_z + 0.50), Vector3.ZERO, 0.04, 0.025)
			kit.box(Vector3(17.24, 0.06, 0.06), WOOD_DARK, Vector3(0.2, y + 0.06, back_z + 0.97), Vector3.ZERO, 0.02, 0.015)
			# Thin cozy mattresses (top at y + 0.1195, right under sitters at y + 0.12) and pillows.
			for seat: int in 12:
				var sx: float = -7.7 + float(seat) * 1.43
				kit.box(Vector3(1.32, 0.055, 0.84), CREAM, Vector3(sx, y + 0.092, back_z + 0.50), Vector3.ZERO, 0.09, 0.022)
				kit.ball(Vector3(0.56, 0.15, 0.25), CREAM_SHADE.lightened(0.08), Vector3(sx, y + 0.175, back_z + 0.24), Vector3(16.0, 0.0, 0.0), 6)
		for post: int in 7:
			var px: float = -8.35 + float(post) * 2.85
			kit.can(0.062, 0.058, 2.58, WOOD, Vector3(px, 0.0, back_z + 0.98), Vector3.ZERO, 8, 0.015)
			kit.ball(Vector3(0.145, 0.135, 0.145), WOOD_DARK, Vector3(px, 2.62, back_z + 0.98), Vector3.ZERO, 6)

		# Sleek thin round braided shelter rug (top at y = 0.013) so sitters' slippers rest on top.
		kit.can(3.04, 3.00, 0.008, ROSE_DARK, lantern + Vector3(0.0, 0.001, 0.0), Vector3.ZERO, 28, 0.003)
		kit.can(2.88, 2.84, 0.009, ROSE, lantern + Vector3(0.0, 0.002, 0.0), Vector3.ZERO, 28, 0.003)
		kit.can(2.58, 2.54, 0.010, RUG, lantern + Vector3(0.0, 0.003, 0.0), Vector3.ZERO, 28, 0.003)
		kit.ring(1.85, 0.008, HONEY, lantern + Vector3(0.0, 0.010, 0.0), Vector3.ZERO, 28)

		# Detailed brass storm lantern with wire guard cage, flared storm hat, bail handle, and separate glowing chimney.
		var lb: Vector3 = lantern + Vector3(0.0, 0.013, 0.0)
		kit.can(0.24, 0.19, 0.11, BRASS, lb, Vector3.ZERO, 14, 0.02, RoundKit.GLASS)
		kit.ring(0.21, 0.022, BRASS_DARK, lb + Vector3(0.0, 0.10, 0.0), Vector3.ZERO, 14)
		# Glowing glass chimney (GLOW material, separate from brass frame).
		kit.can(0.145, 0.135, 0.34, LAMP, lb + Vector3(0.0, 0.11, 0.0), Vector3.ZERO, 14, 0.02, RoundKit.GLOW)
		# Four protective brass guard struts around the glass.
		for k: int in 4:
			var a: float = float(k) * TAU / 4.0 + 0.4
			var r_in: Vector3 = Vector3(cos(a) * 0.185, 0.10, sin(a) * 0.185)
			var r_top: Vector3 = Vector3(cos(a) * 0.180, 0.46, sin(a) * 0.180)
			kit.rod(lb + r_in, lb + r_top, 0.012, BRASS_DARK, 5)
		# Flared brass storm hat + vent cap + carry bail.
		var hat_line: Array[Vector2] = [
			Vector2(0.28, 0.45), Vector2(0.26, 0.49), Vector2(0.13, 0.56), Vector2(0.08, 0.61), Vector2(0.0, 0.62),
		]
		kit.lathe(hat_line, [BRASS_DARK, BRASS, BRASS.lightened(0.08), BRASS_DARK, BRASS_DARK], lb, Vector3.ZERO, 14, RoundKit.GLASS)
		kit.ring(0.06, 0.014, BRASS_DARK, lb + Vector3(0.0, 0.64, 0.0), Vector3(0.0, 0.0, 90.0), 10))


# ==============================================================================
# 13. AFTER THE ENDING: FOLDED BLANKET STACK & KITCHEN HATCH (<= 2,500 tris)
# ==============================================================================

static func build_after_plain(parent: Node3D, pile_at: Vector3, kitchen_at: Vector3, blankets: Array[Color]) -> void:
	RoundKit.node(parent, "BlanketStack", "qh_blanket_stack", func(kit: RoundKit) -> void:
		# Low rounded wooden pallet/bench with stubby feet.
		for sx: float in [-0.44, 0.44]:
			for sz: float in [-0.28, 0.28]:
				kit.can(0.045, 0.055, 0.12, WOOD_DARK, Vector3(sx, 0.0, sz), Vector3.ZERO, 6)
		kit.box(Vector3(1.12, 0.14, 0.82), WOOD, Vector3(0.0, 0.19, 0.0), Vector3.ZERO, 0.06, 0.03)
		# Five plump folded blankets with soft rounded fold seams.
		for i: int in 5:
			var col: Color = blankets[i % blankets.size()]
			var oy: float = 0.33 + float(i) * 0.135
			var ox: float = 0.035 * float((i % 3) - 1)
			var yaw: float = [-3.0, 2.5, -1.8, 3.2, -2.0][i]
			kit.box(Vector3(0.94, 0.125, 0.66), col, Vector3(ox, oy, 0.0), Vector3(0.0, yaw, 0.0), 0.09, 0.05)
			# Soft fold crease along the front edge.
			kit.box(Vector3(0.86, 0.022, 0.04), col.darkened(0.20), Vector3(ox, oy, 0.32), Vector3(0.0, yaw, 0.0), 0.01, 0.008), pile_at)

	RoundKit.node(parent, "KitchenHatch", "qh_kitchen_hatch", func(kit: RoundKit) -> void:
		kit.box(Vector3(1.58, 0.50, 0.06), WOOD_DARK, Vector3(0.0, 0.45, 0.0), Vector3.ZERO, 0.05, 0.018)
		kit.box(Vector3(1.48, 0.40, 0.05), CREAM, Vector3(0.0, 0.45, 0.015), Vector3.ZERO, 0.04, 0.014), kitchen_at)
