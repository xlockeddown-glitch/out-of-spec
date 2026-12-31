class_name CaratBeam
extends Control
## The carat balance as the player sees it: brass weights on the left pan, the stone on the right one,
## a pointer that hangs from the middle, and a rider that slides along the beam. These are plain stand-in shapes.

signal moved

const AREA := Vector2(548, 241)
const HUB := Vector2(274, 46)
const ARM: float = 196.0
const DROP: float = 108.0
const POINTER: float = 92.0
## The least lean keeps the smallest miss easy to see. After that it grows with the weight that is missing.
const LEAST_LEAN: float = 0.035
const MORE_LEAN: float = 0.17
const HALF_AT: float = 0.3
const LEAN_SPEED: float = 1.1

var rider: int = 0
var sliding: bool = false
var wet: bool = false
var brass: Array[int] = []
var picture: Texture2D
var known: bool = false
var lean: float = 0.0
var _shown: float = 0.0
var _dragging: bool = false


func _init() -> void:
	custom_minimum_size = AREA
	focus_mode = Control.FOCUS_ALL
	rider = CaratBalance.num("rider_low")
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


## `off` is how much too heavy the stone's side is, in carats. Zero is level.
func tip(off: float) -> void:
	lean = 0.0 if is_zero_approx(off) else signf(off) * (LEAST_LEAN + MORE_LEAN * absf(off) / (absf(off) + HALF_AT))
	if GameSettings.reduced_effects():
		_shown = lean
	queue_redraw()


func set_rider(value: int) -> void:
	var step: int = CaratBalance.num("rider_step")
	var next: int = clampi(roundi(float(value) / step) * step, CaratBalance.num("rider_low"), CaratBalance.num("rider_high"))
	if next != rider:
		rider = next
		moved.emit()
		queue_redraw()


func x_of(value: int) -> float:
	return remap(value, CaratBalance.num("rider_low"), CaratBalance.num("rider_high"), HUB.x - ARM, HUB.x + ARM)


func _value_at(x: float) -> int:
	return roundi(remap(x, HUB.x - ARM, HUB.x + ARM, CaratBalance.num("rider_low"), CaratBalance.num("rider_high")))


func _gui_input(event: InputEvent) -> void:
	if not sliding:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			grab_focus()
			set_rider(_value_at(event.position.x))
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		set_rider(_value_at(event.position.x))
		accept_event()


func _process(delta: float) -> void:
	if not is_equal_approx(_shown, lean):
		_shown = move_toward(_shown, lean, LEAN_SPEED * delta)
		queue_redraw()


func _draw() -> void:
	draw_style_box(ScopeTheme.box(NotebookPaper.PAPER.lightened(0.68), NotebookPaper.CLOTH_DARK if has_focus() else NotebookPaper.PAPER_EDGE,
			4 if has_focus() else 2, 16, 0), Rect2(Vector2.ZERO, size))
	var ink: Color = NotebookSticker.INK
	var gold: Color = ScopeTheme.GOLD
	# The post, and the mark the pointer rests on when the beam is level.
	draw_line(HUB, Vector2(HUB.x, AREA.y - 12), NotebookPaper.PAPER_EDGE, 12, true)
	draw_line(Vector2(HUB.x - 60, AREA.y - 11), Vector2(HUB.x + 60, AREA.y - 11), ScopeTheme.TERRA, 12, true)
	for tick: int in range(-3, 4):
		var way := Vector2.DOWN.rotated(-tick * 0.07)
		draw_line(HUB + way * (POINTER + 4), HUB + way * (POINTER + (18 if tick == 0 else 11)), ink, 4 if tick == 0 else 2, true)
	var along := Vector2.RIGHT.rotated(_shown)
	draw_line(HUB, HUB + Vector2.DOWN.rotated(_shown) * POINTER, ScopeTheme.CARD_ALERT, 4, true)
	draw_line(HUB - along * (ARM + 10), HUB + along * (ARM + 10), ScopeTheme.TERRA, 12, true)
	draw_circle(HUB, 11, gold, true, -1, true)
	_pan(HUB - along * ARM, true)
	_pan(HUB + along * ARM, false)
	if sliding:
		for mark: int in 11:
			var at: Vector2 = HUB + along * lerpf(-ARM, ARM, mark / 10.0)
			draw_line(at, at - Vector2(0, 11), ink, 2, true)
		var spot: Vector2 = HUB + along * (x_of(rider) - HUB.x)
		draw_colored_polygon(PackedVector2Array([spot + Vector2(0, -4), spot + Vector2(-13, -30), spot + Vector2(13, -30)]), ScopeTheme.TEAL)
		draw_circle(spot + Vector2(0, -30), 9, ScopeTheme.TEAL, true, -1, true)


func _pan(from: Vector2, left: bool) -> void:
	var ink: Color = NotebookSticker.INK
	# The stone hangs lower in the water, so it stays in the glass when the beam tips.
	var base: Vector2 = from + Vector2(0, DROP + (26.0 if wet and not left else 0.0))
	draw_line(from, base + Vector2(-46, 0), ink, 2, true)
	draw_line(from, base + Vector2(46, 0), ink, 2, true)
	if not left and wet:
		var glass := Rect2(HUB.x + ARM - 62, HUB.y + 54, 124, 128)
		draw_rect(glass, Color(ScopeTheme.TEAL, 0.28))
		draw_line(glass.position, glass.position + Vector2(glass.size.x, 0), ScopeTheme.TEAL, 3, true)
		draw_polyline(PackedVector2Array([glass.position - Vector2(0, 14), glass.position + Vector2(0, glass.size.y),
				glass.end, Vector2(glass.end.x, glass.position.y - 14)]), ink, 3, true)
	draw_line(base + Vector2(-48, 0), base + Vector2(48, 0), ScopeTheme.GOLD, 7, true)
	if left:
		var x: float = base.x - 44
		for tenths: int in brass:
			var tall: float = 12.0 + 3.2 * sqrt(tenths)
			var wide: float = 8.0 + 0.9 * sqrt(tenths)
			draw_rect(Rect2(x, base.y - 4 - tall, wide, tall), ScopeTheme.AMBER)
			draw_rect(Rect2(x, base.y - 4 - tall, wide, tall), ink, false, 1.5)
			x += wide + 1.0
	elif known:
		draw_rect(Rect2(base.x - 12, base.y - 32, 24, 28), ScopeTheme.AMBER)
		draw_rect(Rect2(base.x - 12, base.y - 32, 24, 28), ink, false, 1.5)
	elif picture != null:
		draw_texture_rect(picture, Rect2(base.x - 29, base.y - 58, 58, 58), false)
