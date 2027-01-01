extends Node3D
## One click covers the tagged hole, the hammer plate and the flag, and one the bucket. No solid bodies.

const INK := Color8(34, 44, 92)
const RED := Color8(246, 40, 64)
const BLUE := Color8(32, 128, 207)
const GOLD := Color8(255, 181, 39)
const WOOD := Color8(163, 84, 42)
const PAPER := Color8(255, 244, 205)
var board: MeshInstance3D
var depth: Label3D
var picture := "unset"

func _ready() -> void:
	name = "IceMap"
	position = IceEchoQuest.flag()
	rotation_degrees.y = 45
	RoundKit.node(self, "Gear", "ice_echo_gear", _gear)
	board = RoundKit.node(self, "Board", "ice_echo_frame", _frame, Vector3(0.22, 1.65, -0.68), Vector3(-24, 0, 0))
	depth = MaybeYardProps.words(board, "", Vector3(0, -0.19, 0.21), BLUE, 0.014)
	depth.font = FrostlineClock.HANDWRITING
	MaybeYardProps.words(self, SP811.number(IceEchoQuest.tune().hole_m, 1) + " m",
		Vector3(1.51, 0.34, 0.68), INK, 0.0026, Vector3(-25, 0, 0))
	GameState.side_changed.connect(refresh)
	refresh()

func refresh() -> void:
	var pick: String = GameState.side_state[IceEchoQuest.ID].pick
	if pick != picture:
		picture = pick
		depth.visible = pick in ["", "ice"]
		depth.modulate = RED if pick == "" else BLUE
		depth.pixel_size = 0.009 if pick == "" else 0.014
		depth.text = IceEchoQuest.mark(pick == "")
		board.mesh = RoundKit.made("ice_map_" + pick, _draw_map.bind(pick))

static func _gear(k: RoundKit) -> void:
	# Red survey flag, brass tag, drill collar and two posts for the map.
	k.rod(Vector3(-1.55, -0.14, 0), Vector3(-1.55, 2.95, 0), 0.06, INK)
	k.ball(Vector3.ONE * 0.2, GOLD, Vector3(-1.55, 2.95, 0))
	k.box(Vector3(1.07, 0.64, 0.09), RED, Vector3(-2.07, 2.49, 0), Vector3(0, 0, 7))
	k.box(Vector3(0.13, 0.65, 0.11), PAPER, Vector3(-2.38, 2.45, 0), Vector3(0, 0, 7))
	k.can(0.38, 0.32, 0.21, INK, Vector3(1.52, -0.05, 0.36))
	k.ring(0.29, 0.06, GOLD, Vector3(1.52, 0.16, 0.36))
	k.box(Vector3(0.58, 0.29, 0.07), GOLD, Vector3(1.51, 0.32, 0.63), Vector3(-25, 0, 0))
	for x: float in [-0.8, 1.24]:
		k.box(Vector3(0.22, 1.8, 0.24), WOOD, Vector3(x, 0.76, -0.84))
	_tools(k)

## Pim's blue bucket stands upside down on the second spot.
static func bucket() -> Node3D:
	var spot := Node3D.new()
	spot.name = "IceBucket"
	spot.position = IceEchoQuest.bucket()
	spot.rotation_degrees.y = 45
	RoundKit.node(spot, "Gear", "ice_echo_bucket", func(k: RoundKit) -> void:
		k.can(0.52, 0.38, 0.86, BLUE, Vector3(-0.1, 0.33, -0.55))
		k.ring(0.52, 0.06, GOLD, Vector3(-0.1, 0.0, -0.55))
		k.ring(0.39, 0.05, GOLD, Vector3(-0.1, 0.76, -0.55))
		_tools(k))
	return spot

## Hammer on the plate, with a cable leading to the pickup.
static func _tools(k: RoundKit) -> void:
	k.can(0.57, 0.54, 0.25, INK, Vector3(-1, -0.08, 0.53))
	k.can(0.49, 0.49, 0.06, MoonLook.CREAM, Vector3(-1, 0.17, 0.53))
	k.rod(Vector3(-1.23, 0.36, 0.45), Vector3(-0.27, 0.27, 0.86), 0.07, GOLD)
	k.box(Vector3(0.3, 0.31, 0.58), BLUE, Vector3(-1.21, 0.39, 0.45), Vector3(0, -24, 0))
	k.rod(Vector3(-0.53, 0.1, 0.43), Vector3(0.48, 0.14, 0.43), 0.03, INK)
	k.can(0.27, 0.19, 0.39, RED, Vector3(0.48, -0.04, 0.43))
	k.ring(0.14, 0.04, GOLD, Vector3(0.48, 0.34, 0.43))

static func _frame(k: RoundKit) -> void:
	k.box(Vector3(3, 2.14, 0.26), WOOD, Vector3.ZERO, Vector3.ZERO, 0.1)
	k.box(Vector3(2.72, 1.86, 0.05), PAPER, Vector3(0, 0, 0.14))
	for x: float in [-1.24, 1.24]:
		k.ball(Vector3.ONE * 0.12, RED, Vector3(x, 0.82, 0.17))

## Short uneven strokes in the plane of the paper.
static func _stroke(k: RoundKit, color: Color, knots: Array) -> void:
	var last := Vector3.ZERO
	for i: int in range(0, knots.size(), 2):
		var at := Vector3(knots[i], knots[i + 1], 0.235 if color == RED else 0.19)
		if i > 0:
			k.rod(last, at, 0.041, color)
		k.ball(Vector3.ONE * 0.083, color, at, Vector3.ZERO, 8)
		last = at

static func _draw_map(k: RoundKit, pick: String) -> void:
	_frame(k)
	for i: int in 4:
		var y := 0.32 + i * 0.1
		_stroke(k, BLUE, [-1.2, y, -0.46, y + 0.05, 0.61, y - 0.03, 1.2, y + 0.01])
	_stroke(k, RED, [-0.65, 0.62, -0.62, 0.88, -0.27, 0.78, -0.62, 0.73])
	_stroke(k, INK, [-1.19, 0.19, -0.8, 0.24, 0.4, 0.14, 1.23, 0.2])
	if pick == "fish":
		_stroke(k, RED, [-0.97, -0.27, -0.66, 0, -0.33, 0.04, 0.44, -0.53, 0.41, 0, -0.34, -0.57, -0.68, -0.52, -0.97, -0.27])
		k.ball(Vector3.ONE * 0.14, INK, Vector3(-0.61, -0.21, 0.2))
		_stroke(k, BLUE, [-1, -0.13, -1.08, -0.08, -1.11, 0.02, -1, -0.01, -1, -0.13])
		k.box(Vector3(0.43, 0.54, 0.05), GOLD, Vector3(0.9, -0.45, 0.185))
		_stroke(k, WOOD, [0.79, -0.17, 0.81, -0.01, 1, 0, 1.02, -0.17])
		_stroke(k, RED, [0.77, -0.42, 0.89, -0.55, 1.04, -0.4])
	elif pick == "robot":
		_stroke(k, BLUE, [-0.51, 0.03, 0.41, 0, 0.45, -0.52, -0.54, -0.49, -0.51, 0.03])
		for x: float in [-0.26, 0.18]:
			k.ball(Vector3.ONE * 0.16, INK, Vector3(x, -0.17, 0.2))
		_stroke(k, RED, [-0.21, -0.28, -0.04, -0.39, 0.13, -0.27])
		_stroke(k, INK, [-0.79, -0.77, -0.35, -0.56, 0.39, -0.62, 0.81, -0.37, 0.85, -0.13])
		_stroke(k, INK, [0.66, 0.03, 0.84, -0.15, 1.04, 0.04])
		_stroke(k, RED, [1.02, -0.23, 1.19, -0.15])
	elif pick == "ice":
		_stroke(k, RED, [-0.94, 0.49, -0.97, -0.42, -1.13, -0.23])
		_stroke(k, RED, [-0.97, -0.42, -0.78, -0.22])
