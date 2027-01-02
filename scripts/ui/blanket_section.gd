extends Control
## The supper blanket from above (slice 1123): four pegs, the sides with their lengths, the two tapes from
## corner to corner and the blanket they have to fit. Everything here is drawn at one scale.
const METER := 36.0
const MID := Vector2(119, 92)
const Blanket := preload("res://scripts/world/supper_blanket.gd")

var _lean := 0.0
var _motion: Tween


func _ready() -> void:
	custom_minimum_size = Vector2(238, 196)
	mouse_filter = MOUSE_FILTER_IGNORE
	GameState.side_changed.connect(_refresh)
	_lean = _wanted()


func _wanted() -> float:
	var row: Dictionary = GameState.side_state[BlanketQuest.ID]
	return row.value if row.stage == "leans" else float(BlanketQuest.tune().start_deg) if row.stage in ["", "asked"] else 0.0


func _refresh() -> void:
	if _motion:
		_motion.kill()
	if GameSettings.reduced_effects() or GameState.side_state[BlanketQuest.ID].stage != "leans":
		_turn(_wanted())
		return
	_motion = create_tween()
	_motion.tween_method(_turn, _lean, _wanted(), 0.15)


func _turn(lean: float) -> void:
	_lean = lean
	queue_redraw()


func _text(at: Vector2, words: String, tint: Color) -> void:
	var font := get_theme_default_font()
	draw_string_outline(font, at - Vector2(50, -6), words, HORIZONTAL_ALIGNMENT_CENTER, 100, 18, 6, Color.WHITE)
	draw_string(font, at - Vector2(50, -6), words, HORIZONTAL_ALIGNMENT_CENTER, 100, 18, tint)


func _draw() -> void:
	var row: Dictionary = GameState.side_state[BlanketQuest.ID]
	draw_set_transform(Vector2((size.x - 238) * 0.5, (size.y - 196) * 0.5))
	if row.stage == "square" and row.found & BlanketQuest.SLIP_YES:
		_wide_and_narrow()
		return
	var t := BlanketQuest.tune()
	var fits: bool = is_zero_approx(_lean)
	_blanket(Vector2(t.long_m, t.short_m) * METER, 1.0 if fits else 0.55)
	var at: Array[Vector2] = []
	for peg: Vector2 in BlanketQuest.pegs(_lean):
		at.append(MID + peg * METER)
	if row.stage in ["sewed", "told", "chosen"]:
		_middle_patch()
	else:
		for i: int in 4:
			draw_line(at[i], at[(i + 1) % 4], PaperTheme.INK, 2)
	if row.stage in ["leans", "square"]:
		var tapes := BlanketQuest.tapes_m(_lean)
		for i: int in 2:
			var tint: Color = PaperTheme.TEAL_INK if i == 0 else PaperTheme.RUST_INK
			draw_line(at[i], at[i + 2], tint, 3)
			# Each number sits under the near end of its own tape, off the pattern.
			_text(at[i] + Vector2(24 - 48 * i, 18), SP811.number(tapes[i], 2) + " m", tint)
	elif row.stage in ["", "asked"]:
		_text((at[0] + at[1]) * 0.5 + Vector2(0, 16), SP811.number(t.long_m, 1) + " m", PaperTheme.INK)
		_text((at[2] + at[3]) * 0.5 - Vector2(0, 14), SP811.number(t.long_m, 1) + " m", PaperTheme.INK)
		for side: Array in [[1, 2, -30], [3, 0, 30]]:
			_text((at[side[0]] + at[side[1]]) * 0.5 + Vector2(side[2], 0), SP811.number(t.short_m, 1) + " m", PaperTheme.INK)
	for spot: Vector2 in at:
		draw_circle(spot, 7, Blanket.LINE)
		draw_circle(spot, 5, Blanket.TERRACOTTA)


func _blanket(wide: Vector2, strong: float) -> void:
	var corner := MID - wide * 0.5
	var cell := Vector2(wide.x / Blanket.ACROSS, wide.y / Blanket.DEEP) * 2.0
	for j: int in Blanket.DEEP / 2:
		for i: int in Blanket.ACROSS / 2:
			draw_rect(Rect2(corner + Vector2(i, j) * cell, cell), Color(Blanket.pattern(j * 2, i * 2).darkened(0.3), strong))
	for x: float in [wide.x / 3.0, wide.x / 1.5]:
		draw_dashed_line(corner + Vector2(x, 0), corner + Vector2(x, wide.y), Blanket.THREAD, 2, 5)
	draw_dashed_line(corner + Vector2(0, wide.y / 2.0), corner + Vector2(wide.x, wide.y / 2.0), Blanket.THREAD, 2, 5)


func _middle_patch() -> void:
	draw_rect(Rect2(MID - Vector2(28, 19), Vector2(56, 38)), Blanket.SHEET)
	draw_rect(Rect2(MID - Vector2(28, 19), Vector2(56, 38)), Blanket.THREAD, false, 2)
	draw_string(get_theme_default_font(), MID + Vector2(-28, 8), SP811.integer(114), HORIZONTAL_ALIGNMENT_CENTER, 56, 22, Blanket.BLUE.darkened(0.35))


## Two equal tapes again, but this one is wide at the bottom and narrow at the top.
func _wide_and_narrow() -> void:
	var at: Array[Vector2] = [MID + Vector2(-100, 60), MID + Vector2(100, 60), MID + Vector2(52, -60), MID + Vector2(-52, -60)]
	draw_colored_polygon(PackedVector2Array(at), Color(Blanket.BLUE, 0.35))
	for i: int in 4:
		draw_line(at[i], at[(i + 1) % 4], PaperTheme.INK, 2)
	var long: float = at[0].distance_to(at[2]) / METER
	for i: int in 2:
		var tint: Color = PaperTheme.TEAL_INK if i == 0 else PaperTheme.RUST_INK
		draw_line(at[i], at[i + 2], tint, 3)
		_text(at[i] + Vector2(24 - 48 * i, 18), SP811.number(long, 2) + " m", tint)
	for spot: Vector2 in at:
		draw_circle(spot, 7, Blanket.LINE)
		draw_circle(spot, 5, Blanket.TERRACOTTA)
