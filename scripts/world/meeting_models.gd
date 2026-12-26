extends RefCounted
## Faces point along -Z. Keep the old pose scales so the paths and hops stay the same.

const INK := Color("#332333")
const CREAM := Color("#fff1cf")
const GOLD := Color("#ffb12e")
const RED := Color("#ee3446")
const PINK := Color("#ff9392")

static var _coat: ShaderMaterial


static func model(draw: Callable) -> ArrayMesh:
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
	var mesh := RoundKit.made("meeting_%s" % draw.get_method(), draw)
	if mesh.surface_get_material(0) != _coat:
		mesh.surface_set_material(0, _coat)
	return mesh


static func _eye(kit: RoundKit, at: Vector3, width: float) -> void:
	kit.ball(Vector3(1, 1.16, 0.78) * width, INK, at, Vector3.ZERO, 8)
	kit.ball(Vector3.ONE * width * 0.32, Color.WHITE, at + Vector3(0.1, 0.26, -0.32) * width, Vector3.ZERO, 4)


static func hen(kit: RoundKit) -> void:
	# A short back leaves room for the first chick on a tight bend.
	kit.ball(Vector3(7.3, 6.2, 7.1), CREAM, Vector3(0, 4.5, -0.34))
	kit.ball(Vector3(6.3, 5.8, 6), Color.FLORAL_WHITE, Vector3(0, 6.6, -2.5))
	kit.ball(Vector3(2.9, 4.4, 2.2), Color.FLORAL_WHITE, Vector3(0, 6.35, 2.58), Vector3(24, 0, 0), 8)
	for s: int in [-1, 1]:
		kit.ball(Vector3(1.9, 3.8, 5), Color("#ffdda0"), Vector3(3.1 * s, 4.6, -0.14), Vector3(-18, 0, 0), 8)
		kit.rod(Vector3(s * 1.5, 0.6, 0), Vector3(s * 1.5, 2.6, 0), 0.43, GOLD, 5)
		kit.ball(Vector3(1.8, 1.2, 2.8), GOLD, Vector3(s * 1.5, 0.6, -0.55), Vector3.ZERO, 6)
		_eye(kit, Vector3(s * 1.58, 7.1, -4.91), 1.29)
	for i: int in [-1, 0, 1]:
		kit.ball(Vector3(1.6, 2.6, 1.9), RED, Vector3(0, 9.7 - absi(i) * 0.45, -2.4 + i * 1.3), Vector3(i * 24, 0, 0), 6)
	kit.ball(Vector3(1.35, 2.1, 1.1), RED, Vector3(0, 5.4, -5.1), Vector3.ZERO, 6)
	kit.tube([Vector3(0, 6.45, -5), Vector3(0, 6.16, -6.8)], 1.03, GOLD, 7, 0.18)


static func chick(kit: RoundKit) -> void:
	# The whole bird fits in one puff of down.
	kit.ball(Vector3(13, 12.1, 13), Color("#ffdb39"), Vector3(0, 6.95, 0), Vector3.ZERO, 16)
	kit.ball(Vector3(2.6, 3.6, 3), Color("#ffec77"), Vector3(0, 12.35, 0), Vector3(38, 0, 0), 7)
	for s: int in [-1, 1]:
		kit.ball(Vector3(3.6, 4.8, 6), Color("#fff18a"), Vector3(s * 5.85, 6, 0.4), Vector3(-20, 0, s * 15), 8)
		kit.ball(Vector3(3.9, 2.4, 5), GOLD, Vector3(s * 2.65, 1.2, -1.4), Vector3.ZERO, 7)
		_eye(kit, Vector3(s * 3, 8.7, -5.4), 2.35)
	kit.tube([Vector3(0, 7.5, -6), Vector3(0, 7.2, -8.6)], 1.55, Color("#ff8924"), 8, 0.24)


static func drinking(kit: RoundKit) -> void:
	# Bow the head around the neck, keeping all four feet down.
	rabbit(kit, RoundKit.pose(Vector3(0, 4.6, -4.6), Vector3.LEFT * 52) * RoundKit.pose(Vector3(0, -7, 2.3)))


static func rabbit(kit: RoundKit, head: Transform3D = Transform3D.IDENTITY) -> void:
	var fur := Color("#e7aa79")
	kit.ball(Vector3(9.4, 8.3, 10.2), fur, Vector3(0, 5, 1.4))
	kit.frame = head
	kit.ball(Vector3(10, 8.7, 8.9), Color("#ffc792"), Vector3(0, 7, -2.3))
	kit.frame = Transform3D.IDENTITY
	kit.ball(Vector3.ONE * 4.1, Color.WHITE, Vector3(0, 5.2, 6.3), Vector3.ZERO, 8)
	for s: int in [-1, 1]:
		kit.frame = head
		var ear := Vector3(s * 2.8, 13, -1)
		var turn := Vector3(14, 0, -s * 12)
		kit.ball(Vector3(3.25, 9.4, 2.8), fur, ear, turn, 8)
		kit.ball(Vector3(2, 7.2, 1.35), PINK, ear + Vector3(0, 0.24, -0.94), turn, 6)
		kit.frame = Transform3D.IDENTITY
		kit.ball(Vector3(4.1, 5.4, 6), fur, Vector3(s * 3.2, 3, 2), Vector3.ZERO, 8)
		for z: int in [-3, 2]:
			kit.ball(Vector3(3.3, 2.8, 4), CREAM, Vector3(s * 2.5, 1.4, z), Vector3.ZERO, 6)
		kit.frame = head
		_eye(kit, Vector3(2.46 * s, 7.7, -6.03), 1.85)
	kit.ball(Vector3(1.7, 1.25, 1.3), Color("#b55455"), Vector3(0, 6.8, -6.65), Vector3.ZERO, 5)


static func goat(kit: RoundKit) -> void:
	kit.ball(Vector3(8, 7.3, 10.8), CREAM, Vector3(0, 6, 0.9), Vector3.ZERO, 14)
	kit.ball(Vector3(2, 3.8, 2.1), Color.FLORAL_WHITE, Vector3(0, 7.7, 6), Vector3(39, 0, 0), 7)
	for s: int in [-1, 1]:
		for z: int in [-2, 3]:
			kit.tube([Vector3(s * 2.25, 1, z), Vector3(s * 2.25, 5.4, z)], 0.9, CREAM, 7, 1.4)
			kit.ball(Vector3(2.15, 2, 2.5), Color("#614044"), Vector3(s * 2.25, 1, z), Vector3.ZERO, 7)
	_head(kit, Vector3(0, 9.1, -3.4), false)


static func sleepers(kit: RoundKit) -> void:
	# Their bellies meet in the middle. Just the toes peek out in front.
	kit.ball(Vector3(10.8, 9.6, 11.8), CREAM, Vector3(0, 4.8, 1.15), Vector3.ZERO, 14)
	kit.ball(Vector3(2, 3.4, 2.1), Color.FLORAL_WHITE, Vector3(0, 6, 6.8), Vector3(54, 0, 0), 7)
	for s: int in [-1, 1]:
		kit.ball(Vector3(3.6, 3.6, 7.5), CREAM, Vector3(s * 2.95, 1.8, -1.4), Vector3.ZERO, 8)
		kit.ball(Vector3(2.3, 2.3, 2.8), Color("#614044"), Vector3(s * 2.95, 1.15, -4.7), Vector3.ZERO, 7)
	_head(kit, Vector3(0, 6.2, -4.35), true)


static func _head(kit: RoundKit, at: Vector3, asleep: bool) -> void:
	kit.frame = RoundKit.pose(at, Vector3.RIGHT * 12 if asleep else Vector3.ZERO)
	kit.ball(Vector3(8.5, 7.4, 7.5), Color.FLORAL_WHITE, Vector3.ZERO, Vector3.ZERO, 14)
	for s: int in [-1, 1]:
		kit.tube([Vector3(s * 1.95, 2.4, 0), Vector3(s * 2.3, 4.3, 0.25),
				Vector3(s * 2.55, 5.35, 1), Vector3(s * 2.6, 5.8, 2.25)], 0.96, Color("#b87740"), 7, 0.3)
		var ear := Vector3(s * 4.65, 1, 0)
		kit.ball(Vector3(4.1, 2.2, 2.3), CREAM, ear, Vector3(0, 0, s * 12), 8)
		kit.ball(Vector3(2.9, 1.3, 1), PINK, ear + Vector3(0, 0.24, -0.77), Vector3(0, 0, s * 12), 6)
		if asleep:
			kit.tube([Vector3(s * 1.28, 0.78, -3.51), Vector3(s * 2.1, 0.37, -3.24),
					Vector3(s * 2.92, 0.75, -2.66)], 0.24, INK, 6)
		else:
			_eye(kit, Vector3(s * 2.1, 0.52, -3.14), 1.56)
	kit.tube([Vector3(0, -2, -3.6), Vector3(0, -4.7, -3.45)], 1.17, Color("#edc491"), 7, 0.2)
	kit.ball(Vector3(4.7, 3.1, 3.2), Color("#ffcd9e"), Vector3(0, -1.1, -3.28), Vector3.ZERO, 10)
	kit.ball(Vector3(1.73, 1, 1), Color("#713f3c"), Vector3(0, -0.48, -4.6), Vector3.ZERO, 6)
