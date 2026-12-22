class_name TraderUI
extends Control
## The dome trader: buy, sell and barter. Placement, wording and styling are [PLACEHOLDER].
## Every trade is a host command (FarmCommands: trade_buy, trade_sell, trade_barter).
## The Kestrel and Lin counters are separate and unchanged.

## [PLACEHOLDER] What the buttons beside the amount add to it, left to right.
## Where the sign floats over this station (slice 444): the three stations share one table, so each sign has its own spot (TRADE sits up and right, clear of the PAIRING TANK sign) and none touches another.
const LABEL_AT: Vector3 = Vector3(0.3, 0.5, 0.0)

const STEPS: Array[int] = [-10, -1, 1, 10]

var _lines := OptionButton.new()
var _units := SpinBox.new()
var _quote := Label.new()
var _trade := Button.new()
var _result := Label.new()
var _busy: bool = false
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
	click.add_child(TunnelLook.label("TRADE", LABEL_AT, Color(0.96, 0.84, 0.6)))
	station.add_child(click)
	click.clicked.connect(ui.open)


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", PlanBoardUI._panel_style())
	panel.custom_minimum_size.x = 530
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	column.add_child(PlanBoardUI._label("Trader", Color(0.88, 0.93, 0.86), 26))
	column.add_child(_lines)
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
		var button := Button.new()
		button.text = SP811.signed(float(step), 0)
		button.custom_minimum_size.x = 56
		button.pressed.connect(func() -> void: _units.value += step)
		amount.add_child(button)
		if not steps.is_empty():
			# Straight across the number, which a pad can't stop on.
			button.focus_neighbor_left = button.get_path_to(steps.back())
			steps.back().focus_neighbor_right = steps.back().get_path_to(button)
		steps.append(button)
	column.add_child(_quote)
	_quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_trade)
	_trade.pressed.connect(_do_trade)
	column.add_child(_result)
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close_button := Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(close)
	column.add_child(close_button)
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
	GameState.credits_changed.connect(_refresh.unbind(1))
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


func _refresh() -> void:
	if _lines.selected < 0:
		return
	var player: String = GameState.local_player_id
	var level: int = GameState.skill_level("trading", player)
	var line: Dictionary = _lines.get_selected_metadata()
	var units: int = int(_units.value)
	var value: int = TradeRules.value_of(line.good)
	var kind: String = line.kind
	match kind:
		"buy":
			_quote.text = "Costs %d CR for %d. You hold %d CR." % [TradeRules.buy_cost(value, units, level), units, GameState.credits]
			_trade.text = "Buy"
		"sell":
			_quote.text = "Pays %d CR for one, %d CR for %d. You hold %d." % [TradeRules.sell_pay(value, 1, level), TradeRules.sell_pay(value, units, level), units, TradeRules.stock(GameState, line.good)]
			_trade.text = "Sell"
		_:
			var target: String = line.get("get", "")
			_quote.text = "%d %s for %d %s. You hold %d." % [units, TradeRules.good_name(line.good), TradeRules.barter_get(value, TradeRules.value_of(target), units, level), TradeRules.good_name(target), TradeRules.stock(GameState, line.good)]
			_trade.text = "Barter"
	var refusal: String = TradeRules.problem(GameState, line, kind, units, player, GameClock.get_day_index())
	if refusal != "":
		_quote.text += "\n" + refusal
	_trade.disabled = _busy or refusal != ""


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
	_result.text = "Done." if reply == "" else str(reply)
	_refresh()
