class_name PlankWatch
extends SwingWatch
## The player on the plank over the barrel (slice 1035). Two keys slide the body a centimeter toward the
## feet or the head, the plank tips to the heavier side, and where it stays level the barrel is under
## the middle of the body.

const FIRST_S: float = 0.4
const EACH_S: float = 0.07
const START_CM: int = 60
## How fast the plank follows, in degrees a second.
const TIPS_DEG_S: float = 26.0

var to_feet: Button
var to_head: Button
## From the soles to the barrel.
var cm: int = START_CM
var tilt_deg: float = 0.0
var _again_s: float = 0.0
var _slides: int = 0


func _ready() -> void:
	tilt_deg = tips_deg()
	super()
	var plate := PanelContainer.new()
	plate.theme = ScopeTheme.theme()
	var box: StyleBox = ScopeTheme.chip_box(ScopeTheme.GLASS_LINE)
	box.set_content_margin_all(12)
	plate.add_theme_stylebox_override(&"panel", box)
	plate.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	plate.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override(&"separation", 14)
	plate.add_child(keys)
	to_feet = _key(keys, _show)
	to_feet.text = "%s  %s" % [Controls.prompt(&"setpoint_down"), OpeningNightQuest.line("to_feet")]
	var slide: Label = ScopeTheme.label(PlayerText.glue(OpeningNightQuest.line("slide")), ScopeTheme.INK, size_for(20))
	slide.autowrap_mode = TextServer.AUTOWRAP_OFF
	slide.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	keys.add_child(slide)
	to_head = _key(keys, _show)
	to_head.text = "%s  %s" % [Controls.prompt(&"setpoint_up"), OpeningNightQuest.line("to_head")]
	to_feet.button_down.connect(slide_by.bind(1))
	to_head.button_down.connect(slide_by.bind(-1))
	_show()


func quest() -> String:
	return OpeningNightQuest.ID


func job() -> String:
	return OpeningNightQuest.line("job_plank")


func holds_still() -> bool:
	return true


func _chat_plan() -> Array:
	return []


func _friend_words() -> String:
	return OpeningNightQuest.line("friend_first")


## How far the plank tips here. Above zero the boots' end goes down.
func tips_deg() -> float:
	var tune: Dictionary = OpeningNightQuest.tune()
	return clampf((cm - tune.body_cm) * tune.tip_deg_cm, -tune.tip_deg, tune.tip_deg)


func is_level() -> bool:
	return absi(cm - int(OpeningNightQuest.tune().body_cm)) <= int(OpeningNightQuest.tune().level_cm)


## One centimeter toward the feet, or with -1 toward the head.
func slide_by(by: int) -> void:
	if _busy or _leaving_s > 0.0:
		return
	cm = clampi(cm + by, int(OpeningNightQuest.tune().plank_from_cm), int(OpeningNightQuest.tune().plank_to_cm))
	_slides = by
	_again_s = FIRST_S
	_said_s = 0.0
	_show()


## Flip looks whether the plank stays where it is. Only a level one goes to the host.
func press() -> void:
	if _busy or _leaving_s > 0.0 or _over():
		return
	if not is_level():
		say(OpeningNightQuest.line("head_low" if tips_deg() < 0.0 else "feet_low"))
		return
	_busy = true
	_show()
	var answer: Variant = await FarmCommands.request(&"side_answer", [quest(), -float(cm)])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	say(WellUI.said_by(answer))
	_show()


func tick(delta: float) -> void:
	var feet: bool = to_feet.button_pressed or Input.is_action_pressed(&"setpoint_down")
	var head: bool = to_head.button_pressed or Input.is_action_pressed(&"setpoint_up")
	if (_slides > 0 and feet) or (_slides < 0 and head):
		_again_s -= delta
		while _again_s <= 0.0:
			var left: float = _again_s + EACH_S
			slide_by(_slides)
			_again_s = left
	else:
		_slides = 0
	tilt_deg = move_toward(tilt_deg, tips_deg(), TIPS_DEG_S * delta)
	super(delta)


func _show() -> void:
	super()
	_clock.add_theme_font_size_override(&"font_size", size_for(28))
	_clock.text = PlayerText.glue(OpeningNightQuest.line("reads", {"cm": SP811.integer(cm)}))
	start_stop.text = "%s  %s" % [Controls.prompt(&"interact"), OpeningNightQuest.line("hold_still")]
	if to_head != null:
		for key: Button in [to_feet, to_head]:
			key.disabled = _busy or _leaving_s > 0.0


func _input(event: InputEvent) -> void:
	for by: int in [-1, 1] if _takes_keys(event) else []:
		if event.is_action_pressed(&"setpoint_down" if by > 0 else &"setpoint_up"):
			get_viewport().set_input_as_handled()
			slide_by(by)
			return
	super(event)
