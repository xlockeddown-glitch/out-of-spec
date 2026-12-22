class_name HydroTrayUI
extends Control
## The dome's hydroponic trays. Placement, wording and styling are [PLACEHOLDER].
## Every action is a host command (FarmCommands: hydro_plant, hydro_tend, hydro_harvest).

var _slots := OptionButton.new()
var _crops := OptionButton.new()
var _treatments := OptionButton.new()
var _status := Label.new()
var _planting := Label.new()
var _treating := Label.new()
var _plant := Button.new()
var _tend := Button.new()
var _harvest := Button.new()
var _result := Label.new()
var _column := VBoxContainer.new()
var _close := Button.new()
var _busy: bool = false


static func place_trays(station: Node3D, ui_layer: CanvasLayer) -> void:
	var ui := HydroTrayUI.new()
	ui_layer.add_child(ui)
	var click := Clickable.new()
	click.name = "HydroponicTrays"
	click.position = Vector3(0.55, 0.14, 0.50)
	click.collision_layer = 8
	click.collision_mask = 0
	click.verb = "Tend trays"
	click.hint = "Hydroponic trays"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.52, 0.2, 0.42)
	shape.shape = box
	click.add_child(shape)
	var mesh := MeshInstance3D.new()
	var body := BoxMesh.new()
	body.size = box.size
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.25, 0.55, 0.32)
	mesh.mesh = body
	mesh.material_override = material
	click.add_child(mesh)
	click.add_child(LabFloor.station_sign("TRAYS", Vector3(0, -0.73, 0.24), Color(0.78, 0.95, 0.8)))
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
	var column: VBoxContainer = _column
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	column.add_child(PlanBoardUI._label("Hydroponic trays", Color(0.88, 0.93, 0.86), 26))
	column.add_child(_slots)
	column.add_child(_status)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_crops)
	column.add_child(_planting)
	_planting.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_plant)
	_plant.text = "Plant"
	_plant.pressed.connect(_do_plant)
	column.add_child(_treatments)
	column.add_child(_treating)
	_treating.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_tend)
	_tend.text = "Tend"
	_tend.pressed.connect(_do_tend)
	column.add_child(_harvest)
	_harvest.text = "Harvest"
	_harvest.pressed.connect(_do_harvest)
	column.add_child(_result)
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_close.text = "Close"
	_close.pressed.connect(hide)
	column.add_child(_close)
	for row: Array in [[_slots, "tray"], [_crops, "crop"], [_plant, "plant"], [_treatments, "treatment"], [_tend, "tend"], [_harvest, "harvest"]]:
		PadPlace.tag(row[0], row[1])
	for index: int in HydroRules.SLOT_LEVELS.size():
		_slots.add_item("Tray %d" % (index + 1))
	for crop: Dictionary in DataManager.get_records(&"hydro_crops", "crops"):
		_crops.add_item(_crop_line(crop))
		_crops.set_item_metadata(_crops.item_count - 1, crop)
	for treatment: Dictionary in DataManager.get_records(&"hydro_crops", "treatments"):
		_treatments.add_item("%s · Level %d" % [treatment.display_name, int(treatment.min_level)])
		_treatments.set_item_metadata(_treatments.item_count - 1, treatment)
	_slots.item_selected.connect(_refresh.unbind(1))
	_crops.item_selected.connect(_refresh.unbind(1))
	_treatments.item_selected.connect(_refresh.unbind(1))
	GameState.hydro_changed.connect(_refresh)
	GameState.credits_changed.connect(_refresh.unbind(1))
	GameState.cooking_changed.connect(_refresh)  # A guest hears of item changes through this one.
	hide()


func open() -> void:
	if QuestsUI.other_panel_open(get_tree(), self):
		return
	_result.text = ""
	show()
	_refresh()
	_slots.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		hide()


func _crop_line(crop: Dictionary) -> String:
	return "%s · Level %d · %d CR" % [HydroRules.shown_name(GameState, crop), int(crop.min_level), int(crop.solution_cost)]


func _refresh() -> void:
	if not visible or _slots.selected < 0:
		return
	var player: String = GameState.local_player_id
	var level: int = GameState.skill_level("hydroponics", player)
	var slot: int = _slots.selected
	var record: Dictionary = HydroRules.tray(GameState, slot)
	var day: int = GameClock.get_day_index()
	var is_ready: bool = HydroRules.is_ready(record, day)
	var crop_id: String = str(record.get("crop", ""))
	var crop_name: String = str(DataManager.get_record(&"hydro_crops", crop_id, "crops").get("display_name", crop_id.capitalize()))
	if slot >= HydroRules.slot_count(level):
		_status.text = "Opens at Hydroponics %d." % HydroRules.SLOT_LEVELS[slot]
	elif record.is_empty():
		_status.text = "Empty. Growth speed is %.2f times at your level." % HydroRules.growth_factor(level)
	elif is_ready:
		_status.text = "%s is ready." % crop_name
	else:
		_status.text = "%s ready in %d days. Treatments done: %d." % [
			crop_name, int(record.get("ready_day", day)) - day, HydroRules.tended(record).size()]
	for index: int in _crops.item_count:
		_crops.set_item_text(index, _crop_line(_crops.get_item_metadata(index)))
	if _crops.selected >= 0:
		_planting.text = HydroRules.planting_text(GameState, _crops.get_selected_metadata(), level)
	if _treatments.selected >= 0:
		_treating.text = HydroRules.treatment_text(GameState, _treatments.get_selected_metadata())
	var is_open: bool = slot < HydroRules.slot_count(level)
	_plant.disabled = _busy or not is_open or not record.is_empty() or _crops.selected < 0
	_tend.disabled = _busy or record.is_empty() or is_ready or _treatments.selected < 0
	_harvest.disabled = _busy or not is_ready
	if not _busy:
		PadPlace.off_grey(_column, _close)


func _do_plant() -> void:
	var crop: Dictionary = _crops.get_selected_metadata()
	await _request(FarmCommands.request.bind(&"hydro_plant", [_slots.selected, crop.id]), "Planted %s." % crop.display_name)


func _do_tend() -> void:
	var treatment: Dictionary = _treatments.get_selected_metadata()
	await _request(FarmCommands.request.bind(&"hydro_tend", [_slots.selected, treatment.id]), "%s done." % treatment.display_name)


func _do_harvest() -> void:
	await _request(FarmCommands.request.bind(&"hydro_harvest", [_slots.selected]), "Harvested.")


func _request(action: Callable, success: String) -> void:
	_busy = true
	_refresh()
	var reply: Variant = await action.call()
	if not is_inside_tree():
		return
	_busy = false
	_result.text = success if reply == "" else str(reply)
	_refresh()
