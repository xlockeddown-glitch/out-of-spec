extends Control
## The drop pole, top to bottom, with a bell at every meter. The sheet falls in real time and each
## bell shows its seconds once the sheet has passed it.
const TOP := 20.0
const METER := 27.0
const POLE_X := 150.0
const SHEET_X := 72.0

var _seconds := 0.0
var _dropped := false
var _scoops := -1
var _seen := false
var _motion: Tween


func _ready() -> void:
	custom_minimum_size = Vector2(238, 196)
	mouse_filter = MOUSE_FILTER_IGNORE
	GameState.side_changed.connect(_refresh)
	GameSettings.bus().reduced_effects_changed.connect(_refresh.unbind(1))
	_refresh()


func _refresh() -> void:
	var row: Dictionary = GameState.side_state[Bed114Quest.ID]
	var scoops: int = Bed114Quest.scoops_of(row)
	var dropped: bool = row.stage in ["count", "told", "chosen"] or (row.stage in ["bells", "beans"] and bool(row.found & Bed114Quest.DROPPED))
	if _seen and dropped == _dropped and scoops == _scoops and not GameSettings.reduced_effects():
		return
	var falls: bool = _seen and dropped and not _dropped and scoops == _scoops and not GameSettings.reduced_effects()
	_seen = true
	_dropped = dropped
	_scoops = scoops
	if _motion:
		_motion.kill()
	var down: float = Bed114Quest.bell_s(scoops, Bed114Quest.tune().bells)
	if falls:
		_motion = create_tween()
		_motion.tween_method(_fall, 0.0, down, down)
	else:
		_fall(down if dropped else 0.0)


func _fall(seconds: float) -> void:
	_seconds = seconds
	queue_redraw()


func _draw() -> void:
	var bells: int = Bed114Quest.tune().bells
	var font := get_theme_default_font()
	draw_set_transform(Vector2((size.x - 238) * 0.5, (size.y - 196) * 0.5))
	var ground := TOP + bells * METER + 9.0
	draw_line(Vector2(4, ground), Vector2(234, ground), PaperTheme.MUTED, 3)
	draw_line(Vector2(POLE_X, TOP - 12), Vector2(POLE_X, ground), PaperTheme.RUST_INK, 7)
	draw_line(Vector2(SHEET_X, TOP - 12), Vector2(POLE_X, TOP - 12), PaperTheme.RUST_INK, 5)
	for i: int in range(1, bells + 1):
		var y := TOP + i * METER
		var rung: bool = _dropped and _seconds >= Bed114Quest.bell_s(_scoops, i) - 0.005
		draw_line(Vector2(POLE_X, y - 8), Vector2(POLE_X - 15, y - 8), PaperTheme.INK, 3)
		var bell := Vector2(POLE_X - 15, y)
		draw_colored_polygon([bell + Vector2(-4, -7), bell + Vector2(4, -7), bell + Vector2(8, 5), bell + Vector2(-8, 5)],
			PaperTheme.RUST_INK if rung else PaperTheme.MUTED)
		draw_circle(bell + Vector2(0, 7), 2.5, PaperTheme.INK)
		draw_string(font, Vector2(POLE_X + 12, y + 6), SP811.number(Bed114Quest.bell_s(_scoops, i), 2) + " s" if rung else SP811.integer(i) + " m",
			HORIZONTAL_ALIGNMENT_LEFT, 76, 19, PaperTheme.INK if rung else PaperTheme.MUTED)
	_sheet(Vector2(SHEET_X, TOP + minf(Bed114Quest.fallen_m(Bed114Quest.load_kg(_scoops), _seconds), bells) * METER))


## The sheet spread wide, with its bag at `at`. The bag is rounder with more beans in it.
func _sheet(at: Vector2) -> void:
	var full: float = 5.0 + 5.0 * sqrt(float(_scoops) / Bed114Quest.tune().most)
	var open: bool = _seconds > 0.0
	var wide := 46.0 if open else 20.0
	var edge := at + Vector2(0, -17)
	var shape := PackedVector2Array()
	for i: int in 17:
		var along := i / 8.0 - 1.0
		shape.append(edge + Vector2(along * wide, -14.0 * (1.0 - along * along)))
	for i: int in 9:
		var along := 1.0 - i / 4.0
		shape.append(edge + Vector2(along * wide, 3.0 if i % 2 == 0 else -2.0))
	for side: float in [-1.0, 1.0]:
		draw_line(edge + Vector2(side * wide * 0.9, 0), at + Vector2(0, -6), PaperTheme.MUTED, 2)
	draw_colored_polygon(shape, PaperTheme.INK)
	draw_circle(at, full, PaperTheme.TEAL_INK)
	draw_line(at + Vector2(-4, -full), at + Vector2(4, -full), PaperTheme.RUST_INK, 4)
