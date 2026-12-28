class_name PetModel
extends Node3D
## A companion that Kestrel sells (SpecialPets): one builder each, sculpted with RoundKit.
## It stands on y 0, faces -Z as every companion does, and moves its feet when `pace` says it walks.
## No teal, amber or red: those three mean a reading (README, Palette).

const GREY := Color(0.55, 0.53, 0.52)
const BROWN := Color(0.42, 0.29, 0.20)
const PINK := Color(0.88, 0.66, 0.62)
const EYE := Color(0.07, 0.07, 0.08)
const SKIN := Color(0.49, 0.47, 0.32)
const HORN := Color(0.36, 0.27, 0.16)
const HORN_LIGHT := Color(0.58, 0.46, 0.27)
const PLASTIC: Color = ScopeTheme.ENAMEL
const PLASTIC_WORN: Color = ScopeTheme.ENAMEL_LIP
const DARK: Color = ScopeTheme.GLASS_LINE
const LAMP := Color(0.62, 0.86, 0.58)
const STEPS_S: float = 9.0
## On the farm it is this much larger than life, as the other companions are, or the wheels would hide it.
const FARM_SCALE: float = 1.8

# Warm Mars tones for sculptural shading (light on top, darker low down and in creases).
const GREY_TOP := Color(0.67, 0.64, 0.62)
const GREY_LOW := Color(0.40, 0.38, 0.38)
const GREY_BELLY := Color(0.80, 0.77, 0.73)
const BROWN_TOP := Color(0.54, 0.38, 0.26)
const BROWN_LOW := Color(0.29, 0.19, 0.13)
const BROWN_PATCH := Color(0.85, 0.78, 0.67)
const PINK_DEEP := Color(0.70, 0.46, 0.45)
const PINK_TAIL := Color(0.83, 0.60, 0.57)
const WHISKER := Color(0.90, 0.87, 0.82)
const SCARF := Color(0.49, 0.28, 0.40)
const SCARF_TRIM := Color(0.88, 0.81, 0.70)
const SHINE := Color(0.98, 0.96, 0.93)

const SHELL_GROOVE := Color(0.21, 0.15, 0.09)
const SHELL_RIM := Color(0.48, 0.37, 0.22)
const SHELL_CAP := Color(0.79, 0.69, 0.48)
const PLASTRON := Color(0.67, 0.59, 0.43)
const SKIN_TOP := Color(0.61, 0.59, 0.42)
const SKIN_FOLD := Color(0.32, 0.31, 0.20)
const NAIL := Color(0.83, 0.77, 0.63)

const BUMPER := Color(0.20, 0.19, 0.21)
const BUMPER_EDGE := Color(0.32, 0.31, 0.33)
const BUMPER_SCUFF := Color(0.44, 0.41, 0.39)
const ENAMEL_SCUFF := Color(0.76, 0.71, 0.63)
const TAPE := Color(0.81, 0.71, 0.55)
const GOOGLY_WHITE := Color(0.96, 0.94, 0.90)

var id: String = ""
## 0.0 stands still, 1.0 walks (PetFollower).
var pace: float = 0.0
## How much of a companion's usual hop it has.
var hop: float = 1.0
## Its widest side and its height, m: what the stand in the Long List goes by.
var wide_m: float = 0.6
var tall_m: float = 0.3
var _clock_s: float = 0.0
## What swings to and fro as it walks, and what goes round.
var _feet: Array[Node3D] = []
var _brush: Node3D


static func make(pet_id: String) -> PetModel:
	var made := PetModel.new()
	made.id = pet_id
	made.name = "PetModel"
	match pet_id:
		"two_rats":
			made._build_rats()
		"tortoise":
			made._build_tortoise()
		"robot_vacuum":
			made._build_vacuum()
	return made


func _process(delta: float) -> void:
	_clock_s = fmod(_clock_s + delta * pace, 3600.0)
	for i: int in _feet.size():
		# Neighbors step in turn.
		_feet[i].rotation.x = sin(_clock_s * STEPS_S + (PI if i % 2 == 1 else 0.0)) * 0.5 * pace
	if _brush != null:
		_brush.rotation.y = -_clock_s * STEPS_S * 1.5


# --- Two rats ------------------------------------------------------------------

func _build_rats() -> void:
	hop = 0.35
	wide_m = 0.76
	tall_m = 0.21
	# Grey rat leads slightly to the left with a warm plum scarf and a small notch in its right ear.
	_rat(Vector3(-0.114, 0.0, -0.056), 0.13, true)
	# Brown rat trots slightly behind to the right with a cream saddle patch and a curlier tail.
	_rat(Vector3(0.118, 0.0, 0.076), -0.19, false)


func _rat(at: Vector3, turn: float, is_grey: bool) -> void:
	var rat := Node3D.new()
	rat.name = "Rat"
	rat.position = at
	rat.rotation.y = turn
	add_child(rat)
	var key: String = "pet_rat_grey_body" if is_grey else "pet_rat_brown_body"
	_kit_node(rat, "Body", key, _draw_rat_body.bind(is_grey))
	# Two separate round dark eyes perched high enough to read from the 38-deg game camera.
	var eye_y: float = 0.136 if is_grey else 0.131
	var eye_z: float = -0.190 if is_grey else -0.184
	var eye_x: float = 0.036 if is_grey else 0.038
	var eye_s: float = 0.027 if is_grey else 0.026
	for side: float in [-1.0, 1.0]:
		_eye_node(rat, Vector3(eye_x * side, eye_y, eye_z), Vector3.ONE * eye_s)
	# Four hip-jointed paws: nimble little hands in front, wider hind feet behind.
	for side: float in [-1.0, 1.0]:
		_kit_foot(rat, Vector3(0.044 * side, 0.040, -0.088), "pet_rat_hand", _draw_rat_paw.bind(false))
		_kit_foot(rat, Vector3(0.052 * side, 0.044, 0.095), "pet_rat_hind", _draw_rat_paw.bind(true))


static func _draw_rat_body(kit: RoundKit, is_grey: bool) -> void:
	var fur_top: Color = GREY_TOP if is_grey else BROWN_TOP
	var fur_mid: Color = GREY if is_grey else BROWN
	var fur_low: Color = GREY_LOW if is_grey else BROWN_LOW
	# One continuous soft pear-shaped body from nose (-Z) to plump rump (+Z).
	# [z, center_y, half_width_x, half_height_y]
	var sections: Array = [
		[-0.244, 0.108, 0.002, 0.002],
		[-0.232, 0.111, 0.020, 0.018],
		[-0.206, 0.120, 0.039, 0.033],
		[-0.172, 0.128, 0.054, 0.046],
		[-0.130, 0.121, 0.053, 0.048],
		[-0.072, 0.110, 0.064, 0.058],
		[-0.004, 0.107, 0.078, 0.069],
		[0.064, 0.105, 0.082, 0.072],
		[0.126, 0.098, 0.070, 0.062],
		[0.168, 0.086, 0.038, 0.036],
		[0.184, 0.078, 0.002, 0.002],
	]
	if not is_grey:
		# Brown rat is slightly plumper in the rump and holds its nose a touch lower.
		for idx: int in sections.size():
			var s: Array = sections[idx]
			if idx >= 5 and idx <= 9:
				s[2] *= 1.04
				s[3] *= 1.03
			elif idx <= 3:
				s[1] -= 0.005
	const SIDES: int = 10
	var rows: Array[PackedVector3Array] = []
	for s: Array in sections:
		var z: float = s[0]
		var cy: float = s[1]
		var rx: float = s[2]
		var ry: float = s[3]
		var row := PackedVector3Array()
		for j: int in SIDES:
			var a: float = TAU * (j + 0.5) / SIDES
			var ca: float = cos(a)
			var sa: float = sin(a)
			var y_off: float = sa * ry * (0.86 if sa < 0.0 else 1.05)
			row.append(Vector3(ca * rx, cy + y_off, z))
		rows.append(row)
	var tints: Array[Color] = []
	for j: int in SIDES:
		var sa: float = sin(TAU * (j + 0.5) / SIDES)
		if sa > 0.35:
			tints.append(fur_top)
		elif sa < -0.45:
			tints.append(GREY_BELLY if is_grey else fur_low)
		elif sa < -0.15:
			tints.append(fur_low)
		else:
			tints.append(fur_mid)
	kit.skin(rows, tints, true, RoundKit.MATTE, false, false, true)

	# Chubby cheeks, soft pink nose, white eye glints, and swept-back whiskers.
	var head_dy: float = 0.0 if is_grey else -0.005
	kit.ball(Vector3(0.028, 0.022, 0.024), PINK, Vector3(0.0, 0.109 + head_dy, -0.244), Vector3.ZERO, 6)
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.044, 0.036, 0.044), fur_top.lerp(PINK, 0.16), Vector3(0.034 * side, 0.108 + head_dy, -0.194), Vector3(0.0, -16.0 * side, 0.0), 5)
		var ex: float = (0.036 if is_grey else 0.038) * side
		var ey: float = 0.136 if is_grey else 0.131
		var ez: float = -0.190 if is_grey else -0.184
		kit.ball(Vector3.ONE * 0.0075, SHINE, Vector3(ex + 0.003 * side, ey + 0.005, ez - 0.011), Vector3.ZERO, 4)
		# Two crisp whiskers per cheek swept gently back so they read cleanly without widening the AABB.
		for w: int in 2:
			var wy: float = 0.108 + head_dy + (w * 2 - 1) * 0.006
			var wz: float = -0.222 + w * 0.005
			var tip := Vector3(0.068 * side, wy + (w * 2 - 1) * 0.008 - 0.002, wz + 0.018)
			kit.tube([Vector3(0.022 * side, wy, wz), tip] as Array[Vector3], 0.0024, WHISKER, 4, 0.35)

	# Big round ears with concave pink insides (grey rat has a visible notch in its right ear).
	for side: float in [-1.0, 1.0]:
		var notched: bool = is_grey and side > 0.0
		var ear_pos := Vector3(0.044 * side, 0.172 + head_dy, -0.138)
		var ear_rot := Vector3(16.0, -24.0 * side, -20.0 * side + (8.0 if not is_grey else 0.0))
		_draw_rat_ear(kit, ear_pos, ear_rot, fur_mid, fur_top, notched)

	# Individual personality detail: plum scarf on grey rat, cream saddle patch on brown rat.
	if is_grey:
		kit.ring(0.053, 0.017, SCARF, Vector3(0.0, 0.114, -0.112), Vector3(84.0, 0.0, 4.0), 8, RoundKit.MATTE, 0.9)
		kit.ring(0.056, 0.007, SCARF_TRIM, Vector3(0.0, 0.115, -0.107), Vector3(84.0, 0.0, 4.0), 8, RoundKit.MATTE, 0.9)
		# Trailing scarf tail tucked along the left flank.
		var tail_rows: Array[PackedVector3Array] = [
			PackedVector3Array([Vector3(-0.044, 0.114, -0.108), Vector3(-0.054, 0.116, -0.098), Vector3(-0.058, 0.113, -0.086)]),
			PackedVector3Array([Vector3(-0.052, 0.094, -0.094), Vector3(-0.062, 0.096, -0.082), Vector3(-0.065, 0.092, -0.070)]),
			PackedVector3Array([Vector3(-0.054, 0.074, -0.076), Vector3(-0.064, 0.076, -0.064), Vector3(-0.066, 0.071, -0.052)]),
		]
		kit.skin(tail_rows, [SCARF, SCARF_TRIM], false, RoundKit.MATTE, false, true)
	else:
		# Warm cream saddle patch draped across the brown rat's shoulders and upper back.
		kit.ball(Vector3(0.152, 0.086, 0.124), BROWN_PATCH, Vector3(0.006, 0.126, -0.010), Vector3(-8.0, 12.0, -14.0), 7)
		kit.ball(Vector3(0.062, 0.046, 0.066), BROWN_PATCH, Vector3(-0.036, 0.120, 0.064), Vector3(0.0, -15.0, 22.0), 5)

	# Tapering tail that curls naturally on the ground (kept above y = 0.008 so feet sit on y = 0).
	var knots: Array[Vector3]
	if is_grey:
		knots = [
			Vector3(0.0, 0.072, 0.172),
			Vector3(0.022, 0.040, 0.236),
			Vector3(0.054, 0.016, 0.304),
			Vector3(0.076, 0.012, 0.360),
			Vector3(0.052, 0.011, 0.400),
		]
	else:
		knots = [
			Vector3(0.0, 0.068, 0.174),
			Vector3(-0.020, 0.038, 0.238),
			Vector3(-0.050, 0.016, 0.304),
			Vector3(-0.062, 0.012, 0.358),
			Vector3(-0.026, 0.011, 0.396),
		]
	kit.tube(RoundKit.curve(knots, 1), 0.015, PINK_TAIL, 5, 0.24)


static func _draw_rat_ear(kit: RoundKit, at: Vector3, turn: Vector3, outer: Color, edge: Color, notched: bool) -> void:
	kit.frame = RoundKit.pose(at, turn)
	var rows: Array[PackedVector3Array] = []
	const STEPS: int = 8
	for ring_i: int in 3:
		var r: float = [0.001, 0.023, 0.034][ring_i]
		var z_off: float = [0.008, 0.006, 0.0][ring_i]
		var row := PackedVector3Array()
		for j: int in STEPS:
			var a: float = TAU * j / STEPS
			var scale_r: float = r
			if notched and ring_i == 2 and j == 1:
				scale_r *= 0.54
			row.append(Vector3(cos(a) * scale_r * 0.92, sin(a) * scale_r * 1.06, z_off))
		rows.append(row)
	kit.skin(rows, [outer, edge], true, RoundKit.MATTE)
	# Concave pink inner ear facing forward (-Z).
	var inner_rows: Array[PackedVector3Array] = []
	for ring_i: int in 3:
		var r: float = [0.001, 0.017, 0.027][ring_i]
		var z_off: float = [0.001, -0.002, -0.004][ring_i]
		var row := PackedVector3Array()
		for j: int in STEPS:
			var a: float = TAU * j / STEPS
			var scale_r: float = r
			if notched and ring_i == 2 and j == 1:
				scale_r *= 0.54
			row.append(Vector3(cos(a) * scale_r * 0.85, sin(a) * scale_r * 0.98, z_off))
		inner_rows.append(row)
	kit.skin(inner_rows, [PINK_DEEP, PINK], true, RoundKit.MATTE, true)
	kit.frame = Transform3D.IDENTITY


static func _draw_rat_paw(kit: RoundKit, is_hind: bool) -> void:
	var drop: float = 0.044 if is_hind else 0.040
	var leg_r: float = 0.013 if is_hind else 0.010
	kit.tube([Vector3(0.0, 0.008, 0.0), Vector3(0.0, -drop + 0.010, -0.004)] as Array[Vector3], leg_r, PINK_TAIL, 5, 0.8)
	var pad_w: float = 0.025 if is_hind else 0.021
	var pad_l: float = 0.036 if is_hind else 0.028
	kit.ball(Vector3(pad_w, 0.014, pad_l), PINK, Vector3(0.0, -drop + 0.007, -0.012), Vector3.ZERO, 5)
	# Three cute rounded toes fanning forward.
	for t: int in [-1, 0, 1]:
		var tx: float = t * (0.0078 if is_hind else 0.0064)
		var tz: float = -0.027 if is_hind else -0.022
		if t == 0:
			tz -= 0.004
		kit.square_box(Vector3(0.006, 0.007, 0.010), PINK, Vector3(tx, -drop + 0.0035, tz))


# --- Tortoise ------------------------------------------------------------------

func _build_tortoise() -> void:
	hop = 0.12
	wide_m = 0.7
	tall_m = 0.32
	_kit_node(self, "Body", "pet_tortoise_body", _draw_tortoise_body)
	# Two separate round dark eyes beneath heavy eyelids.
	for side: float in [-1.0, 1.0]:
		_eye_node(self, Vector3(0.038 * side, 0.214, -0.354), Vector3.ONE * 0.023)
	# Four thick columnar legs with rounded nails, swinging from hip joints.
	for side: float in [-1.0, 1.0]:
		_kit_foot(self, Vector3(0.145 * side, 0.098, -0.135), "pet_tortoise_leg_f", _draw_tortoise_leg.bind(true))
		_kit_foot(self, Vector3(0.148 * side, 0.098, 0.155), "pet_tortoise_leg_b", _draw_tortoise_leg.bind(false))


static func _draw_tortoise_body(kit: RoundKit) -> void:
	# Domed carapace with a clearly flared marginal rim and dark seams.
	var dome_profile: Array = [
		[0.005, 0.088, PLASTRON],
		[0.78, 0.088, PLASTRON],
		[0.92, 0.102, SHELL_GROOVE],
		[1.06, 0.118, SHELL_RIM],
		[0.98, 0.144, SHELL_GROOVE],
		[0.90, 0.196, HORN],
		[0.72, 0.252, HORN],
		[0.46, 0.290, HORN_LIGHT],
		[0.005, 0.308, SHELL_CAP],
	]
	const SIDES: int = 14
	var shell_rows: Array[PackedVector3Array] = []
	var shell_tints: Array[Color] = []
	for step: Array in dome_profile:
		var sc: float = step[0]
		var y: float = step[1]
		shell_tints.append(step[2])
		var row := PackedVector3Array()
		for j: int in SIDES:
			var a: float = TAU * (j + 0.5) / SIDES
			var ca: float = cos(a)
			var sa: float = sin(a)
			var flare: float = 1.0 + (0.035 * cos(a * 7.0) if absf(y - 0.118) < 0.005 else 0.0)
			var rx: float = 0.188 * sc * flare
			var rz: float = 0.234 * sc * flare
			row.append(Vector3(ca * rx, y, 0.020 + sa * rz))
		shell_rows.append(row)
	kit.skin(shell_rows, shell_tints, true, RoundKit.MATTE)

	# Marginal rim scute accents flaring gently around the lower skirt edge.
	for j: int in 10:
		var a: float = TAU * (j + 0.5) / 10.0
		var mx: float = cos(a) * 0.190
		var mz: float = 0.020 + sin(a) * 0.235
		var rim_tint: Color = HORN_LIGHT if j % 2 == 0 else SHELL_RIM
		kit.frame = RoundKit.pose(Vector3(mx, 0.118, mz), Vector3(0.0, -rad_to_deg(a), 0.0))
		kit.square_box(Vector3(0.024, 0.016, 0.056), rim_tint, Vector3.ZERO)
	kit.frame = Transform3D.IDENTITY

	# Raised beveled scute plates: 3 vertebral down the spine, 6 costal along the flanks.
	var vert_z: Array[float] = [-0.115, 0.020, 0.152]
	var vert_y: Array[float] = [0.278, 0.305, 0.274]
	var vert_pitch: Array[float] = [-30.0, 0.0, 32.0]
	for i: int in 3:
		_draw_scute(kit, Vector3(0.0, vert_y[i], vert_z[i]), Vector3(vert_pitch[i], 0.0, 0.0), Vector3(0.062, 0.018, 0.056))
		for side: float in [-1.0, 1.0]:
			var cy: float = vert_y[i] - 0.056
			var cx: float = (0.128 if i == 1 else 0.112) * side
			var cz: float = vert_z[i] * 0.92
			var rot := Vector3(vert_pitch[i] * 0.65, -10.0 * side * (i - 1), -48.0 * side)
			_draw_scute(kit, Vector3(cx, cy, cz), rot, Vector3(0.050, 0.016, 0.050))

	# Wrinkled neck sculpted as a single ridged curving skin (horizontal folds built into geometry).
	var neck_pts: Array[Vector3] = [
		Vector3(0.0, 0.130, -0.175),
		Vector3(0.0, 0.142, -0.205),
		Vector3(0.0, 0.152, -0.228),
		Vector3(0.0, 0.164, -0.252),
		Vector3(0.0, 0.176, -0.274),
		Vector3(0.0, 0.188, -0.296),
		Vector3(0.0, 0.200, -0.322),
	]
	var neck_radii: Array[float] = [0.046, 0.052, 0.041, 0.049, 0.039, 0.045, 0.036]
	var neck_tints: Array[Color] = [SKIN_FOLD, SKIN_TOP, SKIN_FOLD, SKIN_TOP, SKIN_FOLD, SKIN_TOP]
	var neck_rows: Array[PackedVector3Array] = []
	const NECK_SIDES: int = 8
	for i: int in neck_pts.size():
		var way: Vector3 = (neck_pts[mini(i + 1, neck_pts.size() - 1)] - neck_pts[maxi(i - 1, 0)]).normalized()
		var side_v: Vector3 = way.cross(Vector3.UP).normalized()
		var up_v: Vector3 = side_v.cross(way).normalized()
		var r: float = neck_radii[i]
		var row := PackedVector3Array()
		for j: int in NECK_SIDES:
			var a: float = TAU * (j + 0.5) / NECK_SIDES
			row.append(neck_pts[i] + (side_v * cos(a) + up_v * sin(a) * 0.92) * r)
		neck_rows.append(row)
	kit.skin(neck_rows, neck_tints, true, RoundKit.MATTE)

	# Kind old head: rounded cranium, soft lower jaw, gentle smiling beak crease, and heavy eyelids.
	kit.ball(Vector3(0.098, 0.084, 0.118), SKIN_TOP, Vector3(0.0, 0.206, -0.336), Vector3(-6.0, 0.0, 0.0), 10)
	kit.ball(Vector3(0.074, 0.048, 0.078), SKIN, Vector3(0.0, 0.186, -0.352), Vector3(8.0, 0.0, 0.0), 8)
	kit.ball(Vector3(0.058, 0.011, 0.032), SKIN_FOLD, Vector3(0.0, 0.186, -0.376), Vector3.ZERO, 6)
	# Gentle cream-olive lower beak lip for a kind old smile.
	kit.ball(Vector3(0.050, 0.014, 0.026), PLASTRON, Vector3(0.0, 0.178, -0.375), Vector3.ZERO, 6)
	for side: float in [-1.0, 1.0]:
		# Heavy sleepy upper eyelid resting gently over the top of the eye.
		kit.ball(Vector3(0.031, 0.019, 0.031), SKIN_FOLD, Vector3(0.037 * side, 0.225, -0.352), Vector3(12.0, 0.0, -18.0 * side), 6)
		# Soft lower cheek pouch.
		kit.ball(Vector3(0.025, 0.014, 0.026), SKIN_TOP, Vector3(0.036 * side, 0.201, -0.352), Vector3.ZERO, 6)
		# Tiny eye shine & nostril dot.
		kit.ball(Vector3.ONE * 0.006, SHINE, Vector3(0.041 * side, 0.217, -0.363), Vector3.ZERO, 5)
		kit.square_box(Vector3.ONE * 0.0055, SKIN_FOLD, Vector3(0.011 * side, 0.204, -0.390))

	# Short stubby tail tucked behind.
	kit.tube([Vector3(0.0, 0.102, 0.230), Vector3(0.0, 0.078, 0.278), Vector3(0.0, 0.064, 0.304)] as Array[Vector3], 0.022, SKIN, 5, 0.35)


static func _draw_scute(kit: RoundKit, at: Vector3, turn: Vector3, half_size: Vector3) -> void:
	# Raised hexagonal beveled plate with dark seam base, warm horn slope, and light worn cap.
	var rows: Array[PackedVector3Array] = []
	const STEPS: int = 6
	var rings: Array = [
		[1.02, -half_size.y * 0.35],
		[0.92, half_size.y * 0.35],
		[0.58, half_size.y * 0.92],
		[0.02, half_size.y * 1.0],
	]
	for r_spec: Array in rings:
		var sc: float = r_spec[0]
		var y: float = r_spec[1]
		var row := PackedVector3Array()
		for j: int in STEPS:
			var a: float = TAU * (j + 0.5) / STEPS
			row.append(Vector3(cos(a) * half_size.x * sc, y, sin(a) * half_size.z * sc))
		rows.append(row)
	kit.frame = RoundKit.pose(at, turn)
	kit.skin(rows, [SHELL_GROOVE, HORN_LIGHT, SHELL_CAP], true, RoundKit.MATTE)
	kit.frame = Transform3D.IDENTITY


static func _draw_tortoise_leg(kit: RoundKit, is_front: bool) -> void:
	# Origin is the hip joint (y = 0.098). Sole sits cleanly on y = -0.098 (world y = 0).
	var leg_line: Array[Vector2] = [
		Vector2(0.002, -0.098),
		Vector2(0.045, -0.098),
		Vector2(0.047, -0.080),
		Vector2(0.041, -0.042),
		Vector2(0.045, -0.004),
		Vector2(0.036, 0.016),
		Vector2(0.002, 0.022),
	]
	kit.lathe(leg_line, [SKIN_FOLD, SKIN, SKIN, SKIN_TOP, SKIN, SKIN_FOLD], Vector3.ZERO, Vector3.ZERO, 8)
	kit.ball(Vector3(0.048, 0.024, 0.026), SKIN_TOP, Vector3(0.0, -0.056, -0.030), Vector3.ZERO, 5)
	# Three chunky warm-cream nails peeking forward from the sole.
	var spread: float = 0.022 if is_front else 0.020
	for t: int in [-1, 0, 1]:
		var nx: float = t * spread
		var nz: float = -0.045 - (0.007 if t == 0 else 0.0)
		kit.ball(Vector3(0.018, 0.018, 0.026), NAIL, Vector3(nx, -0.089, nz), Vector3(14.0, -t * 14.0, 0.0), 5)


# --- Robot vacuum --------------------------------------------------------------

func _build_vacuum() -> void:
	hop = 0.0
	wide_m = 0.54
	tall_m = 0.26
	_kit_node(self, "Body", "pet_vacuum_body", _draw_vacuum_body)
	# Status lamp with unshaded glow so it says it is trying.
	_kit_node(self, "Lamp", "pet_vacuum_lamp", _draw_vacuum_lamp, Vector3.ZERO, Vector3.ZERO, RoundKit.GLOW)
	# Two stuck-on googly eyes: slightly lopsided pupils tilted a touch upward for game-camera readability.
	_eye_node(self, Vector3(-0.072, 0.152, -0.165), Vector3.ONE * 0.030)
	_eye_node(self, Vector3(0.078, 0.146, -0.162), Vector3.ONE * 0.026)
	# Spinning side brush on the front-right corner.
	_brush = Node3D.new()
	_brush.name = "Brush"
	_brush.position = Vector3(0.168, 0.018, -0.168)
	add_child(_brush)
	_kit_node(_brush, "Bristles", "pet_vacuum_brush", _draw_vacuum_brush)


static func _draw_vacuum_body(kit: RoundKit) -> void:
	# Main worn enamel chassis with softly beveled rim and recessed top lid seam.
	var body_line: Array[Vector2] = [
		Vector2(0.002, 0.012),
		Vector2(0.205, 0.012),
		Vector2(0.232, 0.024),
		Vector2(0.236, 0.042),
		Vector2(0.236, 0.096),
		Vector2(0.228, 0.114),
		Vector2(0.210, 0.122),
		Vector2(0.168, 0.123),
		Vector2(0.158, 0.118),
		Vector2(0.146, 0.125),
		Vector2(0.002, 0.126),
	]
	var body_tints: Array[Color] = [
		DARK, DARK, DARK, PLASTIC_WORN, PLASTIC, PLASTIC, PLASTIC_WORN, DARK, PLASTIC_WORN, PLASTIC
	]
	kit.lathe(body_line, body_tints, Vector3.ZERO, Vector3.ZERO, 20)

	# Raised center button/lidar puck and worn enamel scuff marks on top.
	kit.can(0.042, 0.038, 0.018, DARK, Vector3(0.0, 0.125, -0.008), Vector3.ZERO, 12, 0.005)
	kit.can(0.026, 0.024, 0.007, PLASTIC_WORN, Vector3(0.0, 0.141, -0.008), Vector3.ZERO, 10, 0.002)
	kit.ball(Vector3(0.105, 0.008, 0.072), ENAMEL_SCUFF, Vector3(-0.082, 0.124, -0.020), Vector3(0.0, 24.0, 0.0), 6)
	kit.ball(Vector3(0.068, 0.007, 0.048), PLASTIC_WORN, Vector3(0.064, 0.124, -0.062), Vector3(0.0, -18.0, 0.0), 5)

	# Soft wrap-around front bumper (curved arc around -Z with dark rubber bevel and sensor window).
	var bumper_rows: Array[PackedVector3Array] = []
	const ARC_STEPS: int = 12
	var profile: Array[Vector2] = [
		Vector2(0.226, 0.034),
		Vector2(0.244, 0.036),
		Vector2(0.248, 0.056),
		Vector2(0.244, 0.080),
		Vector2(0.226, 0.082),
	]
	for p: Vector2 in profile:
		var row := PackedVector3Array()
		for i: int in ARC_STEPS + 1:
			var ang: float = -PI * 0.5 + lerpf(-1.82, 1.82, float(i) / ARC_STEPS)
			row.append(Vector3(cos(ang) * p.x, p.y, sin(ang) * p.x))
		bumper_rows.append(row)
	kit.skin(bumper_rows, [DARK, BUMPER, BUMPER_EDGE, BUMPER], false, RoundKit.MATTE)
	# Front bumper wear scuffs so it looks like a brave little veteran.
	kit.frame = RoundKit.pose(Vector3(-0.095, 0.058, -0.226), Vector3(0.0, 22.0, 0.0))
	kit.square_box(Vector3(0.042, 0.012, 0.010), BUMPER_SCUFF, Vector3.ZERO)
	kit.frame = RoundKit.pose(Vector3(0.115, 0.054, -0.216), Vector3(0.0, -28.0, 0.0))
	kit.square_box(Vector3(0.034, 0.010, 0.010), BUMPER_SCUFF, Vector3.ZERO)
	kit.frame = Transform3D.IDENTITY

	# Two side wheels and a small front caster touching y = 0 cleanly.
	for side: float in [-1.0, 1.0]:
		kit.can(0.032, 0.032, 0.034, DARK, Vector3(0.184 * side, 0.032, 0.025), Vector3(0.0, 0.0, 90.0 * side), 10, 0.006)
	kit.ball(Vector3(0.024, 0.024, 0.024), DARK, Vector3(0.0, 0.012, -0.175), Vector3.ZERO, 6)

	# Stuck-on googly eyes: white plastic domes with dark rims, slightly lopsided!
	var eye_specs: Array = [
		[Vector3(-0.074, 0.143, -0.144), 0.034, Vector3(-0.072, 0.152, -0.165)],
		[Vector3(0.076, 0.139, -0.142), 0.030, Vector3(0.078, 0.146, -0.162)],
	]
	for spec: Array in eye_specs:
		var pos: Vector3 = spec[0]
		var r: float = spec[1]
		var pupil: Vector3 = spec[2]
		kit.ball(Vector3(r * 2.08, r * 2.08, r * 1.48), DARK, pos + Vector3(0.0, 0.0, 0.004), Vector3.ZERO, 10)
		kit.ball(Vector3(r * 1.84, r * 1.84, r * 1.50), GOOGLY_WHITE, pos, Vector3.ZERO, 10)
		kit.ball(Vector3.ONE * 0.008, SHINE, pupil + Vector3(0.004, 0.006, -0.012), Vector3.ZERO, 5)

	# Mended back-right corner: terracotta patch plate, crossed kraft tape strips, and rivets.
	kit.frame = RoundKit.pose(Vector3(0.140, 0.123, 0.116), Vector3(0.0, 38.0, -4.0))
	kit.square_box(Vector3(0.102, 0.012, 0.058), ScopeTheme.TERRA_DARK, Vector3.ZERO)
	kit.frame = RoundKit.pose(Vector3(0.140, 0.129, 0.116), Vector3(0.0, 52.0, -4.0))
	kit.square_box(Vector3(0.122, 0.007, 0.020), TAPE, Vector3(0.0, 0.0, -0.008))
	kit.frame = RoundKit.pose(Vector3(0.142, 0.130, 0.118), Vector3(0.0, 20.0, -4.0))
	kit.square_box(Vector3(0.100, 0.007, 0.018), TAPE, Vector3(0.0, 0.0, 0.010))
	kit.frame = RoundKit.pose(Vector3(0.140, 0.123, 0.116), Vector3(0.0, 38.0, -4.0))
	for rx: float in [-0.034, 0.034]:
		kit.ball(Vector3.ONE * 0.010, DARK, Vector3(rx, 0.008, 0.0), Vector3.ZERO, 5)
	kit.frame = Transform3D.IDENTITY

	# Lamp housing bezel on the rear rim.
	kit.square_box(Vector3(0.064, 0.014, 0.028), DARK, Vector3(0.0, 0.123, 0.178))

	# Bent aerial wire rising from back-left with base grommet, kink, tie knot, and draped rag.
	kit.can(0.016, 0.012, 0.014, DARK, Vector3(-0.105, 0.120, 0.118), Vector3.ZERO, 8, 0.003)
	var aerial_path: Array[Vector3] = [
		Vector3(-0.105, 0.128, 0.118),
		Vector3(-0.114, 0.176, 0.130),
		Vector3(-0.132, 0.214, 0.152),
		Vector3(-0.116, 0.244, 0.168),
	]
	kit.tube(aerial_path, 0.0055, DARK, 5, 0.65)
	kit.ball(Vector3.ONE * 0.014, DARK, Vector3(-0.116, 0.246, 0.169), Vector3.ZERO, 5)
	# Tie knot where the terracotta rag clings to the aerial.
	kit.ball(Vector3(0.020, 0.018, 0.020), ScopeTheme.TERRA_DARK, Vector3(-0.124, 0.222, 0.156), Vector3.ZERO, 5)
	# Tied rag fluttering gently off the bent aerial.
	var rag_rows: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(-0.124, 0.236, 0.158), Vector3(-0.102, 0.234, 0.164), Vector3(-0.078, 0.228, 0.160), Vector3(-0.056, 0.220, 0.168)]),
		PackedVector3Array([Vector3(-0.125, 0.215, 0.154), Vector3(-0.100, 0.213, 0.166), Vector3(-0.074, 0.207, 0.162), Vector3(-0.052, 0.197, 0.172)]),
		PackedVector3Array([Vector3(-0.122, 0.194, 0.148), Vector3(-0.096, 0.192, 0.162), Vector3(-0.070, 0.188, 0.158), Vector3(-0.048, 0.182, 0.168)]),
	]
	kit.skin(rag_rows, [ScopeTheme.TERRA, ScopeTheme.TERRA_DARK], false, RoundKit.MATTE, false, true)


static func _draw_vacuum_lamp(kit: RoundKit) -> void:
	kit.ball(Vector3(0.046, 0.014, 0.018), LAMP, Vector3(0.0, 0.128, 0.178), Vector3.ZERO, 6, RoundKit.GLOW)


static func _draw_vacuum_brush(kit: RoundKit) -> void:
	kit.can(0.018, 0.015, 0.014, DARK, Vector3(0.0, -0.006, 0.0), Vector3.ZERO, 8, 0.003)
	for i: int in 3:
		var ang: float = i * TAU / 3.0
		var c: float = cos(ang)
		var s: float = sin(ang)
		var c2: float = cos(ang + 0.28)
		var s2: float = sin(ang + 0.28)
		var arm: Array[Vector3] = [
			Vector3(c * 0.012, 0.0, s * 0.012),
			Vector3(c * 0.048, -0.002, s * 0.048),
			Vector3(c2 * 0.082, -0.004, s2 * 0.082),
		]
		kit.tube(arm, 0.0065, HORN_LIGHT, 4, 0.32)
		var c3: float = cos(ang - 0.14)
		var s3: float = sin(ang - 0.14)
		kit.tube([Vector3(c * 0.014, 0.0, s * 0.014), Vector3(c3 * 0.074, -0.004, s3 * 0.074)] as Array[Vector3], 0.0042, TAPE, 4, 0.30)


# --- RoundKit helpers ----------------------------------------------------------

static func _kit_node(parent: Node3D, node_name: String, key: String, draw: Callable, at: Vector3 = Vector3.ZERO, turn: Vector3 = Vector3.ZERO, kind: int = RoundKit.MATTE) -> MeshInstance3D:
	var out: MeshInstance3D = RoundKit.node(parent, node_name, key, draw, at, turn)
	out.material_override = RoundKit._material(kind)
	return out


static func _eye_node(parent: Node3D, at: Vector3, size: Vector3) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.name = "Eye"
	out.mesh = RoundKit.made("pet_eye_ball", _draw_eye_ball)
	out.material_override = TunnelLook.flat_mat(EYE)
	out.position = at
	out.scale = size
	parent.add_child(out)
	return out


static func _draw_eye_ball(kit: RoundKit) -> void:
	kit.ball(Vector3.ONE, EYE, Vector3.ZERO, Vector3.ZERO, 6)


func _kit_foot(parent: Node3D, hip: Vector3, key: String, draw: Callable) -> void:
	var joint := Node3D.new()
	joint.name = "Foot"
	joint.position = hip
	parent.add_child(joint)
	_kit_node(joint, "Mesh", key, draw)
	_feet.append(joint)


# --- Shared static helpers (used by other scripts) -----------------------------

static func _box(at: Vector3, size: Vector3, color: Color, parent: Node3D) -> MeshInstance3D:
	var made: MeshInstance3D = TunnelLook.part(CuteLook.box_mesh(size, 0.3), at, TunnelLook.flat_mat(color))
	parent.add_child(made)
	return made


static func _ball(at: Vector3, size: Vector3, color: Color, parent: Node3D) -> MeshInstance3D:
	var made: MeshInstance3D = TunnelLook.part(TunnelLook.sphere(0.5), at, TunnelLook.flat_mat(color))
	made.scale = size
	parent.add_child(made)
	return made


static func _bar(from: Vector3, to: Vector3, thick: float, color: Color, parent: Node3D) -> MeshInstance3D:
	var made: MeshInstance3D = _box((from + to) / 2.0, Vector3(thick, thick, from.distance_to(to)), color, parent)
	var along: Vector3 = (to - from).normalized()
	made.basis = Basis.looking_at(along, Vector3.UP if absf(along.y) < 0.98 else Vector3.RIGHT)
	return made
