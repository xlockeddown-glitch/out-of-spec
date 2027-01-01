class_name SmithForgeUI
extends SmithScreen
## Only the thermometer reading lives here. The host works out what happened to the steel.

enum Stage { HEAT, HAMMER, QUENCH, TEMPER }
const GROUP := &"smith_forge_screen"
const PILLS := ["Heat", "Hammer", "Quench", "Temper"]
## The part of the meter the hardening band takes on a small window.
const SMALL_BAND := Vector2(0.5, 0.72)
const FREE := "You use the materials when you take the tool out. Closing the forge earlier costs nothing."

var _work: Dictionary = _book.work
var _setting: GemSettingPage
var _rack := false
var _confirm := false
var _giving := false
var _friends: Array[String] = []
var _stage := Stage.HEAT
var _degrees: float = _work.start_c
var _harden_at := 0
var _taken := false
var _swings := 0
var _score := 0.0
var _travel := 0.0
var _view := SmithForgeView.new()
var _pills: Array[Label] = []
var _steps := HBoxContainer.new()
var _reading: Label
var _meter := Control.new()
var _track := ScopeTheme.box(NotebookPaper.CLOTH_DARK, INK, 2, 12, 0)
var _card: Label
var _bellows: Button
var _give: Button
var _scrap: Button
var _keep: Button
var _restart: Button


static func open_for(from: Node) -> bool:
	return open_page(from, GROUP, func() -> bool: return GameState.is_in_service(Smithing.ID), func() -> Node: return SmithForgeUI.new())


func _ready() -> void:
	_chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_work()
	_build(GROUP, "Forge", [["forge", "Work at the forge"], ["check", "Check the thermometer"], ["setting", "Set a gem"]], 314, 380)
	super()
	GameState.stone_changed.connect(_refresh)
	GameState.ore_changed.connect(_refresh.unbind(1))
	GameState.skill_leveled.connect(_refresh.unbind(3))


func _build_middle(body: Control) -> void:
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override(&"separation", 10)
	body.add_child(middle)
	middle.add_child(_view)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override(&"separation", 10)
	middle.add_child(keys)
	_bellows = _hold_button(keys, "pump", "Hold the bellows", _changed)
	_press_action(keys, _advance)
	_keep = _button(keys, "keep", "Keep it", _keep_tool)
	for key: Button in [_bellows, _action, _keep]:
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Art.paint(_bellows, PEACH)
	_chart.add_child(_steps)
	for word: String in PILLS:
		var pill := _text(_steps, word, INK, 20)
		pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pill.autowrap_mode = TextServer.AUTOWRAP_OFF
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_pills.append(pill)
	_reading = _text(_chart, "", NotebookPaper.CLOTH_DARK, 35)
	_reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_meter.custom_minimum_size.y = 52
	_meter.draw.connect(_draw_meter)
	_chart.add_child(_meter)
	_card = _note(_chart, "")
	_restart = _button(_chart, "restart", "Start over", _start_over)
	Art.paint(_restart, _card_color)
	_give = _button(_chart, "give", "Give to a player", _choose_friend)
	_scrap = _button(_chart, "scrap", "Scrap this tool", _ask_scrap)
	Art.paint(_scrap, PEACH)


func _turn_page(page: int) -> void:
	if _closing or _busy:
		return
	if page == 2 and not _setting:
		_setting = GemSettingPage.new()
		_setting.build(self, _chart.get_parent())
		var tools := Smithing.rows(GameState, GameState.local_player_id)
		if not tools.is_empty():
			_setting.tool_id = _tool if _tool != 0 else tools.front().id
	if _setting:
		_setting.visible = page == 2
		_setting.view.visible = page == 2
		_view.get_parent().visible = page != 2
		_chart.visible = page != 2
	super(page)


func _setting_gem() -> bool:
	return _setting != null and _setting.visible


func _refresh() -> void:
	super()
	if _setting_gem() and not get_tree().process_frame.is_connected(_reveal_focus):
		# The scroll container needs the new row heights before it can follow a rebuilt button.
		get_tree().process_frame.connect(_reveal_focus, CONNECT_ONE_SHOT)


func _reveal_focus() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if focus and _list.is_ancestor_of(focus):
		(_list.get_parent() as ScrollContainer).ensure_control_visible(focus)


func _pick(index: int) -> void:
	if _busy or _closing:
		return
	_setting.stamp = Gems.stamp(Gems.pouch(GameState, GameState.local_player_id)[index])
	_reset()
	_refresh()


func _materials(inputs: Dictionary) -> String:
	var parts := PackedStringArray()
	for id: String in inputs:
		parts.append("%d %s" % [inputs[id], FabRules.material_name(id)])
	return " and ".join(parts)


func _problem(kind: String, again: bool) -> String:
	var who := GameState.local_player_id
	var spec: Dictionary = _book.kinds[kind]
	if GameState.skill_level("smithing", who) < spec.level:
		return "Reach Smithing level %d." % spec.level
	if not again and Smithing.rows(GameState, who).size() >= _book.max_tools:
		return Smithing.FULL
	var inputs: Dictionary = _book.reforge_inputs if again else spec.inputs
	for id: String in inputs:
		if FabRules.stock(GameState, id) < inputs[id]:
			return "The farm has %d %s." % [FabRules.stock(GameState, id), FabRules.material_name(id)]
	return TagOut.refusal(GameState, Smithing.ID)


## A give or a scrap can work even though its answer never came. The tool is gone from the list then.
func _forget_missing_tool() -> void:
	if _tool == 0 or Smithing.rows(GameState, GameState.local_player_id).any(func(row: Dictionary) -> bool: return row.id == _tool):
		return
	var said := _said
	_tool = 0
	_rack = false
	_confirm = false
	_giving = false
	_new_work()
	_said = said


func _list_stones() -> void:
	_forget_missing_tool()
	if _setting_gem():
		_setting.list_choices()
		return
	if _giving:
		_friends = GameState.plate_friends(GameState.local_player_id)
		_text(_list, "Who gets the tool?", NotebookPaper.CLOTH_DARK, 26)
		for who: String in _friends:
			var key := _button(_list, "give:" + who, CoopUI.player_name(who), _hand_over.bind(who))
			key.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_stones.append(key)
		if _friends.is_empty():
			_note(_list, "Wait for another player to join you in the dome.")
		return
	_text(_list, "Make a tool", NotebookPaper.CLOTH_DARK, 26)
	for kind: String in _book.kinds:
		var spec: Dictionary = _book.kinds[kind]
		var why := _problem(kind, false)
		var words := "%s  ·  Level %d\nUse %s." % [str(spec.name).capitalize(), spec.level, _materials(spec.inputs)]
		if why != "":
			words += "\n" + why
		_choice(kind, 0, words)
	_text(_list, "Your tools", NotebookPaper.CLOTH_DARK, 26)
	var tools := Smithing.rows(GameState, GameState.local_player_id)
	for row: Dictionary in tools:
		_choice(row.kind, row.id, _tool_words(row))
	if tools.is_empty():
		_text(_list, "You have no tools yet.")


func _pick_tool(kind: String, id: int) -> void:
	if _busy or _closing:
		return
	if _setting_gem():
		_setting.tool_id = id
		_reset()
		_refresh()
		return
	if _kind != kind or _tool != id:
		_kind = kind
		_tool = id
		_rack = id != 0
		_confirm = false
		_new_work()
	_refresh()
	_fallback().grab_focus()


func _start_over() -> void:
	if _busy or _closing or not _restart.visible:
		return
	_rack = _tool != 0
	_new_work()
	_refresh()
	_fallback().grab_focus()


func _new_work() -> void:
	_let_go()
	_said = ""
	_stage = Stage.HEAT
	_degrees = _work.start_c
	_taken = false
	_swings = 0
	_score = 0.0
	_travel = 0.0
	_harden_at = 0
	if _auto:
		_degrees = (float(_book.harden.full_from_c) + float(_book.harden.full_to_c)) / 2.0


func _show_check() -> void:
	_note(_list, "The melting point set has a certified temperature. Compare it with the thermometer reading.")


func _check_text() -> String:
	if GameState.at_oirm.has(Smithing.STANDARD_ID):
		return "The melting point set is away for calibration until day %s." % SP811.integer(GameState.at_oirm[Smithing.STANDARD_ID])
	var certified := GameState.get_sensor(Smithing.STANDARD_ID).certified_at
	_check_reading = _comparison(Smithing.STANDARD_ID, Smithing.ID)
	return "The set is certified at %s °C.\nThe thermometer reads %s °C." % [SP811.number(certified, 1), SP811.number(_check_reading, 1)]


## Invert the straight part of the tempering curve for fully hardened steel.
func _middle() -> int:
	var band: Array = _book.kinds[_kind].band_hrc
	var full: float = _book.harden.full_hrc
	var temper: Dictionary = _book.temper
	var per_hrc := (float(temper.mark_c) - float(temper.start_c)) / (full - float(temper.mark_hrc))
	return roundi(float(temper.start_c) + (full - (float(band[0]) + float(band[1])) / 2.0) * per_hrc)


func _maximum() -> int:
	return int(_book.temper_reading_max if _stage == Stage.TEMPER else _book.harden_reading_max)


func _shape() -> int:
	return roundi(_score * float(_book.shape_max) / float(_work.strikes))


func _sweet() -> float:
	return float(_work.sweet_share) * MinigameSettings.sweet_factor(_mode)


## Where a share of the reading sits along the meter. A small window gives the hardening band more of
## the meter, so it can be seen: the reading and the time spent in the band are the same everywhere.
func _on_meter(share: float) -> float:
	if not PhoneZoom.is_small() or not _stage in [Stage.HEAT, Stage.QUENCH]:
		return share
	var low := float(_book.harden.full_from_c) / _maximum()
	var high := float(_book.harden.full_to_c) / _maximum()
	if share < low:
		return share / low * SMALL_BAND.x
	if share > high:
		return remap(share, high, 1.0, SMALL_BAND.y, 1.0)
	return remap(share, low, high, SMALL_BAND.x, SMALL_BAND.y)


func _draw_meter() -> void:
	var span := _meter.size.x - 32.0
	var low := float(_book.harden.full_from_c) / _maximum()
	var high := float(_book.harden.full_to_c) / _maximum()
	var at := float(roundi(_degrees)) / _maximum()
	if _stage == Stage.HAMMER and not _auto:
		low = (1.0 - _sweet()) / 2.0
		high = 1.0 - low
		at = pingpong(_travel, 1.0)
	elif _stage == Stage.TEMPER:
		low = float(_middle()) / _maximum()
		high = low
	_meter.draw_style_box(_track, Rect2(5, 14, span + 22, 26))
	for i: int in 21:
		var x := 16.0 + span * _on_meter(i / 20.0)
		_meter.draw_line(Vector2(x, 19), Vector2(x, 33 if i % 5 == 0 else 25), CuteLook.CREAM, 2)
	var from := _on_meter(low)
	_meter.draw_rect(Rect2(14 + span * from, 13, (_on_meter(high) - from) * span + 4, 28), ScopeTheme.TEAL)
	var center := Vector2(16 + _on_meter(at) * span, 26)
	_meter.draw_line(center + Vector2.UP * 21, center + Vector2.DOWN * 21, INK, 9)
	_meter.draw_line(center + Vector2.UP * 20, center + Vector2.DOWN * 20, HONEY, 5)
	Art.star(_meter, center + Vector2.UP * 16, 10, ScopeTheme.GOLD)


func _guide() -> String:
	var spec: Dictionary = _book.kinds[_kind]
	if _rack:
		if _confirm:
			return "Melt down this %s for scrap? You can't get the tool back." % spec.name
		if _giving:
			return "Choose a player in the dome to give your %s to." % spec.name
		var words := "You need %s to rework this %s." % [_materials(_book.reforge_inputs), spec.name]
		if _friends.is_empty():
			words += " You can give it to another player in the dome."
		return words
	match _stage:
		Stage.HEAT:
			return "Heat the steel for your %s until the thermometer reads %d to %d °C." % [spec.name, _book.harden.full_from_c, _book.harden.full_to_c]
		Stage.HAMMER:
			if _auto:
				return "Press once to hammer the %s into shape." % spec.name
			var words := "Strike when the star is in the green band.\nYou've made %d of %d strikes." % [_swings, _work.strikes]
			if _swings > 0:
				words += " Your shape score so far is %d." % _shape()
			return words
		Stage.QUENCH:
			return "Your hammering scored %d out of %d for shape. Quench the steel at %d to %d °C." % [_shape(), _book.shape_max, _book.harden.full_from_c, _book.harden.full_to_c]
		Stage.TEMPER:
			return "Aim for %s to %s HRC for a %s. For fully hardened steel, aim for %d °C to reach the middle of that range." % [
				SP811.number(spec.band_hrc[0], 1), SP811.number(spec.band_hrc[1], 1), spec.name, _middle()]
	return ""


func _update() -> void:
	if _setting_gem():
		_setting.update()
		return
	_friends = GameState.plate_friends(GameState.local_player_id)
	var working := not _check and not _rack
	var why := _problem(_kind, _tool != 0)
	var ready := why == "" or _stage != Stage.HEAT
	_steps.visible = working
	for i: int in _pills.size():
		var now := i == _stage
		_pills[i].add_theme_stylebox_override(&"normal", ScopeTheme.box(HONEY if now else MINT if i < _stage else _card_color,
			ScopeTheme.GOLD if now else ScopeTheme.CARD_OK if i < _stage else NotebookPaper.PAPER_EDGE, 4 if now else 2, 16, 5))
	_reading.visible = working
	_meter.visible = working
	_bellows.visible = working and not _auto and ready and not _taken
	_action.visible = not _check and not _giving and (ready or _confirm)
	_keep.visible = not _check and (_confirm or _giving)
	_restart.visible = working and (_stage != Stage.HEAT or _tool != 0)
	_scrap.visible = not _check and _rack and not _confirm and not _giving
	_give.visible = _scrap.visible and not _friends.is_empty()
	_action.text = ["Start hammering", "Strike", "Quench", "Take it out"][_stage]
	if _auto and _stage == Stage.HAMMER:
		_action.text = "Hammer the tool"
	if _rack:
		_action.text = "Yes, scrap it" if _confirm else "Rework this tool"
	elif _taken:
		_action.text = "Try again"
	_cal_day = GameState.get_sensor(Smithing.ID).last_cal_day
	_check_words = _check_text() if _check else ""
	_card.text = PlayerText.glue(_check_words if _check else _guide())
	var advice := "Hold the bellows to warm the steel. Let go to cool it."
	if _auto:
		advice = "With mini-games off, the forge sets the heat and times the strikes for you."
	if _rack:
		advice = "Choose a tool to rework, give away or scrap." if not _giving and not _confirm else ""
	if not ready and not _confirm and not _giving:
		advice = why
	if _taken:
		advice = "Your readings are saved here. Try again to finish the tool."
	if _check:
		advice = "You can calibrate the thermometer at the calibration bench."
	_message.text = PlayerText.glue(_said if _said != "" else advice)
	_calibrated.text = PlayerText.glue(Refractometer.calibrated_text(GameState, Smithing.ID, "forge thermometer") if _check else FREE)
	_calibrated.visible = not _rack or _check
	_show_heat()
	if get_viewport().gui_get_focus_owner() == null:
		_fallback().grab_focus()


func _show_heat() -> void:
	if _check:
		var away := GameState.at_oirm.has(Smithing.STANDARD_ID)
		_view.show_reading(0 if away else roundi(_check_reading), int(_book.harden_reading_max), false)
		return
	_reading.text = PlayerText.glue("%s °C" % SP811.integer(roundi(_degrees)))
	_view.show_reading(roundi(_degrees), _maximum(), not _rack)
	_meter.queue_redraw()


func _process(delta: float) -> void:
	if _closing or _busy:
		return
	if not _here() or not GameState.is_in_service(Smithing.ID):
		close()
		return
	if _setting_gem():
		return
	if _check:
		if _check_text() != _check_words or _cal_day != GameState.get_sensor(Smithing.ID).last_cal_day:
			_update()
		return
	if _rack:
		if GameState.plate_friends(GameState.local_player_id) != _friends:
			_refresh()
		return
	if _auto or _taken:
		return
	var pumping := _holding == _bellows
	_view.pump(delta, pumping)
	if _stage == Stage.HAMMER:
		_travel += delta * MinigameSettings.speed_factor(_mode) / float(_work.crossing_s)
	var rate: float = _work.temper_per_s if _stage == Stage.TEMPER else _work.heat_per_s
	var change := rate if pumping else -float(_work.cool_per_s)
	var previous := roundi(_degrees)
	_degrees = clampf(_degrees + change * delta * MinigameSettings.speed_factor(_mode), _work.start_c, _maximum())
	if previous != roundi(_degrees):
		_show_heat()
	elif _stage == Stage.HAMMER:
		_meter.queue_redraw()


func _advance() -> void:
	if _busy or _closing or _check or not _action.visible:
		return
	# A strike leaves the bellows alone, so one finger can pump while another swings.
	if _confirm or _rack or _stage != Stage.HAMMER:
		_let_go()
	if _confirm:
		await _send_tool(&"scrap_tool", [_tool])
		return
	if _rack:
		_rack = false
		_new_work()
	else:
		match _stage:
			Stage.HEAT:
				_stage = Stage.HAMMER
			Stage.HAMMER:
				_strike()
			Stage.QUENCH:
				_harden_at = roundi(_degrees)
				_degrees = _middle() if _auto else float(_work.start_c)
				_stage = Stage.TEMPER
				_view.burst(true)
			Stage.TEMPER:
				_taken = true
				var args := [_kind if _tool == 0 else _tool, _harden_at, roundi(_degrees), _shape()]
				await _send_tool(&"forge_tool" if _tool == 0 else &"reforge_tool", args)
				return
	_changed()
	# A held button lets go when it loses the focus.
	if _holding == null:
		_fallback().grab_focus()


func _strike() -> void:
	if _auto:
		_swings = int(_work.strikes)
		_score = _swings * MiningBar.OFF_SCORE / 1000.0
	else:
		var distance := absf(pingpong(_travel, 1.0) - 0.5)
		_score += 1.0 - clampf(inverse_lerp(_sweet() / 2.0, 0.5, distance), 0.0, 1.0)
		_swings += 1
		_travel = 0.0
		_degrees = maxf(_work.start_c, _degrees - float(_work.strike_cooling))
	_view.burst(false)
	if _swings >= _work.strikes:
		_let_go()
		_stage = Stage.QUENCH


func _ask_scrap() -> void:
	if _busy or _closing or not _scrap.visible:
		return
	_confirm = true
	_changed()
	_keep.grab_focus()


func _keep_tool() -> void:
	if _busy or _closing:
		return
	_confirm = false
	_giving = false
	_refresh()
	_fallback().grab_focus()


func _choose_friend() -> void:
	if _busy or _closing:
		return
	_giving = true
	_refresh()
	(_stones[0] if not _stones.is_empty() else _keep).grab_focus()


func _hand_over(who: String) -> void:
	if not _busy and not _closing and _giving:
		await _send_tool(&"give_tool", [_tool, who])


func _send_tool(command: StringName, args: Array) -> void:
	var answer: Variant = await _ask(command, args)
	if answer == null:
		return
	var worked := Smithing.worked(answer)
	if worked:
		_tool = 0
		_rack = false
		_confirm = false
		_giving = false
		_new_work()
	_tell(answer)
	if worked:
		_fallback().grab_focus()


func _fallback() -> Control:
	if _setting_gem():
		# The tools come first in the list, so this is the chosen tool, or the chosen stone without one.
		for button: Button in _stones:
			if button.button_pressed:
				return button
		return _tabs[2]
	if _check:
		return _tabs[1]
	if _confirm or _giving:
		return _keep
	if _bellows.visible and _stage in [Stage.HEAT, Stage.TEMPER]:
		return _bellows
	if _action.visible:
		return _action
	for button: Button in _stones:
		if button.button_pressed:
			return button
	return _tabs[0]


func _stops() -> Array[Control]:
	var out: Array[Control] = []
	out.append_array(_stones)
	if _setting_gem():
		out.append_array([_setting.mount, _setting.carry])
	out.append_array([_bellows, _action, _keep, _restart, _give, _scrap])
	out.append_array(_tabs)
	out.append(_close)
	return out.filter(func(stop: Control) -> bool: return stop.is_visible_in_tree())
