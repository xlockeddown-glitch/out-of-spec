class_name ElevatorChoiceUI
extends ElevatorPage
## The Tenants' Meeting (slice 536b): one page for the speaking tubes and Mrs. Bell's case. A few
## lines, three or four choices, and the answer where the choices were.

## An answer puts the focus on Close, which ends the page: a second press by habit within this time
## would take the answer away unread, so Close waits it out. [PLACEHOLDER]
const HOLD_MS: int = 450

## ElevatorMeeting.AT's key: "f1", "f3", "f4" or "bell".
var what: String
## What the page showed when it opened, for the host to compare.
var _seen: String = ""
var _box: VBoxContainer
var _answer: Label
var _answered: bool = false
## Close does nothing before this, in Time.get_ticks_msec().
var _hold_until: int = 0


static func open_for(from: WalkAreaScene, page_of: String) -> void:
	if QuestsUI.other_panel_open(from.get_tree()):
		return
	var page := ElevatorChoiceUI.new()
	page.scene = from
	page.what = page_of
	from.add_child(page)


func _ready() -> void:
	_seen = ElevatorMeeting.phase_now(GameState.elevator_state) if what == ElevatorMeeting.BELL else ""
	super()
	_close.pressed.disconnect(queue_free)
	_close.pressed.connect(_leave)
	(func() -> void: if is_inside_tree(): _harmless().grab_focus()).call_deferred()


func _wide() -> float:
	return 1200.0


func _build(column: VBoxContainer) -> void:
	_title.text = ElevatorMeeting.line(what + "/title")
	_text(column, ElevatorMeeting.line(what + "/open"), BODY)
	_text(column, ElevatorMeeting.line("bell/how" if what == ElevatorMeeting.BELL else "how"), SMALL, ScopeTheme.INK_MUTED)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override(&"separation", 8)
	column.add_child(_box)
	for choice: String in (ElevatorMeeting.CHOICES if what == ElevatorMeeting.BELL else ElevatorMeeting.WAYS):
		_button(_box, choice, ElevatorMeeting.line("%s/way/%s" % [what, choice]), _choose.bind(choice))
	_answer = _text(_box, "", BODY, ScopeTheme.AMBER)
	_answer.visible = false


func _refresh() -> void:
	for key: String in _buttons:
		if key != "close":
			_enable(key, not _answered)


func _choose(choice: String) -> void:
	if _busy or _answered or is_queued_for_deletion():
		return
	_busy = true
	_refresh()
	var answer: Variant = await FarmCommands.request(&"elevator_do", [what, choice, _seen])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	_end(WellUI.said_by(answer))


## The answer takes the choices' place, at their height, so that Close doesn't move under the mouse.
func _end(said: String) -> void:
	_answered = true
	_hold_until = Time.get_ticks_msec() + HOLD_MS
	_box.custom_minimum_size.y = _box.size.y
	for key: String in _buttons:
		if key != "close":
			_buttons[key].visible = false
	_answer.text = PlayerText.glue(said)
	_answer.visible = true
	_refresh()
	_settle()


func _leave() -> void:
	if Time.get_ticks_msec() >= _hold_until:
		queue_free()


func _changed() -> void:
	super()
	_overtaken()


## The night ends by the clock alone, with no word from the host.
func _process(_delta: float) -> void:
	_overtaken()


## A friend told this floor first, or the night is over. This player's own request gets its own answer.
func _overtaken() -> void:
	if _busy or _answered or is_queued_for_deletion():
		return
	var state: Dictionary = GameState.elevator_state
	if what == ElevatorMeeting.BELL:
		if ElevatorMeeting.phase_now(state) != _seen:
			_end(ElevatorMeeting.line("morning"))
	elif (state["told"] as Dictionary).has(what):
		_end(ElevatorMeeting.told_line(state, what))
