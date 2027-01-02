class_name TraderUI
extends Control
## The dome trader: buy, sell and barter. Placement, wording and styling are [PLACEHOLDER].
## Every trade is a host command (FarmCommands: trade_buy, trade_sell, trade_barter).
## The Kestrel and Lin counters are separate and unchanged.

## [PLACEHOLDER] What the buttons beside the amount add to it, left to right.
const STEPS: Array[int] = [-10, -1, 1, 10]

var _lines := OptionButton.new()
var _units := SpinBox.new()
## What the trade costs or pays, over a line saying so, and the same for what the player holds.
var _quote: Label
var _quote_says: Label
var _held: Label
var _held_says: Label
## Why the button is off, or what the last trade came to.
var _why: Label
var _result: Label
var _trade: Button
var _close: Button
var _busy: bool = false
var _day: int
var _focus_before: Control


static func place_stall(station: Node3D, ui_layer: CanvasLayer) -> void:
	var ui := TraderUI.new()
	ui_layer.add_child(ui)
	var click := Clickable.new()
	click.name = "TraderStall"
	click.position = Vector3(0.55, 0.14, -0.50)
	click.collision_layer = 8
	click.collision_mask = 0
	click.verb = "Trade"
	click.hint = "Trader"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.52, 0.26, 0.42)
	shape.shape = box
	click.add_child(shape)
	var mesh := MeshInstance3D.new()
	var body := BoxMesh.new()
	body.size = box.size
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.55, 0.42, 0.25)
	mesh.mesh = body
	mesh.material_override = material
	click.add_child(mesh)
	DomePropArt.hang(click, "stall", [mesh], 0.0, Vector3.DOWN * click.position.y)
	click.add_child(LabFloor.station_sign("TRADE", Vector3(0, 0.56, 0), Color(0.96, 0.84, 0.6)))
	station.add_child(click)
	click.clicked.connect(ui.open)


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shell: FieldPanel = FieldPanel.build(self, "TRADER", 900.0, true, &"coin", PaperTheme.HONEY)
	var column: VBoxContainer = shell.body
	column.add_child(PaperTheme.heading("WHAT TO TRADE", &"truck", PaperTheme.PEACH)) # [PLACEHOLDER]
	_lines.add_theme_font_size_override(&"font_size", 22)
	column.add_child(_lines)
	column.add_child(PaperTheme.heading("HOW MANY", &"weights", PaperTheme.LILAC)) # [PLACEHOLDER]
	_units.min_value = 1
	_units.max_value = TradeRules.max_units()
	_units.value = 1
	# A pad can't type a number: the buttons beside it change it. The mouse and keys still can.
	_units.get_line_edit().focus_mode = Control.FOCUS_CLICK
	_units.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var amount := HBoxContainer.new()
	amount.add_theme_constant_override(&"separation", 8)
	column.add_child(amount)
	var steps: Array[Button] = []
	for step: int in STEPS:
		if step == 1:
			amount.add_child(_units)
		var button: Button = ScopeTheme.button(SP811.signed(float(step), 0), 22)
		button.custom_minimum_size.x = 92
		button.pressed.connect(func() -> void: _units.value += step)
		amount.add_child(button)
		if not steps.is_empty():
			# Straight across the number, which a pad can't stop on.
			button.focus_neighbor_left = button.get_path_to(steps.back())
			steps.back().focus_neighbor_right = steps.back().get_path_to(button)
		steps.append(button)
	# At its ends the row holds the pad, which would go on to the keys below.
	steps[0].focus_neighbor_left = ^"."
	steps.back().focus_neighbor_right = ^"."
	var cards: HBoxContainer = FieldPanel.side_by_side(column)
	var price: VBoxContainer = FieldPanel.card(cards)
	PaperTheme.paint(price, PaperTheme.HONEY)
	_quote_says = ScopeTheme.label("", PaperTheme.MUTED, FieldPanel.SMALL)
	price.add_child(_quote_says)
	_quote = ScopeTheme.label("", PaperTheme.INK, 28)
	price.add_child(_quote)
	var held: VBoxContainer = FieldPanel.card(cards)
	PaperTheme.paint(held, PaperTheme.GREEN)
	_held_says = ScopeTheme.label("YOU HOLD", PaperTheme.MUTED, FieldPanel.SMALL)
	held.add_child(_held_says)
	_held = ScopeTheme.label("", PaperTheme.INK, 28)
	held.add_child(_held)
	_why = ScopeTheme.label("", PaperTheme.WARN, FieldPanel.BODY)
	column.add_child(_why)
	_result = ScopeTheme.label("", PaperTheme.GOOD, FieldPanel.BODY)
	column.add_child(_result)
	_trade = shell.key("", _do_trade)
	_trade.custom_minimum_size.x = 260
	FieldPanel.set_primary(_trade)
	_close = shell.close_key("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"), close)
	PadPlace.tag(_lines, "goods")
	PadPlace.tag(_trade, "trade")
	var lines: Array[Dictionary] = DataManager.get_records(&"trade_rates", "lines")
	lines.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.min_level) < int(b.min_level))
	for line: Dictionary in lines:
		var goods: String = TradeRules.good_name(line.good)
		if line.kind == "barter":
			goods += " for " + TradeRules.good_name(line["get"])
		_lines.add_item("%s · %s · Level %d" % [str(line.kind).capitalize(), goods, int(line.min_level)])
		_lines.set_item_metadata(_lines.item_count - 1, line)
	_lines.item_selected.connect(_refresh.unbind(1))
	_units.value_changed.connect(_refresh.unbind(1))
	GameState.trade_changed.connect(_refresh)
	GameState.hydro_changed.connect(_refresh)
	GameState.cooking_changed.connect(_refresh)
	GameState.credits_changed.connect(_refresh.unbind(1))
	GameClock.day_started.connect(_new_day.unbind(1))
	GameClock.guest_time_shown.connect(_new_day)
	CoopSession.late_answer.connect(_late_trade)
	hide()


func open() -> void:
	if QuestsUI.other_panel_open(get_tree(), self):
		return
	_focus_before = get_viewport().gui_get_focus_owner()
	_result.text = ""
	_refresh()
	show()
	_lines.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
	# No key or pad press reaches the dome, or the way out of it, behind the panel.
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


## Gives the focus back to what had it before open().
func close() -> void:
	hide()
	var before: Control = _focus_before
	_focus_before = null
	if is_instance_valid(before) and before.is_inside_tree() and before.is_visible_in_tree():
		before.grab_focus()


func _new_day() -> void:
	if visible and _day != GameClock.get_day_index():
		_refresh()


func _refresh() -> void:
	if _lines.selected < 0:
		return
	_day = GameClock.get_day_index()
	var player: String = GameState.local_player_id
	var level: int = GameState.skill_level("trading", player)
	var line: Dictionary = _lines.get_selected_metadata()
	var units: int = int(_units.value)
	var value: int = TradeRules.value_of(line.good)
	var kind: String = line.kind
	var good: String = TradeRules.good_name(line.good)
	var count: String = SP811.integer(units)
	_held.text = "%s %s" % [SP811.integer(TradeRules.stock(GameState, line.good)), good]
	match kind:
		"buy":
			_quote_says.text = "COSTS, FOR %s" % count
			_quote.text = "%s CR" % SP811.integer(TradeRules.buy_cost(value, units, level))
			_held.text = "%s CR" % SP811.integer(GameState.credits)
			_trade.text = "Buy"
		"sell":
			_quote_says.text = "PAYS, FOR %s  (%s CR for one)" % [count, SP811.integer(TradeRules.sell_pay(value, 1, level))]
			_quote.text = "%s CR" % SP811.integer(TradeRules.sell_pay(value, units, level))
			_trade.text = "Sell"
		_:
			var target: String = line.get("get", "")
			_quote_says.text = "GIVES, FOR %s %s" % [count, good]
			_quote.text = "%s %s" % [SP811.integer(TradeRules.barter_get(value, TradeRules.value_of(target), units, level)), TradeRules.good_name(target)]
			_trade.text = "Barter"
	var refusal: String = TradeRules.problem(GameState, line, kind, units, player, _day)
	_why.text = refusal
	_trade.disabled = _busy or refusal != ""
	if not _busy:
		PadPlace.off_grey(self, _close)


func _do_trade() -> void:
	var line: Dictionary = _lines.get_selected_metadata()
	var args: Array = [line.id, int(_units.value)]
	match str(line.kind):
		"buy":
			await _request(FarmCommands.request.bind(&"trade_buy", args))
		"sell":
			await _request(FarmCommands.request.bind(&"trade_sell", args))
		_:
			await _request(FarmCommands.request.bind(&"trade_barter", args))


func _request(action: Callable) -> void:
	_busy = true
	_refresh()
	var reply: Variant = await action.call()
	if not is_inside_tree():
		return
	_busy = false
	_show_result(reply)


func _late_trade(action: StringName, _args: Array, reply: Variant) -> void:
	if action not in [&"trade_buy", &"trade_sell", &"trade_barter"] or not reply is String or not is_inside_tree():
		return
	if visible:
		_show_result(reply)
	else:
		GameState.phone_message.emit("Trade done." if reply == "" else reply)


func _show_result(reply: Variant) -> void:
	_result.text = "Done." if reply == "" else str(reply)
	_result.add_theme_color_override(&"font_color", PaperTheme.GOOD if reply == "" else PaperTheme.WARN)
	_refresh()
