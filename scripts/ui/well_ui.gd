class_name WellUI
extends CanvasLayer
## The drill rig screen at the Marmalade Patch well (slice 384): the well gauge, the rig's
## state, and a button for each job the rules allow now. Everything shown comes from
## WellRig.view, so a guest sees what the host sees and never the gauge's offset. Left and
## right turn the valve. Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"well_screen"
const PAPER := Color("#fff1d3")
const INK := ScopeTheme.CARD_INK
## The screen stays open this far past the rig's own reach, so a step aside doesn't shut it.
const REACH_SLACK: float = 1.0
const BODY: int = 24
const SMALL: int = 22
## The jobs in the order their buttons stand: [legal key, line key]. `_job` says what each asks the host.
const JOBS: Array = [
	["setup", "ui_setup"],
	["bolt", "ui_bolt"],
	["check", "ui_check"],
	["trim", "ui_trim"],
	["listen", "ui_listen"],
	["push", "ui_push"],
	["pipe", "ui_pipe"],
	["reset", "ui_reset"],
	["lean", "ui_lean"],
	["take_drill", "ui_take_drill"],
	["take_valve", "ui_take_valve"],
	["let_go", "ui_let_go"],
]
## Letting go is asked again this often, this many times, while an earlier job is still out [PLACEHOLDER].
const LET_GO_S: float = 0.25
const LET_GO_TRIES: int = 40

var _blocked_before: bool
var _focus_before: Control
var _closing := false
var _busy := false
var _panel := PanelContainer.new()
var _header := HBoxContainer.new()
var _column := VBoxContainer.new()
var _body := HBoxContainer.new()
var _message := PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _stops: Array[Button] = []
var _close: Button
var _dial: PressureDial
## The valve's notch when the drill hand last felt the rod (-1: that isn't the line shown). The
## feel is old once the valve turns.
var _felt_at := -1
## A press of Take is out: closing now must still let go of what the host is about to give.
var _taking := false
## The last view shown (tests read it).
var shown: Dictionary = {}


static func line(key: String) -> String:
	return WellRig.line(key)


## Where the rig is worked from: its site, or the staked seam before it stands.
static func spot() -> Vector2:
	var state: Dictionary = GameState.well_state
	if WellRig.has_rig(state):
		return Vector2(float(state.site[0]), float(state.site[1]))
	return WellRig.seam_of(GameState)


## "" when the local player stands on foot by the rig (or the seam), or why not.
static func reach_problem(slack: float = 0.0) -> String:
	var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if not at.is_finite():
		return line("on_foot")
	var where: Vector2 = spot()
	if not where.is_finite() or at.distance_to(where) > WellRig.REACH_M + slack:
		return line("too_far")
	return ""


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree := from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem() != "":
		return false
	var screen := WellUI.new()
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(screen)
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.05, 0.08, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	var style := PlanBoardUI._panel_style()
	style.bg_color = Color("#243337")
	style.border_color = ScopeTheme.ENAMEL_LIP
	_panel.add_theme_stylebox_override(&"panel", style)
	shade.add_child(_panel)
	_panel.add_child(_column)
	_column.add_child(_header)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override(&"separation", 18)
	_column.add_child(_body)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 12)
	_column.add_child(footer)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_message)
	_close = PlanBoardUI._button(line("ui_close"))
	_close.add_theme_font_size_override(&"font_size", BODY)
	_close.custom_minimum_size = Vector2(170, 52)
	_close.set_meta(&"station_key", "close")
	_close.pressed.connect(close)
	footer.add_child(_close)
	get_viewport().size_changed.connect(_fit)
	GameState.well_changed.connect(_changed)
	CoopSession.player_joined.connect(_changed.unbind(1))  # The stations come and go with friends.
	CoopSession.player_left.connect(_changed.unbind(1), CONNECT_DEFERRED)
	_fit()
	_refresh()


func _fit() -> void:
	var extent := get_viewport().get_visible_rect().size
	# Larger text leaves fewer units: close up the edges so the fullest page still fits.
	(_panel.get_theme_stylebox(&"panel") as StyleBoxFlat).set_content_margin_all(10 if _tight() else 18)
	_column.add_theme_constant_override(&"separation", 6 if _tight() else 12)
	_panel.size = Vector2(minf(1400, extent.x - 24), minf(860, extent.y - 24))
	_panel.position = (extent - _panel.size) * 0.5
	if is_instance_valid(_dial):
		_dial.custom_minimum_size = Vector2.ONE * _dial_side()


func _tight() -> bool:
	return get_viewport().get_visible_rect().size.y < 900.0


func _dial_side() -> float:
	return clampf(_panel.size.y - 200.0, 260.0, 560.0)


## Two-player drilling: whoever leaves the screen lets go of their station. An earlier job may
## still be out, so it is asked again until the host has it (or the player is back at the rig).
## `taking`: the host may not have given the station yet, so an empty hand here proves nothing.
static func _let_go(tree: SceneTree, taking: bool = false) -> void:
	for i: int in LET_GO_TRIES:
		var open := tree.get_first_node_in_group(GROUP) as WellUI
		if open != null:
			open._taking = open._taking or taking  # Back at the rig: that screen lets go when it closes.
			return
		if not taking and WellRig.station_held(GameState, GameState.local_player_id) == "":
			return
		var answer: Variant = await FarmCommands.request(&"well_station", [""])
		if answer is Dictionary and answer.get("ok", false):
			return
		await tree.create_timer(LET_GO_S).timeout


func _exit_tree() -> void:
	remove_from_group(GROUP)
	if _taking or WellRig.station_held(GameState, GameState.local_player_id) != "":
		_let_go(get_tree(), _taking)
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


func _process(_delta: float) -> void:
	if reach_problem(REACH_SLACK) != "":
		close()


func _changed() -> void:
	if _busy:
		return
	if bool(shown.get("crewed", false)) and not WellRig.crewed(GameState) and (bool(shown.run) or _felt_at >= 0):
		_felt_at = -1  # A hand is gone, and the kick the drill hand felt with it.
		_message.text = PlayerText.glue(line("ui_crew_off"))
	elif _felt_at >= 0 and _felt_at != int(GameState.well_state.get("valve", 0)):
		_felt_at = -1
		_message.text = PlayerText.glue(line("ui_feel_old"))
	_refresh()


func _clear(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var focused := get_viewport().gui_get_focus_owner()
	var key: String = focused.get_meta(&"station_key", "") if focused != null else ""
	var index := PadPlace.button_index(_stops, focused)
	_clear(_header)
	_clear(_body)
	_stops.clear()
	_dial = null
	var was_run: bool = bool(shown.get("run", false))
	var was_crewed: bool = bool(shown.get("crewed", false))
	var held: String = shown.get("station", "")
	var view: Dictionary = WellRig.view(GameState, GameState.local_player_id)
	shown = view
	var title := _text(_header, line("ui_title"), 30, ScopeTheme.INK)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	if bool(view.crewed) and view.station == WellRig.DRILL:
		var back := _card(_body)
		_text(back, line("ui_back"), 30)
		(back.get_parent() as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		_dial = PressureDial.new()
		_dial.name = "Dial"
		_dial.unit = line("ui_kpa")
		_dial.custom_minimum_size = Vector2.ONE * _dial_side()
		_dial.set_reading(float(view.dial) if view.rig else 0.0, float(view.band_lo), float(view.band_hi), float(view.ref))
		_body.add_child(_dial)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override(&"separation", 6 if _tight() else 10)
	_body.add_child(side)
	var card := _card(side)
	for said: String in status_lines(view):
		_text(card, said)
	var jobs := GridContainer.new()
	jobs.columns = 2
	jobs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jobs.add_theme_constant_override(&"h_separation", 10)
	jobs.add_theme_constant_override(&"v_separation", 6 if _tight() else 10)
	side.add_child(jobs)
	var legal: Array = view.legal
	if "valve" in legal:
		_button(jobs, "valve_down", line("ui_valve_down"), _turn.bind(-1), int(view.valve) <= 0)
		_button(jobs, "valve_up", line("ui_valve_up"), _turn.bind(1), int(view.valve) >= int(view.valve_max))
	for job: Array in JOBS:
		if job[0] in legal:
			_button(jobs, job[0], _caption(job, view), _job.bind(job[0]))
	if bool(view.run) and not was_run and key == "lean":
		key = "listen"  # Not Finish: a second press of Start must not end the section.
	elif was_crewed and not bool(view.crewed) and view.station == WellRig.DRILL and focused != _close:
		key = "let_go"  # Not Finish or Feel, which now drill alone and cost more: the valve hand is gone.
	elif key.begins_with("take_") and view.station != "":
		key = str(_stops[0].get_meta(&"station_key"))  # Not Let go, which now stands in its place.
	elif view.station == "" and focused != _close and (key == "let_go" or held != ""):
		# Let go, walked off, or the friend left the game: not a job, which would now be done alone.
		key = "take_drill" if "take_drill" in legal else "take_valve"
	var target: Button = _close
	var crewing: bool = key == "let_go" or key.begins_with("take_")  # Gone with the friends: Close, not a job.
	if focused != _close and not _stops.is_empty() and not crewing:
		target = _stops[clampi(index, 0, _stops.size() - 1)]
		if target.get_meta(&"station_key", "") == "reset":
			target = _close  # Only a finger already on Reset stays there: it throws the hole away.
	for button: Button in _stops:
		if button.get_meta(&"station_key", "") == key:
			target = button
	_stops.append(_close)
	target.grab_focus()


## A job's button text. In a crew the drill hand feels the rod, and the push finishes the section.
static func _caption(job: Array, view: Dictionary) -> String:
	if bool(view.crewed) and job[0] == "listen":
		return line("ui_feel")
	if bool(view.run) and job[0] == "push":
		return line("ui_finish")
	return line(job[1])


## Who stands where, or the offer when a friend is here. Nothing alone.
static func crew_lines(view: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if not bool(view.get("friends", false)) or not bool(view.rig) or view.stage == "done":
		return out
	if view.drill == "" and view.valve_hand == "":
		out.append(line("ui_crew_offer"))
		return out
	for at: Array in [["ui_on_drill", view.drill], ["ui_on_valve", view.valve_hand]]:
		var who: String = line("ui_nobody")
		if at[1] != "":
			who = line("ui_you") if at[1] == GameState.local_player_id else CoopUI.player_name(at[1])
		out.append(line(at[0]) % who)
	if bool(view.run):
		out.append(line({ WellRig.DRILL: "ui_run_drill", WellRig.VALVE: "ui_run_valve" }.get(view.station, "ui_run_watch")))
	return out


## The status card's lines for `view`, in order.
static func status_lines(view: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if not bool(view.rig):
		out.append(line("ui_stage_none"))
		return out
	out.append(line("ui_stage_%s" % view.stage))
	out.append(line("ui_band") % [SP811.number(view.band_lo, 0), SP811.number(view.band_hi, 0)])
	out.append(line("ui_sections") % [view.pipes, view.sections])
	out.append(line("ui_mud") % [view.mud, view.mud_max])
	out.append(line("ui_valve") % [view.valve, view.valve_max])
	out.append(line("ui_tries") % [view.tries, view.burps, view.cracks])
	if not bool(view.wd1):
		out.append(line("ui_no_wd1"))
	elif float(view.ref) >= 0.0:
		out.append(line("ui_ref") % SP811.number(view.ref, 2))
	out.append_array(crew_lines(view))
	return out


func _card(parent: Control, color: Color = PAPER) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(color, ScopeTheme.ENAMEL_LIP, 2, 10, 14))
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	panel.add_child(column)
	return column


func _text(parent: Control, said: String, size: int = BODY, color: Color = INK) -> Label:
	var label := PlanBoardUI._label(PlayerText.glue(said), color, size)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, action: Callable, locked: bool = false) -> Button:
	var button := PlanBoardUI._button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", BODY)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 56
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override(&"font_disabled_color", ScopeTheme.CARD_INK_MUTED)
	button.set_meta(&"station_key", key)
	parent.add_child(button)
	button.disabled = locked
	if not locked:
		_stops.append(button)
		button.pressed.connect(action)
	return button


## A button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	for button: Button in _stops:
		if button.get_meta(&"station_key", "") == key:
			return button
	return null


func _turn(by: int) -> void:
	if not "valve" in (shown.get("legal", []) as Array):
		return
	var notch: int = clampi(int(shown.valve) + by, 0, int(shown.valve_max))
	if notch != int(shown.valve) and _begin():
		_settle(await FarmCommands.request(&"well_valve", [notch]))


## What a reply says: the host's line, or a refusal's reason.
static func said_by(answer: Variant) -> String:
	if answer is Dictionary:
		return str(answer.get("line", answer.get("reason", "")))
	return str(answer)


## Locks the buttons while the host answers. False when a job is already out or the screen is closing.
func _begin() -> bool:
	if _busy or _closing:
		return false
	_busy = true
	for button: Button in _stops:
		button.disabled = button != _close
	return true


## Shows the host's reply and puts the buttons back to what is legal now.
func _settle(answer: Variant, was_take: bool = false) -> void:
	if _closing or not is_inside_tree():
		return
	_busy = false
	if was_take:
		_taking = false  # Another job's answer says nothing of a Take that is still on its way.
	_felt_at = -1
	if said_by(answer) in [line("feel_low"), line("feel_in"), line("feel_high")]:
		_felt_at = int(answer.view.valve)  # The host's notch: this screen's copy may be a moment behind.
	_message.text = PlayerText.glue(said_by(answer))
	_refresh()


## What the screen showed, for a job that must not act on a changed well: [valve, pipes, depth].
func _seen() -> Array:
	return [int(shown.get("valve", 0)), int(shown.get("pipes", 0)), int(shown.get("depth", 0))]


## One job's button. Each job asks the host by its own name (test_farm_commands greps for the literals).
func _job(key: String) -> void:
	if not _begin():
		return
	var answer: Variant
	_taking = _taking or key.begins_with("take_")  # An earlier screen's Take may still be out.
	match key:
		"setup":
			answer = await FarmCommands.request(&"well_setup", [])
		"bolt":
			answer = await FarmCommands.request(&"well_bolt", [])
		"check":
			answer = await FarmCommands.request(&"well_check", [])
		"trim":
			answer = await FarmCommands.request(&"well_trim", [])
		"listen":
			answer = await FarmCommands.request(&"well_listen", [bool(shown.get("crewed", false))])
		"push":
			answer = await FarmCommands.request(&"well_push", _seen() + [bool(shown.get("run", false))])
		"pipe":
			answer = await FarmCommands.request(&"well_pipe", [])
		"reset":
			answer = await FarmCommands.request(&"well_reset", _seen())
		"lean":
			answer = await FarmCommands.request(&"well_lean", _seen())
		"take_drill":
			answer = await FarmCommands.request(&"well_station", [WellRig.DRILL])
		"take_valve":
			answer = await FarmCommands.request(&"well_station", [WellRig.VALVE])
		"let_go":
			answer = await FarmCommands.request(&"well_station", [""])
		_:
			answer = "No such job."
	_settle(answer, key.begins_with("take_"))


# --- Keys and pad -----------------------------------------------------------------

var _stick_push := Controls.Stick.new()


func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event):
		return
	get_viewport().set_input_as_handled()
	if _stick_push.repeat(event):
		return
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	if event.is_action_pressed(&"ui_left"):
		_turn(-1)
		return
	if event.is_action_pressed(&"ui_right"):
		_turn(1)
		return
	var focused := get_viewport().gui_get_focus_owner() as Button
	var direction := 0
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and _busy:
		_close.grab_focus()  # The only button that works until the answer comes.
	elif direction != 0:
		_stops[posmod(_stops.find(focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
