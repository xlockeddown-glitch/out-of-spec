class_name ElevatorPlateUI
extends ElevatorPage
## The blank plate at the top (slice 538a): one button, no wrong answer and no hour to pay.

var _body: Label


static func open_for(from: WalkAreaScene) -> void:
	if QuestsUI.other_panel_open(from.get_tree()):
		return
	var page := ElevatorPlateUI.new()
	page.scene = from
	from.add_child(page)


func _ready() -> void:
	super()
	_harmless().grab_focus()


func _harmless() -> Button:
	return _buttons["write"] if _buttons["write"].visible else _close


func _wide() -> float:
	return 700.0


func _build(column: VBoxContainer) -> void:
	_title.text = floor_name(ElevatorCase.TOP)
	_body = _text(column, "", BODY)
	_button(column, "write", ElevatorTop.line("write"), _write)


## A friend may write it while this page is up.
func _refresh() -> void:
	var done: bool = ElevatorTop.written(GameState.elevator_state)
	_body.text = PlayerText.glue(ElevatorTop.line("written" if done else "blank"))
	if done:
		_say("")
	_buttons["write"].visible = not done
	_enable("write", not done)


func _write() -> void:
	if _busy or _buttons["write"].disabled or is_queued_for_deletion():
		return
	_busy = true
	_refresh()
	var answer: Variant = await FarmCommands.request(&"elevator_do", [ElevatorTop.PLATE, ElevatorCase.TOP, ""])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	if not (answer is Dictionary and answer.get("ok", false)):
		_say(WellUI.said_by(answer))
	_refresh()
	_settle()
