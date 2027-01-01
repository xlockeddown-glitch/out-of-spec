extends Control
## A centimeter in the tank is one drawing unit. Lift the far end around the near foot.
const RIM := ScopeTheme.AMBER
const WATER := RiverPumpSite.WATER_COLOR
const FOAM := ShowpieceArt.WATER_RIM
var _lift := 0.0
var _goal := 0.0
var _stage := ""
var _jack := false
var _blind := false
var _motion: Tween

func _ready() -> void:
	custom_minimum_size = Vector2(228, 176)
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	GameState.side_changed.connect(_refresh)
	GameSettings.bus().reduced_effects_changed.connect(_refresh.unbind(1))
	_refresh()

func _refresh() -> void:
	var row: Dictionary = GameState.side_state[TankQuest.ID]
	var stage: String = row.stage
	var jack: bool = stage == "why" and row.found & (TankQuest.READY | TankQuest.CRANKED)
	var lift := TankQuest.rise() if stage in ["jacked", "chosen"] else TankQuest.lift(row)
	_blind = TankQuest.blind(row)
	if stage == _stage and jack == _jack and lift == _goal and not GameSettings.reduced_effects():
		queue_redraw()
		return
	if _motion:
		_motion.kill()
	if _stage == "why" and lift != _lift and not GameSettings.reduced_effects():
		_motion = create_tween()
		_motion.tween_method(_raise, _lift, lift, minf(1.2, absf(lift - _lift) * 0.12)).set_trans(Tween.TRANS_SINE)
	else:
		_raise(lift)
	_goal = lift
	_stage = stage
	_jack = jack

## A friend can walk up or away without any news from the farm.
func _process(_delta: float) -> void:
	if _stage == "why" and TankQuest.blind(GameState.side_state[TankQuest.ID]) != _blind:
		_blind = not _blind
		queue_redraw()

func _raise(cm: float) -> void:
	_lift = cm
	queue_redraw()

func _draw() -> void:
	var t := TankQuest.tune()
	var span: float = t.length_m * 100.0
	var fall := TankQuest.rise() - _lift
	var near_cm: float = t.near_cm + _lift * 0.5
	var far_cm: float = t.far_cm - _lift * 0.5
	var water := 116.0 - near_cm
	var left := Vector2(0, water + near_cm)
	var right := Vector2(span, water + far_cm)
	var wall := Vector2.UP * 76
	if _blind:  # Down by the far leg there is only the jack and the underside of the tank.
		draw_set_transform(Vector2(size.x * 0.56, size.y - 20) - Vector2(span - 20, 146) * 2.0, 0, Vector2.ONE * 2.0)
	else:
		draw_set_transform((size - Vector2(span, 176)) * 0.5, 0)
	# The waterline stays horizontal as both depths change.
	draw_colored_polygon([left, left + wall, right + wall, right], ScopeTheme.GLASS_DEEP)
	if not _blind:
		draw_colored_polygon([left, Vector2(0, water), Vector2(span, water), right], WATER)
		draw_line(Vector2(0, water), Vector2(span, water), FOAM, 4)
	for foot: Vector2 in [left, right]:
		draw_line(foot, foot + Vector2.DOWN * 26, RIM, 12)
		draw_line(foot + Vector2(-11, 26), foot + Vector2(11, 26), RIM, 6)
	draw_line(Vector2(-13, 146), Vector2(span + 13, 146), ScopeTheme.INK_MUTED, 3)
	if _jack or (_stage == "jacked" and fall > 0):
		var top := right + Vector2(-38, 2)
		var bottom := Vector2(top.x, 144)
		var arm := Vector2(15 - _lift * 0.4, 0)
		var mid := (top + bottom) * 0.5
		draw_polyline([top, mid + arm, bottom, mid - arm, top], ScopeTheme.TEAL, 4, true)
		draw_line(bottom - arm, bottom + arm, ScopeTheme.TEAL, 4)
		draw_line(mid - arm * 2, mid + arm, ScopeTheme.INK, 2)
	if is_equal_approx(fall, 0):
		draw_rect(Rect2(span - 14, 145, 28, 10), ScopeTheme.INK)
	draw_polyline([left, left + wall, right + wall, right, left], RIM, 6, true)
	draw_line(left + wall + Vector2(-6, 0), right + wall + Vector2(6, 0), ScopeTheme.INK, 6, true)
	for side: int in 2:
		if _blind or _stage == "" or (side == 1 and _stage in ["asked", "dry"]):
			continue
		var cm := far_cm if side else near_cm
		var x := span - 9 if side else 9.0
		draw_line(Vector2(x, water), Vector2(x, water + cm), ScopeTheme.INK, 3)
		for y: float in [water, water + cm]:
			draw_line(Vector2(x - 4, y), Vector2(x + 4, y), ScopeTheme.INK, 3)
		draw_string(get_theme_default_font(), Vector2(x - 85 if side else x + 5, water + 29),
			TankQuest.cm(snappedf(cm, 0.5)) + " cm", HORIZONTAL_ALIGNMENT_CENTER, 80, 20, Color.WHITE)
