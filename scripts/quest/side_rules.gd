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
