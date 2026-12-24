class_name WaterEdges
extends RefCounted
## Low broken sandstone. All measurements are in farm coordinates.
const SIDES: int = 9
const TOE := Color("#543841")
const IRON := Color("#a3604a")
const DUST := Color("#f2c68f")
const FROST := Color("#dcecf8")
const CAP := Color("#fffafa")
const ICE := Color("#7fa9cf")

var tool := SurfaceTool.new()
var first: int = 0
var iron := IRON
var dust := DUST
var tallest: float = 0.265
## The drawn bank's height at a point, if there is one here. Small stones sit on it, or the
## sand would cover them.
var bank := Callable()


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
	var high := minf(tallest, width * 0.74)
	var dry := dust.lerp(iron, 0.36 * wind(at * 2.5))
	var base := maxf(CuteNearLook._ground_m(at) + 0.07, sheet - 0.04)
	var lean := Vector2.from_angle(turn) * width * 0.19
	if bank.is_valid():
		var sand: float = bank.call(at + lean)
		base = maxf(base, sand - 0.01)
	for ring: int in 3:
		for i: int in SIDES:
			var angle := TAU * i / SIDES
			var radial := Vector2.from_angle(angle) * Vector2(width, length)
			var chip := 0.73 if i == 2 else 0.94 + 0.06 * sin(angle * 3.0 + turn)
			var reach: float = [1.0, 0.95, 0.66][ring]
			var p := at + radial.rotated(turn) * chip * reach + lean * (0.4 * ring)
			var soil := CuteNearLook._ground_m(p)
			var y := soil - 0.15
			var tint := TOE
			if ring > 0:
				var shoulder := 0.34 if ring == 1 else 0.83
				y = lerpf(base, soil + 0.065, 0.38) + high * (shoulder + 0.09 * cos(angle + turn))
				# A rusty flank under a bleached top, like the arch, so it stands out from the sand.
				tint = TOE.lerp(iron if ring == 1 else dry, smoothstep(sheet - 0.02, sheet + 0.07, y))
			tool.set_color(tint)
			tool.add_vertex(Vector3(p.x, y, p.y))
			var a := first + ring * SIDES + i
			var b := first + ring * SIDES + (i + 1) % SIDES
			for index: int in ([a, b, first + 3 * SIDES] if ring == 2 else [a, b, a + SIDES, b, b + SIDES, a + SIDES]):
				tool.add_index(index)
	tool.set_color(dry)
	tool.add_vertex(Vector3(at.x + lean.x, base + high, at.y + lean.y))
	first += 3 * SIDES + 1


## A low heap of blown frost: a lobed outline, blue where its edge lifts, and highest toward the lee side.
## `tall` gives its height over the ground at a place. `half` is across and along.
## Where `room` cuts it short, the whole slope moves in, so it still runs out thin and never stands as a wall.
func drift(at: Vector2, half: Vector2, turn: float, tall: Callable, room: Rect2) -> void:
	const AROUND: int = 20
	const REACH: Array[float] = [0.7, 0.92, 1.0]
	const RISE: Array[float] = [0.84, 0.45, 0.0]
	var lee := Vector2(0.16, -0.2) * half.x
	for ring: int in REACH.size():
		for i: int in AROUND:
			var way := Vector2.from_angle(TAU * i / AROUND)
			var lobe := 0.64 + 0.52 * wind(at + way * 1.6)
			var toe := at + (way * half * lobe).rotated(turn)
			var inside := room.grow(-0.35 * wind(toe * 2.3))
			toe = toe.clamp(inside.position, inside.end)
			var p := (at + lee).lerp(toe, REACH[ring])
			var grain := wind(p * 3.1)
			var high: float = -0.03 if ring == REACH.size() - 1 else float(tall.call(p)) * RISE[ring] * (0.82 + 0.18 * grain)
			tool.set_color([FROST.lerp(CAP, grain * 0.7), ICE.lerp(FROST, 0.3 + 0.4 * grain), ICE.darkened(0.2)][ring])
			tool.add_vertex(Vector3(p.x, CuteNearLook._ground_m(p) + high, p.y))
			var a := first + ring * AROUND + i
			var b := first + ring * AROUND + (i + 1) % AROUND
			for index: int in ([a, b, first + REACH.size() * AROUND] if ring == 0 else [a - AROUND, a, b - AROUND, b - AROUND, a, b]):
				tool.add_index(index)
	at += lee
	tool.set_color(CAP)
	tool.add_vertex(Vector3(at.x, CuteNearLook._ground_m(at) + float(tall.call(at)), at.y))
	first += REACH.size() * AROUND + 1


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
