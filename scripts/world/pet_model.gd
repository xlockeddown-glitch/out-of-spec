class_name PetModel
extends Node3D
## A companion that Kestrel sells (SpecialPets), built from plain shapes until it has a model of its
## own: one function each. It stands on y 0, faces -Z as every companion does, and moves its feet when
## `pace` says it walks. Only a look. Every size, colour and time is a [PLACEHOLDER].
## No teal, amber or red: those three mean a reading (README, Palette).

const GREY := Color(0.55, 0.53, 0.52)
const BROWN := Color(0.42, 0.29, 0.20)
const PINK := Color(0.88, 0.66, 0.62)
const EYE := Color(0.07, 0.07, 0.08)
const SKIN := Color(0.49, 0.47, 0.32)
const HORN := Color(0.36, 0.27, 0.16)
const HORN_LIGHT := Color(0.58, 0.46, 0.27)
const PLASTIC: Color = ScopeTheme.ENAMEL
const PLASTIC_WORN: Color = ScopeTheme.ENAMEL_LIP
const DARK: Color = ScopeTheme.GLASS_LINE
const LAMP := Color(0.62, 0.86, 0.58)
const STEPS_S: float = 9.0
## On the farm it is this much larger than life, as the other companions are, or the wheels would hide it.
const FARM_SCALE: float = 1.8

var id: String = ""
## 0.0 stands still, 1.0 walks (PetFollower).
var pace: float = 0.0
## How much of a companion's usual hop it has.
var hop: float = 1.0
## Its widest side and its height, m: what the stand in the Long List goes by.
var wide_m: float = 0.6
var tall_m: float = 0.3
var _clock_s: float = 0.0
## What swings to and fro as it walks, and what goes round.
var _feet: Array[Node3D] = []
var _brush: Node3D


static func make(pet_id: String) -> PetModel:
	var made := PetModel.new()
	made.id = pet_id
	made.name = "PetModel"
	match pet_id:
		"two_rats":
			made._build_rats()
		"tortoise":
			made._build_tortoise()
		"robot_vacuum":
			made._build_vacuum()
	return made


func _process(delta: float) -> void:
	_clock_s = fmod(_clock_s + delta * pace, 3600.0)
	for i: int in _feet.size():
		# Neighbors step in turn.
		_feet[i].rotation.x = sin(_clock_s * STEPS_S + (PI if i % 2 == 1 else 0.0)) * 0.5 * pace
	if _brush != null:
		_brush.rotation.y = -_clock_s * STEPS_S * 1.5


func _build_rats() -> void:
	hop = 0.35
	wide_m = 0.76
	tall_m = 0.21
	_rat(Vector3(-0.14, 0.0, -0.05), 0.12, GREY)
	_rat(Vector3(0.15, 0.0, 0.08), -0.16, BROWN)


func _rat(at: Vector3, turn: float, fur: Color) -> void:
	var rat := Node3D.new()
	rat.name = "Rat"
	rat.position = at
	rat.rotation.y = turn
	add_child(rat)
	_ball(Vector3(0.0, 0.10, 0.06), Vector3(0.16, 0.15, 0.24), fur, rat)
	_ball(Vector3(0.0, 0.10, -0.06), Vector3(0.12, 0.12, 0.16), fur, rat)
	_ball(Vector3(0.0, 0.12, -0.17), Vector3(0.10, 0.09, 0.14), fur, rat)
	_ball(Vector3(0.0, 0.112, -0.245), Vector3.ONE * 0.024, PINK, rat)
	for side: float in [-1.0, 1.0]:
		_ball(Vector3(0.042 * side, 0.172, -0.135), Vector3(0.05, 0.055, 0.02), PINK, rat)
		_ball(Vector3(0.036 * side, 0.137, -0.2), Vector3.ONE * 0.02, EYE, rat)
		for z: float in [-0.09, 0.1]:
			_foot(Vector3(0.045 * side, 0.05, z), Vector3(0.024, 0.05, 0.035), PINK, rat)
	# The tail lies behind in three pieces, a little to one side.
	var from := Vector3(0.0, 0.07, 0.17)
	for i: int in 3:
		var to: Vector3 = from + Vector3(0.02 + 0.02 * i, -0.024, 0.075)
		_bar(from, to, 0.02 - 0.004 * i, PINK, rat)
		from = to


func _build_tortoise() -> void:
	hop = 0.12
	wide_m = 0.7
	tall_m = 0.32
	_ball(Vector3(0.0, 0.17, 0.02), Vector3(0.40, 0.28, 0.48), HORN, self)
	_box(Vector3(0.0, 0.115, 0.02), Vector3(0.36, 0.05, 0.43), HORN_LIGHT, self)
	# The plates on its back: one row along the middle, one down each side.
	for i: int in 3:
		var z: float = 0.02 + 0.13 * (i - 1)
		var top: float = 0.305 - 0.025 * absf(i - 1.0)
		_box(Vector3(0.0, top, z), Vector3(0.12, 0.022, 0.1), HORN_LIGHT, self).rotation.x = -0.35 * (i - 1) * -1.0
		for side: float in [-1.0, 1.0]:
			_box(Vector3(0.125 * side, top - 0.05, z), Vector3(0.09, 0.022, 0.09), HORN_LIGHT, self).rotation.z = -0.72 * side
	_bar(Vector3(0.0, 0.13, -0.2), Vector3(0.0, 0.19, -0.31), 0.075, SKIN, self)
	_ball(Vector3(0.0, 0.205, -0.335), Vector3(0.095, 0.085, 0.115), SKIN, self)
	for side: float in [-1.0, 1.0]:
		_ball(Vector3(0.038 * side, 0.222, -0.365), Vector3.ONE * 0.02, EYE, self)
		for z: float in [-0.14, 0.17]:
			_foot(Vector3(0.15 * side, 0.11, z), Vector3(0.085, 0.11, 0.095), SKIN, self)
	_bar(Vector3(0.0, 0.09, 0.24), Vector3(0.0, 0.06, 0.3), 0.035, SKIN, self)


func _build_vacuum() -> void:
	hop = 0.0
	wide_m = 0.54
	tall_m = 0.26
	_drum(Vector3(0.0, 0.075, 0.0), 0.235, 0.09, PLASTIC)
	_drum(Vector3(0.0, 0.055, 0.0), 0.245, 0.03, DARK)
	_drum(Vector3(0.0, 0.128, 0.0), 0.12, 0.018, PLASTIC_WORN)
	_drum(Vector3(0.0, 0.142, 0.0), 0.035, 0.014, DARK)
	# Two eyes somebody once stuck on it, a mended corner, and the lamp that says it is trying.
	for side: float in [-1.0, 1.0]:
		_ball(Vector3(0.075 * side, 0.145, -0.15), Vector3.ONE * 0.055, ScopeTheme.INK, self)
		_ball(Vector3(0.075 * side, 0.15, -0.172), Vector3.ONE * 0.026, EYE, self)
		_drum(Vector3(0.2 * side, 0.032, 0.03), 0.032, 0.035, DARK).rotation.z = PI / 2.0
	_box(Vector3(0.15, 0.124, 0.12), Vector3(0.11, 0.008, 0.05), ScopeTheme.TERRA_DARK, self).rotation.y = 0.7
	_box(Vector3(0.0, 0.124, 0.185), Vector3(0.05, 0.012, 0.02), LAMP, self)
	# A bent aerial with a rag on it, and the brush at its side.
	_bar(Vector3(-0.1, 0.12, 0.12), Vector3(-0.13, 0.25, 0.16), 0.012, DARK, self)
	_box(Vector3(-0.1, 0.225, 0.165), Vector3(0.075, 0.05, 0.006), ScopeTheme.TERRA, self)
	_brush = Node3D.new()
	_brush.name = "Brush"
	_brush.position = Vector3(0.17, 0.018, -0.17)
	add_child(_brush)
	for i: int in 3:
		var hair: MeshInstance3D = _box(Vector3.ZERO, Vector3(0.16, 0.008, 0.012), HORN_LIGHT, _brush)
		hair.rotation.y = i * PI / 3.0


# --- Shapes --------------------------------------------------------------------

## A foot that swings from its hip at `hip`.
func _foot(hip: Vector3, size: Vector3, color: Color, parent: Node3D) -> void:
	var joint := Node3D.new()
	joint.name = "Foot"
	joint.position = hip
	parent.add_child(joint)
	_box(Vector3(0.0, -hip.y + size.y / 2.0, -size.z * 0.15), size, color, joint)
	_feet.append(joint)


static func _box(at: Vector3, size: Vector3, color: Color, parent: Node3D) -> MeshInstance3D:
	var made: MeshInstance3D = TunnelLook.part(CuteLook.box_mesh(size, 0.3) if CuteLook.enabled() else TunnelLook.box(size), at, TunnelLook.flat_mat(color))
	parent.add_child(made)
	return made


func _drum(at: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 24 if CuteLook.enabled() else 12
	mesh.rings = 1
	var made: MeshInstance3D = TunnelLook.part(mesh, at, TunnelLook.flat_mat(color))
	add_child(made)
	return made


## A round body `size` across: smooth in the cute look, of cubes in the classic one.
static func _ball(at: Vector3, size: Vector3, color: Color, parent: Node3D) -> MeshInstance3D:
	var made: MeshInstance3D = TunnelLook.part(TunnelLook.sphere(0.5) if CuteLook.enabled() else VoxelShapes.ball(1.0, 5), at, TunnelLook.flat_mat(color))
	made.scale = size
	parent.add_child(made)
	return made


## A straight piece `thick` across from one point to another.
static func _bar(from: Vector3, to: Vector3, thick: float, color: Color, parent: Node3D) -> MeshInstance3D:
	var made: MeshInstance3D = _box((from + to) / 2.0, Vector3(thick, thick, from.distance_to(to)), color, parent)
	var along: Vector3 = (to - from).normalized()
	made.basis = Basis.looking_at(along, Vector3.UP if absf(along.y) < 0.98 else Vector3.RIGHT)
	return made
