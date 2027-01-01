class_name OwnMoonCard
extends Control
## The moment the farm's own moon first comes into the picture: its name in big letters over the top of
## the screen, for a few seconds. It takes no click and no key. Words are in data/own_moon.json.
## Every number is a [PLACEHOLDER].

const HOLD_S: float = 8.0
const IN_S: float = 0.6
const OUT_S: float = 1.2
const TOP_PX: float = 34.0
const NAME_SIZE: int = 56
const SOUND: AudioStream = preload("res://assets/sounds/door_better.wav")

var _name: Label
var _over: Label
var _under: Label
var _left_s: float = 0.0


func _init() -> void:
	name = "OwnMoonCard"


func _ready() -> void:
	theme = ScopeTheme.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	column.offset_top = TOP_PX
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", 0)
	add_child(column)
	_over = _line(column, 20, 4)
	_name = _line(column, NAME_SIZE, 14)
	_name.add_theme_font_override(&"font", ScopeTheme.display_font())
	_under = _line(column, 20, 4)
	for small: Label in [_over, _under]:
		PhoneZoom.over_world(small)
	hide()
	set_process(false)


func _line(column: Control, font_size: int, edge: int) -> Label:
	var made: Label = ScopeTheme.label("", ScopeTheme.ENAMEL_TOP, font_size)
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_theme_color_override(&"font_outline_color", ScopeTheme.SHADOW)
	made.add_theme_constant_override(&"outline_size", edge)
	column.add_child(made)
	return made


func show_for(record: Dictionary) -> void:
	_over.text = OwnMoon.line("card")
	_name.text = str(record["name"]).to_upper()
	_under.text = OwnMoon.signed_text(GameState, record)
	_left_s = IN_S + HOLD_S + OUT_S
	show()
	set_process(true)
	_process(0.0)
	var voice := AudioStreamPlayer.new()
	voice.stream = SOUND
	voice.volume_db = -6.0
	voice.finished.connect(voice.queue_free)
	add_child(voice)
	voice.play()


func _process(delta: float) -> void:
	_left_s -= delta
	if _left_s <= 0.0:
		hide()
		set_process(false)
		return
	var gone: float = IN_S + HOLD_S + OUT_S - _left_s
	modulate.a = 1.0 if GameSettings.reduced_effects() else minf(clampf(gone / IN_S, 0.0, 1.0), clampf(_left_s / OUT_S, 0.0, 1.0))
