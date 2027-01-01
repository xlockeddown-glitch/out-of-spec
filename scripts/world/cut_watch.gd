class_name CutWatch
extends RopeWatch
## The stopwatch and the winch for "Gus Learns to Wait" (slice 1033), while the player looks for the rope
## that swings as fast as Gus drums.


func quest() -> String:
	return GusWaitsQuest.ID


func job() -> String:
	return GusWaitsQuest.job(_row())


func _chat_plan() -> Array:
	return []


func _zaza_s() -> float:
	return GusWaitsQuest.zaza_s(_row())


func _friend_words() -> String:
	return GusWatch.friend_words(_row())


func _winds() -> bool:
	return _stage == "cut"


func _place_now() -> int:
	return GusWaitsQuest.place_of(_row())


func _shortest() -> int:
	return GusWaitsQuest.LENGTHS - 1


func _order(place: int) -> float:
	return -(GusWaitsQuest.TURN + place)


func _rope_words() -> String:
	return GusWaitsQuest.rope_text(_row())
