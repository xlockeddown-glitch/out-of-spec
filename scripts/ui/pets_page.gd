class_name PetsPage
extends LongListPage
## The page PETS of Kestrel's Long List (SpecialPets): companions and show tarantulas. The list is on
## the left, and what is picked turns on the stand at the right with its price and one button: BUY,
## pressed twice. A companion that is yours is called out or sent home with the same button.

## [PLACEHOLDER] words.
const STAND_M: float = 6.0
const BUY: String = "BUY  %s CR"
const BUY_AGAIN: String = "PRESS AGAIN TO PAY %s CR"

var picked: String = ""
var _rows: Dictionary[String, Button] = {}
var _stand: LongListStand
var _title: Label
var _blurb: Label
var _state: Label
var _act: Button
var _note: Label
## BUY has been pressed once for what is picked.
var _armed: bool = false
var _waiting: bool = false


func _init() -> void:
	add_theme_constant_override(&"separation", 8)


func _ready() -> void:
	add_child(ScopeTheme.label(SpecialPets.line("intro"), PaperTheme.MUTED, 16))
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override(&"separation", 16)
	add_child(sides)
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = LongListUI.LIST_WIDTH
	list.add_theme_constant_override(&"separation", 6)
	sides.add_child(list)
	for id: String in SpecialPets.ids():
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
	side.add_child(_title)
	_blurb = ScopeTheme.label("", PaperTheme.MUTED, 16)
	side.add_child(_blurb)
	_state = ScopeTheme.label("", PaperTheme.INK, 16)
	side.add_child(_state)
	_act = ScopeTheme.button("", 20)
	_act.name = &"Act"
	FieldPanel.set_primary(_act)
	_act.pressed.connect(_on_act)
	PadPlace.tag(_act, "act", true)
	side.add_child(_act)
	_note = ScopeTheme.label("", PaperTheme.INK, 16)
	_note.name = &"Note"
	side.add_child(_note)
	GameState.pets_changed.connect(_on_changed)
	GameState.show_tarantulas_changed.connect(_on_changed)


func tab() -> String:
	return SpecialPets.line("tab")


func picture() -> StringName:
	return &"paw"


func open_page() -> void:
	_waiting = false
	_armed = false
	var first: String = picked if _rows.has(picked) else SpecialPets.ids()[0]
	picked = ""
	pick(first)


func close_page() -> void:
	_armed = false
	_stand.put(null)


func first_focus() -> Control:
	return _rows[picked]


## Takes back a BUY that waits for its second press.
func step_back() -> bool:
	if not _armed:
		return false
	_armed = false
	refresh()
	_rows[picked].grab_focus()
	return true


## Shows `id` on the stand. Another pick takes back a half pressed BUY.
func pick(id: String) -> void:
	if id == picked or not is_visible_in_tree():
		return
	picked = id
	_armed = false
	_note.text = ""
	if SpecialPets.is_companion(id):
		var pet: PetModel = PetModel.make(id)
		pet.pace = 0.35
		_show(pet, pet.wide_m, pet.tall_m)
	else:
		var tank: ShowTank = ShowTank.make(id)
		_show(tank, tank.outside().x, tank.outside().y)
	refresh()


## The stand was made for things of a few meters, so what is smaller is shown larger than life.
func _show(what: Node3D, wide_m: float, tall_m: float) -> void:
	var holder := Node3D.new()
	var larger: float = STAND_M / maxf(wide_m, tall_m)
	what.scale = Vector3.ONE * larger
	holder.add_child(what)
	_stand.put(holder, wide_m * larger * 1.25, tall_m * larger)


func _on_changed() -> void:
	if is_visible_in_tree():
		refresh()


func refresh() -> void:
	for id: String in _rows:
		_rows[id].text = "%s   %s" % [SpecialPets.title(id), _short_state(id)]
	if picked == "":
		return
	mark_rows(_rows, picked)
	_title.text = SpecialPets.title(picked)
	_blurb.text = SpecialPets.blurb(picked)
	var owned: bool = _owned(picked)
	if owned:
		_armed = false
	_state.text = _long_state(picked)
	var price: String = SP811.integer(SpecialPets.price(picked))
	var had_focus: bool = _act.has_focus()
	if not owned:
		_act.text = (BUY_AGAIN if _armed else BUY) % price
		_act.disabled = GameState.credits < SpecialPets.price(picked)
	elif SpecialPets.is_companion(picked):
		_act.text = "SEND HOME" if _is_out(picked) else "CALL OUT"
		_act.disabled = false
	else:
		_act.text = "SHE IS IN THE DOME"
		_act.disabled = true
	if had_focus and _act.disabled and not _waiting:
		_rows[picked].grab_focus()


func _owned(id: String) -> bool:
	return SpecialPets.is_owned(GameState, id, GameState.local_player_id)


func _is_out(id: String) -> bool:
	return GameState.active_pet(GameState.local_player_id) == id


## [PLACEHOLDER] words for a row's right end.
func _short_state(id: String) -> String:
	if not _owned(id):
		return "%s CR" % SP811.integer(SpecialPets.price(id))
	if not SpecialPets.is_companion(id):
		return "in the dome"
	return "out with you" if _is_out(id) else "at home"


func _long_state(id: String) -> String:
	if _owned(id):
		return SpecialPets.bought_text(GameState, id) if SpecialPets.is_tarantula(id) else "Yours. The pets panel calls them out too."
	var short: int = SpecialPets.price(id) - GameState.credits
	if short > 0:
		return "%s CR to go." % SP811.integer(short)
	return "This pet is only for you, and you keep it for good." if SpecialPets.is_companion(id) else "She lives in the dome for the whole farm to see."


func _on_act() -> void:
	if _waiting:
		return
	var asked: String = picked
	var owned: bool = _owned(asked)
	if not owned and not _armed:
		_armed = true
		refresh()
		return
	_armed = false
	_waiting = true
	var answer: Variant
	if owned:
		answer = await FarmCommands.request(&"set_active_pet", ["" if _is_out(asked) else asked])
	else:
		answer = await FarmCommands.request(&"buy_pet", [asked])
	_waiting = false
	if not is_inside_tree() or not is_visible_in_tree():
		return
	refresh()
	if asked == picked and answer is String:
		_note.text = answer if answer != "" else "" if owned else "Sold. She's crossed it off her list."
