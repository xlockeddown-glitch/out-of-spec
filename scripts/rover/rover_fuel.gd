class_name RoverFuel
extends RefCounted
## Distance and phone rules for the tractor tank. GameState owns the litres.

## A full tank covers 5 km at base capacity [PLACEHOLDER].
const TANK_L: float = 20.0
const LITRES_PER_M: float = 0.004
## Phone resolution and low-fuel thresholds as fractions of a tank [PLACEHOLDER].
const DISPLAY_STEP_L: float = 0.5
const WARN_BELOW: float = 0.25
const FAIL_BELOW: float = 0.10
const RESIDUE: float = 1.0e-6
const OK: int = 0
const WARN: int = 1
const FAIL: int = 2


## Uncapped so a route longer than a tank can still be priced.
static func litres_for(metres: float, capacity: float = 1.0) -> float:
	if not is_finite(metres) or metres <= 0.0:
		return 0.0
	var scale: float = capacity if is_finite(capacity) and capacity > 0.0 else 1.0
	return metres * LITRES_PER_M / scale


static func drained(litres: float, metres: float, capacity: float = 1.0) -> float:
	if not is_finite(metres) or metres <= 0.0:
		return clampf(litres, 0.0, TANK_L)
	var left: float = clampf(litres - litres_for(metres, capacity), 0.0, TANK_L)
	return 0.0 if left < RESIDUE else left


static func is_empty(litres: float) -> bool:
	return litres <= 0.0


static func text(litres: float) -> String:
	return SP811.number(litres, 1) + " L"


static func shown_litres(litres: float) -> float:
	return snappedf(litres, DISPLAY_STEP_L)


static func band(litres: float) -> int:
	if litres < FAIL_BELOW * TANK_L:
		return FAIL
	return WARN if litres < WARN_BELOW * TANK_L else OK
