class_name KestrelUI
extends Control
## Kestrel's case at the dome airlock: reference standards, which come with no
## certificate, and live slings, each sold once. She also buys the pairing tank's young.
## A buy or sell button is pressed twice. Closes when the flare ends.

const TEAL: Color = Color("38E1C6")
const AMBER: Color = Color("F5A623")
const TEXT: Color = Color(0.85, 0.95, 0.88)
const DIM: Color = Color(0.6, 0.68, 0.63)

var _funds: Label
var _rows: VBoxContainer
var _spider_rows: VBoxContainer
var _result: Label
var _close_button: Button
## The sell button, once there are slings from the pairing tank.
var _sell_button: Button
## _armed_id while the sell button has been pressed once.
const SELL_SLINGS: String = "sell_slings"
## The standard or sling whose buy button has been pressed once, or SELL_SLINGS.
var _armed_id: String = ""


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(980, 0)
	panel.add_theme_stylebox_override(&"panel", PlanBoardUI._panel_style())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	column.add_child(PlanBoardUI._label("KESTREL", TEAL, 30))
	column.add_child(PlanBoardUI._label("No certificates. Work done with one of these is not traceable until OIRM has certified it, and it is overdue from tomorrow until you send it.", DIM, 18))
	_funds = PlanBoardUI._label("", TEXT, 20)
	column.add_child(_funds)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 6)
	column.add_child(_rows)
	column.add_child(PlanBoardUI._label("Live slings, no papers. Each one gets its own tank in the dome.", DIM, 18)) # [PLACEHOLDER]
	_spider_rows = VBoxContainer.new()
	_spider_rows.add_theme_constant_override(&"separation", 6)
	column.add_child(_spider_rows)
	_sell_button = PlanBoardUI._button("")
	_sell_button.set_meta(&"standard", SELL_SLINGS)
	_sell_button.pressed.connect(_on_sell_pressed)
	column.add_child(_sell_button)
	_result = PlanBoardUI._label("", AMBER, 20)
	column.add_child(_result)
	var talk := PlanBoardUI._button("Talk")
	talk.name = "TalkKestrel"
	talk.pressed.connect(func() -> void: ConversationUI.open_for(self, "kestrel"))
	column.add_child(talk)
	_close_button = PlanBoardUI._button("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"))
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_close_button.pressed.connect(hide)
	column.add_child(_close_button)
	hide()
	GameState.credits_changed.connect(_on_farm_changed.unbind(1))
	GameState.ore_changed.connect(_on_farm_changed.unbind(1))
	GameState.upgrades_changed.connect(_on_farm_changed)
	GameState.lab_xp_changed.connect(_on_farm_changed)
	GameState.npc_moods_changed.connect(_on_farm_changed)
	GameState.pairing_changed.connect(_on_farm_changed)


func _process(_delta: float) -> void:
	if visible and not GameState.kestrel_present():
		hide()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		hide()
	elif event.is_action_pressed(&"swap_scene"):
		get_viewport().set_input_as_handled()


func open() -> void:
	if not GameState.kestrel_present():
		return
	_armed_id = ""
	_result.text = ""
	_refresh()
	show()
	_focus_row("")


## The other player may spend or buy while this is open.
func _on_farm_changed() -> void:
	if not visible:
		return
	if get_tree().get_first_node_in_group(ConversationUI.GROUP) != null:
		_refresh()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	# Only a row that is built again, or hidden, loses the focus. Talk and CLOSE keep it.
	var on_row: bool = focused != null and focused.has_meta(&"standard") and is_ancestor_of(focused)
	var row: String = str(focused.get_meta(&"standard")) if on_row else ""
	_refresh()
	if on_row:
		_focus_row(row)


func _refresh() -> void:
	_funds.text = "You have %s CR and %s crystal ore." % [
		SP811.integer(GameState.credits), SP811.integer(GameState.crystal_ore)]
	for rows: VBoxContainer in [_rows, _spider_rows]:
		for child: Node in rows.get_children():
			rows.remove_child(child)
			child.queue_free()
	for id: String in GameState.kestrel_catalog():
		_rows.add_child(_row(id))
	for id: String in GameState.kestrel_spiders():
		_spider_rows.add_child(_spider_row(id))
	_refresh_sell_button()


## The young from the pairing tank, all at once. Its lines are [PLACEHOLDER].
func _refresh_sell_button() -> void:
	var count: int = Pairing.sling_count(GameState)
	_sell_button.visible = count > 0
	_sell_button.text = "%s %s SLINGS FROM YOUR PAIRING TANK  (%s CR)" % [
		"PRESS AGAIN TO SELL" if _armed_id == SELL_SLINGS else "SELL", SP811.integer(count), SP811.integer(Pairing.slings_credits(GameState))]


func _on_sell_pressed() -> void:
	if _armed_id != SELL_SLINGS:
		_armed_id = SELL_SLINGS
		_result.text = ""
	else:
		_armed_id = ""
		var problem: String = await FarmCommands.request(&"sell_slings")
		_result.text = problem if problem != "" else "Sold. She is already counting legs." # [PLACEHOLDER]
		_result.add_theme_color_override(&"font_color", AMBER if problem != "" else TEAL)
	_refresh()
	_focus_row(SELL_SLINGS)


func _row(id: String) -> Button:
	var button: Button = PlanBoardUI._button("")
	button.set_meta(&"standard", id)
	button.disabled = GameState.owned_standards.has(id)
	var what: String = GameState.instrument_name(id)
	if button.disabled:
		button.text = "%s: on the colony" % what
	elif GameState.tier_lab_note(id) != "":
		# Pressing it still gives the full reason.
		button.text = "%s: %s" % [what, GameState.tier_lab_note(id)]
	elif id == _armed_id:
		button.text = "PRESS AGAIN TO BUY: %s, %s, NO CERTIFICATE" % [what, GameState.standard_price_text(id)]
	else:
		button.text = "BUY %s  (%s)" % [what, GameState.standard_price_text(id)]
	button.pressed.connect(_on_buy_pressed.bind(id))
	return button


## A sling's row. Its lines are [PLACEHOLDER].
func _spider_row(id: String) -> Button:
	var button: Button = PlanBoardUI._button("")
	button.set_meta(&"standard", id)
	button.disabled = GameState.is_caught(id)
	var what: String = Substrates.species_name(id)
	if button.disabled:
		button.text = "%s: in the dome" % what
	elif GameState.kestrel_spider_note(id) != "":
		# Pressing it still gives the full reason.
		button.text = "%s: %s" % [what, GameState.kestrel_spider_note(id)]
	elif id == _armed_id:
		button.text = "PRESS AGAIN TO BUY: %s, %s, LIVE" % [what, GameState.kestrel_spider_price_text(id)]
	else:
		button.text = "BUY %s  (%s)" % [what, GameState.kestrel_spider_price_text(id)]
	button.pressed.connect(_on_buy_pressed.bind(id))
	return button


func _on_buy_pressed(id: String) -> void:
	var live: bool = id in GameState.kestrel_spiders()
	var problem: String = GameState.kestrel_spider_problem(id) if live else GameState.kestrel_purchase_problem(id)
	if problem == "" and _armed_id != id:
		_armed_id = id
		_result.text = ""
	else:
		_armed_id = ""
		if problem == "":
			if live:
				problem = await FarmCommands.request(&"buy_kestrel_spider", [id])
			else:
				problem = await FarmCommands.request(&"buy_from_kestrel", [id])
		var bought: String = "Bought. It is in its new tank in the dome." if live else "Bought. Send it to OIRM at the bench for its first certificate." # [PLACEHOLDER]
		_result.text = problem if problem != "" else bought
		_result.add_theme_color_override(&"font_color", AMBER if problem != "" else TEAL)
	_refresh()
	_focus_row(id)


## Keyboard and gamepad focus: the row for `id`, else the first usable one.
func _focus_row(id: String) -> void:
	var target: Button = _close_button
	for child: Node in _rows.get_children() + _spider_rows.get_children() + [_sell_button]:
		var row := child as Button
		if row.disabled or not row.visible:
			continue
		if row.get_meta(&"standard") == id:
			target = row
			break
		if target == _close_button:
			target = row
	target.grab_focus()
