extends WalkerModel
## The seat travels with its passenger. Both disappear together, even if the
## tractor is replaced while changing scenes or making another player's rover.

const ORANGE := Color("#ff8748")
const GOLD := Color("#ffc857")
const TEAL := Color("#408992")
const STEEL := Color("#4a5068")

var seat := Node3D.new()
var _bracket := Node3D.new()
var _slot: int = -1


func _init() -> void:
	super()
	set_seated(true)
	seat.name = &"JumpSeat"
	add_child(seat)
	_part(&"Cushion", Vector3(0, -0.08, 0.11), Vector3(0.86, 0.16, 0.66), TEAL)
	_part(&"Pan", Vector3(0, -0.16, 0.11), Vector3(0.9, 0.08, 0.69), ORANGE)
	_part(&"Back", Vector3(0, 0.16, 0.47), Vector3(0.86, 0.56, 0.14), ORANGE)
	_part(&"Pad", Vector3(0, 0.22, 0.41), Vector3(0.76, 0.36, 0.06), TEAL)
	_part(&"Step", Vector3(0, -0.12, -0.44), Vector3(1.06, 0.1, 0.53), GOLD)
	_part(&"Tread", Vector3(0, -0.07, -0.47), Vector3(0.72, 0.04, 0.42), STEEL)
	for side: float in [-0.49, 0.49]:
		_part(&"Post", Vector3(side, 0.1, -0.365), Vector3(0.075, 0.42, 0.075), ORANGE)
	_part(&"Handle", Vector3(0, 0.29, -0.365), Vector3(1.06, 0.08, 0.08), GOLD)
	_part(&"Grip", Vector3(0, 0.29, -0.365), Vector3(0.84, 0.09, 0.09), STEEL)
	seat.add_child(_bracket)


func _part(label: StringName, at: Vector3, size: Vector3, color: Color, parent: Node3D = seat) -> void:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = CuteLook.box_mesh(size, 0.38)
	part.material_override = TunnelLook.flat_mat(color)
	part.position = at
	parent.add_child(part)


func follow(tractor: RoverController, slot: int) -> void:
	if slot != _slot:
		_slot = slot
		for old: Node in _bracket.get_children():
			old.free()
		# Reach the cab above the power unit, or the hood above the tallest tyres.
		if slot == 2:
			_part(&"Mount", Vector3(0, -0.16, 0.53), Vector3(0.26, 0.1, 1.16), STEEL, _bracket)
		else:
			_bracket.rotation.y = PI if slot == 1 else 0.0
			_part(&"Mount", Vector3(-0.43, -0.19, 0), Vector3(0.92, 0.12, 0.24), STEEL, _bracket)
			_part(&"Socket", Vector3(-0.83, -0.29, 0), Vector3(0.18, 0.28, 0.26), GOLD, _bracket)
	global_transform = tractor.passenger_place(slot)
