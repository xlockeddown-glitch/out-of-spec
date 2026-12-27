class_name Stamina
extends RefCounted
## On-foot stamina (slice 320): drains while running or climbing, refills at rest. Run
## out and the walker is exhausted: it cannot run until it has recovered. Pure; the
## area scene ticks it and draws the bar. Every number is a [PLACEHOLDER].

const MAX: float = 100.0
## Per second.
const RUN_DRAIN: float = 20.0
const CLIMB_DRAIN: float = 30.0
const REFILL: float = 15.0
## An exhausted walker may run again from this much [PLACEHOLDER].
const RECOVER_AT: float = 30.0
## Running is this much faster than walking [PLACEHOLDER].
const RUN_MULT: float = 1.6

var value: float = MAX
var exhausted: bool = false
## Slice 330: a meal's stamina buff, below 1 (MealBuffs.factor). Scales only the drain.
var drain_mult: float = 1.0
var run_mult: float = 1.0
var climb_mult: float = 1.0
var refill_mult: float = 1.0


## One tick of `delta` s. Returns true when the walker may run this tick.
func tick(delta: float, running: bool, climbing: bool = false) -> bool:
	var may_run: bool = not exhausted
	var drain: float = 0.0
	if climbing:
		drain = CLIMB_DRAIN * climb_mult
	elif running and may_run:
		drain = RUN_DRAIN * run_mult
	if drain > 0.0:
		value = maxf(0.0, value - drain * drain_mult * delta)
		if value <= 0.0:
			exhausted = true
	else:
		value = minf(MAX, value + REFILL * refill_mult * delta)
		if exhausted and value >= RECOVER_AT:
			exhausted = false
	return may_run and not exhausted


func fraction() -> float:
	return value / MAX
