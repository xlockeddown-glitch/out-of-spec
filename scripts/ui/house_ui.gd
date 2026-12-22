class_name HouseUI
extends Control
## Slice 331: the HOUSE panel (copies LoomUI's modal shape). It lists the decor
## the farm owns, buys shop pieces, starts placement in the HouseWing, moves a
## placed piece (pick it up, ghost it, confirm on the floor picked above), mounts
## fish trophies, displays dishes and buys house tiers with their gate text.
## Every number and name is a [PLACEHOLDER].

const PANEL_WIDTH: float = 720.0
const PANEL_MARGIN: float = 24.0

var wing: HouseWing
var _rows: VBoxContainer
var _note: Label
var _slots: Label
var _floor_pick: OptionButton
var _close_button: Button
## The pet picked in the list, kept while the rows are built again.
var _pet_picker: OptionButton
var _picked_pet: String = ""


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	center.offset_left = PANEL_MARGIN
	center.offset_right = PANEL_MARGIN + PANEL_WIDTH
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	panel.add_theme_stylebox_override(&"panel", PlanBoardUI._panel_style())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	panel.add_child(column)
	column.add_child(PlanBoardUI._label("HOUSE", SkillsUI.TEAL, 30))
	_slots = PlanBoardUI._label("", SkillsUI.TEXT, 18)
	column.add_child(_slots)
	var floor_row := HBoxContainer.new()
	var floor_label := PlanBoardUI._label("Floor:", SkillsUI.TEXT, 18)
	floor_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	floor_row.add_child(floor_label)
	_floor_pick = OptionButton.new()
	for name: String in ["House (ground)", "Loft", "Second storey"]:
		_floor_pick.add_item(name)
	_floor_pick.item_selected.connect(_select_floor)
	floor_row.add_child(_floor_pick)
	column.add_child(floor_row)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override(&"separation", 6)
	scroll.add_child(_rows)
	_note = PlanBoardUI._label("", PlanBoardUI.AMBER, 16)
	column.add_child(_note)
	_close_button = PlanBoardUI._button("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"))
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_close_button.pressed.connect(hide)
	column.add_child(_close_button)
	GameState.house_changed.connect(_refresh)
	GameState.credits_changed.connect(func(_credits: int) -> void: _refresh())
	GameState.cooking_changed.connect(_refresh)
	GameState.pets_changed.connect(_refresh)
	GameState.skill_leveled.connect(func(who: String, skill: String, _level: int) -> void:
		if who == GameState.local_player_id and skill == "decorating":
			_refresh())
	visibility_changed.connect(_visibility_changed)
	hide()


## Opens the panel on the ground floor.
func open() -> void:
	_floor_pick.selected = 0
	_note.text = ""
	_picked_pet = ""
	show()
	_select_floor(0)
	_close_button.grab_focus()


func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		hide()


func _select_floor(index: int) -> void:
	if wing != null:
		wing.view_floor(index, PANEL_WIDTH + 2.0 * PANEL_MARGIN)
	_refresh()


func _visibility_changed() -> void:
	if not visible and is_instance_valid(wing) and not wing.placing():
		wing.restore_camera()


func _floor() -> int:
	return _floor_pick.selected if _floor_pick != null else 0


func _refresh() -> void:
	if not visible:
		return
	if is_instance_valid(_pet_picker) and _pet_picker.get_popup().visible:
		return  # The open list of pets would close under the player. It calls this when it shuts.
	# The rows are built again, so a pad gets back the button it was on (PadPlace).
	var place: Dictionary = PadPlace.note(_rows)
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var level: int = GameState.skill_level("decorating", GameState.local_player_id)
	_slots.text = "Decor slots %d of %d (Decorating %d)  ·  Tier: %s  ·  %d CR" % [
		House.slots_used(GameState.house_state), House.slot_cap(level), level,
		House.TIER_NAMES[int(GameState.house_state.get("tier", 0))], GameState.credits]
	var rooms: Dictionary = House.rooms(int(GameState.house_state["tier"]))
	for i: int in _floor_pick.item_count:
		_floor_pick.set_item_disabled(i, not rooms.has(i))
	if not rooms.has(_floor()):
		_floor_pick.select(0)
		if wing != null:
			wing.view_floor(0, PANEL_WIDTH + 2.0 * PANEL_MARGIN)
	_add_pets()
	_add_heading("UPGRADES")
	for tier: int in range(1, House.TIER_PRICES.size()):
		var unlock: String = House.TIER_UNLOCKS[tier]
		var requires: Dictionary = DataManager.get_record(&"skills", StringName(unlock), "unlocks").get("requires", {})
		var label: String = "%s — %d CR — needs %s" % [House.TIER_NAMES[tier], House.TIER_PRICES[tier], BuildingGate.level_text(requires)]
		if int(GameState.house_state.get("tier", 0)) >= tier:
			label += "  (built)"
		_add_row("tier %d" % tier, label, "BUY", func() -> void: _buy_tier(tier), int(GameState.house_state.get("tier", 0)) < tier, true)
	_add_heading("DECOR STOCK")
	var mounts: Array[Dictionary] = []
	var stands: Array[Dictionary] = []
	for row: Dictionary in House.pieces():
		var id: String = str(row["id"])
		var stock: int = GameState.decor_stock(id)
		var text: String = "%s [%s, %s, %d slot(s), Decorating %d, %s] — stock %d" % [
			row["name"], row["kind"], row["surface"], int(row["slots"]), int(row["min_decorating_level"]), row["source"], stock]
		if str(row.get("source", "")) == "shop":
			text += " — %d CR" % int(row.get("price", 0))
			_add_row("buy " + id, text, "BUY", func() -> void: _buy(id), true, true)
		if stock > 0:
			match row["kind"]:
				"trophy":
					mounts.append(row)
				"dish":
					stands.append(row)
				_:
					_add_row("place " + id, text, "PLACE", _place.bind(id))
	_add_heading("PLACED")
	for entry: Variant in GameState.house_state.get("pieces", []):
		if not entry is Dictionary:
			continue
		var placed: Dictionary = entry
		var piece_id: String = str(placed.get("piece", ""))
		var cell: Vector2i = placed.get("cell", Vector2i.ZERO)
		var from_floor: int = int(placed.get("floor", 0))
		var rot: int = int(placed.get("rot", 0))
		var name: String = str(House.piece(piece_id).get("name", piece_id))
		var at := Vector3i(cell.x, cell.y, from_floor)
		var key: String = "piece %d,%d,%d " % [at.x, at.y, at.z]
		var placed_row: HBoxContainer = _add_row(key + "move", "%s — floor %d, cell %d,%d" % [name, from_floor, cell.x, cell.y],
			"MOVE", _move.bind(piece_id, at, rot))
		var remove := PlanBoardUI._button("REMOVE")
		remove.pressed.connect(_remove.bind(at))
		PadPlace.tag(remove, key + "remove", true)
		placed_row.add_child(remove)
	_add_heading("FISH TROPHIES")
	for fish: Dictionary in Fishing.fish_items(GameState, GameState.local_player_id):
		var summary: String = "%s — %s cm, %s kg, %d stars" % [fish["name"], fish["length_cm"], fish["weight_kg"], int(fish["stars"])]
		if mounts.is_empty():
			_add_row("mount %s" % fish["id"], summary, "Needs a mount in stock", Callable(), false)
		for mount: Dictionary in mounts:
			_add_row("mount %s %s" % [fish["id"], mount["id"]], "%s — %s" % [summary, mount["name"]], "MOUNT", _mount.bind(fish["id"], mount["id"]))
	_add_heading("DISHES TO DISPLAY")
	var held: Dictionary = GameState.dishes_held.get(GameState.local_player_id, {})
	for dish_id: String in held:
		if int(held[dish_id]) <= 0:
			continue
		var summary: String = "%s ×%d" % [Cooking.dish_name(dish_id), int(held[dish_id])]
		if stands.is_empty():
			_add_row("display " + dish_id, summary, "Needs a stand in stock", Callable(), false)
		for stand: Dictionary in stands:
			_add_row("display %s %s" % [dish_id, stand["id"]], "%s — %s" % [summary, stand["name"]], "DISPLAY", _display.bind(dish_id, stand["id"]))
	PadPlace.put_back(_rows, place, _floor_pick)


func _add_pets() -> void:
	var owned: Dictionary = GameState.owned_pets(GameState.local_player_id)
	if not GameState.pet_bed_placed():
		_add_row("pet", "Pets", "Place a pet bed first", Callable(), false)
		return
	var row := HBoxContainer.new()
	_rows.add_child(row)
	var picker := OptionButton.new()
	for id: String in owned:
		picker.add_item(str(Pets.species(id)["name"]))
		picker.set_item_metadata(picker.item_count - 1, id)
		if id == (_picked_pet if owned.has(_picked_pet) else GameState.active_pet()):
			picker.select(picker.item_count - 1)
	if owned.is_empty():
		picker.add_item("No owned pets")
		picker.disabled = true
	picker.item_selected.connect(func(index: int) -> void: _picked_pet = str(picker.get_item_metadata(index)))
	picker.get_popup().popup_hide.connect(_refresh, CONNECT_DEFERRED)
	_pet_picker = picker
	PadPlace.tag(picker, "pet")
	row.add_child(picker)
	var swap := PlanBoardUI._button("Swap pet")
	swap.disabled = owned.is_empty()
	swap.pressed.connect(func() -> void:
		if GameState.pet_bed_placed():
			_say(await FarmCommands.request(&"set_active_pet", [picker.get_selected_metadata()])))
	PadPlace.tag(swap, "swap")
	row.add_child(swap)


func _add_heading(text: String) -> void:
	_rows.add_child(PlanBoardUI._label(text, SkillsUI.TEAL, 20))


## `key` and `careful` are for PadPlace.
func _add_row(key: String, text: String, button_text: String, action: Callable, enabled: bool = true, careful: bool = false) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := PlanBoardUI._label(text, SkillsUI.TEXT, 16)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size.x = 280
	row.add_child(label)
	var button := PlanBoardUI._button(button_text)
	button.disabled = not enabled
	if key != "":
		PadPlace.tag(button, key, careful)
	if action.is_valid():
		button.pressed.connect(action)
	row.add_child(button)
	_rows.add_child(row)
	return row


func _say(answer: Variant) -> void:
	_note.text = str(answer) if answer is String else ""
	_refresh()


func _buy(piece_id: String) -> void:
	_say(await FarmCommands.request(&"buy_decor", [piece_id]))


func _buy_tier(tier: int) -> void:
	_say(await FarmCommands.request(&"upgrade_house", [tier]))


func _place(piece_id: String) -> void:
	if wing != null:
		wing.start_placement(piece_id, _floor())
		hide()


## Picks up the piece at `from_cell` (x, y, floor) and ghosts it on the picked floor.
func _move(piece_id: String, from_cell: Vector3i, rot: int) -> void:
	if wing != null:
		wing.start_move(piece_id, from_cell, _floor(), rot)
		hide()


func _remove(at: Vector3i) -> void:
	_say(await FarmCommands.request(&"remove_decor", [at]))


func _mount(fish_id: String, piece_id: String) -> void:
	if wing != null:
		wing.start_trophy(fish_id, piece_id, _floor())
		hide()


func _display(dish_id: String, piece_id: String) -> void:
	if wing != null:
		wing.start_dish(dish_id, piece_id, _floor())
		hide()
