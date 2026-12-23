class_name ElevatorRackUI
extends ElevatorPage
## The counterweight rack (slice 534): the total on your own page, and "Set it". No button here is
## ever greyed for real or hidden, so the focus stays where the press was and a second one is
## harmless. A spent button is only drawn faint.

const FAINT: float = 0.45

var _total: int = 0
## The total that was just found wrong on this page, or -1.
var _refused: int = -1
## The right total went out from here or arrived from a friend.
var _done: bool = false
var _miss: int = 0
var _kg: Label


static func words(key: String) -> String:
	return ElevatorRooms.word("rack/" + key)


static func open_for(from: WalkAreaScene) -> void:
	if QuestsUI.other_panel_open(from.get_tree()):
		return
	var page := ElevatorRackUI.new()
	page.scene = from
	from.add_child(page)


func _wide() -> float:
	return 900.0


func _build(column: VBoxContainer) -> void:
	var state: Dictionary = GameState.elevator_state
	_total = state.weights
	_miss = state.miss
	_done = ElevatorCar.runs(state)
	_title.text = words("title")
	_text(column, words("card"), SMALL, ScopeTheme.INK_MUTED)
	_kg = _text(column, "", BODY)
	var keys: HBoxContainer = _row(column)
	_button(keys, "less", words("less"), _step.bind(-1))
	_button(keys, "more", words("more"), _step.bind(1))
	_button(keys, "set", words("set"), _send)
	(func() -> void:
		if is_inside_tree():
			_buttons["more"].grab_focus()
			_say(ElevatorQuests.line("already_set") if _done else ElevatorQuests.last_hint(GameState.elevator_state))).call_deferred()


func _step(by: int) -> void:
	if _busy or _done:
		return
	_total = clampi(_total + by * ElevatorCase.PLATE_KG, 0, ElevatorCase.MAX_WEIGHTS)
	_refused = -1
	_refresh()


func _spent() -> bool:
	var state: Dictionary = GameState.elevator_state
	return _busy or _done or _total == _refused or (state.miss > 0 and _total == state.weights)


func _send() -> void:
	if _spent() or is_queued_for_deletion():
		return
	var kg: int = _total
	_busy = true
	_refresh()
	var answer: Variant = await FarmCommands.request(&"elevator_weigh", [kg])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	var said: String = WellUI.said_by(answer)
	if answer is Dictionary and answer.get("ok", false):
		_done = true
	elif said == ElevatorCase.hint("weigh", ElevatorCase.weigh_slip(kg)):
		_refused = kg
	_say(said)
	_refresh()


## A friend's word changes what the page says, never the total on it.
func _changed() -> void:
	var state: Dictionary = GameState.elevator_state
	if not _busy:  # Otherwise the answer says it.
		if ElevatorCar.runs(state) and not _done:
			_done = true
			_say(words("friend_set"))
		elif state.miss != _miss and not _done:
			_say(ElevatorQuests.last_hint(state))
	_miss = state.miss
	_refresh()


func _refresh() -> void:
	_kg.text = words("total").format({ "kg": SP811.integer(_total) })
	_faint("less", _busy or _done or _total <= 0)
	_faint("more", _busy or _done or _total >= ElevatorCase.MAX_WEIGHTS)
	_faint("set", _spent())


func _faint(key: String, spent: bool) -> void:
	_buttons[key].modulate.a = FAINT if spent else 1.0
