class_name CoffeePour
extends BenchGame
## The Ice Point's shift game: Pour the Drink. One order is one game and one
## point per step on the ticket (ice, coffee, milk, syrup). The level rises in
## the cup; press once to stop it on the step's line. A pour within the
## tolerance of every line earns the tip. It plays with every minigame setting
## (Relaxed pours slower, Sharp faster); Off, and a skip, let Maple pour it: the
## base pay and no tip. The game keeps no record and does not teach a skill.

const CREAM: Color = Color("#F6ECD6")
const MINT: Color = Color("#8FD9B6")
const ORANGE: Color = Color(0.91, 0.53, 0.23)
const COFFEE: Color = Color("#5A3A26")
const MILK: Color = Color("#F2E6D0")
const SYRUP: Color = Color("#C9822B")
const ICE: Color = Color(0.82, 0.94, 1.0, 0.85)
const INK_ON_CREAM: Color = Color("#3B3226")
## A press this soon after a pour starts is not taken (a held key, a stray click).
const FIRST_PRESS_S: float = 0.12

var _order: Dictionary = {}
var _level: float = 0.0
var _levels: Array = []
var _seller_pours: bool = false


## The order to pour (CoffeeOrders.order), set before play().
func setup(order: Dictionary) -> void:
	_order = order


## The score of a pour `miss_ml` from its line: the whole 100 within the
## tolerance, 70 within twice it, then falling to 0.
static func point_score(miss_ml: float) -> int:
	var tolerance: float = float(CoffeeOrders.tolerance_ml())
	if miss_ml <= tolerance:
		return MinigameScore.MAX_SCORE
	if miss_ml <= tolerance * 2.0:
		return 70
	return clampi(roundi(70.0 - (miss_ml - tolerance * 2.0) * 2.0), 0, 70)


func game_name() -> String:
	return "Pour the Drink"


func skip_hint() -> String:
	return "%s/Skip lets Maple pour it."


func game_id() -> String:
	return MinigameScore.COFFEE_POUR


func point_count() -> int:
	return maxi((_order.get("steps", []) as Array).size(), 1)


func action_word() -> String:
	return "STOP"


## The level now, in mL.
func level() -> float:
	return _level


## The line the pour is aiming at, in mL.
func target() -> float:
	var steps: Array = _order.get("steps", [])
	return float(steps[clampi(_point, 0, steps.size() - 1)]["to_ml"]) if not steps.is_empty() else 0.0


## What goes on the till: the pour you made, or Maple's if the game was off or skipped.
func result_levels() -> Array:
	if _seller_pours or _levels.size() != (_order.get("steps", []) as Array).size():
		return CoffeeOrders.seller_pour(_order)
	return _levels.duplicate()


func _ready() -> void:
	super._ready()
	_scale.custom_minimum_size = Vector2(0, 300)


func play(share: float, mode: int, motion_seed: int, subject: String = "") -> void:
	_levels = []
	_level = 0.0
	_seller_pours = mode == MinigameSettings.Mode.OFF
	if _order.is_empty():
		return
	if _seller_pours:
		finished.emit(MinigameScore.SKIPPED)
		return
	super.play(share, mode, motion_seed, subject if subject != "" else str(_order.get("customer", "")))


func _start_point(index: int) -> void:
	_level = float(_levels[index - 1]) if index > 0 else 0.0
	var step: Dictionary = (_order["steps"] as Array)[index]
	_stage_label.text = "%s TO %d mL" % [str(step["what"]).to_upper(), int(step["to_ml"])]


func _point_hint() -> String:
	return "Press to stop the pour on the line."


func _step(seconds: float) -> void:
	_level = minf(_level + CoffeeOrders.rise_ml_s() * _speed * seconds, float(CoffeeOrders.cup_ml()))
	if _level >= float(CoffeeOrders.cup_ml()):
		_stop()


func _press_play() -> void:
	if _time >= FIRST_PRESS_S:
		_stop()


func _stop() -> void:
	_levels.append(_level)
	_point_done(point_score(absf(_level - target())))


func _point_done(point_score_value: int) -> void:
	super._point_done(point_score_value)
	if _stage == Stage.SETTLE:
		_stage_label.text = "%s POURED" % str(_order["steps"][_point]["what"]).to_upper()
	elif _stage == Stage.RESULT:
		var graded: Dictionary = CoffeeOrders.grade(_order, _levels)
		_stage_label.text = "POURED"
		_set_hint("You hit every line, so you get a full tip." if graded["in_spec"] \
			else ("You came close to the lines, so you get a small tip." if graded["close"] else "You missed the lines. They'll still pay for the drink."), false)


func _result_arm() -> float:
	return 0.5


# --- Drawing: the ticket on the left, the cup in the middle ----------------------------------

func _layer_color(what: String) -> Color:
	match what:
		"ice":
			return ICE
		"coffee":
			return COFFEE
		"milk":
			return MILK
		_:
			return SYRUP


func _draw_scale() -> void:
	if _order.is_empty():
		return
	var w: float = _scale.size.x
	var h: float = _scale.size.y
	_draw_ticket(Rect2(8.0, 8.0, minf(w * 0.46, 380.0), h - 16.0))
	_draw_cup(Rect2(w * 0.62, 12.0, minf(w * 0.3, 200.0), h - 24.0))


func _draw_ticket(box: Rect2) -> void:
	_scale.draw_rect(box, CREAM)
	_scale.draw_rect(box, MINT, false, 4.0)
	var font: Font = get_theme_default_font()
	var x: float = box.position.x + 14.0
	var y: float = box.position.y + 28.0
	_scale.draw_string(font, Vector2(x, y), "ORDER %d: %s" % [int(_order["number"]), str(_order["customer"]).to_upper()], HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 28.0, PhoneZoom.drawn(_scale, 20), INK_ON_CREAM)
	y += 26.0
	_scale.draw_string(font, Vector2(x, y), str(_order["drink"]), HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 28.0, PhoneZoom.drawn(_scale, 18), ORANGE)
	y += 12.0
	var said: String = '"%s"' % str(_order["line"])
	# Larger letters on a small screen can need a fourth line, and the steps move down for it.
	var words: int = PhoneZoom.drawn(_scale, 16)
	var lines: int = 3 if words == 16 else 4
	_scale.draw_multiline_string(font, Vector2(x, y + 14.0), said, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 28.0, words, lines, INK_ON_CREAM)
	y += 74.0 + font.get_height(words) * lines - font.get_height(16) * 3.0
	for i: int in (_order["steps"] as Array).size():
		var step: Dictionary = _order["steps"][i]
		var done: bool = i < _levels.size()
		var here: bool = i == _point and _stage != Stage.IDLE and not done
		var mark: String = "x " if done else (">" if here else "  ")
		_scale.draw_rect(Rect2(x, y - 12.0, 14.0, 14.0), _layer_color(str(step["what"])))
		_scale.draw_rect(Rect2(x, y - 12.0, 14.0, 14.0), INK_ON_CREAM, false, 1.5)
		_scale.draw_string(font, Vector2(x + 22.0, y), "%s%s  %d mL" % [mark, str(step["what"]).capitalize(), int(step["to_ml"])],
			HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 60.0, PhoneZoom.drawn(_scale, 18), ORANGE if here else INK_ON_CREAM)
		y += 24.0


## The cup is a clear tapered cup: the layers are drawn inside it, the lines are ticks at
## its side, and a mint straw leans out of the top.
func _draw_cup(box: Rect2) -> void:
	var cup: float = float(CoffeeOrders.cup_ml())
	var top_w: float = box.size.x
	var bottom_w: float = top_w * 0.68
	var mid_x: float = box.position.x + box.size.x * 0.5
	var bottom_y: float = box.end.y
	var top_y: float = box.position.y + 28.0
	var cup_h: float = bottom_y - top_y
	# A level's y, and the cup's edges at that y.
	var at_y := func(ml: float) -> float: return bottom_y - cup_h * clampf(ml / cup, 0.0, 1.0)
	var half_at := func(ml: float) -> float: return lerpf(bottom_w, top_w, clampf(ml / cup, 0.0, 1.0)) * 0.5
	# The straw first, so the cup is in front of its foot.
	_scale.draw_line(Vector2(mid_x + 10.0, bottom_y - 14.0), Vector2(mid_x + 34.0, box.position.y), MINT, 7.0)
	var from_ml: float = 0.0
	var steps: Array = _order["steps"]
	for i: int in steps.size():
		var upto: float = float(_levels[i]) if i < _levels.size() else (_level if i == _point and _stage != Stage.IDLE else from_ml)
		if upto <= from_ml:
			break
		var what: String = str(steps[i]["what"])
		var poly := PackedVector2Array([
			Vector2(mid_x - half_at.call(from_ml), at_y.call(from_ml)), Vector2(mid_x + half_at.call(from_ml), at_y.call(from_ml)),
			Vector2(mid_x + half_at.call(upto), at_y.call(upto)), Vector2(mid_x - half_at.call(upto), at_y.call(upto))])
		_scale.draw_colored_polygon(poly, _layer_color(what))
		if what == "ice":
			# Chunky cubes.
			var cube: float = 16.0
			var row_y: float = float(at_y.call(upto)) + 4.0
			while row_y < float(at_y.call(from_ml)) - cube:
				var x: float = mid_x - float(half_at.call(from_ml)) + 6.0 + fmod(row_y, 22.0)
				while x < mid_x + float(half_at.call(from_ml)) - cube - 4.0:
					_scale.draw_rect(Rect2(x, row_y, cube, cube), Color(1, 1, 1, 0.55), false, 2.0)
					x += cube + 12.0
				row_y += cube + 10.0
		elif what == "milk":
			_scale.draw_arc(Vector2(mid_x, float(at_y.call(upto)) + 12.0), 22.0, 0.2, 2.9, 12, Color(1, 1, 1, 0.7), 3.0)
		from_ml = upto
	var rim := PackedVector2Array([
		Vector2(mid_x - top_w * 0.5, top_y), Vector2(mid_x - bottom_w * 0.5, bottom_y),
		Vector2(mid_x + bottom_w * 0.5, bottom_y), Vector2(mid_x + top_w * 0.5, top_y)])
	_scale.draw_polyline(rim, Color(0.9, 0.97, 1.0, 0.9), 3.0)
	# A shine down the left side and a rounded lip, so it reads as a clear cup.
	_scale.draw_line(Vector2(mid_x - top_w * 0.5 + 14.0, top_y + 14.0), Vector2(mid_x - bottom_w * 0.5 + 12.0, bottom_y - 40.0), Color(1, 1, 1, 0.35), 6.0)
	_scale.draw_line(Vector2(mid_x - top_w * 0.5 - 5.0, top_y), Vector2(mid_x + top_w * 0.5 + 5.0, top_y), Color(0.9, 0.97, 1.0, 0.95), 6.0)
	# The line of the step now, with its name; the lines already done stay as faint ticks.
	var font: Font = get_theme_default_font()
	for i: int in steps.size():
		var line_ml: float = float(steps[i]["to_ml"])
		var line_y: float = at_y.call(line_ml)
		var now: bool = i == _point and _stage == Stage.PLAY
		var edge: float = half_at.call(line_ml)
		_scale.draw_line(Vector2(mid_x - edge - 8.0, line_y), Vector2(mid_x + edge + 8.0, line_y), ORANGE if now else Color(ORANGE, 0.4), 3.0 if now else 1.5)
		if now:
			_scale.draw_string(font, Vector2(mid_x + edge + 12.0, line_y + 6.0), "%d mL" % int(line_ml), HORIZONTAL_ALIGNMENT_LEFT, 90.0, PhoneZoom.drawn(_scale, 16), ORANGE)
