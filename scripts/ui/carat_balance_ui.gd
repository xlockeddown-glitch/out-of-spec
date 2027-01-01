class_name CaratBalanceUI
extends GemScreen
## The carat balance's screen: pick a stone, match it with brass weights, then level it again in water.
## The second page puts two known weights on the pans, so a player can see how far off the balance is.
## The host checks and writes the weight.

const GROUP: StringName = &"carat_balance_screen"
const LIGHT: String = "Too light"
const HEAVY: String = "Too heavy"
const LEVEL: String = "Level"
const AIR_FIRST: String = "Make the beam level with the brass weights first."
const AIR_LEVEL: String = "The stone weighs %s carats. Now put it in the water."
const WATER_LEVEL: String = "The beam is level. You can write the weight on the stone's card."
const DONE: String = "The weight is on the stone's card. The buyer pays more for a weighed stone."
const CHECK_INTRO: String = "One pan holds a known weight of %s and the other holds %s. A good balance is level with the rider at %s."
const CHECK_HELP: String = "Slide the rider until the beam is level to see how far off the balance is."
const AWAY: String = "The carat weights are away for calibration until day %s. You can check the balance with them again when they come back."

var _water: bool = false
var _last_cal_day: int = -1
var _last_at: float = -1.0
var _on: Array[bool] = []
var _view := CaratBeam.new()
var _state: Label
var _reading: Label
var _density: Label
var _spread: Label
var _down: Button
var _up: Button
var _next: Button
var _write: Button
var _back: Button
var _pan_row := HBoxContainer.new()
var _rider_row := HBoxContainer.new()
var _brass: Array[Button] = []
var _gems: Dictionary[String, Label] = {}


static func open_for(from: Node) -> bool:
	return open_page(from, GROUP, func() -> bool: return GameState.is_in_service(CaratBalance.ID), func() -> Node: return CaratBalanceUI.new())


func _ready() -> void:
	_chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build(GROUP, "Carat balance", [["stones", "Weigh a stone"], ["check", "Check the balance"]], 290, 330)


func _build_middle(body: Control) -> void:
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override(&"separation", 8)
	body.add_child(middle)
	middle.add_child(_view)
	_view.moved.connect(_changed)
	_state = _text(_view, "", INK, 27)
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Paper behind the words, so the post never runs through them.
	_state.add_theme_stylebox_override(&"normal", ScopeTheme.box(_card_color, ScopeTheme.GOLD, 3, 14, 1))
	_state.position = Vector2(CaratBeam.HUB.x - 72, 173)
	_state.size = Vector2(144, 38)
	_pan_row.add_theme_constant_override(&"separation", 5)
	middle.add_child(_pan_row)
	for i: int in CaratBalance.brass().size():
		var key := _button(_pan_row, "brass:%d" % i, SP811.number(int(CaratBalance.brass()[i]) / 10.0, 1).trim_suffix(".0"), _brass_pressed.bind(i))
		key.toggle_mode = true
		key.draw.connect(CaratBeam.weight_key.bind(key, CaratBalance.brass()[i]))
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Art.paint(key, HONEY, 3)
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
			var face := key.get_theme_stylebox(state) as StyleBoxFlat
			face.content_margin_top = 37
		_brass.append(key)
	_rider_row.add_theme_constant_override(&"separation", 10)
	middle.add_child(_rider_row)
	_down = _run_button(_rider_row, "down", "Left", -1)
	_reading = _text(_rider_row, "", ScopeTheme.CARD_OK, 29)
	_reading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reading.size_flags_vertical = Control.SIZE_FILL
	_reading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_reading.draw.connect(_view.close_up.bind(_reading))
	_up = _run_button(_rider_row, "up", "Right", 1)
	for key: Button in [_down, _up]:
		key.custom_minimum_size.x = 120
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", 10)
	middle.add_child(actions)
	_next = _button(actions, "next", "Put it in the water", _dip)
	_write = _button(actions, "write", "Write it on the card", _record)
	_back = _button(actions, "back", "Weigh it in air again", _lift)
	for key: Button in [_next, _write, _back]:
		key.add_theme_font_size_override(&"font_size", BODY)
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Back to the start of a weighing. A weighed stone gets its brass weights back.
func _reset() -> void:
	_said = ""
	_water = false
	_view.rider = CaratBalance.num("rider_low")
	var left: int = Gems.tenths(_row()) if not _check and Gems.weighed(_row()) else 0
	_on.clear()
	for tenths: int in CaratBalance.brass():
		_on.append(tenths <= left)
		left -= tenths if tenths <= left else 0


func _show_check() -> void:
	var brass: int = CaratBalance.num("check_brass_pan")
	var other: int = CaratBalance.num("check_stone_pan")
	_note(_list, CHECK_INTRO % [CaratBalance.carats(brass), CaratBalance.carats(other), CaratBalance.carats(brass - other)])


func _draw_chart() -> void:
	_clear(_chart)
	_gems.clear()
	_density = null
	if _check:
		_density = _note(_chart, "")
		return
	if _row().is_empty():
		return
	_density = _text(_chart, "", ScopeTheme.CARD_OK, 30)
	_spread = _text(_chart, "", INK, 20)
	for gem: String in Refractometer.lookalikes(_row().gem):
		_gems[gem] = _text(_chart, "", INK, BODY)
		_gems[gem].add_theme_constant_override(&"line_spacing", -1)
		_gems[gem].draw.connect(Art.jewel.bind(_gems[gem], gem))


## Why there is no reading now, or "".
func _problem() -> String:
	var problem: String = CaratBalance.use_problem(GameState, GameState.local_player_id)
	if problem == "" and _check and GameState.at_oirm.has(CaratBalance.WEIGHTS_ID):
		return AWAY % SP811.integer(int(GameState.at_oirm[CaratBalance.WEIGHTS_ID]))
	return problem


func _tenths() -> int:
	var sum: int = 0
	for i: int in _on.size():
		sum += int(CaratBalance.brass()[i]) if _on[i] else 0
	return sum


## Where the rider levels the beam now, in thousandths.
func _at() -> float:
	if _check:
		return CaratBalance.level_at(GameState, CaratBalance.num("check_brass_pan") - CaratBalance.num("check_stone_pan"))
	return CaratBalance.stone_level(GameState, _row()) if not _row().is_empty() else -1.0


## How much too heavy the stone's side is, in carats. Zero is level.
func _off() -> float:
	if _check or _water:
		return 0.0 if CaratBalance.is_level(_view.rider, _at()) else (_view.rider - _at()) / 1000.0
	return (Gems.tenths(_row()) - _tenths()) / 10.0


## Everything that follows the weights and the rider.
func _update() -> void:
	var problem: String = _problem()
	var row: Dictionary = _row()
	var ready_now: bool = problem == "" and (_check or not row.is_empty())
	var riding: bool = _check or _water
	var off: float = _off() if ready_now else 0.0
	var level: bool = ready_now and is_zero_approx(off)
	_last_at = _at()
	_last_cal_day = GameState.get_sensor(CaratBalance.ID).last_cal_day
	_view.sliding = riding
	_view.waiting = _busy
	_view.wet = _water
	_view.known = _check
	_view.picture = Gems.picture_of(row) if not _check and not row.is_empty() else null
	_view.brass.clear()
	for i: int in _on.size():
		_brass[i].set_pressed_no_signal(_on[i])
		if _on[i]:
			_view.brass.append(int(CaratBalance.brass()[i]))
	if _check:
		_view.brass.append(roundi(CaratBalance.num("check_brass_pan") / 100.0))
	_view.tip(off)
	# In air the words are about the brass weights. In water they are about the rider's side.
	var light: bool = off < 0.0 if riding else off > 0.0
	_state.text = "" if not ready_now else LEVEL if level else LIGHT if light else HEAVY
	_pan_row.visible = not riding
	_rider_row.visible = riding
	_next.visible = not riding
	_write.visible = _water
	_back.visible = _water
	_reading.text = "Rider at %s" % CaratBalance.carats(_view.rider) if problem == "" else TagOut.NO_READING
	_calibrated.text = PlayerText.glue(Refractometer.calibrated_text(GameState, CaratBalance.ID, "balance"))
	var words: String = problem if problem != "" else _said
	if words == "" and ready_now:
		words = _advice(level, light, riding)
	_message.text = PlayerText.glue(words)
	if _density == null:
		return
	if _check:
		_density.text = PlayerText.glue("" if problem != "" else _check_words() if level else CHECK_HELP)
		_density.visible = problem == ""
		return
	_show_fits(row, level and _water)


func _advice(level: bool, light: bool, riding: bool) -> String:
	if not level and riding:
		return "%s. Slide the rider to the %s." % [LIGHT if light else HEAVY, "right" if light else "left"]
	if _check:
		return ""
	if _water:
		var verdict: String = CaratBalance.verdict(_row(), _tenths(), _view.rider)
		return verdict if verdict != "" else WATER_LEVEL
	if level:
		return AIR_LEVEL % SP811.number(_tenths() / 10.0, 1)
	return "%s. %s The brass weights add up to %s carats." % [LIGHT if light else HEAVY,
			"Add a weight." if light else "Take a weight off.", SP811.number(_tenths() / 10.0, 1)]


## The density and the chart. The chart only says what fits once the beam is level in water.
func _show_fits(row: Dictionary, weighed: bool) -> void:
	var tenths: int = _tenths()
	_density.text = PlayerText.glue("Density: %s" % CaratBalance.said(CaratBalance.measured(tenths, _view.rider)) if weighed else "Gem densities")
	var wide: Vector2i = CaratBalance.spread(tenths, _view.rider) if weighed else Vector2i.ZERO
	_spread.text = PlayerText.glue("It could be from %s to %s." % [CaratBalance.said(wide.x), CaratBalance.said(wide.y)] if weighed
			else "These gems look like this stone. Weigh it twice to find its density.")
	for gem: String in _gems:
		var fits: bool = weighed and CaratBalance.fits(gem, tenths, _view.rider)
		_gems[gem].text = "%s\n%s%s" % [Gems.data().gems[gem].name, CaratBalance.range_text(gem), "" if not weighed else "   Fits" if fits else "   Doesn't fit"]
		var card := ScopeTheme.box(MINT if fits else _card_color,
				ScopeTheme.CARD_OK if fits else NotebookPaper.PAPER_EDGE, 3 if fits else 2, 12, 4)
		card.content_margin_left = 68
		_gems[gem].add_theme_stylebox_override(&"normal", card)


func _check_words() -> String:
	var good: int = CaratBalance.num("check_brass_pan") - CaratBalance.num("check_stone_pan")
	var off: int = _view.rider - good
	var words: String = "The beam is level with the rider at %s. " % CaratBalance.carats(_view.rider)
	if off == 0:
		return words + "That is exactly right."
	words += "That is %s too %s. " % [CaratBalance.carats(absi(off)), "high" if off > 0 else "low"]
	var most: int = roundi(GameState.get_sensor(CaratBalance.ID).mpe * 1000.0)
	if absi(off) <= most:
		return words + "The balance is allowed to be off by up to %s, so you can use it." % CaratBalance.carats(most)
	return words + "The balance is only allowed to be off by %s. Calibrate it at the calibration bench." % CaratBalance.carats(most)


# --- Weighing --------------------------------------------------------------------

func _brass_pressed(i: int) -> void:
	if not _busy and not _closing:
		_on[i] = not _on[i]
		_changed()


func _dip() -> void:
	if _busy or _closing or _problem() != "" or _row().is_empty():
		return
	if not is_zero_approx(_off()):
		_said = AIR_FIRST
		_update()
		return
	_water = true
	_changed()
	_view.grab_focus()


func _lift() -> void:
	if _busy or _closing:
		return
	_water = false
	_changed()
	_brass[0].grab_focus()


func _record() -> void:
	var row: Dictionary = _row()
	if _busy or _closing or row.is_empty():
		return
	if _problem() == "" and not is_zero_approx(_off()):
		_said = CaratBalance.NOT_LEVEL
		_update()
		return
	var answer: Variant = await _ask(&"weigh_gem", [_index, Gems.stamp(row), _tenths(), _view.rider])
	if answer == null:
		return
	_tell(answer if answer != "" else DONE)
	if answer == "" and not GameSettings.reduced_effects():
		_view.sparkle()


# --- Keys and pad ----------------------------------------------------------------

func _step(by: int) -> void:
	if not _busy and not _closing and (_check or _water):
		_view.set_rider(_view.rider + by * CaratBalance.num("rider_step"))


func _process(delta: float) -> void:
	if _closing:
		return
	if not _here() or not GameState.is_in_service(CaratBalance.ID):
		close()
		return
	# The balance drifts, and a guest hears of a calibration from the host.
	if not _busy and (not is_equal_approx(_at(), _last_at) or GameState.get_sensor(CaratBalance.ID).last_cal_day != _last_cal_day
			or (_problem() != "") != (_reading.text == TagOut.NO_READING)):
		_update()
	_run(delta)


func _knob() -> Control:
	return _view


func _accept(focused: Control) -> void:
	if focused == _view:
		(_write if _water else _down).grab_focus()


func _stops() -> Array[Control]:
	var out: Array[Control] = []
	out.append_array(_stones)
	if _view.sliding:
		out.append(_view)
	out.append_array(_brass)
	out.append_array([_down, _up, _next, _write, _back])
	out.append_array(_tabs)
	out.append(_close)
	return out.filter(func(stop: Control) -> bool: return stop.is_visible_in_tree())
