class_name UmbraPeople
extends RefCounted
## Slice 572. Nine members share one body and three heads.

const IDS: Array[String] = ["hester", "desmond", "umbra_member"]
## Saved color ids stay independent of the seating order. The first two match
## GOLD in cast572_hester and BLUE in cast572_desmond.
const PONCHOS: Dictionary[String, Color] = {
	"marigold": Color("#e0a12e"),
	"midnight_blue": Color("#293660"),
	"brick_red": Color("#c8493c"),
	"teal": Color("#2f8f8b"),
	"plum": Color("#7a4468"),
	"olive": Color("#7a8a45"),
	"sky_blue": Color("#7fb0cf"),
	"rust": Color("#a85a32"),
	"rose": Color("#d98a98"),
	"cream": Color("#e6d7b0"),
	"slate": Color("#5c6470"),
}

## [PLACEHOLDER] except Olu's teal and Grandpa Teo's head.
const MEMBERS: Array[Dictionary] = [
	{"name": "Pip", "head": "a", "poncho": PONCHOS["brick_red"]},
	{"name": "Olu", "head": "b", "poncho": PONCHOS["teal"]},
	{"name": "Marta", "head": "b", "poncho": PONCHOS["plum"]},
	{"name": "Jane", "head": "a", "poncho": PONCHOS["olive"]},
	{"name": "Jane", "head": "b", "poncho": PONCHOS["sky_blue"]},
	{"name": "Bertrand", "head": "c", "poncho": PONCHOS["rust"]},
	{"name": "Soo-ah", "head": "b", "poncho": PONCHOS["rose"]},
	{"name": "Wick", "head": "a", "poncho": PONCHOS["cream"]},
	{"name": "Grandpa Teo", "head": "c", "poncho": PONCHOS["slate"]},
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
