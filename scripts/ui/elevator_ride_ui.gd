class_name ElevatorRideUI
extends CanvasLayer
## The ride to the top (slice 538a) as this player sees it, over the room, after the night. It only
## shows: nothing waits for it, and what Merritt says is at the lever afterwards too.
## Timings, sizes and colors are [PLACEHOLDER].

const SECONDS: float = 40.0
## The picture is drawn in this space and shown WIDE across. It still fits the smallest screen.
const DRAWN := Vector2(900.0, 400.0)
const WIDE: float = 1260.0
## The car is at the doors, and the last of her words is said.
const DOORS_S: float = 33.0
## Until then a second press on "Doze off here" is not taken for a skip.
const SKIP_FROM_S: float = 0.6
const WORDS_AT: Array[float] = [1.0, 7.5, 15.5, 26.5, DOORS_S]

## The height the car started from, and whether Merritt tells it: only on the first ride up.
var from_m: float = 0.0
var story: bool = false
var age: float = 0.0
var height_m: float = 0.0
var skip: Button
var words: Label
var _lines: Array = []
var _height: Label
var _picture: Control
var _blocked_before: bool
var _focus_before: Control


static func open_over(scene: WalkAreaScene, from_height: float, told: bool) -> ElevatorRideUI:
	var ride := ElevatorRideUI.new()
	ride.from_m = from_height
	ride.story = told
	scene.add_child(ride)
	return ride


func _ready() -> void:
	layer = 95
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = Color("#10161f")
	shade.theme = ScopeTheme.theme()
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	column.custom_minimum_size.x = WIDE
	center.add_child(column)
	_height = PlanBoardUI._label("", ScopeTheme.AMBER, 40)
	_height.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_height)
	_picture = Control.new()
	_picture.custom_minimum_size = DRAWN * (WIDE / DRAWN.x)
	_picture.clip_contents = true
	_picture.draw.connect(_paint)
	column.add_child(_picture)
	words = PlanBoardUI._label("", ScopeTheme.INK, 42 if PhoneZoom.key_height() > 0.0 else 28)
	words.custom_minimum_size.y = 128 if PhoneZoom.key_height() > 0.0 else 88  # Two lines, so that the picture never moves.
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	column.add_child(words)
	skip = PlanBoardUI._button(ElevatorTop.line("skip"))
	skip.theme_type_variation = ScopeTheme.PHONE_KEY
	skip.custom_minimum_size = Vector2(200, maxf(46.0, PhoneZoom.key_height()))
	if PhoneZoom.key_height() > 0.0:
		skip.add_theme_font_size_override(&"font_size", 42)
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	skip.pressed.connect(_skip)
	# The only button: no arrow, stick or Tab reaches what lies under the picture.
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		skip.set_focus_neighbor(side, ^".")
	skip.focus_next = ^"."
	skip.focus_previous = ^"."
	column.add_child(skip)
	_lines = ElevatorTop.said() if story else []
	_show_at(0.0)
	skip.grab_focus()


func _process(delta: float) -> void:
	_show_at(age + delta)
	if age >= SECONDS:
		queue_free()


func _skip() -> void:
	if age >= SKIP_FROM_S:
		queue_free()


func _show_at(seconds: float) -> void:
	age = seconds
	height_m = lerpf(from_m, ElevatorCase.height_of(ElevatorCase.TOP), smoothstep(0.0, DOORS_S, age))
	_height.text = ElevatorPage.m_text(roundi(height_m))
	var index: int = WORDS_AT.bsearch(age, false) - 1
	words.text = PlayerText.glue(_lines[index]) if index >= 0 and index < _lines.size() else ""
	_picture.queue_redraw()


## The land stays put. Each ledge is set by its measured height.
func _paint() -> void:
	_picture.draw_set_transform(Vector2.ZERO, 0.0, _picture.size / DRAWN)
	var size: Vector2 = DRAWN
	var dawn: float = smoothstep(SECONDS * 0.25, DOORS_S, age)
	var ground: float = size.y - 40.0
	_horizon(size, ground, dawn)
	var rise: float = ground - 62.0
	var x: float = size.x * 0.38
	var top_m: float = ElevatorCase.height_of(ElevatorCase.TOP)
	var brass := Color("#d3a55e")
	for side: float in [-1.0, 1.0]:
		var rail: float = x + side * 38.0
		_picture.draw_line(Vector2(rail, 6.0), Vector2(rail, ground), Color("#372b38"), 8.0)
		_picture.draw_line(Vector2(rail, 6.0), Vector2(rail, ground), brass, 3.0)
	for place: String in ElevatorCase.FLOORS:
		var y: float = ground - rise * ElevatorCase.height_of(place) / top_m
		_picture.draw_line(Vector2(x - 62, y), Vector2(x - 38, y + 14), brass, 3.0)
		_picture.draw_rect(Rect2(x - 90, y - 4, 52, 5), brass)
		_picture.draw_circle(Vector2(x - 82, y - 10), 4.0, Color("#ffe8a5"))
	var foot: float = ground - rise * height_m / top_m
	_picture.draw_line(Vector2(x, 0), Vector2(x, foot - 44), Color("#382a32"), 3.0)
	_cabin(Vector2(x, foot), smoothstep(DOORS_S, DOORS_S + 2.0, age))


func _horizon(size: Vector2, ground: float, dawn: float) -> void:
	var high := Color("#0e1329").lerp(Color("#355f99"), dawn)
	var low := Color("#47304b").lerp(Color("#b1e1fc"), dawn)
	for band: int in 64:
		var y: float = band / 64.0
		_picture.draw_rect(Rect2(0, y * ground, size.x, ground / 64.0 + 1), high.lerp(low, y))
	# Keep the stars in the same places without touching the farm's random stream.
	for i: int in 56:
		var at := Vector2(fposmod(i * 347.1, size.x), fposmod(i * i * 43.7, ground * 0.85))
		_picture.draw_circle(at, 1.0 + (i % 3) * 0.4, Color(0.9, 0.94, 1.0, 1.0 - dawn))
	var sun := Vector2(size.x * 0.76, ground + 32.0 - 120.0 * dawn)
	for radius: float in [110.0, 76.0, 48.0, 32.0]:
		_picture.draw_circle(sun, radius, Color(0.65, 0.88, 1.0, 0.16 * dawn))
	_picture.draw_circle(sun, 23.0, Color("#e2f6ff"))
	# Layers of the canyon seen against the blue light.
	for ridge: int in 3:
		var edge := PackedVector2Array([Vector2(0, size.y)])
		for step: int in 61:
			var x: float = step * size.x / 60.0
			var crest: float = 13.0 * sin(0.32 * step + ridge) + 6.0 * cos(step * 0.88 + ridge)
			edge.append(Vector2(x, ground - 43.0 + 27.0 * ridge + crest))
		edge.append(size)
		var tint := Color("#37263b").lerp(Color("#b46c58"), dawn)
		_picture.draw_colored_polygon(edge, tint.darkened(0.23 * ridge))


## A brass frame, two small silhouettes at the lit doors, then the doors part.
func _cabin(at: Vector2, opened: float) -> void:
	var dark := Color("#392937")
	var trim := Color("#f1c377")
	_picture.draw_rect(Rect2(at + Vector2(-32, -50), Vector2(64, 50)), dark)
	_picture.draw_rect(Rect2(at + Vector2(-29, -47), Vector2(58, 44)), Color("#ffd995"))
	for side: float in [-1.0, 1.0]:
		var head: Vector2 = at + Vector2(10 * side, -25 - 2 * side)
		_picture.draw_circle(head, 8.0, dark)
		_picture.draw_circle(head + Vector2.DOWN * 15, 10.0, dark)
		var edge: float = at.x + side * (14.5 + opened * 15.0)
		_picture.draw_rect(Rect2(edge - 14.5, at.y - 15, 29, 13), Color("#975342"))
		_picture.draw_line(Vector2(edge, at.y - 45), Vector2(edge, at.y - 15), trim, 2.0)
		_picture.draw_line(Vector2(edge - side * 14, at.y - 46), Vector2(edge - side * 14, at.y - 3), dark, 2.0)
	_picture.draw_rect(Rect2(at + Vector2(-35, -52), Vector2(70, 5)), trim)
	_picture.draw_rect(Rect2(at + Vector2(-35, -4), Vector2(70, 4)), trim)


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_skip()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
