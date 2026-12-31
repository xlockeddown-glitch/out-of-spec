extends Node3D
## The ship's northwest corner is reserved in every farm. All work uses Nana's existing prompt.
const PARK := SecondCase.LANDING + Vector2(-4.58, -3.0)
const FRONT := Vector3(90, 0, 0)
var _card: Node3D
var _frame: Node3D
var _dial: Node3D
var _chalk: Node3D

func _ready() -> void:
	name = "NanaRover"
	var car := QuillShip._piece(self, "Parked", PARK, QuillShip.FACE_VIEW_DEG)
	CuteLook.add_blob_shadow(car, Vector2(1.12, 0.75))
	RoundKit.node(car, "Body", "nana_rover", _draw_car)
	_chalk = QuillShip._block(car, Vector3(0.05, 0.12, 0.02), Vector3(0.59, 0.16, -0.712), Color.WHITE)
	var face := Vector3(-0.48, 1.34, -0.42)
	QuillShip._round(car, 0.31, 0.13, face, QuillShip.COAT, FRONT)
	QuillShip._round(car, 0.26, 0.15, face, QuillShip.PAPER, FRONT)
	_dial = QuillShip._round(car, 0.23, 0.17, face, SomewhereWorld.TEAL, FRONT)
	QuillShip._block(car, Vector3(0.04, 0.22, 0.04), face + Vector3(-0.06, 0.06, -0.1), QuillShip.DARK, Vector3(0, 0, 45))
	for i: int in 9:
		var angle := PI * i / 8
		var tick := Vector3(0.21 * cos(angle), 0.21 * sin(angle), -0.096)
		QuillShip._block(car, Vector3(0.04, 0.015, 0.01), face + tick, QuillShip.COAT, Vector3(0, 0, rad_to_deg(angle)))
	MaybeYardProps.words(_dial, SP811.number(SpeedingQuest.length_m(), 1) + " m", Vector3(0, -0.09, 0.09),
		QuillShip.PAPER, 0.0015, Vector3(90, 180, 0))
	_card = QuillShip._block(car, Vector3(0.62, 0.46, 0.05), Vector3(0.15, 1.34, -0.48), QuillShip.PAPER)
	var t := SpeedingQuest.tape()
	var speeds := SP811.integer(t.dial_kmh) + " km/h\nis really\n" + SP811.number(SpeedingQuest.speed(), 0) + " km/h"
	MaybeYardProps.words(_card, speeds, Vector3(0, 0, -0.03), QuillShip.COAT, 0.0017, Vector3(0, 180, 0))
	var wall := QuillShip._piece(self, "ShipWall", SecondCase.LANDING, QuillShip.FACE_VIEW_DEG)
	_frame = QuillShip._block(wall, Vector3(0.94, 1.12, 0.14), Vector3(0.98, 2.53, -1.31), NanaWorld.WOOD, Vector3(24, -24, 0))
	_frame.scale = Vector3.ONE * 0.76
	QuillShip._block(_frame, Vector3(0.75, 0.93, 0.06), Vector3(0, 0, -0.08), QuillShip.PAPER)
	for i: int in 4:
		QuillShip._block(_frame, Vector3(0.52, 0.04, 0.02), Vector3(0, 0.3 - i * 0.13, -0.12), QuillShip.GLASS)
	QuillShip._round(_frame, 0.14, 0.04, Vector3(-0.16, -0.24, -0.13), NanaWorld.WOOL, FRONT)
	GameState.side_changed.connect(_refresh)
	GameState.farm_loaded.connect(_refresh)
	_refresh()

## A rounded tub with a woolly seat and fat tires, soft like the ship beside it.
static func _draw_car(k: RoundKit) -> void:
	k.box(Vector3(1.9, 0.42, 1.0), NanaWorld.WOOL_GOLD, Vector3(0, 0.58, 0), Vector3.ZERO, 0.24, 0.1)
	k.box(Vector3(1.97, 0.1, 1.07), QuillShip.PAPER, Vector3(0, 0.71, 0), Vector3.ZERO, 0.26, 0.04)
	k.box(Vector3(0.62, 0.4, 0.92), NanaWorld.WOOL_GOLD, Vector3(-0.6, 0.86, 0), Vector3.ZERO, 0.2, 0.14)
	k.box(Vector3(0.52, 0.22, 0.84), NanaWorld.WOOL, Vector3(0.48, 0.84, 0), Vector3.ZERO, 0.16, 0.09)
	k.box(Vector3(0.26, 0.72, 0.84), NanaWorld.WOOL, Vector3(0.74, 1.1, 0), Vector3(0, 0, -12), 0.12, 0.1)
	for i: int in 3:
		k.ball(Vector3.ONE * 0.36, NanaWorld.WOOL_GREEN, Vector3(0.38, 1.06, (i - 1) * 0.27))
	for z: float in [-0.55, 0.55]:
		k.ball(Vector3(0.14, 0.24, 0.24), QuillShip.PAPER, Vector3(-0.91, 0.86, z * 0.55))
		for x: float in [-0.59, 0.59]:
			var at := Vector3(x, 0.38, z)
			k.can(0.38, 0.38, 0.32, QuillShip.DARK, at - Vector3(0, 0, 0.16), FRONT, 24, 0.09)
			k.can(0.22, 0.22, 0.35, QuillShip.STEEL, at - Vector3(0, 0, 0.175), FRONT, 18, 0.03)
			k.can(0.12, 0.12, 0.39, QuillShip.BRASS, at - Vector3(0, 0, 0.195), FRONT, 14, 0.03)


func _refresh() -> void:
	var row: Dictionary = GameState.side_state[SpeedingQuest.ID]
	_chalk.visible = row.stage in ["rolled", "turn", "speed", "cleared"]
	_card.visible = row.pick == "card"
	_frame.visible = row.pick == "frame"
	_dial.visible = row.pick == "dial"
