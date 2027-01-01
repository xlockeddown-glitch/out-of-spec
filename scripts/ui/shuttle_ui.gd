class_name ShuttleUI
extends Control
## The landing pad terminal's panel (biomes.md section 6 step 12): a card for each place the
## shuttle goes, with its launch window, its price and its Book button. Above them the fare, whether the farm holds the shuttle license
## the party that would fly (everyone on the farm at the terminal, GameState.shuttle_party)
## with the total fare. A press sends `book_shuttle` with
## that party's size and shows the reason it came back with. A booking that goes through (Phobos or Deimos) takes
## this screen to the moon's hub at once. Esc closes it.

## [PLACEHOLDER] The panel's width, and what it needs beside its list with the edge it keeps clear, px.
const WIDTH: float = 1120.0
const CHROME_PX: float = 330.0
## [PLACEHOLDER] The name on a moon's card.
const DAY_TRIP: String = "Day trip to %s"
## Each place has a card of its own color; the ones not named here are blue.
const MOON_COLORS: Dictionary[String, Color] = { Shuttle.PHOBOS: PaperTheme.PEACH, Shuttle.HULLABALOO: PaperTheme.LILAC }
## How often the open panel looks at who is at the terminal, in seconds.
const WATCH_S: float = 0.5
## The fare, the party and the license, for every trip.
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
## A place's card: its state chip and its price at the right of its name, its lines and its Book button.
class PlaceCard:
	var column: VBoxContainer
	var title: Label
	var chip: PanelContainer
	var price: Label
	var lines: VBoxContainer
	## Why the button is grey, where the lines don't say it (the day trips).
	var why: Label
	var book: Button


var _moon_cards: Dictionary[String, PlaceCard] = {}
## The farm's own moon (OwnMoon), shown from the day the tug has brought it.
var _own_card: PlaceCard
var _exp_card: PlaceCard
## The total the section last showed: what Book sends, so the host can refuse a changed price.
var _exp_total: int = 0
class HaulRow extends PlaceCard:
	var total: int


var _haul_rows: Dictionary[String, HaulRow] = {}
## The card for the silk crate's launch and its seal, while there is one to see to.
var _crate_card: Control
var _larder_export_button: Button
var _larder_notice: Label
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
	var rate: float = GameState.skill_perk("shuttle_fare", GameState.local_player_id)
	var held: int = GameState.free_haul_supplies(elapsed_days)
	var cost: Dictionary = Shuttle.expedition_cost(people, held, rate)
	out.append(Shuttle.text("terminal_exp_cost") % [SP811.integer(int(cost["fare"])), SP811.integer(Shuttle.fare(rate)), SP811.integer(people),
		SP811.integer(int(cost["supplies"])), SP811.integer(int(cost["needed"])), SP811.integer(held), SP811.integer(int(cost["total"]))])
	var permit: String = "expedition_permit"
	var problem: String = Shuttle.expedition_problem(Shuttle.DEIMOS, GameState.lab_level(), GameState.shuttle_licensed, GameState.credits, people,
		elapsed_days, ZoneData.is_playable(&"deimos"), GameState.lab_gate_level(permit), GameState.lab_gate_open(permit),
		GameState.expedition_quest_taken(GameState.local_player_id), held, rate)
	if problem == "":
		problem = Shuttle.haul_stock_problem(GameState.camp_supplies, cost)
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
	var held: int = GameState.free_haul_supplies(elapsed_days)
	var rate: float = GameState.skill_perk("shuttle_fare", GameState.local_player_id)
	var cost: Dictionary = Shuttle.haul_cost(place, people, held, rate)
	out.append(Shuttle.text("terminal_haul_cost") % [SP811.integer(int(cost["fare"])), SP811.integer(Shuttle.haul_fare(place, rate)), SP811.integer(people),
		SP811.integer(int(cost["supplies"])), SP811.integer(int(cost["needed"])), SP811.integer(held), SP811.integer(int(cost["total"]))])
	var permit: String = "expedition_permit"
	var problem: String = Shuttle.haul_problem(place, GameState.lab_level(), GameState.shuttle_licensed, GameState.credits, people,
		elapsed_days, ZoneData.is_playable(StringName(place)), GameState.lab_gate_level(permit),
		GameState.lab_gate_open(permit), held, rate)
	if problem == "":
		problem = Shuttle.haul_stock_problem(GameState.camp_supplies, cost)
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
		if moon == Shuttle.HULLABALOO and not GameState.has_reached(Shuttle.PHOBOS):
			continue
		out.append_array(moon_lines(moon, elapsed_days, licensed))
	out.append_array(party_lines(licensed, others))
	return out


## What `moon`'s own card says: its window, and the warning when the lab's level is low for it.
static func moon_lines(moon: String, elapsed_days: float, licensed: bool) -> Array[String]:
	var out: Array[String] = [Shuttle.window_line(moon, elapsed_days)]
	if licensed:
		var zone: StringName = Shuttle.trip_zone(moon)
		if zone != &"":
			var warning: String = ZoneData.warning_text(zone, GameState.lab_level())
			if warning != "":
				out.append(warning)
	if moon == Shuttle.HULLABALOO and GameState.hullabaloo_voucher == Hullabaloo.HELD:
		out.append(Hullabaloo.line("voucher_held"))
	return out


## What holds for every trip: the fare, who goes, what that comes to, and the license.
static func party_lines(licensed: bool, others: Array[String]) -> Array[String]:
	var rate: float = GameState.skill_perk("shuttle_fare", GameState.local_player_id)
	var out: Array[String] = [Shuttle.text("terminal_fare") % SP811.integer(Shuttle.fare(rate))]
	if others.is_empty():
		out.append(Shuttle.text("terminal_party_alone"))
	else:
		out.append(Shuttle.text("terminal_party") % [SP811.integer(others.size() + 1), " and ".join(others)])
	out.append(Shuttle.text("terminal_total") % SP811.integer(Shuttle.fare(rate) * (others.size() + 1)))
	if GameState.hullabaloo_voucher == Hullabaloo.HELD and GameState.has_reached(Shuttle.PHOBOS):
		out.append(Hullabaloo.line("voucher_total") % SP811.integer(Hullabaloo.fare(GameState.hullabaloo_voucher, others.size() + 1)))
	out.append(Shuttle.text("terminal_licensed") if licensed else Shuttle.text("terminal_unlicensed"))
	return out


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shell: FieldPanel = FieldPanel.build(self, Shuttle.text("terminal_title").to_upper(), WIDTH, false, &"rocket", PaperTheme.BLUE)
	shell.note.text = Shuttle.text("terminal_hint")
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var fit_scroll: Callable = func() -> void:
		scroll.custom_minimum_size.y = clampf(size.y - CHROME_PX, 120.0, 720.0)  # [PLACEHOLDER]
	resized.connect(fit_scroll)
	fit_scroll.call()
	shell.body.add_child(scroll)
	var content: VBoxContainer = FieldPanel.stack(FieldPanel.ring_room(scroll), 12)
	_lines = FieldPanel.card(content, 4)
	var trips: HBoxContainer = FieldPanel.side_by_side(content)
	for moon: String in Shuttle.MOONS:
		# Hullabaloo has a row to itself: it is not on the timetable's first page until somebody has been to Phobos.
		var row: Node = content if moon == Shuttle.HULLABALOO else trips as Node
		var card: PlaceCard = _place_card(PlaceCard.new(), row, DAY_TRIP % Shuttle.moon_name(moon),
			Shuttle.text("terminal_book") % Shuttle.moon_name(moon), _on_book.bind(moon), MOON_COLORS.get(moon, PaperTheme.BLUE))
		card.book.name = "Book_" + moon
		_moon_cards[moon] = card
	_own_card = _place_card(PlaceCard.new(), content, "", "", _on_book_own, PaperTheme.MINT)
	_own_card.book.name = "Book_" + Shuttle.OWN
	_own_card.lines.name = "OwnMoonLines"
	_exp_card = _place_card(PlaceCard.new(), content, Shuttle.text("terminal_exp_title"), "", _on_book_expedition, PaperTheme.HONEY)
	_exp_lines = _exp_card.lines
	_exp_lines.name = "ExpeditionLines"
	_exp_book = _exp_card.book
	_exp_book.name = "Book_expedition"
	for place: String in Shuttle.HAULS:
		var row := _place_card(HaulRow.new(), content, Shuttle.text("terminal_haul_title") % Shuttle.haul_name(place), "",
			_on_book_haul.bind(place), PaperTheme.GREEN if _haul_rows.is_empty() else PaperTheme.PEACH) as HaulRow
		row.lines.name = "HaulLines_" + place
		row.book.name = "Book_" + place
		_haul_rows[place] = row
	var crate: VBoxContainer = FieldPanel.card(content, 8)
	_crate_card = crate.get_parent() as Control
	_larder_notice = ScopeTheme.label("Lin also buys everything in the harvest bin, including animal gifts.", PaperTheme.INK, FieldPanel.SMALL)
	crate.add_child(_larder_notice)
	_larder_export_button = _crate_key(crate, "Export silk for %s CR" % SP811.integer(GameState.LARDER_EXPORT_CREDITS), "LarderExport", _on_larder_export)
	_larder_export_button.hide()
	_seal_button = _crate_key(crate, OrangeSeal.line("ui_button"), "SealCrate", _on_seal_open)
	_seal_button.hide()
	_seal_box = FieldPanel.stack(crate, 6)
	_seal_box.name = "SealBox"
	_seal_box.hide()
	_seal_prompt = ScopeTheme.label("", PaperTheme.INK, FieldPanel.BODY)
	_seal_box.add_child(_seal_prompt)
	_seal_choices = FieldPanel.stack(_seal_box, 6)
	_seal_choices.name = "SealChoices"
	_status = ScopeTheme.label("", PaperTheme.WARN, FieldPanel.SMALL)
	_status.name = "Status"
	shell.body.add_child(_status)
	_close_button = shell.close_key("%s  (%s)" % [Shuttle.text("terminal_close").to_upper(), Controls.key_label(&"ui_cancel")], close)
	GameState.shuttle_license_changed.connect(_on_license_changed)
	GameState.larder_changed.connect(_on_license_changed)
	GameState.own_moon_changed.connect(_on_license_changed)
	GameState.hullabaloo_voucher_changed.connect(_on_license_changed)
	hide()


## Fills in `card` and puts it in `parent`: name, chip and price, then the lines, then the Book button.
static func _place_card(card: PlaceCard, parent: Node, title: String, book: String, pressed: Callable, color: Color) -> PlaceCard:
	card.column = FieldPanel.card(parent, 6)
	PaperTheme.paint(card.column, color)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 14)
	card.column.add_child(top)
	card.title = ScopeTheme.label(title, PaperTheme.TITLE_INK, PaperTheme.HEADING_SIZE)
	card.title.add_theme_font_override(&"font", NotebookUI.hand_font())
	card.title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(card.title)
	card.chip = FieldPanel.chip()
	card.chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(card.chip)
	card.price = ScopeTheme.label("", PaperTheme.INK, 24)
	card.price.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_child(card.price)
	card.lines = FieldPanel.stack(card.column, 4)
	card.why = ScopeTheme.label("", PaperTheme.WARN, FieldPanel.SMALL)
	card.why.hide()
	card.column.add_child(card.why)
	# Two cards side by side keep their buttons in line.
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.column.add_child(gap)
	card.book = ScopeTheme.button(book)
	card.book.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	card.book.pressed.connect(pressed)
	card.column.add_child(card.book)
	return card


static func _crate_key(parent: Node, words: String, node_name: String, pressed: Callable) -> Button:
	var button: Button = ScopeTheme.button(PlayerText.clean(words))
	button.name = node_name
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.pressed.connect(pressed)
	parent.add_child(button)
	return button


## The chip beside a place's name: its window now. [PLACEHOLDER] words.
static func _show_window(card: PlaceCard, open: bool, late: bool = false) -> void:
	if open and not late:
		FieldPanel.set_chip(card.chip, "WINDOW OPEN", PaperTheme.GREEN)
	else:
		FieldPanel.set_chip(card.chip, "TOO LATE TODAY" if late else "WINDOW CLOSED", PaperTheme.HONEY if late else NotebookPaper.PAPER_EDGE)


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
	var others: Array[String] = []
	for id: String in _party_ids:
		if id != GameState.local_player_id:
			others.append(CoopUI.player_name(id))
	FieldPanel.set_lines(_lines, party_lines(GameState.shuttle_licensed, others))
	_refresh_moon_books()
	_refresh_own_moon(maxi(_party_ids.size(), 1))
	_refresh_expedition(_party_ids.size())
	for place: String in _haul_rows:
		_refresh_haul(place, _party_ids.size())
	if _larder_export_button != null:
		var ready_to_fly: bool = int(GameState.larder_state.get("stage", 0)) == 6
		if not ready_to_fly:
			_keep_focus_from(_larder_export_button)
		_larder_notice.visible = ready_to_fly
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
	_crate_card.visible = _larder_export_button.visible or _seal_button.visible or _seal_box.visible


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
	var rate: float = GameState.skill_perk("shuttle_fare", GameState.local_player_id)
	for moon: String in _moon_cards:
		var card: PlaceCard = _moon_cards[moon]
		if moon == Shuttle.HULLABALOO:
			var known: bool = GameState.has_reached(Shuttle.PHOBOS)
			if not known:
				_keep_focus_from(card.book)
			(card.column.get_parent() as Control).visible = known
		var closed: bool = not Shuttle.is_open(moon, GameClock.elapsed_days)
		var late: String = "" if closed else Shuttle.recall_problem(moon, GameClock.elapsed_days)
		FieldPanel.set_lines(card.lines, moon_lines(moon, GameClock.elapsed_days, GameState.shuttle_licensed))
		_show_window(card, not closed, late != "")
		var going: int = maxi(_party_ids.size(), 1)
		card.price.text = "%s CR" % SP811.integer(0 if moon == Shuttle.HULLABALOO and GameState.hullabaloo_voucher == Hullabaloo.HELD else Shuttle.fare(rate) * going)
		card.book.tooltip_text = PlayerText.clean(Shuttle.window_line(moon, GameClock.elapsed_days)) if closed else late
		_grey(card.book, closed or late != "")
		card.why.visible = card.book.disabled
		if card.book.disabled:
			card.why.text = late if late != "" else PlayerText.clean(Shuttle.text("book_closed_text") % Shuttle.moon_name(moon))


## What the own moon's card says for `people` flying at `elapsed_days` ({ lines, problem }), or {}
## while the farm has none to fly to. The host checks again with the same rule (OwnMoon.trip_problem).
static func own_moon_view(elapsed_days: float, people: int) -> Dictionary:
	var record: Dictionary = GameState.own_moon
	if not OwnMoon.is_here(record, floori(elapsed_days) + 1):
		return {}
	var problem: String = PlayerText.clean(OwnMoon.trip_problem(record, GameState.lab_level(), GameState.shuttle_licensed, people, elapsed_days))
	var out: Array[String] = [PlayerText.clean(OwnMoon.line("trip_near")) % Shuttle.clock_text(OwnMoon.trip_end(elapsed_days))]
	if OwnMoon.first_landing(record).is_empty():
		out.append(PlayerText.clean(OwnMoon.line("trip_first")))
	if problem != "":
		out.append(problem)
	return { "lines": out, "problem": problem }


func _refresh_own_moon(people: int) -> void:
	var view: Dictionary = own_moon_view(GameClock.elapsed_days, people)
	var card: Control = _own_card.column.get_parent() as Control
	if view.is_empty():
		_keep_focus_from(_own_card.book)
	card.visible = not view.is_empty()
	if view.is_empty():
		return
	var late: bool = OwnMoon.too_late(GameClock.elapsed_days)
	_own_card.title.text = OwnMoon.line("trip_title") % GameState.own_moon["name"]
	_own_card.book.text = OwnMoon.line("trip_book") % GameState.own_moon["name"]
	_own_card.price.text = OwnMoon.line("trip_price")
	FieldPanel.set_lines(_own_card.lines, view["lines"], view["problem"])
	FieldPanel.set_chip(_own_card.chip, OwnMoon.line("trip_chip_late" if late else "trip_chip"), PaperTheme.HONEY if late else PaperTheme.GREEN)
	_grey(_own_card.book, view["problem"] != "")


## Redraws the expedition section for `people`. A traveller already away sees the away line.
func _refresh_expedition(people: int) -> void:
	var view: Dictionary = expedition_view(GameClock.elapsed_days, maxi(people, 1))
	FieldPanel.set_lines(_exp_lines, view["lines"], view["problem"])
	_show_window(_exp_card, Shuttle.is_open(Shuttle.DEIMOS, GameClock.elapsed_days))
	_exp_total = int(view["total"])
	_exp_card.price.text = "%s CR" % SP811.integer(_exp_total)
	_exp_book.text = Shuttle.text("terminal_exp_book") % SP811.integer(_exp_total)
	_grey(_exp_book, String(view["problem"]) != "")


## Redraws the long-haul section (both hauls have hub scenes, so it is always shown).
func _refresh_haul(place: String, people: int) -> void:
	var row: HaulRow = _haul_rows[place]
	var view: Dictionary = haul_view(place, GameClock.elapsed_days, maxi(people, 1))
	var shown: Array[String] = []
	shown.assign(view["lines"])
	var away: bool = haul_party_away(_party_ids)
	if away:
		shown.append(Shuttle.text("haul_already_text"))
	FieldPanel.set_lines(row.lines, shown, Shuttle.text("haul_already_text") if away else str(view["problem"]))
	_show_window(row, Shuttle.haul_open(place, GameClock.elapsed_days))
	row.total = int(view["total"])
	row.price.text = "%s CR" % SP811.integer(row.total)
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


## The same for the farm's own moon.
func _on_book_own() -> void:
	if _busy:
		return
	_busy = true
	var ids: Array = []
	ids.assign(_party_ids)
	var problem: String = await FarmCommands.request(&"book_own_moon", [ids])
	_busy = false
	if not is_inside_tree():
		return
	_status.text = PlayerText.clean(problem)
	_refresh()
	if problem == "":
		close()
		_enter_hub(Shuttle.OWN)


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
	_crate_key(_seal_choices, text, node_name, pressed)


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
