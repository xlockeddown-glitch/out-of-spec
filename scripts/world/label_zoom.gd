class_name LabelZoom
extends RefCounted

## [PLACEHOLDER] Distance and limit for hub lettering.
const REF_M: float = 10.0
const MAX_SCALE: float = 3.0
## [PLACEHOLDER] Orthographic view height (m) at which lettering keeps its authored size.
const REF_ORTHO_M: float = 20.0


static func factor(distance_m: float) -> float:
	return clampf(distance_m / REF_M, 1.0, MAX_SCALE)


static func factor_for(camera: Camera3D, label_pos: Vector3) -> float:
	if camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		# A tall screen sees more metres in more units (GameSettings.taller): the words stay as large.
		return clampf(camera.size / GameSettings.taller() / REF_ORTHO_M, 1.0, MAX_SCALE)
	return factor(label_pos.distance_to(camera.global_position))
