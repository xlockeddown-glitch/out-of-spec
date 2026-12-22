class_name ShuttleUI
extends Control
## The landing pad terminal's panel (biomes.md section 6 step 12): one launch
## window line for each moon, the fare, whether the farm holds the shuttle license
## the party that would fly (everyone on the farm at the terminal, GameState.shuttle_party)
## with the total fare, and a Book button for each moon. A press sends `book_shuttle` with
## that party's size and shows the reason it came back with. A booking that goes through (Phobos or Deimos) takes
## this screen to the moon's hub at once. It looks like FastTravelUI. Esc closes it.

const TEAL: Color = SkillsUI.TEAL
const TEXT: Color = SkillsUI.TEXT
const DIM: Color = SkillsUI.DIM
## How often the open panel looks at who is at the terminal, in seconds.
const WATCH_S: float = 0.5
var _lines: VBoxContainer
var _status: Label
var _close_button: Button
var _focus_before: Control
var _busy: bool = false
## The party the panel last drew (player ids, this player first): what Book sends.
var _party_ids: Array[String] = []
var _watch: float = 0.0
## The expedition section (zones step 18): its lines, and the Book button with the total it shows.
var _exp_lines: VBoxContainer
var _exp_book: Button
## The day-trip Book buttons by moon, and the lines saying why one is grey.
var _moon_books: Dictionary[String, Button] = {}
var _book_why: VBoxContainer
## The total the section last showed: what Book sends, so the host can refuse a changed price.
var _exp_total: int = 0
class HaulRow:
	var title: Label
	var lines: VBoxContainer
	var book: Button
	var total: int


var _haul_rows: Dictionary[String, HaulRow] = {}
var _larder_export_button: Button
## The Orange Seal (slice 436): the button, and the box it opens with a prompt and its choices.
var _seal_button: Button
var _seal_box: VBoxContainer
var _seal_prompt: Label
var _seal_choices: VBoxContainer
var _seal_wax: String = ""
## Where a booked screen goes; only tests set it (the real swap would change the scene).
var change_scene: Callable = Callable()


## The panel's lines for a farm at `elapsed_days`: a window line for each moon, the
## fare, the party (`others`: the names of the other people who would fly) with the
## total fare, then the license line. Tests and the panel both use this.
## The expedition section for `people` flying at `elapsed_days` ({ lines, problem, total }):
## the length and the return day, the whole cost split, and why it can't be booked (""
## when it can). It is shown before Book, so the price is never a surprise. The host
## checks again; this is the same rule (Shuttle.expedition_problem) with this copy's data.
static func expedition_view(elapsed_days: float, people: int) -> Dictionary:
	var out: Array[String] = []
	var back: float = Shuttle.expedition_end(elapsed_days)
	out.append(Shuttle.text("terminal_exp_plan") % [SP811.integer(Shuttle.expedition_nights()), SP811.integer(floori(back) + 1), Shuttle.clock_text(back)])
	var cost: Dictionary = GameState.expedition_cost(people)
	var held: int = GameState.camp_supplies
	out.append(Shuttle.text("terminal_exp_cost") % [SP811.integer(int(cost["fare"])), SP811.integer(Shuttle.fare()), SP811.integer(people),
		SP811.integer(int(cost["supplies"])), SP811.integer(int(cost["needed"])), SP811.integer(held), SP811.integer(int(cost["total"]))])
	var permit: String = "expedition_permit"
	var problem: String = Shuttle.expedition_problem(Shuttle.DEIMOS, GameState.lab_level(), GameState.shuttle_licensed, GameState.credits, people,
		elapsed_days, ZoneData.is_playable(&"deimos"), GameState.lab_gate_level(permit), GameState.lab_gate_open(permit),
		GameState.expedition_quest_taken(GameState.local_player_id), held)
	if problem != "":
		out.append(problem)
	# The Deimos level warning is not repeated here: lines() above it on the same panel shows it.
	return { "lines": out, "problem": problem, "total": int(cost["total"]) }


## The long-haul section for `place` with `people` flying at `elapsed_days` ({ lines, problem, total }):
## the window, the nights and the return day, the whole cost, the lab and sitter warnings, and why it
## can't be booked (""  when it can). The host checks again with the same rule (Shuttle.haul_problem).
static func haul_view(place: String, elapsed_days: float, people: int) -> Dictionary:
	var out: Array[String] = []
	out.append(Shuttle.haul_window_line(place, elapsed_days))
	out.append(Shuttle.haul_plan_line(place, elapsed_days))
	var held: int = GameState.camp_supplies
	var cost: Dictionary = Shuttle.haul_cost(place, people, held)
	out.append(Shuttle.text("terminal_haul_cost") % [SP811.integer(int(cost["fare"])), SP811.integer(Shuttle.haul_fare(place)), SP811.integer(people),
		SP811.integer(int(cost["supplies"])), SP811.integer(int(cost["needed"])), SP811.integer(held), SP811.integer(int(cost["total"]))])
	var permit: String = "expedition_permit"
	var problem: String = Shuttle.haul_problem(place, GameState.lab_level(), GameState.shuttle_licensed, GameState.credits, people,
		elapsed_days, ZoneData.is_playable(StringName(place)), GameState.lab_gate_level(permit),
		GameState.lab_gate_open(permit), held)
	if problem != "":
		out.append(problem)
	else:
		var warning: String = Shuttle.haul_warning(place, GameState.lab_level())
		if warning != "":
			out.append(warning)
	var sitter: String = Shuttle.haul_sitter_warning(place, GameState.lab_sitter, elapsed_days)
	if sitter != "":
		out.append(sitter)
	return { "lines": out, "problem": problem, "total": int(cost["total"]) }


static func lines(elapsed_days: float, licensed: bool, others: Array[String] = []) -> Array[String]:
	var out: Array[String] = []
	for moon: String in Shuttle.MOONS:
		out.append(Shuttle.window_line(moon, elapsed_days))
		if licensed:
			var zone: StringName = Shuttle.trip_zone(moon)
			if zone != &"":
				var warning: String = ZoneData.warning_text(zone, GameState.lab_level())
				if warning != "":
					out.append(warning)
	out.append(Shuttle.text("terminal_fare") % SP811.integer(Shuttle.fare()))
	if others.is_empty():
		out.append(Shuttle.text("terminal_party_alone"))
	else:
		out.append(Shuttle.text("terminal_party") % [SP811.integer(others.size() + 1), " and ".join(others)])
	out.append(Shuttle.text("terminal_total") % SP811.integer(Shuttle.fare() * (others.size() + 1)))
	out.append(Shuttle.text("terminal_licensed") if licensed else Shuttle.text("terminal_unlicensed"))
	return out


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 0)
	panel.add_theme_stylebox_override(&"panel", PlanBoardUI._panel_style())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	column.add_child(PlanBoardUI._label(Shuttle.text("terminal_title"), TEAL, 30))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var fit_scroll: Callable = func() -> void:
		scroll.custom_minimum_size.y = minf(640.0, maxf(0.0, size.y - 180.0))  # [PLACEHOLDER]
	resized.connect(fit_scroll)
	fit_scroll.call()
	column.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override(&"separation", 12)
	scroll.add_child(content)
	content.add_child(PlanBoardUI._label(Shuttle.text("terminal_hint"), DIM, 18))
	_lines = VBoxContainer.new()
	_lines.add_theme_constant_override(&"separation", 6)
	content.add_child(_lines)
	var books := HBoxContainer.new()
	books.name = "Books"
	books.add_theme_constant_override(&"separation", 12)
	for moon: String in Shuttle.MOONS:
		var book: Button = PlanBoardUI._button(Shuttle.text("terminal_book") % Shuttle.moon_name(moon))
		book.name = "Book_" + moon
		book.pressed.connect(_on_book.bind(moon))
		_moon_books[moon] = book
		books.add_child(book)
	content.add_child(books)
	_book_why = VBoxContainer.new()
	_book_why.name = "BookWhy"
	content.add_child(_book_why)
	content.add_child(PlanBoardUI._label(Shuttle.text("terminal_exp_title"), TEAL, 24))
	_exp_lines = VBoxContainer.new()
	_exp_lines.name = "ExpeditionLines"
	_exp_lines.add_theme_constant_override(&"separation", 4)
	content.add_child(_exp_lines)
	_exp_book = PlanBoardUI._button(Shuttle.text("terminal_exp_book") % "0")
	_exp_book.name = "Book_expedition"
	_exp_book.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_exp_book.pressed.connect(_on_book_expedition)
	content.add_child(_exp_book)
	for place: String in Shuttle.HAULS:
		var row := HaulRow.new()
		row.title = PlanBoardUI._label(Shuttle.text("terminal_haul_title") % Shuttle.haul_name(place), TEAL, 24)
		content.add_child(row.title)
		row.lines = VBoxContainer.new()
		row.lines.name = "HaulLines_" + place
		row.lines.add_theme_constant_override(&"separation", 4)
		content.add_child(row.lines)
		row.book = PlanBoardUI._button(Shuttle.text("terminal_haul_book") % "0")
		row.book.name = "Book_" + place
		row.book.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		row.book.pressed.connect(_on_book_haul.bind(place))
		content.add_child(row.book)
		_haul_rows[place] = row
	_larder_export_button = PlanBoardUI._button(PlayerText.clean("[PLACEHOLDER] Launch Larder silk export (%s CR)" % SP811.integer(GameState.LARDER_EXPORT_CREDITS)))
	_larder_export_button.name = "LarderExport"
	_larder_export_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_larder_export_button.pressed.connect(_on_larder_export)
	_larder_export_button.hide()
	content.add_child(_larder_export_button)
	_seal_button = PlanBoardUI._button(PlayerText.clean(OrangeSeal.line("ui_button")))
	_seal_button.name = "SealCrate"
	_seal_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_seal_button.pressed.connect(_on_seal_open)
	_seal_button.hide()
	content.add_child(_seal_button)
	_seal_box = VBoxContainer.new()
	_seal_box.name = "SealBox"
	_seal_box.add_theme_constant_override(&"separation", 6)
	_seal_box.hide()
	content.add_child(_seal_box)
	_seal_prompt = PlanBoardUI._label("", TEXT, 20)
	_seal_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_seal_box.add_child(_seal_prompt)
	_seal_choices = VBoxContainer.new()
	_seal_choices.name = "SealChoices"
	_seal_choices.add_theme_constant_override(&"separation", 6)
	_seal_box.add_child(_seal_choices)
	_status = PlanBoardUI._label("", TEXT, 18)
	_status.name = "Status"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	_close_button = PlanBoardUI._button("%s  (%s)" % [Shuttle.text("terminal_close"), Controls.key_label(&"ui_cancel")])
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_close_button.pressed.connect(close)
	column.add_child(_close_button)
	GameState.shuttle_license_changed.connect(_on_license_changed)
	GameState.larder_changed.connect(_on_license_changed)
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


## The names of the other people who would fly if this player booked now, as the game
## shows them elsewhere (CoopUI.player_name).
static func others_flying() -> Array[String]:
	var out: Array[String] = []
	for id: String in GameState.shuttle_party(GameState.local_player_id):
		if id != GameState.local_player_id:
			out.append(CoopUI.player_name(id))
	return out


func open() -> void:
	if QuestsUI.other_panel_open(get_tree(), self):
		return
	_focus_before = get_viewport().gui_get_focus_owner()
	_status.text = ""
	_seal_box.hide()
	_refresh()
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


## Who is at the terminal changes as people walk: look again while the panel is open.
func _process(delta: float) -> void:
	if not visible:
		return
	_watch += delta
	if _watch >= WATCH_S:
		_watch = 0.0
		_refresh()


## A teammate's exam can give the license while the panel is open.
func _on_license_changed() -> void:
	if visible:
		_refresh()


func _refresh() -> void:
	_party_ids = GameState.shuttle_party(GameState.local_player_id)
	for child: Node in _lines.get_children():
		_lines.remove_child(child)
		child.queue_free()
	var others: Array[String] = []
	for id: String in _party_ids:
		if id != GameState.local_player_id:
			others.append(CoopUI.player_name(id))
	for line: String in lines(GameClock.elapsed_days, GameState.shuttle_licensed, others):
		var label: Label = PlanBoardUI._label(line, TEXT, 20)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lines.add_child(label)
	_refresh_moon_books()
	_refresh_expedition(_party_ids.size())
	for place: String in _haul_rows:
		_refresh_haul(place, _party_ids.size())
	if _larder_export_button != null:
		var ready_to_fly: bool = int(GameState.larder_state.get("stage", 0)) == 6
		if not ready_to_fly:
			_keep_focus_from(_larder_export_button)
		_larder_export_button.visible = ready_to_fly
		_larder_export_button.disabled = _busy
	if _seal_button != null:
		var offered: bool = OrangeSeal.opens(GameState)
		if not offered:
			_keep_focus_from(_seal_button)
			_keep_focus_from(_seal_box)
		_seal_button.visible = offered and not _seal_box.visible
		_seal_button.disabled = _busy
		if not offered and _seal_box.visible:
			_seal_box.hide()
			if not _busy:  # our own press gets its own answer
				_status.text = PlayerText.clean(OrangeSeal.why_closed(GameState))


## `part` is about to be hidden, because somebody else sealed or launched the crate: a pad
## whose focus is on it moves to Close instead of being left with nothing to steer.
func _keep_focus_from(part: Control) -> void:
	if not is_visible_in_tree():
		return
	var held: Control = get_viewport().gui_get_focus_owner()
	if held != null and (held == part or part.is_ancestor_of(held)):
		_close_button.grab_focus()


## A day trip's Book button is grey while its window is closed or the trip would run past the
## recall, and a line says why (as the expedition's does), instead of a lit button that only repeats the window line.
func _refresh_moon_books() -> void:
	for child: Node in _book_why.get_children():
		_book_why.remove_child(child)
		child.queue_free()
	for moon: String in _moon_books:
		var closed: bool = not Shuttle.is_open(moon, GameClock.elapsed_days)
		var late: String = "" if closed else Shuttle.recall_problem(moon, GameClock.elapsed_days)
		var book: Button = _moon_books[moon]
		book.disabled = closed or late != ""
		book.tooltip_text = PlayerText.clean(Shuttle.window_line(moon, GameClock.elapsed_days)) if closed else late
		if book.disabled:
			var label: Label = PlanBoardUI._label(late if late != "" else PlayerText.clean(Shuttle.text("book_closed_text") % Shuttle.moon_name(moon)), DIM, 18)
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_book_why.add_child(label)
			if book.has_focus():
				_close_button.grab_focus()


## Redraws the expedition section for `people`. A traveller already away sees the away line.
func _refresh_expedition(people: int) -> void:
	for child: Node in _exp_lines.get_children():
		_exp_lines.remove_child(child)
		child.queue_free()
	var view: Dictionary = expedition_view(GameClock.elapsed_days, maxi(people, 1))
	var shown: Array[String] = []
	shown.assign(view["lines"])
	for line: String in shown:
		var label: Label = PlanBoardUI._label(line, TEXT, 18)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_exp_lines.add_child(label)
	_exp_total = int(view["total"])
	_exp_book.text = Shuttle.text("terminal_exp_book") % SP811.integer(_exp_total)
	_grey(_exp_book, String(view["problem"]) != "")


## Redraws the long-haul section (both hauls have hub scenes, so it is always shown).
func _refresh_haul(place: String, people: int) -> void:
	var row: HaulRow = _haul_rows[place]
	for child: Node in row.lines.get_children():
		row.lines.remove_child(child)
		child.queue_free()
	var view: Dictionary = haul_view(place, GameClock.elapsed_days, maxi(people, 1))
	var shown: Array[String] = []
	shown.assign(view["lines"])
	var away: bool = haul_party_away(_party_ids)
	if away:
		shown.append(Shuttle.text("haul_already_text"))
	for line: String in shown:
		var label: Label = PlanBoardUI._label(line, TEXT, 18)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.lines.add_child(label)
	row.total = int(view["total"])
	row.book.text = Shuttle.text("terminal_haul_book") % SP811.integer(row.total)
	_grey(row.book, away or _party_ids.is_empty() or String(view["problem"]) != "")


## True when the local traveller or anyone in `party` is already away on a trip (the host refuses
## the booking then, with the same line).
func haul_party_away(party: Array) -> bool:
	if GameState.shuttle_trips.has(GameState.local_player_id):
		return true
	for id: Variant in party:
		if GameState.shuttle_trips.has(str(id)):
			return true
	return false


## Greys `book` or lights it again. A greyed button takes no press, so the focus leaves it.
func _grey(book: Button, off: bool) -> void:
	if off:
		_keep_focus_from(book)
	book.disabled = off


## Books the long haul for the drawn party at the total shown (the host refuses if the price
## moved), then goes to the hub.
func _on_book_haul(place: String) -> void:
	if _busy:
		return
	_busy = true
	var ids: Array = []
	ids.assign(_party_ids)
	var problem: String = await FarmCommands.request(&"book_long_haul", [place, ids, _haul_rows[place].total])
	_busy = false
	if not is_inside_tree():
		return
	_status.text = problem
	_refresh()
	if problem == "":
		close()
		_enter_hub(place)


## Books the expedition for the drawn party at the total the section shows (the host
## refuses if the price moved), then goes to the hub as a day trip does.
func _on_book_expedition() -> void:
	if _busy:
		return
	_busy = true
	var ids: Array = []
	ids.assign(_party_ids)
	var problem: String = await FarmCommands.request(&"book_expedition", [Shuttle.DEIMOS, ids, _exp_total])
	_busy = false
	if not is_inside_tree():
		return
	_status.text = problem
	_refresh()
	if problem == "":
		close()
		_enter_hub(Shuttle.DEIMOS)


## Asks the host for a seat for exactly the party the panel last drew (their ids, this
## player first), so a walk-up or walk-off since is a refusal, not a surprise fare;
## the reason it refuses with is shown as it came.
func _on_book(moon: String) -> void:
	if _busy:
		return
	_busy = true
	# A plain list on the wire: the host takes texts, typed or not.
	var ids: Array = []
	ids.assign(_party_ids)
	var problem: String = await FarmCommands.request(&"book_shuttle", [moon, ids])
	_busy = false
	if not is_inside_tree():
		return
	_status.text = problem
	_refresh()
	if problem == "":
		# Booked and paid: the shuttle has left, and this screen is at the moon's hub.
		close()
		_enter_hub(moon)


func _on_larder_export() -> void:
	if _busy:
		return
	_busy = true
	_larder_export_button.disabled = true
	var problem: String = str(await FarmCommands.request(&"larder_export"))
	_busy = false
	if not is_inside_tree():
		return
	_status.text = problem
	_refresh()
	if problem == "":
		close()


## "Seal the crate": the jar first when the farm has known both waxes, else straight to the labels.
func _on_seal_open() -> void:
	_status.text = ""
	var waxes: Array[String] = OrangeSeal.waxes(GameState)
	_seal_wax = waxes[0] if waxes.size() == 1 else ""
	_seal_button.hide()
	_seal_box.show()
	_seal_step(waxes)


## Redraws the box's choices for the step it is on, and puts focus on the first.
func _seal_step(waxes: Array[String]) -> void:
	for child: Node in _seal_choices.get_children():
		_seal_choices.remove_child(child)
		child.queue_free()
	if _seal_wax == "":
		_seal_prompt.text = PlayerText.clean(OrangeSeal.line("ui_wax"))
		for wax: String in waxes:
			_seal_pick(OrangeSeal.line("ui_" + wax), "Wax_" + wax, _on_seal_wax.bind(wax))
	else:
		_seal_prompt.text = PlayerText.clean(OrangeSeal.line("ui_label"))
		for label: String in OrangeSeal.LABELS:
			_seal_pick(OrangeSeal.line("ui_" + label), "Label_" + label, _on_seal_label.bind(label))
	_seal_pick(OrangeSeal.line("ui_back"), "SealBack", _on_seal_back)
	(_seal_choices.get_child(0) as Control).grab_focus()


func _seal_pick(text: String, node_name: String, pressed: Callable) -> void:
	var button: Button = PlanBoardUI._button(PlayerText.clean(text))
	button.name = node_name
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.pressed.connect(pressed)
	_seal_choices.add_child(button)


func _on_seal_wax(wax: String) -> void:
	_seal_wax = wax
	_seal_step([])


func _on_seal_back() -> void:
	_seal_box.hide()
	_refresh()
	_seal_button.grab_focus()


## The host decides: "" seals it, Lin's kind answer for the wrong label leaves the box open to try again.
func _on_seal_label(label: String) -> void:
	if _busy:
		return
	_busy = true
	var problem: String = str(await FarmCommands.request(&"larder_seal", [_seal_wax, label]))
	_busy = false
	if not is_inside_tree() or not visible:
		return  # closed before the host answered: leave the focus where the player is now
	if problem == "":
		_status.text = PlayerText.clean(OrangeSeal.line("ui_sealed"))
		_seal_box.hide()
		_refresh()
		_close_button.grab_focus()
	else:
		_status.text = PlayerText.clean(problem)
		if _seal_box.visible:  # not when a friend sealed it first, or after closing and opening again
			_seal_step([])


## This screen goes to `moon`'s hub, unless it is there or on its way: a guest's screen
## follows the host's synced trip (SceneSwitcher.reconcile_trip), which can come first.
func _enter_hub(moon: String) -> void:
	var hub: String = ZoneData.hub_scene(StringName(moon))
	var current: Node = get_tree().current_scene if is_inside_tree() else null
	if hub == "" or (current != null and current.scene_file_path == hub):
		return
	if change_scene.is_valid():
		change_scene.call(hub)
	else:
		SceneSwitcher.go_to(hub)
