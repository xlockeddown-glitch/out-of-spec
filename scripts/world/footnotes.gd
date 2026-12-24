class_name Footnotes
extends Node3D
## Standing places and measurements in Ta-Dah's (right, away) axes.

const MIDDLE := Vector2(18.6, -39.9)
const RADIUS_M := 17.0


static func center_xz() -> Vector2:
	var at := HullabalooTown.spot(MIDDLE)
	return Vector2(at.x, at.z)
