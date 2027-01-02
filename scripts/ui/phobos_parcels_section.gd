extends NearlySection
## The red parcel moves with the tray only after the strap is pulled tight.

const Q := preload("res://scripts/quest/phobos_parcels_quest.gd")
var elapsed := 0.0


func _row() -> Dictionary:
	return GameState.side_state[Q.ID]


func _can() -> Dictionary:
	return {}


func _process(delta: float) -> void:
	if _row().stage != "count":
		elapsed = 0.0
	elif not GameSettings.reduced_effects() and elapsed < Q.seconds(Q.tune().parcels_kg[0]):
		elapsed += delta
		_paper.queue_redraw()


func _picture() -> void:
	var row := _row()
	var d := Q.tune()
	var cycles: float = minf(d.cycles, elapsed * d.cycles / Q.seconds(d.parcels_kg[0]))
	var x := 165.0
	if row.stage == "count" and not GameSettings.reduced_effects():
		x += 28 * cos(TAU * cycles)
		_write(Vector2(165, 26), SP811.integer(floori(cycles)), PaperTheme.TEAL_INK, 20)
	_bar(Vector2(25, 122), Vector2(305, 122), P.WOOD_DARK, 11)
	for side: int in [-1, 1]:
		var post := 165 + side * 136
		_bar(Vector2(post, 120), Vector2(post, 65), P.WOOD, 11)
		var coil := PackedVector2Array()
		for i: int in 21:
			coil.append(Vector2(lerpf(post, x + side * 53, i / 20.0), 97 + sin(i * PI / 2) * 11))
		_paper.draw_polyline(coil, P.TEAL_DARK, 4, true)
	_bar(Vector2(x - 53, 98), Vector2(x + 53, 98), P.TEAL, 13)
	if row.stage == "sorted" and row.found:
		_paper.draw_circle(Vector2(x, 78), 14, P.TEAL_DARK, true, -1, true)
		_paper.draw_circle(Vector2(x - 4, 73), 4, Color.WHITE)
		return
	var tint := P.CORAL
	if row.stage in ["gold_test", "blue"]:
		tint = PaperTheme.BLUE
	elif row.stage == "gold":
		tint = P.GOLD
	elif row.stage in ["heavy", "blue_test"]:
		tint = P.STEEL
	_bar(Vector2(x - 14, 68), Vector2(x + 14, 68), tint, 48)
	_bar(Vector2(x - 35, 68), Vector2(x + 35, 68), P.CREAM, 7)
	_bar(Vector2(x, 44), Vector2(x, 91), P.CREAM, 7)
	if row.stage in ["", "loose", "rattle"]:
		_paper.draw_arc(Vector2(x, 86), 49, PI, TAU, 30, P.INK, 5, true)
	else:
		_bar(Vector2(x, 44), Vector2(x, 97), P.INK, 7)
		_bar(Vector2(x - 5, 70), Vector2(x + 5, 70), P.GOLD, 10)
