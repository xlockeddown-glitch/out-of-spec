class_name TankSeats
extends Node3D
## The sixteen seats in the circus tank and the guests on them (slice 1035): four benches with a way
## through the middle, and before each one stands, its mark on the floor.

const AT: Array[Vector3] = [Vector3(-1.9, 0, 4.9), Vector3(1.9, 0, 4.9), Vector3(-1.9, 0, 6.3), Vector3(1.9, 0, 6.3)]
const TOP_M: float = 0.46
const SIZE := Vector3(2.66, TOP_M * 2.0, 0.5)
const SEAT_M: float = 0.665
## Smaller than in the dome, so that four fit on a bench.
const GUEST := Vector3(0.51, 0.74, 0.7)
## Everybody in the tank looks up at the trapeze.
const LOOK_UP: float = 0.34
## How often somebody's hands are heard.
const HANDS_S: float = 0.13

var people: Array[NpcFigure] = []
var _benches: Array[Node3D] = []
var _marks: Array[Node3D] = []
var _solids: Array[CollisionShape3D] = []
var _clap_s: float = 0.0
var _time: float = 0.0
var _heard_s: float = 0.0


func build(room: CircusTankRoom) -> void:
	name = "Seats"
	room.add_child(self)
	for bench: int in AT.size():
		_benches.append(RoundKit.node(self, "Bench%d" % bench, "circus_bench_%d" % (bench % 2), _draw_bench.bind([CatchStage.RED, CatchStage.TEAL][bench % 2]), AT[bench]))
		_marks.append(RoundKit.node(self, "Mark%d" % bench, "circus_mark", _draw_mark, AT[bench]))
		_solids.append(room.hidden_solid(SIZE, AT[bench] + Vector3.UP * SIZE.y * 0.5))
		_benches[bench].visible = false
		_marks[bench].visible = false


func has(bench: int) -> bool:
	return _benches[bench].visible


func put(bench: int, here: bool, mark: bool) -> void:
	_benches[bench].visible = here
	_marks[bench].visible = mark and not here
	_solids[bench].disabled = not here


func seated() -> bool:
	return not people.is_empty() and people[0].visible


## Lets the guests in, or out again.
func seat(on: bool) -> void:
	if on and people.is_empty():
		_invite()
	for person: NpcFigure in people:
		person.visible = on


func _invite() -> void:
	for i: int in OpeningNightQuest.GUESTS:
		var who: String = NpcFigure.IDS[i % NpcFigure.IDS.size()]
		if i == OpeningNightQuest.GUESTS - 1 and OpeningNightQuest.aggie_is_here():
			who = "aggie"
		var person := NpcFigure.make(who, true)
		person.name = "Guest%d" % i
		add_child(person)
		people.append(person)
		for tag: Node in person.find_children("*", "Label3D", false, false) + person.find_children("*", "Sprite3D", false, false):
			(tag as Node3D).visible = false
		for prop: String in ["Ledger", "BadgeTin", "Mug"]:
			var held := person.find_child(prop, true, false) as MeshInstance3D
			if held != null:
				held.hide()
		person.scale = GUEST
		person.position = AT[i / OpeningNightQuest.A_BENCH] + Vector3((i % OpeningNightQuest.A_BENCH - 1.5) * SEAT_M, TOP_M - FigurePoses.SEAT_M * GUEST.y, 0)
		person.act(FigurePoses.SIT, true)
		person.set_process(false)


func clap(for_s: float) -> void:
	_clap_s = for_s
	_heard_s = 0.0


func claps() -> bool:
	return _clap_s > 0.0


## One frame. Says whether hands are heard in it.
func tick(delta: float) -> bool:
	if not seated():
		_clap_s = 0.0
		return false
	_time += delta
	_clap_s = maxf(_clap_s - delta, 0.0)
	_heard_s -= delta
	for i: int in people.size():
		var person: NpcFigure = people[i]
		person.advance(delta)
		person._head.rotation.x = LOOK_UP
		if _clap_s > 0.0:
			var beat: float = 0.4 if GameSettings.reduced_effects() else 0.35 + 0.28 * sin(12.0 * _time + i * 1.7)
			for side: int in 2:
				person._arms[side].rotation = Vector3(1.25, 0, -NpcFigure.SIDES[side] * beat)
	if _clap_s <= 0.0 or _heard_s > 0.0:
		return false
	_heard_s = HANDS_S
	return true


## A plank with a rounded front edge on two painted tubs' feet, and a cushion for each guest.
static func _draw_bench(kit: RoundKit, tint: Color) -> void:
	kit.box(Vector3(SIZE.x, 0.07, 0.42), CatchStage.WOOD, Vector3.UP * (TOP_M - 0.08), Vector3.ZERO, 0.03, 0.03)
	kit.rod(Vector3(-SIZE.x * 0.44, 0.17, 0), Vector3(SIZE.x * 0.44, 0.17, 0), 0.028, CatchStage.GOLD, 8)
	for x: float in [-1.0, 0.0, 1.0]:
		var at := Vector3(x * 1.08, 0, 0)
		kit.can(0.17, 0.12, TOP_M - 0.11, tint, at, Vector3.ZERO, 16)
		kit.ring(0.172, 0.022, CatchStage.GOLD, at + Vector3.UP * 0.03, Vector3.ZERO, 16)
		kit.ring(0.126, 0.018, CatchStage.GOLD, at + Vector3.UP * (TOP_M - 0.13), Vector3.ZERO, 16)
	for seat: int in OpeningNightQuest.A_BENCH:
		var soft: Color = CatchStage.CANVAS if seat % 2 == 0 else tint.lightened(0.12)
		kit.box(Vector3(0.58, 0.07, 0.37), soft, Vector3((seat - 1.5) * SEAT_M, TOP_M - 0.02, 0), Vector3.ZERO, 0.12, 0.035)


## Four painted corners and a star's worth of dots between them, just above the floor.
static func _draw_mark(kit: RoundKit) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			kit.box(Vector3(0.42, 0.012, 0.07), CatchStage.CANVAS, Vector3(x * (SIZE.x * 0.5 - 0.21), 0.012, z * 0.24), Vector3.ZERO, 0.03, 0.005)
			kit.box(Vector3(0.07, 0.012, 0.2), CatchStage.CANVAS, Vector3(x * (SIZE.x * 0.5 - 0.035), 0.012, z * 0.17), Vector3.ZERO, 0.03, 0.005)
	for seat: int in OpeningNightQuest.A_BENCH:
		kit.ring(0.13, 0.016, CatchStage.GOLD, Vector3((seat - 1.5) * SEAT_M, 0.012, 0), Vector3.ZERO, 18, RoundKit.MATTE, 0.5)
