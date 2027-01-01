extends RefCounted
## The moon mouse and the snow weasel, in the pieces that move (MoonAnimal). Faces point along -Z, one unit is about
## 5 cm. Each has a glass helmet, like everybody up there.

const Models: GDScript = preload("res://scripts/world/meeting_models.gd")
const INK := Models.INK
const CREAM := Models.CREAM
const PINK := Models.PINK
const GOLD := Models.GOLD
const RED := Models.RED
const APRICOT := Color("#f3a765")
const APRICOT_DARK := Color("#c97843")
const COCOA := Color("#a9673f")
const COCOA_DARK := Color("#5b3a34")
const WHITE := Color("#fffaf2")
const TEAL := Color("#2fb9ae")
const SNOW := Color("#f4f9ff")
const SNOW_SHADE := Color("#c4d8ee")
const MOUSE_EARS := Vector3(4.5, 8.3, 0.4)

static var _glass: ShaderMaterial


static func piece(parent: Node3D, node_name: String, draw: Callable, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.name = node_name
	out.mesh = Models.model(draw, "moon_animal_%s" % draw.get_method())
	out.position = at
	parent.add_child(out)
	return out


## Clear in the middle and bright at the edge, with one shine on it.
static func bubble(parent: Node3D, node_name: String, across: float, at: Vector3) -> MeshInstance3D:
	if _glass == null:
		_glass = ShaderMaterial.new()
		_glass.shader = Shader.new()
		_glass.shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
void fragment() {
	vec3 way = normalize(NORMAL);
	float edge = pow(1.0 - clamp(dot(way, VIEW), 0.0, 1.0), 2.4);
	float shine = smoothstep(0.955, 0.975, dot(way, normalize(vec3(-0.42, 0.55, 0.72))));
	vec3 tint = mix(vec3(0.72, 0.93, 1.0), vec3(1.0), shine);
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(tint, vec3(2.2));
	ALPHA = clamp(0.07 + edge * 0.7 + shine * 0.75, 0.0, 0.9);
}
"""
	var out := MeshInstance3D.new()
	out.name = node_name
	var ball := SphereMesh.new()
	ball.radius = across * 0.5
	ball.height = across
	ball.radial_segments = 28
	ball.rings = 14
	ball.material = _glass
	out.mesh = ball
	out.position = at
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(out)
	return out


static func _shut(kit: RoundKit, at: Vector3, wide: float, side: int) -> void:
	kit.tube([at + Vector3(-0.5 * side, 0.16, 0.05) * wide, at + Vector3(0, -0.12, -0.12) * wide,
			at + Vector3(0.5 * side, 0.14, 0.3) * wide] as Array[Vector3], wide * 0.11, INK, 6)


# --- The mouse ------------------------------------------------------------------

static func mouse_body(kit: RoundKit) -> void:
	kit.ball(Vector3(10.6, 10.6, 9.8), APRICOT, Vector3(0, 5.9, 0), Vector3.ZERO, 18)
	kit.ball(Vector3(7.6, 8.4, 4.6), CREAM, Vector3(0, 5.5, -3.05), Vector3.ZERO, 14)
	# The air it brings along.
	kit.box(Vector3(5.6, 5.4, 2.8), RED, Vector3(0, 7.0, 5.0), Vector3(-8, 0, 0), 1.1)
	kit.ball(Vector3(1.8, 1.8, 1.8), GOLD, Vector3(0, 10.1, 5.2), Vector3.ZERO, 8)
	for s: int in [-1, 1]:
		kit.tube([Vector3(s * 2.4, 9.4, 4.4), Vector3(s * 4.2, 9.2, 0.6), Vector3(s * 4.0, 6.6, -3.2)] as Array[Vector3], 0.42, RED, 6)
	kit.ring(3.9, 0.85, GOLD, Vector3(0, 10.6, -0.3), Vector3.ZERO, 20)


static func mouse_foot(kit: RoundKit) -> void:
	kit.ball(Vector3(2.9, 1.9, 6.8), CREAM, Vector3(0, 0.95, -1.9), Vector3.ZERO, 10)
	kit.ball(Vector3(3.6, 4.2, 4.4), APRICOT, Vector3(0, 2.4, 0.9), Vector3.ZERO, 10)
	for toe: int in [-1, 0, 1]:
		kit.ball(Vector3(1.0, 1.0, 1.2), PINK, Vector3(toe * 0.85, 0.8, -4.9), Vector3.ZERO, 6)


static func mouse_paw(kit: RoundKit) -> void:
	kit.ball(Vector3(1.9, 3.9, 1.9), APRICOT, Vector3(0, -1.6, 0), Vector3.ZERO, 8)
	kit.ball(Vector3(1.7, 1.6, 1.7), PINK, Vector3(0, -3.5, -0.1), Vector3.ZERO, 8)


static func mouse_tail(kit: RoundKit) -> void:
	kit.tube(RoundKit.curve([Vector3.ZERO, Vector3(0.2, -1.2, 3.6), Vector3(1.4, 0.4, 7.4), Vector3(1.8, 4.2, 9.6), Vector3(0.9, 7.8, 9.0)] as Array[Vector3], 4),
			0.62, APRICOT_DARK, 7, 0.75)
	kit.ball(Vector3(3.0, 4.8, 3.0), COCOA_DARK, Vector3(0.6, 9.2, 8.6), Vector3(0, 0, 14), 9)
	kit.ball(Vector3(1.7, 2.4, 1.7), CREAM, Vector3(0.2, 11.4, 8.3), Vector3(0, 0, 14), 7)


static func mouse_head(kit: RoundKit) -> void:
	kit.ball(Vector3(10.0, 8.8, 9.0), APRICOT, Vector3(0, 3.8, 0), Vector3.ZERO, 18)
	kit.ball(Vector3(4.9, 3.5, 3.8), CREAM, Vector3(0, 2.7, -3.7), Vector3.ZERO, 12)
	kit.ball(Vector3(1.5, 1.2, 1.1), Color("#e2566a"), Vector3(0, 3.8, -5.5), Vector3.ZERO, 8)
	for s: int in [-1, 1]:
		kit.ball(Vector3(2.0, 1.3, 1.0), PINK, Vector3(s * 3.6, 2.5, -3.0), Vector3(0, s * -38, 0), 8)
		kit.ball(Vector3(1.5, 0.7, 0.8), CREAM, Vector3(s * 2.1, 6.7, -3.3), Vector3(18, 0, s * -12), 7)
		for up: int in 2:
			kit.rod(Vector3(s * 1.5, 2.9 - up * 0.6, -4.9), Vector3(s * 4.5, 3.3 - up * 1.4, -4.7), 0.07, COCOA_DARK, 4)


static func mouse_eyes(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		Models._eye(kit, Vector3(s * 2.3, 4.7, -3.75), 1.95, true)


static func mouse_eyes_shut(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		_shut(kit, Vector3(s * 2.35, 4.4, -4.15), 2.0, s)


static func mouse_ear(kit: RoundKit) -> void:
	kit.ball(Vector3(6.6, 7.0, 1.9), APRICOT, Vector3(0, 2.4, 0), Vector3.ZERO, 16)
	kit.ball(Vector3(4.9, 5.3, 1.3), PINK, Vector3(0, 2.3, -0.62), Vector3.ZERO, 14)


# --- The weasel -----------------------------------------------------------------

static func weasel_body(kit: RoundKit) -> void:
	kit.lathe([Vector2(0, 0.2), Vector2(2.6, 0.5), Vector2(4.1, 1.9), Vector2(4.6, 4.2), Vector2(4.2, 7.4), Vector2(3.6, 10.6),
			Vector2(3.3, 13.6), Vector2(2.9, 15.8), Vector2(1.6, 17.2), Vector2(0, 17.6)] as Array[Vector2], [COCOA] as Array[Color], Vector3.ZERO, Vector3.ZERO, 18)
	kit.ball(Vector3(6.6, 15.4, 5.0), WHITE, Vector3(0, 8.0, -2.0), Vector3.ZERO, 16)
	kit.ring(3.3, 1.15, TEAL, Vector3(0, 15.4, -0.2), Vector3(4, 0, 0), 20)
	kit.ball(Vector3(2.4, 2.2, 1.8), TEAL, Vector3(2.5, 14.6, -3.1), Vector3.ZERO, 8)
	kit.box(Vector3(2.0, 5.2, 0.9), TEAL, Vector3(3.0, 12.0, -3.2), Vector3(0, -24, 9), 0.6)
	kit.box(Vector3(2.0, 0.9, 1.0), WHITE, Vector3(3.3, 10.2, -3.25), Vector3(0, -24, 9), 0.3)


static func weasel_foot(kit: RoundKit) -> void:
	kit.ball(Vector3(2.8, 1.8, 5.2), WHITE, Vector3(0, 0.9, -1.4), Vector3.ZERO, 10)


static func weasel_paw(kit: RoundKit) -> void:
	kit.ball(Vector3(2.1, 5.2, 2.1), COCOA, Vector3(0, -2.0, 0), Vector3.ZERO, 9)
	kit.ball(Vector3(2.1, 2.0, 2.2), WHITE, Vector3(0, -4.3, -0.1), Vector3.ZERO, 8)


static func weasel_tail(kit: RoundKit) -> void:
	kit.tube(RoundKit.curve([Vector3.ZERO, Vector3(0.4, -0.2, 3.2), Vector3(1.2, 1.4, 6.2), Vector3(1.8, 4.6, 7.8)] as Array[Vector3], 4), 1.3, COCOA, 9, 1.05)
	kit.ball(Vector3(3.3, 5.0, 3.3), INK, Vector3(2.0, 6.4, 8.2), Vector3(14, 0, -10), 10)


static func weasel_head(kit: RoundKit) -> void:
	kit.ball(Vector3(8.6, 7.2, 8.8), COCOA, Vector3(0, 3.7, -0.2), Vector3.ZERO, 18)
	kit.ball(Vector3(6.4, 3.9, 5.2), WHITE, Vector3(0, 2.4, -2.9), Vector3.ZERO, 14)
	kit.ball(Vector3(1.7, 1.25, 1.1), INK, Vector3(0, 3.5, -5.4), Vector3.ZERO, 8)
	kit.tube([Vector3(-1.1, 2.0, -5.1), Vector3(0, 1.6, -5.5), Vector3(1.1, 2.0, -5.1)] as Array[Vector3], 0.16, INK, 5)
	for s: int in [-1, 1]:
		kit.ball(Vector3(3.1, 3.2, 1.8), COCOA, Vector3(s * 3.1, 6.9, 0.3), Vector3(0, 0, s * -18), 10)
		kit.ball(Vector3(1.9, 2.0, 1.2), PINK, Vector3(s * 3.1, 6.9, -0.4), Vector3(0, 0, s * -18), 8)
		kit.ball(Vector3(1.9, 1.1, 1.0), PINK, Vector3(s * 3.2, 2.6, -3.0), Vector3(0, s * -38, 0), 7)
		kit.ball(Vector3(1.4, 0.8, 0.8), WHITE, Vector3(s * 1.9, 6.4, -3.3), Vector3(20, 0, s * -10), 7)


static func weasel_eyes(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		Models._eye(kit, Vector3(s * 2.05, 4.4, -3.7), 1.8, true)


static func weasel_eyes_shut(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		_shut(kit, Vector3(s * 2.05, 4.2, -4.1), 1.8, s)


## Curled up with its nose on its tail.
static func weasel_curled(kit: RoundKit) -> void:
	var round_it: Array[Vector3] = []
	for i: int in 15:
		round_it.append(Vector3(sin(i * 0.36) * 4.6, 2.8, -cos(i * 0.36) * 4.6))
	kit.tube(round_it, 3.0, COCOA, 12, 0.72)
	kit.ball(Vector3(6.6, 4.6, 6.4), INK, Vector3(-4.2, 2.6, -2.6), Vector3(0, 40, 0), 12)
	kit.ball(Vector3(3.4, 1.4, 3.4), WHITE, Vector3(1.0, 5.2, 0.6), Vector3.ZERO, 8)
	kit.frame = RoundKit.pose(Vector3(0.6, 1.2, -4.4), Vector3(8, 24, 12))
	weasel_head(kit)
	weasel_eyes_shut(kit)


# --- The snow -------------------------------------------------------------------

## How deep the snow lies where the weasel digs.
const SNOW_DEEP: float = 3.0


## The banks on the drift: where they lie, how high they are and how wide.
const BANKS: Array[Vector4] = [Vector4(-58, -46, 13, 17), Vector4(-34, -70, 19, 19), Vector4(2, -76, 11, 15), Vector4(-78, -10, 7, 14), Vector4(36, -66, 5, 13),
		Vector4(74, 24, 5, 13), Vector4(24, 72, 4, 14), Vector4(-66, 38, 4, 12)]


## The snow it digs in: a low, uneven drift with a soft edge, blown up into banks at the back.
static func drift(kit: RoundKit) -> void:
	var rows: Array[PackedVector3Array] = []
	var tints: Array[Color] = []
	for i: int in 23:
		var share := 1.0 - i / 22.0
		var row := PackedVector3Array()
		for j: int in 60:
			var way := TAU * j / 60.0
			var wide := (94.0 + 5.0 * sin(way * 2.0 + 2.4) + 5.0 * sin(way * 5.0 + 1.0) + 2.5 * sin(way * 8.0)) * share
			var at := Vector3(cos(way) * wide, 0, sin(way) * wide)
			for bank: Vector4 in BANKS:
				at.y += bank.z * exp(-Vector2(at.x - bank.x, at.z - bank.y).length_squared() / (bank.w * bank.w))
			at.y *= smoothstep(58.0, 78.0, Vector2(at.x, at.z).length())  # Level where the holes are.
			# Blown into soft ripples by the vents.
			at.y += 0.45 * sin(at.x * 0.16 + at.z * 0.05 + 1.6 * sin(at.z * 0.06))
			at.y = (at.y + SNOW_DEEP) * smoothstep(1.0, 0.8, share) - 0.5 * smoothstep(0.9, 1.0, share)
			row.append(at)
		rows.append(row)
		if i > 0:
			tints.append(SNOW_SHADE.lerp(SNOW, smoothstep(0.98, 0.94, share)))
	kit.skin(rows, tints)


## A way down into the snow, with what somebody small threw out of it piled up around it, most of it on one side.
static func hole(kit: RoundKit) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(20.5, -0.3), Vector2(17.0, 1.0), Vector2(13.4, 2.7), Vector2(10.4, 3.3), Vector2(8.6, 2.5), Vector2(7.7, 0.9), Vector2(7.4, -0.2)] as Array[Vector2]:
		var row := PackedVector3Array()
		for j: int in 28:
			var way := TAU * j / 28.0
			var more := 1.0 + 0.07 * sin(way * 3.0 + 1.0) + 0.05 * sin(way * 7.0)
			var piled := 1.0 + 0.55 * maxf(0.0, -sin(way + 0.7))
			row.append(Vector3(cos(way) * step.x * more, step.y * (piled if step.y > 0.0 else 1.0), sin(way) * step.x * more))
		rows.append(row)
	kit.skin(rows, [SNOW, SNOW, SNOW, SNOW, SNOW_SHADE, Color("#8fa9d0")] as Array[Color])
	kit.ball(Vector3(16.4, 0.9, 16.4), Color("#2c3d63"), Vector3.UP * 0.2, Vector3.ZERO, 20)
	for i: int in 4:
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * 0.55 - 0.3)
		kit.ball(Vector3(4.4, 3.4, 4.0) * (0.6 + 0.16 * (i % 4)), SNOW, way * (15.0 + (i * 5) % 7) + Vector3.UP * 1.4, Vector3(0, i * 50, 0), 10)


static func bump(kit: RoundKit) -> void:
	kit.lathe([Vector2(13.4, -0.4), Vector2(11.4, 1.2), Vector2(9.0, 3.5), Vector2(6.0, 5.8), Vector2(2.8, 7.2), Vector2(0, 7.6)] as Array[Vector2],
			[SNOW_SHADE.lerp(SNOW, 0.45), SNOW, SNOW, SNOW, SNOW] as Array[Color], Vector3.ZERO, Vector3.ZERO, 20)
	for i: int in 5:
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * 1.3)
		kit.ball(Vector3(4.6, 3.4, 4.2) * (0.7 + 0.15 * (i % 3)), SNOW, way * (7.4 + i % 3) + Vector3.UP * (3.6 - i % 3), Vector3(0, i * 40, 0), 9)


static func heap(kit: RoundKit) -> void:
	kit.ball(Vector3(8.4, 4.0, 8.0), SNOW, Vector3(0, 0.6, 0), Vector3.ZERO, 14)
	kit.ball(Vector3(4.6, 3.0, 4.6), SNOW, Vector3(0.5, 2.5, 0.2), Vector3.ZERO, 10)


## What the weasel shows, held next to it. A mark for every 10 cm.
static func tape(kit: RoundKit) -> void:
	kit.box(Vector3(2.0, 25.0, 0.5), GOLD, Vector3(0, 12.5, 0), Vector3.ZERO, 0.2)
	for i: int in 9:
		kit.box(Vector3(1.3 if i % 2 == 0 else 0.8, 0.4, 0.3), INK, Vector3(-0.25, 2.65 * (i + 1), -0.3), Vector3.ZERO, 0.1)
