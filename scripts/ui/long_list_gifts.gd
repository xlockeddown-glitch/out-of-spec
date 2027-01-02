class_name LongListGifts
extends LongListPage
## The gifts page of Kestrel's Long List (StationGifts): what each is, where it will stand, and one
## button that gives it. The first press asks, and says that given is given; the second pays.

const LIST_WIDTH: float = 400.0

var picked: String = ""
var _rows: Dictionary[String, Button] = {}
var _stand: LongListStand
var _title: Label
var _blurb: Label
var _state: Label
var _act: Button
var _note: Label
var _armed: bool = false
var _waiting: bool = false


func _init() -> void:
	add_theme_constant_override(&"separation", 8)


func _ready() -> void:
	add_child(ScopeTheme.label(StationGifts.word("intro"), PaperTheme.MUTED, 16))
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override(&"separation", 16)
	add_child(sides)
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = LIST_WIDTH
	list.add_theme_constant_override(&"separation", 6)
	sides.add_child(list)
	for id: String in StationGifts.ids():
		var row: Button = ScopeTheme.button("", 18)
		row.name = id.to_pascal_case()
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.focus_entered.connect(pick.bind(id))
		row.pressed.connect(pick.bind(id))
		PadPlace.tag(row, id)
		_rows[id] = row
		list.add_child(row)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override(&"separation", 6)
	sides.add_child(side)
	_stand = LongListStand.new()
	side.add_child(_stand)
	_title = ScopeTheme.label("", PaperTheme.INK, 22)
	_blurb = ScopeTheme.label("", PaperTheme.MUTED, 16)
	_state = ScopeTheme.label("", PaperTheme.INK, 16)
	_act = ScopeTheme.button("", 20)
	_act.name = &"Act"
	FieldPanel.set_primary(_act)
	_act.pressed.connect(_on_act)
	PadPlace.tag(_act, "act", true)
	_note = ScopeTheme.label("", PaperTheme.INK, 16)
	for part: Control in [_title, _blurb, _state, _act, _note]:
		side.add_child(part)
	GameState.station_gifts_changed.connect(_on_changed)
	GuestMorning.watch(self, _on_changed)


func tab() -> String:
	return StationGifts.word("tab")


func picture() -> StringName:
	return &"house"


func open_page() -> void:
	var first: String = picked if _rows.has(picked) else StationGifts.ids()[0]
	picked = ""
	_waiting = false
	pick(first)


func close_page() -> void:
	_armed = false
	_stand.put(null)


func first_focus() -> Control:
	return _rows[picked]


func step_back() -> bool:
	if not _armed:
		return false
	_armed = false
	refresh()
	_rows[picked].grab_focus()
	return true


## Shows `id` on the stand. Another pick takes back a half pressed button.
func pick(id: String) -> void:
	if id == picked or not visible:
		return
	picked = id
	_armed = false
	_note.text = ""
	_show_model()
	refresh()


## One of each kind of part, side by side.
func _show_model() -> void:
	var holder := Node3D.new()
	var kinds: Array[String] = []
	var wide: float = 0.0
	var tall: float = 0.0
	for part: Dictionary in StationGifts.parts(picked):
		if part["kind"] in kinds:
			continue
		kinds.append(part["kind"])
		var model := StationGiftModel.of(part)
		var across: Vector2 = part["size"]
		model.position.x = wide + across.x * 0.5
		wide += across.x + 0.2
		tall = maxf(tall, part["height"])
		holder.add_child(model)
	for model: Node3D in holder.get_children():
		model.position.x -= (wide - 0.2) * 0.5
	_stand.put(holder, wide * 1.3, tall)


func _on_changed() -> void:
	if is_visible_in_tree():
		refresh()


func refresh() -> void:
	for id: String in _rows:
		_rows[id].text = "%s   %s" % [StationGifts.title(id), "given" if GameState.station_gifts.has(id) else "%s CR" % SP811.integer(StationGifts.price(id))]
	if picked == "":
		return
	mark_rows(_rows, picked)
	_title.text = StationGifts.title(picked)
	_blurb.text = str(StationGifts.row(picked)["blurb"])
	var given: Dictionary = GameState.station_gifts.get(picked, {})
	var price: int = StationGifts.price(picked)
	var short: int = price - GameState.credits
	var had_focus: bool = _act.has_focus()
	var where: String = StationGifts.place(picked)
	if not given.is_empty():
		_armed = false
		_act.text = "GIVEN"
		_state.text = ("%s %s" % [_giver(given), StationGifts.word("standing" if StationGifts.is_up(GameState.station_gifts, picked, GameClock.get_day_index()) else "building") % where]).strip_edges()
	else:
		_armed = _armed and short <= 0
		_act.text = ("PRESS AGAIN TO GIVE %s CR" if _armed else "GIVE  %s CR") % SP811.integer(price)
		_state.text = StationGifts.word("for_good") % where
		if short > 0:
			_state.text += " " + StationGifts.word("to_go") % SP811.integer(short)
	_act.disabled = not given.is_empty() or short > 0
	if had_focus and _act.disabled and not _waiting:
		_rows[picked].grab_focus()


## "Given by Ryan on day 62.", or "" when nobody knows.
func _giver(given: Dictionary) -> String:
	if str(given["by"]) == "":
		return ""
	var who: String = GameState.performer_name(given["by"])
	return "Given by %s on day %s." % ["you" if who == GameState.LEGACY_LOCAL_PERFORMER else who, SP811.integer(int(given["day"]))]


func _on_act() -> void:
	if _waiting:
		return
	if not _armed:
		_armed = true
		refresh()
		return
	_armed = false
	_waiting = true
	var asked: String = picked
	var answer: Variant = await FarmCommands.request(&"give_to_station", [asked])
	_waiting = false
	if not is_inside_tree() or not is_visible_in_tree():
		return
	refresh()
	if asked == picked and answer is String:
		_note.text = answer if answer != "" else StationGifts.word("thanks")
	if _act.disabled and _act.has_focus():
		_rows[picked].grab_focus()
