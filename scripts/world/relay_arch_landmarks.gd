class_name RelayArchLandmarks
extends Node3D
## Layout rule 7 (docs/design/layout_density.md): the Lab Quarter's relay mast and
## the Badlands' arch hill each get a hover name. The mast itself is the
## SatelliteRelay in the farm scene and the arch is a HillDressing rock; this
## node only adds a low plinth at the mast's foot and hover boxes over both.
## Hover only: nothing to click, no collision outside the hover layer, nothing
## saved or sent. Every number is a stand-in [PLACEHOLDER].

# [PLACEHOLDER] Hover names, plain short words.
const MAST_HINT: String = "Relay mast"
const ARCH_HINT: String = "Arch hill"

## The relay's mast is 16 m high with the dish at (2, 15.5, 2) from its foot.
const MAST_HEIGHT_M: float = 17.5
const MAST_HALF_M: float = 2.6
## A low concrete plinth under the mast. It sits inside the relay's level circle.
const PLINTH_RADIUS_M: float = 1.6
const PLINTH_HEIGHT_M: float = 0.3
const PLINTH_COLOR := Color(0.62, 0.64, 0.66)

## The arch is the HillDressing rock at this cell.
const ARCH_CELL := Vector2i(63, 3)
const ARCH_HEIGHT_M: float = 3.0

var _landmarks: LandmarkDressing


## The mast's middle and the arch's middle, in metres.
static func mast_at() -> Vector2:
	return Terrain.RELAY


static func arch_at() -> Vector2:
	return Vector2(ARCH_CELL)


static func landmark_footprints() -> Dictionary[String, Rect2]:
	var arch_half: Vector2 = HillDressing.rock_half_m(ARCH_CELL)
	return {
		"RelayMast": LandmarkDressing.footprint(mast_at(), Vector2.ONE * MAST_HALF_M),
		"ArchHill": LandmarkDressing.footprint(arch_at(), arch_half),
	}


func _ready() -> void:
	name = "RelayArchLandmarks"
	build()


func build(_dug: Dictionary[Vector2i, int] = {}) -> void:
	if _landmarks != null:
		return
	_landmarks = LandmarkDressing.new()
	_landmarks.name = "Landmarks"
	add_child(_landmarks)
	var feet: Dictionary[String, Rect2] = landmark_footprints()
	var mast: Node3D = _landmarks.place("RelayMast", feet["RelayMast"])
	LandmarkDressing.primitive(mast, "cylinder",
		Vector3(PLINTH_RADIUS_M * 2.0, PLINTH_HEIGHT_M, PLINTH_RADIUS_M * 2.0),
		Vector3.UP * (PLINTH_HEIGHT_M * 0.5), PLINTH_COLOR, 0.0)
	LandmarkDressing.add_hint(mast, MAST_HINT, AABB(
		Vector3(-MAST_HALF_M, 0.0, -MAST_HALF_M),
		Vector3(MAST_HALF_M * 2.0, MAST_HEIGHT_M, MAST_HALF_M * 2.0)))
	var arch: Node3D = _landmarks.place("ArchHill", feet["ArchHill"])
	var half: Vector2 = feet["ArchHill"].size * 0.5
	LandmarkDressing.add_hint(arch, ARCH_HINT, AABB(
		Vector3(-half.x, 0.0, -half.y), Vector3(half.x * 2.0, ARCH_HEIGHT_M, half.y * 2.0)))
