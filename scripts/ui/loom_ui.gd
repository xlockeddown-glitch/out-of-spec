class_name LoomUI
extends Control
## The lab console for resuming a rover and opening the robot card editor.

const GATE: String = "loom"

var robots_ui: RobotsUI
## Set while the card editor was opened from here and not yet closed.
var _returning: bool = false
var _rows: VBoxContainer
var _close_button: Button
var _robots_button: Button
var _drive_buttons: Dictionary[String, Button] = {}
var _status_labels: Dictionary[String, Label] = {}


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 0)
	panel.add_theme_stylebox_override(&"panel", PlanBoardUI._panel_style())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	column.add_child(PlanBoardUI._label("LOOM", SkillsUI.TEAL, 30))
	column.add_child(PlanBoardUI._label("ROVERS", SkillsUI.TEAL, 20))
	_rows = VBoxContainer.new()
	column.add_child(_rows)
	column.add_child(PlanBoardUI._label("ROBOTS", SkillsUI.TEAL, 20))
	_robots_button = PlanBoardUI._button("PROGRAM ROBOTS")
	_robots_button.pressed.connect(_open_robots)
	column.add_child(_robots_button)
	_close_button = PlanBoardUI._button("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"))
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_close_button.pressed.connect(hide)
	column.add_child(_close_button)
	hide()


func open() -> void:
	_returning = false
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_drive_buttons.clear()
	_status_labels.clear()
	for id: String in _rover_ids():
		var row := HBoxContainer.new()
		_rows.add_child(row)
		var status: Label = PlanBoardUI._label("", SkillsUI.TEXT, 18)
		status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(status)
		_status_labels[id] = status
		var drive: Button = PlanBoardUI._button("DRIVE")
		drive.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		drive.pressed.connect(_drive.bind(id))
		row.add_child(drive)
		_drive_buttons[id] = drive
	_refresh()
	show()
	for button: Button in _drive_buttons.values():
		if not button.disabled:
			button.grab_focus()
			return
	_robots_button.grab_focus()


func _process(_delta: float) -> void:
	if visible:
		_refresh()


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
	return ""


func _refresh() -> void:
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
		if problem != "":
			line += "\n" + problem
		if status.text != line:
			status.text = line
		var button: Button = _drive_buttons[id]
		var had_focus: bool = button.has_focus()
		button.disabled = problem != ""
		if button.disabled and had_focus:
			_robots_button.grab_focus()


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
