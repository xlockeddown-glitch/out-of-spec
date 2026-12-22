class_name TransferSpot
extends Node3D
## Form T-4 in the dome (TransferCase): the tray by the calibration bench that holds the form, then
## the case, then the night bench, and Odalys herself with the bench light and her mug. Draws the
## shared state only. [PLACEHOLDER] No model of her exists, so she is the walking figure in the
## picker's lab coat; the tray, form, case and mug are plain boxes.

## The tray was clicked: open the panel.
signal opened
## What the dome should show as a toast.
signal said(text: String)

const TRAY_AT := Vector3(1.45, 0.0, 0.75)
const TRAY_SIZE := Vector3(0.56, 0.72, 0.42)
const ODALYS_AT := Vector3(1.4, 0.0, -0.15)
## She faces the bench, a little toward the room.
const ODALYS_YAW: float = -2.0
const LIGHT_AT := Vector3(2.4, 2.1, 0.7)
const SUIT := Color("#5b6470")
const WOOD := Color(0.45, 0.35, 0.25)
const CASE := Color(0.23, 0.25, 0.28)
const MUG_HEIGHT: float = 0.1
## The mug starts this far over the ring, and is put down after a moment.
const MUG_LIFT := Vector3(-0.35, 0.4, -0.1)
const MUG_WAIT_S: float = 1.2
const MUG_DOWN_S: float = 1.1

## Where her mug goes (dome_interior sets it from the ring).
var ring_at := Vector3(2.8, 0.88, 0.58)
var tray_click: Clickable
var odalys_click: Clickable
var odalys: WalkerModel
var mug: Node3D
var _mug_click: Clickable
var _tray := Node3D.new()
var _form := Node3D.new()
var _case := Node3D.new()
var _light := OmniLight3D.new()
var _title := Label3D.new()
var _shown_stage: String = ""
var _busy: bool = false


static func line(key: String) -> String:
	return TransferCase.line(key)


func _ready() -> void:
	_tray.position = TRAY_AT
	add_child(_tray)
	_box(_tray, TRAY_SIZE, Vector3(0.0, TRAY_SIZE.y / 2.0, 0.0), WOOD)
	_tray.add_child(_form)
	_form.position.y = TRAY_SIZE.y
	_box(_form, Vector3(0.3, 0.015, 0.36), Vector3(0.0, 0.01, 0.0), ScopeTheme.ENAMEL_TOP)
	for i: int in 4:
		_box(_form, Vector3(0.2, 0.006, 0.014), Vector3(-0.02, 0.02, -0.11 + 0.06 * i), ScopeTheme.CARD_INK)
	_tray.add_child(_case)
	_case.position.y = TRAY_SIZE.y
	_box(_case, Vector3(0.42, 0.12, 0.22), Vector3(0.0, 0.06, 0.0), CASE)
	_box(_case, Vector3(0.43, 0.012, 0.23), Vector3(0.0, 0.08, 0.0), ScopeTheme.ENAMEL_LIP)
	_box(_case, Vector3(0.06, 0.05, 0.02), Vector3(0.0, 0.075, 0.115), ScopeTheme.ENAMEL_LIP)
	_title.pixel_size = 0.0026
	_title.font_size = 48
	_title.outline_size = 12
	_title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_title.modulate = Color(0.95, 0.88, 0.72)
	_title.position.y = TRAY_SIZE.y + 0.26
	_tray.add_child(_title)
	tray_click = _clickable(_tray, "TrayClick", Vector3(TRAY_SIZE.x, 0.95, TRAY_SIZE.z), Vector3(0.0, 0.475, 0.0))
	tray_click.clicked.connect(opened.emit)
	_light.position = LIGHT_AT
	_light.light_color = Color(1.0, 0.82, 0.56)
	_light.light_energy = 1.6
	_light.omni_range = 3.2
	add_child(_light)
	mug = _make_mug()
	add_child(mug)
	_mug_click = _clickable(mug, "MugClick", Vector3(0.16, 0.14, 0.14), Vector3.ZERO)
	_mug_click.hint = line("own_mug_hint")
	_mug_click.verb = "Look"
	_mug_click.clicked.connect(func() -> void: said.emit(line("own_mug_inspect")))
	GameState.transfer_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	refresh()


func refresh() -> void:
	var stage: String = GameState.transfer_stage
	var here: bool = TransferCase.is_here(GameState)
	_tray.visible = stage != ""
	_form.visible = stage in ["draft", "signed"]
	# Later the same box stands for whatever was left out tonight.
	_case.visible = stage in ["case", "certified"] or str(GameState.transfer_state.get("tonight", "")) != ""
	var key: String = "night" if stage == "resident" else "certified" if stage == "arrived" else stage
	_title.text = line("label_" + { "night": "night", "case": "case", "certified": "case" }.get(key, "draft"))
	tray_click.hint = line("hint_" + key) if stage != "" else ""
	tray_click.verb = line("verb_night" if key == "night" else "verb_open" if key == "case" else "verb_read")
	# While she is waiting there is one thing to do in here.
	_use(tray_click, _tray.visible and stage != "arrived")
	_title.visible = stage != "arrived"
	if here and odalys == null:
		_bring_her()
	if odalys != null:
		odalys.visible = here
		odalys_click.hint = line("hint_" + stage) if here else ""
		odalys_click.verb = line("verb_kettle" if stage == "arrived" else "verb_talk")
		_use(odalys_click, here)
	_light.visible = here
	mug.visible = here
	_use(_mug_click, stage == "resident")
	if stage != _shown_stage:
		_shown_stage = stage
		mug.position = _mug_rest()
		if stage == "arrived":
			_put_down()


func _mug_rest() -> Vector3:
	return ring_at + Vector3(0.0, MUG_HEIGHT / 2.0 + 0.012, 0.0)


## She sets it down on the bench. Nobody says anything about where.
func _put_down() -> void:
	mug.position = _mug_rest() + MUG_LIFT
	var tween: Tween = create_tween()
	tween.tween_interval(MUG_WAIT_S)
	tween.tween_property(mug, ^"position", _mug_rest(), MUG_DOWN_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _bring_her() -> void:
	odalys = WalkerModel.new()
	odalys.name = "Odalys"
	odalys.position = ODALYS_AT
	odalys.rotation.y = ODALYS_YAW
	odalys.set_suit(SUIT)
	odalys.set_loadout({ Loadout.UPPER: &"calibration_lab_coat" })
	odalys.set_name_tag(line("tag"), true)
	add_child(odalys)
	odalys_click = _clickable(odalys, "OdalysClick", Vector3(0.7, 1.9, 0.6), Vector3(0.0, 0.95, 0.0))
	odalys_click.clicked.connect(_on_odalys)


## The kettle, then whatever she has to say today.
func _on_odalys() -> void:
	if GameState.transfer_stage != "arrived":
		said.emit(TransferCase.talk_line(GameClock.get_day_index()))
		return
	if _busy:
		return
	_busy = true
	var answer: Variant = await FarmCommands.request(&"transfer_kettle", [])
	_busy = false
	if is_inside_tree():
		said.emit(WellUI.said_by(answer))


func _use(click: Clickable, on: bool) -> void:
	if click.enabled == on:
		return
	click.enabled = on
	click.collision_layer = 8 if on else 0
	if not on and Clickable.hovered == click:
		Clickable.hovered = null


func _clickable(parent: Node3D, named: String, size: Vector3, at: Vector3) -> Clickable:
	var click := Clickable.new()
	click.name = named
	click.collision_layer = 8
	click.collision_mask = 0
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = size
	shape.shape = hit
	shape.position = at
	click.add_child(shape)
	parent.add_child(click)
	return click


func _make_mug() -> Node3D:
	var out := Node3D.new()
	out.name = "HerMug"
	var cup := CylinderMesh.new()
	cup.top_radius = 0.05
	cup.bottom_radius = 0.045
	cup.height = MUG_HEIGHT
	_part(out, cup, Vector3.ZERO, ScopeTheme.TERRA_DARK)
	_box(out, Vector3(0.035, 0.055, 0.018), Vector3(0.06, 0.0, 0.0), ScopeTheme.TERRA_DARK)
	var tea := CylinderMesh.new()
	tea.top_radius = 0.042
	tea.bottom_radius = 0.042
	tea.height = 0.008
	_part(out, tea, Vector3(0.0, MUG_HEIGHT / 2.0, 0.0), ScopeTheme.SHADOW)
	return out


func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	_part(parent, box, at, color)


func _part(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.7
	part.material_override = material
	part.position = at
	parent.add_child(part)
