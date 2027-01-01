class_name RopeCutWatch
extends SwingWatch
## Rope for the lanterns (slice 1034). The player holds the end and walks away from the winch, and the
## plate shows how much rope is between them. Two keys give or take a centimeter, and one cuts it.

const FIRST_S: float = 0.4
const EACH_S: float = 0.07

var shorter: Button
var longer: Button
## Centimeters more or less than the way from the winch to the player.
var trim_cm: int = 0
var _again_s: float = 0.0
var _held: int = 0


func _ready() -> void:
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
	shorter = _key(keys, _show)
	shorter.text = "%s  %s" % [Controls.prompt(&"setpoint_down"), FifteenSwingsQuest.line("shorter")]
	var fine: Label = ScopeTheme.label(PlayerText.glue(FifteenSwingsQuest.line("fine")), ScopeTheme.INK, size_for(20))
	fine.autowrap_mode = TextServer.AUTOWRAP_OFF
	fine.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	keys.add_child(fine)
	longer = _key(keys, _show)
	longer.text = "%s  %s" % [Controls.prompt(&"setpoint_up"), FifteenSwingsQuest.line("longer")]
	shorter.button_down.connect(turn.bind(-1))
	longer.button_down.connect(turn.bind(1))
	_show()


func quest() -> String:
	return FifteenSwingsQuest.ID


func job() -> String:
	return FifteenSwingsQuest.line("job_cut_last" if FifteenSwingsQuest.next_cut(_row()) == FifteenSwingsQuest.LAST else "job_cut_middle")


func _chat_plan() -> Array:
	return []


func _friend_words() -> String:
	return FifteenSwingsQuest.line("friend_first")


func _over() -> bool:
	return FifteenSwingsQuest.next_cut(_row()) == 0


## The player walks on to the pole by themselves.
func _leave() -> void:
	put_away.emit()
	if _row().stage == "cut":
		room.tell(FifteenSwingsQuest.line("go_to_pole"))


func length_cm() -> int:
	return clampi(roundi(room.pulled_m() * 100.0) + trim_cm, FifteenSwingsQuest.shortest_cm(), FifteenSwingsQuest.longest_cm())


## One centimeter more, or with -1 one less.
func turn(by: int) -> void:
	if _busy or _leaving_s > 0.0:
		return
	trim_cm = length_cm() + by - roundi(room.pulled_m() * 100.0)
	_held = by
	_again_s = FIRST_S
	_show()


func press() -> void:
	if _busy or _leaving_s > 0.0 or _over():
		return
	_busy = true
	_show()
	var order: float = FifteenSwingsQuest.CUT + FifteenSwingsQuest.next_cut(_row()) * FifteenSwingsQuest.PAIR + length_cm()
	var answer: Variant = await FarmCommands.request(&"side_answer", [quest(), -order])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	trim_cm = 0
	say(WellUI.said_by(answer))
	_show()


func tick(delta: float) -> void:
	var down: bool = shorter.button_pressed or Input.is_action_pressed(&"setpoint_down")
	var up: bool = longer.button_pressed or Input.is_action_pressed(&"setpoint_up")
	if (_held < 0 and down) or (_held > 0 and up):
		_again_s -= delta
		while _again_s <= 0.0:
			var by: int = _held
			var left: float = _again_s + EACH_S
			turn(by)
			_again_s = left
	else:
		_held = 0
	super(delta)


func _show() -> void:
	super()
	_clock.text = PlayerText.glue("%s m" % SP811.number(length_cm() / 100.0, 2))
	start_stop.text = "%s  %s" % [Controls.prompt(&"interact"), FifteenSwingsQuest.line("cut")]
	if shorter != null:
		for key: Button in [shorter, longer]:
			key.disabled = _busy or _leaving_s > 0.0


func _input(event: InputEvent) -> void:
	for by: int in [-1, 1] if _takes_keys(event) else []:
		if event.is_action_pressed(&"setpoint_down" if by < 0 else &"setpoint_up"):
			get_viewport().set_input_as_handled()
			turn(by)
			return
	super(event)
