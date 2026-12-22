extends RefCounted
## Wrongs from playtest round 3: the shuttle terminal's focus, and words that named the wrong
## key or left something out.

const Trips: GDScript = preload("res://tests/test_shuttle_ui_rows.gd")


# --- The shuttle terminal -------------------------------------------------------------------

func test_focus_leaves_a_long_haul_that_goes_grey() -> String:
	var trips: RefCounted = Trips.new()
	var held: Dictionary = trips._globals()
	GameState.lab_gates_kept.append("expedition_permit")
	GameClock.elapsed_days = trips._open_haul_day(Shuttle.BELT)
	var ui: ShuttleUI = trips._open_panel()
	var book: Button = trips._book_button(ui, Shuttle.BELT)
	var lit: bool = not book.disabled
	book.grab_focus()
	GameState.credits = 0
	ui._refresh()
	var moved: bool = book.disabled and ui._close_button.has_focus()
	trips._close_panel(ui)
	trips._put_back(held)
	if not lit:
		return "Setup: the long haul should be bookable."
	return "" if moved else "The focus should leave the grey long-haul button for Close."
