class_name SubstratePanel
extends Control
## Inspecting still works without a bed. Offer only stock that would change this tank.

signal inspected(text: String)
## The player wants the page for this home's hide, plants, soil and background (HomeDecorUI).
signal decorate_asked(tank: String)

var _tank: String
var _description: String
var _rows := VBoxContainer.new()
var _status := PlanBoardUI._label("", PaperTheme.INK, 18)
var _result := PlanBoardUI._label("", PaperTheme.GOOD, 18)
var _close := _key("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"))
var _decorate := _key("DECORATE THIS HOME")
var _blocked_before: bool
var _busy: bool = false
var _box: PanelContainer
var _scroll: ScrollContainer
var _holder: MarginContainer
## On a phone the words about the tank stand in here, to the left of the keys.
var _sides := HBoxContainer.new()
const PHONE_WORDS_PX: float = 330.0
const PHONE_KEYS_PX: float = 430.0
## The list is this tall where there is room, and under SHORT_PX it is no list to choose from.
const LIST_PX: float = 310.0
const SHORT_PX: float = 200.0


static func _key(words: String) -> Button:
	var key := PlanBoardUI._button(words)
	key.custom_minimum_size.y = 48
	return key


func _ready() -> void:
	hide()
	add_to_group(QuestsUI.MODAL_GROUP)
	theme = PaperTheme.theme()
	mouse_force_pass_scroll_events = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_meta(PhoneZoom.WHOLE, true)
	set_meta(PhoneZoom.AT_RIGHT, true)  # off the dome's readings
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.0)  # still stops clicks; the room stays bright for the closer look
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	# At the lower left, under the dome's status card, so the tank the camera has gone up to shows
	# beside it (TankCloseup).
	var center := MarginContainer.new()
	center.add_theme_constant_override(&"margin_left", 24)
	center.add_theme_constant_override(&"margin_bottom", 88)  # clear of the hint line
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var low: bool = get_viewport_rect().size.y < 480
	panel.add_theme_stylebox_override(&"panel", PaperTheme.sheet(10 if low else 18))
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.size_flags_vertical = Control.SIZE_SHRINK_END
	center.add_child(panel)
	_box = panel
	_holder = center
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6 if low else 10)
	panel.add_child(column)
	var title := PlanBoardUI._label("Tank substrate", PaperTheme.TITLE_INK, 20 if low else 26)
	column.add_child(PaperTheme.head(title, &"soil", PaperTheme.GREEN,
		PaperTheme.LOW_HEAD_STICKER if low else PaperTheme.HEAD_STICKER))
	_sides.add_theme_constant_override(&"separation", 16)
	column.add_child(_sides)
	var keys := VBoxContainer.new()
	keys.add_theme_constant_override(&"separation", 6 if low else 10)
	keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sides.add_child(keys)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	keys.add_child(scroll)
	_scroll = scroll
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override(&"separation", 10)
	FieldPanel.ring_room(scroll).add_child(_rows)
	_status.add_theme_stylebox_override(&"normal", PaperTheme.pastel_box(PaperTheme.GREEN))
	_rows.add_child(_status)
	keys.add_child(_result)
	_decorate.pressed.connect(func() -> void:
		close()
		decorate_asked.emit(_tank))
	FieldPanel.set_primary(_decorate)
	keys.add_child(_decorate)
	_close.pressed.connect(close)
	PaperTheme.tint(_close, PaperTheme.BLUE)
	keys.add_child(_close)
	_fit()
	GameState.substrates_changed.connect(_refresh)
	GameState.molt_changed.connect(_refresh_status.unbind(2))
	GameState.enclosures_changed.connect(_refresh_status)
	GameState.silk_changed.connect(_refresh_status.unbind(1))  # its line about a full silk shelf


func _process(_delta: float) -> void:
	if visible:
		_fit()


## Never over the dome's status card: the list is as tall as the room under the card allows, and
## scrolls where that is not all of it.
func _fit() -> void:
	var phone: bool = PhoneZoom.is_small()
	_put_words(phone)
	if phone:
		# PhoneZoom places the page and makes all of it fit, so the list need not scroll.
		var whole := Vector2(PHONE_KEYS_PX, (_scroll.get_child(0) as Control).get_combined_minimum_size().y)
		if not whole.is_equal_approx(_scroll.custom_minimum_size):
			_scroll.custom_minimum_size = whole
		return
	var chrome: float = _box.get_combined_minimum_size().y - _scroll.custom_minimum_size.y
	var tall: float = TankCloseup.panel_room(self) - chrome
	var left: float = TankCloseup.PANEL_EDGE_PX
	var card: Control = TankCloseup.status_card(self)
	if tall < SHORT_PX and card != null:
		# Too low a screen under the card (the largest text): it stands beside the card.
		left = card.get_global_rect().end.x + TankCloseup.GAP_PX
		tall = size.y - TankCloseup.PANEL_FOOT_PX - TankCloseup.PANEL_EDGE_PX - chrome
	if int(left) != _holder.get_theme_constant(&"margin_left"):
		_holder.add_theme_constant_override(&"margin_left", int(left))
	var width: float = size.x - left - TankCloseup.PANEL_EDGE_PX - _box.get_theme_stylebox(&"panel").get_minimum_size().x
	var want := Vector2(clampf(width, 0.0, 500.0), clampf(tall, 80.0, LIST_PX))
	if not want.is_equal_approx(_scroll.custom_minimum_size):
		_scroll.custom_minimum_size = want


## On a phone the words stand beside the keys. Otherwise they are the first thing in the list.
func _put_words(beside: bool) -> void:
	var home: Container = _sides if beside else _rows
	if _status.get_parent() == home:
		return
	_status.reparent(home, false)
	home.move_child(_status, 0)
	_status.custom_minimum_size.x = PHONE_WORDS_PX if beside else 0.0
	_status.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if beside else Control.SIZE_FILL


func _options() -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	for row: Dictionary in Substrates.all():
		if GameState.substrate_stock.get(row.id, 0) > 0 and GameState.tank_substrates.get(_tank) != row.id:
			options.append(row)
	return options


## A click on a tank: the usual toast, or this panel when the stock holds a bed to lay
## there. A ready spool has its own click target and is not touched here.
func inspect(tank: String, description: String) -> void:
	if visible or _busy or QuestsUI.other_panel_open(get_tree(), self):
		return
	_tank = tank
	_description = description
	if not Substrates.has_tank(tank, GameState.enclosures) or _options().is_empty():
		inspected.emit(GameState.tank_card(tank, description))
		return
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_result.text = ""
	show()
	_refresh()
	_fit()


## Progress can change while a player is choosing. Keep the focused button in place.
func _refresh_status() -> void:
	if visible:
		var status: String = GameState.molt_text() + GameState.substrate_line(_tank) + GameState.silk_shelf_line(_tank) if _tank == "main" else GameState.enclosure_text(_tank)
		_status.text = PlayerText.glue(_description + "\n" + status)


func _refresh() -> void:
	if not visible:
		return
	# A partner's purchase also lands here: keep the player on the bed or the key they had picked.
	var on_key: bool = _close.has_focus() or _decorate.has_focus()
	var focused: String = ""
	for child: Node in _rows.get_children():
		if child == _status:
			continue
		if child is Button and child.has_focus():
			focused = child.get_meta(&"bed")
		_rows.remove_child(child)
		child.queue_free()
	var species: String = String(GameState.dome_species_id) if _tank == "main" else _tank
	var title: String = Substrates.species_name(species)
	_refresh_status()
	var laid: String = GameState.tank_substrates.get(_tank, "")
	var options := _options()
	if laid == "":
		_rows.add_child(PlanBoardUI._label("No substrate laid.", PaperTheme.MUTED, 18))
	elif not options.is_empty():
		_rows.add_child(PlanBoardUI._label("Replaces %s, which is composted" % Substrates.bed(laid).name.to_lower(), PaperTheme.MUTED, 18))
	var target: Button
	for row: Dictionary in options:
		var factor: float = Substrates.factor(row.id, species)
		var effect: String = "%s likes this: %s" % [title, Substrates.sooner(factor)] if factor < 1.0 else "No bonus for " + title
		var button := _key(PlayerText.glue("Lay %s (you have %d)\n%s" % [row.name.to_lower(), GameState.substrate_stock[row.id], effect]))
		button.set_meta(&"bed", row.id)
		button.custom_minimum_size.y = 64
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(_lay.bind(row.id))
		_rows.add_child(button)
		if target == null or row.id == focused:
			target = button
	if not on_key:
		(_close if target == null else target).grab_focus()


func _lay(id: String) -> void:
	if _busy:
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"lay_substrate", [_tank, id])
	_busy = false
	if is_inside_tree() and visible:
		_result.text = problem if problem != "" else "%s laid." % Substrates.bed(id).name


func _input(event: InputEvent) -> void:
	if visible and not PlaytestNotes.is_typing() and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if visible:
		hide()
		RoverController.input_blocked = _blocked_before


func _exit_tree() -> void:
	close()
