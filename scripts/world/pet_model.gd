class_name PetModel
extends Node3D
## A companion that Kestrel sells (SpecialPets): one builder each, sculpted with RoundKit.
## It stands on y 0, faces -Z as every companion does, and moves its feet when `pace` says it walks.
## No teal, amber or red: those three mean a reading (README, Palette).

const GREY := Color(0.57, 0.55, 0.54)
const BROWN := Color(0.45, 0.31, 0.21)
const PINK := Color(0.90, 0.68, 0.65)
const EYE := Color(0.07, 0.07, 0.08)
const SKIN := Color(0.50, 0.48, 0.33)
const HORN := Color(0.37, 0.28, 0.17)
const HORN_LIGHT := Color(0.58, 0.46, 0.27)
const PLASTIC: Color = ScopeTheme.ENAMEL
const PLASTIC_WORN: Color = ScopeTheme.ENAMEL_LIP
const DARK: Color = ScopeTheme.GLASS_LINE
const LAMP := Color(0.62, 0.86, 0.58)
const STEPS_S: float = 9.0
## On the farm it is this much larger than life, as the other companions are, or the wheels would hide it.
const FARM_SCALE: float = 1.8

# Warm Mars tones for soft sculptural shading.
const GREY_BELLY := Color(0.80, 0.77, 0.74)
const GREY_CHEEK := Color(0.59, 0.57, 0.56)
const BROWN_BELLY := Color(0.68, 0.55, 0.43)
const BROWN_CHEEK := Color(0.47, 0.33, 0.23)
const BROWN_PATCH := Color(0.86, 0.79, 0.68)
const PINK_DEEP := Color(0.73, 0.49, 0.48)
const PINK_TAIL := Color(0.86, 0.64, 0.61)
const WHISKER := Color(0.92, 0.89, 0.85)
const SCARF := Color(0.50, 0.28, 0.41)
const SCARF_TRIM := Color(0.89, 0.82, 0.72)
const SHINE := Color(0.98, 0.96, 0.94)
# The dark eyes are separate meshes. Their shines belong to the body.
const GREY_EYE := Vector3(0.056, 0.149, -0.160)
const BROWN_EYE := Vector3(0.056, 0.144, -0.158)
const GREY_EYE_RADIUS: float = 0.021
const BROWN_EYE_RADIUS: float = 0.0205
const TORTOISE_EYE := Vector3(0.038, 0.214, -0.354)
const TORTOISE_EYE_RADIUS: float = 0.0145
const TORTOISE_HIP_M: float = 0.098
const PUPILS: Array[Vector3] = [Vector3(-0.074, 0.151, -0.171), Vector3(0.076, 0.144, -0.167)]
const PUPIL_RADII: Array[float] = [0.017, 0.015]

const SHELL_GROOVE := Color(0.24, 0.17, 0.10)
const SHELL_BAND := Color(0.31, 0.23, 0.14)
const SHELL_MID := Color(0.34, 0.26, 0.16)
const SHELL_TOP := Color(0.42, 0.32, 0.19)
const SHELL_RIM := Color(0.50, 0.39, 0.23)
const SHELL_CAP := Color(0.79, 0.69, 0.48)
const PLASTRON := Color(0.67, 0.59, 0.43)
const SKIN_LIGHT := Color(0.56, 0.54, 0.38)
const SKIN_SOFT := Color(0.45, 0.43, 0.29)
const SKIN_LINE := Color(0.34, 0.32, 0.21)
const NAIL := Color(0.83, 0.77, 0.63)

const BUMPER := Color(0.20, 0.19, 0.21)
const BUMPER_EDGE := Color(0.31, 0.30, 0.32)
const BUMPER_SCUFF := Color(0.44, 0.41, 0.39)
const ENAMEL_SCUFF := Color(0.76, 0.71, 0.63)
const TAPE := Color(0.81, 0.71, 0.55)
const GOOGLY_WHITE := Color(0.97, 0.95, 0.92)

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
	made.add_to_group(HeroNotice.ALIVE)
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
		# The tortoise's flat sole is wide: the hip rises so a swung foot stays on the floor.
		if id == "tortoise":
			_feet[i].position.y = TORTOISE_HIP_M + _tortoise_lift(_feet[i].rotation.x)
	if _brush != null:
		_brush.rotation.y = -_clock_s * STEPS_S * 1.5


## How far below the floor the sole or the middle nail would reach at this swing, in model metres.
static func _tortoise_lift(swing: float) -> float:
	var sole: float = -TORTOISE_HIP_M * cos(swing) - 0.045 * absf(sin(swing))
	var nail: float = -0.089 * cos(swing) + 0.052 * sin(swing) - 0.009
	return maxf(0.0, -TORTOISE_HIP_M - minf(sole, nail))


# --- Two rats ------------------------------------------------------------------

func _build_rats() -> void:
	hop = 0.35
	wide_m = 0.76
	tall_m = 0.21
	# Grey rat leads slightly to the left with a cozy plum scarf and a soft notch in its right ear.
	_rat(Vector3(-0.106, 0.0, -0.095), 0.14, true)
	# Brown rat trots slightly behind to the right with a cream saddle patch and a smooth curled tail.
	_rat(Vector3(0.114, 0.0, 0.068), -0.18, false)


func _rat(at: Vector3, turn: float, is_grey: bool) -> void:
	var rat := Node3D.new()
	rat.name = "Rat"
	rat.position = at
	rat.rotation.y = turn
	add_child(rat)
	var key: String = "pet_rat_grey_body" if is_grey else "pet_rat_brown_body"
	_kit_node(rat, "Body", key, _draw_rat_body.bind(is_grey))
	# Big glossy 14-sided dark eyes perched on the head's surface so half the ball stands out clearly.
	var eye: Vector3 = GREY_EYE if is_grey else BROWN_EYE
	var radius: float = GREY_EYE_RADIUS if is_grey else BROWN_EYE_RADIUS
	for side: float in [-1.0, 1.0]:
		_eye_node(rat, eye * Vector3(side, 1, 1), radius)
	# Short, thick furry-topped legs tucked into the plump body with bigger, simpler paws.
	var hand_key: String = "pet_rat_grey_hand" if is_grey else "pet_rat_brown_hand"
	var hind_key: String = "pet_rat_grey_hind" if is_grey else "pet_rat_brown_hind"
	for side: float in [-1.0, 1.0]:
		_kit_foot(rat, Vector3(0.050 * side, 0.054, -0.062), hand_key, _draw_rat_paw.bind(false, is_grey))
		_kit_foot(rat, Vector3(0.058 * side, 0.058, 0.072), hind_key, _draw_rat_paw.bind(true, is_grey))


static func _rat_section_at(sections: Array, z: float) -> Vector3:
	# Returns Vector3(cy, rx, ry) linearly interpolated from the rat's exact body sections.
	for i: int in sections.size() - 1:
		var a: Array = sections[i]
		var b: Array = sections[i + 1]
		if z >= a[0] and z <= b[0]:
			var t: float = clampf((z - a[0]) / maxf(b[0] - a[0], 1e-5), 0.0, 1.0)
			return Vector3(lerpf(a[1], b[1], t), lerpf(a[2], b[2], t), lerpf(a[3], b[3], t))
	var last: Array = sections[-1]
	return Vector3(last[1], last[2], last[3])


static func _draw_rat_body(kit: RoundKit, is_grey: bool) -> void:
	var fur: Color = GREY if is_grey else BROWN
	var belly: Color = GREY_BELLY if is_grey else BROWN_BELLY
	var cheek_tint: Color = GREY_CHEEK if is_grey else BROWN_CHEEK
	var head_dy: float = 0.0 if is_grey else -0.005

	# Shorter, rounder plump-bean body from soft blunt muzzle (-Z) to chubby rump (+Z).
	# [z, center_y, half_width_x, half_height_y]
	var sections: Array = [
		[-0.204, 0.114, 0.002, 0.002],
		[-0.196, 0.116, 0.028, 0.025],
		[-0.178, 0.122, 0.049, 0.043],
		[-0.154, 0.129, 0.064, 0.057],
		[-0.124, 0.132, 0.071, 0.062],
		[-0.088, 0.125, 0.066, 0.058],
		[-0.056, 0.120, 0.067, 0.059],
		[-0.012, 0.116, 0.082, 0.070],
		[0.042, 0.113, 0.090, 0.076],
		[0.098, 0.105, 0.082, 0.070],
		[0.140, 0.094, 0.058, 0.052],
		[0.168, 0.082, 0.002, 0.002],
	]
	if not is_grey:
		for idx: int in sections.size():
			var s: Array = sections[idx]
			if idx >= 6 and idx <= 10:
				s[2] *= 1.03
				s[3] *= 1.03
			elif idx <= 4:
				s[1] += head_dy
	const SIDES: int = 18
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
			var y_off: float = sa * ry * (0.88 if sa < 0.0 else 1.04)
			row.append(Vector3(ca * rx, cy + y_off, z))
		rows.append(row)
	# One uniform fur colour across the whole body so smooth normals do the shading with zero stripes.
	kit.skin(rows, [fur], true, RoundKit.MATTE)

	# Softly rounded lighter belly nestled into the underside.
	kit.ball(Vector3(0.146, 0.088, 0.215), belly, Vector3(0.0, 0.076, 0.022), Vector3(4.0, 0.0, 0.0), 8)

	# Soft pink button nose, softly sunken 14-sided cheeks, touching eye shines, and two thin whiskers per side.
	kit.ball(Vector3(0.032, 0.025, 0.026), PINK, Vector3(0.0, 0.115 + head_dy, -0.204), Vector3.ZERO, 8)
	for side: float in [-1.0, 1.0]:
		# Smooth 14-sided cheek in near-fur tone sunk cleanly into the face so only a soft bulge shows.
		kit.ball(Vector3(0.056, 0.042, 0.052), cheek_tint, Vector3(0.031 * side, 0.112 + head_dy, -0.158), Vector3(0.0, -10.0 * side, 0.0), 14)
		var eye: Vector3 = GREY_EYE if is_grey else BROWN_EYE
		var radius: float = GREY_EYE_RADIUS if is_grey else BROWN_EYE_RADIUS
		# White eye shine touching the visible front-upper surface of the eye ball (never floating on fur).
		var glint_dir := Vector3(0.52 * side, 0.38, -0.76).normalized()
		kit.ball(Vector3.ONE * 0.010, SHINE, eye * Vector3(side, 1, 1) + glint_dir * (radius - 0.0015), Vector3.ZERO, 6)
		# Two thin, delicate whiskers per cheek.
		for w: int in 2:
			var wy: float = 0.112 + head_dy + (w * 2 - 1) * 0.007
			var wz: float = -0.184 + w * 0.005
			var tip := Vector3(0.072 * side, wy + (w * 2 - 1) * 0.007 - 0.002, wz + 0.020)
			kit.tube([Vector3(0.028 * side, wy, wz), tip] as Array[Vector3], 0.0013, WHISKER, 4, 0.30)

	# Big, round, soft-rimmed ears (14 sides) with concave pink insides.
	for side: float in [-1.0, 1.0]:
		var notched: bool = is_grey and side > 0.0
		var ear_pos := Vector3(0.054 * side, 0.165 + head_dy, -0.106)
		var ear_rot := Vector3(14.0, -26.0 * side, -22.0 * side + (6.0 if not is_grey else 0.0))
		_draw_rat_ear(kit, ear_pos, ear_rot, fur, notched)

	# Individual personality detail: plush round scarf roll on grey rat, smooth oval saddle patch on brown rat.
	if is_grey:
		# Elliptical plush roll (16 around neck x 10 around tube) so it looks round from the side too.
		var scarf_rows: Array[PackedVector3Array] = []
		const NECK_U: int = 16
		const TUBE_V: int = 10
		var neck_s: Vector3 = _rat_section_at(sections, -0.066)
		for iv: int in TUBE_V:
			var va: float = TAU * iv / float(TUBE_V)
			var vr_out: float = cos(va) * 0.013
			var vz_off: float = sin(va) * 0.014
			var row := PackedVector3Array()
			for iu: int in NECK_U:
				var ua: float = TAU * iu / float(NECK_U)
				var ca: float = cos(ua)
				var sa: float = sin(ua)
				var ry_fac: float = 0.90 if sa < 0.0 else 1.02
				var cx: float = ca * (neck_s.y + 0.002 + vr_out)
				var cy: float = neck_s.x + sa * (neck_s.z * ry_fac + 0.002 + vr_out)
				var cz: float = -0.066 + sa * 0.006 + vz_off
				row.append(Vector3(cx, cy, cz))
			scarf_rows.append(row)
		scarf_rows.append(scarf_rows[0])
		kit.skin(scarf_rows, [SCARF, SCARF, SCARF, SCARF_TRIM, SCARF, SCARF, SCARF, SCARF, SCARF, SCARF], true, RoundKit.MATTE)
		# Soft rounded loose scarf end lying snugly along the grey rat's outer left flank.
		var scarf_end: Array[Vector3] = [
			Vector3(-0.070, 0.114, -0.060),
			Vector3(-0.080, 0.106, -0.024),
			Vector3(-0.089, 0.100, 0.016),
			Vector3(-0.090, 0.095, 0.050),
		]
		kit.tube(RoundKit.curve(scarf_end, 2), 0.011, SCARF, 8, 0.78)
		kit.ball(Vector3(0.017, 0.012, 0.015), SCARF_TRIM, Vector3(-0.090, 0.094, 0.053), Vector3.ZERO, 6)
	else:
		# Smooth oval cream saddle patch sampled directly from the brown rat's exact body sections
		# and lifted cleanly above the fur all the way round so there is never a notch or cut.
		var patch_rows: Array[PackedVector3Array] = []
		const PATCH_SIDES: int = 18
		var ring_fracs: Array[float] = [0.0, 0.62, 1.0]
		var ring_lifts: Array[float] = [0.0052, 0.0044, 0.0018]
		for ri: int in ring_fracs.size():
			var frac: float = ring_fracs[ri]
			var lift: float = ring_lifts[ri]
			var row := PackedVector3Array()
			for j: int in PATCH_SIDES:
				var a: float = TAU * j / PATCH_SIDES
				var uz: float = sin(a) * frac
				var ux: float = cos(a) * frac
				var pz: float = 0.028 + uz * 0.068
				var sec: Vector3 = _rat_section_at(sections, pz)
				var theta: float = PI * 0.5 + ux * 0.92
				var px: float = cos(theta) * (sec.y + lift)
				var py: float = sec.x + sin(theta) * (sec.z + lift) * 1.04
				row.append(Vector3(px, py, pz))
			patch_rows.append(row)
		kit.skin(patch_rows, [BROWN_PATCH], true, RoundKit.MATTE)

	# Smooth tapering tails curving gently away from each other with no kinks or crossing.
	var knots: Array[Vector3]
	if is_grey:
		knots = [
			Vector3(0.0, 0.076, 0.156),
			Vector3(-0.022, 0.042, 0.228),
			Vector3(-0.046, 0.017, 0.306),
			Vector3(-0.058, 0.013, 0.374),
			Vector3(-0.044, 0.011, 0.418),
		]
	else:
		knots = [
			Vector3(0.0, 0.074, 0.156),
			Vector3(0.024, 0.042, 0.226),
			Vector3(0.050, 0.017, 0.302),
			Vector3(0.056, 0.013, 0.368),
			Vector3(0.032, 0.011, 0.412),
		]
	kit.tube(RoundKit.curve(knots, 2), 0.016, PINK_TAIL, 6, 0.24)


static func _draw_rat_ear(kit: RoundKit, at: Vector3, turn: Vector3, fur: Color, notched: bool) -> void:
	kit.frame = RoundKit.pose(at, turn)
	# Smooth closed ear shell with a soft rolled rim (14 sides).
	var rows: Array[PackedVector3Array] = []
	const STEPS: int = 14
	var rings: Array = [
		[0.002, 0.013],
		[0.043, 0.007],
		[0.044, -0.003],
		[0.033, -0.006],
		[0.002, 0.000],
	]
	for ring_i: int in rings.size():
		var r: float = rings[ring_i][0]
		var z_off: float = rings[ring_i][1]
		var row := PackedVector3Array()
		for j: int in STEPS:
			var a: float = TAU * j / STEPS
			var scale_r: float = r
			if notched and ring_i >= 1 and ring_i <= 3:
				if j == 2:
					scale_r *= 0.72
				elif j == 3:
					scale_r *= 0.84
			row.append(Vector3(cos(a) * scale_r * 0.94, sin(a) * scale_r * 1.04, z_off))
		rows.append(row)
	kit.skin(rows, [fur, fur, fur, PINK_DEEP], true, RoundKit.MATTE)
	kit.frame = Transform3D.IDENTITY


static func _draw_rat_paw(kit: RoundKit, is_hind: bool, is_grey: bool) -> void:
	var fur: Color = GREY if is_grey else BROWN
	var drop: float = 0.058 if is_hind else 0.054
	var top_r: float = 0.027 if is_hind else 0.022
	var mid_r: float = 0.019 if is_hind else 0.016
	# Short, thick furry upper leg with a rounded top nestled inside the body.
	var haunch: Array[Vector2] = [
		Vector2(0.002, -drop + 0.012),
		Vector2(mid_r, -drop + 0.014),
		Vector2(top_r, 0.002),
		Vector2(0.002, 0.024),
	]
	kit.lathe(haunch, [fur], Vector3.ZERO, Vector3.ZERO, 8)
	# Bigger, simpler plump pink paw resting cleanly on y = 0.
	var paw_w: float = 0.035 if is_hind else 0.029
	var paw_h: float = 0.018 if is_hind else 0.016
	var paw_l: float = 0.046 if is_hind else 0.038
	kit.ball(Vector3(paw_w, paw_h, paw_l), PINK, Vector3(0.0, -drop + paw_h * 0.5, -0.013), Vector3.ZERO, 7)


# --- Tortoise ------------------------------------------------------------------

func _build_tortoise() -> void:
	hop = 0.12
	wide_m = 0.7
	tall_m = 0.32
	_kit_node(self, "Body", "pet_tortoise_body", _draw_tortoise_body)
	# Two bigger, friendly dark eyes under a gentle brow.
	for side: float in [-1.0, 1.0]:
		_eye_node(self, TORTOISE_EYE * Vector3(side, 1, 1), TORTOISE_EYE_RADIUS)
	# Four thick columnar legs with soft folds and rounded nails, swinging from hip joints.
	for side: float in [-1.0, 1.0]:
		_kit_foot(self, Vector3(0.145 * side, TORTOISE_HIP_M, -0.135), "pet_tortoise_leg_f", _draw_tortoise_leg.bind(true))
		_kit_foot(self, Vector3(0.148 * side, TORTOISE_HIP_M, 0.155), "pet_tortoise_leg_b", _draw_tortoise_leg.bind(false))


static func _draw_tortoise_body(kit: RoundKit) -> void:
	# Smoothly domed carapace (26 sides) with a continuous soft flared lip and gentle blended tones.
	var dome_profile: Array = [
		[0.005, 0.088, PLASTRON],
		[0.80, 0.088, PLASTRON],
		[0.95, 0.098, SHELL_RIM],
		[1.06, 0.110, HORN_LIGHT],
		[1.08, 0.120, SHELL_RIM],
		[1.01, 0.134, SHELL_BAND],
		[0.95, 0.160, SHELL_MID],
		[0.88, 0.198, HORN],
		[0.74, 0.246, HORN],
		[0.52, 0.284, SHELL_TOP],
		[0.26, 0.304, SHELL_TOP],
		[0.005, 0.310, SHELL_TOP],
	]
	const SIDES: int = 26
	var shell_rows: Array[PackedVector3Array] = []
	var shell_tints: Array[Color] = []
	for step: Array in dome_profile:
		var sc: float = step[0]
		var y: float = step[1]
		shell_tints.append(step[2])
		var row := PackedVector3Array()
		for j: int in SIDES:
			var a: float = TAU * (j + 0.5) / SIDES
			var rx: float = 0.188 * sc
			var rz: float = 0.234 * sc
			row.append(Vector3(cos(a) * rx, y, 0.020 + sin(a) * rz))
		shell_rows.append(row)
	kit.skin(shell_rows, shell_tints, true, RoundKit.MATTE)

	# Raised beveled scute plates: 3 vertebral down the spine, 6 costal along the flanks.
	var vert_z: Array[float] = [-0.115, 0.020, 0.152]
	var vert_y: Array[float] = [0.278, 0.306, 0.274]
	var vert_pitch: Array[float] = [-30.0, 0.0, 32.0]
	for i: int in 3:
		_draw_scute(kit, Vector3(0.0, vert_y[i], vert_z[i]), Vector3(vert_pitch[i], 0.0, 0.0), Vector3(0.062, 0.018, 0.056))
		for side: float in [-1.0, 1.0]:
			var cy: float = vert_y[i] - 0.056
			var cx: float = (0.128 if i == 1 else 0.112) * side
			var cz: float = vert_z[i] * 0.92
			var rot := Vector3(vert_pitch[i] * 0.65, -10.0 * side * (i - 1), -48.0 * side)
			_draw_scute(kit, Vector3(cx, cy, cz), rot, Vector3(0.050, 0.016, 0.050))

	# Gently wrinkled neck: three soft folds in nearly the same warm sage-olive green.
	var neck_pts: Array[Vector3] = [
		Vector3(0.0, 0.132, -0.175),
		Vector3(0.0, 0.145, -0.206),
		Vector3(0.0, 0.155, -0.230),
		Vector3(0.0, 0.167, -0.254),
		Vector3(0.0, 0.178, -0.276),
		Vector3(0.0, 0.190, -0.298),
		Vector3(0.0, 0.200, -0.322),
	]
	var neck_radii: Array[float] = [0.047, 0.052, 0.044, 0.049, 0.042, 0.046, 0.038]
	var neck_tints: Array[Color] = [SKIN_SOFT, SKIN, SKIN_SOFT, SKIN, SKIN_SOFT, SKIN]
	var neck_rows: Array[PackedVector3Array] = []
	const NECK_SIDES: int = 14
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

	# Kind old head: rounded cranium, soft jaw, gentle smiling beak, and smoothly blended friendly brows.
	kit.ball(Vector3(0.100, 0.086, 0.118), SKIN_LIGHT, Vector3(0.0, 0.206, -0.336), Vector3(-5.0, 0.0, 0.0), 14)
	kit.ball(Vector3(0.076, 0.048, 0.078), SKIN, Vector3(0.0, 0.186, -0.352), Vector3(8.0, 0.0, 0.0), 10)
	kit.ball(Vector3(0.058, 0.010, 0.030), SKIN_LINE, Vector3(0.0, 0.186, -0.376), Vector3.ZERO, 8)
	kit.ball(Vector3(0.050, 0.014, 0.026), PLASTRON, Vector3(0.0, 0.178, -0.375), Vector3.ZERO, 8)
	for side: float in [-1.0, 1.0]:
		# Gentle arched brow nestled smoothly into the forehead for a warm, kind look.
		kit.ball(Vector3(0.030, 0.012, 0.030), SKIN, Vector3(0.035 * side, 0.225, -0.349), Vector3(6.0, 0.0, 10.0 * side), 8)
		# Soft rounded cheek below the eye.
		kit.ball(Vector3(0.028, 0.016, 0.028), SKIN_LIGHT, Vector3(0.038 * side, 0.199, -0.352), Vector3.ZERO, 8)
		# Bright eye shine & gentle nostril dimple.
		kit.ball(Vector3.ONE * 0.008, SHINE, (TORTOISE_EYE + Vector3(0.004, 0.005, -0.011)) * Vector3(side, 1, 1), Vector3.ZERO, 6)
		kit.ball(Vector3.ONE * 0.0055, SKIN_LINE, Vector3(0.011 * side, 0.204, -0.390), Vector3.ZERO, 5)

	# Short stubby tail tucked behind.
	kit.tube([Vector3(0.0, 0.102, 0.230), Vector3(0.0, 0.078, 0.278), Vector3(0.0, 0.064, 0.304)] as Array[Vector3], 0.022, SKIN, 8, 0.35)


static func _draw_scute(kit: RoundKit, at: Vector3, turn: Vector3, half_size: Vector3) -> void:
	# Raised hexagonal beveled plate closed cleanly at the center (no pinhole).
	var rows: Array[PackedVector3Array] = []
	const STEPS: int = 6
	var rings: Array = [
		[1.02, -half_size.y * 0.35],
		[0.92, half_size.y * 0.35],
		[0.58, half_size.y * 0.92],
		[0.0, half_size.y * 1.0],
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
	# Two gentle sculptural folds in nearly the same green.
	var leg_line: Array[Vector2] = [
		Vector2(0.002, -0.098),
		Vector2(0.045, -0.098),
		Vector2(0.048, -0.082),
		Vector2(0.043, -0.062),
		Vector2(0.047, -0.042),
		Vector2(0.042, -0.022),
		Vector2(0.046, -0.002),
		Vector2(0.036, 0.016),
		Vector2(0.002, 0.022),
	]
	kit.lathe(leg_line, [SKIN_SOFT, SKIN, SKIN_SOFT, SKIN, SKIN_SOFT, SKIN, SKIN, SKIN_SOFT], Vector3.ZERO, Vector3.ZERO, 14)
	# Three chunky warm-cream nails peeking forward from the sole.
	var spread: float = 0.022 if is_front else 0.020
	for t: int in [-1, 0, 1]:
		var nx: float = t * spread
		var nz: float = -0.045 - (0.007 if t == 0 else 0.0)
		kit.ball(Vector3(0.018, 0.018, 0.026), NAIL, Vector3(nx, -0.089, nz), Vector3(14.0, -t * 14.0, 0.0), 8)


# --- Robot vacuum --------------------------------------------------------------

func _build_vacuum() -> void:
	hop = 0.0
	wide_m = 0.54
	tall_m = 0.26
	_kit_node(self, "Body", "pet_vacuum_body", _draw_vacuum_body)
	# Status lamp with unshaded glow so it says it is trying.
	_kit_node(self, "Lamp", "pet_vacuum_lamp", _draw_vacuum_lamp, RoundKit.GLOW)
	# Large smooth 16-sided dark pupils sitting on big pure-white googly balls, slightly lopsided for charm.
	for i: int in PUPILS.size():
		_eye_node(self, PUPILS[i], PUPIL_RADII[i], 16)
	# Spinning side brush on the front-right corner.
	_brush = Node3D.new()
	_brush.name = "Brush"
	_brush.position = Vector3(0.168, 0.018, -0.168)
	add_child(_brush)
	_kit_node(_brush, "Bristles", "pet_vacuum_brush", _draw_vacuum_brush)


static func _draw_vacuum_body(kit: RoundKit) -> void:
	# Smooth 36-sided worn enamel chassis with softly beveled rim and recessed top lid seam.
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
	kit.lathe(body_line, body_tints, Vector3.ZERO, Vector3.ZERO, 36)

	# Raised center button/lidar puck and worn enamel scuff marks on top.
	kit.can(0.042, 0.038, 0.018, DARK, Vector3(0.0, 0.125, -0.008), Vector3.ZERO, 20, 0.005)
	kit.can(0.026, 0.024, 0.007, PLASTIC_WORN, Vector3(0.0, 0.141, -0.008), Vector3.ZERO, 16, 0.002)
	kit.ball(Vector3(0.105, 0.008, 0.072), ENAMEL_SCUFF, Vector3(-0.082, 0.124, -0.020), Vector3(0.0, 24.0, 0.0), 10)
	kit.ball(Vector3(0.068, 0.007, 0.048), PLASTIC_WORN, Vector3(0.064, 0.124, -0.062), Vector3(0.0, -18.0, 0.0), 8)

	# Full 360-degree soft rubber bumper: slightly fuller cushion in front (-Z), sleek trim behind (+Z).
	var bumper_rows: Array[PackedVector3Array] = []
	const RING_SIDES: int = 36
	var profile: Array[Vector2] = [
		Vector2(0.230, 0.034),
		Vector2(0.244, 0.038),
		Vector2(0.248, 0.056),
		Vector2(0.244, 0.078),
		Vector2(0.230, 0.082),
	]
	for p: Vector2 in profile:
		var row := PackedVector3Array()
		for i: int in RING_SIDES:
			var ang: float = TAU * (i + 0.5) / float(RING_SIDES)
			# sin(ang) == -1 at front (-Z), +1 at back (+Z).
			var frontness: float = 0.5 - 0.5 * sin(ang)
			var extra: float = (p.x - 0.230) * lerpf(0.55, 1.0, frontness)
			var r_out: float = 0.230 + extra
			row.append(Vector3(cos(ang) * r_out, p.y, sin(ang) * r_out))
		bumper_rows.append(row)
	kit.skin(bumper_rows, [DARK, BUMPER, BUMPER_EDGE, BUMPER], true, RoundKit.MATTE)
	# Front bumper wear scuffs so it looks like a brave little veteran.
	kit.frame = RoundKit.pose(Vector3(-0.095, 0.058, -0.226), Vector3(0.0, 22.0, 0.0))
	kit.square_box(Vector3(0.042, 0.012, 0.010), BUMPER_SCUFF, Vector3.ZERO)
	kit.frame = RoundKit.pose(Vector3(0.115, 0.054, -0.216), Vector3(0.0, -28.0, 0.0))
	kit.square_box(Vector3(0.034, 0.010, 0.010), BUMPER_SCUFF, Vector3.ZERO)
	kit.frame = Transform3D.IDENTITY

	# Two side wheels and a small front caster touching y = 0 cleanly.
	for side: float in [-1.0, 1.0]:
		kit.can(0.032, 0.032, 0.034, DARK, Vector3(0.184 * side, 0.032, 0.025), Vector3(0.0, 0.0, 90.0 * side), 12, 0.006)
	kit.ball(Vector3(0.024, 0.024, 0.024), DARK, Vector3(0.0, 0.012, -0.175), Vector3.ZERO, 8)

	# Big pure-white googly balls nestled snugly on the lid (white from behind too!) with flush glints.
	kit.ball(Vector3.ONE * 0.074, GOOGLY_WHITE, Vector3(-0.074, 0.144, -0.145), Vector3.ZERO, 16)
	kit.ball(Vector3.ONE * 0.068, GOOGLY_WHITE, Vector3(0.076, 0.140, -0.143), Vector3.ZERO, 16)
	var glint_dir := Vector3(0.004, 0.005, -0.012).normalized()
	for i: int in PUPILS.size():
		kit.ball(Vector3.ONE * 0.008, SHINE, PUPILS[i] + glint_dir * (PUPIL_RADII[i] - 0.001), Vector3.ZERO, 6)

	# Mended back-right corner: terracotta patch plate, crossed kraft tape strips, and rivets.
	kit.frame = RoundKit.pose(Vector3(0.140, 0.123, 0.116), Vector3(0.0, 38.0, -4.0))
	kit.square_box(Vector3(0.102, 0.012, 0.058), ScopeTheme.TERRA_DARK, Vector3.ZERO)
	kit.frame = RoundKit.pose(Vector3(0.140, 0.129, 0.116), Vector3(0.0, 52.0, -4.0))
	kit.square_box(Vector3(0.122, 0.007, 0.020), TAPE, Vector3(0.0, 0.0, -0.008))
	kit.frame = RoundKit.pose(Vector3(0.142, 0.130, 0.118), Vector3(0.0, 20.0, -4.0))
	kit.square_box(Vector3(0.100, 0.007, 0.018), TAPE, Vector3(0.0, 0.0, 0.010))
	kit.frame = RoundKit.pose(Vector3(0.140, 0.123, 0.116), Vector3(0.0, 38.0, -4.0))
	for rx: float in [-0.034, 0.034]:
		kit.ball(Vector3.ONE * 0.010, DARK, Vector3(rx, 0.008, 0.0), Vector3.ZERO, 6)
	kit.frame = Transform3D.IDENTITY

	# Lamp housing bezel on the rear rim.
	kit.square_box(Vector3(0.064, 0.014, 0.028), DARK, Vector3(0.0, 0.123, 0.178))

	# Bent aerial wire rising from back-left with base grommet, kink, tie knot, and draped rag.
	kit.can(0.016, 0.012, 0.014, DARK, Vector3(-0.105, 0.120, 0.118), Vector3.ZERO, 10, 0.003)
	var aerial_path: Array[Vector3] = [
		Vector3(-0.105, 0.128, 0.118),
		Vector3(-0.114, 0.176, 0.130),
		Vector3(-0.132, 0.214, 0.152),
		Vector3(-0.116, 0.244, 0.168),
	]
	kit.tube(aerial_path, 0.0055, DARK, 7, 0.65)
	kit.ball(Vector3.ONE * 0.014, DARK, Vector3(-0.116, 0.246, 0.169), Vector3.ZERO, 6)
	# Tie knot where the terracotta rag clings to the aerial.
	kit.ball(Vector3(0.020, 0.018, 0.020), ScopeTheme.TERRA_DARK, Vector3(-0.124, 0.222, 0.156), Vector3.ZERO, 6)
	# Tied rag fluttering gently off the bent aerial.
	var rag_rows: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(-0.124, 0.236, 0.158), Vector3(-0.102, 0.234, 0.164), Vector3(-0.078, 0.228, 0.160), Vector3(-0.056, 0.220, 0.168)]),
		PackedVector3Array([Vector3(-0.125, 0.215, 0.154), Vector3(-0.100, 0.213, 0.166), Vector3(-0.074, 0.207, 0.162), Vector3(-0.052, 0.197, 0.172)]),
		PackedVector3Array([Vector3(-0.122, 0.194, 0.148), Vector3(-0.096, 0.192, 0.162), Vector3(-0.070, 0.188, 0.158), Vector3(-0.048, 0.182, 0.168)]),
	]
	kit.skin(rag_rows, [ScopeTheme.TERRA, ScopeTheme.TERRA_DARK], false, RoundKit.MATTE, false, true)


static func _draw_vacuum_lamp(kit: RoundKit) -> void:
	kit.ball(Vector3(0.046, 0.014, 0.018), LAMP, Vector3(0.0, 0.128, 0.178), Vector3.ZERO, 8, RoundKit.GLOW)


static func _draw_vacuum_brush(kit: RoundKit) -> void:
	kit.can(0.018, 0.015, 0.014, DARK, Vector3(0.0, -0.006, 0.0), Vector3.ZERO, 10, 0.003)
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
		kit.tube(arm, 0.0065, HORN_LIGHT, 5, 0.32)
		var c3: float = cos(ang - 0.14)
		var s3: float = sin(ang - 0.14)
		kit.tube([Vector3(c * 0.014, 0.0, s * 0.014), Vector3(c3 * 0.074, -0.004, s3 * 0.074)] as Array[Vector3], 0.0042, TAPE, 5, 0.30)


# --- RoundKit helpers ----------------------------------------------------------

static func _kit_node(parent: Node3D, node_name: String, key: String, draw: Callable, kind: int = RoundKit.MATTE) -> MeshInstance3D:
	var out: MeshInstance3D = RoundKit.node(parent, node_name, key, draw)
	out.material_override = RoundKit._material(kind)
	return out


static func _eye_node(parent: Node3D, at: Vector3, radius: float, sides: int = 14) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.name = "Eye"
	out.mesh = RoundKit.made("pet_eye_ball_%d" % sides, _draw_eye_ball.bind(sides))
	out.material_override = TunnelLook.flat_mat(EYE)
	out.position = at
	out.scale = Vector3.ONE * (2.0 * radius)
	parent.add_child(out)
	return out


static func _draw_eye_ball(kit: RoundKit, sides: int) -> void:
	kit.ball(Vector3.ONE, EYE, Vector3.ZERO, Vector3.ZERO, sides)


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
