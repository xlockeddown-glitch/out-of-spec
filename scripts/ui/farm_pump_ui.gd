class_name FarmPumpUI
extends Control
## The farm fuel pump's screen (slice 375). On foot within reach of the pump, the
## interact key opens it. Every button asks through FarmCommands, so guests work.

const TEAL: Color = ScopeTheme.TEAL
const AMBER: Color = ScopeTheme.AMBER
const TEXT: Color = ScopeTheme.INK
const DIM: Color = ScopeTheme.INK_MUTED
## The on-foot verb at the pump.
const VERB: String = "Use the fuel pump"
const EXPLAIN: String = "Warm fuel takes up more room. The meter counts liters as they are now; the tank counts them at 15 °C, so the same load reads more at noon than at dawn."
const AT_PUMP: String = "Stand on foot beside the pump."
const TANK_EMPTY: String = "The farm fuel tank is empty."
## Seconds between refreshes of the readings while the screen is open (the air warms and cools).
const REFRESH_S: float = 0.5
## Button ids, in the order shown.
const BUTTONS: Array[StringName] = [&"order", &"pour", &"tractor_10", &"tractor_fill", &"can_10", &"can_fill", &"prove", &"adjust"]

## The buttons that spend credits at a press: the screen never opens on one.
const COSTS_CREDITS: Array[StringName] = [&"order"]

## [PLACEHOLDER] What each pair of buttons is about, in front of it.
const PAIRS: Array[String] = ["FARM TANK", "TRACTOR", "CAN", "METER"]

## The props in the world, for the meter's last run. Null in tests: the meter reads 0.
var station: FarmFuelStation = null
## The farm's verb_target, so the key opens the pump only when the pump is the verb shown.
## Unset: any press in reach opens it.
var chooser: Callable = Callable()

## Optional injected farm state and commands for tests; default to the autoloads.
var _farm: Node = null
var _commands: Node = null
var _readings: Label
var _result: Label
var _grid: GridContainer
var _close_button: Button
var _buttons: Dictionary[StringName, Button] = {}
var _since_refresh: float = 0.0
var _busy: bool = false


## Adds the props to `world` and the screen to `ui_parent`. Returns the screen.
static func install(world: Node, ui_parent: Node, verb_chooser: Callable) -> FarmPumpUI:
	var props := FarmFuelStation.new()
	props.name = "FarmFuelStation"
	world.add_child(props)
	var screen := FarmPumpUI.new()
	screen.name = "FarmPumpUI"
	screen.station = props
	screen.chooser = verb_chooser
	ui_parent.add_child(screen)
	return screen


## The on-foot verb for the farm's prompt: the pump, when `farm`'s own player is in reach of it.
static func verb_target(farm: Node = GameState) -> Dictionary:
	if not farm.farm_fuel_actor_near_pump(farm.local_player_id):
		return {}
	return {"at": FarmFuel.PUMP_SPOT, "verb": VERB, "action": &"interact"}


func set_farm(farm: Node, commands: Node = null) -> void:
	_farm = farm
	_commands = commands


func _state() -> Node:
	return _farm if _farm != null else GameState


func _asker() -> Node:
	return _commands if _commands != null else FarmCommands


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shell: FieldPanel = FieldPanel.build(self, "FARM FUEL PUMP", 1180.0)
	var top: HBoxContainer = FieldPanel.side_by_side(shell.body)
	var readings: VBoxContainer = FieldPanel.card(top)
	(readings.get_parent() as Control).size_flags_stretch_ratio = 2.0
	_readings = ScopeTheme.label("", TEXT, FieldPanel.SMALL)
	_readings.name = "Readings"
	readings.add_child(_readings)
	var explain: Label = ScopeTheme.label(EXPLAIN, DIM, 17)
	explain.name = "Explain"
	FieldPanel.card(top).add_child(explain)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override(&"h_separation", 10)
	_grid.add_theme_constant_override(&"v_separation", 6)
	shell.body.add_child(_grid)
	for i: int in BUTTONS.size():
		if i % 2 == 0:
			var about: Label = FieldPanel.heading(PAIRS[i / 2])
			about.autowrap_mode = TextServer.AUTOWRAP_OFF
			_grid.add_child(about)
		var id: StringName = BUTTONS[i]
		var button: Button = ScopeTheme.button("", 18)
		button.name = "Pump_" + String(id)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0, 52)
		FieldPanel.says_why(button)
		button.pressed.connect(_on_pressed.bind(id))
		_grid.add_child(button)
		_buttons[id] = button
	FieldPanel.set_primary(_buttons[&"tractor_fill"])
	_result = ScopeTheme.label("", TEAL, FieldPanel.SMALL)
	_result.name = "Result"
	shell.body.add_child(_result)
	_close_button = shell.close_key("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"), hide)
	hide()
	var farm: Node = _state()
	farm.farm_fuel_changed.connect(_on_farm_changed)
	farm.drift_exposure_changed.connect(_on_farm_changed)
	farm.fuel_changed.connect(_on_farm_changed)
	farm.credits_changed.connect(_on_farm_changed.unbind(1))


func _process(delta: float) -> void:
	if not visible:
		return
	if not can_open():
		hide()
		return
	_since_refresh += delta
	if _since_refresh >= REFRESH_S:
		_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if visible:
		if event.is_action_pressed(&"ui_cancel"):
			get_viewport().set_input_as_handled()
			hide()
		elif event.is_pressed() and (event is InputEventKey or event is InputEventJoypadButton):
			get_viewport().set_input_as_handled()  # no farm shortcut works behind the screen
	elif event.is_action_pressed(&"interact") and _is_chosen() and not QuestsUI.other_panel_open(get_tree(), self):
		get_viewport().set_input_as_handled()
		open()


## True when this screen's player stands on foot within reach of the pump.
func can_open() -> bool:
	var farm: Node = _state()
	return farm.farm_fuel_actor_near_pump(farm.local_player_id)


## True when a press of the interact key means the pump, not another verb in reach.
func _is_chosen() -> bool:
	if not can_open():
		return false
	return not chooser.is_valid() or (chooser.call() as Dictionary).get("verb", "") == VERB


## Opens the screen, or does nothing (returns false) out of reach or seated.
func open() -> bool:
	if not can_open():
		return false
	_result.text = ""
	_refresh()
	show()
	_focus(_first_free())
	return true


func _on_farm_changed() -> void:
	if visible:
		_refresh()


func _meter_l() -> float:
	return station.meter_l if station != null else 0.0


func _refresh() -> void:
	_since_refresh = 0.0
	var farm: Node = _state()
	_readings.text = "\n".join(reading_lines(farm, _meter_l()))
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var states: Dictionary[StringName, Dictionary] = button_states(farm, farm.local_player_id)
	for id: StringName in BUTTONS:
		var state: Dictionary = states[id]
		var button: Button = _buttons[id]
		var reason: String = state["reason"]
		button.disabled = reason != "" or _busy
		button.text = str(state["label"]) if reason == "" else "%s: %s" % [state["label"], reason]
	# Wait for the answer before handing focus on: every button is grey while busy.
	if visible and not _busy and focused is Button and (focused as Button).disabled and _buttons.values().has(focused):
		_focus(_first_free())


## The first usable button that spends no credits, or &"" when there is none.
func _first_free() -> StringName:
	for id: StringName in BUTTONS:
		if not id in COSTS_CREDITS and not _buttons[id].disabled:
			return id
	return &""


## Keyboard and gamepad focus: the button `id`, else the first usable one that spends no credits,
## else Close. The player goes to a button that spends themselves: it is never handed to them.
func _focus(id: StringName) -> void:
	if not _buttons.has(id) or _buttons[id].disabled:
		id = _first_free()
	(_close_button if id == &"" else _buttons[id]).grab_focus()


## The readings, one plain line each.
static func reading_lines(farm: Node, meter_l: float) -> PackedStringArray:
	var status: Dictionary = farm.farm_fuel_status()
	var lines: PackedStringArray = []
	lines.append("Meter reading now: %s" % (TagOut.NO_READING + "  " + TagOut.TAG if farm.is_tagged(FarmFuel.METER_ID)
		else FarmFuelStation.meter_text(meter_l)))
	lines.append("Temperature now: %s °C" % SP811.number(float(status["temp_c"]), 1))
	lines.append("Tank sight tube: about %s L (it reads in steps of %s L)" % [
		SP811.integer(int(roundf(float(status["tube_l"])))), SP811.integer(int(FarmFuel.TUBE_STEP_L))])
	lines.append("Book stock: %s L" % SP811.number(float(status["book_l"]), 1))
	if str(status["clue"]) != "":
		lines.append(str(status["clue"]))
	var pending: float = float(status["pending_l"])
	if pending > FarmFuel.RESIDUE:
		lines.append("Bulk order: %s L from Bram arrives tomorrow morning." % SP811.number(pending, 1))
	else:
		lines.append("Bulk order: none on the way.")
	lines.append(_prover_line(farm))
	lines.append(_proving_line(farm))
	return lines


static func _prover_line(farm: Node) -> String:
	if not farm.owned_standards.has(FarmFuel.PROVER_ID):
		return "Prover can: not on the colony."
	if farm.at_oirm.has(FarmFuel.PROVER_ID):
		return "Prover can: at OIRM until day %d." % farm.at_oirm[FarmFuel.PROVER_ID]
	var prover: DriftingSensor = farm.get_sensor(FarmFuel.PROVER_ID)
	if prover == null:
		return "Prover can: not on the colony."
	var due: String = "due day %d" % prover.cal_due_day
	if prover.is_overdue(GameClock.get_day_index()):
		due = "overdue since day %d" % prover.cal_due_day
	if farm.is_tagged(FarmFuel.PROVER_ID):
		return "Prover can: tagged %s." % TagOut.TAG
	return "Prover can: %s, reads to %s L." % [due, SP811.number(prover.resolution, 2)]


static func _proving_line(farm: Node) -> String:
	var run: Dictionary = farm.farm_fuel_proving
	if run.is_empty():
		return "Last proving run: none yet."
	var when: String = "today" if int(run.get("day", -1)) == GameClock.get_day_index() else "on an earlier day; prove again before you adjust"
	return "Last proving run: meter %s L, prover can %s L at %s °C (%s)." % [
		SP811.number(float(run.get("meter_reading", 0.0)), 2), SP811.number(float(run.get("prover_reading", 0.0)), 2),
		SP811.number(float(run.get("temp_c", 0.0)), 1), when]


## Each button's label and why it cannot be pressed now ("" when it can). The host
## checks again; these are the same rules, read from what this screen is shown.
static func button_states(farm: Node, who: String) -> Dictionary[StringName, Dictionary]:
	var at_pump: bool = farm.farm_fuel_actor_near_pump(who)
	var tank: float = float(farm.farm_fuel_tank)
	var can: float = float(farm.fuel_can_in_hand(who))
	var here: String = "" if at_pump else AT_PUMP
	var empty: String = TANK_EMPTY if tank <= FarmFuel.RESIDUE else ""
	var states: Dictionary[StringName, Dictionary] = {}
	# Order a bulk load.
	var order: String = ""
	if float(farm.farm_fuel_pending) > FarmFuel.RESIDUE:
		order = "A bulk fuel delivery is already on the way."
	elif FarmFuel.TANK_CAPACITY_L - tank < FarmFuel.BULK_ORDER_L - FarmFuel.RESIDUE:
		order = "The farm tank lacks room for %s L." % SP811.integer(int(FarmFuel.BULK_ORDER_L))
	elif int(farm.credits) < FarmFuel.BULK_ORDER_PRICE_CR:
		order = "The balance is %s CR." % SP811.integer(int(farm.credits))
	states[&"order"] = { "label": "Order bulk load from Bram (%s L for %s CR)" % [
		SP811.integer(int(FarmFuel.BULK_ORDER_L)), SP811.integer(FarmFuel.BULK_ORDER_PRICE_CR)], "reason": order }
	# Pour my can into the tank.
	var pour: String = here
	if pour == "" and not RoverFuel.holding(can):
		pour = "You have no fuel can in your hands."
	elif pour == "" and FarmFuel.TANK_CAPACITY_L - tank < FarmFuel.POUR_MIN_SPACE_L:
		pour = "The farm tank is full."
	states[&"pour"] = { "label": "Pour my can into the tank", "reason": pour }
	# Into my tractor.
	var rover_id: String = tractor_for(farm, who)
	var tractor: String = here if here != "" else TagOut.refusal(farm, FarmFuel.METER_ID)
	if tractor == "" and rover_id == "":
		tractor = "Park your tractor beside the pump."
	elif tractor == "" and empty != "":
		tractor = empty
	elif tractor == "" and RoverFuel.TANK_L - float(farm.rover_fuel_liters(rover_id)) <= FarmFuel.RESIDUE:
		tractor = "The tractor tank is full."
	states[&"tractor_10"] = { "label": "Pump %s L into my tractor" % SP811.integer(int(FarmFuel.PRESET_L)), "reason": tractor }
	states[&"tractor_fill"] = { "label": "Fill up my tractor", "reason": tractor }
	# Into my can.
	var into_can: String = here if here != "" else TagOut.refusal(farm, FarmFuel.METER_ID)
	if into_can == "" and empty != "":
		into_can = empty
	elif into_can == "" and RoverFuel.CAN_L - can <= FarmFuel.RESIDUE:
		into_can = "Your can is full."
	states[&"can_10"] = { "label": "Pump %s L into my can" % SP811.integer(int(FarmFuel.PRESET_L)), "reason": into_can }
	states[&"can_fill"] = { "label": "Fill up my can", "reason": into_can }
	# Prove and adjust.
	var prove: String = here
	if prove == "" and not farm.owned_standards.has(FarmFuel.PROVER_ID):
		prove = "The prover can is not on the colony."
	elif prove == "" and farm.at_oirm.has(FarmFuel.PROVER_ID):
		prove = "The prover can is at OIRM until day %d." % farm.at_oirm[FarmFuel.PROVER_ID]
	elif prove == "" and farm.is_tagged(FarmFuel.PROVER_ID):
		prove = TagOut.refusal(farm, FarmFuel.PROVER_ID)
	elif prove == "" and tank < FarmFuel.PROVER_MIN_TANK_L:
		prove = "It needs %s L in the farm tank." % SP811.integer(int(FarmFuel.PROVER_MIN_TANK_L))
	states[&"prove"] = { "label": "Prove the meter (%s L)" % SP811.integer(int(FarmFuel.PROVER_NOMINAL_L)), "reason": prove }
	var adjust: String = here
	var run: Dictionary = farm.farm_fuel_proving
	if adjust == "":
		adjust = TagOut.refusal(farm, FarmFuel.PROVER_ID)
	if adjust == "" and (run.is_empty() or int(run.get("day", -1)) != GameClock.get_day_index()):
		adjust = "Prove the meter first today."
	states[&"adjust"] = { "label": "Adjust the meter", "reason": adjust }
	return states


## The tractor the pump fills: the player's own, when it stands parked within reach. Else "".
static func tractor_for(farm: Node, who: String) -> String:
	var rover_id: String = str(farm.rover_for(who))
	return rover_id if rover_id != "" and farm.farm_fuel_tractor_near_pump(rover_id, who) else ""


func _on_pressed(id: StringName) -> void:
	if _busy:
		return
	var farm: Node = _state()
	var who: String = farm.local_player_id
	var tank_before: float = float(farm.farm_fuel_tank)
	_busy = true
	var answer: Variant
	match id:
		&"order":
			answer = await _asker().request(&"order_bulk_fuel")
		&"pour":
			answer = await _asker().request(&"pour_into_farm_tank")
		&"tractor_10", &"tractor_fill":
			answer = await _asker().request(&"pump_into_tractor", [tractor_for(farm, who), id == &"tractor_fill"])
		&"can_10", &"can_fill":
			answer = await _asker().request(&"pump_into_can", [id == &"can_fill"])
		&"prove":
			answer = await _asker().request(&"prove_pump_meter")
		&"adjust":
			answer = await _asker().request(&"adjust_pump_meter")
	_busy = false
	if not is_inside_tree():
		return
	var problem: String = refusal_of(answer)
	_result.text = problem if problem != "" else result_line(id, answer, float(farm.farm_fuel_tank) - tank_before)
	_result.add_theme_color_override(&"font_color", AMBER if problem != "" else TEAL)
	_refresh()
	if visible and get_viewport().gui_get_focus_owner() == null:
		_focus(id)


## Why the host said no, or "".
static func refusal_of(answer: Variant) -> String:
	if answer is Dictionary:
		var result: Dictionary = answer
		if bool(result.get("ok", false)):
			return ""
		return str(result.get("reason", "The pump did not run."))
	return str(answer) if answer != null else ""


## What happened, in plain words: what the meter said and what the tank gained or gave.
## `tank_change` is the farm tank's change in liters at 15 °C, as this screen saw it.
static func result_line(id: StringName, answer: Variant, tank_change: float) -> String:
	var result: Dictionary = answer if answer is Dictionary else {}
	match id:
		&"order":
			return "Ordered. Bram delivers %s L tomorrow morning; the tank gains it then." % SP811.integer(int(FarmFuel.BULK_ORDER_L))
		&"pour":
			if tank_change > FarmFuel.RESIDUE:
				return "Poured. The tank gained %s L. No meter on the way in." % SP811.number(tank_change, 2)
			return "Poured your can into the tank. No meter on the way in."
		&"tractor_10", &"tractor_fill", &"can_10", &"can_fill":
			var into: String = "tractor" if id in [&"tractor_10", &"tractor_fill"] else "can"
			return "The meter said %s L at %s °C. That went into your %s." % [
				SP811.number(float(result.get("shown_l", 0.0)), 2), SP811.number(float(result.get("temp_c", 0.0)), 1), into]
		&"prove":
			return "The meter said %s L; the prover can read %s L at %s °C. The fuel went back, so the tank gained and lost nothing." % [
				SP811.number(float(result.get("meter_reading", 0.0)), 2), SP811.number(float(result.get("prover_reading", 0.0)), 2),
				SP811.number(float(result.get("temp_c", 0.0)), 1)]
		&"adjust":
			return "Meter adjusted against the prover can. The book now matches the tank."
	return ""
