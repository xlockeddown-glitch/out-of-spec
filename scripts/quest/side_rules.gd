class_name SideRules
extends RefCounted
## Treat farm as read-only. Return {row, line} with the edited copy, or {} to refuse.

func stages() -> Array[String]:
	return []

func picks(_stage: String) -> Array[String]:
	return []

## Puts right what a damaged save has in the quest's row, where the quest couldn't go on with it.
func mended(_row: Dictionary) -> void:
	pass

## Whether the quest may be offered right after somebody did something. Else it waits for a morning.
func comes_at_once(_farm: Node) -> bool:
	return true

## Check the sender's walker, stage and task here. For a solved question return its result.
func place_problem(_farm: Node, _who: String, _stage: String, _act: String, _arg: Variant) -> String:
	return SideCase.words("refused")

## A crawl can still report its parent zone. Use the host's walker or live rover only on this hub floor.
## The parked rover can still be at the stop while its driver is down a crawl. A reach of 0 is the usual one.
static func at_hub_stop(farm: Node, who: String, zone: String, stop: Vector3, reach: float = 0.0) -> bool:
	if farm.place_of(who) != zone or farm.depth_of(who) != 0 or farm.rover_zone != zone or farm.rover_depth != 0:
		return false
	if not farm._report_is_credible(zone, 0) or farm._walkers().is_in_area(who) or farm.is_camping(who) or farm._in_transit.has(who):
		return false
	var at: Variant = farm.tunnel_actor(who)
	if not at is Vector3 or not at.is_finite():
		return false
	if reach > 0.0:
		return Vector2(at.x - stop.x, at.z - stop.z).length() <= reach
	return farm.within_reach(at, stop)

func step(_farm: Node, _row: Dictionary, _step: String) -> Dictionary:
	return {}

## The copy already has the bit. Give the same line on every visit.
func read(_farm: Node, _row: Dictionary, _thing: int) -> Dictionary:
	return {}

## Whether a wrong answer of this kind takes an hour.
func costs(_value: float) -> bool:
	return true

## Return {right, line, hint, stage}. Check the accepted range before the slips. With `value`, that is
## written down instead of the answer. `lab_xp` is paid once the row is good.
func judge(_farm: Node, _row: Dictionary, _value: float) -> Dictionary:
	return {}

func choose(_farm: Node, _row: Dictionary, _pick: String) -> Dictionary:
	return {}
