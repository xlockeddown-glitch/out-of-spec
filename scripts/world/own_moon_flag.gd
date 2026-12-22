class_name OwnMoonFlag
extends Node3D
## The flag on the farm's own moon (OwnMoonHub): the pole and its collar lying ready, then the flag going
## up, then the flag and the plaque of the first landing. It hangs from a rod along its top, as there is no
## wind to hold it out. Only looks: the record is GameState's (OwnMoon). With reduced effects on it is up at
## once. Every size, time and colour is a [PLACEHOLDER]; none of them is teal, amber or red.

## The farm's own beast, a pixel to a letter.
const EMBLEM: Array[String] = [
	"..#.........#..",
	"...#..###..#...",
	".#..#.###.#..#.",
	"..##.#####.##..",
	"....#######....",
	"..##.#####.##..",
	".#..#.###.#..#.",
	"...#.......#...",
	"..#.........#..",
]
## The cloth's rim round the emblem, in pixels, and a pixel's size, m.
const RIM: int = 2
const PIXEL_M: float = 0.15
const POLE_M: float = 4.3
const POLE_R: float = 0.06
const RAISE_S: float = 2.4
## The pole is up by this share of it, and the cloth starts to come out a little before.
const POLE_BY: float = 0.55
const CLOTH_FROM: float = 0.45
const SWAY_RAD: float = 0.16
const CLOTH: Color = ScopeTheme.ENAMEL_TOP
const INK: Color = ScopeTheme.GLASS_LINE
const EDGE: Color = ScopeTheme.GOLD
## The plaque lies in front of the pole, tilted to the camera.
const PLAQUE_AT := Vector3(0.0, 0.42, 1.25)
const PLAQUE_SIZE := Vector3(1.9, 1.05, 0.1)

var _lying: Node3D
var _pole: Node3D
var _cloth: MeshInstance3D
var _plaque: Node3D
var _paint: Label3D
## Seconds into the raising; past RAISE_S it stands.
var _raised_s: float = -1.0


func _init() -> void:
	name = "Flag"
	rotation.y = PI * 0.25  # its cloth across the picture


func _ready() -> void:
	OwnMoonModel._drum(self, Vector3(0.0, 0.07, 0.0), 0.34, 0.24, OwnMoonModel.BRASS)
	OwnMoonModel._drum(self, Vector3(0.0, 0.2, 0.0), 0.12, 0.04, INK)
	_lying = Node3D.new()
	_lying.name = "Lying"
	_lying.position = Vector3(0.1, 0.16, 1.0)
	_lying.rotation.z = PI * 0.5
	add_child(_lying)
	OwnMoonModel._drum(_lying, Vector3.ZERO, POLE_R, POLE_M * 0.8, OwnMoonModel.BRASS)
	OwnMoonModel._drum(_lying, Vector3(0.0, 0.75, 0.0), 0.17, 1.7, CLOTH)
	for at: float in [0.2, 1.3]:
		OwnMoonModel._drum(_lying, Vector3(0.0, at, 0.0), 0.19, 0.1, INK)
	_pole = Node3D.new()
	_pole.name = "Pole"
	add_child(_pole)
	var stick: MeshInstance3D = OwnMoonModel._drum(_pole, Vector3(0.0, POLE_M * 0.5, 0.0), POLE_R, POLE_M, OwnMoonModel.BRASS)
	stick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	OwnMoonModel._ball(_pole, Vector3(0.0, POLE_M + 0.08, 0.0), 0.14, OwnMoonModel.BRASS)
	_cloth = MeshInstance3D.new()
	_cloth.name = "Cloth"
	_cloth.mesh = cloth_mesh()
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	skin.roughness = 1.0
	_cloth.material_override = skin
	_cloth.position = Vector3(0.0, POLE_M - 0.12, 0.0)
	_pole.add_child(_cloth)
	_build_plaque()
	_show(0.0)


func _build_plaque() -> void:
	_plaque = Node3D.new()
	_plaque.name = "Plaque"
	_plaque.position = PLAQUE_AT
	_plaque.rotation_degrees.x = -42.0
	add_child(_plaque)
	OwnMoonModel._box(_plaque, Vector3.ZERO, PLAQUE_SIZE, OwnMoonModel.BRASS)
	OwnMoonModel._box(_plaque, Vector3(0.0, 0.0, 0.03), PLAQUE_SIZE - Vector3(0.14, 0.14, 0.02), OwnMoonModel.CREAM)
	_paint = Label3D.new()
	_paint.name = "Paint"
	_paint.font = ScopeTheme.display_font()
	_paint.font_size = 96
	_paint.outline_size = 0
	_paint.pixel_size = 0.0062
	_paint.modulate = ScopeTheme.CARD_INK
	_paint.position.z = 0.085
	_paint.double_sided = false
	_plaque.add_child(_paint)


## How wide the cloth is with its rim, and how tall, m.
static func cloth_size() -> Vector2:
	return Vector2(EMBLEM[0].length() + RIM * 2, EMBLEM.size() + RIM * 2) * PIXEL_M


## The cloth hanging from its rod: x 0 at the pole, y 0 at the rod, a little out of flat.
static func cloth_mesh() -> ArrayMesh:
	var wide: int = EMBLEM[0].length() + RIM * 2
	var tall: int = EMBLEM.size() + RIM * 2
	var bend: Callable = func(x: int, y: int) -> Vector3:
		var share := Vector2(float(x) / wide, float(y) / tall)
		return Vector3(x * PIXEL_M, -y * PIXEL_M, 0.13 * sin(share.x * 7.0 + share.y * 1.4) * (0.25 + 0.75 * share.y))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for y: int in tall:
		for x: int in wide:
			var inner := Vector2i(x - RIM, y - RIM)
			var on: bool = inner.x >= 0 and inner.y >= 0 and inner.y < EMBLEM.size() and inner.x < EMBLEM[0].length() and EMBLEM[inner.y][inner.x] == "#"
			surface.set_color(INK if on else (EDGE if y == 0 or y == tall - 1 else CLOTH))
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				surface.add_vertex(bend.call(x + corner.x, y + corner.y))
	surface.generate_normals()
	return surface.commit()


## Nothing planted yet, or planted on `day`. `now` shows it without the raising.
func refresh(day: int, now: bool) -> void:
	_paint.text = OwnMoon.line("plaque_paint") % SP811.integer(day)
	if day <= 0:
		_raised_s = -1.0
	elif now or GameSettings.reduced_effects():
		_raised_s = RAISE_S
	elif _raised_s < 0.0:
		_raised_s = 0.0
	_show(clampf(_raised_s / RAISE_S, 0.0, 1.0))


func is_up() -> bool:
	return _raised_s >= RAISE_S


func _process(delta: float) -> void:
	if _raised_s < 0.0 or _raised_s >= RAISE_S:
		return
	_raised_s = minf(_raised_s + delta, RAISE_S)
	_show(_raised_s / RAISE_S)


func _show(share: float) -> void:
	_lying.visible = _raised_s < 0.0
	_pole.visible = _raised_s >= 0.0
	_plaque.visible = is_up()
	_pole.position.y = -POLE_M * (1.0 - ease(clampf(share / POLE_BY, 0.0, 1.0), 0.4))
	var out: float = clampf((share - CLOTH_FROM) / (1.0 - CLOTH_FROM), 0.0, 1.0)
	_cloth.scale.x = lerpf(0.05, 1.0, ease(out, 0.35))
	_cloth.rotation.y = SWAY_RAD * sin(out * 14.0) * (1.0 - out)
