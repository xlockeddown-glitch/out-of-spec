extends Control
## Posy's distance stick (slice 1122): the pod between the two sliding wires, then the pod from twice as far
## away, and then her mitten and the parachute seen from the side. The pod and the wires share one scale.
const CM := 7.4
const MID := 119.0
const STICK := 158.0
const Stick := preload("res://scripts/world/distance_stick.gd")

var _gap := 0.0
var _motion: Tween


func _ready() -> void:
	custom_minimum_size = Vector2(238, 196)
	mouse_filter = MOUSE_FILTER_IGNORE
	_gap = GameState.side_state[CloudQuest.ID].value
	GameState.side_changed.connect(_refresh)


func _refresh() -> void:
	var row: Dictionary = GameState.side_state[CloudQuest.ID]
	if _motion:
		_motion.kill()
	if row.stage != "asked" or GameSettings.reduced_effects():
		_slide(row.value)
		return
	_motion = create_tween()
	_motion.tween_method(_slide, _gap, float(row.value), 0.15)


func _slide(gap: float) -> void:
	_gap = gap
	queue_redraw()


func _draw() -> void:
	var row: Dictionary = GameState.side_state[CloudQuest.ID]
	draw_set_transform(Vector2((size.x - 238) * 0.5, (size.y - 196) * 0.5))
	match row.stage:
		"", "told", "chosen":
			_from_the_side(row.stage != "")
		"asked":
			_pod(CloudQuest.pod_cm() * CM)
			_wires(_gap)
		"fits":
			_pod(CloudQuest.pod_cm() * CM)
			_wires(CloudQuest.pod_cm())
		"half":
			_from_the_side(false)


func _text(at: Vector2, words: String, tint: Color = PaperTheme.INK) -> void:
	draw_string(get_theme_default_font(), at - Vector2(70, 0), words, HORIZONTAL_ALIGNMENT_CENTER, 140, 18, tint)


## A round-topped pod with its window and stripe, `wide` pixels across.
func _pod(wide: float) -> void:
	var high := wide * 0.86
	var foot := 140.0
	draw_rect(Rect2(0, foot - 6, 238, 8), PaperTheme.RUST_INK.lightened(0.35))
	var shape := StyleBoxFlat.new()
	shape.bg_color = Stick.CREAM
	shape.border_color = PaperTheme.MUTED
	shape.set_border_width_all(2)
	shape.set_corner_radius_all(int(wide * 0.12))
	shape.corner_radius_top_left = int(wide * 0.42)
	shape.corner_radius_top_right = int(wide * 0.42)
	draw_style_box(shape, Rect2(MID - wide * 0.5, foot - high, wide, high))
	draw_rect(Rect2(MID - wide * 0.5 + 2, foot - high * 0.3, wide - 4, high * 0.12), Stick.TERRACOTTA)
	draw_circle(Vector2(MID, foot - high * 0.62), wide * 0.15, Stick.BLUE)
	draw_arc(Vector2(MID, foot - high * 0.62), wide * 0.15, 0, TAU, 28, PaperTheme.MUTED, 3)


func _wires(gap: float) -> void:
	draw_line(Vector2(3, STICK), Vector2(235, STICK), Stick.WOOD, 9)
	for i: int in 16:
		draw_line(Vector2(MID + (i - 7.5) * 2 * CM, STICK - 4), Vector2(MID + (i - 7.5) * 2 * CM, STICK), Stick.LINE, 1)
	for side: float in [-0.5, 0.5]:
		var x := MID + side * gap * CM
		draw_line(Vector2(x, 8), Vector2(x, STICK), PaperTheme.TEAL_INK, 2)
		draw_circle(Vector2(x, STICK), 7, PaperTheme.TEAL_INK)
	_text(Vector2(MID, 190), SP811.integer(roundi(gap)) + " cm", PaperTheme.TEAL_INK)


## Her eye, the mitten and the parachute, with the two lines of sight that touch both. Not to scale.
func _from_the_side(known: bool) -> void:
	var eye := Vector2(16, 84)
	var t := CloudQuest.tune()
	for way: float in [-1.0, 1.0]:
		draw_line(eye, Vector2(206, 84 + way * 66), PaperTheme.TEAL_INK, 2)
	draw_circle(eye, 9, PaperTheme.INK)
	draw_circle(eye + Vector2(3, 0), 4, Stick.LINE)
	# The mitten fills the gap between the lines: 66 over 190 of the way out, on both sides.
	var at := 74.0
	var half := (at - eye.x) * 66.0 / 190.0
	var mitten := StyleBoxFlat.new()
	mitten.bg_color = Stick.TERRACOTTA
	mitten.set_corner_radius_all(8)
	draw_style_box(mitten, Rect2(at - 8, 84 - half, 16, half * 2))
	for i: int in 7:
		draw_circle(Vector2(208 + sin(i / 6.0 * PI) * 9, 84 - 55 + i * 55 / 3.0), 11, Stick.WHITE)
	_text(Vector2(at, 84 - half - 10), SP811.integer(t.mitten_cm) + " cm", Stick.TERRACOTTA)
	_text(Vector2(198, 14), SP811.integer(t.chute_m) + " m")
	draw_line(Vector2(eye.x, 146), Vector2(at, 146), PaperTheme.MUTED, 2)
	_text(Vector2(50, 166), SP811.integer(t.arm_cm) + " cm", PaperTheme.MUTED)
	draw_line(Vector2(eye.x, 173), Vector2(206, 173), PaperTheme.RUST_INK, 2)
	_text(Vector2(136, 193), SP811.integer(roundi(CloudQuest.far_m())) + " m" if known else "?", PaperTheme.RUST_INK)
