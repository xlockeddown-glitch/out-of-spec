class_name UmbraPeople
extends RefCounted
## Slice 572. Nine members share one body and three heads.

const IDS: Array[String] = ["hester", "desmond", "umbra_member"]
## [PLACEHOLDER] except Olu's teal and Grandpa Teo's head.
const MEMBERS: Array[Dictionary] = [
	{"name": "Pip", "head": "a", "poncho": Color("#c8493c")},
	{"name": "Olu", "head": "b", "poncho": Color("#2f8f8b")},
	{"name": "Marta", "head": "b", "poncho": Color("#7a4468")},
	{"name": "Jane", "head": "a", "poncho": Color("#7a8a45")},
	{"name": "Jane", "head": "b", "poncho": Color("#7fb0cf")},
	{"name": "Bertrand", "head": "c", "poncho": Color("#a85a32")},
	{"name": "Soo-ah", "head": "b", "poncho": Color("#d98a98")},
	{"name": "Wick", "head": "a", "poncho": Color("#e6d7b0")},
	{"name": "Grandpa Teo", "head": "c", "poncho": Color("#5c6470")},
]

static var _tints: Dictionary[Color, StandardMaterial3D] = {}


static func make_member(index: int) -> NpcFigure:
	return NpcFigure.make("umbra_member", false, index)


## Mix the heights so neighbors vary by about three percent.
static func size_of(index: int) -> float:
	return 0.97 + 0.0075 * float(index * 5 % MEMBERS.size())


## How far the left and the right arm stand out at rest, in radians.
static func arm_rest(index: int) -> Vector2:
	return Vector2(index % 4, (index + 2) % 4) * 0.025


## The torso and both sleeves share one override.
static func tint(body: Node3D, index: int) -> void:
	var color: Color = MEMBERS[index]["poncho"]
	for node: Node in body.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		for surface: int in part.mesh.get_surface_count():
			var own: StandardMaterial3D = part.mesh.surface_get_material(surface) as StandardMaterial3D
			if own == null or own.resource_name != "poncho":
				continue
			if not _tints.has(color):
				var dyed: StandardMaterial3D = own.duplicate() as StandardMaterial3D
				dyed.vertex_color_use_as_albedo = true
				dyed.vertex_color_is_srgb = true
				OperatorArt.edged(dyed)
				dyed.albedo_color = color
				_tints[color] = dyed
			part.set_surface_override_material(surface, _tints[color])
