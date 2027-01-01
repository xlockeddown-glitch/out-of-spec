class_name FabBenchUI
extends Control
## The bench model, placement and styling are [PLACEHOLDER].

var _recipes := OptionButton.new()
var _tabs := TabContainer.new()
## What the recipe takes, beside what is held, and why it can't be made.
var _details := GridContainer.new()
var _craft_why: Label
var _craft: Button
var _equipment := OptionButton.new()
var _jobs := OptionButton.new()
var _service: Button
var _condition: Label
## The job's name, then its parts and credits beside what is held, and why it can't be done.
var _job_name: Label
var _cost := GridContainer.new()
var _service_why: Label
var _result: Label
var _close: Button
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
	DomePropArt.hang(click, "fab", [mesh], 0.0, Vector3.DOWN * click.position.y)
	click.add_child(LabFloor.station_sign("FAB", Vector3(0, 0.34, 0.0), Color("f5d599")))
	station.add_child(click)
	click.clicked.connect(ui.open)


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shell: FieldPanel = FieldPanel.build(self, "FABRICATION BENCH", 900.0, true, &"wrench", PaperTheme.BLUE)
	FieldPanel.dress_tabs(_tabs)
	shell.body.add_child(_tabs)
	var fabrication: VBoxContainer = FieldPanel.stack(_tabs, 12)
	fabrication.name = "Fabrication"
	fabrication.add_child(_gap())
	fabrication.add_child(_recipes)
	var takes: VBoxContainer = FieldPanel.card(fabrication)
	PaperTheme.paint(takes, PaperTheme.HONEY)
	takes.add_child(_details)
	_craft_why = ScopeTheme.label("", PaperTheme.WARN, FieldPanel.BODY)
	fabrication.add_child(_craft_why)
	for recipe: Dictionary in DataManager.get_records(&"fab_recipes", "recipes"):
		_recipes.add_item("%s · Level %d" % [recipe.display_name, int(recipe.min_level)])
		_recipes.set_item_metadata(_recipes.item_count - 1, recipe)

	var mechanics: VBoxContainer = FieldPanel.stack(_tabs, 12)
	mechanics.name = "Mechanics"
	mechanics.add_child(_gap())
	mechanics.add_child(_equipment)
	_condition = ScopeTheme.label("", PaperTheme.INK, FieldPanel.BODY)
	mechanics.add_child(_condition)
	mechanics.add_child(_jobs)
	var job_card: VBoxContainer = FieldPanel.card(mechanics)
	_job_name = ScopeTheme.label("", PaperTheme.INK, FieldPanel.BODY)
	PaperTheme.paint(job_card, PaperTheme.BLUE)
	job_card.add_child(_job_name)
	job_card.add_child(_cost)
	_service_why = ScopeTheme.label("", PaperTheme.WARN, FieldPanel.BODY)
	mechanics.add_child(_service_why)
	for pick: OptionButton in [_recipes, _equipment, _jobs]:
		pick.add_theme_font_size_override(&"font_size", 22)
	_result = ScopeTheme.label("", PaperTheme.GOOD, FieldPanel.BODY)
	shell.body.add_child(_result)
	# Each tab has its own main key, and only that one shows.
	_craft = shell.key("Craft", _make)
	_service = shell.key("", _work)
	for main: Button in [_craft, _service]:
		main.custom_minimum_size.x = 260
		FieldPanel.set_primary(main)
	_close = shell.close_key("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"), close)
	_list_equipment()
	for row: Array in [[_recipes, "recipe"], [_craft, "craft"], [_equipment, "equipment"], [_jobs, "job"], [_service, "service"]]:
		PadPlace.tag(row[0], row[1])
	_recipes.item_selected.connect(_refresh.unbind(1))
	_jobs.item_selected.connect(_refresh.unbind(1))
	_equipment.item_selected.connect(_select_equipment.unbind(1))
	_tabs.tab_changed.connect(_refresh.unbind(1))
	GameState.workshop_changed.connect(_refresh)
	GameState.stone_changed.connect(_refresh)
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


## Air under the tabs.
static func _gap() -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	return gap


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
		var needs: Array = []
		for id: String in recipe.inputs:
			var held: int = FabRules.stock(GameState, id)
			needs.append([FabRules.material_name(id), SP811.integer(int(recipe.inputs[id])), SP811.integer(held), held >= int(recipe.inputs[id])])
		FieldPanel.fill_needs(_details, needs)
		var refusal := FabRules.problem(GameState, recipe, player)
		_craft_why.text = refusal
		_craft.disabled = _busy or refusal != ""
	_craft.visible = _tabs.current_tab == 0
	_service.visible = not _craft.visible
	if _jobs.selected < 0:
		return
	var condition: float = MechRules.condition(GameState, _target(), _rover())
	_condition.text = "Condition · %.1f %%" % condition
	_condition.add_theme_color_override(&"font_color", PaperTheme.WARN if condition < MechRules.WARN_AT else PaperTheme.INK)
	if condition < MechRules.WARN_AT:
		_condition.text += " · Repair to fix slow, wobbly driving." if _target() == MechRules.ROVER_TARGET else " · Service recommended"
	var repair: bool = _jobs.selected == 0
	var job: Dictionary = MechRules.service(GameState, _target(), player, _rover()) if repair else _jobs.get_selected_metadata()
	var reason := MechRules.problem(GameState, job, player, repair, _rover())
	_service_why.text = reason
	_job_name.text = str(job.get("display_name", ""))
	(_cost.get_parent().get_parent() as Control).visible = not job.is_empty()
	if not job.is_empty():
		var needs: Array = []
		for id: String in job.parts:
			var held: int = int(GameState.parts.get(id, 0))
			needs.append([FabRules.material_name(id), SP811.integer(int(job.parts[id])), SP811.integer(held), held >= int(job.parts[id])])
		var price: int = MechRules.credit_cost(GameState, job, player, repair)
		needs.append(["credits", "%s CR" % SP811.integer(price), "%s CR" % SP811.integer(GameState.credits), GameState.credits >= price])
		FieldPanel.fill_needs(_cost, needs)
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
	_result.add_theme_color_override(&"font_color", PaperTheme.GOOD if reply == "" else PaperTheme.WARN)
	_refresh()
