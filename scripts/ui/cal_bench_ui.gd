class_name CalBenchUI
extends Control
## Centered bench-calibration overlay (Week 2 board, milestone 3).
## Opening (or switching instrument) freezes the As-Found error. ZERO /
## CALIBRATE asks for calibrate_at_bench(): the unit is compared with
## its standard, the As-Found is judged pass / indeterminate / fail against
## the acceptance limit and MPE, and the bench time passes on the clock.
## Standards are listed too (milestone 2): they can be sent to OIRM (drop pod, or
## courier on other days), and calibrated here if the colony has the standard
## that calibrates them. Each instrument shows its traceability chain under the standard line.
## Accepted customer jobs are listed too ("job:" ids): CALIBRATE FOR CUSTOMER
## runs GameState.complete_job() against the best standard for the job.
## At a key moment (MinigameScore.is_due) ZERO / CALIBRATE opens the bench game
## first: Set the Zero, or Hold the Reading for a unit whose standard settles
## (MinigameScore.game_for). Its score goes with the command. The CAREFUL switch and the game's
## difficulty are this player's own (MinigameSettings).

signal closed

const CALIBRATE_TEXT: String = "ZERO / CALIBRATE"
const JOB_PREFIX: String = "job:"

const BIG_VALUE_SIZE: int = 52
## Long units use the next smaller step of the pixel font.
const LONG_VALUE_CHARS: int = 14
const LONG_VALUE_SIZE: int = 32
## A screen lower than this has a larger text size (GameSettings.TEXT_SIZES), and the panel closes up.
const ROOMY_PX: float = 1000.0

var _pushed: Dictionary[int, int] = {}
var _ids: Array[String] = []
## Set by the Loom for the visit it starts: the instruments only, no accepted-job rows
## (jobs are worked at the bench itself).
var instruments_only: bool = false
var _current_id: String = ""
## The shown result is from this session's calibration.
var _calibrated: bool = false
var _waiting_for_overhaul: bool = false
var _showing_reveal: bool = false
## That result's text and colour, and the budget it was done with.
var _finished_summary: String = ""
## What _select last wrote to the short line; only that text may be re-read when the day or the books change.
var _row_summary_shown: String = ""
var _row_problem: String = ""
const BRUSHED_SUMMARY: String = "Web brushed off. Nothing was adjusted."
var _finished_text: String = ""
var _finished_color: Color
var _finished_budget: Dictionary = {}
## Counts openings, closings and picks: an answer asked for in an earlier one
## is not shown.
var _visit: int = 0
## False while a game or the Long Recal's page is up: then no redraw may give a bench button focus back.
var _bench_on: bool = true
## Whether the Compliance Zone sign hung when the shown row was drawn.
var _zone_up: bool = false
## Whether the selected instrument had a reference when shown.
var _has_reference: bool = false
## _away_text() as shown.
var _away: String = ""
## _risk_text() as shown.
var _risk: String = ""
var _robot_papers: Dictionary = {}
var _papers_at: int = -1
## Budget and acceptance limit of the selected instrument against its standard.
var _budget: Dictionary = {}
var _limit: float = 0.0
## Standards only: sends the selected one to OIRM.
@onready var _send_button := Button.new()
## The same trip with Chet (ChetErrands), while he is a courier.
@onready var _chet_button := Button.new()
## Sends a held ice core sample from the cold box on the OIRM pod.
@onready var _send_core_button := Button.new()
var _core_quote: Array = []
## Requests the OIRM two-morning master audit (lab 52, Trusted, 3 clean audits in a row).
@onready var _master_audit_button := Button.new()
@onready var _larder_crate_button := Button.new()
var _larder_busy: bool = false
## Opens the Long Recal over the bench, while there is one to take on or under way.
@onready var _recal_button := Button.new()
@onready var _recal := LongRecalUI.new()

## After the U and TUR of a record a Hold the Reading score made smaller.
const STEADY_HOLD_NOTE: String = "U and TUR with your steady hold"
const STEADY_HOLD_MARGINAL: String = "%s; without it TUR %s:1, marginal, under %s:1"

@onready var _instrument_option: OptionButton = %InstrumentOption
@onready var _found_value: Label = %FoundValue
@onready var _found_band: Label = %FoundBand
@onready var _found_meter: BandMeter = %FoundMeter
@onready var _left_value: Label = %LeftValue
@onready var _left_band: Label = %LeftBand
@onready var _left_meter: BandMeter = %LeftMeter
@onready var _mpe_label: Label = %MpeLabel
@onready var _standard_label: Label = %StandardLabel
@onready var _overhaul: Button = %Overhaul
@onready var _pay: Button = %Pay
@onready var _unit_grade: Label = %UnitGrade
@onready var _grade_line: Label = %GradeLine
@onready var _details_button: Button = %DetailsButton
@onready var _detail_hint: Label = %DetailHint
@onready var _summary: Label = %Summary
@onready var _warning: Label = %Warning
@onready var _details: ScrollContainer = %Details
@onready var _result_label: Label = %ResultLabel
@onready var _calibrate_button: Button = %CalibrateButton
@onready var _close_button: Button = %CloseButton
@onready var _careful_check: CheckButton = %CarefulCheck
var _ask_quick_check: CheckButton
@onready var _game_option: OptionButton = %GameOption
var _glyphs: Array[Label] = []
var _open_tween: Tween
@onready var _found_col: PanelContainer = %FoundCol
@onready var _left_col: PanelContainer = %LeftCol
@onready var _result_plate: PanelContainer = %ResultPlate
@onready var _chain_row: HFlowContainer = %ChainRow
@onready var _seal: Control = %Seal
@onready var _zero_game: SetTheZero = %ZeroGame
@onready var _hold_game: HoldTheReading = %HoldGame
@onready var _fixed_game: FixedPoints = %FixedGame
@onready var _pump_game: PumpToPoints = %PumpGame
## Today's bench game for the instrument shown, by name.
var _game_name_label: Label
## The day the label was set for, and the game the last play was.
var _game_name_day: int = -1
var _played_game: String = MinigameScore.SET_THE_ZERO
## The co-op helper decided when the real bench round started, or "".
var _round_helper: String = ""
## Glitch Pack B: rain and webs on this bench.
@onready var _glitch_layer := BenchGlitchLayer.new()
@onready var _quiet := QuietNeedle.new()
var _last_move: String = "new"
## The move each round was dealt, by its motion seed and game: leaving before the
## first press and coming back finds the same round.
var _dealt: Dictionary = {}
## CLOSE takes no press this soon after a round opens: the second half of a double
## click on CALIBRATE must not leave it.
const CLOSE_ARM_MS: int = 400
const VERDICT_PX: float = 40.0
## A verdict's color on the display, to its ink, its paper and its picture.
const VERDICTS: Dictionary[Color, Array] = {
	ScopeTheme.TEAL: [PaperTheme.GOOD, PaperTheme.GREEN, &"tick"],
	ScopeTheme.AMBER: [PaperTheme.WARN, PaperTheme.HONEY, &"care"],
	ScopeTheme.RED: [PaperTheme.BAD, PaperTheme.PEACH, &"cross"],
	ScopeTheme.GOLD: [PaperTheme.WARN, PaperTheme.HONEY, &"star"],
}
var _round_opened_ms: int = 0
var _was_touched: bool = false
@onready var _round_close := Button.new()
@onready var _aside := Label.new()
## A controller cannot hover: these say a control's hover text while it has the focus.
@onready var _careful_help := Label.new()
@onready var _close_help := Label.new()
var _playing: Control
@onready var _result := BenchResult.new()
var _streak: int = 0
var _surprise_left: float = 0.0
## The instrument in the picker, drawn, and the verdict beside the result.
var _instrument_sticker := PaperSticker.new(&"dial", PaperTheme.BLUE, 54.0)
var _verdict_sticker := PaperSticker.new(&"tick", PaperTheme.GREEN, VERDICT_PX)
var _title_sticker: PaperSticker
## The color _paint_result was last given, as on the display.
var _verdict: Color = ScopeTheme.INK


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	# On the panel, not the root: the two minigames beside it keep their own look.
	($Panel as Control).theme = PaperTheme.theme()
	# The two readings stay the bench's own display, dark with its own digits, set into the paper.
	for card: PanelContainer in [_found_col, _left_col]:
		card.theme = ScopeTheme.calibration_theme()
	_result.theme = ScopeTheme.calibration_fonts()
	_dress()
	get_viewport().size_changed.connect(_fit_room)
	hide()
	_rebuild_list()
	_instrument_option.item_selected.connect(_on_row_picked)
	_calibrate_button.pressed.connect(_on_calibrate_pressed)
	_send_button.custom_minimum_size = _calibrate_button.custom_minimum_size
	_send_button.size_flags_horizontal = _calibrate_button.size_flags_horizontal
	_send_button.add_theme_font_size_override(&"font_size", 20)
	_send_button.hide()
	_calibrate_button.add_sibling(_send_button)
	_send_button.pressed.connect(_on_send_pressed)
	_send_core_button.custom_minimum_size = _calibrate_button.custom_minimum_size
	_send_core_button.size_flags_horizontal = _calibrate_button.size_flags_horizontal
	_send_core_button.hide()
	_chet_button.custom_minimum_size = _calibrate_button.custom_minimum_size
	_chet_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_chet_button.hide()
	_calibrate_button.get_parent().add_sibling(_chet_button)  # Under the row, which is full at 1280 px.
	_chet_button.pressed.connect(_on_send_pressed.bind(true))
	_details.get_node("Measures/Services").add_child(_send_core_button)
	_send_core_button.pressed.connect(_on_send_core_pressed)
	_master_audit_button.custom_minimum_size = _calibrate_button.custom_minimum_size
	_master_audit_button.size_flags_horizontal = _calibrate_button.size_flags_horizontal
	_master_audit_button.hide()
	_send_core_button.add_sibling(_master_audit_button)
	_master_audit_button.pressed.connect(_on_master_audit_pressed)
	_larder_crate_button.custom_minimum_size = _calibrate_button.custom_minimum_size
	_larder_crate_button.size_flags_horizontal = _calibrate_button.size_flags_horizontal
	_larder_crate_button.hide()
	_send_button.add_sibling(_larder_crate_button)
	_larder_crate_button.pressed.connect(_on_larder_crate_pressed)
	_recal_button.custom_minimum_size = _calibrate_button.custom_minimum_size
	_recal_button.size_flags_horizontal = _calibrate_button.size_flags_horizontal
	_recal_button.text = RecoveryChain.line("ui_button")
	_recal_button.hide()
	_larder_crate_button.add_sibling(_recal_button)
	_recal_button.pressed.connect(_on_recal_pressed)
	_recal.closed.connect(_on_recal_closed)
	_recal.show_instrument.connect(_show_recal_row)
	_recal.visibility_changed.connect(func() -> void: $Panel.visible = not _recal.visible)
	add_child(_recal)
	GameState.recal_changed.connect(_on_recal_changed)
	GameState.burrow_end_changed.connect(_on_zone_changed)
	_details_button.pressed.connect(_toggle_details)
	_close_button.pressed.connect(close)
	for mode: int in MinigameSettings.MODE_NAMES:
		_game_option.add_item(MinigameSettings.MODE_NAMES[mode], mode)
	_game_option.item_selected.connect(_on_game_mode_picked)
	_game_name_label = Label.new()
	_game_name_label.theme_type_variation = ScopeTheme.CAPTION
	_game_name_label.add_theme_font_size_override(&"font_size", 16)
	_game_name_label.hide()
	_game_option.add_sibling(_game_name_label)
	_careful_check.toggled.connect(MinigameSettings.set_careful)
	_careful_check.toggled.connect(_on_careful_toggled)
	_careful_check.toggled.connect(func(on: bool) -> void: _careful_check.text = ScopeTheme.switch_text("CAREFUL", on))
	_ask_quick_check = CheckButton.new()
	_ask_quick_check.name = "AskBeforeQuickCheck"
	_ask_quick_check.set_pressed_no_signal(MinigameSettings.ask_before_quick())
	_ask_quick_check.text = ScopeTheme.switch_text("Ask before quick games", _ask_quick_check.button_pressed)
	_ask_quick_check.toggled.connect(MinigameSettings.set_ask_before_quick)
	_ask_quick_check.toggled.connect(func(on: bool) -> void: _ask_quick_check.text = ScopeTheme.switch_text("Ask before quick games", on))
	_careful_check.add_sibling(_ask_quick_check)
	_careful_check.get_parent().add_sibling(_careful_help)
	_say_on_focus(_careful_check, _careful_help)
	GameState.drop_pod_changed.connect(_on_pod_or_oirm_changed.unbind(1))
	GameState.oirm_changed.connect(_on_pod_or_oirm_changed)
	GameState.drift_exposure_changed.connect(_refresh_reason)
	GameState.certainty_changed.connect(_on_pod_or_oirm_changed)  # Chet's crate is out, or home.
	GameState.lab_xp_changed.connect(_on_master_audit_state_changed)
	GameState.credibility_changed.connect(_on_master_audit_state_changed.unbind(1))
	GameState.larder_changed.connect(_on_master_audit_state_changed)
	GameState.quests_changed.connect(_on_master_audit_state_changed)
	GameState.jobs_changed.connect(_on_jobs_changed)
	_overhaul.pressed.connect(_ask_overhaul)
	_pay.pressed.connect(_buy_overhaul)
	GameState.calibration_recorded.connect(_grade_changed)
	GameState.farm_loaded.connect(_on_farm_loaded)
	GameState.upgrades_changed.connect(_on_upgrades_changed)
	GameClock.time_advanced.connect(_on_time_advanced.unbind(1))
	GameClock.guest_time_shown.connect(_on_time_advanced)
	add_child(_result)
	_result.hide()
	add_child(_quiet)
	_round_close.text = "CLOSE"
	PaperTheme.tint(_round_close, PaperTheme.PEACH)
	_round_close.focus_mode = Control.FOCUS_ALL
	_round_close.set_meta(BenchMoves.CLOSE_MARK, true)
	BenchMoves.forget_lessons()
	_round_close.pressed.connect(_close_round)
	_aside.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aside.add_theme_font_size_override(&"font_size", 18)
	_aside.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_round_close)
	add_child(_aside)
	add_child(_close_help)
	_say_on_focus(_round_close, _close_help)
	_round_close.hide()
	_aside.hide()
	_glitch_layer.attach(self, $Panel, $Panel/Content/HeaderPlate, _found_col, [_zero_game, _hold_game, _fixed_game, _pump_game, _quiet])
	_glitch_layer.web_gone.connect(_web_went)
	for control: Control in [_warning, _chet_button, _left_col]:
		control.visibility_changed.connect(_arrange_reading)
	_fit_room()  # Again: the other keys have taken the first one's size by now.


## While `control` has the focus on a controller, `help` says its hover text.
func _say_on_focus(control: Control, help: Label) -> void:
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override(&"font_size", 16)
	help.hide()
	control.focus_entered.connect(func() -> void:
		help.text = control.tooltip_text
		help.visible = Controls.shown_pad())
	control.focus_exited.connect(help.hide)


## Reserve the footer and the reading. Only the extra measurements scroll.
func _fit_room() -> void:
	var room: Vector2 = get_viewport_rect().size
	var tight: bool = room.y < ROOMY_PX
	var small: bool = room.y < 740.0
	var panel: Control = $Panel
	var extent := Vector2(minf(room.x - 32.0, 1280.0), minf(room.y - 24.0, 900.0 if _details.visible else 740.0))
	# A closed container has no layout yet. Give the history its wrapping width
	# before the first reveal so a long verdict cannot push the keys off screen.
	if not _details.visible:
		_result_label.size = Vector2(extent.x - 100.0, 160.0)
	for surface: PanelContainer in [$Panel, $Panel/Content/HeaderPlate, $Panel/Content/Glass]:
		surface.remove_theme_stylebox_override(&"panel")
		if small:
			var face := surface.get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat
			face.content_margin_top = 6.0
			face.content_margin_bottom = 6.0
			surface.add_theme_stylebox_override(&"panel", face)
	panel.offset_left = -extent.x * 0.5
	panel.offset_right = extent.x * 0.5
	panel.offset_top = -extent.y * 0.5
	panel.offset_bottom = extent.y * 0.5
	($Panel/Content as Control).add_theme_constant_override(&"separation", 6 if tight else 14)
	(_result_plate.get_parent() as Control).add_theme_constant_override(&"separation", 6 if tight else 12)
	($Panel/Content/HeaderPlate/HeaderRow/Title as Label).add_theme_font_size_override(&"font_size", 34 if small else PaperTheme.TITLE_SIZE)
	_title_sticker.custom_minimum_size = Vector2.ONE * (40.0 if small else 56.0)
	_instrument_sticker.custom_minimum_size = Vector2.ONE * (44.0 if small else 54.0)
	(_found_col.get_parent() as Control).size_flags_vertical = Control.SIZE_FILL if _details.visible else Control.SIZE_EXPAND_FILL
	for meter: BandMeter in [_found_meter, _left_meter]:
		meter.custom_minimum_size.y = 32.0 if small else 40.0 if tight else 52.0
		meter.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for label: Label in [_found_value, _left_value]:
		_fit(label)
	_arrange_reading()
	for key: Button in [_details_button, _calibrate_button, _close_button, _send_button, _send_core_button, _chet_button, _master_audit_button, _larder_crate_button, _recal_button]:
		key.custom_minimum_size.y = 48.0 if tight or key == _details_button else 64.0


## A long warning or a second courier needs the space under a single reading.
func _arrange_reading() -> void:
	var across: bool = get_viewport_rect().size.y < 700.0 and not _left_col.visible and (_warning.visible or _chet_button.visible)
	(_found_col.get_node("VBox") as BoxContainer).vertical = not across
	_found_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Track the stick while closed too, so a push that opened the bench cannot pick a row.
func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if event is InputEventJoypadMotion and not _fresh_push(event as InputEventJoypadMotion):
		if visible and (_bench_on or _recal.visible):
			get_viewport().set_input_as_handled()
		return
	# From LESS, read the numbers a page at a time before reaching the settings.
	if _bench_on and _details.visible and _details_button.has_focus():
		# A held key repeats as echoes: keep scrolling, and leave only on a fresh press.
		var direction: int = int(event.is_action_pressed(&"ui_down", true)) - int(event.is_action_pressed(&"ui_up", true))
		var before: int = _details.scroll_vertical
		if direction != 0:
			_details.scroll_vertical += direction * maxi(1, int(_details.size.y) - 32)
			if before != _details.scroll_vertical or event.is_echo():
				get_viewport().set_input_as_handled()


func _fresh_push(motion: InputEventJoypadMotion) -> bool:
	if motion.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		return true
	var held: int = _pushed.get(motion.axis, 0)
	var way: int = held
	if absf(motion.axis_value) < DialUI.STICK_REST:
		way = 0
	elif absf(motion.axis_value) >= DialUI.STICK_PUSH:
		way = int(signf(motion.axis_value))
	_pushed[motion.axis] = way
	return way != 0 and way != held


func _unhandled_input(event: InputEvent) -> void:
	if not visible or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed(&"swap_scene"):
		# Don't let Tab yank the player out of the bench mid-calibration.
		get_viewport().set_input_as_handled()


## Ends any game still open, with no score.
func _skip_games() -> void:
	for game: BenchGame in [_fixed_game, _pump_game, _quiet]:
		game.skip()
	_zero_game.skip()
	_hold_game.skip()


## Before the first press of the scored round CLOSE leaves, and nothing is calibrated.
## After it CLOSE does what SKIP does. A finished score is kept.
func _close_round() -> void:
	if Time.get_ticks_msec() - _round_opened_ms < CLOSE_ARM_MS:
		_playing.grab_focus()
		return
	var finished_round: bool = int(_playing.get("_score")) >= 0
	if _playing.get("practice"):
		if finished_round:
			MinigameSettings.mark_practiced(str(_playing.get_meta(&"game_id")))
		close()
	elif finished_round or _playing.get("touched"):
		_playing.call("skip")
	else:
		close()


## Says on CLOSE what it does now.
func _show_close() -> void:
	var text: String = "CLOSE"
	var tip: String = "Leave without calibrating. You can come back to this same round."
	if not _playing.get("practice"):
		if int(_playing.get("_score")) >= 0:
			tip = "Your score is kept."
		elif _playing.get("touched"):
			text = "CLOSE, NO SCORE"
			tip = "Calibrates without a score, like SKIP."
	if _round_close.text != text:
		_round_close.text = text
	_round_close.tooltip_text = tip
	_close_help.text = tip


## The game holds the focus first. The arrows, the D-pad and Tab go to CLOSE and back.
func _wire_close(game: Control) -> void:
	for pair: Array in [[game, _round_close], [_round_close, game]]:
		var from: Control = pair[0]
		var path: NodePath = from.get_path_to(pair[1])
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			from.set_focus_neighbor(side, path)
		from.focus_next = path
		from.focus_previous = path


## From the first press on, the arrows and the stick stay with the game: a nudge must
## not turn the next press into CLOSE. Tab, the mouse and Esc or B still leave.
## A practice swing keeps the way to its free CLOSE, for a controller has no other.
func _keep_focus(game: Control) -> void:
	if not game.get("practice"):
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			game.set_focus_neighbor(side, ^".")
	game.grab_focus()


## The same instrument, day and player get the same round until a calibration of it
## has gone through.
func _motion_seed(id: String) -> int:
	var times: int = 0
	for record: Dictionary in GameState.cal_log:
		times += int(record.get("instrument_id", "") == id)
	return hash([GameState.world_seed, id, GameClock.get_day_index(), GameState.local_player_id, times])


func _calibrated_today(id: String) -> bool:
	for i: int in range(GameState.cal_log.size() - 1, -1, -1):
		var record: Dictionary = GameState.cal_log[i]
		if int(record.get("day", -1)) == GameClock.get_day_index() and record.get("instrument_id", "") == id:
			return true
	return false


## Once the words have their width: no empty strip under the keys, and in the middle of the screen.
func _fit_round(panel: Variant) -> void:
	if not is_instance_valid(panel):
		return  # The round closed within the frame.
	panel.size = panel.custom_minimum_size
	panel.position = (get_viewport_rect().size - panel.size) * 0.5


## The round's card: paper with the instrument's own sticker, and the scale or chart set into it as
## a dark display that keeps its own digits.
func _dress_round(game: Control, panel: PanelContainer, title: Label, tight: bool) -> void:
	var picture := title.get_parent().get_node_or_null(^"Sticker") as PaperSticker
	if picture == null:
		game.theme = PaperTheme.theme()
		panel.remove_theme_stylebox_override(&"panel")
		panel.theme_type_variation = ScopeTheme.SHELL
		for pair: Array in [[title, ScopeTheme.TITLE], [game.get("_subject_label"), ScopeTheme.CAPTION], [game.get("_hint_label"), ScopeTheme.CAPTION]]:
			(pair[0] as Label).remove_theme_color_override(&"font_color")
			(pair[0] as Label).theme_type_variation = pair[1]
		var screen: Control = game.get("_chart") if game == _hold_game else game.get("_scale")
		var frame := PanelContainer.new()
		frame.name = &"Display"
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.theme = ScopeTheme.calibration_theme()
		frame.add_theme_stylebox_override(&"panel", ScopeTheme.box(ScopeTheme.GLASS_DEEP, NotebookPaper.CLOTH_DARK, 3, 14, 8))
		screen.add_sibling(frame)
		screen.reparent(frame, false)
		var action: Button = game.get("_stop_button") if game == _zero_game else game.get("_hold_button") if game == _hold_game else game.get("_action_button")
		FieldPanel.set_primary(action)
		picture = PaperSticker.new(&"dial", PaperTheme.BLUE, 48.0)
		picture.name = &"Sticker"
		(title.get_parent() as HBoxContainer).add_theme_constant_override(&"separation", 12)
		title.add_sibling(picture)
		title.get_parent().move_child(picture, 0)
	picture.custom_minimum_size = Vector2.ONE * (34.0 if tight else 48.0)
	picture.show_as(_instrument_sticker._kind, _instrument_sticker._colour)


func _start_round(game: Control, game_id: String, share: float, mode: int, motion_seed: int, subject: String) -> void:
	_result.hide()
	_playing = game
	var title: Label = game.get("_title_label")
	var row: Control = title.get_parent()
	var content: VBoxContainer = row.get_parent()
	var panel: PanelContainer = content.get_parent()
	if _round_close.get_parent() != row:
		_round_close.reparent(row, false)
		_aside.reparent(content, false)
		content.move_child(_aside, 1)
		_close_help.reparent(content, false)
		content.move_child(_close_help, 1)
	_round_close.show()
	# Leave the whole chart and both buttons in view at the largest text size.
	var tight: bool = get_viewport_rect().size.y < 610
	_dress_round(game, panel, title, tight)
	panel.custom_minimum_size = Vector2(minf(860, get_viewport_rect().size.x - 30), 0)
	_hold_game._chart.custom_minimum_size.y = 130 if tight else 170
	title.add_theme_font_size_override(&"font_size", 32 if tight else 44)
	content.add_theme_constant_override(&"separation", 5 if tight else 10)
	# Give wrapping labels their width before filling them. At zero width
	# their first minimum height can be a whole line per letter.
	panel.size = panel.custom_minimum_size
	panel.position = (get_viewport_rect().size - panel.size) * 0.5
	_aside.size.x = panel.custom_minimum_size.x - 60
	var hint: Label = game.get("_hint_label")
	hint.size.x = _aside.size.x
	var tip: String = BenchMoves.lesson("quiet" if game == _quiet else game_id, GameState.local_player_id, game.get("practice"))
	_aside.text = tip
	_aside.visible = tip != ""
	var fault: String = GameState.standard_problem(_budget.standard_id) if _budget.get("standard_id", "") != "" else ""
	if _is_standard(_current_id) and GameState.standard_problem(_current_id) != "":
		fault = GameState.standard_problem(_current_id)
	if fault != "":
		_aside.text = "The standard is %s. " % fault + tip
		_aside.show()
	_surprise_left = 0.0
	# A single sweep may finish almost immediately. Only use longer rounds.
	if not _aside.visible and game in [_pump_game, _hold_game, _quiet] and not game.get("practice") and motion_seed % 3 == 0:
		_aside.text = BenchMoves.surprise()
		_aside.show()
		_surprise_left = 1.8
	game.call("play", share, mode, motion_seed, subject)
	game.set_meta(&"game_id", game_id)
	game.focus_mode = Control.FOCUS_ALL
	_wire_close(game)
	var fit: Callable = _fit_round.bind(panel)
	if not get_tree().process_frame.is_connected(fit):
		get_tree().process_frame.connect(fit, CONNECT_ONE_SHOT)
	game.grab_focus()
	_round_opened_ms = Time.get_ticks_msec()
	_was_touched = false
	_show_close()
	CoopWatch.begin(game, game_id)


## Runs an un-scored practice swing first the very first time this machine plays
## `game_id` (on another motion seed), then the real round. Returns SKIPPED if
## the bench was closed or switched rows while a round was open.
func _play_bench_game(game: Control, game_id: String, share: float, mode: int, motion_seed: int, subject: String, visit: int) -> int:
	_round_helper = ""
	var player: String = GameState.local_player_id
	var day: int = GameClock.get_day_index()
	var level: int = GameState.skill_level(MinigameScore.SKILL, player)
	var move: String = BenchMoves.choose(game_id, level, GameState.world_seed, _current_id, day, _last_move)
	var round_key: String = "%d %s" % [motion_seed, game_id]
	move = _dealt.get_or_add(round_key, move)
	game.set("move", move)
	if not MinigameSettings.practiced(game_id):
		game.set(&"practice", true)
		game.set(&"helper_name", "")
		_start_round(game, game_id, share, mode, hash([motion_seed, "practice"]), subject)
		await Signal(game, &"finished")
		game.set(&"practice", false)
		if _visit != visit:
			return MinigameScore.SKIPPED
		MinigameSettings.mark_practiced(game_id)
	game.set(&"practice", false)
	var claimed: String = MinigameHelper.find_helper(GameState.local_player_id, CoopWatch.BENCH)
	var started: Variant = await FarmCommands.request(&"start_minigame", [CoopWatch.BENCH, claimed])
	if _visit != visit:
		return MinigameScore.SKIPPED
	_round_helper = str((started as Dictionary).get("helper", "")) if started is Dictionary and (started as Dictionary).get("ok", false) else ""
	if BenchMoves.quiet(GameState.world_seed, _current_id, day, player) and not _calibrated_today(_current_id):
		_quiet.ordinary = game_id
		game = _quiet
		share = 0.0
		_last_move = "quiet"
	else:
		_last_move = move
	game.set(&"helper_name", CoopUI.player_name(_round_helper) if _round_helper != "" else "")
	_start_round(game, game_id, share, mode, motion_seed, subject)
	var score: int = await Signal(game, &"finished")
	game.set(&"helper_name", "")
	return score


## Opened with no instrument named, it shows the one the followed quest asks for.
func open(instrument_id: String = "") -> void:
	if instrument_id == "":
		instrument_id = QuestGuide.bench_instrument(GameState, GameState.local_player_id)
	_last_move = "new"
	_streak = 0
	_result.hide()
	_visit += 1
	# A game still open from before ends with no score, and nothing is calibrated.
	_skip_games()
	_rebuild_list()
	_show_game_choices()
	_details.scroll_vertical = 0
	_show_details(MinigameSettings.bench_details(GameState.local_player_id, GameState.has_oirm_account()))
	show()
	_open_animation()
	var index: int = maxi(_ids.find(instrument_id), 0)
	_instrument_option.select(index)
	_on_instrument_selected(index)
	# So the pad's D-pad and A work without a mouse.
	_bench_focus(true)
	_instrument_option.grab_focus()


## A change of view is still the same visit, even while a guest waits for the host.
func _toggle_details() -> void:
	_show_details(not _details.visible)
	MinigameSettings.set_bench_details(GameState.local_player_id, _details.visible)
	_wire_focus()


func _show_details(expanded: bool) -> void:
	var owner: Control = get_viewport().gui_get_focus_owner()
	if not expanded and owner != null and _details.is_ancestor_of(owner):
		_details_button.grab_focus()
	_details.visible = expanded
	_details_button.text = "LESS" if expanded else "DETAILS"
	_fit_room()


func _hint_at_details() -> void:
	var actions: PackedStringArray = []
	if not _details.visible:
		if _send_core_button.visible and not _send_core_button.disabled:
			actions.append("send an ice core")
		if _master_audit_button.visible and not _master_audit_button.disabled:
			actions.append("book a master audit")
	_detail_hint.text = "" if actions.is_empty() else "Open DETAILS to %s." % " or ".join(actions)


## What the paper look adds that the scene does not hold: the pictures, the seal by the title
## and the pad glyphs on the buttons (shown only on a pad).
func _dress() -> void:
	_title_sticker = PaperTheme.dress_title($Panel/Content/HeaderPlate/HeaderRow/Title, &"dial", PaperTheme.HONEY)
	$Panel/Content/HeaderPlate/HeaderRow/HeaderSpacer.hide()
	$Panel/Content/HeaderPlate/HeaderRow.add_theme_constant_override(&"separation", 12)
	var row: Control = _instrument_option.get_parent()
	row.add_child(_instrument_sticker)
	row.move_child(_instrument_sticker, 0)
	PaperTheme.pin(_summary, _verdict_sticker, 0.0)
	_mpe_label.add_theme_color_override(&"font_color", PaperTheme.GOOD)
	_warning.add_theme_color_override(&"font_color", PaperTheme.WARN)
	for pair: Array in [[_details_button, PaperTheme.BLUE], [_overhaul, PaperTheme.LILAC], [_chet_button, PaperTheme.MINT],
			[_send_core_button, PaperTheme.BLUE], [_master_audit_button, PaperTheme.LILAC], [_recal_button, PaperTheme.LILAC]]:
		PaperTheme.tint(pair[0], pair[1])
	PaperTheme.tint(_close_button, PaperTheme.PEACH, 38, 38)
	FieldPanel.set_primary(_send_button)
	FieldPanel.says_why(_master_audit_button)
	var stamp: PanelContainer = ScopeTheme.chip("OIRM", ScopeTheme.TERRA_DARK, ScopeTheme.TERRA_DARK, 18)
	stamp.add_theme_stylebox_override(&"panel", ScopeTheme.box(ScopeTheme.ENAMEL_TOP, ScopeTheme.TERRA_DARK, 3, 4, 6))
	stamp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_seal.add_child(stamp)
	_seal.pivot_offset = _seal.custom_minimum_size * 0.5
	for pair: Array in [[_details_button, &"ui_accept"], [_calibrate_button, &"ui_accept"], [_close_button, &"ui_cancel"], [_send_button, &"ui_accept"], [_chet_button, &"ui_accept"], [_send_core_button, &"ui_accept"], [_master_audit_button, &"ui_accept"], [_larder_crate_button, &"ui_accept"], [_recal_button, &"ui_accept"]]:
		var glyph: Label = ScopeTheme.badge(pair[1])
		PaperTheme.ink_badge(glyph)
		(pair[0] as Button).add_child(glyph)
		_glyphs.append(glyph)


func _process(delta: float) -> void:
	if not visible:
		return
	if _playing != null and _playing.visible:
		if _surprise_left > 0 and not GameClock.paused:
			_surprise_left -= delta
			if _surprise_left <= 0:
				_aside.text = ""
		var score: int = _playing.get("_score")
		_show_close()
		if _playing.get("touched") and not _was_touched:
			# The next Space or A is the game's again.
			_was_touched = true
			_keep_focus(_playing)
		if _playing == _zero_game or _playing == _hold_game:
			var skip: Button = _playing.get("_skip_button")
			skip.text = ("KEEP" if score >= 0 else "SKIP") + "  [%s]" % Controls.short_prompt(&"ui_cancel")
			if _playing == _hold_game:
				_hold_game._hold_button.text = "HOLD  [%s]" % Controls.short_prompt(&"ui_accept")
		if not _result.visible and not _playing.get("practice") and score >= 60:
			var chart: Control = _hold_game._chart if _playing == _hold_game else _playing.get("_scale")
			var kind: String = "quiet" if _playing == _quiet and score >= 95 else MinigameScore.grade_name(score)
			_result.begin(chart, kind, _streak + 1 if score >= 80 else 0)
	if _result.is_visible_in_tree() and _result.progress < 1:
		_result.step(delta)
	# The charge and a friend's purchase can arrive together with other spending.
	# Follow this unit, even when the total credits did not change.
	if (_overhaul.visible or _waiting_for_overhaul) and GameState.get_sensor(_current_id).overhaul != "" and not _game_is_up():
		if _pay.has_focus() or _overhaul.has_focus():
			_instrument_option.grab_focus()
		_pick_again()
	for glyph: Label in _glyphs:
		ScopeTheme.refresh_badge(glyph)
		# A shows only on the button that has the focus (A on the pickers opens them).
		if glyph.get_meta(&"action") == &"ui_accept":
			glyph.visible = glyph.visible and (glyph.get_parent() as Control).has_focus()


## A quick fade and settle as the bench opens (ScopeTheme.OPEN_SECONDS, at most 150 ms).
func _open_animation() -> void:
	var panel: Control = $Panel
	panel.pivot_offset = panel.size * 0.5
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.97, 0.97)
	if _open_tween != null:
		_open_tween.kill()
	var tween: Tween = create_tween().set_parallel(true)
	_open_tween = tween
	tween.tween_property(panel, "modulate:a", 1.0, ScopeTheme.OPEN_SECONDS)
	tween.tween_property(panel, "scale", Vector2.ONE, ScopeTheme.OPEN_SECONDS).set_ease(Tween.EASE_OUT)


## The result line and its card take the verdict's colour: green a pass, honey a guard band or an
## indeterminate, peach a fail, each with its own picture. Plain paper with no verdict.
## `color` is the display's own (ScopeTheme); the words on the paper get the ink that goes with it.
func _paint_result(color: Color) -> void:
	var look: Array = VERDICTS.get(color, [PaperTheme.INK, NotebookPaper.PAPER, &""])
	_summary.add_theme_color_override(&"font_color", look[0])
	_result_label.add_theme_color_override("font_color", look[0])
	var face: StyleBoxFlat = PaperTheme.pastel_box(look[1]) if look[2] != &"" else PaperTheme.card_box(look[1])
	face.content_margin_top = 6.0
	face.content_margin_bottom = 6.0
	if look[2] != &"":
		face.set_border_width_all(3)
		face.border_color = look[0]
	_result_plate.add_theme_stylebox_override(&"panel", face)
	_show_verdict(look[2], look[0])
	_verdict = color
	# A service result can take the summary line while Calibrate is still blocked.
	if _row_problem != "" and _row_summary_shown != "":
		_warn_about_standard(_budget.get("standard_id", ""))


## The verdict's picture at the left end of the summary: a tick, an exclamation mark or a cross.
func _show_verdict(kind: StringName, color: Color) -> void:
	_verdict_sticker.visible = kind != &""
	var room := StyleBoxEmpty.new()
	room.content_margin_left = VERDICT_PX + 12.0 if kind != &"" else 0.0
	_summary.add_theme_stylebox_override(&"normal", room)
	_summary.custom_minimum_size.y = VERDICT_PX if kind != &"" else 0.0
	if kind != &"" and (_verdict_sticker._kind != kind or VERDICTS.get(_verdict, [0, 0, &""])[2] != kind):
		_verdict_sticker.show_as(kind, color)
		_verdict_sticker.hop()


## A display's edge in the verdict's colour.
func _tint_card(card: PanelContainer, edge: Color) -> void:
	var face: StyleBoxFlat = ScopeTheme.card_box(edge)
	face.content_margin_top = 6.0
	face.content_margin_bottom = 6.0
	card.add_theme_stylebox_override(&"panel", face)


## The traceability chain as linked chips: each link on its own, the last (OIRM) a green one when
## the chain holds. A broken chain is honey. "" clears it.
func _show_chain(instrument_id: String) -> void:
	for child: Node in _chain_row.get_children():
		_chain_row.remove_child(child)
		child.queue_free()
	if instrument_id == "":
		return
	var chain: Dictionary = GameState.traceability_chain(instrument_id)
	var good: bool = chain["traceable"]
	var face: Color = PaperTheme.GREEN if good else PaperTheme.HONEY
	_chain_row.add_child(_chain_chip("Chain" if good else "Chain BROKEN", face))
	var links: PackedStringArray = str(chain["text"]).split(" <- ")
	for i: int in links.size():
		if i > 0:
			var arrow := Label.new()
			arrow.text = "<-"
			arrow.add_theme_color_override(&"font_color", PaperTheme.MUTED)
			_chain_row.add_child(arrow)
		var last: bool = i == links.size() - 1 and links.size() > 1
		_chain_row.add_child(_chain_chip(links[i], face if last else NotebookPaper.PAPER))


func _chain_chip(words: String, face: Color) -> PanelContainer:
	var out: PanelContainer = ScopeTheme.chip(words, face, PaperTheme.INK, 16)
	out.add_theme_stylebox_override(&"panel", PaperTheme.tag_box(face))
	return out


## The bench's own controls take focus, except while a game is up.
func _bench_focus(on: bool) -> void:
	_bench_on = on
	var mode: Control.FocusMode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
	for control: Control in [_instrument_option, _details_button, _careful_check, _ask_quick_check, _game_option, _overhaul, _pay, _calibrate_button, _send_button, _chet_button, _send_core_button, _recal_button, _close_button]:
		control.focus_mode = mode
		if not on and control.has_focus():
			control.release_focus()
	_larder_crate_button.focus_mode = mode if _larder_crate_button.visible else Control.FOCUS_NONE
	if (not on or not _larder_crate_button.visible) and _larder_crate_button.has_focus():
		_larder_crate_button.release_focus()
	_master_audit_button.focus_mode = mode if not _master_audit_button.disabled else Control.FOCUS_NONE
	if (not on or _master_audit_button.disabled) and _master_audit_button.has_focus():
		_master_audit_button.release_focus()


## Wire only controls the pad can reach now. A hidden parent leaves its children's
## own visibility and gate notes intact.
func _wire_focus() -> void:
	_hint_at_details()
	var rows: Array[Array] = []
	for candidates: Array in [[_instrument_option, _details_button], [_pay, _overhaul],
			[_careful_check, _ask_quick_check, _game_option], [_send_core_button, _master_audit_button],
			[_calibrate_button, _send_button, _larder_crate_button, _recal_button, _close_button], [_chet_button]]:
		var row: Array[Control] = []
		for key: Control in candidates:
			if key.is_visible_in_tree() and (key != _master_audit_button or not _master_audit_button.disabled):
				row.append(key)
		if not row.is_empty():
			rows.append(row)
	for i: int in rows.size():
		var row: Array = rows[i]
		var above: Array = rows[maxi(i - 1, 0)]
		var below: Array = rows[mini(i + 1, rows.size() - 1)]
		for j: int in row.size():
			var key: Control = row[j]
			key.focus_neighbor_left = key.get_path_to(row[maxi(j - 1, 0)])
			key.focus_neighbor_right = key.get_path_to(row[mini(j + 1, row.size() - 1)])
			key.focus_neighbor_top = key.get_path_to(above[mini(j, above.size() - 1)])
			key.focus_neighbor_bottom = key.get_path_to(below[mini(j, below.size() - 1)])
	if _chet_button.is_visible_in_tree():
		_chet_button.focus_neighbor_top = _chet_button.get_path_to(_send_button)


## Instruments in service right now: buying a Tier 1 standard from Bram adds
## it and its units without a scene change.
func _rebuild_list() -> void:
	_ids = GameState.bench_unit_ids() + GameState.standard_ids()
	_instrument_option.clear()
	for id: String in _ids:
		_instrument_option.add_item(GameState.instrument_name(id, true))
	for job: Dictionary in GameState.active_jobs:
		if instruments_only:
			break
		_ids.append(JOB_PREFIX + str(job["job_id"]))
		_instrument_option.add_item("%s: %s for %s" % [job["job_id"], job.get("item", "?"), job.get("customer", "?")])


func close() -> void:
	_visit += 1
	# A game left open ends with no score, and nothing is calibrated.
	_skip_games()
	_recal.hide()
	# A visit from the Loom is for that visit only, however it ends.
	instruments_only = false
	hide()
	closed.emit()


## The player's own switch and difficulty, as kept. CAREFUL is locked until the
## Calibration level that opens it.
func _show_game_choices() -> void:
	var unlocked: bool = GameState.has_skill_unlock(MinigameScore.CAREFUL_UNLOCK)
	var level: int = int(DataManager.get_record(GameState.SKILLS_TABLE, MinigameScore.CAREFUL_UNLOCK, "unlocks").get("level", 0))
	_careful_check.disabled = not unlocked
	_careful_check.set_pressed_no_signal(unlocked and MinigameSettings.careful())
	_careful_check.text = ScopeTheme.switch_text("CAREFUL", _careful_check.button_pressed) if unlocked else "CAREFUL (Calibration %d)" % level
	_careful_check.tooltip_text = "Play a bench game every time you calibrate here. The game is named beside this switch. A good score in Set the Zero, Fixed Points or Pump to Points leaves a smaller error after adjustment. In Hold the Reading it makes your own part of the uncertainty smaller."
	_game_option.select(_game_option.get_item_index(MinigameSettings.mode()))


func _on_game_mode_picked(index: int) -> void:
	MinigameSettings.set_mode(_game_option.get_item_id(index))
	_show_game_name()
	var unit: DriftingSensor = GameState.get_sensor(_current_id)
	if _pay.visible or (unit != null and unit.overhaul == "pending"):
		_grade_line.text = _overhaul_hint(not _pay.visible)


## Today's game for the instrument shown, named beside the game setting. Not for
## a job, a standard, or a farm with the games off.
func _show_game_name() -> void:
	_game_name_day = GameClock.get_day_index()
	var sensor: DriftingSensor = null if _current_id.begins_with(JOB_PREFIX) else GameState.get_sensor(_current_id)
	# Only where the game will open: the same test as ZERO / CALIBRATE makes.
	_game_name_label.visible = sensor != null and sensor.role != "standard" and not _calibrated and _zero_game_due(_current_id)
	if _game_name_label.visible:
		_game_name_label.text = "Today: %s" % MinigameScore.game_name(MinigameScore.bench_game(GameState, _current_id, _game_name_day))


func _on_careful_toggled(_on: bool) -> void:
	_show_game_name()


## Whether ZERO / CALIBRATE opens the bench game for the instrument shown.
func _zero_game_due(instrument_id: String) -> bool:
	if MinigameSettings.mode() == MinigameSettings.Mode.OFF or GameState.bench_problem(instrument_id, GameState.local_player_id) != "":
		return false
	return MinigameScore.is_due(GameState, instrument_id, GameState.local_player_id, MinigameSettings.careful())


## The pod landing or leaving changes whether a standard can be sent, and a
## standard away at OIRM what can be calibrated. Otherwise the reading, or a
## finished result, stays as it was.
func _on_pod_or_oirm_changed() -> void:
	var index: int = _ids.find(_current_id)
	if not visible or index < 0:
		return
	if _current_id.begins_with(JOB_PREFIX):
		# The standard it would use may have changed.
		_show_job(GameState.active_job(_current_id.trim_prefix(JOB_PREFIX)))
		_show_send_core()
		_show_master_audit()
		_wire_focus()
		return
	var standard: bool = _is_standard(_current_id)
	# With no reference there is no reading to keep.
	if not _calibrated and (_away_text() != _away or (standard and (not _has_reference or not GameState.has_bench_reference(_current_id)))):
		var had: Control = get_viewport().gui_get_focus_owner()
		_on_instrument_selected(index)
		# A redraw that somebody else caused must not lose a pad's place.
		if had != null and is_ancestor_of(had) and get_viewport().gui_get_focus_owner() == null:
			(had if had.is_visible_in_tree() and had.focus_mode != Control.FOCUS_NONE else _close_button).grab_focus()
	else:
		if standard:
			if _calibrated:
				_show_finished()
			_show_send()
		_show_chain(_current_id)
		if not _calibrated:
			_warn_about_standard(_budget.get("standard_id", ""))
		_show_send_core()
		_show_master_audit()
		_show_larder_crate()
		_refresh_reason()
		_wire_focus()


func _on_master_audit_state_changed() -> void:
	if not visible:
		return
	_refresh_reason()
	_show_master_audit()
	_show_larder_crate()
	_wire_focus()


## What keeps the selected instrument off the bench, or "".
func _away_text() -> String:
	for id: String in [_current_id, str(GameState.calibration_budget(_current_id).get("standard_id", ""))]:
		if GameState.at_oirm.has(id):
			return "%s %s" % [id, GameState.at_oirm[id]]
	return ""


## Jobs accepted, finished, cancelled or gone late: rebuild the list and keep
## the selection. A selected job that is gone shows as no longer active.
func _on_jobs_changed() -> void:
	if not visible:
		return
	_rebuild_list()
	var index: int = _ids.find(_current_id)
	_instrument_option.select(index)
	if _current_id.begins_with(JOB_PREFIX):
		if index >= 0:
			_on_instrument_selected(index)
		else:
			_show_job({})


## A bought standard, and the units it puts in service, join the list. The
## selection stays. It is drawn again if its reference or job changes; a
## finished result stays as it was.
func _on_upgrades_changed() -> void:
	if not visible:
		return
	_rebuild_list()
	var index: int = _ids.find(_current_id)
	_instrument_option.select(index)
	_refresh_reason()
	if index >= 0 and not _calibrated and (_current_id.begins_with(JOB_PREFIX)
			or _has_reference != GameState.has_bench_reference(_current_id)
			or _budget.get("standard_id", "") != GameState.calibration_budget(_current_id).get("standard_id", "")):
		_on_instrument_selected(index)


## A shown job can become impossible as the clock runs (the cancel cutoff
## gets too close): redraw it when its button would change.
func _on_time_advanced() -> void:
	# Refreshing a blocked reading can itself update the game's day.
	var new_day: bool = visible and _game_name_day != GameClock.get_day_index()
	_refresh_reason()
	# A new day can be another game.
	if new_day:
		_show_game_name()
		var busy: bool = _send_core_button.disabled
		_show_send_core()
		_send_core_button.disabled = busy
		if not _calibrated and _current_id != "":
			var reference: String = _budget.get("standard_id", "")
			if _current_id.begins_with(JOB_PREFIX):
				var active: Dictionary = GameState.active_job(_current_id.trim_prefix(JOB_PREFIX))
				if not active.is_empty():
					reference = GameState.job_bench_standard(active)
			_warn_about_standard(reference)
	# What the row is calibrated against can fall due with the bench open.
	if visible and not _calibrated and not _current_id.begins_with(JOB_PREFIX) and not _game_is_up() and _risk_text() != _risk:
		_on_instrument_selected(_ids.find(_current_id))
	if not visible or not _current_id.begins_with(JOB_PREFIX):
		return
	var job: Dictionary = GameState.active_job(_current_id.trim_prefix(JOB_PREFIX))
	if not job.is_empty() and (GameState.job_bench_problem(job) != "") != _calibrate_button.disabled:
		_show_job(job)


func _is_standard(instrument_id: String) -> bool:
	var sensor: DriftingSensor = GameState.get_sensor(instrument_id)
	return sensor != null and sensor.role == "standard"


func _on_row_picked(index: int) -> void:
	_visit += 1
	_skip_games()
	_on_instrument_selected(index)


func _on_instrument_selected(index: int) -> void:
	_select(index)
	_wire_focus()


func _on_farm_loaded() -> void:
	BenchMoves.forget_lessons()
	_dealt.clear()
	if visible:
		close()


func _overhaul_hint(paid: bool) -> String:
	if MinigameSettings.mode() == MinigameSettings.Mode.OFF:
		return "Turn the bench games on before you calibrate. With games off, the try you paid for is used up without a score."
	return "Overhaul paid. Your next calibration keeps the better grade." if paid else "One more try? You keep the better grade."


func _ask_overhaul() -> void:
	if _pay.visible:
		_show_unit_grade(GameState.get_sensor(_current_id))
	else:
		_grade_line.text = _overhaul_hint(false)
		_grade_line.show()
		_pay.text = "PAY %s CR" % SP811.integer(DriftingSensor.overhaul_cost())
		_pay.show()
		# Cancel stays under the pointer. A second press is free.
		_overhaul.custom_minimum_size.x = _overhaul.get_combined_minimum_size().x
		_overhaul.text = "CANCEL"
		_overhaul.grab_focus()
	_wire_focus()


func _buy_overhaul() -> void:
	if not _pay.visible:
		return
	var visit: int = _visit
	_instrument_option.grab_focus()
	_pay.hide()
	_overhaul.hide()
	_wire_focus()
	var reason: String = await FarmCommands.request(&"overhaul_unit", [_current_id])
	if visit != _visit:
		return
	if reason != "":
		_show_unit_grade(GameState.get_sensor(_current_id))
		_show_refusal("", {"reason": reason})
		_wire_focus()
	elif GameState.get_sensor(_current_id).overhaul == "":
		# A guest can hear the answer before the paid game reaches the bench.
		_waiting_for_overhaul = true
		_grade_line.text = "Overhaul paid. Waiting for the bench."
		_calibrate_button.disabled = true
	else:
		_pick_again()


func _grade_changed(record: Dictionary) -> void:
	_papers_at = -1
	if not visible or record.get("instrument_id") != _current_id or _showing_reveal:
		return
	# A second player's answer may beat the sync that carries the winner.
	if _pay.has_focus() or _overhaul.has_focus():
		_instrument_option.grab_focus()
	# Read the adjusted unit again without ending a game or replacing a finished result.
	var index: int = _ids.find(_current_id)
	if index >= 0 and not _calibrated and not _game_is_up():
		_on_instrument_selected(index)
		# A press meant for the old reading must not run a second calibration.
		if record.get("performed_by", "") != GameState.local_player_id and record.get("traceable", false):
			if _calibrate_button.has_focus():
				_instrument_option.grab_focus()
			_calibrate_button.disabled = true
			_calibrate_button.text = "CALIBRATED"
			_row_summary_shown = ""
			_game_name_label.hide()
		return
	_show_unit_grade(GameState.get_sensor(_current_id))
	_show_game_name()
	_wire_focus()


func _show_unit_grade(unit: DriftingSensor, answer: Dictionary = {}) -> void:
	var grade: String = answer.get("unit_grade", unit.first_grade if unit != null else "")
	_unit_grade.visible = grade != ""
	$Panel/Content/Glass/GlassBox/InstrumentRow/InstrumentCaption.visible = grade == ""
	_grade_line.hide()
	_pay.hide()
	_overhaul.text = "OVERHAUL"
	_showing_reveal = answer.has("unit_grade")
	_overhaul.visible = not _calibrated and unit != null and unit.can_overhaul()
	_grade_line.get_parent().visible = grade != ""
	if grade == "":
		return
	var ink: Color = MinigameScore.grade_color(grade)
	_unit_grade.text = "Unit grade: " + grade
	# A little label in the grade's color, like the sticker on an instrument.
	_unit_grade.add_theme_stylebox_override(&"normal", PaperTheme.tag_box(ink.lerp(Color.WHITE, 0.35)))
	_grade_line.add_theme_color_override(&"font_color", PaperTheme.ink_of(ink))
	if answer.has("unit_grade"):
		# Only the host's answer says this press settled it. A sync can arrive first.
		if grade == MinigameScore.RARE:
			_result.begin($Panel/Content/HeaderPlate, grade)
		_grade_line.text = MinigameScore.reveal(answer, "A little star for the bench!")
		_grade_line.show()
	elif unit.overhaul == "pending":
		_grade_line.text = _overhaul_hint(true)
		_grade_line.show()
	elif unit.grade_due():
		_grade_line.text = "Your first calibration sets the grade. Only a paid overhaul can improve it."
		_grade_line.show()


func _select(index: int) -> void:
	_result.hide()
	if _current_id != _ids[index]:
		_current_id = _ids[index]
		_show_instrument_sticker()
	_calibrated = false
	_left_col.hide()
	_warning.hide()
	_summary.text = ""
	_waiting_for_overhaul = false
	_row_summary_shown = ""
	_row_problem = ""
	_show_unit_grade(null if _current_id.begins_with(JOB_PREFIX) else GameState.get_sensor(_current_id))
	_glitch_layer.web_id = ""
	_game_name_label.hide()
	_risk = ""
	_papers_at = -1
	_away = _away_text()
	_has_reference = GameState.has_bench_reference(_current_id)
	_zone_up = ZoneSign.is_up(GameState)
	_calibrate_button.show()
	_send_button.hide()
	_chet_button.hide()
	_show_send_core()
	_show_master_audit()
	_show_larder_crate()
	_recal_button.visible = _recal_available()
	FieldPanel.set_primary(_calibrate_button, not _is_standard(_current_id))
	if _current_id.begins_with(JOB_PREFIX):
		_show_job(GameState.active_job(_current_id.trim_prefix(JOB_PREFIX)))
		return
	var sensor: DriftingSensor = GameState.get_sensor(_current_id)
	if sensor == null:
		return
	if sensor.role == "standard":
		_show_send()
		if not GameState.has_bench_reference(_current_id) or GameState.at_oirm.has(_current_id):
			_show_standard(sensor)
			return
	_calibrate_button.text = CALIBRATE_TEXT
	_budget = GameState.calibration_budget(_current_id)
	_limit = _budget.get("acceptance_limit", sensor.mpe)
	for meter: BandMeter in [_found_meter, _left_meter]:
		meter.mpe = sensor.mpe
		meter.acceptance_ratio = _limit / sensor.mpe if sensor.mpe > 0.0 else 1.0
	_mpe_label.text = "%s   MPE ±%s" % [sensor.quantity_title(), _unsigned(sensor, sensor.mpe)]
	_standard_label.text = _reference_text(_current_id, _budget)
	_show_chain(_current_id)
	_show_bench_reading(GameState.bench_problem(_current_id, GameState.local_player_id))
	_show_row_record()
	_left_value.text = "--"
	_fit(_left_value)
	_left_band.text = ""
	_tint_card(_left_col, ScopeTheme.GLASS_LINE)
	_left_meter.show_needle = false
	var standard_id: String = _budget.get("standard_id", "")
	_summary.text = _row_summary()
	_row_summary_shown = _summary.text
	_risk = _risk_text()
	_warn_about_standard(standard_id)
	if _risk != "":
		_result_label.text = "%s\n%s" % [_risk, _result_label.text]
		_paint_result(DriftingSensor.band_color(DriftingSensor.Band.GUARDBAND))


func _show_instrument_sticker() -> void:
	if _current_id.begins_with(JOB_PREFIX):
		_instrument_sticker.show_as(&"tag", PaperTheme.HONEY)
	else:
		_instrument_sticker.show_as(PaperSticker.kind_of(_current_id), PaperSticker.color_of(_current_id))
	_instrument_sticker.hop()


## Only read through a standard the bench can use. A tag can change while the row is open.
func _show_bench_reading(problem: String) -> void:
	_row_problem = problem
	if problem != "" and _calibrate_button.has_focus():
		_instrument_option.grab_focus()
	_calibrate_button.disabled = problem != ""
	_show_game_name()
	if problem != "":
		_glitch_layer.web_id = ""
		_calibrate_button.text = CALIBRATE_TEXT
		_found_value.text = "--"
		_fit(_found_value)
		_tint_card(_found_col, ScopeTheme.GLASS_LINE)
		_found_band.text = "STANDARD AT OIRM" if GameState.at_oirm.has(_budget.get("standard_id", "")) else "NO READING"
		_found_band.add_theme_color_override("font_color", ScopeTheme.INK_MUTED)
		_found_meter.show_needle = false
		_found_meter.value = 0.0
	elif BenchGlitchLayer.covers(GameState, GameClock.get_day_index(), _current_id):
		_show_webbed()
	else:
		var sensor: DriftingSensor = GameState.get_sensor(_current_id)
		var standard: DriftingSensor = GameState.get_sensor(_budget.get("standard_id", ""))
		_show_as_found(sensor, sensor.error - (standard.error * sensor.standard_sensitivity if standard else 0.0))


func _show_row_record() -> void:
	_result_label.text = _last_record_text(_current_id)
	if _row_problem != "":
		_result_label.text = "%s\n%s" % [_row_problem, _result_label.text]
	elif _glitch_layer.web_id != "":
		_result_label.text = "%s\n%s" % [BenchGlitchLayer.WEB_TEXT, _result_label.text]


## The one short line for a row nobody has touched yet: what is in the way, else how the last
## calibration went, else the next step.
func _row_summary() -> String:
	if _glitch_layer.web_id != "":
		return BenchGlitchLayer.WEB_TEXT
	if _row_problem != "":
		return _row_problem
	var last: String = _last_verdict()
	if last != "":
		return last
	return "Send it to OIRM or calibrate it here." if _send_button.visible else "Calibrate to check and adjust the reading."


## "Last check: failed." and the like, or "" when it passed or there is no record.
func _last_verdict() -> String:
	var record: Dictionary = GameState.last_cal_records.get(_current_id, {})
	if record.is_empty():
		return ""
	match str(record.get("result", "pass" if record.get("as_found_in_tolerance", true) else "fail")):
		CalUncertainty.FAIL:
			# An adjustment follows a failed check, and what it left counts from then on.
			var left: Variant = record.get("as_left")
			if left != null and absf(float(left)) <= float(record.get("acceptance_limit", record.get("mpe", 0.0))):
				return "It was off at the last check, and was set right."
			return "Last check: failed."
		CalUncertainty.INDETERMINATE:
			return "Last check: too close to call."
	return ""


## Short lines for what needs action on a row, as words (colour is only the amber of the label).
func _record_notes() -> PackedStringArray:
	var notes: PackedStringArray = []
	if _calibrated or _current_id.begins_with(JOB_PREFIX) or GameState.get_sensor(_current_id) == null:
		return notes
	if GameState.is_tagged(_current_id):
		notes.append("Tagged %s. A traceable calibration clears it." % TagOut.TAG)
	if GameState.get_sensor(_current_id).is_overdue(GameClock.get_day_index()):
		notes.append("Calibration is overdue.")
	var record: Dictionary = GameState.last_cal_records.get(_current_id, {})
	if record.get("suspect", false):
		notes.append("Last calibration is suspect (recalled).")
	elif record.get("standard_overdue", false) or record.get("standard_problem", "") != "" or not record.get("traceable", true):
		notes.append("Last calibration was not traceable.")
	return notes


## Keep the reading and button current even when another action has taken over both lines.
func _refresh_reason() -> void:
	if not visible or _row_summary_shown == "" or _calibrated \
			or _game_is_up() or FarmCommands._waiting or _waiting_for_overhaul or _current_id.begins_with(JOB_PREFIX):
		return
	var problem: String = GameState.bench_problem(_current_id, GameState.local_player_id)
	var changed: bool = problem != _row_problem
	if changed:
		_show_bench_reading(problem)
	if _summary.text == _row_summary_shown:
		if changed:
			_show_row_record()
		_row_summary_shown = _row_summary()
		_summary.text = _row_summary_shown
	_warn_about_standard(_budget.get("standard_id", ""))


## Keep the cost of a bad reference in sight even when another button gives an answer.
func _warn_about_standard(reference: String) -> void:
	var notes: PackedStringArray = []
	if _row_problem != "" and not _summary.text.contains(_row_problem):
		notes.append(_row_problem)
	if _risk != "":
		notes.append(_risk)
	elif reference != "":
		var fault: String = GameState.standard_problem(reference)
		if fault != "":
			notes.append("The standard is %s. This adjustment won't be traceable." % fault)
	if _is_standard(_current_id):
		var own_fault: String = GameState.standard_problem(_current_id)
		if own_fault != "":
			notes.append("This standard is %s. Work done with it is not traceable." % own_fault)
	notes.append_array(_record_notes())
	_warning.text = "\n".join(notes)
	_warning.visible = not notes.is_empty()


func _read_robot_papers() -> void:
	# A new sensor has no papers. Remember that miss too, until selection or log changes.
	_robot_papers = GameState._last_traceable_record(_current_id)
	_papers_at = GameState.cal_log.size()


## Before a standard, or a robot's own sensor, is adjusted against a standard that isn't good: what
## that costs, or "". It goes by dates and papers only, never by what the instrument reads. Not where
## the bench refuses it anyway, not once the evidence is gone, and not for a robot that has
## calibrated nothing since that sensor was last good.
func _risk_text() -> String:
	var id: String = _current_id
	var robot: String = GameState.robot_of(id)
	if (robot == "" and not _is_standard(id)) or GameState._untraceable_since_cal.has(id):
		return ""
	if robot != "" and _papers_at != GameState.cal_log.size():
		_read_robot_papers()
	var papers: Dictionary = GameState.certificates.get(id, {}) if robot == "" else _robot_papers
	var reference: String = GameState.get_sensor(id).calibrated_by
	if papers.is_empty() or not GameState.owned_standards.has(reference):
		return ""
	var fault: String = GameState.standard_problem(reference)
	if fault == "" or not GameState._calibration_refusal(id, GameState.local_player_id, false).is_empty() \
			or (robot != "" and GameState._robot_suspect_cals_since_good(robot, id).is_empty()):
		return ""
	return RecoveryChain.line("at_risk" if robot == "" else "at_risk_robot") % [GameState.instrument_name(id),
		SP811.integer(int(papers["day"])), GameState.instrument_name(reference), fault, GameState.instrument_name(reference)]


func _recal_available() -> bool:
	return GameState.recal_stage in ["offered", "running", "clean", "asked"] or ZoneSign.is_up(GameState) or ZoneSign.offered(GameState)


func _on_recal_pressed() -> void:
	_bench_focus(false)
	_recal.open()


func _show_recal_row(id: String) -> void:
	var index: int = _ids.find(id)
	if index >= 0:
		_instrument_option.select(index)
		_on_row_picked(index)
		_instrument_option.grab_focus()


func _on_recal_closed() -> void:
	_bench_focus(true)
	(_recal_button if _recal_button.visible else _close_button).grab_focus()


## Taken on, sent up, booked or over: what the shown row allows may have changed. A finished
## result stays as it was.
func _on_recal_changed() -> void:
	if not visible:
		return
	if _calibrated:
		_recal_button.visible = _recal_available()
		_wire_focus()
	elif _ids.has(_current_id) and not _game_is_up():
		_on_instrument_selected(_ids.find(_current_id))


## The farm's book changes for much besides the sign, so the shown row and its result stay. Only a
## standard's row is written again when the sign goes up or down: it says when the drop pod is back.
func _on_zone_changed() -> void:
	if not visible:
		return
	_show_master_audit()
	if _zone_up != ZoneSign.is_up(GameState):
		_zone_up = not _zone_up
		if _is_standard(_current_id) and not _has_reference and not _calibrated:
			_show_standard(GameState.get_sensor(_current_id))
	if _recal_button.visible == _recal_available():
		_wire_focus()
		return
	var had_focus: bool = _recal_button.has_focus()
	_recal_button.visible = _recal_available()
	_wire_focus()
	if had_focus:
		_close_button.grab_focus()


func _game_is_up() -> bool:
	return [_zero_game, _hold_game, _fixed_game, _pump_game, _quiet].any(func(game: Control) -> bool: return game.visible)


func _show_send() -> void:
	if GameState.is_relay_disciplined(_current_id):
		return  # it never goes to OIRM
	_send_button.show()
	_send_button.text = ("SEND TO OIRM (%s CR)" % SP811.integer(GameState.oirm_fee()) if GameState.drop_pod_present
		else "SEND BY COURIER (%s CR)" % SP811.integer(GameState.oirm_fee() + GameState.oirm_courier_surcharge()))
	_send_button.disabled = GameState.at_oirm.has(_current_id)
	_chet_button.visible = GameState.errands_stage != ""
	if not _chet_button.visible:
		return
	var out_until: int = ChetErrands.back_day(GameState)
	_chet_button.text = ChetErrands.line("button_out", { "day": SP811.integer(out_until) }) if out_until > 0 else ChetErrands.line("button", {
		"fee": SP811.integer(ChetErrands.fee(GameState)), "day": SP811.integer(ChetErrands.return_day(GameState)) })
	_chet_button.disabled = _send_button.disabled or out_until > 0


func _show_send_core() -> void:
	var deep_held: int = GameState.deep_ice_cores_held
	var held: int = GameState.ice_cores_held + deep_held
	var show_button: bool = held > 0
	if not show_button and _send_core_button.has_focus():
		# A pad must not lose focus with the last core gone.
		_instrument_option.grab_focus()
	_send_core_button.visible = show_button
	if not show_button:
		return
	_core_quote = GameState.ice_core_quote()
	var stock: String = "%d held, %d deep" % [held, deep_held] if deep_held > 0 else "%d held" % held
	_send_core_button.text = "Send ice core (%s)\nFee %s CR, back day %s\nNet %s CR" % [
		stock, SP811.integer(_core_quote[0]), SP811.integer(_core_quote[1]), SP811.integer(_core_quote[2])]
	_send_core_button.disabled = false


## Lin seals the Larder colony at the bench once Odalys has asked for the colony and no crate exists yet.
func _show_larder_crate() -> void:
	var show_button: bool = GameState.larder_crate_open() and str(GameState.larder_state.get("crate", "none")) == "none"
	if not show_button and _larder_crate_button.has_focus():
		_instrument_option.grab_focus()
	_larder_crate_button.visible = show_button
	_larder_crate_button.focus_mode = Control.FOCUS_ALL if show_button and _bench_on else Control.FOCUS_NONE
	if show_button:
		_larder_crate_button.text = "SEAL LARDER CRATE"
		_larder_crate_button.disabled = _larder_busy


func _show_master_audit() -> void:
	var show_button: bool = not GameState.master_audit_passed
	var problem: String = GameState.master_audit_problem() if show_button else "passed"
	var can_ask: bool = show_button and problem == ""
	if (not show_button or not can_ask) and _master_audit_button.has_focus():
		_instrument_option.grab_focus()
	_master_audit_button.visible = show_button
	if not show_button:
		_master_audit_button.focus_mode = Control.FOCUS_NONE
		return
	_master_audit_button.text = GameState.master_audit_button_text()
	_master_audit_button.disabled = not can_ask
	_master_audit_button.focus_mode = Control.FOCUS_ALL if can_ask and _bench_on else Control.FOCUS_NONE


## A standard with no reference on this bench: its error is unknown until OIRM
## measures it. Shows its certificate, its chain chips and the send button only.
func _show_standard(sensor: DriftingSensor) -> void:
	_budget = {}
	_limit = sensor.mpe
	for meter: BandMeter in [_found_meter, _left_meter]:
		meter.mpe = sensor.mpe
		meter.acceptance_ratio = 1.0
		meter.show_needle = false
	_mpe_label.text = "%s   MPE ±%s   (reference standard)" % [
		sensor.quantity_title(), _unsigned_precise(sensor, sensor.mpe)]
	_standard_label.text = _certificate_text(_current_id)
	_show_chain(_current_id)
	_tint_card(_found_col, ScopeTheme.GLASS_LINE)
	_tint_card(_left_col, ScopeTheme.GLASS_LINE)
	for label: Label in [_found_value, _left_value]:
		label.text = "--"
		_fit(label)
	_found_band.text = "AT OIRM" if GameState.at_oirm.has(_current_id) else "NO REFERENCE ON SITE"
	_found_band.add_theme_color_override("font_color", ScopeTheme.INK_MUTED)
	_left_band.text = ""
	_calibrate_button.hide()
	_paint_result(ScopeTheme.INK)
	var today: int = GameClock.get_day_index()
	if sensor.relay_disciplined:
		var locked: bool = GameState.is_relay_locked(_current_id)
		_found_band.text = "LOCKED" if locked else "HOLDOVER"
		_result_label.text = ("Locked to OIRM time over the relay." if locked
			else "There is no clear view of the relay, so this standard is keeping time by itself (holdover). %s" % _due_text(sensor, today))
	elif GameState.at_oirm.has(_current_id):
		_result_label.text = "At OIRM. Back on day %d." % GameState.at_oirm[_current_id]
		if ChetErrands.state_of(GameState).get("out", "") == _current_id:
			_result_label.text = ChetErrands.line("bench_out", { "day": SP811.integer(GameState.at_oirm[_current_id]) })
	elif not GameState.drop_pod_present and ZoneSign.is_up(GameState):
		_result_label.text = ZoneSign.line("no_pod") % [
			today + GameState.oirm_courier_days(), SP811.integer(GameState.oirm_courier_surcharge()), _due_text(sensor, today)]
	elif not GameState.drop_pod_present:
		_result_label.text = "There is no drop pod today. Send this standard by courier and it is back on day %d, for the fee plus %s CR. Or wait for the pod on day %d and pay only the fee. %s" % [
			today + GameState.oirm_courier_days(), SP811.integer(GameState.oirm_courier_surcharge()),
			GameState.next_audit_day(today), _due_text(sensor, today)]
	else:
		_result_label.text = "The drop pod is on the pad and can take this standard today. While it is away, nothing can be calibrated against it. %s" % _due_text(sensor, today)


	_summary.text = "Send it to OIRM for calibration."
	if sensor.relay_disciplined or GameState.at_oirm.has(_current_id):
		_summary.text = _result_label.text
	_warn_about_standard("")


## A customer's job: what it needs, when it is due, what it pays.
func _show_job(job: Dictionary) -> void:
	_budget = {}
	_row_problem = ""
	_row_summary_shown = ""
	for meter: BandMeter in [_found_meter, _left_meter]:
		meter.show_needle = false
	for label: Label in [_found_value, _left_value]:
		label.text = "--"
		_fit(label)
	_tint_card(_found_col, ScopeTheme.GLASS_LINE)
	_tint_card(_left_col, ScopeTheme.GLASS_LINE)
	_found_band.text = "CUSTOMER JOB"
	_found_band.add_theme_color_override("font_color", ScopeTheme.INK_MUTED)
	_left_band.text = ""
	_paint_result(ScopeTheme.INK)
	if job.is_empty():
		_mpe_label.text = "This job is no longer active."
		_summary.text = _mpe_label.text
		_warning.hide()
		_standard_label.text = ""
		_show_chain("")
		_result_label.text = ""
		_calibrate_button.disabled = true
		return
	_mpe_label.text = "%s: %s (%s)" % [job.get("customer", "?"), job.get("item", "?"), job.get("discipline", "?")]
	var standard_id: String = GameState.job_bench_standard(job)
	_budget["standard_id"] = standard_id
	_standard_label.text = ("Standard: %s" % GameState.instrument_name(standard_id, true) if standard_id != ""
		else "No standard on the bench for this job.")
	_show_chain("")
	_calibrate_button.text = "CALIBRATE FOR CUSTOMER (%s)" % Shuttle.span_text(roundi(GameState.job_minutes(job)) / 60.0)
	_row_problem = GameState.job_bench_problem(job)
	_calibrate_button.disabled = _row_problem != ""
	var today: int = GameClock.get_day_index()
	_result_label.text = _row_problem if _row_problem != "" else "%s. It pays %s CR if it is on time and traceable. If it is late or your standard is overdue, it pays less and you lose credibility." % [
		GameState.active_job_text(job), SP811.integer(int(job.get("pay", 0)))]
	_summary.text = _row_problem if _row_problem != "" else GameState.active_job_text(job)
	_row_summary_shown = _summary.text
	_warn_about_standard(standard_id)
	var trouble: String = GameState.standard_problem(standard_id) if standard_id != "" else ""
	if trouble != "":
		_result_label.text += " The standard is %s, so this job would not be traceable." % trouble.to_upper()


func _due_text(sensor: DriftingSensor, today: int) -> String:
	if sensor.role == "standard" and not GameState.certificates.has(_current_id):
		return "Work done with it is not traceable until OIRM has certified it."
	return (sensor.overdue_words(today) if sensor.is_overdue(today) else "Due " + sensor.due_words()) + "."


## "Certificate OIRM-0003, day 10: as-found +0.012° (in tolerance), U ±0.020° (k = 2)"
func _certificate_text(instrument_id: String) -> String:
	var cert: Dictionary = GameState.certificates.get(instrument_id, {})
	if cert.is_empty():
		return "No certificate."
	var sensor: DriftingSensor = GameState.get_sensor(instrument_id)
	var found: String = (("came with the farm, no as-found on file" if cert.get("founding", false)
			else "new from %s, no as-found on file" % cert.get("issuer", "the maker")) if cert["as_found"] == null
		else "as-found %s (%s)" % [sensor.format_value(float(cert["as_found"]), maxi(3, sensor.display_decimals)),
			"in tolerance" if cert["as_found_in_tolerance"] else "OUT OF TOLERANCE"])
	var out: String = "Certificate %s, day %d: %s, U ±%s (k = %s)" % [
		cert["id"], cert["day"], found, _unsigned_precise(sensor, cert["expanded_uncertainty"]),
		SP811.number(cert["k"], 0)]
	if sensor.certified_at > 0.0:
		out += " at %s" % sensor.format_value(sensor.certified_at).trim_prefix("+")
	if str(cert.get("cal_initials", "")) != "":
		out += ", by %s" % str(cert["cal_initials"])
	if str(cert.get("cert_title", "")) != "":
		out += " [%s]" % str(cert["cert_title"])
	if MinigameScore.grade_line(cert) != "":
		out += ", " + MinigameScore.grade_line(cert)
	if bool(cert.get("gold_border", false)):
		out += " (gold border)"
	if cert.has("returned_to_spec"):
		out += ", " + RecoveryChain.certificate_text(int(cert["returned_to_spec"]))
	return out


## What a calibration that didn't fail did to the interval. A pass can leave it where it is
## (at the longest the unit's drift allows) or cut it (an older save let it grow past that).
static func interval_verdict(record: Dictionary) -> String:
	var change: int = int(record["interval_days"]) - int(record["previous_interval_days"])
	if change > 0:
		return "Interval lengthened."
	if change < 0:
		return "Interval shortened to the longest that its drift and your driving allow." if record.has("due_distance_m") else "Interval shortened to the longest that its drift allows."
	if not record["on_time"] or record["result"] != CalUncertainty.PASS:
		return "Interval unchanged."
	if not record["interval_evidence"]:
		if record.get("half_run", false):
			return "Interval unchanged, because an earlier adjustment broke the chain."
		return "Interval unchanged, because it is too soon after the last calibration."
	return "Interval unchanged. It is already the longest allowed for how far you drive." if record.has("due_distance_m") else "Interval unchanged. It is already the longest allowed."


func _on_calibrate_pressed() -> void:
	if _calibrate_button.disabled:
		return
	if _glitch_layer.web_id != "":
		_brush_web()
		return
	var id: String = _current_id
	var visit: int = _visit
	if _current_id.begins_with(JOB_PREFIX):
		var result: Dictionary = await FarmCommands.request(&"complete_job", [id.trim_prefix(JOB_PREFIX), _budget.get("standard_id", "")])
		# The host's answer may come after another row was chosen.
		if _visit != visit:
			return
		if result.get("no_answer", false):
			_show_refusal("", result)
			return
		if not result["ok"]:
			_show_job(GameState.active_job(id.trim_prefix(JOB_PREFIX)))
			_show_refusal("REFUSED: ", result)
			return
		_calibrate_button.disabled = true
		_result_label.text = GameState.job_result_text(result)
		_summary.text = _result_label.text
		_warning.hide()
		_paint_result(DriftingSensor.band_color(
			DriftingSensor.Band.IN_BAND if result["on_time"] and result["traceable"] else DriftingSensor.Band.GUARDBAND))
		# Done: keep the pay and credibility shown, not "no longer active".
		_current_id = ""
		return
	var arguments: Array = [id]
	if _zero_game_due(id):
		_calibrate_button.disabled = true
		_send_core_button.disabled = true
		# While a game is up, A and the D-pad are the game's, not the bench's.
		_bench_focus(false)
		var motion_seed: int = _motion_seed(id)
		var subject: String = GameState.instrument_name(id, true)
		var mode: int = MinigameSettings.mode()
		var share: float = MinigameScore.sweet_share(GameState, GameState.local_player_id)
		_played_game = MinigameScore.bench_game(GameState, id)
		var game: Control = _zero_game
		match _played_game:
			MinigameScore.HOLD_THE_READING:
				game = _hold_game
				share = MinigameScore.sweet_share(GameState, GameState.local_player_id, MinigameScore.HOLD_SKILL)
			MinigameScore.FIXED_POINTS:
				game = _fixed_game
			MinigameScore.PUMP_TO_POINTS:
				game = _pump_game
		var score: int = await _play_bench_game(game, _played_game, share, mode, motion_seed, subject, visit)
		# Closed with the game open: nothing is calibrated.
		if _visit != visit:
			return
		_calibrate_button.disabled = false
		_send_core_button.disabled = false
		_bench_focus(true)
		_calibrate_button.grab_focus()
		# A skip sends no score: the command as it always was.
		if score != MinigameScore.SKIPPED:
			arguments.append(score)
			arguments.append(_round_helper)
	var was_adjusted: bool = GameState._untraceable_since_cal.has(id)
	var record: Dictionary = await FarmCommands.request(&"calibrate_at_bench", arguments)
	if record.is_empty() or _visit != visit:
		return
	if record.get("no_answer", false):
		_show_refusal("", record)
		return
	if record.get("refused", false):
		_show_refusal("REFUSED: ", record)
		return
	# One calibration per session with this instrument; re-enabled when the
	# player switches instrument or reopens the bench.
	_calibrated = true
	_streak = _streak + 1 if int(record.get(MinigameScore.RECORD_KEY, -1)) >= 80 else 0
	_game_name_label.hide()
	_calibrate_button.disabled = true
	var sensor: DriftingSensor = GameState.get_sensor(_current_id)
	_show_unit_grade(sensor, record)
	_wire_focus()
	_instrument_option.grab_focus()
	# Judged as the host did, with the standard it used.
	_limit = record["acceptance_limit"]
	for meter: BandMeter in [_found_meter, _left_meter]:
		meter.acceptance_ratio = _limit / sensor.mpe if sensor.mpe > 0.0 else 1.0
	_show_as_found(sensor, record["as_found"] as float)
	var as_left: float = record["as_left"]
	var left_band: int = _bench_band(sensor, as_left)
	_left_col.show()
	_left_value.text = sensor.format_value(as_left)
	_fit(_left_value)
	_left_band.text = DriftingSensor.band_label(left_band)
	_left_band.add_theme_color_override("font_color", DriftingSensor.band_color(left_band))
	_tint_card(_left_col, DriftingSensor.band_color(left_band))
	_left_meter.value = as_left
	_left_meter.show_needle = true
	var result: String = record["result"]
	var days: int = record["interval_days"]
	var days_before: int = record["previous_interval_days"]
	var interval_note: String = "%s Next due %s. This took %s." % [
		"It is still %d days." % days if days == days_before else "It was %d days and is now %d days." % [days_before, days],
		DriftingSensor.record_due_words(record), Shuttle.span_text(roundi(record.get("bench_minutes", 0.0)) / 60.0)]
	var band: int = DriftingSensor.Band.IN_BAND
	if record.get("standard_overdue", false):
		band = DriftingSensor.Band.GUARDBAND
		_result_label.text = "NOT TRACEABLE, because the standard is overdue. The unit was adjusted, but this does not count as a calibration, so it is still due %s. Send the standard to OIRM." % DriftingSensor.record_due_words(record)
	elif record.get("standard_problem", "") != "":
		band = DriftingSensor.Band.GUARDBAND
		_result_label.text = "NOT TRACEABLE, because the standard is %s. The unit was adjusted, but this does not count as a calibration, so it is still due %s." % [
			str(record["standard_problem"]), DriftingSensor.record_due_words(record)]
	elif sensor.role == "standard":
		band = (DriftingSensor.Band.OUT_OF_TOLERANCE if result == CalUncertainty.FAIL
			else DriftingSensor.Band.GUARDBAND if result == CalUncertainty.INDETERMINATE else DriftingSensor.Band.IN_BAND)
		_result_label.text = "AS-FOUND: %s. The new in-house certificate is %s.%s Next due day %d. This took %s." % [
			result.to_upper(), record.get("certificate", "?"),
			RecoveryChain.line("lost_before") if was_adjusted
				else " Work done with it is recalled. See the phone." if result == CalUncertainty.FAIL else "",
			record["due_day"], Shuttle.span_text(roundi(record.get("bench_minutes", 0.0)) / 60.0)]
	elif result == CalUncertainty.FAIL:
		band = DriftingSensor.Band.OUT_OF_TOLERANCE
		_result_label.text = "FAIL. Before you adjusted it, it was reading outside its limits (the as-found error), and the audit will see that. %s" % ("" if days == days_before else "The interval is shorter now. ") + interval_note
	elif result == CalUncertainty.INDETERMINATE:
		band = DriftingSensor.Band.GUARDBAND
		_result_label.text = "INDETERMINATE. The as-found error was inside the MPE but outside the acceptance limit, so it is too close to call. It counts as a pass. %s " % interval_verdict(record) + interval_note
	elif record["on_time"] and record["interval_evidence"]:
		_result_label.text = "PASS. It came in on time, and the as-found error was within the acceptance limit. %s " % interval_verdict(record) + interval_note
	elif record["on_time"]:
		_result_label.text = "PASS. The as-found error was within the acceptance limit. %s " % interval_verdict(record) + interval_note
	else:
		_result_label.text = "PASS. It came in late, but the as-found error was within the acceptance limit. %s " % interval_verdict(record) + interval_note
	if str(record.get("cal_initials", "")) != "":
		_result_label.text += " Calibrated by %s." % str(record["cal_initials"])
	if MinigameScore.grade_line(record) != "":
		_result_label.text += " %s." % MinigameScore.grade_line(record)
	var border_color: Color = DriftingSensor.band_color(band)
	if sensor.role == "standard" and bool(GameState.certificates.get(id, {}).get("gold_border", false)):
		border_color = ScopeTheme.GOLD
	# An instrument that read wrong has just been set right: that is the player's job well done, so no red cross.
	elif result == CalUncertainty.FAIL and sensor.role != "standard":
		border_color = ScopeTheme.AMBER
	_paint_result(border_color)
	# The score the host counted. If one was sent and the host counted none (the
	# kind was no longer new by the time it arrived), that is said too.
	var zero_text: String = MinigameScore.result_text(int(record.get(MinigameScore.RECORD_KEY, MinigameScore.SKIPPED)),
		_played_game if arguments.size() > 1 else MinigameScore.game_for(GameState, id))
	if zero_text == "" and arguments.size() > 1:
		zero_text = MinigameScore.NOT_COUNTED_TEXT
	if zero_text != "":
		_result_label.text += " " + zero_text
	_warning.hide()
	_summary.text = "Passed. Check the new reading."
	if record.get("standard_overdue", false) or record.get("standard_problem", "") != "":
		var fault: String = "overdue" if record.get("standard_overdue", false) else record["standard_problem"]
		_summary.text = "STANDARD %s. Adjusted only, NOT TRACEABLE." % fault.to_upper()
	elif result == CalUncertainty.FAIL:
		_summary.text = "It was reading wrong, and you have set it right."
	elif result == CalUncertainty.INDETERMINATE:
		_summary.text = "Too close to call. It counts as a pass."
	if sensor.role == "standard" and record.has("certificate"):
		if was_adjusted:
			_summary.text += RecoveryChain.line("lost_before")
		elif result == CalUncertainty.FAIL:
			_summary.text += " Work done with it is recalled. See the phone."
	_finished_summary = _summary.text
	_finished_text = _result_label.text
	_finished_color = border_color
	_finished_budget = _recorded_budget(record)
	_show_finished()


## The budget the host recorded. Its terms are not recorded: they stay only if
## the shown budget came to the same U. A counted Hold the Reading score made
## the recorded U smaller by the operator's term alone: then the shown terms
## stay if they come to the recorded U with that term at the score's factor.
func _recorded_budget(record: Dictionary) -> Dictionary:
	if record["standard_id"] == "":
		return {}
	var budget: Dictionary = {
		"standard_id": record["standard_id"],
		"expanded_uncertainty": record["standard_uncertainty"],
		"tur": record["tur"],
		"acceptance_limit": record["acceptance_limit"],
		"refused": false,
		# "Marginal" is judged on the plain TUR, as the XP is; a steady hold's
		# smaller U is labelled as that (_standard_text).
		"clean": float(record.get("plain_tur", record["tur"])) >= CalUncertainty.tur_clean(),
		"steady_hold": float(record["tur"]) > float(record.get("plain_tur", record["tur"])),
		"plain_tur": float(record.get("plain_tur", record["tur"])),
	}
	var shown: Dictionary = _budget
	var score: int = int(record.get(MinigameScore.RECORD_KEY, MinigameScore.SKIPPED))
	if MinigameScore.is_graded(score) and shown.get("standard_id", "") == budget["standard_id"] \
			and MinigameScore.game_for(GameState, str(record.get("instrument_id", ""))) == MinigameScore.HOLD_THE_READING:
		var unit: DriftingSensor = GameState.get_sensor(str(record.get("instrument_id", "")))
		var standard: DriftingSensor = GameState.get_sensor(str(budget["standard_id"]))
		if unit != null and standard != null:
			shown = CalUncertainty.budget(unit, standard,
				float(shown.get("u_op", 0.0)) * MinigameScore.operator_factor(score), float(shown.get("u_robot", 0.0)),
				GameState.certificates.get(standard.instrument_id, {}))
	if shown.get("standard_id", "") == budget["standard_id"] \
			and is_equal_approx(shown["expanded_uncertainty"], budget["expanded_uncertainty"]):
		budget.merge(shown)
	return budget


## A finished result, with a trip to OIRM and the certificate as they are now.
func _show_finished() -> void:
	_result_label.text = _finished_text
	_summary.text = _finished_summary
	_paint_result(_finished_color)
	if GameState.at_oirm.has(_current_id):
		var sent: String = " Sent to OIRM, back on day %d." % GameState.at_oirm[_current_id]
		_result_label.text += sent
		_summary.text += sent
	_standard_label.text = _reference_text(_current_id, _finished_budget)
	_show_chain(_current_id)


func _on_send_pressed(chet: bool = false) -> void:
	var visit: int = _visit
	var sent: Dictionary
	if chet:
		sent = await FarmCommands.request(&"send_with_chet", [_current_id])
	else:
		sent = await FarmCommands.request(&"send_to_oirm", [_current_id])
	if _visit != visit:
		return
	if sent["ok"] and _calibrated:
		_show_finished()
		# A guest's count of what is away may lag.
		_send_button.disabled = true
		_chet_button.disabled = true
		return
	if sent["ok"]:
		_on_instrument_selected(_ids.find(_current_id))
		if get_viewport().gui_get_focus_owner() == null:
			_instrument_option.grab_focus()  # The button that sent it was hidden and shut on the way.
		return
	_show_refusal("NOT SENT: ", sent)


func _on_send_core_pressed() -> void:
	var visit: int = _visit
	# One core per press: a double click must not send two and pay two fees.
	_send_core_button.disabled = true
	var sent: Dictionary = await FarmCommands.request(&"send_ice_core", _core_quote)
	if _visit != visit:
		return
	if sent["ok"]:
		_show_send_core()
		_wire_focus()
		_result_label.text = "ICE CORE SENT: back on day %d (%s CR)." % [int(sent["return_day"]), SP811.integer(int(sent["fee"]))]
		_summary.text = _result_label.text
		_paint_result(DriftingSensor.band_color(DriftingSensor.Band.IN_BAND))
		return
	_show_send_core()
	_show_refusal("NOT SENT: ", sent)


func _on_master_audit_pressed() -> void:
	var visit: int = _visit
	_master_audit_button.disabled = true
	var err: String = await FarmCommands.request(&"ask_master_audit", [])
	if _visit != visit:
		return
	_show_master_audit()
	_wire_focus()
	if err == "":
		_result_label.text = "MASTER AUDIT BOOKED: starts day %s at 06:00." % SP811.integer(int(GameState.master_audit.get("start_day", 0)))
		_summary.text = _result_label.text
		_paint_result(DriftingSensor.band_color(DriftingSensor.Band.IN_BAND))
		return
	_show_refusal("NOT BOOKED: ", { "reason": err })


func _on_larder_crate_pressed() -> void:
	if _larder_busy:
		return
	var visit: int = _visit
	_larder_busy = true
	_larder_crate_button.disabled = true
	var err: String = await FarmCommands.request(&"larder_crate", [])
	_larder_busy = false
	if _visit != visit:
		if visible:
			_show_larder_crate()
		return
	_show_larder_crate()
	_wire_focus()
	if err == "":
		var crated: int = int(GameState.larder_state.get("crate_count", 0))
		if crated <= 0:
			crated = GameState.LARDER_COLONY_SIZE  # a guest before the host's state arrives
		_result_label.text = "CRATE SEALED: Lin crated %s Orbital Silk-Spinner spools." % SP811.integer(crated)
		_summary.text = _result_label.text
		_paint_result(DriftingSensor.band_color(DriftingSensor.Band.IN_BAND))
		return
	_show_refusal("NOT SEALED: ", { "reason": err })


## A refusal is no finding: amber, and the button stays for another try.
func _show_refusal(prefix: String, answer: Dictionary) -> void:
	_result_label.text = prefix + str(answer["reason"])
	_summary.text = str(answer["reason"]) if answer.get("no_answer", false) else _result_label.text
	_paint_result(DriftingSensor.band_color(DriftingSensor.Band.GUARDBAND))


func _show_as_found(sensor: DriftingSensor, value: float) -> void:
	var band: int = _bench_band(sensor, value)
	_found_value.text = sensor.format_value(value)
	_fit(_found_value)
	_found_band.text = DriftingSensor.band_label(band)
	_found_band.add_theme_color_override("font_color", DriftingSensor.band_color(band))
	_tint_card(_found_col, DriftingSensor.band_color(band))
	_found_meter.value = value
	_found_meter.show_needle = true


## Glitch Pack B: a web over the as-found, so none of it shows: not the number, the band,
## the card's edge or the needle.
func _show_webbed() -> void:
	_glitch_layer.web_id = _current_id
	_found_value.text = "--"
	_fit(_found_value)
	_found_band.text = "WEBBED" # [PLACEHOLDER]
	_found_band.add_theme_color_override("font_color", ScopeTheme.INK_MUTED)
	_tint_card(_found_col, ScopeTheme.GLASS_LINE)
	_found_meter.show_needle = false
	_found_meter.value = 0.0
	_calibrate_button.text = BenchGlitchLayer.BRUSH_TEXT


## Brushing is no adjustment and is logged nowhere: the row is read again, that is all.
func _brush_web() -> void:
	BenchGlitchLayer.brush(GameState, GameClock.get_day_index(), _current_id)
	_pick_again()
	if GameState.bench_problem(_current_id, GameState.local_player_id) == "":
		_summary.text = BRUSHED_SUMMARY
	_result_label.text = "%s\n%s" % [BenchGlitchLayer.BRUSHED_TEXT, _result_label.text]


## A web went away by itself (someone else calibrated the row): the row is read again, and
## what the result said stays above the new reading, so it can still be read.
func _web_went() -> void:
	var said: String = _result_label.text
	var summary: String = _summary.text
	var color: Color = _verdict
	_pick_again()
	if said != "" and not said.contains(BenchGlitchLayer.WEB_TEXT):
		_summary.text = summary
		_result_label.text = "%s\n%s" % [said, _result_label.text]
		_paint_result(color)


func _pick_again() -> void:
	var index: int = _ids.find(_current_id)
	if index >= 0:
		_on_row_picked(index)


## Bench colours follow the RSS acceptance limit, not the HUD's fixed ratio.
func _bench_band(sensor: DriftingSensor, value: float) -> int:
	match CalUncertainty.classify(value, sensor.mpe, _limit):
		CalUncertainty.PASS:
			return DriftingSensor.Band.IN_BAND
		CalUncertainty.INDETERMINATE:
			return DriftingSensor.Band.GUARDBAND
	return DriftingSensor.Band.OUT_OF_TOLERANCE


func _last_record_text(instrument_id: String) -> String:
	_paint_result(ScopeTheme.INK)
	var sensor: DriftingSensor = GameState.get_sensor(instrument_id)
	var today: int = GameClock.get_day_index()
	var usage: String = GameState.gauge_usage_words(sensor)
	var due: String = (sensor.overdue_words(today) if sensor.is_overdue(today)
		else "Due %s (every %s%s)" % [sensor.due_words(), Shuttle.days_text(str(sensor.cal_interval_days)),
			"" if usage == "" else ", " + usage])
	if GameState.is_tagged(instrument_id):
		due += "\nTagged %s. A traceable calibration takes the tag off." % TagOut.TAG
	var record: Dictionary = GameState.last_cal_records.get(instrument_id, {})
	if record.is_empty():
		return "No calibration on record. " + due
	var verdict: String = str(record.get("result", "pass" if record["as_found_in_tolerance"] else "fail")).to_upper()
	if record.get("suspect", false):
		verdict += ", SUSPECT (recalled)"
	elif record.get("standard_overdue", false):
		verdict += ", STANDARD OVERDUE: NOT TRACEABLE"
	elif record.get("standard_problem", "") != "":
		verdict += ", STANDARD %s: NOT TRACEABLE" % str(record["standard_problem"]).to_upper()
	elif not record.get("traceable", true):
		verdict += ", NO STANDARD"
	var grade: String = MinigameScore.grade_line(record)
	return "Last calibration: day %d by %s%s, as-found %s (%s).%s %s" % [
		record["day"], GameState.record_performer_name(record),
		FormC1.signed_text(GameState, record, "bench_signed"), sensor.format_value(record["as_found"] as float),
		verdict, " " + grade + "." if grade != "" else "", due]


## The standard used and the chain; for a standard its own certificate first.
func _reference_text(instrument_id: String, budget: Dictionary) -> String:
	var text: String = _standard_text(instrument_id, budget)
	if GameState.has_skill_unlock("budget_view"):
		text += _budget_text(instrument_id, budget)
	return _certificate_text(instrument_id) + "\n" + text if _is_standard(instrument_id) else text


## The terms of U, once the Uncertainty skill shows them. "" if not known.
func _budget_text(instrument_id: String, budget: Dictionary) -> String:
	if not budget.has("u_spec"):
		return ""
	var sensor: DriftingSensor = GameState.get_sensor(instrument_id)
	return "\nU combines these standard uncertainties and multiplies the result by k = %s:\nstandard's spec %s, standard's certificate %s, display resolution %s, operator %s" % [
		SP811.number(budget["k"], 0), _unsigned_precise(sensor, budget["u_spec"]), _unsigned_precise(sensor, budget["u_cert"]),
		_unsigned_precise(sensor, budget["u_res"]), _unsigned_precise(sensor, budget["u_op"])]


## "Standard: Pavonis Indexworks PX-1 Rotary Table   U ±0.0x°   TUR 47:1   Limit ±0.9x°"
func _standard_text(instrument_id: String, budget: Dictionary) -> String:
	if budget.is_empty():
		return "No reference standard for this instrument."
	var sensor: DriftingSensor = GameState.get_sensor(instrument_id)
	var tur: float = budget["tur"]
	var tur_note: String = "REFUSED, under %s:1" % SP811.number(CalUncertainty.tur_floor(), 0) if budget["refused"] \
		else ("" if budget["clean"] else "marginal, under %s:1" % SP811.number(CalUncertainty.tur_clean(), 0))
	# A counted Hold the Reading score: the U and TUR are the steady-hold
	# figures, and say so. The limit (and the verdict) are the plain budget's,
	# and "marginal" is said of the plain TUR, which is then shown too.
	if budget.get("steady_hold", false):
		tur_note = STEADY_HOLD_NOTE if tur_note == "" else STEADY_HOLD_MARGINAL % [
			STEADY_HOLD_NOTE, SP811.number(budget.get("plain_tur", tur), 1), SP811.number(CalUncertainty.tur_clean(), 0)]
	return "Standard: %s   U ±%s   TUR %s:1%s   Limit ±%s" % [
		GameState.instrument_name(budget["standard_id"], true),
		_unsigned_precise(sensor, budget["expanded_uncertainty"]),
		SP811.number(tur, 1), " (%s)" % tur_note if tur_note != "" else "",
		_unsigned_precise(sensor, budget["acceptance_limit"])]


## Keep at least two significant figures even for the smallest uncertainty terms.
func _unsigned_precise(sensor: DriftingSensor, value: float) -> String:
	if not is_finite(value):
		return "--"
	var places: int = maxi(3, 1 - floori(log(absf(value)) / log(10.0))) if value != 0.0 else 3
	return sensor.format_value(value, places).trim_prefix("+")


func _unsigned(sensor: DriftingSensor, value: float) -> String:
	return sensor.format_value(value).trim_prefix("+")


## A long unit, like percentage points, gets a smaller size so the number fits its panel.
func _fit(label: Label) -> void:
	var big: int = LONG_VALUE_SIZE if label.text.length() > LONG_VALUE_CHARS else BIG_VALUE_SIZE
	if not _details.visible:
		big += 25
	# Both cards must still fit when the host returns a long unit.
	var width: float = (minf(get_viewport_rect().size.x - 32.0, 1280.0) - 140.0) * 0.5
	label.remove_theme_font_override(&"font")
	var font: Font = label.get_theme_font(&"font")
	if big > BIG_VALUE_SIZE and font is FontVariation and label.text.length() > LONG_VALUE_CHARS:
		var snug: FontVariation = font.duplicate() as FontVariation
		snug.spacing_glyph = -2
		label.add_theme_font_override(&"font", snug)
		font = snug
	while big > 20 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > width:
		big -= 2
	label.add_theme_font_size_override(&"font_size", big)
