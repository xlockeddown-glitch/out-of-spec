class_name GaugeRules
extends RefCounted
## A pressure gauge that may read wrong (slice 384). No farm, no well: the river pump and
## its pipes (slice 389) use these too. A gauge shows the true pressure plus its error;
## a trim is a correction added to that error. Numbers are [PLACEHOLDER].

## The WD-1's range, and so the dial's.
const FULL_SCALE_KPA: float = 250.0
const LOW: StringName = &"low"
const IN: StringName = &"in"
const HIGH: StringName = &"high"


## What a gauge with `error_kpa` (offset plus any trim) shows for `true_kpa`, snapped to
## its resolution and held on the scale.
static func shown(true_kpa: float, error_kpa: float, resolution: float = 1.0) -> float:
	var out: float = true_kpa + error_kpa
	if resolution > 0.0:
		out = snappedf(out, resolution)
	return clampf(out, 0.0, FULL_SCALE_KPA)


## Where `true_kpa` lies against a band: low, in (ends included) or high.
static func band_state(true_kpa: float, lo: float, hi: float) -> StringName:
	if true_kpa < lo:
		return LOW
	if true_kpa > hi:
		return HIGH
	return IN


## The trim that makes a gauge showing `untrimmed_shown` agree with `reference_reading`.
static func trim_for(untrimmed_shown: float, reference_reading: float) -> float:
	return reference_reading - untrimmed_shown


static func agree(shown_kpa: float, reference: float, tolerance: float) -> bool:
	return absf(shown_kpa - reference) <= tolerance
