class_name HouseUI
extends Control
## Slice 331: the HOUSE panel, a catalogue in sections with one open at a time: shop pieces to
## buy, pieces to place in the HouseWing, the ones that stand there (move or take back), fish
## to mount, dishes to display, the pet in the bed, and the rooms to build.
## A change is noted and shown once a frame, and a row is kept for as long as its thing is
## there: only its words, its buttons and its place change (_show_rows).
## Every number, name and player-facing line is a [PLACEHOLDER].

const PANEL_WIDTH: float = 720.0
const PANEL_MARGIN: float = 24.0
## The list's height, and what stands around it: a larger text size leaves less for the list.
const LIST_HEIGHT: float = 440.0
const AROUND_PX: float = 500.0

const TAB_BUY: int = 0
const TAB_PLACE: int = 1
const TAB_PLACED: int = 2
const TAB_FISH: int = 3
const TAB_DISHES: int = 4
const TAB_PETS: int = 5
const TAB_ROOMS: int = 6
const TAB_NAMES: Array[String] = ["BUY", "PLACE", "IN THE HOUSE", "FISH", "DISHES", "PETS", "ROOMS"]
## The picture and the color of each section's key.
const TAB_LOOKS: Array[Array] = [[&"coin", PaperTheme.HONEY], [&"hand", PaperTheme.GREEN], [&"house", PaperTheme.PEACH], [&"fish", PaperTheme.BLUE],
	[&"pot", PaperTheme.MINT], [&"paw", PaperTheme.LILAC], [&"door", PaperTheme.HONEY]]
const TAB_STICKER: float = 26.0
## A piece from this price on is bought with two presses, as a room is [PLACEHOLDER].
const DEAR_CR: int = 300
## The second press counts only this long after the last one, so a double-click only asks [PLACEHOLDER].
const SECOND_PRESS_MS: int = 600

## On a row: what it is made of. A row with another make is built anew.
const MAKE: StringName = &"make"
## On a button: what it does now.
const ACT: StringName = &"act"

var wing: HouseWing
## The section that shows. It is the same one when the panel opens again after a placement.
var tab: int = TAB_BUY
## How often the rows were gone through (for tests).
var refreshes: int = 0
var _tab_buttons: Array[Button] = []
var _rows: VBoxContainer
## The rows that show, by key.
var _made: Dictionary[String, Control] = {}
var _scroll: ScrollContainer
var _note: Label
var _slots: Label
var _cash: Label
var _floor_pick: OptionButton
var _close_button: Button
var _pet_picker: OptionButton
## What the player picked in the lists: "pet", "mount" and "stand", each an id.
var _picked: Dictionary[String, String] = {}
## The kind of fish whose every catch shows, or "".
var _all_of: String = ""
## The key of the button that was pressed once and buys with the next press, or "".
var _armed: String = ""
## When that button was last pressed, in ms.
var _armed_at: int = 0
## Where the focus was when the list gave way to the placing (PadPlace.note).
var _left: Dictionary = {}


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	theme = PaperTheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	center.offset_left = PANEL_MARGIN
	center.offset_right = PANEL_MARGIN + PANEL_WIDTH
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = ScopeTheme.SHELL
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	panel.add_child(column)
	column.add_child(_header())
	var glass := PanelContainer.new()
	glass.theme_type_variation = ScopeTheme.GLASS
	column.add_child(glass)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override(&"separation", 8)
	glass.add_child(inner)
	_slots = ScopeTheme.label("", PaperTheme.INK, 18)
	inner.add_child(_slots)
	var floor_row := HBoxContainer.new()
	var floor_label: Label = ScopeTheme.label("Floor:", PaperTheme.INK, 18)
	floor_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	floor_row.add_child(floor_label)
	_floor_pick = OptionButton.new()
	var floor_names: Dictionary = House.floor_names()
	for floor_idx: int in floor_names:
		_floor_pick.add_item(floor_names[floor_idx], floor_idx)
	_floor_pick.item_selected.connect(_select_floor)
	floor_row.add_child(_floor_pick)
	inner.add_child(floor_row)
	var tabs := HFlowContainer.new()
	inner.add_child(tabs)
	for index: int in TAB_NAMES.size():
		var button: Button = ScopeTheme.button(TAB_NAMES[index])
		_dress_tab(button, TAB_LOOKS[index][0], TAB_LOOKS[index][1])
		button.pressed.connect(_show_tab.bind(index))
		tabs.add_child(button)
		_tab_buttons.append(button)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(0, LIST_HEIGHT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.add_theme_constant_override(&"scrollbar_h_separation", 8)
	inner.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override(&"separation", 8)
	_scroll.add_child(_rows)
	_note = ScopeTheme.label("", PaperTheme.WARN, 16)
	inner.add_child(_note)
	_close_button = ScopeTheme.button("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"))
	PaperTheme.tint(_close_button, PaperTheme.PEACH)
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_close_button.pressed.connect(hide)
	column.add_child(_close_button)
	GameState.house_changed.connect(_note_change)
	GameState.credits_changed.connect(func(_credits: int) -> void: _note_change())
	GameState.cooking_changed.connect(_note_change)
	GameState.pets_changed.connect(_note_change)
	GameState.skill_leveled.connect(func(who: String, skill: String, _level: int) -> void:
		if who == GameState.local_player_id and skill == "decorating":
			_note_change())
	visibility_changed.connect(_visibility_changed)
	set_process(false)
	hide()


## The open section's key is off, but not gray: it is filled dark with light writing, so it says where you are.
## The ring of the key that has the focus is an outline, and no other key is dark.
static func _dress_tab(button: Button, picture: StringName, color: Color) -> void:
	PaperTheme.tint(button, color, TAB_STICKER + 12.0, 12.0)
	PaperTheme.keep_on(button, NotebookPaper.CLOTH_DARK)
	button.add_theme_color_override(&"font_disabled_color", NotebookPaper.PAPER)
	var used := button.get_theme_stylebox(&"disabled") as StyleBoxFlat
	used.content_margin_left = TAB_STICKER + 12.0
	used.content_margin_right = 12.0
	PaperTheme.pin(button, PaperSticker.new(picture, color, TAB_STICKER), 7.0)


func _header() -> PanelContainer:
	var header := PanelContainer.new()
	header.theme_type_variation = ScopeTheme.HEADER
	var row := HBoxContainer.new()
	header.add_child(row)
	var title := Label.new()
	title.text = "HOUSE"
	title.theme_type_variation = ScopeTheme.TITLE
	row.add_theme_constant_override(&"separation", 14)
	row.add_child(title)
	PaperTheme.dress_title(title, &"house", PaperTheme.PEACH)
	_cash = ScopeTheme.label("", PaperTheme.INK, 20)
	_cash.autowrap_mode = TextServer.AUTOWRAP_OFF
	_cash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_cash)
	return header


## Opens the panel on the floor it was on, so a room is furnished without picking it each time.
func open() -> void:
	_note.text = ""
	_armed = ""
	_picked.clear()
	_all_of = ""
	_show_beside_the_floor()
	_show_tab(tab)
	_tab_buttons[tab].grab_focus()


func _show_beside_the_floor() -> void:
	_scroll.custom_minimum_size.y = minf(LIST_HEIGHT, get_viewport_rect().size.y - AROUND_PX)
	show()
	if wing != null:
		wing.view_floor(_floor() if House.floors(GameState.house_state).has(_floor()) else 0, PANEL_WIDTH + 2.0 * PANEL_MARGIN)


## The panel goes while the piece is placed. The pad or the keys that picked it steer it.
func _give_way() -> void:
	_left = PadPlace.note(_rows)
	wing.from_list(_come_back, not _left.is_empty() and not _left["hidden"])
	hide()


## Back from a placing that was cancelled with a button: the same section, on the row it left.
func _come_back() -> void:
	_note.text = ""
	_armed = ""
	_show_beside_the_floor()
	_refresh()
	if _left.is_empty():
		_tab_buttons[tab].grab_focus()
		return
	_left["hidden"] = false
	var button: Control = _left["owner"]
	if _rows.is_ancestor_of(button) and PadPlace.can_press(button):
		button.grab_focus()
	else:
		PadPlace.put_back(_rows, _left, _tab_buttons[tab])


func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		hide()


## Runs only in a frame after a change was noted.
func _process(_delta: float) -> void:
	_refresh()


func _select_floor(index: int) -> void:
	if wing != null:
		wing.view_floor(_floor_pick.get_item_id(index), PANEL_WIDTH + 2.0 * PANEL_MARGIN)
	_refresh()


func _show_tab(index: int) -> void:
	tab = index
	_all_of = ""
	_disarm()
	_scroll.scroll_vertical = 0
	_refresh()


func _visibility_changed() -> void:
	if not visible and is_instance_valid(wing) and not wing.placing():
		wing.restore_camera()


func _floor() -> int:
	return maxi(0, _floor_pick.get_selected_id()) if _floor_pick != null else 0


## However much changes in a frame, it is shown once.
func _note_change() -> void:
	if visible:
		set_process(true)


func _refresh() -> void:
	set_process(false)
	if not visible:
		return
	refreshes += 1
	var level: int = GameState.skill_level("decorating", GameState.local_player_id)
	_cash.text = "%s CR" % SP811.integer(GameState.credits)
	var rooms: Dictionary = House.floors(GameState.house_state)
	for i: int in _floor_pick.item_count:
		_floor_pick.set_item_disabled(i, not rooms.has(_floor_pick.get_item_id(i)))
	if not rooms.has(_floor()):
		_floor_pick.select(0)
		if wing != null:
			wing.view_floor(0, PANEL_WIDTH + 2.0 * PANEL_MARGIN)
	_slots.text = "You use %s of %s decor slots at Decorating %s. House size: %s." % [
		SP811.integer(House.slots_used(GameState.house_state)), SP811.integer(House.slot_cap(level)), SP811.integer(level),
		House.TIER_NAMES[int(GameState.house_state.get("tier", 0))]]
	if House.bought_room(_floor()) != "":
		_slots.text = "You use %s of %s decor slots in the %s. The number is the same at any Decorating level." % [SP811.integer(House.slots_used(GameState.house_state, _floor())),
			SP811.integer(House.slots_for(_floor(), level)), rooms[_floor()]["name"]]
	var sections: Array[Array] = [_buy_rows(), _place_rows(), _placed_rows(), [], _dish_rows(), [], []]
	var fish: Array[Dictionary] = Fishing.fish_items(GameState, GameState.local_player_id)
	for index: int in _tab_buttons.size():
		var count: int = fish.size() if index == TAB_FISH else sections[index].filter(func(row: Dictionary) -> bool: return row.has("buttons")).size()
		_tab_buttons[index].text = TAB_NAMES[index] if count == 0 or index == TAB_BUY else "%s (%s)" % [TAB_NAMES[index], SP811.integer(count)]
		_tab_buttons[index].disabled = index == tab
	for row: Control in _made.values():
		var picker: OptionButton = row.get_node_or_null(^"Picker")
		if picker != null and picker.get_popup().visible:
			return  # An open list would close under the player. The rows follow when it shuts.
	match tab:
		TAB_FISH:
			_show_rows(_fish_rows(fish))
		TAB_PETS:
			_show_rows(_pet_rows())
		TAB_ROOMS:
			_show_rows(_room_rows())
		_:
			_show_rows(sections[tab])


# --- What each section lists -------------------------------------------------------
# A row is a dictionary: "key", "title" and "more" (a smaller line under it, may be missing),
# "buttons" ({ key, text, act, on, careful }; `key` and `careful` are for PadPlace), and
# "pick" ({ what, items: [[id, name], ...], id }) for a list to pick from.

func _buy_rows() -> Array:
	var out: Array = []
	for piece: Dictionary in House.pieces():
		if str(piece.get("source", "")) != "shop":
			continue
		var id: String = str(piece["id"])
		var price: int = int(piece.get("price", 0))
		var key: String = "buy " + id
		out.append(_row("shop " + id, "%s, %s CR" % [piece["name"], SP811.integer(price)], _piece_text(piece),
			[_button(key, _buy_word(key, price), _buy.bind(id) if price < DEAR_CR else _buy_dear.bind(key, str(piece["name"]), price, _buy.bind(id)),
				GameState.credits >= price, true)]))
	return out


func _place_rows() -> Array:
	var out: Array = []
	for piece: Dictionary in House.pieces():
		var id: String = str(piece["id"])
		if GameState.decor_stock(id) > 0 and not str(piece["kind"]) in ["trophy", "dish"]:
			out.append(_row("stock " + id, str(piece["name"]), _piece_text(piece), [_button("place " + id, "PLACE", _place.bind(id))]))
	if out.is_empty():
		out.append(_line("empty", "Nothing here to place. The shop's pieces are under BUY."))
	if not _in_stock("trophy").is_empty() or not _in_stock("dish").is_empty():
		out.append(_line("elsewhere", "Fish mounts are used under FISH, and dish stands under DISHES."))
	return out


func _placed_rows() -> Array:
	var out: Array = []
	var floor_names: Dictionary = House.floor_names()
	for entry: Variant in GameState.house_state.get("pieces", []):
		if not entry is Dictionary:
			continue
		var placed: Dictionary = entry
		var id: String = str(placed.get("piece", ""))
		var at: Vector3i = House.address(placed)
		var key: String = "piece %d,%d,%d" % [at.x, at.y, at.z]
		out.append(_row(key, str(House.piece(id).get("name", id)), "%s, %s from the left, %s from the back." % [
				floor_names[int(placed.get("floor", 0))], SP811.integer(at.x + 1), SP811.integer(at.y + 1)],
			[_button(key + " move", "MOVE", _move.bind(id, at, int(placed.get("rot", 0)))),
			_button(key + " remove", "REMOVE", _remove.bind(at, id), true, true)]))
	if out.is_empty():
		out.append(_line("empty", "Nothing stands in the house yet."))
	return out


## One row for each kind of fish with the best one, and the others behind SHOW ALL.
func _fish_rows(fish: Array[Dictionary]) -> Array:
	var kinds: Dictionary = {}
	for one: Dictionary in fish:
		(kinds.get_or_add(str(one["species"]), []) as Array).append(one)
	if kinds.is_empty():
		return [_line("empty", "You carry no fish to mount.")]
	var mounts: Array[Dictionary] = _in_stock("trophy")
	var out: Array = [_holder_row("mount", mounts, "Mount the fish on:", "You have no fish mount. BUY has the Fish Trophy Mount.")]
	for species: String in kinds:
		var catches: Array = kinds[species]
		var best: Dictionary = catches[0]
		var buttons: Array = [_mount_button(best, mounts)]
		if catches.size() > 1:
			buttons.push_front(_button("all " + species, "SHOW LESS" if _all_of == species else "SHOW ALL", _show_all.bind(species)))
		out.append(_row("kind " + species, "%s, %s" % [best["name"], "1 fish" if catches.size() == 1 else "%s fish" % SP811.integer(catches.size())],
			("" if catches.size() == 1 else "Best: ") + _fish_text(best), buttons))
		if _all_of == species:
			for one: Dictionary in catches.slice(1):
				out.append(_row("fish " + str(one["id"]), _fish_text(one), "", [_mount_button(one, mounts)]))
	return out


func _dish_rows() -> Array:
	var stands: Array[Dictionary] = _in_stock("dish")
	var held: Dictionary = GameState.dishes_held.get(GameState.local_player_id, {})
	var out: Array = []
	for id: String in held:
		if int(held[id]) > 0:
			out.append(_row("dish " + id, Cooking.dish_name(id), "You have %s." % SP811.integer(int(held[id])),
				[_button("display " + id, "DISPLAY" if not stands.is_empty() else "NO STAND", _display.bind(id), not stands.is_empty())]))
	if out.is_empty():
		return [_line("empty", "You carry no dish to display.")]
	out.push_front(_holder_row("stand", stands, "Show the dish on:", "You have no dish stand. BUY has the Dish Stand."))
	return out


func _pet_rows() -> Array:
	if not GameState.pet_bed_placed():
		return [_row("pets", "Pets", "", [_button("pet", "Place a pet bed first", Callable(), false)])]
	var items: Array = []
	var owned: Dictionary = GameState.owned_pets(GameState.local_player_id)
	for id: String in owned:
		items.append([id, str(Pets.species(id)["name"])])
	var now: String = _picked.get("pet", "")
	return [{ "key": "swap", "pick": { "what": "pet", "items": items, "id": now if owned.has(now) else GameState.active_pet(), "none": "You have no pets yet" },
		"buttons": [_button("swap", "Swap pet", _swap_pet, not owned.is_empty())] }]


## The rooms for credits alone first: they need no level.
func _room_rows() -> Array:
	var out: Array = []
	for id: String in House.BOUGHT_ROOMS:
		var room: Dictionary = House.BOUGHT_ROOMS[id]
		var key: String = "room " + id
		var deed: Dictionary = House.bought(GameState.house_state).get(id, {})
		var price: int = int(room["price"])
		if deed.is_empty():
			out.append(_row(key, "%s, %s CR" % [room["name"], SP811.integer(price)],
				"%s. It has %s decor slots at any level." % [room["about"], SP811.integer(int(room["places"]))],
				[_button(key, _buy_word(key, price), _buy_dear.bind(key, str(room["name"]), price, _buy_room.bind(id)), GameState.credits >= price, true)]))
		else:
			out.append(_row(key, str(room["name"]), "%s of %s decor slots used. %s bought it on day %s." % [
					SP811.integer(House.slots_used(GameState.house_state, int(room["floor"]))), SP811.integer(int(room["places"])),
					GameState.performer_name(deed["by"]), SP811.integer(int(deed["day"]))],
				[_button(key, "LOOK", _look_at.bind(int(room["floor"])), true, true)]))
	var built: int = int(GameState.house_state.get("tier", 0))
	for tier: int in range(1, House.TIER_PRICES.size()):
		var requires: Dictionary = DataManager.get_record(&"skills", StringName(House.TIER_UNLOCKS[tier]), "unlocks").get("requires", {})
		out.append(_row("room %d" % tier, House.TIER_NAMES[tier] if built >= tier else "%s, %s CR" % [House.TIER_NAMES[tier], SP811.integer(House.TIER_PRICES[tier])],
			"Built." if built >= tier else "Needs %s." % BuildingGate.level_text(requires).replace(" + ", " and "),
			[_button("tier %d" % tier, "BUILT" if built >= tier else "BUY", _buy_tier.bind(tier),
				built < tier and GameState.credits >= House.TIER_PRICES[tier], true)]))
	return out


## BUY, or what the second press pays.
func _buy_word(key: String, price: int) -> String:
	return "PAY %s CR" % SP811.integer(price) if _armed == key else "BUY"


static func _row(key: String, title: String, more: String, buttons: Array) -> Dictionary:
	return { "key": key, "title": title, "more": more, "buttons": buttons }


static func _line(key: String, text: String) -> Dictionary:
	return { "key": key, "title": "", "more": text }


static func _button(key: String, text: String, act: Callable, on: bool = true, careful: bool = false) -> Dictionary:
	return { "key": key, "text": text, "act": act, "on": on, "careful": careful }


## "For a wall. Takes 2 slots, needs Decorating 20. You have 1 in stock, 3 in the house." A dear piece says first what it is.
static func _piece_text(piece: Dictionary) -> String:
	var slots: int = int(piece["slots"])
	var needs: int = int(piece["min_decorating_level"])
	var standing: int = GameState.house_state.get("pieces", []).filter(
		func(entry: Variant) -> bool: return entry is Dictionary and str(entry.get("piece", "")) == str(piece["id"])).size()
	return "%s%s. Takes %s%s. You have %s%s." % [str(piece["about"]) + ". " if piece.has("about") else "",
		"For a wall" if str(piece["surface"]) == "wall" else "For the floor",
		"1 slot" if slots == 1 else "%s slots" % SP811.integer(slots),
		", needs Decorating %s" % SP811.integer(needs) if needs > 1 else "",
		_count(GameState.decor_stock(str(piece["id"]))),
		" in stock, %s in the house" % SP811.integer(standing) if standing > 0 else ""]


static func _count(held: int) -> String:
	return "none" if held == 0 else SP811.integer(held)


## With the digits the fishing panel shows, the same for every fish.
static func _fish_text(fish: Dictionary) -> String:
	var stars: int = int(fish["stars"])
	return "%s cm, %s, %s" % [SP811.number(float(fish["length_cm"]), 1), Fishing.weight_text(str(fish["species"]), float(fish["weight_kg"])),
		"1 star" if stars == 1 else "%s stars" % SP811.integer(stars)]


func _mount_button(fish: Dictionary, mounts: Array[Dictionary]) -> Dictionary:
	return _button("mount " + str(fish["id"]), "MOUNT" if not mounts.is_empty() else "NO MOUNT", _mount.bind(str(fish["id"])), not mounts.is_empty())


## The pieces of a kind that the house has in stock.
static func _in_stock(kind: String) -> Array[Dictionary]:
	return House.pieces().filter(func(piece: Dictionary) -> bool: return str(piece["kind"]) == kind and GameState.decor_stock(str(piece["id"])) > 0)


## What the fish or the dishes go on: a list to pick from when there is more than one kind in stock.
func _holder_row(what: String, holders: Array[Dictionary], ask: String, none: String) -> Dictionary:
	if holders.is_empty():
		return _line(what, none)
	if holders.size() == 1:
		return _line(what, "%s %s. You have %s." % [ask, holders[0]["name"], SP811.integer(GameState.decor_stock(str(holders[0]["id"])))])
	return { "key": what, "title": ask, "pick": { "what": what, "id": _holder(what, holders),
		"items": holders.map(func(piece: Dictionary) -> Array: return [str(piece["id"]), str(piece["name"])]) } }


## The picked mount or stand while it is in stock, else the first one that is.
func _holder(what: String, holders: Array[Dictionary]) -> String:
	for piece: Dictionary in holders:
		if str(piece["id"]) == _picked.get(what, ""):
			return str(piece["id"])
	return str(holders[0]["id"]) if not holders.is_empty() else ""


# --- The rows on the screen --------------------------------------------------------

## Makes the list show `wanted`. A row that is there stays the same nodes with new words, so
## only what is new costs anything, and the pad and the scroll stay where they are.
func _show_rows(wanted: Array) -> void:
	# A row that goes takes the focus with it, so a pad gets a place back (PadPlace).
	var place: Dictionary = PadPlace.note(_rows)
	var makes: Dictionary[String, String] = {}
	for spec: Dictionary in wanted:
		makes[spec["key"]] = _make_of(spec)
	for key: String in _made.keys():
		if makes.get(key, "") != str(_made[key].get_meta(MAKE)):
			_rows.remove_child(_made[key])
			_made[key].queue_free()
			_made.erase(key)
	_pet_picker = null
	for i: int in wanted.size():
		var spec: Dictionary = wanted[i]
		var row: Control = _made.get(spec["key"])
		if row == null:
			row = _build_row(spec)
			row.set_meta(MAKE, makes[spec["key"]])
			_made[spec["key"]] = row
			_write_row(row, spec)
			_rows.add_child(row)
		else:
			_write_row(row, spec)
		_rows.move_child(row, i)
	PadPlace.put_back(_rows, place, _tab_buttons[tab])


## Which parts a row has. Their words are not in it.
static func _make_of(spec: Dictionary) -> String:
	var out: String = "%s %s %s" % [spec.has("title"), spec.get("more", "") != "", spec.has("pick")]
	for button: Dictionary in spec.get("buttons", []):
		out += " careful" if button["careful"] else " button"
	return out


func _build_row(spec: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	row.draw.connect(_rule_under.bind(row))
	if spec.has("title"):
		var words := VBoxContainer.new()
		words.name = "Words"
		words.add_theme_constant_override(&"separation", 0)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.custom_minimum_size.x = 0 if spec.has("pick") else 280
		words.size_flags_horizontal = Control.SIZE_FILL if spec.has("pick") else Control.SIZE_EXPAND_FILL
		row.add_child(words)
		var title: Label = ScopeTheme.label("", PaperTheme.INK, 18)
		title.name = "Title"
		if spec.has("pick"):
			title.autowrap_mode = TextServer.AUTOWRAP_OFF
		words.add_child(title)
		if spec.get("more", "") != "":
			var more: Label = ScopeTheme.label("", PaperTheme.MUTED, 16)
			more.name = "More"
			words.add_child(more)
	if spec.has("pick"):
		var picker := OptionButton.new()
		picker.name = "Picker"
		picker.item_selected.connect(func(index: int) -> void: _picked[spec["pick"]["what"]] = str(picker.get_item_metadata(index)))
		picker.get_popup().popup_hide.connect(_note_change)
		row.add_child(picker)
	for button: Dictionary in spec.get("buttons", []):
		var made: Button = ScopeTheme.button("", 18)
		made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		made.pressed.connect(_act.bind(made))
		row.add_child(made)
	return row


## A ruled line between one row and the next, as in the notebook.
static func _rule_under(row: Control) -> void:
	row.draw_line(Vector2(0, row.size.y + 4.0), Vector2(row.size.x, row.size.y + 4.0), NotebookPaper.RULE, 2.0)


func _write_row(row: Control, spec: Dictionary) -> void:
	if spec.has("title"):
		var title: Label = row.get_node(^"Words/Title")
		title.text = spec["title"]
		title.visible = title.text != ""
		if spec.get("more", "") != "":
			(row.get_node(^"Words/More") as Label).text = spec["more"]
	if spec.has("pick"):
		_write_picker(row.get_node(^"Picker") as OptionButton, spec["pick"])
	var buttons: Array = spec.get("buttons", [])
	for i: int in buttons.size():
		var button: Button = row.get_child(row.get_child_count() - buttons.size() + i)
		button.text = buttons[i]["text"]
		button.disabled = not buttons[i]["on"]
		button.set_meta(ACT, buttons[i]["act"])
		PadPlace.tag(button, buttons[i]["key"], buttons[i]["careful"])


func _write_picker(picker: OptionButton, pick: Dictionary) -> void:
	PadPlace.tag(picker, pick["what"])
	if pick["what"] == "pet":
		_pet_picker = picker
	var items: Array = pick["items"]
	if picker.get_meta(&"items", []) != items or not picker.has_meta(&"items"):
		picker.set_meta(&"items", items)
		picker.clear()
		for item: Array in items:
			picker.add_item(item[1])
			picker.set_item_metadata(picker.item_count - 1, item[0])
		picker.disabled = items.is_empty()
		if items.is_empty():
			picker.add_item(pick["none"])
	for i: int in items.size():
		if items[i][0] == pick["id"] and picker.selected != i:
			picker.select(i)


# --- What the buttons do -----------------------------------------------------------

func _act(button: Button) -> void:
	if _armed != str(button.get_meta(PadPlace.KEY, "")):
		_disarm()
	(button.get_meta(ACT) as Callable).call()


func _say(answer: Variant) -> void:
	_note.text = str(answer) if answer is String else ""
	_refresh()


func _show_all(species: String) -> void:
	_all_of = "" if _all_of == species else species
	_refresh()


func _swap_pet() -> void:
	if GameState.pet_bed_placed():
		_say(await FarmCommands.request(&"set_active_pet", [_pet_picker.get_selected_metadata()]))


func _buy(piece_id: String) -> void:
	_say(await FarmCommands.request(&"buy_decor", [piece_id]))


## Another button takes the first press back, and its question.
func _disarm() -> void:
	if _armed != "":
		_armed = ""
		_note.text = ""


## The first press asks and names the price, the second one buys.
func _buy_dear(key: String, what: String, price: int, buy: Callable) -> void:
	var early: bool = Time.get_ticks_msec() - _armed_at < SECOND_PRESS_MS
	_armed_at = Time.get_ticks_msec()
	if _armed == key and early:
		return
	if _armed != key:
		_armed = key
		_say("Press again to buy the %s for %s CR." % [what, SP811.integer(price)])
		return
	_armed = ""
	buy.call()


func _buy_room(id: String) -> void:
	var answer: Variant = await FarmCommands.request(&"buy_house_room", [id])
	_say(answer)
	if answer is String and answer == "":
		_look_at(int(House.BOUGHT_ROOMS[id]["floor"]))


## Shows a floor beside the panel, as picking it in the list does.
func _look_at(floor_idx: int) -> void:
	var index: int = _floor_pick.get_item_index(floor_idx)
	if visible and House.floors(GameState.house_state).has(floor_idx):
		_floor_pick.select(index)
		_select_floor(index)


func _buy_tier(tier: int) -> void:
	_say(await FarmCommands.request(&"upgrade_house", [tier]))


func _place(piece_id: String) -> void:
	if wing != null:
		wing.start_placement(piece_id, _floor())
		_give_way()


## Picks up the piece at `from_cell` (x, y, floor) and ghosts it on the picked floor.
func _move(piece_id: String, from_cell: Vector3i, rot: int) -> void:
	if wing != null:
		wing.start_move(piece_id, from_cell, _floor(), rot)
		_give_way()


func _remove(at: Vector3i, piece_id: String) -> void:
	_say(await FarmCommands.request(&"remove_decor", [at, piece_id]))


func _mount(fish_id: String) -> void:
	if wing != null:
		wing.start_trophy(fish_id, _holder("mount", _in_stock("trophy")), _floor())
		_give_way()


func _display(dish_id: String) -> void:
	if wing != null:
		wing.start_dish(dish_id, _holder("stand", _in_stock("dish")), _floor())
		_give_way()
