extends NearlySection
## Same scale for the hoop and every tape reading, including a failed fit.

const Q := preload("res://scripts/quest/polar_balloon_quest.gd")


func _row() -> Dictionary:
	return GameState.side_state[Q.ID]


func _can() -> Dictionary:
	return {}


func _picture() -> void:
	var row := _row()
	var d := Q.tune()
	var porch: bool = row.stage in ["wait", "cold", "photo"] or (row.stage == "size" and row.found & Q.HINT)
	var at := Vector2(165, 72)
	var cm: float = d.trial_cm
	if row.stage in ["", "pump"]:
		cm = 0
	elif row.stage == "cold":
		cm = Q.cooled(cm)
	elif row.stage == "photo" or (row.stage == "size" and row.found & Q.HINT):
		cm = 0 if row.value > d.door_cm else Q.cooled(row.value)
	var scale_px := 51.0 / d.hoop_cm
	var hoop := at if porch else Vector2(257, 72)
	if not porch:
		at.x = 85
	_paper.draw_arc(hoop, 54, 0, TAU, 64, P.TEAL_DARK, 6, true)
	_bar(at, at + Vector2(0, 65), P.WOOD_DARK, 2)
	if cm == 0:
		_bar(at + Vector2(-10, 20), at + Vector2(1, 36), P.CORAL, 24)
		return
	var radius := cm * scale_px
	_paper.draw_circle(at, radius, P.CORAL, true, -1, true)
	_paper.draw_arc(at, radius * 0.78, 3.7, 4.35, 16, P.CREAM, 5, true)
	_bar(at + Vector2(-4, radius + 3), at + Vector2(4, radius + 3), P.CORAL, 5)
	if row.stage in ["carry", "cold", "size", "photo"]:
		_bar(at - Vector2(radius, 0), at + Vector2(radius, 0), P.CREAM, 22)
		_write(at + Vector2(0, 6), SP811.integer(roundi(cm)) + " cm", P.INK, 16)
