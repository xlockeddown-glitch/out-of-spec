extends RefCounted

const Books = preload("res://tests/test_elevator_case.gd")
const Sheet = preload("res://tests/test_elevator_sheet.gd")

var _books := Books.new()
var _sheet := Sheet.new()


func test_unwritten_height_has_its_own_free_hint() -> String:
	return _sheet._with(func() -> String:
		var state: Dictionary = GameState.elevator_state
		state.stage = "ordered"
		state.matched = true
		state.readings = _books._rows()
		var heights: Dictionary = _books._sheet()
		heights.erase("f2")
		var slip: Dictionary = ElevatorCase.sheet_slip(state, heights)
		var hint: String = ElevatorCase.hint("sheet", slip)
		if slip != { "slip": "no_height", "place": "f2" } or not hint.contains(ElevatorPage.floor_name("f2")) or slip.slip not in ElevatorSheet.HOW:
			return "An unwritten Floor 2 height gave %s and '%s'." % [slip, hint]
		_sheet._at(ElevatorRooms.LOBBY_ID, "card")
		var before: String = _sheet._all()
		var answer: Dictionary = _sheet._answer("sheet", heights)
		if answer.ok or answer.get("cost", false) or _sheet._all() != before:
			return "Sending an incomplete sheet changed the clock or book."
		state.readings.clear()
		slip = ElevatorCase.sheet_slip(state, heights)
		if slip.slip != "missing" or "height" in ElevatorCase.hint("sheet", slip).to_lower():
			return "A missing pair should ask only for air."
		return ""
	)
