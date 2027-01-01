class_name TwoScreensUI
extends CanvasLayer
## The one line that Play Together shows over whatever is open (slice 700): a request for a
## button press that stays until it is answered, or a message that goes away by itself.
## It takes no key, no click and no focus.

## Above every panel: without a controller the player cannot close what is in the way.
const LAYER: int = 90
const TOP: float = 60.0
const WIDTH: float = 900.0
const FONT_SIZE: int = 26
const SHOWN_S: float = 9.0

var _card := PanelContainer.new()
var _line: Label
var _asked: String = ""
var _said: String = ""
var _left_s: float = 0.0


func _init() -> void:
	name = "TwoScreensUI"
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	var over := Control.new()
	over.theme = ScopeTheme.theme()
	over.set_anchors_preset(Control.PRESET_FULL_RECT)
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(over)
	_card.theme_type_variation = ScopeTheme.GLASS
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.offset_top = TOP
	over.add_child(_card)
	_line = ScopeTheme.label("", ScopeTheme.INK, FONT_SIZE)
	_line.custom_minimum_size.x = WIDTH
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_line)
	PhoneZoom.over_world(_line)
	_show()


## Stays until it is changed; "" takes it away.
func ask(words: String) -> void:
	_asked = words
	_show()


func say(words: String) -> void:
	_said = words
	_left_s = SHOWN_S
	_show()


func _process(delta: float) -> void:
	if _said == "":
		return
	_left_s -= delta
	if _left_s <= 0.0:
		_said = ""
		_show()


func shown() -> String:
	return "\n".join(PackedStringArray([_said, _asked]).slice(1 if _said == "" else 0, 1 if _asked == "" else 2))


func _show() -> void:
	_line.text = shown()
	_card.visible = _line.text != ""
	_card.reset_size()
