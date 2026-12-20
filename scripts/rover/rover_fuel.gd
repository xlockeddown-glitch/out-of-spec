class_name RoverFuel
extends RefCounted
## Distance and phone rules for the tractor tank. GameState owns the liters.

## A full tank covers 5 km at base capacity [PLACEHOLDER].
const TANK_L: float = 20.0
const LITERS_PER_M: float = 0.004
## Phone resolution and low-fuel thresholds as fractions of a tank [PLACEHOLDER].
const DISPLAY_STEP_L: float = 0.5
const WARN_BELOW: float = 0.25
const FAIL_BELOW: float = 0.10
## The engine gives about 375 m of notice at base range [PLACEHOLDER].
const COUGH_L: float = 1.5
const RESIDUE: float = 1.0e-6
## A can's capacity and Bram's price [PLACEHOLDER].
const CAN_L: float = 10.0
const CAN_PRICE_CR: int = 30
## Bram's once-a-day kindness can [PLACEHOLDER].
const KIND_CAN_L: float = 4.0
## A full tank has too little useful room below this [PLACEHOLDER].
const POUR_MIN_SPACE_L: float = 0.5
## Kindness only when that player's tractor is under this [PLACEHOLDER].
const KIND_BELOW_L: float = 1.0
## On foot, this close to Bram's bay (horizontal) [PLACEHOLDER].
const BAY_REACH_M: float = 6.0
## A rover counts as in the bay inside this (the pad is 5 m across) [PLACEHOLDER].
const BAY_INSIDE_M: float = 3.6
const VERB_POUR: String = "Pour fuel"
const VERB_STOW: String = "Stow can"
const VERB_TAKE: String = "Take can"
const OK: int = 0
const WARN: int = 1
const FAIL: int = 2


## Uncapped so a route longer than a tank can still be priced.
static func liters_for(metres: float, capacity: float = 1.0) -> float:
	if not is_finite(metres) or metres <= 0.0:
		return 0.0
	var scale: float = capacity if is_finite(capacity) and capacity > 0.0 else 1.0
	return metres * LITERS_PER_M / scale


static func drained(liters: float, metres: float, capacity: float = 1.0) -> float:
	if not is_finite(metres) or metres <= 0.0:
		return clampf(liters, 0.0, TANK_L)
	var left: float = clampf(liters - liters_for(metres, capacity), 0.0, TANK_L)
	return 0.0 if left < RESIDUE else left


static func is_empty(liters: float) -> bool:
	return liters <= 0.0


static func text(liters: float) -> String:
	return SP811.number(liters, 1) + " L"


static func shown_liters(liters: float) -> float:
	return snappedf(liters, DISPLAY_STEP_L)


static func band(liters: float) -> int:
	if liters < FAIL_BELOW * TANK_L:
		return FAIL
	return WARN if liters < WARN_BELOW * TANK_L else OK


## The two tank actions never share a key or replace the can verb.
static func gauge_verb(tank: Dictionary, action: StringName) -> Dictionary:
	if tank.is_empty():
		return {}
	var verb: String = "Dip the tank" if action == &"dip_fuel_tank" else "Calibrate fuel gauge"
	return {"at": tank["at"], "action": action, "verb": verb}


static func verb_buy() -> String:
	return "Buy fuel can (%d CR)" % CAN_PRICE_CR


static func make_can() -> ModelSlot:
	var can := ModelSlot.new()
	can.name = "FuelCan"
	can.model_path = "res://assets/voxels/fuel_can.glb"
	can.model_scale = 0.05
	return can


static func holding(liters: float) -> bool:
	return is_finite(liters) and liters > RESIDUE


## Pours min(space, can). Dust left under RESIDUE goes into the tank when it fits,
## so tank + can is unchanged and nothing is created.
static func pour_into(tank: float, can: float) -> Dictionary:
	var safe_tank: float = tank if is_finite(tank) else 0.0
	var safe_can: float = can if is_finite(can) else 0.0
	var room: float = TANK_L - safe_tank
	if room < POUR_MIN_SPACE_L or safe_can <= RESIDUE:
		return {"ok": false, "tank": safe_tank, "can": safe_can}
	var poured: float = minf(room, safe_can)
	var left: float = safe_can - poured
	var filled: float = safe_tank + poured
	if left > 0.0 and left < RESIDUE and filled + left <= TANK_L:
		filled += left
		left = 0.0
	return {"ok": true, "tank": filled, "can": left}


## Phone fuel row. with_can appends a rack can without changing the liter text.
static func fuel_row(liters: float, with_can: bool = false) -> String:
	var row: String = "FUEL  " + text(shown_liters(liters))
	if is_empty(liters):
		row += "  EMPTY"
	if with_can:
		row += " +CAN"
	return row
