class_name LabelZoom
extends RefCounted

## [PLACEHOLDER] Distance and limit for hub lettering.
const REF_M: float = 10.0
const MAX_SCALE: float = 3.0


static func factor(distance_m: float) -> float:
	return clampf(distance_m / REF_M, 1.0, MAX_SCALE)
