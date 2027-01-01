class_name FastTravelUI
extends Control
## The dome console's panel (docs/design/zones.md section 8.1, build step 7):
## the zones a player can go to, each with a button. Its frame is DomeShell. The
## soft gate (section 7.1) is one more press: a place the lab level is under says
## why, and the second press goes. The command is the host's (`fast_travel`); the
## screen then changes to the zone's scene. Esc closes it.

## How long a guest waits for the host's farm to show the new place.
const WAIT_S: float = 3.0
## How wide a "Go" is, so it is easy to hit [PLACEHOLDER].
const GO_WIDE: float = 90.0
## Each place's picture and color, so a place is found again at a glance. Its name is beside them.
const PICTURES: Dictionary = {
	"lava_tubes": [&"fuel", PaperTheme.PEACH], "flooded_aquifer": [&"drop", PaperTheme.BLUE],
	"colony_mine": [&"wrench", PaperTheme.HONEY], "ice_caves": [&"thermometer", PaperTheme.MINT],
	"valles_marineris": [&"map", PaperTheme.GREEN], "olympus_caves": [&"angle", PaperTheme.LILAC],
	"polar_caps": [&"thermometer", PaperTheme.BLUE],
}
const PICTURE_PX: float = 36.0
## How far a place's strip of color goes past its row.
const STRIP := Vector2(9, 3)

var _rows: VBoxContainer
var _status: Label
var _shell: DomeShell
var _sitter_chip: PanelContainer
## The lab sitter's line and button (zones section 9, build step 11).
var _sitter_label: Label
var _sitter_button: Button
## How many days in a row to book, and the host-run cancel of the days not yet started.
var _sitter_days: OptionButton
var _cancel_button: Button
var _close_button: Button
var _focus_before: Control
## The zone whose warning was shown, so the next press on it goes.
var _warned: String = ""
var _going: bool = false
## True while a booking waits for the host.
var _booking: bool = false
## The day the sitter's row was told for.
var _day: int = -1
## The destinations the rows were built from, so a rover update that changes none
## of them leaves the rows (and the button with focus) alone.
var _shown: Array[Dictionary] = []


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	_shell = DomeShell.new(self, FastTravel.text("title"), DomeShell.WIDE, &"map", PaperTheme.GREEN)
	var places: VBoxContainer = DomeShell.card(_shell.body)
	places.add_theme_constant_override(&"separation", 12)
	places.add_child(ScopeTheme.label(FastTravel.text("hint"), PaperTheme.MUTED, 18))
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 12)
	places.add_child(_rows)
	var sitter: VBoxContainer = DomeShell.card(_shell.body)
	PaperTheme.paint(sitter, PaperTheme.LILAC)
	_sitter_chip = FieldPanel.chip()
	sitter.add_child(DomeShell.row(PaperTheme.heading(LabSitter.text("title"), &"person", PaperTheme.PEACH), [_sitter_chip]))
	_sitter_label = ScopeTheme.label("", PaperTheme.INK, 18)
	var days_label: Label = ScopeTheme.label(LabSitter.text("days_label"), PaperTheme.INK, 18)
	# "Days" sits beside an expanding line. Autowrap would collapse it to one letter wide.
	days_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_sitter_days = OptionButton.new()
	for count: int in range(1, LabSitter.max_days() + 1):
		_sitter_days.add_item(SP811.integer(count))
	_sitter_days.item_selected.connect(func(_index: int) -> void: _refresh_sitter())
	_cancel_button = DomeShell.key(LabSitter.text("cancel"))
	_cancel_button.pressed.connect(_on_cancel_sitter)
	_sitter_button = DomeShell.key(LabSitter.text("book"))
	_sitter_button.pressed.connect(_on_book_sitter)
	PaperTheme.tint(_sitter_button, PaperTheme.GREEN, 10.0, 10.0)
	sitter.add_child(DomeShell.row(_sitter_label, [days_label, _sitter_days, _cancel_button, _sitter_button]))
	_status = ScopeTheme.label("", PaperTheme.INK, 18)
	_shell.body.add_child(_status)
	_close_button = _shell.close
	_close_button.pressed.connect(close)
	GameState.rover_place_changed.connect(_on_place_changed)
	GameState.lifts_changed.connect(_on_place_changed)  # A friend went deeper.
	GameState.lab_sitter_changed.connect(_on_sitter_changed)
	GameState.one_use_changed.connect(_refresh_sitter)
	GameClock.day_started.connect(_new_day.unbind(1))
	GameClock.guest_time_shown.connect(_new_day)  # A guest gets no day_started.
	hide()


## The unlock list may arrive while the panel is open (a teammate's first visit).
## Only a change in what can be chosen rebuilds the rows; a teammate's depth change
## does not take focus off a button.
func _on_place_changed() -> void:
	if visible and not _going and _places() != _shown:
		_refresh()


func _places() -> Array[Dictionary]:
	var places: Array[Dictionary] = FastTravel.destinations(GameState.lab_level(), GameState.zones_unlocked)
	for place: Dictionary in places:
		place["deepest"] = int(GameState.deepest_depth.get(place["id"], 0))
	return places


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func open() -> void:
	if QuestsUI.other_panel_open(get_tree(), self):
		return
	_focus_before = get_viewport().gui_get_focus_owner()
	_warned = ""
	_status.text = ""
	_shell.fit()
	_refresh()
	_refresh_sitter()
	show()
	_close_button.grab_focus()


func close() -> void:
	hide()
	var before: Control = _focus_before
	_focus_before = null
	if is_instance_valid(before) and before.is_inside_tree() and before.is_visible_in_tree():
		before.grab_focus()
	elif _close_button.has_focus():
		_close_button.release_focus()


## Builds the rows again. A button that had focus keeps it: the one in the same row,
## or the last row if there are fewer now (the close button when there are none).
func _refresh() -> void:
	var focused: int = -1
	var owner_now: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	for i: int in _rows.get_child_count():
		if owner_now != null and _rows.get_child(i).is_ancestor_of(owner_now):
			focused = i
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_shown = _places()
	if _shown.is_empty():
		_rows.add_child(ScopeTheme.label(FastTravel.text("none"), PaperTheme.MUTED, 20))
		if focused >= 0:
			_close_button.grab_focus()
		return
	var buttons: Array[Button] = []
	for place: Dictionary in _shown:
		var go: Button = DomeShell.key(FastTravel.text("go"))
		go.custom_minimum_size.x = GO_WIDE
		go.pressed.connect(_on_go.bind(place))
		PaperTheme.tint(go, PaperTheme.GREEN, 10.0, 10.0)
		var ready: bool = place["warning"] == ""
		var state: PanelContainer = _chip("READY" if ready else "LAB LEVEL LOW", PaperTheme.GREEN if ready else PaperTheme.HONEY)
		var after: Array[Control] = [state, go]
		if place["deepest"] > 0:
			after.push_front(_chip("DEEPEST: %d" % place["deepest"], NotebookPaper.PAPER))
		_rows.add_child(_strip(place, after))
		buttons.append(go)
	if focused >= 0:
		buttons[mini(focused, buttons.size() - 1)].grab_focus()


## One place's row, on a strip of its own color, with its picture before its name.
func _strip(place: Dictionary, after: Array[Control]) -> HBoxContainer:
	var look: Array = PICTURES.get(place["id"], [&"rocket", PaperTheme.LILAC])
	var words: Label = ScopeTheme.label(str(place["name"]), PaperTheme.INK, 22)
	var room := StyleBoxEmpty.new()
	room.content_margin_left = PICTURE_PX + 10.0
	words.add_theme_stylebox_override(&"normal", room)
	PaperTheme.pin(words, PaperSticker.new(look[0], look[1], PICTURE_PX), 0.0)
	var row: HBoxContainer = DomeShell.row(words, after)
	var face: StyleBoxFlat = PaperTheme.pastel_box(look[1])
	row.draw.connect(func() -> void: row.draw_style_box(face, Rect2(-STRIP, row.size + STRIP * 2.0)))
	return row


static func _chip(words: String, color: Color) -> PanelContainer:
	var out: PanelContainer = FieldPanel.chip()
	FieldPanel.set_chip(out, words, color)
	return out


func _on_go(place: Dictionary) -> void:
	if _going or _booking or SceneSwitcher.is_airlock_pending():
		return
	var id: String = str(place["id"])
	var warning: String = str(place["warning"])
	if warning != "" and _warned != id and not TunnelRecall.closed(GameClock.elapsed_days):
		_warned = id
		_status.text = "%s %s" % [warning, FastTravel.text("warn_again")]
		return
	_going = true
	FastTravel.pending = true
	_refresh_sitter()
	var problem: String = await FarmCommands.request(&"fast_travel", [id])
	if not is_inside_tree():
		_clear_pending()
		return
	if problem != "":
		_going = false
		_clear_pending()
		_status.text = problem
		if FarmCommands.guest and problem in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]:
			CoopScenes.confirm_source(SceneSwitcher.DOME_SCENE)
		_refresh_sitter()
		return
	# A guest's copy of the farm may come after the host's yes.
	var waited: float = 0.0
	while GameState.rover_zone != id and waited < WAIT_S:
		await get_tree().create_timer(0.1).timeout
		if not is_inside_tree():
			_clear_pending()
			return
		waited += 0.1
	_going = false
	_clear_pending()
	_refresh_sitter()
	if GameState.rover_zone != id:
		_status.text = FastTravel.text("no_zone")
		CoopScenes.confirm_source(SceneSwitcher.DOME_SCENE)
		return
	close()
	SceneSwitcher.go_to(SceneSwitcher.scene_for_zone(GameState.rover_zone))


## Her booking changed (here or from a teammate): an old refusal is stale.
func _on_sitter_changed() -> void:
	_status.text = ""
	_refresh_sitter()


## A new day moves "tomorrow", so the row is told again.
func _new_day() -> void:
	if _day != GameClock.get_day_index():
		_refresh_sitter()


## The day a booking made now would cover, as this screen shows it.
func _sitter_day() -> int:
	return LabSitter.booked_day(GameClock.get_day_index())


## How many days the picker is set to.
func _picked_days() -> int:
	return _sitter_days.selected + 1 if is_instance_valid(_sitter_days) and _sitter_days.selected >= 0 else 1


## What the sitter's line says: the days she is booked and the total, or what the
## picked days of her cost (nothing, if the farm holds the free day and one day is picked).
func _refresh_sitter() -> void:
	if not is_instance_valid(_sitter_label):
		return
	_day = GameClock.get_day_index()
	var booking: Dictionary = GameState.lab_sitter
	var booked: bool = LabSitter.is_booked(booking)
	if booked:
		var paid: int = LabSitter.paid_each(booking) * LabSitter.day_count(booking)
		_sitter_label.text = LabSitter.text("row_booked") % [LabSitter.sitter_name(), LabSitter.days_text(booking),
			LabSitter.text("total_text") % SP811.integer(paid) if paid > 0 else LabSitter.text("no_fee_text")]
		if LabSitter.future_days(booking, GameClock.get_day_index()) > 0:
			_sitter_label.text += " " + LabSitter.text("cancel_hint" if paid > 0 else "cancel_free_hint")
	else:
		var days: int = _picked_days()
		var free: bool = days == 1 and GameState.one_use_count(GameState.ONE_USE_SITTER, GameState.local_player_id) > 0
		var price: String = LabSitter.text("free_text") if free else LabSitter.text("total_text") % SP811.integer(LabSitter.total_fee(days))
		var first: Dictionary = LabSitter.new_booking(_sitter_day(), days)
		_sitter_label.text = LabSitter.text("offer_text") % [LabSitter.sitter_name(), LabSitter.days_text(first), price]
	FieldPanel.set_chip(_sitter_chip, "BOOKED" if booked else "NOT BOOKED", PaperTheme.GREEN if booked else NotebookPaper.PAPER)
	_sitter_button.disabled = booked or _booking or _going
	_sitter_days.disabled = booked or _booking or _going
	_cancel_button.disabled = not booked or _booking or _going or LabSitter.future_days(booking, GameClock.get_day_index()) <= 0
	if (_sitter_button.disabled and _sitter_button.has_focus()) or (_sitter_days.disabled and _sitter_days.has_focus()) or (_cancel_button.disabled and _cancel_button.has_focus()):
		_close_button.grab_focus()


## The host books her for the day the row showed; a refusal is shown as it came.
func _on_book_sitter() -> void:
	if _booking or _going:
		return
	_booking = true
	_refresh_sitter()
	var problem: String = await FarmCommands.request(&"book_lab_sitter", [_sitter_day(), _picked_days()])
	_booking = false
	if not is_inside_tree():
		return
	_warned = ""
	_status.text = problem
	_refresh_sitter()


## The host cancels the days not yet started; a refusal is shown as it came.
func _on_cancel_sitter() -> void:
	if _booking or _going:
		return
	_booking = true
	_refresh_sitter()
	var problem: String = await FarmCommands.request(&"cancel_lab_sitter", [GameClock.get_day_index()])
	_booking = false
	if not is_inside_tree():
		return
	_warned = ""
	_status.text = problem
	_refresh_sitter()


## The console trip has its answer: a hub swap the wait held back (a party's flight, SceneSwitcher.reconcile_trip) goes now.
func _clear_pending() -> void:
	FastTravel.pending = false
	SceneSwitcher.reconcile_trip()
