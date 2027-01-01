class_name LabelZoom
extends RefCounted

## [PLACEHOLDER] Distance and limit for hub lettering.
const REF_M: float = 10.0
const MAX_SCALE: float = 3.0
## [PLACEHOLDER] Orthographic view height (m) at which lettering keeps its authored size.
const REF_ORTHO_M: float = 20.0
## [PLACEHOLDER] No sign or name grows more than this for a small screen.
const PHONE_MOST: float = 2.5


static func factor(distance_m: float) -> float:
	return clampf(distance_m / REF_M, 1.0, MAX_SCALE)


## How much larger still the letters of `label`, as large as it is now, have to be on a small screen
## (PhoneZoom). 1 on a larger window.
static func for_phone(label: Label3D, camera: Camera3D) -> float:
	if not PhoneZoom.is_small():
		return 1.0
	var per_m: float = camera.get_viewport().get_visible_rect().size.y / ZoomLabel.view_height_m(camera, label.global_position)
	var letters: float = label.font_size * label.pixel_size * label.global_basis.get_scale().y * per_m
	return clampf(PhoneZoom.words_scale(letters), 1.0, PHONE_MOST) if letters > 0.0 else 1.0


static func factor_for(camera: Camera3D, label_pos: Vector3) -> float:
	if camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		# A tall screen sees more metres in more units (GameSettings.taller): the words stay as large.
		return clampf(camera.size / GameSettings.taller() / REF_ORTHO_M, 1.0, MAX_SCALE)
	return factor(label_pos.distance_to(camera.global_position))
