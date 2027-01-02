class_name FarBenchProps
extends MeshInstance3D
## A shelf on the existing board cap, or a glazed porch against the hut gable.
## Each finished piece is one matte mesh, with no new click or collision shape.

const P := preload("res://scripts/world/tryout_corner_props.gd")

const LABEL_LIFT_M := 1.5

var quest: String
## The board's floating name, which moves up to make room for what stands on the board.
var label: Node3D
var _label_y := 0.0


static func shelf(hub: Node3D, at: Vector3, job: FarBenchQuest, name_label: Node3D) -> void:
	var timers := job.id == DeimosEggQuest.ID
	var piece := FarBenchProps.new()
	piece.name = "MailTimers" if timers else "ParcelTray"
	piece.quest = job.id
	piece.mesh = RoundKit.made(job.id, _egg if timers else _tray)
	piece.position = at + Vector3(0, 2.67, -0.28)  # Set back, so the first line on the board stays in view.
	piece.scale = Vector3.ONE * 1.3
	piece.label = name_label
	piece._label_y = name_label.position.y
	hub.add_child(piece)


static func porch(hut: Node3D) -> void:
	var piece := FarBenchProps.new()
	piece.name = "DunnPorch"
	piece.quest = PolarBalloonQuest.ID
	piece.mesh = RoundKit.made(piece.quest, _porch)
	piece.position = Vector3(1.92, 0.0, -0.9)
	piece.rotation_degrees.y = 42
	hut.add_child(piece)


func _ready() -> void:
	GameState.side_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var stage := SideCase.stage_of(GameState, quest)
	visible = stage == "photo" if quest == PolarBalloonQuest.ID else stage != ""
	if label != null:
		label.position.y = _label_y + (LABEL_LIFT_M if visible else 0.0)


static func _egg(k: RoundKit) -> void:
	k.box(Vector3(1.9, 0.1, 0.6), P.WOOD_LIT)
	# The glass: two bulbs that meet in a narrow neck, sand in the lower one.
	for y: float in [0.05, 0.66]:
		k.can(0.25, 0.25, 0.07, P.TEAL, Vector3(-0.58, y, 0), Vector3.ZERO, 18)
	for i: int in 3:
		var off := Vector3(0.2, 0, 0).rotated(Vector3.UP, TAU * i / 3 + 0.5)
		k.can(0.022, 0.022, 0.58, P.GOLD, Vector3(-0.58, 0.1, 0) + off)
	var glass: Array[Vector2] = [Vector2(0.1, 0), Vector2(0.16, 0.06), Vector2(0.165, 0.15), Vector2(0.1, 0.23), Vector2(0.03, 0.28),
		Vector2(0.1, 0.33), Vector2(0.165, 0.41), Vector2(0.16, 0.5), Vector2(0.1, 0.56)]
	k.lathe(glass, [P.GOLD, P.GOLD, P.GOLD, P.CREAM, P.CREAM, P.GOLD, P.CREAM, P.CREAM], Vector3(-0.58, 0.11, 0))
	# Her egg, in its cup.
	k.lathe([Vector2(0.13, 0), Vector2(0.12, 0.03), Vector2(0.045, 0.07), Vector2(0.05, 0.1), Vector2(0.14, 0.18), Vector2(0.145, 0.24)], [P.TEAL],
		Vector3(-0.02, 0.05, 0.02))
	k.ball(Vector3(0.25, 0.34, 0.25), P.CREAM, Vector3(-0.02, 0.34, 0.02))
	# The wind-up timer: a round face, two feet, two bells and its hammer.
	var at := Vector3(0.57, 0.36, 0)
	for side: int in [-1, 1]:
		k.rod(at + Vector3(side * 0.13, -0.2, 0), at + Vector3(side * 0.2, -0.31, 0.04), 0.04, P.WOOD_DARK)
		k.ball(Vector3(0.23, 0.17, 0.2), P.GOLD, at + Vector3(side * 0.18, 0.29, 0), Vector3(0, 0, side * -32))
	k.ball(Vector3(0.62, 0.62, 0.42), P.CORAL, at, Vector3.ZERO, 18)
	k.rod(at + Vector3(0, 0.28, 0), at + Vector3(0, 0.38, 0), 0.028, P.WOOD_DARK)
	k.can(0.23, 0.22, 0.05, P.PAPER, at + Vector3(0, 0, 0.17), Vector3(90, 0, 0), 20)
	for i: int in 4:
		var tick := Vector3(0, 0.17, 0).rotated(Vector3.BACK, TAU * i / 4)
		k.ball(Vector3(0.035, 0.035, 0.02), P.INK, at + tick + Vector3(0, 0, 0.225))
	k.rod(at + Vector3(0, 0, 0.235), at + Vector3(0.08, 0.1, 0.235), 0.02, P.INK)
	k.ball(Vector3(0.06, 0.06, 0.04), P.GOLD, at + Vector3(0, 0, 0.24))


static func _tray(k: RoundKit) -> void:
	k.box(Vector3(2.1, 0.12, 0.62), P.WOOD_LIT)
	for side: int in [-1, 1]:
		k.can(0.075, 0.065, 0.4, P.WOOD_DARK, Vector3(side * 0.95, 0.04, 0))
		k.ball(Vector3(0.17, 0.15, 0.17), P.GOLD, Vector3(side * 0.95, 0.46, 0))
		var wire: Array[Vector3] = []
		for i: int in 49:
			wire.append(Vector3(side * (0.43 + 0.0105 * i), 0.24 + 0.095 * cos(i * PI / 4), 0.095 * sin(i * PI / 4)))
		k.tube(wire, 0.022, P.STEEL.lightened(0.25))
	k.box(Vector3(0.9, 0.11, 0.6), P.TEAL, Vector3.UP * 0.2, Vector3.ZERO, 0.12, 0.05)
	k.box(Vector3(0.66, 0.4, 0.5), P.CORAL, Vector3.UP * 0.45, Vector3.ZERO, 0.11, 0.07)
	k.box(Vector3(0.11, 0.43, 0.53), P.CREAM, Vector3.UP * 0.45, Vector3.ZERO, 0.03, 0.03)
	k.box(Vector3(0.69, 0.43, 0.1), P.CREAM, Vector3.UP * 0.45, Vector3.ZERO, 0.03, 0.03)
	for side: int in [-1, 1]:
		k.ring(0.095, 0.034, P.GOLD, Vector3(side * 0.12, 0.74, 0), Vector3(90, 0, side * 24), 14, RoundKit.MATTE, 0.7)
	k.ball(Vector3(0.11, 0.1, 0.11), P.GOLD, Vector3(0, 0.7, 0))


## A glazed lean-to with a snowy roof: Lowell's picture on the wall and the balloon in its hoop.
static func _porch(k: RoundKit) -> void:
	k.box(Vector3(1.5, 0.12, 0.72), P.WOOD_LIT, Vector3(0, 0.06, 0), Vector3.ZERO, 0.08, 0.04)
	for i: int in 7:
		k.can(0.095, 0.095, 0.94, P.TEAL if i % 2 else P.TEAL.lightened(0.12), Vector3(-0.57 + i * 0.19, 0.1, -0.26))
	for side: int in [-1, 1]:
		k.can(0.07, 0.06, 1.0, P.WOOD_LIT, Vector3(side * 0.68, 0.08, -0.16))
		k.ball(Vector3(0.3, 0.17, 0.26), Color.WHITE, Vector3(side * 0.72, 0.06, 0.36))
	# The roof stops short of the front, so the wall and the balloon are seen from above.
	for i: int in 8:
		var x := -0.7 + i * 0.2
		k.rod(Vector3(x, 1.2, -0.46), Vector3(x, 1.08, -0.1), 0.105, P.WOOD if i % 2 else P.WOOD_LIT)
	for lump: Vector4 in [Vector4(-0.52, 1.24, -0.34, 0.5), Vector4(-0.14, 1.26, -0.36, 0.56), Vector4(0.22, 1.25, -0.36, 0.44), Vector4(0.62, 1.23, -0.36, 0.34)]:
		k.ball(Vector3(lump.w, 0.2, 0.34), Color.WHITE, Vector3(lump.x, lump.y, lump.z))
	k.box(Vector3(0.34, 0.05, 0.27), P.CORAL, Vector3(-0.3, 1.25, -0.13), Vector3(18, 0, 0), 0.05, 0.02)
	for i: int in 3:
		k.ball(Vector3(0.035, 0.03, 0.07), P.CREAM, Vector3(-0.4 + i * 0.1, 1.235, -0.02))
	# The picture: a hut in the snow under a birthday balloon.
	k.box(Vector3(0.5, 0.05, 0.54), P.GOLD, Vector3(-0.27, 0.72, -0.14), Vector3(90, 0, 3), 0.06, 0.02)
	k.box(Vector3(0.39, 0.05, 0.43), P.PAPER, Vector3(-0.27, 0.72, -0.12), Vector3(90, 0, 3), 0.04, 0.02)
	k.ball(Vector3(0.33, 0.14, 0.04), P.STEEL.lightened(0.4), Vector3(-0.27, 0.58, -0.09))
	k.ball(Vector3(0.18, 0.2, 0.05), P.CORAL, Vector3(-0.24, 0.79, -0.085))
	# The balloon just fits its hoop.
	var at := Vector3(0.36, 0.84, 0.2)
	k.ring(0.315, 0.035, P.GOLD, at, Vector3(90, 0, 0), 26)
	for side: int in [-1, 1]:
		k.rod(Vector3(at.x + side * 0.34, 0.1, 0.2), Vector3(at.x + side * 0.32, 0.8, 0.2), 0.028, P.WOOD_DARK)
	k.ball(Vector3(0.57, 0.6, 0.5), P.CORAL, at, Vector3.ZERO, 20)
	k.ball(Vector3(0.1, 0.16, 0.07), P.PAPER, at + Vector3(-0.14, 0.18, 0.16), Vector3(-40, -35, -35))
	k.can(0.05, 0.015, 0.06, P.CORAL, at + Vector3(0, -0.35, 0))
	k.tube(RoundKit.curve([at + Vector3(0, -0.34, 0), at + Vector3(0.05, -0.41, 0.03), at + Vector3(-0.02, -0.47, 0.05)]), 0.012, P.CREAM)
