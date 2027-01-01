class_name LoomUI
extends Control
## The lab console for resuming a rover and opening the robot card editor.

const GATE: String = GameState.LOOM_GATE
## How often (seconds) the bench rows re-read their refusal reasons while open; the
## signals below refresh them at once on any change.
const BENCH_REFRESH_S: float = 0.5
## DRIVE and CALIBRATE are as wide as each other [PLACEHOLDER].
const KEY_WIDE: float = 120.0

var robots_ui: RobotsUI
var bench_ui: CalBenchUI
## Set while the card editor or bench was opened from here and not yet closed.
var _returning: bool = false
var _shell: DomeShell
var _rows: VBoxContainer
var _bench_rows: VBoxContainer
var _close_button: Button
var _robots_button: Button
var _drive_buttons: Dictionary[String, Button] = {}
var _status_labels: Dictionary[String, Label] = {}
var _status_chips: Dictionary[String, PanelContainer] = {}
var _bench_buttons: Dictionary[String, Button] = {}
var _bench_labels: Dictionary[String, Label] = {}
var _bench_chips: Dictionary[String, PanelContainer] = {}
var _bench_note: Label
var _bench_age: float = 0.0
## The bench row handed to the bench; focus goes back to it on return.
var _bench_return_id: String = ""
var _draft_stops: Dictionary[String, Array] = {}
var _stop_buttons: Dictionary[String, Dictionary] = {}
var _route_start_buttons: Dictionary[String, Button] = {}
var _route_clear_buttons: Dictionary[String, Button] = {}
var _route_draft_labels: Dictionary[String, Label] = {}
var _route_note: Label


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	_shell = DomeShell.new(self, "LOOM", DomeShell.WIDE, &"wheel", PaperTheme.PEACH)
	var rovers: VBoxContainer = DomeShell.card(_shell.body, PaperTheme.PEACH)
	_route_note = _headed(rovers, "ROVERS", &"wheel", PaperTheme.PEACH)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 8)
	rovers.add_child(_rows)
	var benches: VBoxContainer = DomeShell.card(_shell.body, PaperTheme.BLUE)
	_bench_note = _headed(benches, "BENCHES", &"balance", PaperTheme.BLUE)
	_bench_rows = _shell.list(benches, 0.18, 260.0)
	_robots_button = DomeShell.key("PROGRAM ROBOTS")
	_robots_button.pressed.connect(_open_robots)
	DomeShell.card(_shell.body, PaperTheme.HONEY).add_child(DomeShell.row(DomeShell.head("ROBOTS", &"wrench", PaperTheme.HONEY), [_robots_button]))
	_close_button = _shell.close
	_close_button.pressed.connect(hide)
	GameState.routes_changed.connect(_on_routes_changed)
	GameState.calibration_recorded.connect(_on_benches_changed.unbind(1))  # carries the record
	GameState.upgrades_changed.connect(_on_benches_changed)
	GameState.oirm_changed.connect(_on_benches_changed)
	GameState.drift_exposure_changed.connect(_on_benches_changed)
	GameState.quests_changed.connect(_on_benches_changed)
	GameState.robots_changed.connect(_on_benches_changed)
	hide()


## A card's heading with its note beside it: on a low screen there is no line to spare under the rows.
func _headed(card: VBoxContainer, heading: String, picture: StringName, color: Color) -> Label:
	var title: Label = DomeShell.head(heading, picture, color)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	var note: Label = ScopeTheme.label("", PaperTheme.WARN, 16)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	row.add_child(note)
	card.add_child(row)
	return note


func open() -> void:
	_returning = false
	_route_note.text = ""
	_bench_note.text = ""
	_shell.fit()
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_drive_buttons.clear()
	_status_labels.clear()
	_status_chips.clear()
	_stop_buttons.clear()
	_route_start_buttons.clear()
	_route_clear_buttons.clear()
	_route_draft_labels.clear()
	for id: String in _rover_ids():
		if _rows.get_child_count() > 0:
			_rows.add_child(HSeparator.new())
		_status_labels[id] = ScopeTheme.label("", PaperTheme.INK, 18)
		_status_chips[id] = DomeShell.chip("", DomeShell.OFF)
		var drive: Button = DomeShell.primary(DomeShell.key("DRIVE"))
		drive.custom_minimum_size.x = KEY_WIDE
		drive.pressed.connect(_drive.bind(id))
		_drive_buttons[id] = drive
		_rows.add_child(DomeShell.row(_status_labels[id], [_status_chips[id], drive]))
		if id != GameState.TUNNEL_ROVER:
			_add_route_controls(id)
	_rebuild_benches()
	_refresh()
	show()
	var back_id: String = _bench_return_id
	_bench_return_id = ""
	if _bench_buttons.has(back_id) and not _bench_buttons[back_id].disabled:
		_bench_buttons[back_id].grab_focus()
	else:
		_grab_fallback()


## Focus goes to the first enabled DRIVE, else the first enabled bench CALIBRATE, else
## PROGRAM ROBOTS: the one order for opening and for a focused button going disabled.
func _grab_fallback() -> void:
	for button: Button in _drive_buttons.values():
		if not button.disabled:
			button.grab_focus()
			return
	for button: Button in _bench_buttons.values():
		if not button.disabled:
			button.grab_focus()
			return
	_robots_button.grab_focus()


func _on_routes_changed() -> void:
	if visible:
		_refresh()


## Rows are rebuilt only when the instrument list changed; otherwise they are updated in
## place so a focused CALIBRATE keeps focus.
func _on_benches_changed() -> void:
	if not visible:
		return
	var focused: String = ""
	for id: String in _bench_buttons:
		if _bench_buttons[id].has_focus():
			focused = id
	var rebuilt: bool = _bench_buttons.keys() != bench_instrument_ids()
	if rebuilt:
		_rebuild_benches()
	_refresh()
	if rebuilt and focused != "":
		if _bench_buttons.has(focused) and not _bench_buttons[focused].disabled:
			_bench_buttons[focused].grab_focus()
		else:
			_grab_fallback()


func _process(delta: float) -> void:
	if not visible:
		return
	_bench_age += delta
	_refresh(_bench_age >= BENCH_REFRESH_S)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		hide()
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func _rover_ids() -> Array[String]:
	var player: String = GameState.local_player_id
	var ids: Array[String] = [GameState.rover_for(player)]
	if not FarmCommands.guest and GameState.can_drive_rover(GameState.local_player_id, GameState.TUNNEL_ROVER):
		ids.append(GameState.TUNNEL_ROVER)
	return ids


func _drive_problem(id: String, who: String) -> String:
	if GameState.rover_is_away(id):
		return "Rover is away."
	if who != "" and who != GameState.local_player_id:
		return "%s is driving." % CoopUI.player_name(who)
	if id == GameState.TUNNEL_ROVER and TunnelRecall.closed(GameClock.elapsed_days):
		return TunnelRecall.text("closed_text")
	if FastTravel.pending or SceneSwitcher.is_airlock_pending() or SceneSwitcher.is_busy():
		return "A scene change is in progress."
	var path: String = drive_path(id, GameState.rover_zone)
	var here: String = SceneSwitcher._scene_path_now()
	if path != "" and here == path:
		return "Already here."
	# Driving leaves through the dome airlock: from the farm or a zone (the phone Loom)
	# there is no airlock to take, so the trip home and out again is not skipped.
	if here != SceneSwitcher.DOME_SCENE and here != "":
		return "Drive from the dome console."
	return ""


func _refresh(with_benches: bool = true) -> void:
	for id: String in _drive_buttons:
		var tunnel: bool = id == GameState.TUNNEL_ROVER
		var rover_name: String = "Field rover" if tunnel else "Your rover"
		var zone: String = "Farm"
		if tunnel or GameState.rover_is_away(id):
			zone = str(ZoneData.zone(StringName(GameState.rover_zone)).get("name", "—"))
		var who: String = CoopRovers.driver(id)
		var driver_name: String = "Idle" if who == "" else CoopUI.player_name(who)
		var availability: String = "Away" if GameState.rover_is_away(id) else "Present"
		var problem: String = _drive_problem(id, who)
		var status: Label = _status_labels[id]
		var line: String = "%s  ·  %s  ·  %s  ·  Driver: %s  ·  Lag ×%s" % [
			rover_name, zone, availability, driver_name, SP811.number(GameState.get_relay_lag_multiplier(), 2)]
		if GameState.relay_silk_word() != "":
			line += "  ·  Silk: %s" % GameState.relay_silk_word()
		if not tunnel:
			var route_parts: Array[String] = []
			if GameState.rover_routes.has(id):
				var route: Dictionary = GameState.rover_routes[id]
				var stops: Array = route["stops"]
				var idx: int = clampi(int(route["index"]), 0, stops.size() - 1)
				route_parts.append("Autopilot: -> %s (%d/%d)" % [RoverAutopilot.stop_name(str(stops[idx])), idx + 1, stops.size()])
			var flare_reason: String = GameState.autopilot_flare_reason()
			if flare_reason != "":
				route_parts.append(flare_reason)
			if not route_parts.is_empty():
				line += "\n" + "  ·  ".join(route_parts)
		if problem != "":
			line += "\n" + problem
		if status.text != line:
			status.text = line
		if GameState.rover_is_away(id):
			DomeShell.set_chip(_status_chips[id], "AWAY", DomeShell.OFF)
		elif who != "":
			DomeShell.set_chip(_status_chips[id], "IN USE", DomeShell.CARE)
		elif GameState.rover_routes.has(id):
			DomeShell.set_chip(_status_chips[id], "ON ROUTE", DomeShell.GOOD)
		else:
			DomeShell.set_chip(_status_chips[id], "READY" if problem == "" else "PARKED", DomeShell.GOOD if problem == "" else DomeShell.OFF)
		var button: Button = _drive_buttons[id]
		var had_focus: bool = button.has_focus()
		button.disabled = problem != ""
		if button.disabled and had_focus:
			_grab_fallback()
		if not tunnel and _route_start_buttons.has(id):
			_refresh_route_controls(id, who)
	if with_benches:
		_refresh_benches()


## Instruments listed in the Loom's Benches section: the same units and standards
## CalBenchUI lists (bench_unit_ids() + standard_ids()).
static func bench_instrument_ids() -> Array[String]:
	return GameState.bench_unit_ids() + GameState.standard_ids()


func _rebuild_benches() -> void:
	for child: Node in _bench_rows.get_children():
		_bench_rows.remove_child(child)
		child.queue_free()
	_bench_buttons.clear()
	_bench_labels.clear()
	_bench_chips.clear()
	for id: String in bench_instrument_ids():
		_bench_labels[id] = ScopeTheme.label("", PaperTheme.INK, 18)
		_bench_chips[id] = DomeShell.chip("", DomeShell.OFF)
		var btn: Button = DomeShell.key("CALIBRATE")
		btn.custom_minimum_size.x = KEY_WIDE
		btn.pressed.connect(_calibrate.bind(id))
		_bench_buttons[id] = btn
		_bench_rows.add_child(DomeShell.row(_bench_labels[id], [_bench_chips[id], btn]))


func _refresh_benches() -> void:
	_bench_age = 0.0
	var today: int = GameClock.get_day_index()
	for id: String in _bench_buttons:
		var sensor: DriftingSensor = GameState.get_sensor(id)
		var problem: String = GameState.bench_problem(id, GameState.local_player_id)
		var due: String = ""
		if sensor != null:
			due = sensor.overdue_words(today) if sensor.is_overdue(today) else "Due " + sensor.due_words()
		var line: String = "%s  ·  %s" % [GameState.instrument_name(id, true), due]
		if GameState.is_tagged(id):
			line += "  ·  tagged %s, calibrating takes the tag off" % TagOut.TAG
		if problem != "":
			line += "  ·  " + problem
		var label: Label = _bench_labels[id]
		if label.text != line:
			label.text = line
		var late: bool = sensor != null and sensor.is_overdue(today)
		if GameState.is_tagged(id):
			DomeShell.set_chip(_bench_chips[id], "TAGGED OUT", DomeShell.BAD)
		elif problem != "":
			DomeShell.set_chip(_bench_chips[id], "NOT NOW", DomeShell.OFF)
		else:
			DomeShell.set_chip(_bench_chips[id], "OVERDUE" if late else "READY", DomeShell.CARE if late else DomeShell.GOOD)
		var btn: Button = _bench_buttons[id]
		var had_focus: bool = btn.has_focus()
		btn.disabled = problem != ""
		if btn.disabled and had_focus:
			_grab_fallback()


## Hands the instrument to the bench (the full bench UI and its game): the Loom is no
## bypass of it. Refused with the host's own reason, or when no bench is wired.
func _calibrate(id: String) -> void:
	if id not in bench_instrument_ids():
		return
	if bench_ui == null:
		_bench_note.text = "No bench is wired to this Loom."
		return
	var problem: String = GameState.bench_problem(id, GameState.local_player_id)
	if problem != "":
		_bench_note.text = problem
		return
	_bench_note.text = ""
	# The visit is for the listed instruments only: no job rows from the Loom.
	bench_ui.instruments_only = true
	bench_ui.open(id)
	if not bench_ui.visible:
		bench_ui.instruments_only = false
		return
	# Only now the Loom steps aside, and comes back when this bench visit closes.
	hide()
	_returning = true
	_bench_return_id = id
	bench_ui.closed.connect(_on_bench_closed, CONNECT_ONE_SHOT)


func _on_bench_closed() -> void:
	if bench_ui != null:
		bench_ui.instruments_only = false
	if _returning and is_inside_tree():
		open()


func _add_route_controls(id: String) -> void:
	if not _draft_stops.has(id):
		var initial: Array = []
		if GameState.rover_routes.has(id):
			initial.assign(GameState.rover_routes[id]["stops"])
		_draft_stops[id] = initial
	var stops_row := HFlowContainer.new()
	stops_row.add_theme_constant_override(&"h_separation", 6)
	stops_row.add_theme_constant_override(&"v_separation", 6)
	_rows.add_child(stops_row)
	var per_stop: Dictionary = {}
	for stop: Dictionary in RoverAutopilot.stops():
		var stop_id: String = str(stop["id"])
		var btn: Button = DomeShell.key("+ %s" % str(stop["name"]))
		btn.pressed.connect(_pick_stop.bind(id, stop_id))
		stops_row.add_child(btn)
		per_stop[stop_id] = btn
	_stop_buttons[id] = per_stop
	_route_draft_labels[id] = ScopeTheme.label("", PaperTheme.MUTED, 16)
	_route_start_buttons[id] = DomeShell.key("START")
	_route_start_buttons[id].pressed.connect(_start_route.bind(id))
	_route_clear_buttons[id] = DomeShell.key("CLEAR")
	_route_clear_buttons[id].pressed.connect(_clear_route.bind(id))
	_rows.add_child(DomeShell.row(_route_draft_labels[id], [_route_start_buttons[id], _route_clear_buttons[id]]))


func _refresh_route_controls(id: String, who: String) -> void:
	var draft: Array = _draft_stops.get(id, [])
	var draft_label: Label = _route_draft_labels[id]
	if draft.is_empty():
		draft_label.text = "Route: pick %d-%d stops" % [RoverAutopilot.MIN_STOPS, RoverAutopilot.MAX_STOPS]
	else:
		var names: Array[String] = []
		for stop_id: Variant in draft:
			names.append(RoverAutopilot.stop_name(str(stop_id)))
		draft_label.text = "Route: " + " -> ".join(names)
	var away: bool = GameState.rover_is_away(id)
	var driven: bool = who != ""
	var full: bool = draft.size() >= RoverAutopilot.MAX_STOPS
	var start_btn: Button = _route_start_buttons[id]
	var clear_btn: Button = _route_clear_buttons[id]
	var lost_focus: bool = false
	for stop_id: String in _stop_buttons[id]:
		var btn: Button = _stop_buttons[id][stop_id]
		var now_off: bool = full or away
		lost_focus = lost_focus or (now_off and not btn.disabled and btn.has_focus())
		btn.disabled = now_off
	var start_off: bool = draft.size() < RoverAutopilot.MIN_STOPS or away or driven
	lost_focus = lost_focus or (start_off and not start_btn.disabled and start_btn.has_focus())
	start_btn.disabled = start_off
	var clear_off: bool = draft.is_empty() and not GameState.rover_routes.has(id)
	lost_focus = lost_focus or (clear_off and not clear_btn.disabled and clear_btn.has_focus())
	clear_btn.disabled = clear_off
	if lost_focus:
		# Stay in this rover's row: START, then CLEAR, then a stop still open, else the roster.
		if not start_btn.disabled:
			start_btn.grab_focus()
		elif not clear_btn.disabled:
			clear_btn.grab_focus()
		else:
			for stop_btn: Button in (_stop_buttons[id] as Dictionary).values():
				if not stop_btn.disabled:
					stop_btn.grab_focus()
					return
			_grab_fallback()


func _pick_stop(id: String, stop_id: String) -> void:
	var draft: Array = _draft_stops.get(id, [])
	if draft.size() >= RoverAutopilot.MAX_STOPS:
		return
	draft.append(stop_id)
	_draft_stops[id] = draft
	_route_note.text = ""
	_refresh()


func _start_route(id: String) -> void:
	var draft: Array = _draft_stops.get(id, [])
	_route_note.text = _note_of(await FarmCommands.request(&"set_rover_route", [id, draft.duplicate()]))
	if is_inside_tree():
		_refresh()


func _clear_route(id: String) -> void:
	_draft_stops[id] = []
	if GameState.rover_routes.has(id):
		_route_note.text = _note_of(await FarmCommands.request(&"set_rover_route", [id, []]))
	else:
		_route_note.text = ""
	if is_inside_tree():
		_refresh()


## The text of a command answer; a refusal shaped as false or null shows nothing.
static func _note_of(answer: Variant) -> String:
	return answer if answer is String else ""


func _drive(id: String) -> void:
	if id not in _rover_ids() or _drive_problem(id, CoopRovers.driver(id)) != "":
		return
	var path: String = drive_path(id, GameState.rover_zone)
	if path == "":
		return
	hide()
	SceneSwitcher.airlock_to(path)


## The farm scene binds the local player's rover; zone scenes bind TUNNEL_ROVER.
## "" when the field rover has no zone to go to.
static func drive_path(id: String, zone: String) -> String:
	if id != GameState.TUNNEL_ROVER:
		return SceneSwitcher.FARM_SCENE
	if zone == "":
		return ""
	return SceneSwitcher.scene_for_zone(zone)


func _on_robots_closed() -> void:
	if _returning:
		open()


func _on_robots_hidden() -> void:
	_returning = false


func _open_robots() -> void:
	hide()
	# Closing the card editor (by the player) comes back to the Loom.
	_returning = true
	if not robots_ui.closed.is_connected(_on_robots_closed):
		robots_ui.closed.connect(_on_robots_closed)
		robots_ui.hidden.connect(_on_robots_hidden)
	robots_ui.open()
