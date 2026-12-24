class_name WaterEdges
extends RefCounted
## Low broken sandstone. All measurements are in farm coordinates.
const SIDES: int = 9
const TOE := Color("#543841")
const IRON := Color("#985849")
const DUST := Color("#e4ab72")

var tool := SurfaceTool.new()
var first: int = 0


func _init() -> void:
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)


## Sample the same continuous field across the pond wrap and river tile edges.
static func wind(at: Vector2) -> float:
	var p := at.floor()
	var t := at - p
	t = t * t * (Vector2.ONE * 3.0 - 2.0 * t)
	var a := Vector2i(p)
	var b := a + Vector2i.DOWN
	var near := lerpf(hash(a) & 255, hash(a + Vector2i.RIGHT) & 255, t.x)
	var far := lerpf(hash(b) & 255, hash(b + Vector2i.RIGHT) & 255, t.x)
	return clampf((lerpf(near, far, t.y) - 40.0) / 175.0, 0.0, 1.0)


## Vary the lean independently of the slope. The back cuts in just below the crown.
func _stone(at: Vector2, width: float, turn: float, sheet: float) -> void:
	var length := width * (0.66 + 0.23 * wind(at * 4.0))
	var high := minf(0.245, width * 0.74)
	var dry := DUST.lerp(IRON, 0.48 * wind(at * 2.5))
	var base := maxf(CuteNearLook._ground_m(at) + 0.07, sheet - 0.04)
	var lean := Vector2.from_angle(turn) * width * 0.19
	for ring: int in 3:
		for i: int in SIDES:
			var angle := TAU * i / SIDES
			var radial := Vector2.from_angle(angle) * Vector2(width, length)
			var chip := 0.73 if i == 2 else 0.94 + 0.06 * sin(angle * 3.0 + turn)
			var reach: float = [1.0, 0.95, 0.66][ring]
			var p := at + radial.rotated(turn) * chip * reach + lean * (0.4 * ring)
			var soil := CuteNearLook._ground_m(p)
			var y := soil - 0.095
			var tint := TOE
			if ring > 0:
				var shoulder := 0.34 if ring == 1 else 0.83
				y = lerpf(base, soil + 0.065, 0.38) + high * (shoulder + 0.09 * cos(angle + turn))
				tint = TOE.lerp(dry, shoulder * smoothstep(sheet - 0.08, sheet + 0.09, y))
			tool.set_color(tint)
			tool.add_vertex(Vector3(p.x, y, p.y))
			var a := first + ring * SIDES + i
			var b := first + ring * SIDES + (i + 1) % SIDES
			for index: int in ([a, b, first + 3 * SIDES] if ring == 2 else [a, b, a + SIDES, b, b + SIDES, a + SIDES]):
				tool.add_index(index)
	tool.set_color(dry)
	tool.add_vertex(Vector3(at.x + lean.x, base + high, at.y + lean.y))
	first += 3 * SIDES + 1


## A pair leaning together, a broken flank and loose chips farther up the bank.
func group(at: Vector2, out: Vector2, size: float, sheet: float, which: int) -> void:
	var along := out.orthogonal() * (1.0 if which % 2 or which == 2 else -1.0)
	var turn := along.angle() + 0.45 * sin(3.7 * which)
	_stone(at, size, turn, sheet)
	_stone(at + size * (along * 1.19 + out * 0.41), size * 0.65, turn + 0.6, sheet)
	_stone(at + size * (out - along * 0.47), size * 0.52, turn - 0.8, sheet)
	_stone(at + size * (out * 1.8 + along * 1.43), 0.13, turn + 1.2, sheet)
	if which % 3:
		_stone(at + size * (out * 1.4 - along * 1.88), 0.15, turn, sheet)
		_stone(at + size * (out * 1.82 - along * 2.34), 0.10, turn + 2.1, sheet)


func mesh() -> ArrayMesh:
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.roughness = 1.0
	tool.generate_normals()
	tool.set_material(look)
	return tool.commit()
