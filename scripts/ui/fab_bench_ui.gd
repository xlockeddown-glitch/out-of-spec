class_name FabBenchUI
extends Control
## The bench model, placement and styling are [PLACEHOLDER].

var _recipes := OptionButton.new()
var _tabs := TabContainer.new()
var _details := Label.new()
var _craft := Button.new()
var _equipment := OptionButton.new()
var _jobs := OptionButton.new()
var _service := Button.new()
var _condition := Label.new()
var _cost := Label.new()
var _result := Label.new()
var _close := Button.new()
var _busy: bool = false
var _focus_before: Control


static func place_bench(station: Node3D, ui_layer: CanvasLayer) -> void:
	var ui := FabBenchUI.new()
	ui_layer.add_child(ui)
	var click := Clickable.new()
	click.name = "FabricationBench"
	click.position = Vector3(-0.55, 0.14, 0.50)
	click.collision_layer = 8
	click.collision_mask = 0
	click.verb = "Fabricate / Repair"
	click.hint = "Fabrication bench"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.52, 0.26, 0.42)
	shape.shape = box
	click.add_child(shape)
	var mesh := MeshInstance3D.new()
	var body := BoxMesh.new()
	body.size = box.size
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("ad783e")
	mesh.mesh = body
	mesh.material_override = material
	click.add_child(mesh)
	click.add_child(LabFloor.station_sign("FAB", Vector3(0, -0.73, 0.24), Color("f5d599")))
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
	column.add_child(PlanBoardUI._label("Fabrication bench", Color("e0eddb"), 26))
	column.add_child(_tabs)
	var fabrication := VBoxContainer.new()
	fabrication.name = "Fabrication"
	_tabs.add_child(fabrication)
	fabrication.add_child(_recipes)
	fabrication.add_child(_details)
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fabrication.add_child(_craft)
	_craft.text = "Craft"
	_craft.pressed.connect(_make)
	for recipe: Dictionary in DataManager.get_records(&"fab_recipes", "recipes"):
		_recipes.add_item("%s · Level %d" % [recipe.display_name, int(recipe.min_level)])
		_recipes.set_item_metadata(_recipes.item_count - 1, recipe)

	var mechanics := VBoxContainer.new()
	mechanics.name = "Mechanics"
	_tabs.add_child(mechanics)
	mechanics.add_child(_equipment)
	mechanics.add_child(_condition)
	mechanics.add_child(_jobs)
	mechanics.add_child(_cost)
	_cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mechanics.add_child(_service)
	_list_equipment()
	_service.pressed.connect(_work)
	column.add_child(_result)
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_close.text = "Close"
	_close.pressed.connect(close)
	column.add_child(_close)
	for row: Array in [[_recipes, "recipe"], [_craft, "craft"], [_equipment, "equipment"], [_jobs, "job"], [_service, "service"]]:
		PadPlace.tag(row[0], row[1])
	_recipes.item_selected.connect(_refresh.unbind(1))
	_jobs.item_selected.connect(_refresh.unbind(1))
	_equipment.item_selected.connect(_select_equipment.unbind(1))
	_tabs.tab_changed.connect(_refresh.unbind(1))
	GameState.workshop_changed.connect(_refresh)
	GameState.npc_moods_changed.connect(_refresh)
	GameState.rovers_changed.connect(_list_equipment)
	_select_equipment()
	hide()


func open() -> void:
	if QuestsUI.other_panel_open(get_tree(), self):
		return
	_focus_before = get_viewport().gui_get_focus_owner()
	_result.text = ""
	_list_equipment()
	_refresh()
	show()
	(_recipes if _tabs.current_tab == 0 else _equipment).grab_focus()


## The equipment rows (slice 380): one per rover, the player's own first, then the shared
## field rover, then the other players' by owner name, and after them the other equipment
## kinds. Each row's metadata is { "target", "rover" }; "rover" is "" for a suit or a robot.
## The row that was picked stays picked when it is still there.
func _list_equipment() -> void:
	var picked: Dictionary = _equipment.get_selected_metadata() if _equipment.selected >= 0 else {}
	_equipment.clear()
	var own: String = GameState.rover_for(GameState.local_player_id)
	var labels: Array[String] = ["Your rover", "Tunnel rover"]
	var rows: Array[Dictionary] = [{ "target": MechRules.ROVER_TARGET, "rover": own }, { "target": MechRules.ROVER_TARGET, "rover": GameState.TUNNEL_ROVER }]
	for rid: String in GameState.farm_rover_ids():
		if rid != own:
			labels.append("%s's rover" % Loadout.shown_name(str(GameState.loadout_of(GameState.owner_of_rover(rid)).get("name", ""))))
			rows.append({ "target": MechRules.ROVER_TARGET, "rover": rid })
	for target: String in MechRules.DEFAULT_CONDITION:
		if target != MechRules.ROVER_TARGET:
			labels.append(target.capitalize())
			rows.append({ "target": target, "rover": "" })
	labels = unique_labels(labels)
	for i: int in rows.size():
		_add_equipment(labels[i], str(rows[i].target), str(rows[i].rover))
	for row: int in _equipment.item_count:
		if _equipment.get_item_metadata(row) == picked:
			_equipment.select(row)
			return
	_equipment.select(0)
	if not picked.is_empty():
		# The picked rover is gone, so the jobs and the lines are the first row's now.
		_select_equipment()


## `labels` with each repeat told apart (two players with the same name): the first keeps
## its label, the later ones get " (2)", " (3)"...
static func unique_labels(labels: Array[String]) -> Array[String]:
	var seen: Dictionary = {}
	var out: Array[String] = []
	for label: String in labels:
		var n: int = int(seen.get(label, 0)) + 1
		seen[label] = n
		out.append(label if n == 1 else "%s (%d)" % [label, n])
	return out


func _add_equipment(text: String, target: String, rover_id: String) -> void:
	_equipment.add_item(text)
	_equipment.set_item_metadata(_equipment.item_count - 1, { "target": target, "rover": rover_id })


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


func _select_equipment() -> void:
	_jobs.clear()
	_jobs.add_item("Repair")
	for job: Dictionary in DataManager.get_records(&"upgrades", "upgrades"):
		if job.target == _target():
			_jobs.add_item("%s · Level %d" % [job.display_name, int(job.min_level)])
			_jobs.set_item_metadata(_jobs.item_count - 1, job)
	_refresh()


func _target() -> String:
	return str((_equipment.get_selected_metadata() as Dictionary).get("target", ""))


## The picked row's rover id, or "" for a suit or a robot.
func _rover() -> String:
	return str((_equipment.get_selected_metadata() as Dictionary).get("rover", ""))


func _refresh() -> void:
	var player: String = GameState.local_player_id
	if _recipes.selected >= 0:
		var recipe: Dictionary = _recipes.get_selected_metadata()
		var inputs: PackedStringArray = []
		for id: String in recipe.inputs:
			inputs.append("%d %s (%d held)" % [int(recipe.inputs[id]), FabRules.material_name(id), FabRules.stock(GameState, id)])
		var refusal := FabRules.problem(GameState, recipe, player)
		_details.text = "Materials · " + ", ".join(inputs)
		if refusal != "":
			_details.text += "\n" + refusal
		_craft.disabled = _busy or refusal != ""
	if _jobs.selected < 0:
		return
	var condition: float = MechRules.condition(GameState, _target(), _rover())
	_condition.text = "Condition · %.1f %%" % condition
	if condition < MechRules.WARN_AT:
		_condition.text += " · Service recommended"
	var repair: bool = _jobs.selected == 0
	var job: Dictionary = MechRules.service(GameState, _target(), player, _rover()) if repair else _jobs.get_selected_metadata()
	var reason := MechRules.problem(GameState, job, player, repair, _rover())
	_cost.text = reason
	if not job.is_empty():
		var parts: PackedStringArray = []
		for id: String in job.parts:
			parts.append("%d %s (%d held)" % [int(job.parts[id]), FabRules.material_name(id), int(GameState.parts.get(id, 0))])
		_cost.text = "%s · %s + %s CR (%s held)" % [job.display_name, ", ".join(parts), SP811.integer(MechRules.credit_cost(GameState, job, player, repair)), SP811.integer(GameState.credits)]
		if reason != "":
			_cost.text += "\n" + reason
	_service.text = "Repair" if repair else "Install upgrade"
	# Repair stops at good shape, the same line MechRules.problem uses, not at FULL.
	_service.disabled = _busy or reason != "" or (repair and condition >= MechRules.GOOD_AT)
	if not _busy:
		PadPlace.off_grey(self, _close)


func _make() -> void:
	var recipe: Dictionary = _recipes.get_selected_metadata()
	await _request(FarmCommands.request.bind(&"fab_craft", [recipe.id]), "Made %s." % recipe.display_name)


func _work() -> void:
	if _jobs.selected == 0:
		await _request(FarmCommands.request.bind(&"mech_repair", [_target(), _rover()]), "Condition restored.")
	else:
		var upgrade: Dictionary = _jobs.get_selected_metadata()
		await _request(FarmCommands.request.bind(&"mech_upgrade", [_target(), upgrade.id]), "Installed %s." % upgrade.display_name)


func _request(action: Callable, success: String) -> void:
	_busy = true
	_refresh()
	var reply: Variant = await action.call()
	_busy = false
	_result.text = success if reply == "" else str(reply)
	_refresh()
