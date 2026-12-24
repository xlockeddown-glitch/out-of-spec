class_name ElevatorRideUI
extends CanvasLayer
## The ride to the top (slice 538a) as this player sees it, over the room, after the night. It only
## shows: nothing waits for it, and what Merritt says is at the lever afterwards too.
## Timings, sizes and colors are [PLACEHOLDER].

const SECONDS: float = 40.0
## The car is at the doors, and the last of her words is said.
const DOORS_S: float = 33.0
const WORDS_AT: Array[float] = [1.0, 8.5, 17.0, 25.0, DOORS_S]
## Skip does nothing before this: a second press on "Doze off here" must not take the ride away.
const ARM_S: float = 0.6

## The height the car started from, and whether Merritt tells it: only on the first ride up.
var from_m: float = 0.0
var story: bool = false
var age: float = 0.0
var height_m: float = 0.0
var skip: Button
var words: Label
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
	column.custom_minimum_size.x = 900
	center.add_child(column)
	_height = PlanBoardUI._label("", ScopeTheme.AMBER, 40)
	_height.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_height)
	_picture = Control.new()
	_picture.custom_minimum_size = Vector2(900, 400)
	_picture.draw.connect(_paint)
	column.add_child(_picture)
	words = PlanBoardUI._label("", ScopeTheme.INK, 24)
	words.custom_minimum_size.y = 108  # Three lines, so that the picture never moves.
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	column.add_child(words)
	skip = PlanBoardUI._button(ElevatorTop.line("skip"))
	skip.theme_type_variation = ScopeTheme.PHONE_KEY
	skip.custom_minimum_size = Vector2(200, 46)
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	skip.pressed.connect(_skip)
	column.add_child(skip)
	_show_at(0.0)
	skip.grab_focus()


func _process(delta: float) -> void:
	_show_at(age + delta)
	if age >= SECONDS:
		queue_free()


func _show_at(seconds: float) -> void:
	age = seconds
	height_m = lerpf(from_m, ElevatorCase.height_of(ElevatorCase.TOP), smoothstep(0.0, DOORS_S, age))
	_height.text = ElevatorPage.m_text(roundi(height_m))
	if story:
		var said: Array = ElevatorTop.said()
		for at: int in mini(said.size(), WORDS_AT.size()):
			if age >= WORDS_AT[at]:
				words.text = PlayerText.glue(str(said[at]))
	_picture.queue_redraw()


## A shaft with five ledges nobody calls out, the car on its way up, and night turning to a blue
## dawn with a small blue sun.
func _paint() -> void:
	var size: Vector2 = _picture.size
	var dawn: float = smoothstep(SECONDS * 0.25, DOORS_S, age)
	var sky := Color("#121a2e").lerp(Color("#6b9fd0"), dawn)
	_picture.draw_rect(Rect2(Vector2.ZERO, size), sky)
	var ground: float = size.y - 40.0
	var sun := Vector2(size.x * 0.76, ground + 30.0 - 120.0 * dawn)
	_picture.draw_circle(sun, 40.0, Color(0.75, 0.9, 1.0, 0.25 * dawn))
	_picture.draw_circle(sun, 22.0, Color("#d6ecff"))
	_picture.draw_rect(Rect2(0.0, ground, size.x, size.y - ground), Color("#4a2f2a"))
	var top_m: float = ElevatorCase.height_of(ElevatorCase.TOP)
	var rise: float = ground - 50.0
	var x: float = size.x * 0.4
	for rail: float in [-34.0, 34.0]:
		_picture.draw_line(Vector2(x + rail, ground - rise - 40.0), Vector2(x + rail, ground), Color("#c9a45c"), 4.0)
	for place: String in ElevatorCase.FLOORS:
		var y: float = ground - rise * ElevatorCase.height_of(place) / top_m
		_picture.draw_line(Vector2(x - 72.0, y), Vector2(x - 34.0, y), Color("#c9a45c"), 4.0)
	var foot: float = ground - rise * height_m / top_m
	_picture.draw_rect(Rect2(x - 30.0, foot - 44.0, 60.0, 44.0), Color("#8a5a34"))
	_picture.draw_rect(Rect2(x - 16.0, foot - 34.0, 32.0, 18.0), Color("#ffd98a"))


func _skip() -> void:
	if age >= ARM_S:
		queue_free()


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
