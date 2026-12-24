class_name CampBarometer
extends RefCounted
## The camp's barometer (slice 607): a round brass one on a post, with a drum of paper it draws its own
## line on. GroundfallCamp puts it up. Its place, sizes and tints are [PLACEHOLDER].

const AT := Vector2(-89.5, -13.0)
const FOOT_M: float = 0.32
const SIZE := Vector3(0.64, 1.5, 0.64)
const BRASS := Color("#e6b34a")
const PAPER := Color("#f4ecd8")
const INK := Color("#241f26")


## The lowest and highest ground under the foot's edge, measured from its middle.
static func ground_under() -> Vector2:
	var middle: float = ClaimPatch.ground(AT).y
	var out := Vector2.ZERO
	for i: int in 16:
		var rise: float = ClaimPatch.ground(AT + Vector2.from_angle(TAU * i / 16) * FOOT_M).y - middle
		out = Vector2(minf(out.x, rise), maxf(out.y, rise))
	return out


## Its front looks along -Z, like the camp's other things.
static func dress(piece: Node3D) -> void:
	var st: SurfaceTool = UmbraCamp._begin()
	var under: Vector2 = ground_under()
	# From under the lowest ground to over the highest, so no side of the foot hangs in the air.
	UmbraCamp._tube(st, Vector3(0, under.x - 0.08, 0), Vector3(0, under.y + 0.07, 0), Vector2.ONE * FOOT_M, TunnelLook.TIMBER.darkened(0.15), 16)
	AiringCupboardProps.lump(st, Vector3(0, under.y + 0.09, 0), Vector3(0.52, 0.18, 0.52), TunnelLook.TIMBER, 0.9)
	UmbraCamp._tube(st, Vector3.ZERO, Vector3(0, 1.0, 0), Vector2.ONE * 0.06, TunnelLook.TIMBER, 10)
	# The drum lies across, under the dial, with brass ends.
	var drum: float = 0.87
	UmbraCamp._tube(st, Vector3(-0.2, drum, -0.1), Vector3(0.2, drum, -0.1), Vector2.ONE * 0.12, PAPER, 16)
	for side: float in [-1.0, 1.0]:
		UmbraCamp._tube(st, Vector3(side * 0.2, drum, -0.1), Vector3(side * 0.235, drum, -0.1), Vector2.ONE * 0.14, BRASS, 16)
	# Its line: high at noon, lower by evening.
	var last := Vector3.ZERO
	for i: int in 9:
		var turn: float = 0.55 - 0.7 * smoothstep(0.0, 8.0, i)
		var next := Vector3(0.17 - 0.0425 * i, drum + sin(turn) * 0.124, -0.1 - cos(turn) * 0.124)
		if i > 0:
			UmbraCamp._tube(st, last, next, Vector2.ONE * 0.009, INK, 4)
		last = next
	# The dial: a fat brass case, a pale face and a needle.
	var dial := Vector3(0, 1.22, 0)
	AiringCupboardProps.lump(st, dial, Vector3(0.5, 0.5, 0.3), BRASS, 0.95)
	UmbraCamp._tube(st, dial + Vector3(0, 0, -0.08), dial + Vector3(0, 0, -0.165), Vector2.ONE * 0.2, BRASS.lightened(0.15), 20)
	UmbraCamp._tube(st, dial + Vector3(0, 0, -0.1), dial + Vector3(0, 0, -0.175), Vector2.ONE * 0.165, PAPER, 20)
	UmbraCamp._tube(st, dial + Vector3(0.05, -0.06, -0.185), dial + Vector3(-0.07, 0.1, -0.185), Vector2.ONE * 0.012, INK, 6)
	AiringCupboardProps.lump(st, dial + Vector3(0, 0, -0.185), Vector3(0.05, 0.05, 0.04), BRASS, 1.0)
	AiringCupboardProps.lump(st, dial + Vector3(0, 0.27, 0), Vector3(0.12, 0.1, 0.12), BRASS, 1.0)
	UmbraCamp._finish(piece, st, "Brass")
