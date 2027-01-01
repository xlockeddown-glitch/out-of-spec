extends "res://scripts/world/gallery_form.gd"
## The gallery shares its crystal cuts with the pool and its pipe lengths with Nana's live rig.
## Everything here stays still. Scenery keeps the single indexed mesh between visits.

const BARK := Color("#563643")
const WALNUT := Color("#814839")
const CLAY := Color("#bc6846")
const PEACH := Color("#e89760")
const BREAD := Color("#f4c18b")
const LINEN := Color("#f6e6c9")
const SAGE := Color("#89a474")
const PINE := Color("#526754")
const PLUM := Color("#885575")
const LILAC := Color("#c08ba3")
const FACE := Vector3(90, 0, 0)

# What several curtains share, each drawn once in its own kit.
var _hanger: RoundKit
var _stitches: RoundKit
var _button: RoundKit


func join(root: Node3D) -> void:
	var solid := MeshInstance3D.new()
	solid.name = "Solid"
	solid.mesh = mesh()
	solid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(solid)


# Heavy cloth curtain on a gently sagging wooden rod with fat wooden rings, deep round folds,
# a soft uneven hem, a braided side tie-back tassel, and a stitched round felt patch for the dots.
func curtain(n: int, tint: Color) -> void:
	if _hanger == null:
		var maker: RefCounted = (get_script() as GDScript).new()
		maker.set(&"shares", shares)
		maker.call(&"_hang")
		_hanger = maker
		_stitches = RoundKit.new()
		_stitches.shares = shares
		for i: int in 6:
			var a: float = i * TAU / 6.0
			_stitches.rod(Vector3(0.482 * cos(a), 0.482 * sin(a), 0), Vector3(0.482 * cos(a + 0.16), 0.482 * sin(a + 0.16), 0), 0.015, BARK, 4)
		_button = RoundKit.new()
		_button.shares = shares
		_button.lathe([Vector2(0, -0.03), Vector2(0.089, -0.026), Vector2(0.089, 0.012),
				Vector2(0.074, 0.03), Vector2(0, 0.03)], [BARK, BREAD, LINEN, P.CREAM], Vector3.ZERO, FACE, 6)
	_copy(_hanger)
	_pleats(n, tint)
	_badge(n)


# All that is the same on each of the nine: drawn once for the room, then set down nine times.
func _hang() -> void:
	# Gently sagging wooden curtain rod (y = 1.84 at ends, dipping to 1.79 in the middle).
	tube([
		Vector3(-0.89, 1.84, -0.82),
		Vector3(-0.45, 1.805, -0.82),
		Vector3(0.0, 1.79, -0.82),
		Vector3(0.45, 1.805, -0.82),
		Vector3(0.89, 1.84, -0.82),
	], 0.058, WALNUT, 5)
	for side: int in [-1, 1]:
		lathe([Vector2(0, -0.055), Vector2(0.094, -0.055), Vector2(0.098, 0.14),
				Vector2(0.064, 0.22), Vector2(0.056, 1.74), Vector2(0.095, 1.81),
				Vector2(0.098, 1.91), Vector2(0.068, 1.98), Vector2(0, 2.01)],
				[BARK, WALNUT, BREAD, CLAY, WALNUT, PEACH, BREAD, LINEN],
				Vector3(side * 0.875, 0, -0.82), Vector3.ZERO, 5)
	# Five chunky wooden curtain loops hugging the sagging rod.
	for i: int in 5:
		var rx: float = (i - 2) * 0.365
		var sag: float = 0.05 * (1.0 - pow(rx / 0.89, 2.0))
		var at := Vector3(rx, -sag, -0.815)
		tube([at + Vector3(0, 1.67, -0.082), at + Vector3(0, 1.84, -0.082),
				at + Vector3(0, 1.905, 0), at + Vector3(0, 1.84, 0.082),
				at + Vector3(0, 1.67, 0.082)], 0.034, BREAD, 4)
	lathe([Vector2(0, -0.095), Vector2(0.45, -0.082), Vector2(0.525, -0.036),
			Vector2(0.535, 0.022), Vector2(0.50, 0.068), Vector2(0.455, 0.068),
			Vector2(0.435, 0.044), Vector2(0, 0.046)],
			[BARK, WALNUT, CLAY, BREAD, LINEN, PLUM, P.INK], Vector3(0, 1, -0.65), FACE, 12)
	# Braided tie-back cord & chunky two-part tassel on the right post inviting a peek behind.
	tube([Vector3(0.86, 0.78, -0.82), Vector3(0.84, 0.68, -0.68), Vector3(0.73, 0.66, -0.64)], 0.028, PEACH, 4)
	ball(Vector3(0.075, 0.075, 0.075), BREAD, Vector3(0.73, 0.65, -0.64), Vector3.ZERO, 4)
	ball(Vector3(0.108, 0.165, 0.108), CLAY, Vector3(0.73, 0.54, -0.64), Vector3.ZERO, 4)


# Everything `other` drew, set down at `at` in this kit's frame. Either both share their points or neither does.
func _copy(other: RoundKit, at: Transform3D = Transform3D.IDENTITY) -> void:
	var to: Transform3D = frame * at
	for kind: int in KINDS:
		var base: int = _points[kind].size()
		for corner: int in other._corners[kind]:
			_corners[kind].append(base + corner)
		_points[kind].append_array(to * other._points[kind])
		_normals[kind].append_array(Transform3D(to.basis) * other._normals[kind])
		_colors[kind].append_array(other._colors[kind])


# Heavy draped cloth with deep round folds and a soft undulating hem.
# Each pair of columns is one stripe; Pim has swapped the stripe at his own number on each curtain.
func _pleats(n: int, tint: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	var colors: Array[Color] = []
	var hem: Array[Vector3] = []
	for t: float in [0.0, 0.04, 0.96, 1.0]:
		var row := PackedVector3Array()
		var thick: float = 0.0 if t == 0.0 or t == 1.0 else 0.026
		var sag_top: float = 0.045 * t
		for j: int in 38:
			var i: int = j if j < 19 else 37 - j
			var x_norm: float = (i - 9) / 9.0
			var ci: int = clampi(i, 1, 17)
			var low: float = 0.115 + 0.026 * sin(ci * 0.95 + n * 1.1) + 0.042 * smoothstep(13.0, 17.0, float(ci))
			var top_y: float = 1.74 - sag_top * (1.0 - x_norm * x_norm)
			var fold_amp: float = 0.086 - 0.034 * t
			var wave: float = sin(i * PI / 2.0) * fold_amp
			var point := Vector3((i - 9) * (0.093 - 0.008 * t), lerpf(low, top_y, t),
					-0.805 + wave + 0.008 * sin(i + n))
			if i in [0, 18] and thick == 0.0:
				point.x *= 0.968
			row.append(point + Vector3.BACK * (thick if j < 19 else -thick))
			if t == 0.0:
				if j < 19:
					hem.append(point)
				var stripe := floori((i if j < 19 else i - 1) / 2.0)
				var pale: bool = (stripe % 2 == 0) != (stripe == n - 1)
				colors.append(WALNUT if j in [18, 37] else P.CREAM if pale else tint)
		rows.append(row)
	skin(rows, colors, true, MATTE, false, false, true)
	tube(hem, 0.022, WALNUT, 4)


# A plump stitched round cloth patch with a rolled piped edge.
# The flat faces of the n covered buttons stay strictly at z = -0.56.
func _badge(n: int) -> void:
	_copy(_stitches, Transform3D(Basis(Vector3.BACK, n * 0.13 * TAU / 6.0), Vector3(0, 1, -0.581)))
	for i: int in n:
		_copy(_button, Transform3D(Basis.IDENTITY, Vector3((i % 3 - 1) * 0.25, 1.25 - floori(i / 3.0) * 0.25, -0.59)))


# Ballast's listening posts: wide cushioned coloured foot, chunkier turned wooden stem,
# and a flared trumpet-flower ear-horn whose throat sits behind the letter in its own plane.
func horn(tint: Color) -> void:
	lathe([Vector2(0, -0.06), Vector2(0.42, -0.06), Vector2(0.49, 0.055),
			Vector2(0.47, 0.14), Vector2(0.40, 0.19), Vector2(0.32, 0.28),
			Vector2(0.21, 0.31), Vector2(0.165, 0.37), Vector2(0.132, 0.44),
			Vector2(0.108, 1.01), Vector2(0.168, 1.10), Vector2(0.13, 1.21), Vector2(0, 1.21)],
			[BARK, P.INK, PLUM, LINEN, tint, BREAD, WALNUT, CLAY, PEACH, BREAD, tint, BARK],
			Vector3.ZERO, Vector3.ZERO, 12)
	for i: int in 2:
		var y: float = 0.58 + 0.145 * i
		rod(Vector3(-0.105, y, 0.088), Vector3(0.105, y, 0.088), 0.032, WALNUT, 5)
	tube([Vector3(0, 1.11, 0), Vector3(0, 1.21, -0.078),
			Vector3(0, 1.37, -0.15)], 0.148, CLAY, 8)
	for side: int in [-1, 1]:
		var pivot := Vector3(side * 0.165, 1.31, -0.135)
		ball(Vector3(0.15, 0.36, 0.36), PLUM, pivot, Vector3.ZERO, 7)
		ball(Vector3(0.082, 0.17, 0.17), BREAD, pivot + Vector3.RIGHT * side * 0.068, Vector3.ZERO, 6)
	var mouth := Vector3(0, 1.66, 0.56)
	var tilt := Vector3(65, 0, 0)
	lathe([Vector2(0, -0.87), Vector2(0.155, -0.79), Vector2(0.172, -0.60),
			Vector2(0.242, -0.39), Vector2(0.365, -0.21), Vector2(0.51, -0.12),
			Vector2(0.545, -0.075), Vector2(0.52, -0.024), Vector2(0.455, -0.012),
			Vector2(0.40, -0.04), Vector2(0.345, -0.092), Vector2(0.235, -0.155),
			Vector2(0, -0.185)], [WALNUT, CLAY, PEACH, BREAD, CLAY, tint, BREAD, LINEN,
			PEACH, PLUM, BARK, P.INK], mouth, tilt, 16)
	frame *= pose(mouth, tilt)
	# Six sculpted trumpet-flower flutes radiating to the flared bell rim.
	for i: int in 6:
		var ray := Vector3(cos(i * TAU / 6.0), 0, sin(i * TAU / 6.0))
		tube([ray * 0.16 - Vector3.UP * 0.66, ray * 0.255 - Vector3.UP * 0.39,
				ray * 0.38 - Vector3.UP * 0.215, ray * 0.515 - Vector3.UP * 0.088],
				0.032, LINEN if i % 2 == 0 else BREAD, 5)


# Plump tea kettle lamp with a warmly lit belly, soft spout, wooden bail grip,
# and a measuring tape paid out over the front of its foot.
func lantern() -> void:
	frame = frame.rotated_local(Vector3.UP, PI / 4)
	lathe([Vector2(0, -0.06), Vector2(0.41, -0.06), Vector2(0.48, 0.04),
			Vector2(0.50, 0.11), Vector2(0.455, 0.165), Vector2(0.465, 0.255),
			Vector2(0.40, 0.308), Vector2(0, 0.312)],
			[BARK, WALNUT, CLAY, PEACH, PINE, SAGE, WALNUT], Vector3.ZERO, Vector3.ZERO, 14)
	lathe([Vector2(0, 0.23), Vector2(0.34, 0.26), Vector2(0.455, 0.38),
			Vector2(0.495, 0.56), Vector2(0.455, 0.76), Vector2(0.335, 0.94), Vector2(0, 0.965)],
			[PEACH, P.LAMP, P.CREAM, P.LAMP, BREAD, PEACH], Vector3.ZERO, Vector3.ZERO, 14)
	for i: int in 6:
		var way := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 6.0)
		tube([way * 0.39 + Vector3.UP * 0.27, way * 0.48 + Vector3.UP * 0.42,
				way * 0.51 + Vector3.UP * 0.57, way * 0.475 + Vector3.UP * 0.755,
				way * 0.345 + Vector3.UP * 0.94], 0.036, CLAY, 5)
	lathe([Vector2(0, 0.89), Vector2(0.40, 0.89), Vector2(0.46, 0.94),
			Vector2(0.425, 0.995), Vector2(0.345, 1.02), Vector2(0.265, 1.115),
			Vector2(0.095, 1.145), Vector2(0, 1.145)],
			[BARK, WALNUT, BREAD, PINE, SAGE, SAGE.lightened(0.2), PINE], Vector3.ZERO, Vector3.ZERO, 14)
	ball(Vector3(0.24, 0.18, 0.24), CLAY, Vector3.UP * 1.185, Vector3.ZERO, 8)
	tube(curve([Vector3(-0.40, 0.50, 0), Vector3(-0.61, 0.63, 0),
			Vector3(-0.70, 0.84, 0), Vector3(-0.78, 0.90, 0)], 3), 0.155, SAGE, 8, 0.58)
	tube(curve([Vector3(0.40, 0.75, 0), Vector3(0.69, 0.84, 0),
			Vector3(0.71, 0.565, 0), Vector3(0.40, 0.405, 0)], 3), 0.068, WALNUT, 6)
	tube(curve([Vector3(-0.40, 0.93, 0), Vector3(-0.365, 1.36, 0),
			Vector3(0, 1.51, 0), Vector3(0.365, 1.36, 0), Vector3(0.40, 0.93, 0)], 3), 0.044, BARK, 6)
	tube([Vector3(-0.21, 1.47, 0), Vector3(0, 1.515, 0), Vector3(0.21, 1.47, 0)], 0.082, CLAY, 8)
	var reel := Vector3(-0.22, 0.215, 0.40)
	lathe([Vector2(0, -0.09), Vector2(0.155, -0.07), Vector2(0.182, 0),
			Vector2(0.16, 0.12), Vector2(0.116, 0.142), Vector2(0, 0.142)],
			[BARK, PLUM, LILAC, LINEN, WALNUT], reel, FACE, 10)
	box(Vector3(0.56, 0.112, 0.064), LINEN, Vector3(0.085, 0.182, 0.435), Vector3(0, 15, 0), 0.024)
	for i: int in 6:
		var at := Vector3(0.085, 0.182, 0.435) + Vector3(i * 0.061 - 0.087, 0, 0.034).rotated(Vector3.UP, PI / 12)
		rod(at + Vector3.UP * 0.05, at - Vector3.UP * (0.028 if i % 2 else 0.003), 0.012, BARK, 4)


# A sturdy wooden folding easel with visible splayed legs, rounded frame pegs, chalk ledge,
# and a folded corner cloth. Local y = 0 on the tilted frame is the live 1.824 by 1.248 m slate.
func stand() -> void:
	for side: int in [-1, 1]:
		var x_foot: float = side * 0.74
		var x_top: float = side * 0.62
		for z: float in [-0.36, 0.34]:
			lathe([Vector2(0, -0.055), Vector2(0.118, -0.055), Vector2(0.136, 0.075),
					Vector2(0.118, 0.125), Vector2(0.078, 0.175), Vector2(0, 0.175)],
					[BARK, WALNUT, CLAY, BREAD, WALNUT], Vector3(x_foot, 0, z), Vector3.ZERO, 6)
		rod(Vector3(x_foot, 0.12, -0.36), Vector3(x_top, 0.84, -0.28), 0.092, CLAY, 6)
		rod(Vector3(x_foot, 0.12, 0.34), Vector3(x_top, 0.56, 0.06), 0.084, WALNUT, 6)
		rod(Vector3(x_foot, 0.22, 0.24), Vector3(x_foot, 0.46, -0.32), 0.048, SAGE, 5)
	rod(Vector3(-0.70, 0.32, -0.33), Vector3(0.70, 0.32, -0.33), 0.056, WALNUT, 6)
	frame *= pose(Vector3.UP * 0.72, Vector3(36, 0, 0))
	# Fat rounded wooden slate frame (kept strictly below y = -0.008 so the live slate is clear).
	box(Vector3(1.96, 0.18, 1.40), WALNUT, Vector3.DOWN * 0.098, Vector3.ZERO, 0.135)
	for side: int in [-1, 1]:
		var x: float = side * 0.955
		tube([Vector3(x, -0.05, -0.62), Vector3(x, -0.012, -0.49),
				Vector3(x, -0.012, 0.50), Vector3(x, -0.05, 0.62)], 0.026, PEACH, 5)
		# Plump wooden corner pegs and top compass rings (kept strictly outside the slate).
		ball(Vector3(0.075, 0.075, 0.075), BREAD, Vector3(side * 0.95, -0.045, -0.665), Vector3.ZERO, 5)
		ring(0.068, 0.020, BREAD, Vector3(side * 0.57, -0.025, -0.718), Vector3(0, 0, 90), 8)
	# Chunky chalk tray along the bottom edge (z >= 0.655, well clear of the slate).
	box(Vector3(1.84, 0.10, 0.12), CLAY, Vector3(0, 0.012, 0.72), Vector3.ZERO, 0.05)
	rod(Vector3(-0.58, 0.072, 0.70), Vector3(-0.22, 0.072, 0.715), 0.032, LINEN, 5)
	rod(Vector3(0.12, 0.068, 0.715), Vector3(0.36, 0.068, 0.695), 0.029, LILAC, 5)
	# Cozy folded wipe cloth draped over the right end of the chalk tray.
	box(Vector3(0.24, 0.072, 0.14), SAGE, Vector3(0.74, 0.052, 0.735), Vector3(0, -10, 0), 0.034)


# Plump glazed stoneware snack bowl heaped with nine juicy whole and halved candied apricots.
func bowl() -> void:
	lathe([Vector2(0, -0.055), Vector2(0.32, -0.055), Vector2(0.37, 0.05),
			Vector2(0.35, 0.12), Vector2(0.50, 0.20), Vector2(0.57, 0.34),
			Vector2(0.585, 0.45), Vector2(0.56, 0.53), Vector2(0.50, 0.545),
			Vector2(0.46, 0.48), Vector2(0.42, 0.32), Vector2(0, 0.31)],
			[BARK, PINE, SAGE, WALNUT, CLAY, PEACH, SAGE, LINEN, BREAD, WALNUT, CLAY],
			Vector3.ZERO, Vector3.ZERO, 14)
	for side: int in [-1, 1]:
		tube(curve([Vector3(side * 0.48, 0.36, -0.17), Vector3(side * 0.69, 0.47, -0.12),
				Vector3(side * 0.70, 0.48, 0.12), Vector3(side * 0.48, 0.36, 0.17)], 2),
				0.055, PINE, 6)
	# Warm woven ceramic beads ringing the belly.
	for i: int in 10:
		var a: float = i * TAU / 10.0
		ball(Vector3(0.068, 0.052, 0.068), BREAD if i % 2 == 0 else LINEN,
				Vector3(sin(a) * 0.555, 0.36, cos(a) * 0.555), Vector3.ZERO, 4)
	# Six plump apricots around the rim and three heaped in the middle.
	for i: int in 6:
		var a: float = i * TAU / 6.0 + 0.22
		var at := Vector3(cos(a) * 0.275, 0.44 + 0.025 * sin(i * 2.1), sin(a) * 0.275)
		_apricot(at, a + 0.4, i % 2 == 0)
	for i: int in 3:
		var a: float = i * TAU / 3.0 + 0.75
		var at := Vector3(cos(a) * 0.135, 0.58 + (0.04 if i == 0 else 0.0), sin(a) * 0.135)
		_apricot(at, a + 1.1, i == 1)


func _apricot(at: Vector3, yaw: float, sugared: bool) -> void:
	var tilt := Vector3(14.0 * sin(yaw), rad_to_deg(yaw), 16.0 * cos(yaw))
	# Plump round candied apricot with warm peach/clay cheek.
	ball(Vector3(0.285, 0.215, 0.265), PEACH if sugared else CLAY, at, tilt, 6)
	# Creamy sugar cap or pale halved center on top so they read as sweet fruit in game.
	ball(Vector3(0.165, 0.095, 0.155), LINEN if sugared else BREAD,
			at + Vector3(0.015 * cos(yaw), 0.072, 0.015 * sin(yaw)), tilt, 5)


# Nana's tuning-tube frame with an arched wooden yoke, worked cloth top, sturdy turned posts,
# and a plump hanging mallet on the right peg. Keeps tube_base() and water sleeves exact.
func chimes() -> void:
	frame = frame.rotated_local(Vector3.UP, PI / 4)
	for side: int in [-1, 1]:
		var foot := Vector3(side * 0.87, 0, 0)
		lathe([Vector2(0, -0.06), Vector2(0.138, -0.06), Vector2(0.152, 0.13),
				Vector2(0.118, 0.22), Vector2(0.084, 0.27), Vector2(0.076, 1.66),
				Vector2(0.128, 1.76), Vector2(0.124, 1.90), Vector2(0, 1.95)],
				[BARK, PINE, SAGE, BREAD, WALNUT, CLAY, PEACH, BARK], foot, Vector3.ZERO, 8)
		rod(foot + Vector3(0, 1.86, 0), foot + Vector3(0, 1.86, 0.185), 0.056, BREAD, 6)
	# Gently arched carved wooden yoke replacing the boxy bar, topped with a padded cloth crest.
	tube([Vector3(-0.96, 1.86, 0), Vector3(-0.62, 1.92, 0), Vector3(0.0, 1.95, 0),
			Vector3(0.62, 1.92, 0), Vector3(0.96, 1.86, 0)], 0.118, CLAY, 8)
	tube([Vector3(-0.94, 1.94, 0), Vector3(-0.62, 2.01, 0), Vector3(0.0, 2.05, 0),
			Vector3(0.62, 2.01, 0), Vector3(0.94, 1.94, 0)], 0.084, SAGE, 7)
	for i: int in 8:
		var foot: Vector3 = tube_base(i)
		var h: float = 1.8 - foot.y
		lathe([Vector2.ZERO, Vector2(0.058, 0.01), Vector2(0.080, 0.055),
				Vector2(0.077, h * 0.37), Vector2(0.071, h - 0.17), Vector2(0.090, h - 0.12),
				Vector2(0.086, h - 0.072), Vector2(0.056, h - 0.05), Vector2(0.052, h + 0.045), Vector2(0, h + 0.045)],
				[DEEP, ICE, ICE, PALE, ICE, LINEN, BREAD, WALNUT, BARK], foot, Vector3.ZERO, 8)
		if i in [1, 3, 5]:
			ring(0.076, 0.018, CLAY, foot + Vector3.UP * 0.2, Vector3.ZERO, 8)
	# Plump felt-head wooden mallet hanging from the right peg.
	ring(0.068, 0.018, LINEN, Vector3(0.87, 1.84, 0.155), FACE, 8)
	tube([Vector3(0.87, 1.78, 0.16), Vector3(0.855, 1.54, 0.165),
			Vector3(0.865, 1.38, 0.172)], 0.028, BREAD, 5)
	ball(Vector3(0.185, 0.21, 0.185), LINEN, Vector3(0.865, 1.29, 0.175), Vector3.ZERO, 7)
	ball(Vector3(0.14, 0.07, 0.14), CLAY, Vector3(0.865, 1.37, 0.175), Vector3.ZERO, 5)


# The two ways out have the same footprint and fall. The slope gets rounded wooden
# planks and wrapped hand rails for Nana. Pim gets a smooth scooped slide with a landing mat.
func ramp() -> void:
	_bed(false)
	for i: int in 6:
		var x: float = (i - 2.5) * 0.275
		var y: float = 0.48 - x * 0.38
		# Chunky rounded timber plank tread with worn pale center edge.
		box(Vector3(0.295, 0.138, 1.32), CLAY if i % 2 else WALNUT,
				Vector3(x, y, 0), Vector3(0, 0, -20.8), 0.068)
		rod(Vector3(x + 0.088, y + 0.042, -0.42), Vector3(x + 0.088, y + 0.042, 0.42),
				0.026, BREAD if i % 2 else PEACH, 5)
	for z: float in [-0.664, 0.664]:
		tube([Vector3(-0.74, 0.64, z), Vector3(-0.74, 0.93, z), Vector3(-0.65, 1.015, z),
				Vector3(-0.52, 0.995, z), Vector3(0.64, 0.55, z),
				Vector3(0.736, 0.45, z), Vector3(0.736, 0.12, z)], 0.074, BREAD, 6)
		# Soft rope-wrapped sage hand grip with chunky end collars.
		rod(Vector3(-0.54, 1.00, z), Vector3(-0.08, 0.825, z), 0.094, SAGE, 7)
		ball(Vector3(0.16, 0.16, 0.16), CLAY, Vector3(-0.72, 1.02, z), Vector3.ZERO, 5)
		ball(Vector3(0.15, 0.15, 0.15), CLAY, Vector3(0.736, 0.47, z), Vector3.ZERO, 5)


func slide() -> void:
	_bed(true)
	for z: float in [-0.635, 0.635]:
		tube([Vector3(-0.84, 0.81, z), Vector3(-0.78, 0.935, z), Vector3(-0.64, 0.935, z),
				Vector3(0.57, 0.355, z), Vector3(0.79, 0.27, z), Vector3(0.88, 0.15, z)],
				0.114, CLAY, 7)
		for i: int in 3:
			ball(Vector3(0.135, 0.135, 0.095), LINEN, Vector3(-0.65 + i * 0.15,
					0.695 - i * 0.064, z * 1.11), Vector3.ZERO, 5)
	# Cozy plump woven landing cushion tucked right at the slide foot (stays inside cell).
	box(Vector3(0.32, 0.135, 1.18), PLUM, Vector3(0.825, 0.032, 0), Vector3.ZERO, 0.065)
	box(Vector3(0.23, 0.105, 0.96), LILAC, Vector3(0.825, 0.062, 0), Vector3.ZERO, 0.05)


func _bed(scooped: bool) -> void:
	var rows: Array[PackedVector3Array] = []
	for x: float in [-0.91, -0.869, -0.755, -0.52, 0.0, 0.58, 0.775, 0.868, 0.91]:
		var edge: float = smoothstep(0.775, 0.91, absf(x))
		var width: float = 0.704 - edge * 0.087
		var seat: float = 0.455 - 0.38 * x - 0.045 * edge
		var lip: float = seat + (lerpf(0.195 - 0.085 * x, 0.032, edge) if scooped else 0.028)
		var row := PackedVector3Array()
		for side: int in [-1, 1]:
			var z: float = width * side
			var half := PackedVector3Array([Vector3(x, -0.062, z * 0.83), Vector3(x, 0.009, z),
					Vector3(x, lip - 0.039, z), Vector3(x, lip, z * 0.923),
					Vector3(x, lip - 0.008, z * 0.826), Vector3(x, seat + 0.012, z * 0.657),
					Vector3(x, seat, z * 0.438)])
			if side == 1:
				half.reverse()
			row.append_array(half)
		rows.append(row)
	for side: int in [-1, 1]:
		var cap := PackedVector3Array()
		for i: int in 14:
			cap.append(Vector3(side * 0.932, 0.183 - side * 0.163, 0))
		if side < 0:
			rows.push_front(cap)
		else:
			rows.append(cap)
	var trim: Color = BREAD if scooped else WALNUT
	skin(rows, [BARK, PLUM, CLAY, PEACH, WALNUT, trim, LINEN if scooped else WALNUT,
			trim, WALNUT, PEACH, CLAY, PLUM, BARK, BARK], true, MATTE, false, false, true)


# Extend only the roots, leaving the tips in place.
func crystal(base: Vector3, axis: Vector3, width: float) -> void:
	var foot := base
	foot.y = minf(base.y, _seat(base))
	super.crystal(foot, base + axis - foot, width)


# A cutaway roof over the back wall between hiding places, with a little return
# above the steps. The camera looks along both axes, so leave the corners open.
func vaults(area: WalkArea) -> void:
	var sample := Node3D.new()
	CrawlGround.lay(sample, area, null)
	# The pit's rim seats on the bare rock, never on top of a boulder lying on it.
	var ground := (sample.get_node("CrawlGround") as MeshInstance3D).mesh as ArrayMesh
	var arrays: Array = ground.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var faces := PackedVector3Array()
	for i: int in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).slice(0, ground.get_meta(&"rock_corners")):
		faces.append(points[i])
	var bare: Array = []
	bare.resize(Mesh.ARRAY_MAX)
	bare[Mesh.ARRAY_VERTEX] = faces
	var rock := ArrayMesh.new()
	rock.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bare)
	_rock = rock.generate_triangle_mesh()
	sample.free()
	frame = pose(Vector3(-13, 0, -9.213))
	_arch(1.6, 2.28, PLUM)
	_fish(0.0, 2.28, SAGE, 0)
	frame = pose(Vector3(-4, 0, -9.213))
	_arch(2.55, 2.62, PINE)
	_fish(1.74, 2.62, PEACH, 1)
	frame = pose(Vector3(5.12, 0, -9.213))
	_arch(1.86, 2.39, PLUM)
	_fish(0.31, 2.39, LILAC, 2)
	frame = pose(Vector3(-15.213, 0, -8), Vector3(0, 90, 0))
	_arch(0.724, 2.18, PINE)
	frame *= pose(Vector3(0, 0, -0.148))
	_bell()


# Cozy timber-and-cloth vault awning with sturdy turned posts, stone/wood corbel feet,
# thicker overhanging eaves with scalloped piping, and chunky cross-ribs.
func _arch(reach: float, high: float, lining: Color) -> void:
	for side: int in [-1, 1]:
		var at := Vector3(side * (reach - 0.10), 0, 0)
		var bottom: float = minf(_seat(frame * at), high - 0.46)
		lathe([Vector2(0, bottom), Vector2(0.165, bottom), Vector2(0.185, bottom + 0.16),
				Vector2(0.128, bottom + 0.25), Vector2(0.118, high - 0.24),
				Vector2(0.165, high - 0.16), Vector2(0.182, high + 0.02), Vector2(0, high + 0.06)],
				[BARK, WALNUT, CLAY, WALNUT, BREAD, CLAY, BARK], at, Vector3.ZERO, 7)
		# Plump stone-and-timber corbel foot anchoring the post back into the leaning cave wall.
		var foot: Vector3 = at + Vector3.UP * bottom
		ball(Vector3(0.46, 0.24, 0.42), ROCK_RIM, foot + Vector3(0, -0.04, -0.02), Vector3.ZERO, 7)
		ball(Vector3(0.38, 0.16, 0.34), CLAY, foot + Vector3(0, 0.06, 0.0), Vector3.ZERO, 6)
		tube(RoundKit.curve([foot + Vector3(0, -0.02, 0.01), foot + Vector3(0, -0.26, 0), foot + Vector3(0, -0.5, -0.14),
				foot + Vector3(0, -0.68, -0.38)], 3), 0.165, WALNUT, 6, 0.65)
	var rows: Array[PackedVector3Array] = []
	var piping: Array[Vector3] = []
	for i: int in 9:
		var t: float = (i - 4) / 4.0
		var y: float = high + minf(0.68, reach * 0.55) * (1.0 - t * t)
		var x: float = reach * t
		var scallop: float = -0.042 * absf(sin(i * PI * 0.5))
		var at := Vector3(x, y, 0)
		var row := PackedVector3Array()
		for p: Vector2 in [Vector2(-0.84, -0.01), Vector2(-0.71, 0.24), Vector2(-0.09, 0.20),
				Vector2(0.11, 0.11), Vector2(0.145, -0.03 + scallop), Vector2(0.08, -0.14 + scallop),
				Vector2(-0.10, -0.15), Vector2(-0.77, -0.12)]:
			row.append(at + Vector3(0, p.y, p.x))
		rows.append(row)
		piping.append(at + Vector3(0, -0.085 + scallop, 0.11))
		if i in [1, 4, 7]:
			tube([at + Vector3(0, 0.20, -0.73), at + Vector3(0, 0.22, -0.12),
					at + Vector3(0, 0.10, 0.10), at + Vector3(0, -0.07 + scallop, 0.105)], 0.064, CLAY, 6)
	for side: int in [-1, 1]:
		var cap := PackedVector3Array()
		for i: int in 8:
			cap.append(Vector3(side * (reach + 0.04), high - 0.02, -0.33))
		if side < 0:
			rows.push_front(cap)
		else:
			rows.append(cap)
	skin(rows, [BARK, lining, lining, PEACH, CLAY, BARK, WALNUT, BARK], true, MATTE, false, false, true)
	tube(piping, 0.048, BREAD, 6)


# Three soft keepsakes for the three secrets of the Listening pool. A quiet
# minnow, a darter looking up at the light and a loach humming into the cave.
func _fish(x: float, high: float, fabric: Color, kind: int) -> void:
	var at := Vector3(x, high - 0.43, 0.01)
	rod(at + Vector3.UP * 0.154, Vector3(x, high + (0.35 if kind == 1 else 0.654), 0.01),
			0.026, BREAD, 5)
	frame *= pose(at, Vector3(0, 0, 13 if kind == 1 else -6))
	var rows: Array[PackedVector3Array] = []
	for cut: Vector2 in [Vector2(-0.406, 0), Vector2(-0.343, 0.086), Vector2(-0.145, 0.2),
			Vector2(0.058, 0.264), Vector2(0.242, 0.232), Vector2(0.348, 0.141), Vector2(0.377, 0)]:
		var row := PackedVector3Array()
		for i: int in 10:
			var a: float = i * TAU / 10
			row.append(Vector3(cut.x, cos(a) * cut.y, 0.553 * sin(a) * cut.y))
		rows.append(row)
	skin(rows, [fabric, fabric, fabric, BREAD, LINEN, LINEN, BREAD, fabric, fabric, fabric],
			true, MATTE, false, false, true)
	for side: int in [-1, 1]:
		ball(Vector3(0.293, 0.151, 0.136), fabric, Vector3(-0.433, side * 0.077, 0),
				Vector3(0, 0, -side * 32), 6)
	ball(Vector3(0.245, 0.114, 0.112), LINEN, Vector3(-0.081, -0.036, 0.115), Vector3(0, 0, 29), 7)
	var eye := Vector3(0.204, 0.05, 0.123)
	ball(Vector3(0.126, 0.157, 0.068), P.INK, eye, Vector3.ZERO, 7)
	ball(Vector3.ONE * 0.048, LINEN, eye + Vector3(0.018, 0.036, 0.028), Vector3.ZERO, 5)
	ball(Vector3(0.099, 0.048, 0.04), CLAY, Vector3(0.155, -0.06, 0.125), Vector3.ZERO, 6)
	if kind == 2:
		ball(Vector3(0.069, 0.087, 0.053), BARK, Vector3(0.347, -0.014, 0.057), Vector3.ZERO, 6)


func _bell() -> void:
	# Full flared bell with a clear clapper while keeping headroom >= 1.61 m and staying behind x = -15.0.
	rod(Vector3.UP * 2.02, Vector3.UP * 2.55, 0.036, BREAD, 6)
	ball(Vector3(0.20, 0.22, 0.20), CLAY, Vector3.UP * 2.34, Vector3.ZERO, 6)
	lathe([Vector2(0, 1.76), Vector2(0.305, 1.74), Vector2(0.34, 1.80),
			Vector2(0.32, 1.88), Vector2(0.26, 1.96), Vector2(0.23, 2.15),
			Vector2(0.145, 2.24), Vector2(0, 2.26)],
			[BARK, WALNUT, BREAD, PEACH, CLAY, BREAD, LINEN],
			Vector3.ZERO, Vector3.ZERO, 12)
	ball(Vector3(0.25, 0.25, 0.25), PLUM, Vector3(0, 1.735, 0.0), Vector3.ZERO, 7)
	ball(Vector3(0.11, 0.11, 0.11), LINEN, Vector3(0, 1.70, 0.07), Vector3.ZERO, 5)
