extends Node3D
## Joint origins are in the drawing's units. Only this root carries the farm scale.

const Art := preload("res://scripts/world/meeting_models.gd")
const FIT: Dictionary[String, float] = {"hen": 0.77, "goat": 0.95, "rabbit": 0.69}
const SIZES: Array[float] = [1.0, 0.91, 1.07, 0.97]

var kind: String
var body: MeshInstance3D
var head: MeshInstance3D
var eyes: Array[MeshInstance3D] = []
var ears: Array[MeshInstance3D] = []
var feet: Array[MeshInstance3D] = []
var stance: Array[Vector3] = []


func _init(species: String, size: float, index: int = 0) -> void:
	kind = species
	scale = Vector3.ONE * size * FIT[kind] * SIZES[index % SIZES.size()]
	var pied := index % 2 == 1
	body = _part(self, "Body", Art.body.bind(kind, true, pied), Vector3.ZERO, str(pied))
	head = _part(body, "Head", Art.head.bind(kind, true), Art.NECK[kind])
	for s: int in [-1, 1]:
		eyes.append(_part(head, "Eye", Art.eyes.bind(kind, true), Art.eye_at(kind, s)))
		if kind != "hen":
			ears.append(_part(head, "Ear", Art.ear.bind(kind, s, true), Art.ear_base(kind, s), str(s)))
	if index == 2 and not ears.is_empty():
		ears[0].rotation.z = 0.41
	stance = Art.stance(kind)
	for at: Vector3 in stance:
		feet.append(_part(self, "Foot", Art.foot.bind(kind, true), at))


func _part(parent: Node3D, label: String, draw: Callable, at: Vector3, style: String = "") -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label + str(parent.get_child_count())
	part.mesh = Art.model(draw, "paws_" + kind + label + style)
	part.position = at
	parent.add_child(part)
	return part
