class_name RopeWatch
extends SwingWatch
## The stopwatch for "Stand Up" (slice 1032), with a second plate for the winch: while the player stands
## at it, two keys take the rope in or let it out, one step at a time. A time that was running when the
## rope changed is thrown away. CutWatch works the same winch for Gus.

var shorter: Button
var longer: Button
var _rope: Label
var _plate: PanelContainer
var _place: int


func _ready() -> void:
	super()
	_place = _place_now()
	_plate = PanelContainer.new()
	_plate.theme = ScopeTheme.theme()
	var box: StyleBox = ScopeTheme.chip_box(ScopeTheme.GLASS_LINE)
	box.set_content_margin_all(12)
	_plate.add_theme_stylebox_override(&"panel", box)
	_plate.mouse_filter = Control.MOUSE_FILTER_STOP
	_plate.visible = _winds()
	add_child(_plate)
	_plate.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_plate.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override(&"separation", 14)
	_plate.add_child(keys)
	shorter = _key(keys, turn.bind(1))
	shorter.text = "%s  %s" % [Controls.prompt(&"setpoint_down"), StandUpQuest.line("shorter")]
	_rope = ScopeTheme.label("", ScopeTheme.AMBER, size_for(22))
	_rope.autowrap_mode = TextServer.AUTOWRAP_OFF
	_rope.custom_minimum_size.x = size_for(150)
	_rope.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rope.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	keys.add_child(_rope)
	longer = _key(keys, turn.bind(-1))
	longer.text = "%s  %s" % [Controls.prompt(&"setpoint_up"), StandUpQuest.line("longer")]
	_show()


func quest() -> String:
	return StandUpQuest.ID


func job() -> String:
	return StandUpQuest.job(_row())


func _chat_plan() -> Array:
	return StandUpQuest.chat(_stage)


func _aloud_s() -> float:
	return 0.0


func _zaza_s() -> float:
	return StandUpQuest.zaza_s(_row())


## The watch waits until the bag hangs at its new length.
func _held_up() -> bool:
	return _winds() and not room.rope_settled()


# What the winch means to the quest that is using it.

## Whether the rope may be changed now.
func _winds() -> bool:
	return _stage in StandUpQuest.LOOSE


func _place_now() -> int:
	return StandUpQuest.place_of(_row())


func _shortest() -> int:
	return StandUpQuest.LENGTHS - 1


## What is sent for the rope's new place.
func _order(place: int) -> float:
	return -(StandUpQuest.TURN + place)


func _rope_words() -> String:
	return StandUpQuest.rope_text(_row())


## Turns the handle: 1 takes one step of rope in, -1 lets it out.
func turn(by: int) -> void:
	var key: Button = shorter if by > 0 else longer
	if key.disabled or not key.visible or not _plate.visible:
		return
	_busy = true
	_show()
	var answer: Variant = await FarmCommands.request(&"side_answer", [quest(), _order(_place_now() + by)])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	if _said_s <= 0.0:
		say(WellUI.said_by(answer))
	_show()


func tick(delta: float) -> void:
	var place: int = _place_now()
	if _plate.visible and place != _place:  # By this player or by a friend.
		_place = place
		if running:
			running = false
			say(StandUpQuest.line("changed"))
	super(delta)


func _show() -> void:
	super()
	if _rope == null or not _plate.visible:
		return
	var near: bool = room.at_winch()
	_rope.text = PlayerText.glue(_rope_words())
	if not near:
		_rope.text += "\n" + PlayerText.glue(StandUpQuest.line("walk"))
	shorter.visible = near
	longer.visible = near
	var still: bool = _busy or _leaving_s > 0.0 or not room.rope_settled()
	shorter.disabled = still or _place >= _shortest()
	longer.disabled = still or _place <= 0


func _input(event: InputEvent) -> void:
	for by: int in [1, -1] if _plate.visible and _takes_keys(event) else []:
		if event.is_action_pressed(&"setpoint_down" if by > 0 else &"setpoint_up"):
			get_viewport().set_input_as_handled()
			turn(by)
			return
	super(event)
