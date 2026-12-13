class_name HouseUI
extends Control
## Slice 331: the HOUSE panel (copies LoomUI's modal shape). It lists the decor
## the farm owns, buys shop pieces, starts placement in the HouseWing, moves a
## placed piece (pick it up, ghost it, confirm on the floor picked above), mounts
## fish trophies, displays dishes and buys house tiers with their gate text.
## Every number and name is a [PLACEHOLDER].

var wing: HouseWing
var _rows: VBoxContainer
var _note: Label
var _slots: Label
var _floor_pick: OptionButton
var _close_button: Button


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(860, 0)
	panel.add_theme_stylebox_override(&"panel", PlanBoardUI._panel_style())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	panel.add_child(column)
	column.add_child(PlanBoardUI._label("HOUSE", SkillsUI.TEAL, 30))
	_slots = PlanBoardUI._label("", SkillsUI.TEXT, 18)
	column.add_child(_slots)
	var floor_row := HBoxContainer.new()
	floor_row.add_child(PlanBoardUI._label("Floor:", SkillsUI.TEXT, 18))
	_floor_pick = OptionButton.new()
	for name: String in ["House (ground)", "Loft", "Second storey"]:
		_floor_pick.add_item(name)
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
	hide()


## Opens the panel on the ground floor.
func open() -> void:
	_floor_pick.selected = 0
	_note.text = ""
	_refresh()
	show()
	_close_button.grab_focus()


func _floor() -> int:
	return _floor_pick.selected if _floor_pick != null else 0


func _refresh() -> void:
	if not visible:
		return
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var level: int = GameState.skill_level("decorating", GameState.local_player_id)
	_slots.text = "Decor slots %d of %d (Decorating %d)  ·  Tier: %s  ·  %d CR" % [
		House.slots_used(GameState.house_state), House.slot_cap(level), level,
		House.TIER_NAMES[int(GameState.house_state.get("tier", 0))], GameState.credits]
	_add_heading("UPGRADES")
	for tier: int in range(1, House.TIER_PRICES.size()):
		var unlock: String = House.TIER_UNLOCKS[tier]
		var requires: Dictionary = DataManager.get_record(&"skills", StringName(unlock), "unlocks").get("requires", {})
		var label: String = "%s — %d CR — needs %s" % [House.TIER_NAMES[tier], House.TIER_PRICES[tier], BuildingGate.level_text(requires)]
		if int(GameState.house_state.get("tier", 0)) >= tier:
			label += "  (built)"
		_add_row(label, "BUY", func() -> void: _buy_tier(tier), int(GameState.house_state.get("tier", 0)) < tier)
	_add_heading("DECOR OWNED (stock / placed take from the shared stock)")
	for row: Dictionary in House.pieces():
		var id: String = str(row["id"])
		var stock: int = GameState.decor_stock(id)
		var text: String = "%s [%s, %s, %d slot(s), Decorating %d, %s] — stock %d" % [
			row["name"], row["kind"], row["surface"], int(row["slots"]), int(row["min_decorating_level"]), row["source"], stock]
		if str(row.get("source", "")) == "shop":
			text += " — %d CR" % int(row.get("price", 0))
			_add_row(text, "BUY", func() -> void: _buy(id))
		if stock > 0 and not str(row.get("kind", "")) in ["trophy", "dish"]:
			_add_row(text, "PLACE", func() -> void: _place(id))
	_add_heading("PLACED (MOVE picks it up and ghosts it on the floor picked above)")
	for entry: Variant in GameState.house_state.get("pieces", []):
		if not entry is Dictionary:
			continue
		var placed: Dictionary = entry
		var piece_id: String = str(placed.get("piece", ""))
		var cell: Vector2i = placed.get("cell", Vector2i.ZERO)
		var from_floor: int = int(placed.get("floor", 0))
		var rot: int = int(placed.get("rot", 0))
		var name: String = str(House.piece(piece_id).get("name", piece_id))
		_add_row("%s — floor %d, cell %d,%d" % [name, from_floor, cell.x, cell.y], "MOVE",
			_move.bind(piece_id, Vector3i(cell.x, cell.y, from_floor), rot))
	_add_heading("FISH TROPHIES (a mounted fish leaves the bag)")
	for fish: Dictionary in Fishing.fish_items(GameState, GameState.local_player_id):
		_add_row("%s — %s cm, %s kg, %d stars" % [fish["name"], fish["length_cm"], fish["weight_kg"], int(fish["stars"])],
			"MOUNT", func() -> void: _mount(str(fish["id"])))
	_add_heading("DISHES TO DISPLAY")
	var held: Dictionary = GameState.dishes_held.get(GameState.local_player_id, {})
	for dish_id: Variant in held:
		if int(held[dish_id]) > 0:
			_add_row("%s ×%d" % [Cooking.dish_name(str(dish_id)), int(held[dish_id])], "DISPLAY",
				func() -> void: _display(str(dish_id)))


func _add_heading(text: String) -> void:
	_rows.add_child(PlanBoardUI._label(text, SkillsUI.TEAL, 20))


func _add_row(text: String, button_text: String, action: Callable, enabled: bool = true) -> void:
	var row := HBoxContainer.new()
	var label := PlanBoardUI._label(text, SkillsUI.TEXT, 16)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var button := PlanBoardUI._button(button_text)
	button.disabled = not enabled
	button.pressed.connect(action)
	row.add_child(button)
	_rows.add_child(row)


func _say(answer: Variant) -> void:
	_note.text = str(answer) if answer is String else ""
	_refresh()


func _buy(piece_id: String) -> void:
	_say(await FarmCommands.request(&"buy_decor", [piece_id]))


func _buy_tier(tier: int) -> void:
	_say(await FarmCommands.request(&"upgrade_house", [tier]))


func _place(piece_id: String) -> void:
	hide()
	if wing != null:
		wing.start_placement(piece_id, _floor())


## Picks up the piece at `from_cell` (x, y, floor) and ghosts it on the picked floor.
func _move(piece_id: String, from_cell: Vector3i, rot: int) -> void:
	hide()
	if wing != null:
		wing.start_move(piece_id, from_cell, _floor(), rot)


func _mount(fish_id: String) -> void:
	hide()
	if wing != null:
		wing.start_trophy(fish_id, _floor())


func _display(dish_id: String) -> void:
	hide()
	if wing != null:
		wing.start_dish(dish_id, _floor())
