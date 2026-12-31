class_name SideRules
extends RefCounted
## Treat farm as read-only. Return {row, line} with the edited copy, or {} to refuse.

func stages() -> Array[String]:
	return []

func picks(_stage: String) -> Array[String]:
	return []

## Check the sender's walker, stage and task here. For a solved question return its result.
func place_problem(_farm: Node, _who: String, _stage: String, _act: String, _arg: Variant) -> String:
	return SideCase.words("refused")

## The parked rover can still be at the stop while its driver is down a crawl.
static func at_hub_stop(farm: Node, who: String, zone: String, stop: Vector3) -> bool:
	if farm.place_of(who) != zone or farm.depth_of(who) != 0 or farm.rover_zone != zone or farm.rover_depth != 0:
		return false
	if not farm._report_is_credible(zone, 0) or farm._walkers().is_in_area(who) or farm.is_camping(who) or farm._in_transit.has(who):
		return false
	var at: Variant = farm.tunnel_actor(who)
	return at is Vector3 and at.is_finite() and farm.within_reach(at, stop)

func step(_farm: Node, _row: Dictionary, _step: String) -> Dictionary:
	return {}

## The copy already has the bit. Give the same line on every visit.
func read(_farm: Node, _row: Dictionary, _thing: int) -> Dictionary:
	return {}

## Return {right, line, hint, stage}. Check the accepted range before the slips.
func judge(_farm: Node, _row: Dictionary, _value: float) -> Dictionary:
	return {}

func choose(_farm: Node, _row: Dictionary, _pick: String) -> Dictionary:
	return {}
