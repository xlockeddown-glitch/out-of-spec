class_name RoverBattery
extends RefCounted
## The rover's battery sensor (slice 219): a 6S Li-ion pack read as a voltage on the
## field phone. Pure rules; the charge itself lives in GameState.rover_battery.
## Driving drains it by distance, the day rollover recharges it, and a rover with an
## empty pack cannot drive (slice 255): not by hand, not by a guest, not on autopilot.

## Pack voltage when empty and when full: 6 cells at 3.5 and 4.2 V [PLACEHOLDER].
const EMPTY_V: float = 21.0
const FULL_V: float = 25.2
## Charge (0..1) used per metre driven: a full pack is 5 km [PLACEHOLDER].
const DRAIN_PER_M: float = 0.0002
## The phone shows the charge in this step; the farm only syncs when it changes.
const DISPLAY_STEP_V: float = 0.1
## The FM-3 handheld meter reads finer than the phone's 0.1 V step (slice 258).
const FM3_STEP_V: float = 0.01
## Below this charge the reading is amber, and below FAIL_BELOW red [PLACEHOLDER].
const WARN_BELOW: float = 0.25
const FAIL_BELOW: float = 0.10
## A remainder this small is float residue, and the pack is empty.
const RESIDUE: float = 1.0e-6
const OK: int = 0
const WARN: int = 1
const FAIL: int = 2


## Pack voltage at `charge` (0..1, clamped).
static func voltage(charge: float) -> float:
	return lerpf(EMPTY_V, FULL_V, clampf(charge, 0.0, 1.0))


## The charge left after driving `metres` from `charge`; never below 0.
## `capacity` scales the pack's range (slice 256); non-finite or <= 0 counts as 1.0.
static func drained(charge: float, metres: float, capacity: float = 1.0) -> float:
	if not is_finite(metres) or metres <= 0.0:
		return clampf(charge, 0.0, 1.0)
	var scale: float = capacity if is_finite(capacity) and capacity > 0.0 else 1.0
	var left: float = clampf(charge - metres * DRAIN_PER_M / scale, 0.0, 1.0)
	return 0.0 if left < RESIDUE else left


## True when there is no charge left to drive on.
static func is_empty(charge: float) -> bool:
	return charge <= 0.0


## The phone's reading, e.g. "24.6 V".
static func text(volts: float) -> String:
	return SP811.number(volts, 1) + " V"


## The reading as the phone shows it: voltage rounded to the display step.
static func shown_voltage(charge: float) -> float:
	return snappedf(voltage(charge), DISPLAY_STEP_V)


## Pack voltage read by the FM-3 handheld meter: true pack voltage plus the FM-3's
## current error, snapped to 0.01 V. Non-finite error counts as 0.
static func fm3_reading(charge: float, fm3_error: float) -> float:
	var err: float = fm3_error if is_finite(fm3_error) else 0.0
	return snappedf(voltage(charge) + err, FM3_STEP_V)


## The FM-3's reading, e.g. "24.63 V".
static func fm3_text(volts: float) -> String:
	return SP811.number(volts, 2) + " V"


## OK, WARN or FAIL for `charge`.
static func band(charge: float) -> int:
	if charge < FAIL_BELOW:
		return FAIL
	return WARN if charge < WARN_BELOW else OK
