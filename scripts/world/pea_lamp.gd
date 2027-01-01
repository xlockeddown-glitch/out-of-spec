extends Node3D

const Q := preload("res://scripts/quest/pea_lamp_quest.gd")
const NAVY := Color8(36, 48, 89)
const BRASS := Color8(255, 183, 68)
const GLAZE := Color8(16, 161, 164)
const PINK := Color8(255, 97, 163)
const STEM := Color8(68, 161, 44)
const PALE := Color8(190, 203, 118)
const PAPER := Color8(255, 247, 209)
const TAG := Vector3(0, 0.51, 0.70)
const TILT := Vector3(-21, 0, 0)
## The pea that grew badly under the white lamp, and the one that grew well under the pink one.
var pot := Node3D.new()
var other := Node3D.new()
var plant: MeshInstance3D
var _stand_mesh: MeshInstance3D
var _pools: Array[OmniLight3D] = []
var tag: Label3D

var _day := 0

func _ready() -> void:
	name = "PlantLamps"
	position = Q.stop()
	rotation_degrees.y = 45
	_stand_mesh = RoundKit.node(self, "Stand", "pea_lamps_false", _stand.bind(false))
	for side: int in [-1, 1]:
		var pool := OmniLight3D.new()
		pool.omni_range = 3.25 if side > 0 else 1.9
		pool.light_energy = 1.85
		pool.position = Vector3(side * 0.89, 1.91, 0.45)
		add_child(pool)
		_pools.append(pool)
	_pools[1].light_color = PINK
	for each: Node3D in [pot, other]:
		add_child(each)
		each.position.x = -0.89 if each == pot else 0.89
		RoundKit.node(each, "Glaze", "pea_glaze_" + str(each == pot), _pot.bind(each == pot))
		_cover(each)
	plant = RoundKit.node(pot, "Pea", "pea_pale", _pale, Vector3.UP * 0.82)
	RoundKit.node(other, "Pea", "pea_curl", _plant, Vector3.UP * 0.82)
	tag = MaybeYardProps.words(pot, "", TAG + Vector3(0, 0.03, 0.082), NAVY, 0.0036, TILT)
	tag.font = FrostlineClock.HANDWRITING
	GameState.side_changed.connect(refresh)
	GameClock.day_started.connect(_watch_day.unbind(1))
	GameClock.guest_time_shown.connect(_watch_day)
	refresh()

## A guest gets no day_started, only the host's time.
func _watch_day() -> void:
	if GameClock.get_day_index() != _day:
		refresh()

func refresh() -> void:
	_day = GameClock.get_day_index()
	var row: Dictionary = GameState.side_state[Q.ID]
	pot.visible = row.stage != ""
	other.visible = pot.visible
	var pink: bool = row.found & Q.TIMER or row.stage == "lit"
	_stand_mesh.mesh = RoundKit.made("pea_lamps_" + str(pink), _stand.bind(pink))
	_pools[0].light_color = PINK if pink else PAPER
	tag.text = Q.line(row.pick) if row.pick in Q.PICKS else ""
	# SideCase dates the label with the day it was chosen.
	var better: bool = row.stage == "lit" and GameClock.get_day_index() > row.wait_until
	plant.mesh = RoundKit.made("pea_curl" if better else "pea_pale", _plant if better else _pale)
	plant.scale = Vector3.ONE * 0.82 if better else Vector3.ONE

## The moon has no air, so the pea keeps its own under glass.
func _cover(over: Node3D) -> void:
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.7, 0.95, 1, 0.16)
	glass.roughness = 0.12
	var wall := CylinderMesh.new()
	wall.top_radius = 0.69
	wall.bottom_radius = 0.69
	wall.height = 1.26
	wall.cap_top = false
	wall.cap_bottom = false
	over.add_child(TunnelLook.part(wall, Vector3.UP * 1.47, glass))
	var top := SphereMesh.new()
	top.is_hemisphere = true
	top.radius = 0.69
	top.height = 0.34
	over.add_child(TunnelLook.part(top, Vector3.UP * 2.1, glass))

static func _stand(k: RoundKit, both: bool) -> void:
	k.can(0.48, 0.4, 0.19, NAVY, Vector3(0, 0, -0.58))
	k.rod(Vector3(0, 0.16, -0.58), Vector3(0, 3.09, -0.58), 0.09, BRASS)
	k.box(Vector3(0.56, 0.62, 0.32), NAVY, Vector3(0, 1.46, -0.54))
	k.can(0.2, 0.2, 0.1, PAPER, Vector3(0, 1.46, -0.39), Vector3(90, 0, 0))
	k.rod(Vector3(0, 1.46, -0.28), Vector3(0.11, 1.53, -0.28), 0.026, NAVY)
	for side: int in [-1, 1]:
		var x := side * 0.89
		k.tube(RoundKit.curve([Vector3(0, 2.78, -0.58), Vector3(x * 0.56, 3.18, -0.52),
			Vector3(x, 3.18, -0.25), Vector3(x, 2.99, 0)]), 0.07, NAVY)
		var pink := both or side > 0
		var glow := PINK if pink else PAPER
		k.can(0.56, 0.24, 0.36, Color8(182, 39, 99) if pink else Color8(225, 242, 243), Vector3(x, 2.68, 0), Vector3.ZERO, 28)
		k.ring(0.54, 0.048, BRASS, Vector3(x, 2.7, 0))
		k.ball(Vector3(1.04, 0.32, 1.04), glow, Vector3(x, 2.66, 0), Vector3.ZERO, 24, RoundKit.GLOW)
		k.ring(0.46, 0.045, glow, Vector3(x, 2.82, 0), Vector3.ZERO, 24, RoundKit.GLOW)

static func _pot(k: RoundKit, label: bool) -> void:
	k.can(0.5, 0.46, 0.15, NAVY)
	k.can(0.46, 0.64, 0.68, GLAZE, Vector3.UP * 0.11, Vector3.ZERO, 28, -1, RoundKit.GLASS)
	k.ring(0.5, 0.034, BRASS, Vector3.UP * 0.21)
	k.ring(0.62, 0.09, GLAZE.lightened(0.25), Vector3.UP * 0.78, Vector3.ZERO, 28, RoundKit.GLASS)
	k.ring(0.68, 0.05, BRASS, Vector3.UP * 0.84)
	k.can(0.57, 0.57, 0.04, Color8(92, 52, 53), Vector3.UP * 0.79)
	for i: int in 13:
		var at := Vector3(0.25 + 0.18 * sin(i * 4.0), 0.83, 0).rotated(Vector3.UP, i * 2.4)
		k.ball(Vector3(0.095, 0.058, 0.085), BRASS if i % 4 == 0 else Color8(153, 89, 61), at)
	if not label:
		return
	k.box(Vector3(0.96, 0.34, 0.12), PAPER, TAG, TILT, 0.04)
	for x: float in [-0.41, 0.41]:
		k.ball(Vector3.ONE * 0.067, BRASS, TAG + Vector3(x, 0.024, 0.062))

## Long, thin and pale, with leaves that hang down.
static func _pale(k: RoundKit) -> void:
	var stem := PALE
	var bend: Array[Vector3] = RoundKit.curve([Vector3.ZERO, Vector3(-0.12, 0.42, 0.02), Vector3(-0.02, 0.86, 0.04), Vector3(0.22, 1.02, 0.06), Vector3(0.36, 0.86, 0.07)])
	k.tube(bend, 0.027, stem, 8, 0.62)
	for i: int in 4:
		var at: Vector3 = bend[int((bend.size() - 1) * (0.3 + i * 0.2))]
		var side := 1 if i % 2 else -1
		k.frame = RoundKit.pose(at, Vector3(8, side * (i * 17 - 20), side * -52))
		k.ball(Vector3(0.3, 0.075, 0.19), stem.lightened(0.12 + 0.06 * i), Vector3(side * 0.15, 0, 0), Vector3.ZERO, 14)
	k.frame = Transform3D.IDENTITY
	k.ball(Vector3(0.1, 0.16, 0.1), stem.lightened(0.3), bend[-1])

static func _plant(k: RoundKit) -> void:
	k.tube(RoundKit.curve([Vector3.ZERO, Vector3(-0.08, 0.4, 0), Vector3(0.09, 0.84, 0), Vector3(0, 1, 0)]), 0.046, STEM, 9, 0.6)
	var curl: Array[Vector3] = [Vector3(0, 0.98, 0)]
	for i: int in 37:
		var angle := PI - i * 0.24
		var r := 0.215 - 0.005 * i
		curl.append(Vector3(0.17 + r * cos(angle), 1.15 + r * sin(angle), 0))
	k.tube(curl, 0.032, Color8(160, 218, 42), 8, 0.48)
	for i: int in 5:
		var side := 1 if i % 2 else -1
		var x := -0.08 if i < 2 else 0.06
		k.frame = RoundKit.pose(Vector3(x, 0.26 + i * 0.16, 0), Vector3(22, side * (i * 13 - 28), side * (10 + i * 4)))
		var length := 0.63 - i * 0.043
		k.ball(Vector3(length, 0.19, length * 0.78), STEM.lightened(0.09 * i), Vector3(side * length * 0.54, 0, 0), Vector3.ZERO, 20)
		k.tube(RoundKit.curve([Vector3.ZERO, Vector3(side * 0.18, 0.09, 0),
			Vector3(side * length * 0.65, 0.096, 0), Vector3(side * length * 0.94, 0.06, 0)]), 0.018, Color8(183, 230, 82), 6, 0.42)
