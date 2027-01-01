class_name GemCuttingUI
extends GemScreen
## The gem wheel's screen: rub a stone clean, cut it on the wheel, then polish it. Cleaning needs no wheel.
## The second page lays the gauge on the angle block, so a player can see how far off the gauge is.
## The host does the work. This screen only knows the gem's given name and what the gauge reads.

enum Stage { NONE, CLEAN, WAIT, SHAPE, POLISH, DONE }

const GROUP: StringName = &"gem_cutting_screen"
const View := GemWheelView.Scene
const PILLS: Array[String] = ["Clean", "Cut", "Polish"]
const RUB_CLEAN: String = "Rub the dirt off with the brush, or hold the button to scrub."
const CLEAN_NOW: String = "The stone is clean. You can sell it now, or cut it to raise its price."
const PICK_STYLE: String = "Choose a large cut or a bright cut."
const SET_ANGLE: String = "Set the angle on the gauge, then cut the stone."
const SET_DOME: String = "Move the stone over the middle of the wheel, then cut it."
const CUTTING: String = "The wheel is cutting the stone."
const HOLD_DOME: String = "The wheel pulls the stone sideways. Keep it over the middle."
const RUB_SHINE: String = "Rub the stone with the cloth, or hold the button to polish it."
const SHINES: String = "The stone is fully polished. Press \"Finish the cut\"."
const NO_SHINE: String = "Polish the stone before you finish the cut."
const CHECK_INTRO: String = "The angle block is certified at %s degrees. Lay the gauge's arm flat on it. A good gauge reads the same number."
const CHECK_HELP: String = "Change the angle until there is no gap between the arm and the block."
const AWAY: String = "The angle block is away for calibration until day %s. You can check the gauge with it again when it comes back."

var _style: String = ""
## The angle or the distance from the middle that the stone was cut at. -1 before the cut.
var _setting: int = -1
var _shine: float = 0.0
## Cutting a stone that is already cut.
var _again: bool = false
## Seconds on the wheel so far. -1 when the stone is not on it.
var _ground: float = -1.0
var _off_sum: float = 0.0
var _sway: float = 0.0
## The name the cut was started with. The cut starts over when the name changes.
var _cut_as: String = ""
var _placed: String = ""
var _soiled: String = ""
## The row a finished job was asked for, until the new row arrives from the host.
var _sent: String = ""
var _sent_stage: Stage = Stage.NONE
var _shown_problem: String = ""
var _shown_flat: int = 0
var _last_cal_day: int = -1
var _view := GemWheelView.new()
var _pills: Array[Label] = []
var _pill_row := HBoxContainer.new()
var _card: Label
var _large: Button
var _bright: Button
var _angle: Label
var _dial := HBoxContainer.new()
var _reading: Label
var _down: Button
var _up: Button
var _work: Button
var _cut: Button
var _finish: Button
var _recut: Button
var _back: Button


static func open_for(from: Node) -> bool:
	return open_page(from, GROUP, func() -> bool: return true, func() -> Node: return GemCuttingUI.new())


func _ready() -> void:
	_chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build(GROUP, _title_words(), [["stones", "Work on a stone"], ["check", "Check the gauge"]], 290, 320)


func _build_middle(body: Control) -> void:
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override(&"separation", 6)
	body.add_child(middle)
	middle.add_child(_view)
	_view.moved.connect(_changed)
	_view.rubbed.connect(_rubbed)
	_dial.add_theme_constant_override(&"separation", 10)
	middle.add_child(_dial)
	_down = _run_button(_dial, "down", "Lower", -1)
	_reading = _text(_dial, "", ScopeTheme.CARD_OK, 32)
	_reading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reading.size_flags_vertical = Control.SIZE_FILL
	_reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_up = _run_button(_dial, "up", "Higher", 1)
	for key: Button in [_down, _up]:
		key.custom_minimum_size.x = 130
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", 10)
	middle.add_child(actions)
	_work = _hold_button(actions, "work", "Hold to scrub", _work_once)
	_cut = _button(actions, "cut", "Cut the stone", _grind)
	_finish = _button(actions, "finish", "Finish the cut", _finish_cut)
	_recut = _button(actions, "recut", "Cut it again", _cut_again)
	_back = _button(actions, "back", "Start over", _start_over)
	for key: Button in [_work, _cut, _finish, _recut, _back]:
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pill_row.add_theme_constant_override(&"separation", 6)
	_chart.add_child(_pill_row)
	for i: int in PILLS.size():
		var pill := _text(_pill_row, "%d. %s" % [i + 1, PILLS[i]], INK, 21)
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_pills.append(pill)
	_card = _note(_chart, "")
	_large = _button(_chart, "style:large", "", _pick_style.bind("large"))
	_bright = _button(_chart, "style:bright", "", _pick_style.bind("bright"))
	for key: Button in [_large, _bright]:
		key.toggle_mode = true
		key.custom_minimum_size.y = 104
		key.add_theme_font_size_override(&"font_size", BODY)
		Art.paint(key, _card_color)
	_angle = _text(_chart, "", INK, 24)
	_chart.move_child(_card, -1)
	var face := ScopeTheme.box(HONEY.lerp(Color.WHITE, 0.4), ScopeTheme.GOLD, 2, 14, 10)
	face.content_margin_left = 72
	_angle.add_theme_stylebox_override(&"normal", face)
	_angle.draw.connect(func() -> void:
		if _name() != "":
			Art.jewel(_angle, _name()))


## Back to the start with this stone, or to a gauge that is not on the block yet.
func _reset() -> void:
	super()
	_style = ""
	_again = false
	_placed = ""
	_soiled = ""
	_sent = ""
	_off_the_wheel()


func _off_the_wheel() -> void:
	_let_go()
	_setting = -1
	_shine = 0.0
	_ground = -1.0
	_view.grinding = false
	_view.progress = 0.0


func _show_check() -> void:
	_note(_list, CHECK_INTRO % _degrees(int(GemCutting.numbers().block_tenths)))


func _dress_stone(button: Button, row: Dictionary, selected: bool) -> void:
	super(button, row, selected)
	button.text = PlayerText.glue(_stone_words(row, GemCutting.state_words(row)))


static func _degrees(tenths: int) -> String:
	return SP811.number(tenths / 10.0, 1)


func _name() -> String:
	return str(_row().get("named", ""))


func _domed() -> bool:
	return _name() != "" and GemCutting.domed(_name())


## Why there is no cutting or checking now, or "".
func _problem() -> String:
	var problem: String = GemCutting.use_problem(GameState, GameState.local_player_id)
	if problem == "" and _check and GameState.at_oirm.has(GemCutting.BLOCK_ID):
		return AWAY % SP811.integer(int(GameState.at_oirm[GemCutting.BLOCK_ID]))
	return problem


## What the gauge reads while its arm lies flat on the block, in tenths of a degree.
func _flat() -> int:
	return int(GemCutting.numbers().block_tenths) + roundi(GameState.get_sensor(GemCutting.ID).observed_error * 10.0)


func _stage() -> Stage:
	var row: Dictionary = _row()
	if _check or row.is_empty():
		return Stage.NONE
	if _sent == Gems.stamp(row):
		return _sent_stage
	if not row.has("clean"):
		return Stage.CLEAN
	if row.has("cut_tenths") and not _again:
		return Stage.DONE
	if _problem() != "" or _name() == "":
		return Stage.WAIT
	return Stage.SHAPE if _setting < 0 else Stage.POLISH


# --- What it shows ----------------------------------------------------------------

static func _title_words() -> String:
	return "Gem wheel" if GameState.is_in_service(GemCutting.ID) else "Gem washing"


func _update() -> void:
	_title.text = _title_words()  # A friend may buy the block while this is open.
	if (_ground >= 0.0 or _setting >= 0) and _name() != _cut_as:
		_off_the_wheel()
	if _row().is_empty() or _sent != Gems.stamp(_row()):
		_sent = ""
	var problem: String = _problem()
	var stage: Stage = _stage()
	var row: Dictionary = _row()
	var grinding: bool = _ground >= 0.0 and stage == Stage.SHAPE
	var shaping: bool = stage == Stage.SHAPE
	_shown_problem = problem
	_shown_flat = _flat()
	_last_cal_day = GameState.get_sensor(GemCutting.ID).last_cal_day
	_tabs[1].visible = GameState.is_in_service(GemCutting.ID)
	_draw_view(stage, row, grinding)
	var dial: bool = (_check and problem == "") or (shaping and (not grinding or _domed()))
	_dial.visible = dial
	_down.text = "Left" if shaping and _domed() else "Lower"
	_up.text = "Right" if shaping and _domed() else "Higher"
	_reading.text = "%d off center" % absi(_view.reading) if shaping and _domed() else "%s degrees" % _degrees(_view.reading)
	_work.visible = stage in [Stage.CLEAN, Stage.POLISH]
	_work.text = "Hold to scrub" if stage == Stage.CLEAN else "Hold to polish"
	_cut.visible = shaping and not grinding
	_finish.visible = stage == Stage.POLISH
	_recut.visible = stage == Stage.DONE and row.has("cut_tenths") and _sent == "" and _next_weight("bright", row) >= int(GemCutting.numbers().recut_floor)
	_back.visible = not grinding and (stage == Stage.POLISH or (_again and stage in [Stage.SHAPE, Stage.WAIT]))
	_back.text = "Start over" if stage == Stage.POLISH else "Keep it as it is"
	_draw_cards(stage, row, problem)
	_calibrated.text = PlayerText.glue(Refractometer.calibrated_text(GameState, GemCutting.ID, "angle gauge")) if GameState.is_in_service(GemCutting.ID) else ""
	# The two rows of buttons need the room, so the card says it while a stone is being cut.
	_calibrated.visible = not shaping
	var words: String = _said if _said != "" else problem if _check else _advice(stage, grinding, problem)
	if _busy:
		words = WAITING if FarmCommands.guest else ""
	_message.text = PlayerText.glue(words)
	if _close != null and get_viewport().gui_get_focus_owner() == null:
		_fallback().grab_focus()


func _draw_view(stage: Stage, row: Dictionary, grinding: bool) -> void:
	var book: Dictionary = GemCutting.numbers()
	var scene: View = View.CHECK if _check and _shown_problem == "" else View.NONE
	match stage:
		Stage.CLEAN:
			scene = View.WASH
		Stage.WAIT:
			scene = View.DONE if _again else View.READY
		Stage.SHAPE:
			scene = View.DOME if _domed() else View.GAUGE
		Stage.POLISH:
			scene = View.POLISH
		Stage.DONE:
			scene = View.DONE if _name() != "" else View.READY
	var place: String = "check" if _check else _name()
	if scene in [View.CHECK, View.GAUGE, View.DOME] and _placed != place:
		_placed = place
		_view.reading = int(book.dome_start if scene == View.DOME else book.gauge_start)
	_view.waiting = _busy
	_view.grinding = grinding
	_view.again = _again
	_view.gap = (_view.reading - _shown_flat) / 10.0
	if stage == Stage.POLISH:
		_view.progress = _shine / float(book.polish_max)
	elif stage == Stage.SHAPE and not grinding:
		_view.progress = 0.0  # Washing it left the bar full.
	_view.show_scene(scene, Gems.picture_of(row) if not row.is_empty() and not _check else null, _name())
	if stage == Stage.POLISH:
		_view.jewel.shine = _view.progress
	elif scene == View.DONE:
		# A duller cut also looks duller.
		_view.jewel.shine = lerpf(0.55, 1.0, float(row.get("cut_grade", 100)) / 100.0)
	if stage == Stage.CLEAN and _soiled != _seen:
		_soiled = _seen
		_view.soil(int(row.day))
	if stage == Stage.CLEAN:
		_view.progress = _view.clean_part() / float(book.clean_share)


func _draw_cards(stage: Stage, row: Dictionary, problem: String) -> void:
	var at: int = {Stage.CLEAN: 0, Stage.WAIT: 1, Stage.SHAPE: 1, Stage.POLISH: 2, Stage.DONE: 3}.get(stage, -1)
	_pill_row.visible = at >= 0
	for i: int in _pills.size():
		var now: bool = i == at
		_pills[i].add_theme_stylebox_override(&"normal", ScopeTheme.box(HONEY if now else MINT if i < at else _card_color,
				ScopeTheme.GOLD if now else ScopeTheme.CARD_OK if i < at else NotebookPaper.PAPER_EDGE, 4 if now else 2, 16, 4))
	_large.visible = stage == Stage.SHAPE and _ground < 0.0
	_bright.visible = _large.visible
	_large.set_pressed_no_signal(_style == "large")
	_bright.set_pressed_no_signal(_style == "bright")
	_angle.visible = stage == Stage.SHAPE and not _domed()
	if stage == Stage.SHAPE:
		_large.text = PlayerText.glue("Large cut\n%s\n%s" % ["Doesn't shine as much." if _again else "Keeps more weight.", _left("large", row)])
		_bright.text = PlayerText.glue("Bright cut\nCan shine more.\n%s" % _left("bright", row))
		_angle.text = PlayerText.glue("%s cuts best at %s degrees." % [Gems.data().gems[_name()].name, _degrees(GemCutting.setting_for(_name()))])
	var words: String = ""
	match stage:
		Stage.NONE:
			if _check and problem == "":
				words = _check_words() if _view.reading == _shown_flat else CHECK_HELP
		Stage.CLEAN:
			words = "A clean stone sells for %d %% more, and it has to be clean before you can cut it." % int(Gems.data().clean_bonus_pct)
		Stage.WAIT:
			words = CLEAN_NOW if not _again else ""
		Stage.SHAPE:
			if not _domed():
				words = Refractometer.calibrated_text(GameState, GemCutting.ID, "angle gauge")
		Stage.POLISH:
			words = "Shine: %d of %d\nA stone with more shine gets a better grade." % [roundi(_shine), int(GemCutting.numbers().polish_max)]
		Stage.DONE:
			if row.has("cut_tenths"):
				words = "%s\nWeight: %s carats\nCut: %s (%d)" % [Gems.label(row), SP811.number(Gems.tenths(row) / 10.0, 1), GemCutting.word(int(row.cut_grade)), row.cut_grade]
				words += "\n\n" + ("Cutting it again takes off about %d %% of its weight, and never less than %s carat." % [int(GemCutting.numbers().recut_off_pct), SP811.number(GemCutting.numbers().min_tenth / 10.0, 1)] if _recut.visible else "" if _sent != "" else GemCutting.too_small())
	_card.text = PlayerText.glue(words)
	_card.visible = words != ""


func _next_weight(style: String, row: Dictionary) -> int:
	return GemCutting.kept(Gems.tenths(row), style, true)


## The weight a cut would leave. For a stone nobody has weighed it starts from the rounded weight
## on its card, so it never gives the exact weight away.
func _left(style: String, row: Dictionary) -> String:
	var known: bool = Gems.weighed(row) or row.has("cut_tenths")
	var now: int = Gems.tenths(row) if known else maxi(1, roundi(Gems.tenths(row) / 10.0)) * 10
	return "%s carats will be left." % (("" if known else "About ") + SP811.number(GemCutting.kept(now, style, row.has("cut_tenths")) / 10.0, 1))


func _advice(stage: Stage, grinding: bool, problem: String) -> String:
	match stage:
		Stage.CLEAN:
			return RUB_CLEAN
		Stage.WAIT:
			return problem if problem != "" else GemCutting.UNNAMED
		Stage.SHAPE:
			if grinding:
				return HOLD_DOME if _domed() and not GameSettings.reduced_effects() else CUTTING
			return PICK_STYLE if _style == "" else SET_DOME if _domed() else SET_ANGLE
		Stage.POLISH:
			return SHINES if _shine >= float(GemCutting.numbers().polish_max) else RUB_SHINE
	return ""


func _check_words() -> String:
	var off: int = _view.reading - int(GemCutting.numbers().block_tenths)
	var words: String = "The arm is flat on the block and the gauge reads %s degrees. " % _degrees(_view.reading)
	if off == 0:
		return words + "That is exactly right."
	words += "That is %s degrees too %s. " % [_degrees(absi(off)), "high" if off > 0 else "low"]
	var most: int = roundi(GameState.get_sensor(GemCutting.ID).mpe * 10.0)
	if absi(off) <= most:
		return words + "The gauge is allowed to be off by up to %s degrees, so you can use it." % _degrees(most)
	return words + "The gauge is only allowed to be off by %s degrees. Calibrate it at the calibration bench." % _degrees(most)


# --- The work ---------------------------------------------------------------------

func _rubbed(length: float) -> void:
	if _stage() == Stage.POLISH:
		_shine_up(length * float(GemCutting.numbers().polish_per_px))
	else:
		_washed()


## One press of the button that is held. It also does a little work by itself.
func _work_once() -> void:
	var book: Dictionary = GemCutting.numbers()
	if _stage() == Stage.POLISH:
		_shine_up(float(book.polish_per_press))
	elif _stage() == Stage.CLEAN:
		_view.sweep(float(book.scrub_px_per_press))
		_washed()


func _shine_up(by: float) -> void:
	if _busy or _closing:
		return
	_shine = minf(_shine + by, float(GemCutting.numbers().polish_max))
	_changed()


func _washed() -> void:
	if _busy or _closing or _stage() != Stage.CLEAN:
		return
	_changed()
	if _view.clean_part() < float(GemCutting.numbers().clean_share):
		return
	var card: String = Gems.stamp(_row())
	var answer: Variant = await _ask(&"clean_gem", [_index, card])
	if answer == null:
		return
	if GemCutting.worked(answer):
		_done(card, Stage.WAIT)
	_tell(answer)


## The job worked. A guest's copy of the stone changes a moment later.
func _done(card: String, stage: Stage) -> void:
	_sent = card
	_sent_stage = stage
	if not GameSettings.reduced_effects():
		_view.sparkle()


func _pick_style(style: String) -> void:
	if _busy or _closing:
		return
	_style = style
	_changed()


func _grind() -> void:
	if _busy or _closing or _stage() != Stage.SHAPE or _ground >= 0.0:
		return
	if _style == "":
		_said = PICK_STYLE
		_update()
		_large.grab_focus()
		return
	_cut_as = _name()
	_ground = 0.0
	_off_sum = 0.0
	_sway = 0.0
	_let_go()
	_changed()
	_view.grab_focus()


## Turns the wheel. A flat stone keeps the angle it was set to. A domed one is held by the player.
func _turn_wheel(delta: float) -> void:
	var book: Dictionary = GemCutting.numbers()
	var dome: bool = _domed()
	var whole: float = float(book.dome_seconds if dome else book.facet_seconds)
	delta = minf(delta, whole - _ground)
	_ground += delta
	if dome:
		if not GameSettings.reduced_effects():
			_sway += delta * float(book.dome_sway) * (sin(_ground * 2.1) + 0.6 * sin(_ground * 4.7 + 1.0))
			var step: int = int(_sway)
			_sway -= step
			_view.set_reading(_view.reading + step)
		_off_sum += absf(_view.reading) * delta
	_view.progress = _ground / whole
	if _ground >= whole:
		_setting = roundi(_off_sum / whole) if dome else _view.reading
		_ground = -1.0
		_view.progress = 0.0
	_update()


func _finish_cut() -> void:
	if _busy or _closing or _stage() != Stage.POLISH:
		return
	if roundi(_shine) <= 0:
		_said = NO_SHINE
		_update()
		return
	var card: String = Gems.stamp(_row())
	var answer: Variant = await _ask(&"cut_gem", [_index, card, _style, _setting, roundi(_shine)])
	if answer == null:
		return
	if GemCutting.worked(answer):
		_reset()
		_done(card, Stage.DONE)
	_tell(answer)


func _cut_again() -> void:
	if not _busy and not _closing:
		_reset()
		_again = true
		_changed()


## Puts the stone back to before the cut. Nothing was sent to the host yet.
func _start_over() -> void:
	if _busy or _closing:
		return
	if _stage() == Stage.POLISH:
		_off_the_wheel()
	else:
		_reset()
	_changed()


# --- Keys and pad -----------------------------------------------------------------

func _step(by: int) -> void:
	if not _busy and not _closing and _dial.visible:
		_view.set_reading(_view.reading + by)


func _process(delta: float) -> void:
	if _closing:
		return
	if not _here():
		close()
		return
	if _busy:
		return
	if _check and not GameState.is_in_service(GemCutting.ID):
		_turn(false)
	# The gauge drifts, and a guest hears of a calibration or a sale from the host.
	if _problem() != _shown_problem or _flat() != _shown_flat or GameState.get_sensor(GemCutting.ID).last_cal_day != _last_cal_day:
		_update()
	_run(delta)
	if _ground >= 0.0 and _stage() == Stage.SHAPE:
		_turn_wheel(delta)
	if _holding != null:
		if _stage() == Stage.POLISH:
			_shine_up(delta * float(GemCutting.numbers().polish_per_s))
		elif _stage() == Stage.CLEAN:
			_view.sweep(delta * float(GemCutting.numbers().scrub_px_per_s))
			_washed()


func _knob() -> Control:
	return _view


func _accept(focused: Control) -> void:
	if focused == _view and not _check and _ground < 0.0:
		_cut.grab_focus()


func _fallback() -> Control:
	match _stage():
		Stage.CLEAN, Stage.POLISH:
			return _work
		Stage.SHAPE:
			return _view if _style != "" else _large
	return _stones[_index] if _index >= 0 and _index < _stones.size() else _tabs[0]


func _stops() -> Array[Control]:
	var out: Array[Control] = []
	out.append_array(_stones)
	if _dial.visible:
		out.append(_view)
	out.append_array([_down, _up, _work, _cut, _finish, _recut, _back, _large, _bright])
	out.append_array(_tabs)
	out.append(_close)
	return out.filter(func(stop: Control) -> bool: return stop.is_visible_in_tree())
