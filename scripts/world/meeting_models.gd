extends RefCounted
## Faces point along -Z. Keep the old pose scales so the paths and hops stay the same.

const INK := Color("#332333")
const CREAM := Color("#fff1cf")
const GOLD := Color("#ffb12e")
const RED := Color("#ee3446")
const PINK := Color("#ff9392")

static var _coat: ShaderMaterial


static func model(draw: Callable, key: String = "") -> ArrayMesh:
	if _coat == null:
		# Keep the moonlit backs brighter than the bellies without washing out the eyes.
		_coat = ShaderMaterial.new()
		_coat.shader = Shader.new()
		_coat.shader.code = """
shader_type spatial;
void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 0.9;
	float up = dot(NORMAL, VIEW_MATRIX[1].xyz);
	EMISSION = ALBEDO * (0.095 + 0.065 * up);
}
"""
	var mesh := RoundKit.made("meeting_%s" % draw.get_method() if key.is_empty() else key, draw)
	if mesh.surface_get_material(0) != _coat:
		mesh.surface_set_material(0, _coat)
	return mesh


static func _eye(kit: RoundKit, at: Vector3, width: float, close: bool = false) -> void:
	kit.ball(Vector3(1, 1.16, 0.78) * width, INK, at, Vector3.ZERO, 12 if close else 8)
	kit.ball(Vector3.ONE * width * 0.32, Color.WHITE, at + Vector3(0.1, 0.24, -0.32) * width, Vector3.ZERO, 7 if close else 4)


static func chick(kit: RoundKit) -> void:
	# The whole bird fits in one puff of down.
	kit.ball(Vector3(13, 12.1, 13), Color("#ffdb39"), Vector3(0, 6.95, 0), Vector3.ZERO, 16)
	kit.ball(Vector3(2.6, 3.6, 3), Color("#ffec77"), Vector3(0, 12.35, 0), Vector3(38, 0, 0), 7)
	for s: int in [-1, 1]:
		kit.ball(Vector3(3.6, 4.8, 6), Color("#fff18a"), Vector3(s * 5.85, 6, 0.4), Vector3(-20, 0, s * 15), 8)
		kit.ball(Vector3(3.9, 2.4, 5), GOLD, Vector3(s * 2.65, 1.2, -1.4), Vector3.ZERO, 7)
		_eye(kit, Vector3(s * 3, 8.7, -5.4), 2.35)
	kit.tube([Vector3(0, 7.5, -6), Vector3(0, 7.2, -8.6)], 1.55, Color("#ff8924"), 8, 0.24)


static func sleepers(kit: RoundKit) -> void:
	# Their bellies meet in the middle. Just the toes peek out in front.
	kit.ball(Vector3(10.8, 9.6, 11.8), CREAM, Vector3(0, 4.8, 1.15), Vector3.ZERO, 14)
	kit.ball(Vector3(2, 3.4, 2.1), Color.FLORAL_WHITE, Vector3(0, 6, 6.8), Vector3(54, 0, 0), 7)
	for s: int in [-1, 1]:
		kit.ball(Vector3(3.6, 3.6, 7.5), CREAM, Vector3(s * 2.95, 1.8, -1.4), Vector3.ZERO, 8)
		kit.ball(Vector3(2.3, 2.3, 2.8), Color("#614044"), Vector3(s * 2.95, 1.15, -4.7), Vector3.ZERO, 7)
	face(kit, "goat", RoundKit.pose(Vector3(0, 6.2, -4.35), Vector3.RIGHT * 12), true)


# Meetings bake the same parts into one lighter mesh for the whole line.
const NECK: Dictionary[String, Vector3] = {
	"hen": Vector3(0, 6.65, -2.35), "goat": Vector3(0, 9, -3.4), "rabbit": Vector3(0, 7, -2.3),
}
const EYE: Dictionary[String, Vector3] = {
	"hen": Vector3(1.75, 0, -2.6), "goat": Vector3(2.35, 0, -3.24), "rabbit": Vector3(2.6, 0, -3.78),
}
const FUR := Color("#e7aa79")


static func hen(kit: RoundKit) -> void:
	whole(kit, "hen")


static func goat(kit: RoundKit) -> void:
	whole(kit, "goat")


static func rabbit(kit: RoundKit) -> void:
	whole(kit, "rabbit")


static func drinking(kit: RoundKit) -> void:
	whole(kit, "rabbit", RoundKit.pose(Vector3(0, 4.6, -4.6), Vector3.LEFT * 52))


static func whole(kit: RoundKit, kind: String, bowed: Transform3D = Transform3D.IDENTITY) -> void:
	body(kit, kind, false)
	for at: Vector3 in stance(kind):
		kit.frame = RoundKit.pose(at)
		foot(kit, kind)
	face(kit, kind, RoundKit.pose(NECK[kind]) if bowed == Transform3D.IDENTITY else bowed)


static func face(kit: RoundKit, kind: String, pose: Transform3D, asleep: bool = false) -> void:
	kit.frame = pose
	head(kit, kind, false)
	for side: int in [-1, 1]:
		if kind != "hen":
			kit.frame = pose * RoundKit.pose(ear_base(kind, side))
			ear(kit, kind, side, false)
		kit.frame = pose * RoundKit.pose(eye_at(kind, side))
		if asleep:
			kit.tube([Vector3(-0.82 * side, 0.22, -0.4), Vector3(0, -0.15, -0.1),
					Vector3(0.82 * side, 0.2, 0.46)], 0.21, INK, 6)
		else:
			eyes(kit, kind)


static func eye_at(kind: String, side: int) -> Vector3:
	return EYE[kind] * Vector3(side, 1, 1)


static func eyes(kit: RoundKit, kind: String, close: bool = false) -> void:
	_eye(kit, Vector3.ZERO, 1.42 if kind == "hen" else 1.92, close)


static func stance(kind: String) -> Array[Vector3]:
	var feet: Array[Vector3] = []
	for s: int in [-1, 1]:
		if kind == "hen":
			feet.append(Vector3(s * 1.5, 0, 0))
		elif kind == "goat":
			feet.append(Vector3(s * 2.2, 0, -2))
			feet.append(Vector3(s * 2.2, 0, 3))
		else:
			feet.append(Vector3(s * 2.5, 0, -3))
			feet.append(Vector3(s * 2.5, 0, 2.5))
	return feet


static func foot(kit: RoundKit, kind: String, close: bool = false) -> void:
	var sides := 10 if close else 6
	match kind:
		"hen":
			kit.rod(Vector3.UP * 0.6, Vector3.UP * 2.8, 0.43, GOLD, 5)
			kit.ball(Vector3(1.8, 1.2, 2.8), GOLD, Vector3(0, 0.6, -0.55), Vector3.ZERO, sides)
		"goat":
			kit.tube([Vector3.UP, Vector3.UP * 5.4], 0.81, CREAM, 9, 1.6)
			kit.ball(Vector3(2.15, 2, 2.5), Color("#614044"), Vector3.UP, Vector3.ZERO, sides)
		"rabbit":
			kit.ball(Vector3(3.3, 2.8, 4), CREAM, Vector3.UP * 1.4, Vector3.ZERO, sides)


static func body(kit: RoundKit, kind: String, close: bool, pied: bool = false) -> void:
	var sides := 18 if close else 10
	match kind:
		"hen":
			kit.ball(Vector3(7.5, 6.5, 7.4), CREAM, Vector3(0, 4.5, -0.34), Vector3.ZERO, sides)
			kit.ball(Vector3(3.2, 4.8, 2.4), Color.FLORAL_WHITE, Vector3(0, 6.2, 2.6), Vector3(24, 0, 0), 10 if close else 8)
			for s: int in [-1, 1]:
				var wing := Color("#da7846") if pied else Color("#ffcf85")
				kit.ball(Vector3(2, 3.8, 5.4), wing, Vector3(3.15 * s, 4.6, 0), Vector3(24, 0, 0), 12 if close else 8)
				if close:
					kit.ball(Vector3(1.1, 1.5, 2.9), CREAM, Vector3(3.58 * s, 4.25, 0.42), Vector3(24, 0, 0), 8)
		"goat":
			kit.ball(Vector3(8.4, 7.6, 10.8), Color("#bc7955") if pied else CREAM, Vector3(0, 6, 0.9), Vector3.ZERO, sides)
			kit.ball(Vector3(2.4, 4, 2.3), Color.FLORAL_WHITE, Vector3(0, 7.7, 6), Vector3(39, 0, 0), 9)
		"rabbit":
			var coat := Color("#bd8467") if pied else FUR
			kit.ball(Vector3(9.4, 8.3, 10.2), coat, Vector3(0, 5, 1.4), Vector3.ZERO, sides)
			kit.ball(Vector3.ONE * 4.5, Color.WHITE, Vector3(0, 5.4, 6.4), Vector3.ZERO, 12 if close else 8)
			for s: int in [-1, 1]:
				kit.ball(Vector3(4.1, 5.4, 6), coat, Vector3(s * 3.2, 3, 2.4), Vector3.ZERO, 10 if close else 7)


static func ear_base(kind: String, s: int) -> Vector3:
	return Vector3(s * 3.4, 1.55, 0) if kind == "goat" else Vector3(s * 2, 2.6, 0)


static func ear(kit: RoundKit, kind: String, s: int, close: bool) -> void:
	var sides := 12 if close else 8
	if kind == "goat":
		var bend := Vector3(0, 0, -s * 32)
		kit.ball(Vector3(4.9, 2.35, 2.3), CREAM, Vector3(s * 1.6, -0.85, 0), bend, sides)
		kit.ball(Vector3(3.4, 1.33, 1), PINK, Vector3(s * 1.74, -0.85, -0.8), bend, 7)
	else:
		var turn := Vector3(14, 0, -s * 14)
		var at := Vector3(s * 0.92, 3.4, 0.95)
		kit.ball(Vector3(3.45, 9.4, 2.8), FUR, at, turn, sides)
		kit.ball(Vector3(2.05, 7.2, 1.35), PINK, at + Vector3(0, 0.24, -0.94), turn, 8 if close else 6)


static func head(kit: RoundKit, kind: String, close: bool) -> void:
	var sides := 20 if close else 12
	match kind:
		"hen":
			kit.ball(Vector3(6.9, 6.1, 6.2), Color.FLORAL_WHITE, Vector3.ZERO, Vector3.ZERO, sides)
			for i: int in [-1, 0, 1]:
				kit.ball(Vector3(1.6, 2.6, 1.9), RED, Vector3(0, 3.05 - absi(i) * 0.45, i * 1.3), Vector3(i * 24, 0, 0), 8 if close else 6)
			kit.ball(Vector3(1.35, 2, 1.1), RED, Vector3(0, -1.42, -2.6), Vector3.ZERO, 6)
			kit.ball(Vector3(2, 1.32, 2.2), GOLD, Vector3(0, -0.44, -3.25), Vector3.LEFT * 10, 10 if close else 6)
		"rabbit":
			kit.ball(Vector3(10.4, 8.8, 9), Color("#ffc792"), Vector3.ZERO, Vector3.ZERO, sides)
			if close:
				for s: int in [-1, 1]:
					kit.ball(Vector3(2.2, 1.84, 1.25), CREAM, Vector3(s * 0.86, -1.32, -4.05), Vector3.ZERO, 9)
			kit.ball(Vector3(1.56, 1.12, 1.2), Color("#a24950"), Vector3(0, -0.55, -4.55), Vector3.ZERO, 6)
		"goat":
			kit.ball(Vector3(9.2, 7.8, 7.8), Color.FLORAL_WHITE, Vector3.ZERO, Vector3.ZERO, sides)
			for s: int in [-1, 1]:
				kit.tube([Vector3(s * 2, 2.4, 0), Vector3(s * 2.3, 4.3, 0.25),
						Vector3(s * 2.55, 5.55, 1), Vector3(s * 2.6, 6, 2.45)], 1, Color("#a56538"), 8, 0.25)
			if close:
				kit.ball(Vector3(2.7, 1.65, 3.8), CREAM, Vector3(0, 3.12, -1.4), Vector3(-24, 0, 12), 10)
			kit.tube([Vector3(0, -2, -3.6), Vector3(0, -5.2, -3.2)], 1.3, Color("#eebf87"), 8, 0.16)
			kit.ball(Vector3(4.5, 3, 3.2), Color("#ffcd9e"), Vector3(0, -1.4, -3.28), Vector3.ZERO, 12)
			kit.ball(Vector3(1.73, 1, 1), Color("#713f3c"), Vector3(0, -0.86, -4.7), Vector3.ZERO, 7)
	for s: int in [-1, 1]:
		var cheek := eye_at(kind, s) + Vector3(s * 0.52, -1.32, 0.49)
		kit.ball(Vector3(1.48, 0.78, 0.7), PINK, cheek, Vector3(-15, -s * 32, 0), 8 if close else 5)
