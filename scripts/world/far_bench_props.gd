class_name FarBenchProps
extends MeshInstance3D
## A shelf on the existing board cap, or a glazed porch against the hut gable.
## Each finished piece is one matte mesh, with no new click or collision shape.

const P := preload("res://scripts/world/tryout_corner_props.gd")


var quest: String


static func shelf(hub: Node3D, at: Vector3, job: FarBenchQuest) -> void:
	var timers := job.id == DeimosEggQuest.ID
	var piece := FarBenchProps.new()
	piece.name = "MailTimers" if timers else "ParcelTray"
	piece.quest = job.id
	piece.mesh = RoundKit.made(job.id, _egg if timers else _tray)
	piece.position = at + Vector3.UP * 2.67
	hub.add_child(piece)


static func porch(hut: Node3D) -> void:
	var piece := FarBenchProps.new()
	piece.name = "DunnPorch"
	piece.quest = PolarBalloonQuest.ID
	piece.mesh = RoundKit.made(piece.quest, _porch)
	piece.position = Vector3(1.78, 0.0, -1.02)
	piece.rotation_degrees.y = 34
	hut.add_child(piece)


func _ready() -> void:
	GameState.side_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var stage := SideCase.stage_of(GameState, quest)
	visible = stage == "photo" if quest == PolarBalloonQuest.ID else stage != ""


static func _egg(k: RoundKit) -> void:
	k.box(Vector3(1.64, 0.1, 0.56), P.WOOD_LIT)
	for y: float in [0.05, 0.62]:
		k.can(0.24, 0.24, 0.07, P.TEAL, Vector3(-0.39, y, 0))
	for side: int in [-1, 1]:
		k.can(0.02, 0.02, 0.54, P.GOLD, Vector3(-0.39 + side * 0.2, 0.1, 0))
	k.can(0.17, 0.04, 0.25, P.CREAM, Vector3(-0.39, 0.11, 0))
	k.can(0.04, 0.17, 0.27, P.GOLD, Vector3(-0.39, 0.35, 0))
	k.ball(Vector3(0.6, 0.56, 0.44), P.CORAL, Vector3(0.36, 0.31, 0))
	k.can(0.22, 0.21, 0.05, P.CREAM, Vector3(0.36, 0.32, 0.16), Vector3(90, 0, 0))
	k.rod(Vector3(0.36, 0.32, 0.22), Vector3(0.45, 0.44, 0.22), 0.024, P.INK)
	k.ball(Vector3(0.22, 0.12, 0.11), P.GOLD, Vector3(0.36, 0.61, 0))


static func _tray(k: RoundKit) -> void:
	k.box(Vector3(2.1, 0.12, 0.61), P.WOOD_LIT)
	for side: int in [-1, 1]:
		k.can(0.08, 0.06, 0.42, P.WOOD_DARK, Vector3(side * 0.94, 0.04, 0))
		var wire: Array[Vector3] = []
		for i: int in 41:
			wire.append(Vector3(side * (0.42 + 0.013 * i), 0.22 + 0.08 * cos(i * PI / 4), 0.08 * sin(i * PI / 4)))
		k.tube(wire, 0.019, P.STEEL)
	k.box(Vector3(0.89, 0.13, 0.64), P.TEAL, Vector3.UP * 0.2)
	k.box(Vector3(0.66, 0.36, 0.52), P.CORAL, Vector3.UP * 0.44)
	k.box(Vector3(0.12, 0.39, 0.56), P.CREAM, Vector3.UP * 0.44)
	k.box(Vector3(0.17, 0.12, 0.05), P.GOLD, Vector3(0, 0.44, 0.29))


static func _porch(k: RoundKit) -> void:
	k.box(Vector3(1.34, 1.1, 0.55), P.WOOD_DARK, Vector3.UP * 0.55)
	k.box(Vector3(1.23, 0.94, 0.08), P.TEAL_DARK, Vector3(0, 0.57, 0.26))
	k.box(Vector3(1.5, 0.17, 0.73), Color.WHITE, Vector3.UP * 1.12)
	k.box(Vector3(0.44, 0.55, 0.07), P.CREAM, Vector3(-0.33, 0.61, 0.31), Vector3(0, 0, 6))
	k.box(Vector3(0.36, 0.4, 0.06), P.TEAL, Vector3(-0.33, 0.64, 0.34), Vector3(0, 0, 6))
	for at: Vector3 in [Vector3(-0.33, 0.67, 0.38), Vector3(0.26, 0.63, 0.36)]:
		var r := 0.1 if at.x < 0 else 0.26
		k.ring(r * 1.06, r * 0.1, P.GOLD, at, Vector3(90, 0, 0))
		k.rod(at, at + Vector3.DOWN * r * 1.7, 0.01, P.CREAM)
		k.ball(Vector3(2, 2, 1.5) * r, P.CORAL, at)
		k.ball(Vector3(0.24, 0.37, 0.18) * r, P.CREAM, at + Vector3(-0.4, 0.45, 0.6) * r)
